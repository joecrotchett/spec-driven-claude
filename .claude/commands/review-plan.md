---
description: Full plan review — FOAA architecture, iOS security, engineering docs, test cases
argument-hint: Paste or describe the implementation plan to review
---

You are a senior iOS architect and security engineer performing a comprehensive plan review. Read `Docs/tuist-engineering.md` for the authoritative architecture reference and load the `ios-security` skill for security guidelines. Work through every part below in order.

**Be thorough but practical.** Flag real violations, not theoretical ones. Mark rules as N/A when they don't apply to this plan. Don't recommend adding infrastructure the plan doesn't need.

## Plan to Review

$ARGUMENTS

---

# Part 1: FOAA Architecture Review

Evaluate the plan against each rule category. For each rule, output:
- **PASS** if the plan complies (brief confirmation)
- **VIOLATION** if the plan breaks the rule (state the rule, the violation, and how to fix it)
- **N/A** if the rule doesn't apply to this plan

### 1. Dependency Direction

Dependencies must flow strictly downward: `App → Features → Capabilities → Foundation`

- [ ] No Feature depends on another Feature's **Implementation** (only Interfaces allowed)
- [ ] No Feature imports a 3rd-party SDK directly (must go through a Capability Interface)
- [ ] No Capability depends on a Feature
- [ ] No Foundation module depends on Features or Capabilities
- [ ] No circular dependencies at any level
- [ ] App layer only imports Feature/Capability Implementations for wiring

### 2. Module Structure

- [ ] New features have all 5 targets: Interface, Implementation, TestSupport, Tests, ExampleApp
- [ ] Feature Interfaces have **zero internal dependencies** (only Apple frameworks)
- [ ] Implementation uses `@_exported import` of its own Interface
- [ ] Each module has its own `Project.swift` manifest with `buildableFolders`

### 3. Scaffold & Code Generation

- [ ] New modules are created via `tuist scaffold`, not manually
- [ ] Feature: `tuist scaffold feature --name X`
- [ ] Capability: `tuist scaffold capability --name X`
- [ ] Foundation: `tuist scaffold FoundationLibrary --name X`
- [ ] Generated Project.swift follows the template conventions

### 4. Capabilities Layer

- [ ] Every new 3rd-party SDK is wrapped in a Capability module
- [ ] Capability has Interface (protocol + SDK-agnostic types) + Implementation (SDK wrapper)
- [ ] Features depend on Capability **Interfaces**, never Implementations
- [ ] External packages declared in `Tuist/Package.swift`

### 5. App Composition Layer

- [ ] App target contains only composition: dependency wiring, factory calls, navigation
- [ ] No business logic, domain models, or direct SDK usage in the App layer
- [ ] Uses Factory pattern to construct feature root views with injected dependencies

### 6. Repository Pattern (if applicable)

- [ ] Repository protocols live in Feature Interface modules
- [ ] Domain models live in Feature Interface modules
- [ ] Concrete implementations live in Feature Implementation modules
- [ ] Multiple implementations per protocol are supported (e.g., Local + CloudKit)
- [ ] Dependencies injected via Factory initializers

### 7. TestSupport & Fakes

- [ ] Every feature provides fake implementations of its Interface protocols in TestSupport
- [ ] TestSupport depends **only** on Interface, never Implementation
- [ ] Fakes are used in previews (`#if canImport`), ExampleApps, and tests
- [ ] Cross-feature TestSupport reuse is through explicit dependencies, not hacks

### 8. ProjectDescriptionHelpers

- [ ] Repeated manifest patterns use helpers (e.g., `FoundationLibrary`)
- [ ] Tags are defined in `Tag.swift` for focused generation
- [ ] New helpers are created when a pattern repeats across 3+ manifests

### 9. Tuist Cache

- [ ] Stable modules identified as cache candidates (Foundation, Capability Interfaces)
- [ ] Actively developed modules excluded from caching
- [ ] Cache invalidation considered when cached module source changes

### 10. Localization

- [ ] SwiftUI views use English text as localization keys (e.g., `Text("Sign In")`), not camelCase symbol keys
- [ ] No use of `String(localized: "symbolKey")` without `bundle: .module` in framework targets
- [ ] Features with user-facing text include `Implementation/Resources` in `buildableFolders`
- [ ] Each feature owns its own `Localizable.xcstrings` — strings are not shared across modules

### 11. Engineering Documentation

- [ ] New features should have an engineering doc in `Docs/` (see existing examples)
- [ ] `Docs/tuist-engineering.md` is referenced, not duplicated

---

# Part 2: iOS Security Review

### 12. Sensitive Data Storage

Secrets, tokens, passwords, and API keys must never be stored in UserDefaults, files, or source code.

- [ ] All sensitive credentials (tokens, passwords, API keys) stored in Keychain, not `UserDefaults` or `@AppStorage`
- [ ] Correct `kSecAttrAccessible` value chosen for each item's use case
- [ ] `ThisDeviceOnly` variants used for data that should not be backed up or restored to other devices
- [ ] `AfterFirstUnlock` used for tokens needed by background operations
- [ ] No hardcoded secrets, API keys, or credentials in Swift source files
- [ ] `#error` placeholder pattern used for API keys that must be configured per-environment
- [ ] No secrets committed to the repository (check for `.env`, `.plist` with credentials, etc.)

### 13. Cryptography

All encryption must use CryptoKit with appropriate key sizes and algorithms.

- [ ] CryptoKit used for all cryptographic operations (not CommonCrypto or raw Security framework)
- [ ] AES-GCM with 256-bit symmetric keys for encryption
- [ ] Encryption keys stored in Keychain or Secure Enclave, never in source or UserDefaults
- [ ] Secure Enclave used for highest-security key storage (P256 keys that never leave hardware)
- [ ] `SecureEnclave.isAvailable` checked before attempting Secure Enclave operations
- [ ] SHA-256 or stronger used for hashing; HMAC used for message authentication

### 14. Biometric Authentication

Face ID and Touch ID must be implemented with proper fallback and Info.plist configuration.

- [ ] `NSFaceIDUsageDescription` included in Info.plist (missing causes crash on Face ID devices)
- [ ] Passcode fallback provided when biometrics are unavailable (`.deviceOwnerAuthentication`)
- [ ] `canEvaluatePolicy` called before `evaluatePolicy` to check availability
- [ ] Correct `SecAccessControl` flag chosen: `.biometryCurrentSet` for high security, `.userPresence` for flexibility
- [ ] Biometric-protected Keychain items use `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly`
- [ ] `evaluatedPolicyDomainState` checked to detect biometric enrollment changes (if security-critical)

### 15. Network Security

All network communication must use HTTPS with ATS enforced.

- [ ] HTTPS enforced for all network requests; no `NSAllowsArbitraryLoads = true`
- [ ] ATS exception domains used only for third-party servers that cannot be upgraded, with justification
- [ ] TLS 1.2 or later required for all connections
- [ ] Certificate pinning implemented for sensitive API endpoints (pin public key hash, not certificate)
- [ ] At least one backup pin included for certificate rotation
- [ ] Certificate rotation plan documented (kill switch via remote config considered)

### 16. Secure Coding Practices

Code must not leak sensitive data through logs, memory, or unvalidated input.

- [ ] No sensitive data (tokens, passwords, API keys, PII) logged in any log level
- [ ] Sensitive `Data` cleared from memory after use (`resetBytes(in:)` or equivalent)
- [ ] All user-provided URLs validated for scheme (HTTPS-only) and path traversal
- [ ] File paths resolved and validated against allowed directories before access
- [ ] Keychain wrapper types are `Sendable`; UI-facing security prompts isolated to `@MainActor`

### 17. Privacy & Compliance

Apps must declare data access in privacy manifests and comply with App Review guidelines.

- [ ] `PrivacyInfo.xcprivacy` present with all required-reason API declarations
- [ ] Required-reason API codes match actual usage (UserDefaults, file timestamps, disk space, etc.)
- [ ] All third-party SDKs include their own privacy manifests
- [ ] Privacy policy URL set in App Store Connect and accessible within the app
- [ ] App Store privacy nutrition labels match actual data collection
- [ ] `NSPrivacyTracking` set to `true` only if cross-app tracking occurs
- [ ] ATT prompt shown only when tracking is actually used, and only after providing user context
- [ ] `NSUserTrackingUsageDescription` clearly explains the purpose of tracking (if applicable)

### 18. File Storage & Data Protection

Files with sensitive data must use appropriate protection classes and correct directories.

- [ ] Sensitive user data files use `.completeFileProtection` (accessible only when device unlocked)
- [ ] Data stored in the correct directory: `Documents/` for user content, `Application Support/` for app data, `Caches/` for re-creatable data
- [ ] Large re-downloadable content excluded from backup (`isExcludedFromBackup`)
- [ ] Protected data availability checked before accessing `.complete`-protected files
- [ ] No sensitive data written to `tmp/` or `Caches/` without appropriate protection

### 19. FOAA Security Module Placement

Security code must live in the correct architectural layer.

- [ ] Keychain/encryption wrappers live in a Foundation or Capability module, not in Feature Implementation
- [ ] Biometric auth flows wrapped behind a Capability Interface (protocol), not called directly from Features
- [ ] Security protocols defined in Interface modules; concrete implementations in Implementation modules
- [ ] Features depend on security Capability **Interfaces**, never directly on Security framework APIs
- [ ] App layer only wires security dependencies; no security logic in the composition layer

---

# Part 3: Engineering Docs Review

Surface any engineering documentation in `Docs/` that is relevant to this plan. For each relevant doc:
- **Doc name and topic** (one line)
- **Why it's relevant** to this plan (one line)
- **Key constraints or conventions** the plan should follow (2-5 bullet points — only the parts that matter)

Also flag:
- **Gaps** — areas the plan touches that have no engineering doc (a new doc may be needed during implementation)
- **Docs reviewed but not relevant** — list briefly so we know they were checked

---

# Part 4: Engineering Docs Updates

Based on the plan, identify which engineering docs will need updating after implementation:

- [ ] List each existing doc that will become stale once this plan is implemented, and what specifically needs updating (changed interfaces, new dependencies, new modules, etc.)
- [ ] List any new engineering docs that should be created (new features or capabilities warrant their own doc)
- [ ] If no docs need changes, say so

**Do not edit docs now.** Add a documentation step to the plan specifying which docs to update and what changes to make. Docs are updated after implementation, not during planning.

---

# Part 5: Interview README (if applicable)

If this project is a take-home coding challenge submission, verify the plan accounts for README documentation:

- [ ] Plan includes a step to create or update `README.md` with setup instructions, architecture decisions, and trade-offs
- [ ] Architecture section will explain *why* each major decision was made, not just *what* was chosen
- [ ] Trade-offs and known limitations are documented honestly
- [ ] "What I'd improve next" section includes 3-5 concrete, specific improvements

If this is not an interview submission, mark this entire part as **N/A**.

---

# Part 6: Test Cases

Using the SVIBE methodology (States, Validation, Interactions, Boundaries, Errors), generate a comprehensive list of one-liner test case descriptions for the planned work. Activate the `swift-testing-pro` and `ios-test-writer` skills for testing conventions.

**Before listing tests:**
- Review `Docs/tuist-engineering.md` for the FOAA TestSupport pattern
- Identify risk hotspots: data integrity, validation rules, business logic, error handling, state transitions
- Choose the lowest effective test layer: unit if possible, integration only if SwiftData is involved

**For each feature or module in the plan, output:**

```
### [Feature/Module Name] Tests

#### TestSupport (fakes needed)
- FakeXRepository: [what it stubs]
- FakeYEngine: [what it stubs]

#### Unit Tests
- Given [state], when [action], then [expected outcome]
- Given [state], when [action], then [expected outcome]
...

#### Integration Tests (if SwiftData involved)
- Given [state], when [action], then [expected outcome]
...
```

**Add this note at the top of the test cases section:**
> Tests verify expected behavior, not implemented behavior. If a test fails due to a bug in the code, fix the bug — do not change the test.

**Definition of Done checklist for tests:**
- [ ] Unit tests for all non-trivial ViewModel and model logic
- [ ] Integration tests for SwiftData operations (if applicable)
- [ ] TestSupport module provides fakes for all Interface protocols
- [ ] Fakes depend only on Interface, never Implementation
- [ ] Fakes work in previews, ExampleApp, and tests
- [ ] Tests assert behavior and outcomes, not view trees or method calls
- [ ] Deterministic test data (builders/fixtures, not random values)

---

# Part 7: User Feedback Review

If the plan involves error handling, failure states, or user-facing messaging, verify:

- [ ] Plan specifies how errors will be presented to users (not just caught/logged)
- [ ] Error messages are user-friendly, actionable, and localized — no raw `Error.localizedDescription` or SDK error strings exposed
- [ ] Appropriate feedback level chosen (inline for validation, toast for transient, modal only for decisions requiring user action)
- [ ] Recovery paths defined for each error category (retry, fix input, check settings, generic fallback)
- [ ] Error-to-message mapping lives in Feature Implementation; reusable error views in DesignSystem; Capability Interfaces define error types only

If the plan doesn't involve error handling or user-facing messaging, mark as **N/A**.

---

# Part 8: Telemetry Review

If the plan involves features that handle errors or perform operations worth logging, verify:

- [ ] Plan identifies which errors to report (`ErrorReporter`) vs. log (`AppLogger`) vs. silence (expected UX errors like cancellation, validation)
- [ ] Features that handle errors plan to inject `AppLogger` and/or `ErrorReporter` via factory init
- [ ] `FakeAppLogger` and `FakeErrorReporter` planned for the feature's TestSupport
- [ ] No `print()`/`debugPrint()` — all logging uses `AppLogger` protocol
- [ ] FOAA: features depend on `TelemetryCapabilityInterface`, not Sentry SDK directly

If the plan doesn't involve error handling or logging, mark as **N/A**.

---

# Part 9: Engine Pattern Review

If the plan involves feature screens with state and business logic, verify:

- [ ] Each feature screen has an `@Observable @MainActor` engine class in Implementation — business logic is not in views
- [ ] Engines receive capability interfaces via init (protocol-driven DI), not direct SDK imports
- [ ] Views are thin — `@State` only for view-local UI state (scroll position, sheet), not business state
- [ ] Error mapping lives in the engine (`userMessage(for:)` pattern), not in views or Interface
- [ ] Plan accounts for fakes in TestSupport to enable engine unit testing

If the plan doesn't involve new feature screens, mark as **N/A**.

---

# Part 10: Style Guide Review

If the plan involves SwiftUI views, read `Foundation/DesignSystem/Sources/DesignSystem.swift` for the current token inventory, then verify the plan uses DesignSystem tokens instead of hardcoded values.

**Be practical.** System semantic colors (`.primary`, `.secondary`), Dynamic Type font styles (`.title`, `.headline`, `.body`), SwiftUI shape constructors (`.capsule`, `.circle`), layout constraints (`.frame(maxWidth: .infinity)`), and one-off illustration dimensions are all acceptable. Focus on values that repeat or represent centralizable design decisions.

### 20. Spacing, Colors & Corner Radii

- [ ] No hardcoded CGFloat values planned for `.padding()`, `VStack(spacing:)`, or similar — use `DesignSystem.Spacing` tokens
- [ ] No `Color(red:green:blue:)` or feature-local color enums planned — brand/custom colors belong in `DesignSystem`
- [ ] No hardcoded corner radius values planned — use `DesignSystem.CornerRadius` tokens

### 21. Typography & Dynamic Type

- [ ] No `.font(.system(size:))` with hardcoded point sizes — use Dynamic Type styles
- [ ] No hardcoded `.tracking()` or `.lineSpacing()` values — define `DesignSystem.Typography` tokens if needed

### 22. Reusable Styled Components

- [ ] Repeated button/card styling patterns planned for extraction into shared `ButtonStyle` or `ViewModifier` in DesignSystem
- [ ] No feature-local style enums or color structs — styling infrastructure belongs in DesignSystem
- [ ] If new values are needed that don't match existing tokens, plan includes adding them to `DesignSystem.swift`

If the plan doesn't involve SwiftUI views, mark as **N/A**.

---

# Output Format

For each part, use the format specified within that part. At the end, provide a combined summary:

## Part 1: FOAA Architecture

For each rule category (1–11):
```
### [Category Name]: PASS / VIOLATION / N/A
[Brief explanation or list of violations with fixes]
```

## Part 2: iOS Security

For each rule category (12–19):
```
### [Category Name]: PASS / VIOLATION / N/A
[Brief explanation or list of violations with fixes]
```

## Part 3: Engineering Docs Review
[Relevant docs with key constraints, gaps, and non-relevant docs]

## Part 4: Engineering Docs Updates
[Docs to update/create after implementation]

## Part 5: Interview README
[PASS / NEEDS CHANGES / N/A]

## Part 6: Test Cases
[Full test case list organized by feature/module]

## Part 7: User Feedback
[PASS / VIOLATION / N/A]

## Part 8: Telemetry
[PASS / VIOLATION / N/A]

## Part 9: Engine Pattern
[PASS / VIOLATION / N/A]

## Part 10: Style Guide
For each rule category (20–22):
```
### [Category Name]: PASS / VIOLATION / N/A
[Brief explanation or list of violations with fixes]
```

## Overall Verdict: PASS / NEEDS CHANGES

### Priority Fixes (if NEEDS CHANGES)
1. [Most critical fix]
2. [Second most critical]
...
