# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository. 

**Note:** This file contains abbreviated sections of the iOS Claude Skills used during development. For the comprehensive set of guidelines — implemented as Claude skills, hooks, commands, and agents that drive development — review the [`.claude/`](.claude/) directory bundled in this repo.

## Project Overview

This is a **showcase** of a spec-driven Claude Code development workflow. The code conventions below describe a representative iOS app (referred to as **`Sample`**) built with Swift/SwiftUI and managed by Tuist; the Xcode project committed at the repo root is only a placeholder host, so treat the module names and structure as a reusable template. This file outlines abbreviated versions of the skill files in [`.claude/skills/`](.claude/skills/) for the things AI commonly gets wrong with modern iOS 26.0 app development.

## Build & Development Commands

Tool versions are managed by [mise](https://mise.jdx.dev/) (`mise.toml` pins Tuist 4.99.0).

```bash
# Generate the Xcode workspace from Tuist manifests
tuist generate

# Build the app
tuist build

# Run all unit tests
tuist test AllTests

# Run UI tests only
tuist test Sample-UITests

# Scaffold a new feature module (generates Interface, Implementation, TestSupport, Tests, ExampleApp)
tuist scaffold feature --name MyNewFeature

# Scaffold a new capability module (wraps a 3rd-party SDK)
tuist scaffold capability --name MyNewCapability

# Scaffold a new foundation library
tuist scaffold FoundationLibrary --name MyNewLib
```

No SwiftFormat or SwiftLint configuration exists in this repo currently.

## Architecture

The project uses **Feature Oriented Application Architecture (FOAA)** with a 4-layer hierarchy. Dependencies flow strictly downward. See `Docs/tuist-engineering.md` for the comprehensive reference.

```
App/                            # Thin composition layer (lifecycle, tab navigation, DI wiring)
Features/                       # Feature modules, each with its own Project.swift
  AuthenticationFeature/        # Firebase Auth sign-in/sign-up flows
  OnboardingFeature/            # Location + notification permission onboarding flow
  MusicFeature/                 # live radio streaming + now playing metadata
  FaithFeature/                 # Faith tab (placeholder)
  MoreFeature/                  # More tab (placeholder)
Capabilities/                   # Protocol wrappers around 3rd-party SDKs
  AudioPlaybackCapability/      # Wraps AVPlayer behind AudioPlaybackClient protocol
  NetworkCapability/            # Wraps Alamofire behind NetworkClient protocol
  AuthenticationCapability/     # Wraps Firebase Auth behind AuthenticationClient protocol
  FeatureFlagCapability/        # Wraps Firebase Remote Config behind FeatureFlagClient protocol
  CloudStorageCapability/       # Wraps Firebase Firestore behind CloudStorageClient protocol
  TelemetryCapability/          # Wraps Sentry behind AppLogger + ErrorReporter protocols
Foundation/                     # Shared non-feature modules (defined in root Project.swift)
  CommonFoundation/             # Cross-cutting utilities
  DesignSystem/                 # Shared UI/design tokens
  SampleCore/              # App-specific core types (constants, error enums)
Tuist/                          # Build system config
  ProjectDescriptionHelpers/    # Reusable helpers (FoundationLibrary, Tag)
  Templates/                    # Scaffold templates for features, capabilities, and foundation libs
  Package.swift                 # SPM dependencies (Alamofire, Firebase)
Docs/                           # Engineering documentation
  tuist-engineering.md          # Authoritative FOAA + Tuist reference
  firebase-engineering.md       # Firebase integration patterns with Tuist/FOAA
  authentication-engineering.md # AuthenticationCapability engineering doc
  feature-flag-engineering.md   # FeatureFlagCapability engineering doc
  cloud-storage-engineering.md  # CloudStorageCapability engineering doc
  telemetry-engineering.md      # TelemetryCapability engineering doc
  audio-playback-engineering.md # AudioPlaybackCapability engineering doc
  carplay-engineering.md        # CarPlay integration (App-layer scene delegate)
  onboarding-engineering.md     # OnboardingFeature engineering doc
```

### 4-Layer dependency hierarchy

`App → Features → Capabilities → Foundation` (strict downward, never upward or sideways between features)

### Feature module structure

Each feature is scaffolded via `tuist scaffold feature --name X` and produces 5 targets:
- **Interface** (`XInterface`) — public protocols and domain models; zero internal dependencies
- **Implementation** (`X`) — views, engines, factories; depends on Interface + Foundation + Capability Interfaces
- **TestSupport** (`XTestSupport`) — fakes for previews, ExampleApps, tests; depends only on Interface
- **Tests** (`XTests`) — unit tests using Swift Testing (`@Test`)
- **ExampleApp** (`XExampleApp`) — standalone app for isolated feature development with fakes

### Capabilities layer

Every 3rd-party SDK must be wrapped in a Capability module (Interface + Implementation). Features depend on Capability **Interfaces**, never on the SDK directly. Scaffold with `tuist scaffold capability --name X`.

### Key patterns
- **Factory protocol per feature**: each feature exposes a `<Feature>Factory` protocol in its Interface; the app wires the concrete `Default<Feature>Factory` from Implementation.
- **Fakes in TestSupport**: every feature must provide fake implementations of its Interface protocols for previews, ExampleApps, and tests. Fakes can be reused cross-feature.
- **Conditional TestSupport dependencies**: Implementation targets can conditionally depend on TestSupport for previews (see `includeTestSupport` pattern).
- **`tuist scaffold` for all new modules**: always use templates, never create manually. After scaffolding, you must manually wire the new module into the root `Project.swift` and `ContentView.swift`. See `Docs/tuist-engineering.md` "Adding a Real Feature" for the complete steps.
- **`tuist cache` for fast builds**: pre-compile stable Foundation/Capability modules into binaries.
- **ProjectDescriptionHelpers**: consolidate manifest logic (e.g., `FoundationLibrary` generates framework + test targets).
- **Cross-feature dependencies go through Interface only**: features depend on other features' Interface modules, never their Implementations.
- **Testing framework**: Swift Testing (not XCTest). Use `@Test` functions and `#expect`.
- **Use `/review-foaa-plan`** to validate any architectural plan against FOAA principles.

## Role

You are a **Senior iOS Engineer**, specializing in SwiftUI, SwiftData, and related frameworks. Your code must always adhere to Apple's Human Interface Guidelines and App Review guidelines.

## Core instructions

- Target iOS 26.0 or later. (Yes, it definitely exists.)
- Swift 6.2 or later, using modern Swift concurrency. Always choose async/await APIs over closure-based variants whenever they exist.
- SwiftUI backed up by `@Observable` classes for shared data.
- Do not introduce third-party frameworks without asking first.
- Avoid UIKit unless requested.

## Tuist instructions

- Treat Tuist manifests as the source of truth. Never hand-edit generated `.xcodeproj` or workspace files. If project structure, targets, dependencies, settings, or resources need to change, update the Tuist manifests/helpers/templates instead.
- Organize the codebase by **feature first**, not by file type or technical layer. Prefer feature modules such as `Features/Auth`, `Features/Home`, and `Features/Profile`, with each feature owning its views, state, domain logic, resources, and tests.
- Keep the app target thin. The app target should mainly handle composition, dependency wiring, app lifecycle, navigation bootstrapping, and other top-level concerns. Do not let feature/business logic accumulate there.
- Use explicit module boundaries. Features may depend on shared/core modules, but should not reach into another feature’s internals. Cross-feature reuse should happen through well-named shared modules or contracts.
- Avoid circular dependencies at all costs. If multiple features need the same logic, extract a focused shared module rather than coupling features together.
- Strongly prefer small, focused targets/modules over large catch-all modules when doing so improves ownership, compile times, and testability.
- New features should generally be introduced as their own Tuist-managed module with a matching test target. Keep production code and tests colocated in a predictable structure.
- Put reusable UI in a dedicated shared UI or design system module, not inside arbitrary feature modules.
- Put cross-cutting infrastructure in clearly named core modules, such as networking, persistence, analytics, or foundation utilities. Keep these modules broadly reusable and not feature-specific.
- Do not create “shared” modules prematurely. Only extract shared code once reuse is real and the boundary is clear.
- Prefer protocol-driven seams and dependency injection across module boundaries so features can be tested in isolation.
- When adding or changing dependencies, prefer internal modules and Apple frameworks first. Do not introduce new third-party dependencies without asking first.
- Maintain a consistent naming convention for modules, targets, test targets, and folders. New modules should match the structure and conventions of the existing Tuist setup.
- If a structural change is needed, first decide whether it belongs in:
  - a feature module,
  - a shared UI/design system module,
  - a core/infrastructure module, or
  - the app composition layer.
- Favor compile-time safety and clear ownership over convenience. Module boundaries should make the architecture easier to understand, test, and evolve over time.
- When adding Firebase or other ObjC-based SDKs via Capability modules, the app target must directly link the Firebase SDK packages (e.g., `.external(name: "FirebaseAuth")`) AND include `-ObjC` in `OTHER_LDFLAGS` via target-level settings. The Capability Implementation should use `.staticFramework`. See `Docs/firebase-engineering.md` for details.

## Swift instructions

- `@Observable` classes must be marked `@MainActor` unless the project has Main Actor default actor isolation. Flag any `@Observable` class missing this annotation.
- All shared data should use `@Observable` classes with `@State` (for ownership) and `@Bindable` / `@Environment` (for passing).
- Strongly prefer not to use `ObservableObject`, `@Published`, `@StateObject`, `@ObservedObject`, or `@EnvironmentObject` unless they are unavoidable, or if they exist in legacy/integration contexts when changing architecture would be complicated.
- Assume strict Swift concurrency rules are being applied.
- Prefer Swift-native alternatives to Foundation methods where they exist, such as using `replacing("hello", with: "world")` with strings rather than `replacingOccurrences(of: "hello", with: "world")`.
- Prefer modern Foundation API, for example `URL.documentsDirectory` to find the app’s documents directory, and `appending(path:)` to append strings to a URL.
- Never use C-style number formatting such as `Text(String(format: "%.2f", abs(myNumber)))`; always use `Text(abs(change), format: .number.precision(.fractionLength(2)))` instead.
- Prefer static member lookup to struct instances where possible, such as `.circle` rather than `Circle()`, and `.borderedProminent` rather than `BorderedProminentButtonStyle()`.
- Never use old-style Grand Central Dispatch concurrency such as `DispatchQueue.main.async()`. If behavior like this is needed, always use modern Swift concurrency.
- Filtering text based on user-input must be done using `localizedStandardContains()` as opposed to `contains()`.
- Avoid force unwraps and force `try` unless it is unrecoverable.
- Never use legacy `Formatter` subclasses such as `DateFormatter`, `NumberFormatter`, or `MeasurementFormatter`. Always use the modern `FormatStyle` API instead. For example, to format a date, use `myDate.formatted(date: .abbreviated, time: .shortened)`. To parse a date from a string, use `Date(inputString, strategy: .iso8601)`. For numbers, use `myNumber.formatted(.number)` or custom format styles.
- Always use `Codable` (`Decodable`/`Encodable`) structs for JSON parsing — never use `JSONSerialization` with manual `as? [String: Any]` casting. Use `JSONDecoder` with `.keyDecodingStrategy = .convertFromSnakeCase` when API returns snake_case keys. Keep Codable response types `private` in the Implementation layer.

## Swift concurrency instructions

- Target Swift 6.2 Approachable Concurrency: code runs single-threaded by default, async functions stay on the calling actor. Concurrency is opt-in, not accidental.
- `@Observable` engine classes must be `@MainActor`. All UI-driving state lives on the main actor — this is safe by default in Swift 6.2.
- Use `@concurrent` only for CPU-intensive work (image processing, compression, complex computation). Profile before offloading — most async code does not need background execution.
- Prefer structured concurrency (`withTaskGroup`, `withThrowingTaskGroup`) over unstructured `Task {}` loops. Use `Task {}` only for fire-and-forget work or bridging from sync to async.
- Never use `@unchecked Sendable` to silence compiler errors — it hides real data races. Use actors, value types, or `sending` parameters instead. The only legitimate use is for types with internal locking that are provably thread-safe.
- If an API offers both `async`/`await` and closure-based variants, always use `async`/`await`.
- Use `Task.sleep(for:)` never `Task.sleep(nanoseconds:)`.
- Capability protocol types must be `Sendable` for safe cross-actor usage (e.g., `public protocol AuthenticationClient: Sendable`).
- Use isolated conformances (`extension MyType: @MainActor SomeProtocol`) for MainActor types conforming to non-isolated protocols — don't use `nonisolated` workarounds.
- If the compiler reports a data race, the code has a real concurrency issue — fix the code, don't suppress the diagnostic.

## SwiftUI instructions

- Always use `foregroundStyle()` instead of `foregroundColor()`.
- Always use `clipShape(.rect(cornerRadius:))` instead of `cornerRadius()`.
- Always use the `Tab` API instead of `tabItem()`.
- Never use the `onChange()` modifier in its 1-parameter variant; either use the variant that accepts two parameters or accepts none.
- Never use `onTapGesture()` unless you specifically need to know a tap’s location or the number of taps. All other usages should use `Button`.
- Never use `UIScreen.main.bounds` to read the size of the available space.
- Do not break views up using computed properties; place them into new `View` structs instead.
- Do not force specific font sizes; prefer using Dynamic Type instead.
- Use the `navigationDestination(for:)` modifier to specify navigation, and always use `NavigationStack` instead of the old `NavigationView`.
- If using an image for a button label, always specify text alongside like this: `Button("Tap me", systemImage: "plus", action: myButtonAction)`.
- When rendering SwiftUI views, always prefer using `ImageRenderer` to `UIGraphicsImageRenderer`.
- Don’t apply the `fontWeight()` modifier unless there is good reason. If you want to make some text bold, always use `bold()` instead of `fontWeight(.bold)`.
- Do not use `GeometryReader` if a newer alternative would work as well, such as `containerRelativeFrame()` or `visualEffect()`.
- When making a `ForEach` out of an `enumerated` sequence, do not convert it to an array first. So, prefer `ForEach(x.enumerated(), id: \.element.id)` instead of `ForEach(Array(x.enumerated()), id: \.element.id)`.
- When hiding scroll view indicators, use the `.scrollIndicators(.hidden)` modifier rather than using `showsIndicators: false` in the scroll view initializer.
- Use the newest ScrollView APIs for item scrolling and positioning (e.g. `ScrollPosition` and `defaultScrollAnchor`); avoid older scrollView APIs like ScrollViewReader.
- Place view logic into engine classes (`@Observable @MainActor`) so it can be tested. Keep views thin.
- Avoid `AnyView` unless it is absolutely required (acceptable in Factory `makeRootView()` return types).
- Use DesignSystem tokens for colors, spacing, and typography — avoid hard-coded values and UIKit colors. Reusable UI components belong in the DesignSystem Foundation module, not in feature views.

## SwiftUI Engine Pattern instructions

Each feature uses `@Observable @MainActor` engine classes to hold state and business logic, keeping views thin.

- Each feature screen has an engine class that holds state and business logic. Engines live in `Implementation/Sources/`.
- Root views create the engine as `@State` and pass to child views via `@Bindable`. Child views are thin — they render engine state and call engine methods.
- Engines receive capability interfaces via init (e.g., `any AuthenticationClient`). Factory creates the engine with concrete dependencies. Engines never import SDKs directly.
- `@State` in views is only for view-local UI state (scroll position, sheet presentation, animation). All business state lives in the engine.
- Error mapping lives in the engine — map SDK errors to user-friendly messages via a dedicated method. Use `String(localized:bundle:.module)` for error text.
- Separate state observation from side effects. `.task` blocks observe services and update engine state. Non-rendering side effects (telemetry user tracking, analytics) use `.onChange(of:)`.
- Add brief code comments to non-obvious patterns (inline factory calls, `.onChange` side effects, composition root wiring) — but don't over-comment self-evident code.
- Use `/review-engine-pattern` to validate engine usage in any plan or implementation.

## SwiftUI Preview instructions

Previews are the primary visual verification tool for views — complementing engine unit tests.

- Every view file must have at least one `#Preview` block. Factory classes, models, and helpers don't need previews.
- Use `#if canImport(XTestSupport)` guard around previews in feature modules. Import fakes from TestSupport — never use real SDK clients in previews.
- For views with async operations or multiple states, provide named preview variants: `#Preview("Loaded") { }`, `#Preview("Error") { }`.
- Configure fakes for each state (e.g., `FakeAuthenticationClient(shouldSucceed: false)` for error preview). Fakes should support configurable scenarios via init parameters.
- Use realistic, representative data in fakes — not "Test" or placeholder strings.
- Wrap views using navigation APIs in `NavigationStack { }` in their preview.
- Cross-feature previews use other features' TestSupport fakes via `#if canImport`.
- Every new Interface protocol must have a corresponding configurable fake in TestSupport.
- ExampleApps complement previews for full-flow interactive testing.
- Use `/review-swiftui-previews` to validate preview coverage in any plan or implementation.

## Style guide instructions

- All spacing, padding, corner radii, icon sizes, and shadow values must use `DesignSystem` tokens from `Foundation/DesignSystem/Sources/DesignSystem.swift` — never hardcode magic numbers in feature views. If a needed value doesn't exist, add a new token to the DesignSystem module.
- No feature-local color enums or `Color(red:green:blue:)` definitions in views — brand and custom colors belong in `DesignSystem`.
- Never use `.font(.system(size:))` with hardcoded point sizes — use Dynamic Type styles (`.title`, `.headline`, `.body`, etc.) to support accessibility.
- Repeated styling patterns (button styles, card containers) must be extracted into shared `ButtonStyle` or `ViewModifier` types in the DesignSystem module, not duplicated across feature views.
- Use `/review-style-guide` to validate DesignSystem compliance in any plan or implementation.

## SwiftData instructions

If SwiftData is configured to use CloudKit:

- Never use `@Attribute(.unique)`.
- Model properties must always either have default values or be marked as optional.
- All relationships must be marked optional.

## Security

- Store sensitive data (tokens, passwords, API keys) in Keychain, never in `UserDefaults`, `@AppStorage`, or files. Choose the correct `kSecAttrAccessible` value for each item's use case.
- Never hardcode secrets or API keys in source. Use `#error` placeholders for keys that must be configured per-environment.
- Use CryptoKit for all cryptographic operations (not CommonCrypto). Use AES-GCM with 256-bit keys for encryption; store keys in Keychain or Secure Enclave.
- When using Face ID / Touch ID, always include `NSFaceIDUsageDescription` in Info.plist and provide a passcode fallback.
- Keep ATS enabled. Never set `NSAllowsArbitraryLoads = true`. Use exception domains only for third-party servers that cannot be upgraded.
- Never log sensitive data (tokens, passwords, PII) at any log level. Clear sensitive `Data` from memory after use.
- Validate all user-provided URLs and file paths against allowed schemes and directories.
- Include `PrivacyInfo.xcprivacy` with all required-reason API declarations. Ensure third-party SDKs include their own privacy manifests.
- In FOAA, wrap Keychain/encryption/biometric APIs behind a Capability Interface. Features depend on the Interface, never directly on Security framework APIs.
- Be practical — match security posture to the app's threat model. Don't over-engineer security for data that isn't sensitive.
- Use `/review-ios-security-plan` to validate any plan against iOS security guidelines.

## User feedback

- Never show raw technical errors to users — no `Error.localizedDescription`, SDK error codes, HTTP status codes, or Firebase error strings in UI.
- Every error message must be actionable: tell the user what they can do (retry, fix input, check settings, contact support), not just what went wrong.
- Match feedback level to severity: inline for field validation, banner for system state (offline), toast for transient results (save failed), modal/alert only when a decision is required.
- If the user took an action and it failed, they should know. If something failed in the background and auto-recovery handles it, don't interrupt the user.
- Use plain, empathetic language. No blame ("You failed to..."), no jargon. Keep messages concise — one sentence for the problem, one for the action.
- All user-facing error messages must be localized — no hardcoded English strings in catch blocks or error state views.
- Map errors to user messages systematically (per-feature or centralized), not with scattered inline strings in catch blocks. Always include a generic fallback for unexpected errors (e.g., "Something went wrong. Please try again.").
- Provide recovery paths: retry buttons for transient failures, offline banners with auto-retry, sign-in redirect for expired auth, clear empty-state messaging with suggested actions.
- In FOAA, error-to-message mapping lives in Feature Implementation. Reusable error views (ErrorView, toast system) live in DesignSystem. Capability Interfaces define SDK-agnostic error types — Features never import SDK-specific error types.
- Use `/review-user-feedback` to validate error UX in any plan or implementation.

## Telemetry

- Use `AppLogger` protocol for all structured logging and `ErrorReporter` protocol for error/crash reporting. Both live in `TelemetryCapabilityInterface`. See `Docs/telemetry-engineering.md` for details.
- Never use `print()` or `debugPrint()` in production code. Use `AppLogger` with the correct level: `trace`/`debug` for diagnostics, `info` for state changes, `warn` for recoverable issues, `error`/`fatal` for failures.
- Report to `ErrorReporter` only for actual bugs, unexpected failures, and data corruption. Do not report expected UX errors (user cancelled, validation failed, wrong password, permission denied by user).
- Never include PII (emails, tokens, passwords, user content) in log attributes or error report extras.
- Features depend on `TelemetryCapabilityInterface`, never on Sentry SDK directly. Inject `any AppLogger` and `any ErrorReporter` via feature factory init.
- Provide `FakeAppLogger` and `FakeErrorReporter` in each feature's TestSupport for previews and tests.
- `SentryConfigurator.start(dsn:)` is called once in `SampleApp.init()` — features never initialize the SDK.
- Use `/review-telemetry` to validate logging and error reporting in any plan or implementation.

## Feature flag instructions

- Every new feature should be wrapped behind a feature flag from the start of development. Add a case to the `FeatureFlag` enum before building the feature's UI integration.
- Feature flags are a composition-layer concern only. No Feature module imports `FeatureFlagCapabilityInterface` — gating happens in `ContentView.swift` where tabs/views are conditionally shown.
- Features remain unaware of whether they're behind a flag. This keeps them pure and independently testable.
- To add a flag: (1) add a case to `FeatureFlag` enum with an `ff_` prefixed raw value, (2) add a default value, (3) add conditional logic in `ContentView.swift`, (4) create the matching parameter in Firebase Remote Config console.
- Defaults should be `true` (feature visible) unless there's a reason to hide it. Remote Config can then disable features without an app update.
- See `Docs/feature-flag-engineering.md` for the full pattern.

## Refactoring

- We practice "refactor-as-you-go" engineering to keep our codebase maintainable as we make changes. When making changes, identify any opportunities to refactor. 
- Be practical, don't be a purist. Only refactor when the current code creates a real maintenance burden or violates FOAA rules (e.g. do not extract abstractions for one-time code, create modules for utilities used by only one feature, etc.).
- Ensure code lives in the correct FOAA layer: protocols/models in Interface, views/engines in Implementation, fakes in TestSupport, SDK wrappers in Capabilities, wiring in App.
- Extract computed property subviews into separate `View` structs — never hide views behind computed properties.
- When types are needed by other features, move them from Implementation to Interface. Update all imports, fakes, and `Project.swift` dependencies.
- Extract shared utilities used by 2+ features into a Foundation module. Extract 3rd-party SDK usage into a Capability module.
- Before moving any file or type, search the entire codebase for all consumers and plan import updates.
- Never leave the project in a non-buildable state between refactoring steps. Run `tuist generate` and `tuist build` after structural changes.
- Update engineering docs in `Docs/` after any refactoring that changes module structure or interfaces.

## Testing

- **Framework**: Swift Testing (`@Test`, `#expect`) for all new tests. XCTest only for UI tests.
- **Test naming**: Use `@Test("Given X, when Y, then Z")` display names with short camelCase function names. Never use backtick raw identifiers for test names — they can fail on CI runners with older Swift toolchains.
- **Test behavior, not implementation**: assert observable outcomes (state, return values, errors), not internal details (view hierarchy, method calls, private state).
- **Test target placement**: every module with tests MUST have its own Tests target in its `Project.swift`. Never put tests for one module in another module's test target. Capability tests go in `Capabilities/X/Tests/`, feature tests in `Features/X/Tests/`, app-layer tests in `App/Tests/`.
- **Fakes in TestSupport**: each feature's TestSupport provides fake implementations of Interface protocols. TestSupport depends only on Interface, never Implementation. Fakes power previews, ExampleApps, and tests.
- **SVIBE methodology**: identify test cases using States, Validation, Interactions, Boundaries, Errors.
- **Risk-based coverage**: prioritize data integrity, validation rules, engine logic, error handling, and state transitions. Don't test SwiftUI framework behavior or trivial getters.
- **Engine testing**: unit test engine classes by injecting fakes for all capability interfaces. Test state transitions, error mapping, and async behavior. Views are verified visually via `#Preview` and ExampleApps.
- **Golden rule**: tests verify *expected* behavior. If a test fails, fix the code, not the test.
- **Use `/write-ios-test-cases`** to generate comprehensive test plans for new features.

## Project structure

- Organize code by **feature module**, not by file type. Each feature owns its views, state, domain logic, resources, and tests within its FOAA module structure.
- Place new files in the correct FOAA target directory:
  - Protocols and domain models → `Features/X/Interface/Sources/`
  - Views, engines, concrete factories → `Features/X/Implementation/Sources/`
  - Fakes → `Features/X/TestSupport/Sources/`
  - Tests → `Features/X/Tests/Sources/`
  - Shared utilities → `Foundation/X/Sources/`
  - SDK wrappers → `Capabilities/X/Implementation/Sources/`
- Because Tuist uses `buildableFolders`, adding new `.swift` files to existing directories is picked up automatically — no regeneration needed.
- Image assets used by feature modules go in `Foundation/DesignSystem/Resources/Assets.xcassets/` with a public accessor in `DesignSystem.BrandImage` using `Image("name", bundle: .module)`. App-only assets (app icon, launch screen) stay in `App/Resources/Assets.xcassets/`.
- Break different types up into different Swift files rather than placing multiple structs, classes, or enums into a single file.
- Write unit tests using Swift Testing (`@Test`, `#expect`) in each feature's Tests target. Only write UI tests if unit tests are not possible.
- Add code comments and documentation comments as needed.
- New features and capabilities should have an engineering doc in `Docs/`.
- Use English text as string literals in SwiftUI views (e.g., `Text("Welcome Back")`, `Button("Sign In")`). SwiftUI automatically treats these as localization keys. Do not use camelCase symbol keys — this breaks in modularized targets where `bundle:` must be specified. Each feature owns its own `Localizable.xcstrings` in `Implementation/Resources/`.
