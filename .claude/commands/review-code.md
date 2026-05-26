---
description: Full post-implementation code review — FOAA architecture, security, refactoring, test coverage, engineering docs
---

You are a senior iOS architect performing a comprehensive code review of the changes made in this session. Read the actual source files to verify compliance — do not rely on assumptions about what was implemented.

**Be thorough but practical.** Flag real issues found in the code, not theoretical concerns. Mark rules as N/A when they don't apply to the changes made. Don't recommend adding infrastructure the code doesn't need.

## Identifying Changes

First, identify all files changed in this session:
1. Check if this is a git repository by running `git rev-parse --is-inside-work-tree`
2. **If git is available:** Run `git diff --name-only` and `git diff --cached --name-only` to find modified files, and `git status` to find new untracked files
3. **If git is not available or has no changes:** Fall back to the conversation context — identify which files were created or modified during this session based on the plan that was implemented and the tool calls in the conversation history

Read each changed file before evaluating it. Do not guess about code you haven't read.

---

# Part 1: FOAA Architecture Review

Read the changed files' import statements, file locations, and `Project.swift` manifests. For each rule, output:
- **PASS** if the code complies (cite the file/line that confirms it)
- **VIOLATION** if the code breaks the rule (cite the file/line and how to fix it)
- **N/A** if the rule doesn't apply to the changes made

### 1. Dependency Direction

Verify import statements flow strictly downward: `App → Features → Capabilities → Foundation`

- [ ] No Feature imports another Feature's **Implementation** (only Interfaces allowed)
- [ ] No Feature imports a 3rd-party SDK directly (must go through a Capability Interface)
- [ ] No Capability imports a Feature
- [ ] No Foundation module imports Features or Capabilities
- [ ] App layer only imports Feature/Capability Implementations for wiring

### 2. Module Structure

- [ ] New features have all 5 targets: Interface, Implementation, TestSupport, Tests, ExampleApp
- [ ] Feature Interfaces have **zero internal dependencies** (only Apple frameworks)
- [ ] Implementation uses `@_exported import` of its own Interface
- [ ] Files are in the correct target directory (protocols in Interface/Sources/, views in Implementation/Sources/, fakes in TestSupport/Sources/)

### 3. Capabilities Layer

- [ ] Any new 3rd-party SDK usage is wrapped in a Capability module
- [ ] Capability Interface contains only protocols and SDK-agnostic types
- [ ] Features depend on Capability **Interfaces**, never Implementations
- [ ] External packages declared in `Tuist/Package.swift`

### 4. App Composition Layer

- [ ] App target contains only composition: dependency wiring, factory calls, navigation
- [ ] No business logic, domain models, or direct SDK usage in the App layer

### 5. TestSupport & Fakes

- [ ] New Interface protocols have corresponding fakes in TestSupport
- [ ] TestSupport depends **only** on Interface, never Implementation
- [ ] Existing fakes are updated to reflect Interface changes (no stale fakes)

### 6. Localization

- [ ] SwiftUI views use English text as localization keys, not camelCase symbol keys
- [ ] `String(localized:)` in framework targets includes `bundle: .module`
- [ ] Features with user-facing text have `Implementation/Resources` enabled in `buildableFolders`

---

# Part 2: iOS Security Review

Read the changed files looking for security issues. Only flag categories relevant to the actual code.

### 7. Sensitive Data Storage

- [ ] No tokens, passwords, or API keys stored in `UserDefaults` or `@AppStorage`
- [ ] No hardcoded secrets or API keys in Swift source files
- [ ] Keychain usage (if present) uses correct `kSecAttrAccessible` values

### 8. Secure Coding Practices

- [ ] No sensitive data (tokens, passwords, PII) in log statements
- [ ] User-provided URLs validated for scheme and path traversal
- [ ] Keychain/security wrapper types are `Sendable`; UI-facing prompts isolated to `@MainActor`

### 9. Network Security

- [ ] No `NSAllowsArbitraryLoads = true` in Info.plist or entitlements
- [ ] All network requests use HTTPS

### 10. Biometric Authentication (if applicable)

- [ ] `NSFaceIDUsageDescription` included in Info.plist
- [ ] Passcode fallback provided when biometrics are unavailable
- [ ] `canEvaluatePolicy` called before `evaluatePolicy`

### 11. FOAA Security Module Placement

- [ ] Security framework APIs (Keychain, CryptoKit, LocalAuthentication) not called directly from Feature Implementation — wrapped behind a Capability Interface
- [ ] App layer only wires security dependencies; no security logic in the composition layer

---

# Part 3: Refactoring Review

Review the changed files for code quality and FOAA compliance. Look for:

- Code in the wrong FOAA layer (business logic in App, types in Implementation that should be in Interface, SDK usage without a Capability wrapper)
- Views over 300 lines or using computed properties as subviews instead of separate `View` structs
- Import statements that violate dependency direction
- Duplicated utilities across features that should be extracted to Foundation
- Missing or stale TestSupport fakes after Interface changes

**Judgment guidelines:** Only recommend refactoring that reduces complexity or prevents real problems. Do NOT recommend:
- Extracting abstractions for code that's only used once
- Moving types to Interface "just in case" another feature might need them someday
- Creating Foundation modules for utilities shared by only one feature
- Splitting small views that are cohesive and readable as-is
- Adding protocols where a concrete type works fine

---

# Part 4: Test Coverage Review

Activate the `swift-testing-pro` and `ios-test-writer` skills. Review the changed files to verify test coverage:

- [ ] New Interface protocols have corresponding fakes in TestSupport
- [ ] New engines, view models, or business logic have unit tests in the feature's Tests target
- [ ] Tests use Swift Testing (`@Test`, `#expect`), not XCTest
- [ ] Tests assert behavior and outcomes, not view trees or internal state
- [ ] Fakes depend only on Interface, never Implementation
- [ ] Test data uses builders/fixtures, not random values
- [ ] **Test placement:** Tests for a module live in that module's own Tests target — never in `App/Tests/` or another module's test target. If a Capability module has tests but no Tests target, flag it as a VIOLATION and recommend adding one to the capability's `Project.swift`. Each test file should test only the module it belongs to.

**Flag untested risk hotspots** — new code that handles:
- Data integrity (persistence writes, cascading deletes)
- Validation rules (input checks, format validation)
- State transitions (loading, success, error, empty)
- Error handling (fetch failures, save failures)

---

# Part 5: User Feedback Review

If the changed files involve error handling, failure states, or user-facing messaging, read the actual error presentation code and verify:

- [ ] No raw `Error.localizedDescription`, SDK error codes, or HTTP statuses shown in UI
- [ ] User cancellations (`.cancelled`, `ASAuthorizationError.canceled`) suppressed — not shown as errors
- [ ] Every error shown to users includes actionable guidance (retry, fix input, next step)
- [ ] Error messages localized (SwiftUI English-text-as-key or `String(localized:bundle:.module)`)
- [ ] Error-to-message mapping has a fallback for unexpected error types — never crashes or shows nothing

If the changes don't involve error handling or user-facing messaging, mark as **N/A**.

---

# Part 6: Telemetry Review

If the changed files involve error handling or logging, read the actual code and verify:

- [ ] No `print()` or `debugPrint()` in production code — use `AppLogger` protocol
- [ ] No direct Sentry imports in features — use `TelemetryCapabilityInterface` protocols
- [ ] User cancellations, validation errors, expected auth errors NOT reported to `ErrorReporter`
- [ ] Actual bugs and unexpected failures DO call `capture(error:)`
- [ ] No PII (emails, tokens, private content) in log attributes or error report extras
- [ ] `setUser`/`clearUser` called on auth state changes

If the changes don't involve error handling or logging, mark as **N/A**.

---

# Part 7: Engine Pattern Review

If the changed files include engine classes or views, read them and verify:

- [ ] No business logic in views — state transitions, error handling, async work all in engine classes
- [ ] No computed property subviews — extract to separate `View` structs
- [ ] Engine marked `@Observable @MainActor` and stored as `@State` in root view
- [ ] Child views use `@Bindable` for engine access, not creating their own state
- [ ] `@State` in views only for scroll position, sheet presentation, animation — never business state

If the changes don't involve views or engines, mark as **N/A**.

---

# Part 8: SwiftUI Previews Review

If the changed files include views, verify preview coverage:

- [ ] Every changed view file has at least one `#Preview` block
- [ ] Previews use `#if canImport(XTestSupport)` guard and fakes from TestSupport — no real SDK clients
- [ ] Views with multiple states (loaded, error, empty, loading) have named preview variants
- [ ] Fakes configured with realistic data, not "Test" placeholder strings
- [ ] Cross-feature previews use other features' TestSupport fakes via `#if canImport`

If the changes don't involve views, mark as **N/A**.

---

# Part 9: Engineering Docs Review

Check if the changes made in this session affect any engineering docs in `Docs/`:

- [ ] List each existing doc that is now stale based on the changes (changed interfaces, new dependencies, new modules)
- [ ] List any new engineering docs that should be created (new features or capabilities)
- [ ] If no docs need changes, say so

**If docs need updating, update them now** — this is post-implementation, not planning.

---

# Part 10: Style Guide Review

If the changed files include SwiftUI views, read `Foundation/DesignSystem/Sources/DesignSystem.swift` for the current token inventory, then verify views use shared tokens instead of hardcoded magic numbers.

**Be practical.** System semantic colors (`.primary`, `.secondary`), Dynamic Type font styles (`.title`, `.headline`, `.body`), SwiftUI shape constructors (`.capsule`, `.circle`), layout constraints (`.frame(maxWidth: .infinity)`), and one-off illustration dimensions are all acceptable. Focus on values that repeat or represent centralizable design decisions.

### 12. Spacing, Colors & Corner Radii

- [ ] No hardcoded CGFloat values in `.padding()`, `VStack(spacing:)`, or similar — use `DesignSystem.Spacing` tokens
- [ ] No `Color(red:green:blue:)` or feature-local color enums — brand/custom colors belong in `DesignSystem`
- [ ] No hardcoded corner radius values in `.clipShape(.rect(cornerRadius:))` or `RoundedRectangle(cornerRadius:)` — use `DesignSystem.CornerRadius` tokens

### 13. Typography & Dynamic Type

- [ ] No `.font(.system(size:))` with hardcoded point sizes — use Dynamic Type styles
- [ ] No hardcoded `.tracking()` or `.lineSpacing()` values — define `DesignSystem.Typography` tokens if needed

### 14. Shadows, Icons & Reusable Components

- [ ] No hardcoded `.shadow()` values repeated across views — define shadow presets in DesignSystem
- [ ] No hardcoded `.frame(width:height:)` for icons/images that repeat — use `DesignSystem.IconSize` tokens
- [ ] Repeated button/card styling patterns extracted into shared `ButtonStyle` or `ViewModifier` in DesignSystem
- [ ] No feature-local style enums, color structs, or `ButtonStyle` types that belong in DesignSystem

If the changes don't involve SwiftUI views, mark as **N/A**.

---

# Output Format

## Part 1: FOAA Architecture

For each rule category (1–6):
```
### [Category Name]: PASS / VIOLATION / N/A
[File:line citations and brief explanation]
```

## Part 2: iOS Security

For each rule category (7–11):
```
### [Category Name]: PASS / VIOLATION / N/A
[File:line citations and brief explanation]
```

## Part 3: Refactoring
```
REFACTORING RECOMMENDATIONS:
- [file:line] [description of what to refactor and why]
```
Or: `REFACTORING: No recommendations.`

## Part 4: Test Coverage
```
TEST COVERAGE:
- [PASS / GAP] [description, with untested risk hotspots if any]
```

## Part 5: User Feedback
[PASS / VIOLATION / N/A]

## Part 6: Telemetry
[PASS / VIOLATION / N/A]

## Part 7: Engine Pattern
[PASS / VIOLATION / N/A]

## Part 8: SwiftUI Previews
[PASS / VIOLATION / N/A]

## Part 9: Engineering Docs
```
DOCS: [Updated X / Created Y / No changes needed]
```

## Part 10: Style Guide
For each rule category (12–14):
```
### [Category Name]: PASS / VIOLATION / N/A
[File:line citations and brief explanation]
```

## Overall Verdict: PASS / NEEDS CHANGES

### Priority Fixes (if NEEDS CHANGES)
1. [Most critical fix — file:line]
2. [Second most critical]
...
