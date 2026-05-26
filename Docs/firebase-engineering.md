# Firebase Capability Layer

## Overview

Firebase services are integrated into this project through the FOAA Capabilities layer. Each Firebase service is wrapped in its own Capability module with an Interface (protocol + SDK-agnostic types) and an Implementation (concrete wrapper importing the SDK). Features never import Firebase SDKs directly — they depend on Capability Interfaces, and the App layer wires the concrete implementations.

Three Firebase Capabilities exist: **AuthenticationCapability** (Firebase Auth + Google Sign-In), **FeatureFlagCapability** (Firebase Remote Config), and **CloudStorageCapability** (Firebase Firestore). This document covers the existing capabilities and the pattern for adding new Firebase capabilities (Storage, Cloud Functions, etc.).

## Architecture

### AuthenticationCapability Module Structure

| Target | Purpose |
|--------|---------|
| `AuthenticationCapabilityInterface` | `AuthenticationClient` protocol, `AuthUser` model, `AuthenticationError` enum |
| `AuthenticationCapability` | `FirebaseAuthenticationClient` wrapping Firebase Auth + Google Sign-In |

### Dependencies

```
AuthenticationCapabilityInterface → (nothing — zero deps)
AuthenticationCapability → AuthenticationCapabilityInterface
                         → FirebaseAuth (external)
                         → GoogleSignIn (external)
                         → GoogleSignInSwift (external)
```

**Consumed by:**
- App (imports Implementation for wiring `FirebaseAuthenticationClient`)
- AuthenticationFeature (imports Interface only for `AuthenticationClient` protocol)
- Any future feature needing auth state (imports Interface only)

### FeatureFlagCapability Module Structure

| Target | Purpose |
|--------|---------|
| `FeatureFlagCapabilityInterface` | `FeatureFlagClient` protocol, `FeatureFlag` enum, `FeatureFlagError` enum |
| `FeatureFlagCapability` | `FirebaseFeatureFlagClient` wrapping Firebase Remote Config |

### Dependencies

```
FeatureFlagCapabilityInterface → (nothing — zero deps)
FeatureFlagCapability → FeatureFlagCapabilityInterface
                      → FirebaseRemoteConfig (external)
```

**Consumed by:**
- App (imports Implementation for wiring `FirebaseFeatureFlagClient`; checks flags to gate feature tabs)
- No Feature module depends on this — feature flags are a composition concern

See `Docs/feature-flag-engineering.md` for the full architecture and usage guide.

### CloudStorageCapability Module Structure

| Target | Purpose |
|--------|---------|
| `CloudStorageCapabilityInterface` | `CloudStorageClient` protocol, `CloudStorageError` enum |
| `CloudStorageCapability` | `FirebaseCloudStorageClient` wrapping Firebase Firestore |

### Dependencies

```
CloudStorageCapabilityInterface → (nothing — zero deps)
CloudStorageCapability → CloudStorageCapabilityInterface
                       → FirebaseFirestore (external)
```

**Consumed by:**
- App (imports Implementation for wiring `FirebaseCloudStorageClient`)
- AuthenticationFeature (imports Interface for `CloudStorageClient` protocol, used by `CloudUserProfileRepository`)

See `Docs/cloud-storage-engineering.md` for the full architecture and usage guide.

## Setup

### Package.swift

Firebase and Google Sign-In packages are declared in `Tuist/Package.swift`:

```swift
let package = Package(
    name: "Sample",
    dependencies: [
        .package(url: "https://github.com/firebase/firebase-ios-sdk", from: "11.0.0"),
        .package(url: "https://github.com/google/GoogleSignIn-iOS", from: "8.0.0"),
    ]
)
```

The Capability's `Project.swift` references these as external dependencies on the Implementation target:

```swift
.target(
    name: "AuthenticationCapability",
    dependencies: [
        .target(name: "AuthenticationCapabilityInterface"),
        .external(name: "FirebaseAuth"),
        .external(name: "GoogleSignIn"),
        .external(name: "GoogleSignInSwift"),
    ]
)
```

### GoogleService-Info.plist

Firebase requires a `GoogleService-Info.plist` configuration file in the App bundle. This file is downloaded from the Firebase Console and placed in `App/Resources/`. It is included in the app target via `buildableFolders`:

```swift
buildableFolders: [
    "App/Sources",
    "App/Resources",  // GoogleService-Info.plist lives here
]
```

**Important:** `GoogleService-Info.plist` contains project-specific configuration (API keys, project IDs). It is not a secret per se (Firebase security comes from Security Rules), but it should be specific to each environment (dev, staging, production).

### FirebaseApp.configure()

`FirebaseApp.configure()` must be called once at app launch, before any Firebase service is used. This happens in the App layer using a `UIApplicationDelegate` adaptor — Firebase's recommended pattern for SwiftUI apps. Using `@UIApplicationDelegateAdaptor` guarantees that `FirebaseApp.configure()` runs during the `application(_:didFinishLaunchingWithOptions:)` lifecycle callback, before any SwiftUI view code is initialized. This avoids timing issues that can occur when calling `configure()` in an `App.init()`:

```swift
import FirebaseCore

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        FirebaseApp.configure()
        return true
    }
}

@main
struct SampleApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    // ...
}
```

The App layer imports `FirebaseCore` for this single call. No feature or capability module calls `FirebaseApp.configure()`.

## Capability Pattern

### Protocol Wraps Firebase Auth

The `AuthenticationClient` protocol in the Interface module defines all auth operations using SDK-agnostic types:

```swift
public protocol AuthenticationClient: Sendable {
    func signIn(email: String, password: String) async throws -> AuthUser
    func signUp(email: String, password: String) async throws -> AuthUser
    func signInWithGoogle(presenting window: UIWindow) async throws -> AuthUser
    func signInWithApple(credential: ASAuthorizationAppleIDCredential, nonce: String) async throws -> AuthUser
    func sendPasswordReset(to email: String) async throws
    func signOut() throws
    var currentUser: AuthUser? { get }
    var authStateChanges: AsyncStream<AuthUser?> { get }
}
```

Key design decisions:
- All methods return `AuthUser` (SDK-agnostic), not `FirebaseAuth.User`
- All methods throw `AuthenticationError` (domain enum), not Firebase's `NSError`
- `authStateChanges` wraps Firebase's `addStateDidChangeListener` in an `AsyncStream`
- `Sendable` conformance enables safe cross-actor usage

### Error Mapping

`FirebaseAuthenticationClient` maps Firebase error codes to `AuthenticationError` cases:

```swift
private func mapFirebaseError(_ error: Error) -> AuthenticationError {
    let nsError = error as NSError
    guard nsError.domain == AuthErrors.domain else { ... }
    guard let errorCode = AuthErrorCode(rawValue: nsError.code) else { ... }

    switch errorCode {
    case .invalidEmail: return .invalidEmail
    case .wrongPassword, .invalidCredential: return .wrongPassword
    case .emailAlreadyInUse: return .emailAlreadyInUse
    // ... etc.
    }
}
```

This mapping is the only place Firebase error types appear. Features handle `AuthenticationError` cases without knowing they originated from Firebase.

### Firebase User Conversion

A `fileprivate` extension on `FirebaseAuth.User` converts to the SDK-agnostic `AuthUser`:

```swift
extension FirebaseAuth.User {
    fileprivate func toAuthUser() -> AuthUser {
        AuthUser(id: uid, email: email, displayName: displayName, isEmailVerified: isEmailVerified)
    }
}
```

This conversion is hidden inside the Implementation — no Firebase types leak through the Interface boundary.

### Auth State Stream

Firebase's callback-based auth state listener is bridged to an `AsyncStream`:

```swift
public var authStateChanges: AsyncStream<AuthUser?> {
    AsyncStream { continuation in
        let handle = Auth.auth().addStateDidChangeListener { _, user in
            continuation.yield(user?.toAuthUser())
        }
        continuation.onTermination = { _ in
            Auth.auth().removeStateDidChangeListener(handle)
        }
    }
}
```

The listener handle is cleaned up via `onTermination`, preventing memory leaks when the stream consumer stops.

## Adding New Firebase Capabilities

When a new Firebase service is needed (e.g., Firestore, Storage, Cloud Functions), follow this pattern:

### Step 1: Scaffold the Capability

```bash
tuist scaffold capability --name FirestoreCapability
```

### Step 2: Add the Firebase product to Package.swift dependencies

The `firebase-ios-sdk` package is already declared. Add the specific product to the Capability's `Project.swift`:

```swift
// FirestoreCapability/Project.swift
.target(
    name: "FirestoreCapability",
    dependencies: [
        .target(name: "FirestoreCapabilityInterface"),
        .external(name: "FirebaseFirestore"),
    ]
)
```

### Step 3: Define the Interface protocol

```swift
// FirestoreCapability/Interface/Sources/FirestoreClient.swift
public protocol FirestoreClient: Sendable {
    func fetchDocument<T: Decodable & Sendable>(collection: String, id: String) async throws -> T
    func saveDocument<T: Encodable & Sendable>(_ document: T, collection: String, id: String) async throws
    func observeCollection<T: Decodable & Sendable>(path: String) -> AsyncStream<[T]>
}
```

### Step 4: Implement the wrapper

```swift
// FirestoreCapability/Implementation/Sources/FirebaseFirestoreClient.swift
import FirebaseFirestore
@_exported import FirestoreCapabilityInterface

public struct FirebaseFirestoreClient: FirestoreClient {
    // Wrap Firestore APIs, map errors to domain types
}
```

### Step 5: Wire into the App

```swift
// Root Project.swift — add to app target dependencies
.project(target: "FirestoreCapability", path: "Capabilities/FirestoreCapability"),

// App layer — create and inject
let firestoreClient = FirebaseFirestoreClient()
let someFactory = DefaultSomeFeatureFactory(firestoreClient: firestoreClient)
```

### Step 6: Features depend on Interface only

```swift
// SomeFeature/Project.swift
.project(target: "FirestoreCapabilityInterface", path: "../../Capabilities/FirestoreCapability"),
```

## Testing

### FakeAuthenticationClient Enables Testing Without Firebase

The `FakeAuthenticationClient` in `AuthenticationFeatureTestSupport` provides a complete mock of the `AuthenticationClient` protocol:

- Configurable `shouldSucceed` flag controls success/failure
- Returns a `fakeUser` on success, throws contextually appropriate errors on failure
- Tracks `currentUser` state and yields to `authStateChanges` stream
- No Firebase SDK dependency — depends only on `AuthenticationCapabilityInterface`

This fake is used in three contexts:
1. **Unit tests** — test engine logic without Firebase
2. **SwiftUI previews** — preview auth screens without a Firebase project
3. **ExampleApp** — run the auth feature standalone without `GoogleService-Info.plist`

### Pattern for New Capability Fakes

When adding a new Firebase Capability, create a matching fake in the consuming feature's TestSupport:

```swift
// SomeFeature/TestSupport/Sources/FakeFirestoreClient.swift
public final class FakeFirestoreClient: FirestoreClient {
    public var documents: [String: Any] = [:]
    // In-memory storage, no Firestore dependency
}
```

Alternatively, if multiple features need the same fake, consider adding a TestSupport module to the Capability itself.

## Firebase + Tuist Linking Requirements

When wrapping Firebase SDKs in Tuist Capability modules, three things are required for Firebase's ObjC-based component registration system to work at runtime. Missing any of these causes crashes — typically `Fatal error: Unexpectedly found nil while unwrapping an Optional value` at `ComponentType<AuthInterop>.instance(for:in:) as! Auth` (Auth.swift:167), or equivalent crashes for other Firebase services.

### 1. The app target must directly link Firebase SDKs

Even though the Capability module links `FirebaseAuth`, the **app target** must also include `.external(name: "FirebaseAuth")` and `.external(name: "FirebaseCore")` in its dependencies. Firebase uses ObjC `+load` methods to register service components (Auth, Firestore, Storage, etc.) with FirebaseCore's dependency container at app launch. These registrar classes must be in the app's main binary image where FirebaseCore can discover them.

### 2. The app target must include `-ObjC` in `OTHER_LDFLAGS`

Firebase's component registration relies on ObjC `+load` methods. Without the `-ObjC` linker flag, the linker strips these "unused" ObjC symbols from the binary, and FirebaseCore's container finds no registered components at runtime.

Add this via target-level settings in the root `Project.swift`:

```swift
let appTarget: Target = .target(
    name: "Sample",
    destinations: .iOS,
    product: .app,
    bundleId: "com.example.sample",
    deploymentTargets: .iOS("26.0"),
    buildableFolders: [
        "App/Sources",
        "App/Resources",
    ],
    dependencies: [
        // Feature implementations
        .project(target: "AuthenticationFeature", path: "Features/AuthenticationFeature"),
        // Capability implementations
        .project(target: "AuthenticationCapability", path: "Capabilities/AuthenticationCapability"),
        // Firebase SDKs must be linked directly by the app target
        .external(name: "FirebaseCore"),
        .external(name: "FirebaseAuth"),
        // ...
    ],
    settings: .settings(
        base: ["OTHER_LDFLAGS": "$(inherited) -ObjC"]
    )
)
```

### 3. Capability Implementation should use `.staticFramework`

The Capability module wrapping a Firebase SDK should use `.staticFramework` (not `.framework`) as its product type. If the Capability is a dynamic framework, Firebase's ObjC registrar classes end up in a separate binary image that FirebaseCore (in the app binary) cannot see. Using `.staticFramework` ensures everything is linked into the app's main binary.

### Applies to all Firebase services

This is not Auth-specific. Any Firebase module that uses the component registration system (Firestore, Storage, Cloud Functions, Analytics, etc.) requires the same three-part setup. When adding a new Firebase Capability, always verify these requirements are met.

---

## Known Limitations

- **Additional Firebase services:** Firestore, Storage, Cloud Messaging, and Analytics are not yet wrapped. Each would need its own Capability module following the same pattern as AuthenticationCapability and FeatureFlagCapability.
- **No additional sign-in providers:** The current implementation supports email/password, Google, and Apple. Adding providers like Facebook, GitHub, or phone number auth would require extending the `AuthenticationClient` protocol and `FirebaseAuthenticationClient`.
- **Google Sign-In requires UIWindow:** The `signInWithGoogle(presenting:)` method takes a `UIWindow` parameter, coupling the protocol to UIKit. A more portable approach would use a platform-agnostic presentation context.
- **No token refresh handling:** Firebase Auth handles token refresh internally, but the Capability doesn't expose token management for features that need to pass auth tokens to custom backends.
- **Firebase SDK binary size:** Firebase Auth and Google Sign-In contribute significant binary size. The Capability layer isolates this cost, making it visible and removable if needed.
