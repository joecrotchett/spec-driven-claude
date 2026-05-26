---
description: Review plan or code for FOAA engine pattern — @Observable engines, thin views, proper state ownership, testability
argument-hint: Paste or describe the plan or feature to review
---

You are a senior iOS architect reviewing how SwiftUI views and engines are structured in this FOAA project. Read `Docs/tuist-engineering.md` for the authoritative architecture reference. Your goal is to ensure business logic lives in `@Observable` engine classes (not in views), views are thin state renderers, and engines are testable through dependency injection with fakes.

**Context:** Review the plan or code from the conversation context. If `$ARGUMENTS` is provided, use that as additional context.

$ARGUMENTS

**Be practical.** Simple views without async operations or business logic (e.g., static display views, layout wrappers) don't need engines. Only flag missing engines when a view contains business rules, async operations, error handling, or state transitions that should be testable.

---

## FOAA Engine Pattern Principles

In this project's architecture:

- **Engines** are `@Observable @MainActor` classes that hold per-view/per-feature state and business logic. They live in `Implementation/Sources/`.
- **Views** are thin — they render engine state via `@Bindable` and call engine methods. Views don't contain business rules, error mapping, or multi-step async operations.
- **Root views** create the engine as `@State` and pass it to child views via `@Bindable`.
- **Engines receive dependencies** (capability interfaces) via init — injected through the Factory chain. Engines never import 3rd-party SDKs directly.
- **Error mapping** lives in the engine — maps SDK errors to user-friendly messages. Views just display `engine.errorMessage`.
- **Engines are testable** by injecting fakes for all capability interface dependencies.

---

## Engine Pattern Rules Checklist

Evaluate against each rule category. For each rule, output:
- **PASS** if the plan/code complies (brief confirmation)
- **VIOLATION** if it breaks the rule (state the rule, the violation, and how to fix it)
- **N/A** if the rule doesn't apply

### 1. Engine Structure

Engines are `@Observable @MainActor` classes with clear state and methods.

- [ ] Engine is marked `@Observable @MainActor`
- [ ] Engine holds mutable state properties (form fields, loading flags, error messages, domain data)
- [ ] Engine contains async business logic methods (sign in, send message, fetch data)
- [ ] Engine receives capability interfaces via init as protocol-typed properties (`any AuthenticationClient`, `any AIClient`)
- [ ] Engine lives in `Implementation/Sources/`, not Interface or App layer
- [ ] No `@Published`, `ObservableObject`, or legacy observable patterns

### 2. View-Engine Connection

Root views own engines; child views receive via binding.

- [ ] Root view creates engine as `@State private var engine: MyEngine`
- [ ] Root view initializes engine in `init()` using `_engine = State(initialValue: MyEngine(dep: dep))`
- [ ] Child views receive engine via `@Bindable var engine: MyEngine` for two-way binding
- [ ] Child views that only read engine state can receive specific values as `let` properties instead
- [ ] Views call engine methods for user actions (button taps, form submissions)
- [ ] Views don't create their own engines — only root views do

### 3. State Ownership

Engine owns business state; views own only UI-local state.

- [ ] Business state (form fields, data, errors, loading) lives in the engine
- [ ] View-local UI state (scroll position, sheet presentation, animation flags) uses `@State` in the view
- [ ] Views don't duplicate engine state with `@State` — they read from engine via `@Bindable`
- [ ] Engine state properties are directly bindable (no need for view to maintain parallel state)

### 4. Dependency Injection

Engine dependencies arrive through the Factory chain.

- [ ] Engine receives all external dependencies via init parameters
- [ ] Dependencies are protocol-typed (`any AuthenticationClient`, not `FirebaseAuthenticationClient`)
- [ ] Factory creates engine with concrete dependencies; engine never knows concrete types
- [ ] Engine doesn't import Capability Implementation modules — only Interfaces
- [ ] No hardcoded dependencies or singletons in engine

### 5. Error Handling

Engine maps errors to user-friendly messages; views just display them.

- [ ] Engine has error mapping logic (e.g., `userMessage(for:)` method) that converts SDK errors to user-facing strings
- [ ] Error messages use `String(localized:bundle:.module)` for localization
- [ ] No raw `Error.localizedDescription`, SDK error codes, or technical strings reach views
- [ ] Generic fallback message for unexpected error types
- [ ] User cancellations (`.cancelled`) suppressed — not shown as errors

### 6. Side Effects

SwiftUI lifecycle modifiers for async work; `.onChange` for non-rendering side effects.

- [ ] `.task {}` for initial data loading and async stream observation
- [ ] `.task(id:)` for re-triggering work when a value changes
- [ ] `.onChange(of:)` for non-rendering side effects (telemetry user tracking, analytics)
- [ ] Side effects separated from state-updating `.task` blocks
- [ ] No `DispatchQueue`, `Timer.publish`, or legacy async patterns

### 7. Testability

Engine is testable by injecting fakes for all dependencies.

- [ ] Engine can be instantiated in tests with fakes from TestSupport
- [ ] Tests verify engine state after calling methods (not view rendering)
- [ ] Tests cover: happy paths, error handling, state transitions, edge cases
- [ ] Fakes in TestSupport are configurable (success/failure modes, custom data)
- [ ] Tests use Swift Testing (`@Test`, `#expect`, `try #require`)
- [ ] Tests live in the feature's own Tests target

### 8. Preview Support

Previews create engines with fakes for visual verification.

- [ ] `#Preview` blocks create engines with fakes via `#if canImport(XTestSupport)`
- [ ] Root view previews inject fakes from TestSupport
- [ ] Previews demonstrate key states (loaded, error, loading, empty) where applicable
- [ ] Non-obvious patterns have brief code comments explaining the "why"

### 9. visionOS ECS Bridge Pattern (if applicable)

For visionOS features with per-frame 3D logic (games, complex spatial experiences), the engine bridges SwiftUI state and RealityKit ECS Components. In dual-scene apps (WindowGroup + ImmersiveSpace), `Entity.observable` does NOT work across scenes, and `AnyView` breaks `@Observable` tracking entirely.

- [ ] Engine holds `gameState` as a stored `@Observable` property — this is the SwiftUI-facing source of truth
- [ ] Engine uses `writeToEntity()` to mirror `gameState` → `BowlingGameComponent` after each action method (one centralized write, not scattered)
- [ ] Engine uses `syncFromEntity()` to mirror `BowlingGameComponent` → `gameState` for System-driven changes (called from `.task(id:)` polling in the control panel)
- [ ] Struct mutations on `@Observable` stored properties use **copy-mutate-reassign** (`var s = gameState; s.mutate(); gameState = s`) to reliably trigger observation
- [ ] No `Task { @MainActor in }` dispatch from any RealityKit System — all Systems run purely in the render loop
- [ ] **AnyView NOT used for control panel views** — control panel must be created directly by the App composition layer (not via `factory.makeControlPanelView() -> AnyView`), because AnyView breaks @Observable tracking
- [ ] Engine injected via `.environment()` at the **scene level** in the App struct (on both WindowGroup and ImmersiveSpace)
- [ ] Views receive engine via `@Environment(EngineType.self)`, use `@Bindable` in body for bindings
- [ ] **No TimelineView modifying @Observable properties** — `TimelineView(.animation)` that ticks an `@Observable` stored property (e.g., slider animation) creates per-frame re-renders of ALL observer views, preventing `List` from committing structural changes. Use `@State` local to the animating view for per-frame updates; only write to the engine on user commit (e.g., locking the slider)
- [ ] FOAA module boundary unchanged — the ECS runtime is an implementation detail hidden behind the factory protocol
- [ ] See `PocketBowlingFeature` for the reference implementation of the dual-scene bridge pattern

---

## Output Format

For each rule category (1–8):
```
### [Category Name]: PASS / VIOLATION / N/A
[Brief explanation or list of violations with fixes]
```

At the end, provide:
```
## Overall Verdict: PASS / NEEDS CHANGES

### Priority Fixes (if NEEDS CHANGES)
1. [Most critical fix]
2. [Second most critical]
...
```
