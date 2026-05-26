# Tuist Engineering Guide

This document is the authoritative reference for Feature Oriented Application Architecture (FOAA) and Tuist usage in this project. It covers the 4-layer module hierarchy, code generation via scaffold templates, and the patterns that keep features isolated, testable, and independently buildable.

---

## Getting Started

### Prerequisites

- **macOS** with **Xcode 26+** (iOS 26.0 SDK)
- **mise** (tool version manager): `curl https://mise.run | sh` or `brew install mise`

### First-Time Setup

```bash
# Install the pinned Tuist version from mise.toml
mise install

# Verify
tuist version   # Should print the version pinned in mise.toml

# Generate the Xcode workspace from Tuist manifests
tuist generate

# Open in Xcode
open Sample.xcworkspace
```

> **Never hand-edit** `.xcodeproj` or `.xcworkspace` files. They are generated artifacts. All project structure, targets, dependencies, and settings are defined in Tuist manifests (`Project.swift`, `Tuist.swift`, helpers, and templates).

### Opening the Project in Xcode

Tuist generates a **`.xcworkspace`** (not a standalone `.xcodeproj`). Always open the workspace:

```bash
# Generate and open in one step
tuist generate

# Or generate without opening, then open manually
tuist generate --no-open
open Sample.xcworkspace
```

Key differences from a normal Xcode project:

- **Open `.xcworkspace`, not `.xcodeproj`.** The workspace contains all feature, capability, and foundation modules plus external dependencies. Opening a single `.xcodeproj` would be missing its dependencies.
- **Regenerate when manifests change.** If you (or Claude Code) modify any `Project.swift`, `Tuist/Package.swift`, or `ProjectDescriptionHelpers/`, run `tuist generate` again. The Xcode project files will be recreated.
- **No need to regenerate for source file changes.** Because this project uses `buildableFolders`, adding or removing `.swift` files in existing directories is picked up automatically by Xcode — no regeneration needed.
- **Run `tuist install` before first generation** (or when external dependencies change). This fetches packages declared in `Tuist/Package.swift`. Without it, `tuist generate` will fail with "external dependencies not found."
- **Edit source in Xcode or any editor.** You can write Swift code in VS Code, Cursor, or any editor. Xcode is only needed for building, running on device/simulator, and debugging. Use `tuist build` and `tuist test` from the CLI if you prefer not to open Xcode at all.

---

## 4-Layer Architecture

Dependencies flow **strictly downward**. No layer may depend on a layer above it. Features never depend on other features' implementations — only their Interfaces.

```
┌─────────────────────────────────────────────────────┐
│                    App (Sample)                   │
│  Composition, dependency wiring, lifecycle,          │
│  navigation bootstrapping                            │
├─────────────────────────────────────────────────────┤
│                      Features                        │
│  AuthenticationFeature, ...                          │
│  Each feature owns: Interface, Implementation,       │
│  TestSupport, Tests, ExampleApp                      │
├─────────────────────────────────────────────────────┤
│                    Capabilities                       │
│  NetworkCapability, TelemetryCapability, ...          │
│  Protocol wrappers isolating 3rd-party SDKs          │
│  behind testable interfaces                          │
├─────────────────────────────────────────────────────┤
│                     Foundation                        │
│  CommonFoundation, DesignSystem                       │
│  Shared utilities, UI components, core types         │
└─────────────────────────────────────────────────────┘
```

### Dependency Direction Rules

| From | May depend on | Must NOT depend on |
|------|--------------|-------------------|
| **App** | Feature Implementations (for wiring), Capability Implementations, Foundation | — |
| **Feature Implementation** | Own Interface, other Feature **Interfaces**, Capability **Interfaces**, Foundation | Other Feature Implementations, Capability Implementations |
| **Feature Interface** | Nothing (zero internal deps, only Apple frameworks) | Everything |
| **Capability Implementation** | Own Interface, the 3rd-party SDK it wraps, Foundation | Features, other Capabilities |
| **Capability Interface** | Nothing (zero internal deps) | Everything |
| **Foundation** | Other Foundation modules | Features, Capabilities |

### Cross-Feature Communication

Features collaborate **only through Interface protocols**. A feature that needs another feature's protocol depends on the other feature's Interface module — never the Implementation. The App layer wires the concrete implementations and passes them to features via their factories.

---

## Feature Module Anatomy

Every feature is a self-contained Tuist project with **5 targets**. Running `tuist scaffold feature --name X` generates the entire structure in one command, ensuring consistency across all features.

```
Features/X/
├── Project.swift                    # Self-contained Tuist manifest (5 targets)
├── Interface/Sources/               # XInterface target
│   ├── X.swift                      # Version enum (public API surface)
│   ├── XFactory.swift               # Factory protocol
│   └── {DomainProtocol}.swift       # Domain protocols (e.g., ItemRepository)
├── Implementation/Sources/          # X target
│   ├── DefaultXFactory.swift        # Concrete factory
│   ├── {View}.swift                 # SwiftUI views (internal)
│   └── {ConcreteImpl}.swift         # Protocol implementations
├── TestSupport/Sources/             # XTestSupport target
│   └── Fake{Protocol}.swift         # Fake implementations
├── Tests/Sources/                   # XTests target
│   └── XTests.swift                 # Swift Testing unit tests
└── ExampleApp/Sources/              # XExampleApp target
    └── XExampleApp.swift            # Standalone @main app
```

### Target Purposes

#### Interface (`XInterface`)
- **Dependencies:** None (zero internal dependencies, only Apple frameworks)
- **Contains:** Public protocols (factory, repository, engine), domain models, version enum
- **Purpose:** The contract. Everything else depends on this. Because it has no dependencies, it compiles instantly and can be consumed by any module without pulling in implementation details.

#### Implementation (`X`)
- **Dependencies:** Own Interface, TestSupport (for previews), Foundation modules, Capability Interfaces
- **Contains:** Concrete types, SwiftUI views, view models, real service implementations
- **Uses:** `@_exported import XInterface` so consumers importing the Implementation automatically get the Interface types too
- **Purpose:** The real code. Views are internal (not public) — hidden behind the factory. Only the factory and its concrete dependencies are public.

#### TestSupport (`XTestSupport`)
- **Dependencies:** Own Interface only
- **Contains:** Fake implementations of Interface protocols (e.g., `FakeItemRepository`)
- **Purpose:** Provides test doubles usable in three contexts:
  1. **SwiftUI `#Preview`s** — previews use fakes via `#if canImport(XTestSupport)`
  2. **ExampleApps** — standalone apps run with fake data, no real backends needed
  3. **Unit tests** — tests inject fakes instead of real HealthKit/network/persistence
  4. **Other features** — one feature's ExampleApp can import another feature's TestSupport for its fakes

#### Tests (`XTests`)
- **Dependencies:** Interface, Implementation, TestSupport
- **Contains:** Swift Testing unit tests (`@Test` functions in structs)
- **Purpose:** Verify feature behavior using fakes. Tests run fast without device dependencies.

#### ExampleApp (`XExampleApp`)
- **Dependencies:** Implementation, Interface, TestSupport
- **Contains:** A standalone `@main` app demonstrating the feature in isolation
- **Purpose:** Rapid development and visual testing. Run just this app to iterate on a single feature without building the entire project.

### Buildable Folders

Tuist uses `buildableFolders` to map filesystem directories to targets. Each target's sources come from a specific folder:

```swift
.target(
    name: "MyFeatureInterface",
    buildableFolders: [
        "Interface/Sources",
        // "Interface/Resources",
    ],
    dependencies: []
)
```

This means `Features/MyFeature/Interface/Sources/` is the source root for the `MyFeatureInterface` target. Uncomment the Resources line when a target needs asset catalogs or other resources.

### The `@_exported import` Pattern

Implementation modules use `@_exported import XInterface` so that consumers importing the Implementation get the Interface types automatically:

```swift
// In DefaultMyFeatureFactory.swift
@_exported import MyFeatureInterface

public struct DefaultMyFeatureFactory: MyFeatureFactory {
    // ...
}
```

This means the App layer can `import MyFeature` and access both `MyFeatureFactory` (from Interface) and `DefaultMyFeatureFactory` (from Implementation) without a separate import.

---

## Capabilities Layer

The Capabilities layer wraps 3rd-party SDKs behind protocol abstractions so that:
- Features never import 3rd-party SDKs directly
- SDK implementations can be swapped without touching feature code
- Features can be tested without real SDK dependencies

### Structure

Each Capability has **2 targets** (simpler than features — no TestSupport, Tests, or ExampleApp):

```
Capabilities/NetworkCapability/
├── Project.swift                     # Tuist manifest (2 targets)
├── Interface/Sources/                # NetworkCapabilityInterface target
│   └── NetworkCapabilityInterface.swift  # Protocol + SDK-agnostic types
└── Implementation/Sources/           # NetworkCapability target
    └── AlamofireNetworkClient.swift  # Concrete wrapper around Alamofire
```

- **Interface** — Protocol and SDK-agnostic domain types. Zero dependencies.
- **Implementation** — Concrete wrapper importing the 3rd-party SDK. Uses `@_exported import` of its Interface.

### When to Create a Capability

**Rule:** Every new 3rd-party SDK must be wrapped in a Capability module before any feature can use it.

1. Add the package to `Tuist/Package.swift`
2. Scaffold: `tuist scaffold capability --name TelemetryCapability`
3. Define the protocol in Interface
4. Implement the SDK wrapper in Implementation
5. Features depend on the Capability **Interface**, never the Implementation
6. The App layer wires the concrete Implementation

### Example: NetworkCapability

```swift
// Interface — no Alamofire import
public protocol NetworkClient: Sendable {
    func perform(_ request: NetworkRequest) async throws -> NetworkResponse
}

// Implementation — wraps Alamofire
import Alamofire
@_exported import NetworkCapabilityInterface

public struct AlamofireNetworkClient: NetworkClient {
    public func perform(_ request: NetworkRequest) async throws -> NetworkResponse {
        // Alamofire implementation
    }
}
```

---

## Foundation Modules

Foundation modules provide shared, non-feature-specific code. They sit at the bottom of the dependency hierarchy — any layer above can depend on them.

### Current Foundation Modules

| Module | Purpose |
|--------|---------|
| **CommonFoundation** | Cross-cutting utilities (string helpers, extensions, etc.) |
| **DesignSystem** | Shared UI components, colors, typography, design tokens |
| **SampleCore** | App-specific core types shared across features (constants, error enums) |

### Creating Foundation Modules

Foundation modules are generated using the `FoundationLibrary` ProjectDescriptionHelper, which auto-creates framework + test target pairs:

```swift
// In root Project.swift
let commonFoundation = FoundationLibrary(name: "CommonFoundation")

let project = Project(
    name: "Sample",
    targets: [
        // ... app target ...
    ]
    + commonFoundation.targets  // Generates CommonFoundation + CommonFoundationTests
)
```

Or scaffold from a template:

```bash
tuist scaffold FoundationLibrary --name MyNewLib
```

### When to Create vs. Extend

- **New Foundation module:** When the code serves a distinct, broadly reusable purpose (e.g., networking utilities, analytics helpers, persistence layer)
- **Extend existing:** When the code logically belongs with existing module code
- **Don't create prematurely:** Only extract shared code once reuse is real and the boundary is clear

---

## ProjectDescriptionHelpers

Helpers at `Tuist/ProjectDescriptionHelpers/` consolidate shared logic across multiple Tuist manifests, eliminating copy-paste and reducing configuration drift.

### FoundationLibrary.swift

Generates framework + unit test target pairs for Foundation modules:

```swift
public struct FoundationLibrary: Sendable {
    public let name: String
    public var bundleIDBase: String = "com.example"

    public var targets: [Target] {
        [
            // Framework target: Foundation/{name}/Sources
            .target(name: name, product: .framework, ...),
            // Unit test target: Foundation/{name}/Tests
            .target(name: "\(name)Tests", product: .unitTests, ...),
        ]
    }
}
```

Usage in root `Project.swift`:

```swift
let commonFoundation = FoundationLibrary(name: "CommonFoundation")
let designSystem = FoundationLibrary(name: "DesignSystem")

// Append to project targets:
+ commonFoundation.targets
+ designSystem.targets
```

### Tag.swift

Metadata tags enable focused generation with `tuist generate --filter`:

```swift
public enum Tag {
    public static let network = "network"
    public static let authentication = "authentication"
}
```

Each target includes its tag via `metadata: .metadata(tags: [Tag.stepCounter])`. This lets developers generate only the targets they're working on, speeding up workspace load times.

### Extending Helpers

When you find yourself repeating the same manifest pattern across modules, extract it into a helper. For example, if Capability modules follow a consistent 2-target pattern, a `CapabilityLibrary` helper could generate Interface + Implementation targets automatically.

---

## Tuist Commands and Workflows

### Essential Commands

```bash
# Generate Xcode workspace from manifests
tuist generate

# Generate only targets matching a filter (uses Tags)
tuist generate --filter authentication

# Build all targets
tuist build

# Run all unit tests (uses the AllTests workspace scheme)
tuist test AllTests

# Run UI tests only
tuist test Sample-UITests

# Scaffold a new feature module (5 targets + Project.swift manifest)
tuist scaffold feature --name WorkoutsFeature

# Scaffold a new capability module (2 targets + Project.swift manifest)
tuist scaffold capability --name TelemetryCapability

# Scaffold a new foundation library
tuist scaffold FoundationLibrary --name Analytics

# Visualize the dependency graph
tuist graph

# Pre-compile stable modules into binaries for faster builds
tuist cache
```

### Development Workflow

1. **Start:** `tuist generate` (or `tuist generate --filter <tag>` for focused work)
2. **Develop:** Edit source files in Xcode. Tuist uses buildable folders, so new files in the right directory are picked up automatically.
3. **Test:** `Cmd+U` in Xcode or `tuist test AllTests` from CLI
4. **New feature:** `tuist scaffold feature --name X`, then `tuist generate` to pick it up
5. **New dependency:** Add to `Tuist/Package.swift`, create a Capability module, `tuist generate`

### Workspace.swift and Test Execution

Tuist's auto-generated workspace scheme does **not** automatically include unit test targets in its test action. To ensure all tests run, we maintain an explicit `AllTests` scheme in `Workspace.swift` that lists every unit test target.

**Why:** Tuist generates per-target schemes for each framework and app, but these per-target schemes have empty test actions. The auto-generated workspace scheme only includes test targets that are direct dependencies of the app target (typically just UI tests). Feature, capability, and foundation unit tests are silently skipped unless explicitly listed.

**Rule:** When adding a new module with tests, you **must** add its test target to `Workspace.swift`:

```swift
// In Workspace.swift — AllTests scheme testAction
.testableTarget(target: .project(path: "Features/MyFeature", target: "MyFeatureTests")),
// For capabilities:
.testableTarget(target: .project(path: "Capabilities/MyCapability", target: "MyCapabilityTests")),
// For foundation modules (in root project):
.testableTarget(target: .project(path: ".", target: "MyFoundationTests")),
```

**Commands:**
- `tuist test AllTests` — runs all unit tests across all modules
- `tuist test Sample-UITests` — runs UI tests only
- `tuist test` (no scheme) — **do not use** — uses auto-generated scheme that may skip tests

---

## Tuist Cache for Fast Builds

`tuist cache` pre-compiles modules into binary frameworks. When you next run `tuist generate`, Tuist links the cached binaries instead of compiling from source — dramatically reducing build times.

### Best Candidates for Caching

- **Foundation modules** (CommonFoundation, DesignSystem) — rarely change
- **Capability Interfaces** — pure protocol definitions, very stable
- **Feature Interfaces** — change infrequently once the contract is established

### Workflow

```bash
# Cache all eligible modules
tuist cache

# Generate with cached binaries
tuist generate

# When a cached module's source changes, re-cache
tuist cache
```

### When NOT to Cache

- Modules you're actively developing (you want source-level debugging)
- Implementation modules that change frequently

---

## Templates

Templates at `Tuist/Templates/` define reusable blueprints for code generation. They use [Stencil](https://stencil.fuller.li/) syntax for dynamic content.

### Feature Template (`Tuist/Templates/feature/`)

Generates a complete FOAA feature module:

```bash
tuist scaffold feature --name WorkoutsFeature
```

**Creates:**
- `Features/WorkoutsFeature/Interface/Sources/WorkoutsFeature.swift` — version enum
- `Features/WorkoutsFeature/Interface/Sources/WorkoutsFeatureFactory.swift` — factory protocol
- `Features/WorkoutsFeature/Implementation/Sources/DefaultWorkoutsFeatureFactory.swift` — concrete factory with `@_exported import`
- `Features/WorkoutsFeature/TestSupport/Sources/WorkoutsFeatureTestSupport.swift` — placeholder
- `Features/WorkoutsFeature/ExampleApp/Sources/WorkoutsFeatureExampleApp.swift` — standalone app
- `Features/WorkoutsFeature/Tests/Sources/WorkoutsFeatureTests.swift` — version test
- `Features/WorkoutsFeature/Project.swift` — Tuist manifest (generated from `Project.swift.stencil`)

**Template attributes:**
- `name` (required) — Feature name, e.g., `WorkoutsFeature`
- `bundle-id-base` (optional, default: `com.example`) — Bundle ID prefix

### Capability Template (`Tuist/Templates/capability/`)

Generates a Capability module wrapping a 3rd-party SDK:

```bash
tuist scaffold capability --name TelemetryCapability
```

**Creates:**
- `Capabilities/TelemetryCapability/Interface/Sources/TelemetryCapabilityInterface.swift` — protocol + version enum
- `Capabilities/TelemetryCapability/Implementation/Sources/DefaultTelemetryCapability.swift` — stub implementation
- `Capabilities/TelemetryCapability/Project.swift` — 2-target manifest

### Foundation Library Template (`Tuist/Templates/FoundationLibrary/`)

Generates a Foundation module with Sources + Tests:

```bash
tuist scaffold FoundationLibrary --name Analytics
```

### Stencil Syntax

Templates use Stencil for variable substitution:
- `{{ name }}` — the name attribute value (e.g., `WorkoutsFeature`)
- `{{ name | lowercase }}` — lowercased version (e.g., `workoutsfeature`)
- `{{ bundle-id-base }}` — the bundle ID prefix

Example from `Project.swift.stencil`:
```swift
.target(
    name: "{{ name }}Interface",
    bundleId: "{{ bundle-id-base }}.{{ name | lowercase }}",
    dependencies: []
)
```

---

## Fake Implementations & Conditional TestSupport Dependencies

### The Fakes Pattern

Each feature's TestSupport module provides **fake implementations** of its Interface protocols. These fakes are lightweight, deterministic, and require no real backends:

```swift
// ExampleFeature/TestSupport/Sources/FakeExampleRepository.swift
public struct FakeExampleRepository: ExampleRepository {
    public var items: [Item]

    public init(items: [Item] = []) {
        self.items = items
    }

    public func fetchAll() async throws -> [Item] {
        items
    }
}
```

### Where Fakes Are Used

1. **SwiftUI Previews** — Views use `#if canImport(XTestSupport)` to conditionally import fakes:
   ```swift
   #if canImport(MyFeatureTestSupport)
   import MyFeatureTestSupport
   #Preview {
       MyView(repository: FakeMyRepository())
   }
   #endif
   ```

2. **ExampleApps** — Standalone feature apps run with fakes:
   ```swift
   @main
   struct MyFeatureExampleApp: App {
       var body: some Scene {
           WindowGroup {
               DefaultMyFeatureFactory(repository: FakeMyRepository()).makeRootView()
           }
       }
   }
   ```

3. **Unit Tests** — Tests inject fakes to verify behavior without real dependencies

4. **Cross-Feature ExampleApps** — One feature's ExampleApp can import another feature's TestSupport to get its fakes

### Conditional Dependencies

Implementation targets can conditionally depend on TestSupport libraries using the `includeTestSupport` flag pattern:

```swift
// MyFeature/Project.swift
let includeTestSupport = true

.target(
    name: "MyFeature",
    dependencies: [
        .target(name: "MyFeatureInterface"),
    ] + (includeTestSupport ? [
        .target(name: "MyFeatureTestSupport"),
    ] : [])
)
```

This enables previews with realistic fake data while giving the option to exclude test infrastructure from production builds.

---

## Adding Dependencies

### External Packages

External Swift packages are declared in `Tuist/Package.swift`:

```swift
let package = Package(
    name: "Sample",
    dependencies: [
        .package(url: "https://github.com/Alamofire/Alamofire", from: "5.0.0"),
    ]
)
```

### Wrapping in a Capability

**Rule:** Every external package must be wrapped in a Capability module. Features never import packages directly.

1. Add the package to `Tuist/Package.swift`
2. `tuist scaffold capability --name XCapability`
3. In the Capability's `Project.swift`, add `.external(name: "PackageName")` as a dependency of the Implementation target
4. Define the protocol in the Capability Interface
5. Implement the wrapper in the Capability Implementation
6. Features depend on the Capability **Interface**

### ObjC-Based Dependencies (Firebase, etc.)

Some SDKs (notably Firebase) use ObjC `+load` methods for runtime registration. When wrapping these in Capability modules, the **app target** must also directly link the SDK packages AND include `-ObjC` in `OTHER_LDFLAGS` via target-level settings. Without this, the linker strips "unused" ObjC symbols and the SDK crashes at runtime. See `Docs/firebase-engineering.md` for the full pattern and [Tuist docs on ObjC dependencies](https://docs.tuist.dev/en/guides/features/projects/dependencies#objectivec-dependencies).

### Internal Module Dependencies

Within the same Tuist project:
```swift
.target(name: "CommonFoundation")
```

Across Tuist projects (features referencing other features or capabilities):
```swift
.project(target: "AuthenticationFeatureInterface", path: "../AuthenticationFeature")
```

---

## Repository Pattern

For features that need data persistence, the repository pattern provides a clean abstraction boundary.

### Protocols in Interface

Repository protocols and their domain models live in the feature's Interface module:

```swift
// MyFeatureInterface
public struct Item: Sendable, Identifiable {
    public let id: UUID
    public let name: String
    public let createdDate: Date
}

public protocol ItemRepository: Sendable {
    func fetchAll() async throws -> [Item]
    func save(_ item: Item) async throws
    func delete(_ item: Item) async throws
}
```

### Multiple Concrete Implementations

The Implementation module provides concrete repository implementations. Multiple implementations per protocol are expected:

```swift
// MyFeature Implementation
public final class LocalItemRepository: ItemRepository {
    // SwiftData-backed local storage
}

public final class CloudItemRepository: ItemRepository {
    // CloudKit or Firestore sync implementation
}
```

### Dependency Injection via Factories

The factory receives the repository as a protocol, and the App layer decides which concrete implementation to wire:

```swift
public struct DefaultMyFeatureFactory: MyFeatureFactory {
    private let itemRepository: any ItemRepository

    public init(itemRepository: any ItemRepository) {
        self.itemRepository = itemRepository
    }

    public func makeRootView() -> AnyView {
        AnyView(MyFeatureView(repository: itemRepository))
    }
}
```

---

## Adding Features

### Adding a Real Feature

#### Step 1: Scaffold

```bash
tuist scaffold feature --name WorkoutsFeature
```

This creates `Features/WorkoutsFeature/` with all 5 targets, a `Project.swift` manifest, and starter files. **Always use scaffold — never create feature directories manually.**

#### Step 2: Wire into the app

The scaffold creates the feature module but does **not** register it with the app. You must manually:

1. Add the dependency to the app target in the **root `Project.swift`**:
   ```swift
   .project(target: "WorkoutsFeature", path: "Features/WorkoutsFeature"),
   ```

2. Import and use the factory in **`App/Sources/ContentView.swift`**:
   ```swift
   import WorkoutsFeature

   Tab("Workouts", systemImage: "figure.run") {
       DefaultWorkoutsFeatureFactory().makeRootView()
   }
   ```

3. Regenerate: `tuist generate`

#### Step 3: Register test target in Workspace.swift

**Critical:** Tuist's auto-generated workspace scheme does NOT automatically include unit test targets. You must add your test target to the `AllTests` scheme in `Workspace.swift`:

```swift
// In Workspace.swift — add to the AllTests scheme's testAction
.testableTarget(target: .project(path: "Features/WorkoutsFeature", target: "WorkoutsFeatureTests")),
```

Without this step, `tuist test AllTests` will silently skip your feature's tests.

#### Step 4: Build out the feature

1. **Interface:** Add domain protocols and models (e.g., `WorkoutRepository`, `Workout`)
2. **Implementation:** Add concrete types, views, and the real factory with DI
3. **TestSupport:** Add fakes for each Interface protocol (e.g., `FakeWorkoutRepository`)
4. **Tests:** Add Swift Testing tests using fakes
5. **ExampleApp:** Update to use fakes for standalone development

#### Step 5: Add cross-feature dependencies (if needed)

If your feature needs another feature's protocol:

1. Add the dependency in your feature's `Project.swift`:
   ```swift
   .project(target: "OtherFeatureInterface", path: "../OtherFeature"),
   ```
2. For previews/ExampleApp, also add the other feature's TestSupport:
   ```swift
   .project(target: "OtherFeatureTestSupport", path: "../OtherFeature"),
   ```

**Never depend on another feature's Implementation — only its Interface.**

### Adding a New Capability

```bash
tuist scaffold capability --name TelemetryCapability
```

After scaffolding:

1. Add the external package to `Tuist/Package.swift`
2. Add `.external(name: "PackageName")` to the Implementation target in the capability's `Project.swift`
3. Add `.project(target: "TelemetryCapability", path: "Capabilities/TelemetryCapability")` to the app target in the root `Project.swift`
4. Run `tuist install` then `tuist generate`

### Adding Files to Existing Modules

Because this project uses `buildableFolders`, **no special steps are needed** when adding new `.swift` files to existing directories. Just create the file in the right folder:

| To add... | Create file in... |
|-----------|------------------|
| A new view | `Features/X/Implementation/Sources/MyView.swift` |
| A new protocol | `Features/X/Interface/Sources/MyProtocol.swift` |
| A new fake | `Features/X/TestSupport/Sources/FakeMyProtocol.swift` |
| A new test | `Features/X/Tests/Sources/MyTests.swift` |
| A new utility | `Foundation/CommonFoundation/Sources/MyUtil.swift` |

Xcode picks up the new file automatically. No regeneration needed.

---

## Localization

### String Catalogs Are Module-Local

Each feature module owns its own `Localizable.xcstrings` string catalog. Strings are not shared across modules — a feature's user-facing text lives alongside its views and logic. This keeps features independently localizable and avoids a single monolithic string file.

### Enabling Resources via buildableFolders

To use a string catalog in a target, ensure the `Resources` folder is included in `buildableFolders`:

```swift
.target(
    name: "AuthenticationFeature",
    buildableFolders: [
        "Implementation/Sources",
        "Implementation/Resources",  // Uncomment to include Localizable.xcstrings
    ],
    dependencies: [...]
)
```

Place the `Localizable.xcstrings` file in the target's Resources folder (e.g., `Features/AuthenticationFeature/Implementation/Resources/Localizable.xcstrings`). Xcode picks it up automatically via buildable folders — no regeneration needed.

### Automatic Extraction with English Keys

Use English text as string literals in SwiftUI views. SwiftUI automatically treats these as localization keys, and Xcode's automatic extraction populates the `Localizable.xcstrings` catalog on build:

```swift
// SwiftUI views — English text is both the display value and the key
Text("Welcome Back")
Button("Sign In") { ... }
TextField("Email", text: $engine.email)
```

**Why not camelCase symbol keys?** In a modularized project, each feature's strings live in a framework bundle — not the main app bundle. Using symbol keys (e.g., `Text("signIn")`) requires adding `bundle: .module` to every localization call. Many SwiftUI initializers (`TextField`, `SecureField`) don't accept a `bundle:` parameter for their placeholder text, making symbol keys impractical. English-text keys work naturally with SwiftUI's built-in localization because the string literal serves as both the default display value and the lookup key.

### Non-SwiftUI Contexts

For plain `String` properties (e.g., error messages set in view models), use `String(localized:bundle:.module)` to ensure the correct framework bundle is searched:

```swift
// In an @Observable engine/view model inside a feature module
errorMessage = String(localized: "Passwords do not match.", bundle: .module)
```

Alternatively, for simple error messages that don't need localization, a plain string literal is fine.

### Foundation Modules Can Have Their Own Catalogs

Foundation modules like `DesignSystem` or `CommonFoundation` can include their own `Localizable.xcstrings` if they contain user-facing text (e.g., shared error messages, common button labels). The same pattern applies: uncomment the Resources folder in `buildableFolders` and place the catalog there.

### Translation Workflow

1. **Write English strings** directly in SwiftUI views
2. **Build** the project — Xcode auto-extracts strings into the module's `Localizable.xcstrings`
3. **Translate** into all supported languages in the string catalog
4. **Verify** by switching the simulator language in Xcode scheme settings

When adding new user-facing strings, check which languages the project already supports and provide translations for all of them. If unsure about translations, add the English value and flag the missing translations for review.
