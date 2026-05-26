# AuthenticationFeature

## Overview

AuthenticationFeature provides sign-in, sign-up, forgot password, Google Sign-In, and Apple Sign-In flows using Firebase Auth. It demonstrates the most important FOAA pattern at the Capabilities layer: **features depend on Capability Interfaces, never on SDK implementations**. AuthenticationFeature depends on `AuthenticationCapabilityInterface` to access the `AuthenticationClient` protocol — it never imports Firebase Auth or Google Sign-In directly. This keeps Firebase SDK coupling isolated to a single Capability module.

## Architecture

### Module Structure

| Target | Purpose |
|--------|---------|
| `AuthenticationFeatureInterface` | `AuthenticationFeatureFactory` protocol, version enum |
| `AuthenticationFeature` | `DefaultAuthenticationFeatureFactory`, `AuthenticationEngine`, `AuthenticationRootView`, `WelcomeView`, `SignInEmailView`, `SignInPasswordView`, `SignUpView`, `ForgotPasswordView`, `SocialSignInSection`, `BrandLogoView`, `LegalFooterView`, `BrandingHeader`, `DividerWithLabel`, `AuthBrandColors`, `AppleSignInHelper`, `CloudUserProfileRepository`, `Localizable.xcstrings` |
| `AuthenticationFeatureTestSupport` | `FakeAuthenticationClient`, `FakeUserProfileRepository` |
| `AuthenticationFeatureTests` | Swift Testing unit tests for engine, client, error types, factory |
| `AuthenticationFeatureExampleApp` | Standalone app using `FakeAuthenticationClient` |

### Dependencies

```
AuthenticationFeatureInterface → (nothing — zero deps)
AuthenticationFeature → AuthenticationFeatureInterface
                      → AuthenticationFeatureTestSupport (for previews)
                      → AuthenticationCapabilityInterface (cross-layer, Interface only!)
                      → CloudStorageCapabilityInterface (for UserProfileRepository)
                      → DesignSystem
                      → CommonFoundation
AuthenticationFeatureTestSupport → AuthenticationFeatureInterface
                                 → AuthenticationCapabilityInterface
AuthenticationFeatureTests → all three above + CloudStorageCapabilityInterface
AuthenticationFeatureExampleApp → all three above
```

**Consumed by:**
- App (ContentView wires `FirebaseAuthenticationClient` + `CloudUserProfileRepository` into `DefaultAuthenticationFeatureFactory`)
- Any future feature needing auth state can import `AuthenticationCapabilityInterface` for the `AuthenticationClient` protocol and `AuthUser` model

### Key FOAA Pattern: Feature Depends on Capability Interface

```swift
// AuthenticationFeature/Project.swift — depends on Capability Interface, NEVER Implementation
.project(target: "AuthenticationCapabilityInterface", path: "../../Capabilities/AuthenticationCapability"),
```

This is the core FOAA pattern for the Capabilities layer: AuthenticationFeature knows about `AuthenticationClient` (the protocol) but not `FirebaseAuthenticationClient` (the implementation). The App layer creates the concrete `FirebaseAuthenticationClient` and passes it to the feature factory.

### Domain Models

**`AuthUser`** (`AuthenticationCapabilityInterface/Sources/AuthUser.swift`)
```swift
public struct AuthUser: Sendable, Equatable, Identifiable {
    public let id: String
    public let email: String?
    public let displayName: String?
    public let isEmailVerified: Bool
}
```
- SDK-agnostic user representation — no Firebase types leak into features
- `Sendable` and `Equatable` for safe async usage and testing assertions

**`AuthenticationError`** (`AuthenticationCapabilityInterface/Sources/AuthenticationError.swift`)
- Pure domain error enum (no `LocalizedError` conformance) with cases: `invalidEmail`, `wrongPassword`, `emailAlreadyInUse`, `weakPassword`, `userNotFound`, `networkError`, `tooManyRequests`, `cancelled`, `unknown(String)`
- Error mapping from Firebase codes to domain cases happens in the Capability Implementation — features only see the clean enum
- **User-facing messages are NOT defined here** — the Capability Interface defines error *types* only. User-facing message mapping lives in `AuthenticationEngine.userMessage(for:)` in the Feature Implementation (see Error UX Pattern below)

**`UserProfile`** (`AuthenticationFeatureInterface/Sources/UserProfile.swift`)
```swift
public struct UserProfile: Codable, Sendable, Equatable, Identifiable {
    public let id: String           // Firebase UID
    public var email: String
    public var displayName: String
    public var photoURL: String?
    public var createdAt: Date
    public var updatedAt: Date
}
```
- Lives in AuthenticationFeature Interface (not Capability) since it's feature-specific
- `Codable` for Firestore serialization via `CloudStorageClient`

**`UserProfileRepository`** (`AuthenticationFeatureInterface/Sources/UserProfileRepository.swift`)
- Protocol for user profile CRUD: `getProfile(userId:)`, `saveProfile(_:)`, `deleteProfile(userId:)`
- Concrete `CloudUserProfileRepository` in Implementation uses `CloudStorageClient` with `"users"` collection
- `FakeUserProfileRepository` in TestSupport for previews and tests

### Protocols & Contracts

**`AuthenticationClient`** (`AuthenticationCapabilityInterface/Sources/AuthenticationClient.swift`)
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
- Lives in the Capability Interface — all auth methods return SDK-agnostic `AuthUser`
- `authStateChanges` provides an `AsyncStream` for reactive auth state observation
- `Sendable` conformance for safe cross-actor usage

**`AuthenticationFeatureFactory`** (`Interface/Sources/AuthenticationFeatureFactory.swift`)
- `func makeRootView() -> AnyView` — creates the authentication flow root UI
- `AnyView` return type enables type erasure across module boundaries
- The App layer calls this to embed the feature

## Implementation Details

### Key Types

**`AuthenticationEngine`** (`Implementation/Sources/AuthenticationEngine.swift`)
- `@Observable @MainActor final class` that manages all authentication UI state
- Receives `any AuthenticationClient` and `any UserProfileRepository` via initializer (protocol-driven DI)
- Properties: `email`, `password`, `confirmPassword`, `isLoading`, `errorMessage`, `passwordResetSent`
- Methods: `validateEmail()`, `signIn()`, `signUp()`, `signInWithGoogle(window:)`, `signInWithApple(credential:nonce:)`, `sendPasswordReset()`, `clearForm()`, `userMessage(for:)`
- `validateEmail()` supports the two-screen sign-in flow by validating email format before navigating to the password screen
- `signUp()` validates password confirmation before calling the client
- All async methods set `isLoading` during operation and capture errors to `errorMessage`

**`DefaultAuthenticationFeatureFactory`** (`Implementation/Sources/DefaultAuthenticationFeatureFactory.swift`)
- Receives `any AuthenticationClient`, `any UserProfileRepository`, and optional `onSkip` closure via DI
- Wraps `AuthenticationRootView` in `AnyView` — all views are internal, not public
- The `onSkip` closure enables anonymous/skip access from the welcome screen

**`AuthenticationRootView`** (`Implementation/Sources/AuthenticationRootView.swift`)
- Internal view — not part of the public API
- Owns a `NavigationStack` with `WelcomeView` as the root
- Uses `navigationDestination(for: AuthDestination.self)` with `.signIn`, `.signUp`, and `.forgotPassword` cases
- Creates and owns the `AuthenticationEngine` via `@State`
- Accepts optional `onSkip` closure for anonymous access
- Preview uses `FakeAuthenticationClient` via `#if canImport(AuthenticationFeatureTestSupport)`

**`WelcomeView`** (`Implementation/Sources/WelcomeView.swift`)
- Welcome/landing screen with branding, social sign-in options, and Skip button
- Uses `@Bindable var engine: AuthenticationEngine` for two-way binding
- Contains `BrandLogoView` (animated brand logo) and `LegalFooterView` (terms/privacy links)
- Accepts optional `onSkip` closure for anonymous access

**`SignInEmailView`** (`Implementation/Sources/SignInEmailView.swift`)
- First screen of the two-screen sign-in flow — email entry only
- Uses `engine.validateEmail()` before navigating to `SignInPasswordView`
- Contains `BrandingHeader`, `DividerWithLabel`, and `SocialSignInSection`

**`SignInPasswordView`** (`Implementation/Sources/SignInPasswordView.swift`)
- Second screen of the two-screen sign-in flow — password entry and submit
- Contains `BrandingHeader` and `SocialSignInSection`
- Navigation link to forgot-password flow

**`SignUpView`** (`Implementation/Sources/SignUpView.swift`)
- Email, password, and confirm password fields
- Uses `@Environment(\.dismiss)` for back navigation
- Disables submit when fields are empty or loading

**`ForgotPasswordView`** (`Implementation/Sources/ForgotPasswordView.swift`)
- Email field with send-reset-link button
- Shows success confirmation when `engine.passwordResetSent` is true
- Shows error banner on failure

**`SocialSignInSection`** (`Implementation/Sources/SocialSignInSection.swift`)
- Reusable section containing the "OR" divider and Google Sign-In button
- Shared across `WelcomeView`, `SignInEmailView`, and `SignInPasswordView`
- Note: Apple Sign-In button removed — requires paid Apple Developer Program for the `com.apple.developer.applesignin` entitlement. The `signInWithApple` protocol method remains in `AuthenticationClient` for future re-enablement.

**`AuthBrandColors`** (`Implementation/Sources/AuthBrandColors.swift`)
- Enum with static brand color definitions (e.g., `brandBlue`) for auth screens

### Data Flow

```
AuthenticationClient (protocol) → async throws → AuthenticationEngine @Observable
                                                        ↓
                    WelcomeView / SignInEmailView / SignInPasswordView
                    / SignUpView / ForgotPasswordView                @Bindable
```

1. `DefaultAuthenticationFeatureFactory` receives `any AuthenticationClient`, `any UserProfileRepository`, and optional `onSkip` closure, then creates `AuthenticationRootView`
2. `AuthenticationRootView` creates `AuthenticationEngine` with the client, stored as `@State`
3. `WelcomeView` is the navigation root — users can sign in, sign up, use social auth, or skip
4. Sign-in uses a two-screen flow: `SignInEmailView` validates email via `engine.validateEmail()`, then navigates to `SignInPasswordView` for password entry
5. Views bind to engine properties via `@Bindable` for two-way form binding
6. User actions (sign in, sign up, etc.) call engine methods which delegate to the client
7. Engine updates `isLoading`, `errorMessage`, and `passwordResetSent` — SwiftUI reacts automatically
8. On successful auth, `authStateChanges` stream yields the new user — the App layer observes this to transition away from auth

### Error UX Pattern

User-facing error messages are mapped in the Feature Implementation, not in the Capability Interface. This follows the FOAA principle that Capability Interfaces define error *types* and Features define error *presentation*.

- `AuthenticationEngine.userMessage(for:)` maps `AuthenticationError` cases to localized, actionable user messages
- `.cancelled` errors are suppressed — no banner shown when the user intentionally cancels sign-in
- Non-`AuthenticationError` types (e.g., profile save failures) receive a generic fallback: "Something went wrong. Please try again."
- `.unknown(String)` never passes the raw associated string to the user
- All messages use `String(localized:bundle:.module)` for localization via the feature's `Localizable.xcstrings`
- `ErrorBanner` is a shared view in `DesignSystem`, not defined in the feature

### TestSupport / Fakes

**`FakeAuthenticationClient`** (`TestSupport/Sources/FakeAuthenticationClient.swift`)
- Configurable `shouldSucceed` flag controls success/failure behavior
- Optional `failureError` parameter overrides the default error thrown per method (enables testing specific error-to-message mappings)
- Provides a `fakeUser` (default: "Test User" with "test@example.com")
- Tracks `currentUser` state and yields to `authStateChanges` continuation
- Each method throws a contextually appropriate error on failure (e.g., `signIn` throws `.wrongPassword`, `signUp` throws `.emailAlreadyInUse`)
- Used in:
  - AuthenticationFeature previews and ExampleApp
  - Unit tests for both engine and client behavior
  - Any future feature needing mock auth state

## Testing Strategy

### Test Cases (SVIBE)

**States:**
- No error initially after engine creation
- Error message set after failed sign-in
- Error message cleared after successful retry
- `passwordResetSent` flag set on successful reset
- All fields reset after `clearForm()`

**Validation:**
- Password confirmation mismatch prevents sign-up and sets error
- All `AuthenticationError` cases have non-nil `errorDescription`
- `AuthUser` equality works by value comparison

**Interactions:**
- `signIn()` delegates to client and clears/sets error appropriately
- `signUp()` validates passwords before calling client
- `signInWithGoogle()` forwards window to client
- `sendPasswordReset()` sets `passwordResetSent` flag on success
- `authStateChanges` stream yields user after sign-in
- `signOut()` clears `currentUser`
- Factory creates view without crashing

**Boundaries:**
- Empty email/password (handled by UI disabling, not engine)
- Success after previous failure (error clearing)
- Fake client success vs. failure modes

**Errors:**
- Each auth method properly captures error to `errorMessage`
- `FakeAuthenticationClient` throws contextually correct errors per method
- Google Sign-In failure sets error message

### What's Tested vs. Not

- **Tested:** AuthenticationEngine state management, FakeAuthenticationClient behavior, AuthenticationError descriptions, AuthUser equality, factory creation, auth state stream behavior
- **Not tested:** Firebase Auth SDK behavior (Firebase's responsibility), SwiftUI rendering, Apple Sign-In nonce generation, UIWindow retrieval

## Cross-Feature Integration

Other features that need to know whether a user is authenticated can depend on `AuthenticationCapabilityInterface` to access the `AuthenticationClient` protocol and `AuthUser` model. The App layer creates one `FirebaseAuthenticationClient` and passes it to both the AuthenticationFeature factory and any other feature factory that needs auth state.

```swift
// Future feature depending on auth state:
// SomeFeature/Project.swift
.project(target: "AuthenticationCapabilityInterface", path: "../../Capabilities/AuthenticationCapability"),

// In the feature's factory:
init(authClient: any AuthenticationClient) { ... }

// Observe auth state:
for await user in authClient.authStateChanges {
    // React to sign-in/sign-out
}
```

The dependency goes through the Capability Interface, not through the AuthenticationFeature itself — maintaining strict FOAA layer separation.

## Known Limitations & Future Work

- **No email verification flow:** `AuthUser.isEmailVerified` is available but no UI prompts the user to verify their email after sign-up.
- **No profile management:** No screen to update display name, change password, or manage linked providers.
- **Apple Sign-In disabled:** Apple Sign-In UI removed because personal development teams don't support the `com.apple.developer.applesignin` entitlement. The `signInWithApple` method remains in the `AuthenticationClient` protocol and `FirebaseAuthenticationClient` for future re-enablement with a paid developer account.
- **No persistent session UI:** The feature handles sign-in flows but the App layer is responsible for observing `authStateChanges` and switching between auth and main content.
- **No account deletion:** Apple requires apps with account creation to support account deletion.
- **Firebase SDK size:** Firebase Auth and Google Sign-In add significant binary size. The Capability layer means this cost is isolated and can be evaluated independently.
