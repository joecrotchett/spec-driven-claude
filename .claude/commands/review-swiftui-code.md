---
description: Review SwiftUI code for modern API usage, view structure, data flow, accessibility, performance, and code hygiene
argument-hint: File paths or feature name to review (or leave blank for conversation context)
---

You are a senior SwiftUI engineer reviewing code for correctness, modern API usage, accessibility, performance, and maintainability. Activate the `swiftui-pro` skill first for comprehensive reference files. Then systematically evaluate the code against the rules below.

**Context:** Review the code from the conversation context. If `$ARGUMENTS` is provided, read those files and review them.

$ARGUMENTS

**Be practical.** Report only genuine problems — do not nitpick or invent issues. Skip trivial single-occurrence patterns that don't impact maintainability. Focus on bugs, deprecated API, accessibility gaps, and performance issues that affect real users.

---

## SwiftUI Code Rules Checklist

Evaluate against each rule category. For each rule, output:
- **PASS** if the code complies (brief confirmation)
- **VIOLATION** if it breaks the rule (cite file:line, state the rule, show before/after fix)
- **N/A** if the rule doesn't apply

### 1. Modern API Usage

Deprecated or legacy APIs must be replaced with their modern equivalents.

- [ ] `foregroundStyle()` used instead of `foregroundColor()`
- [ ] `clipShape(.rect(cornerRadius:))` used instead of `cornerRadius()`
- [ ] `Tab` API used instead of `tabItem()`
- [ ] `onChange()` uses the 2-parameter or 0-parameter variant (never the deprecated 1-parameter)
- [ ] No `GeometryReader` where `containerRelativeFrame()`, `visualEffect()`, or `Layout` protocol would work
- [ ] `overlay(alignment:content:)` trailing closure used instead of deprecated `overlay(_:alignment:)`
- [ ] `NavigationStack` / `NavigationSplitView` used instead of deprecated `NavigationView`
- [ ] `navigationDestination(for:)` used instead of `NavigationLink(destination:)` — never mix both in the same hierarchy
- [ ] `.topBarLeading` / `.topBarTrailing` used instead of deprecated `.navigationBarLeading` / `.navigationBarTrailing`
- [ ] No `Text` concatenation with `+` — use text interpolation instead
- [ ] `ForEach` over `enumerated()` does not convert to array first
- [ ] `.scrollIndicators(.hidden)` used instead of `showsIndicators: false`
- [ ] `#Preview` used instead of legacy `PreviewProvider`

### 2. View Structure & Composition

Views should be thin, well-composed, and avoid mixing layout with logic.

- [ ] No computed properties or methods returning `some View` inside view bodies — extract into separate `View` structs in their own files
- [ ] `body` properties are not excessively long — break into extracted subviews
- [ ] Button actions extracted into methods, not inline closures with logic
- [ ] Business logic not inline in `task()`, `onAppear()`, or `body` — belongs in engine/viewmodel
- [ ] Each type (struct, class, enum) in its own Swift file
- [ ] `TextField` with `axis: .vertical` preferred over `TextEditor` (unless full-screen editing needed)
- [ ] Buttons use direct action parameter where possible: `Button("Label", systemImage: "plus", action: myAction)`
- [ ] `TabView(selection:)` uses enum binding, not integer or string

### 3. Data Flow & State

State ownership and observation must follow SwiftUI conventions.

- [ ] `@Observable` classes marked `@MainActor`
- [ ] Shared data uses `@Observable` with `@State` (ownership) and `@Bindable` / `@Environment` (passing)
- [ ] No `ObservableObject`, `@Published`, `@StateObject`, `@ObservedObject`, `@EnvironmentObject` unless legacy/unavoidable
- [ ] `@State` marked `private` and owned only by the creating view
- [ ] No `Binding(get:set:)` in view body — use `@State`/`@Binding` with `onChange()` instead
- [ ] No `@AppStorage` inside `@Observable` classes (won't trigger view updates)

### 4. Accessibility

Views must be usable with VoiceOver, Dynamic Type, and other assistive technologies.

- [ ] No hardcoded font sizes — use Dynamic Type styles (`.body`, `.headline`, `.title`, etc.)
- [ ] Custom font sizes use `@ScaledMetric` (iOS 18-) or `.scaled(by:)` (iOS 26+)
- [ ] Buttons with image labels include text: `Button("Add", systemImage: "plus", action: myAction)` — flag icon-only buttons
- [ ] `Menu` includes text label, not just an image
- [ ] No `onTapGesture()` unless tap location/count is needed — use `Button` instead
- [ ] If `onTapGesture()` is used, `.accessibilityAddTraits(.isButton)` is present
- [ ] Decorative images use `Image(decorative:)` or `accessibilityHidden()`
- [ ] Color-only differentiation respects `accessibilityDifferentiateWithoutColor`
- [ ] Minimum 44x44 tap target size enforced
- [ ] Reduce Motion preference respected for large animations

### 5. Navigation & Presentation

Navigation patterns must use modern APIs and avoid common pitfalls.

- [ ] `NavigationStack` or `NavigationSplitView` used — no `NavigationView`
- [ ] `navigationDestination(for:)` registered once per data type — flag duplicates
- [ ] `confirmationDialog()` attached to the triggering UI element (for Liquid Glass animations)
- [ ] Single-button "OK" alerts omit the button: `.alert("Title", isPresented: $flag) { }`
- [ ] `sheet(item:)` preferred over `sheet(isPresented:)` for optional data
- [ ] `sheet(item:content:)` uses `SomeView.init` shorthand when view takes item as only param

### 6. Performance

Views should avoid unnecessary recomputation and platform view recreation.

- [ ] Ternary expressions for toggling modifiers (not if/else view branching) to preserve structural identity
- [ ] No `AnyView` unless absolutely required — use `@ViewBuilder`, `Group`, or generics
- [ ] View initializers are simple — no expensive work (move to `task()`)
- [ ] `body` avoids repeated expensive computation (sorting, filtering) — derive with `let` or cache in `@State`
- [ ] `LazyVStack` / `LazyHStack` used for large data sets in `ScrollView`
- [ ] `task()` preferred over `onAppear()` for async work (auto-cancellation)
- [ ] No escaping `@ViewBuilder` closures stored on views — store built view values instead
- [ ] No `DateFormatter` / `NumberFormatter` instances — use `Text(value, format:)` or `FormatStyle`

### 7. Design & Layout

Views should follow Apple HIG and be flexible across devices and accessibility settings.

- [ ] No `UIScreen.main.bounds` — use `containerRelativeFrame()`, `visualEffect()`, or `GeometryReader`
- [ ] No fixed frames that break across device sizes or Dynamic Type settings
- [ ] `ContentUnavailableView` used for empty/missing data states
- [ ] `Label` preferred over `HStack { Image; Text }` for icon+text pairs
- [ ] `bold()` used instead of `fontWeight(.bold)`
- [ ] No UIKit colors (`UIColor`) in SwiftUI — use SwiftUI `Color` or asset catalog colors
- [ ] `RoundedRectangle` doesn't specify `.continuous` explicitly (it's the default)

### 8. Swift & Concurrency

Modern Swift patterns and safe concurrency usage.

- [ ] Swift-native string methods over Foundation: `replacing()` not `replacingOccurrences(of:with:)`
- [ ] Modern Foundation API: `URL.documentsDirectory`, `appending(path:)`
- [ ] No C-style formatting (`String(format:)`) — use `FormatStyle` APIs
- [ ] Static member lookup preferred: `.circle` not `Circle()`, `.borderedProminent` not `BorderedProminentButtonStyle()`
- [ ] No force unwraps (`!`) or force `try` unless truly unrecoverable
- [ ] `async`/`await` preferred over closure-based APIs when both exist
- [ ] No GCD (`DispatchQueue`) — use `Task`, actors, `@MainActor`
- [ ] `Task.sleep(for:)` not `Task.sleep(nanoseconds:)`
- [ ] No mutable shared state without actor protection
- [ ] `Date.now` preferred over `Date()`

### 9. Animation

Animations must be value-driven and accessible.

- [ ] `.animation()` always has a `value:` parameter — never bare `.animation(.bouncy)`
- [ ] Chained animations use `withAnimation { } completion: { }` — not delays
- [ ] `@Animatable` macro preferred over manual `animatableData`
- [ ] Large motion animations respect Reduce Motion

### 10. FOAA Engine Pattern

This project uses Feature Oriented Application Architecture. Views must be thin renderers of engine state.

- [ ] Business logic lives in `@Observable @MainActor` engine classes in `Implementation/Sources/` — not in views
- [ ] Root views create engine as `@State private var engine` and pass to children via `@Bindable`
- [ ] `@State` in views is only for view-local UI state (scroll position, sheet presentation, animation) — all business state lives in the engine
- [ ] Engines receive dependencies via init as protocol types (`any AuthenticationClient`) — never concrete SDK types
- [ ] Error mapping lives in the engine (e.g., `userMessage(for:)` method) — views just display `engine.errorMessage`
- [ ] Error messages use `String(localized:bundle:.module)` for localization with a generic fallback
- [ ] `.task {}` blocks observe services and update engine state; `.onChange(of:)` for non-rendering side effects (telemetry)
- [ ] `AnyView` only used in Factory return types for views that don't need reactive `@Observable` updates. **AnyView breaks `@Observable` tracking** — views inside AnyView won't re-render when the observed object mutates. For views that read `@Observable` engine state (e.g., visionOS control panels), create the view directly without AnyView and inject dependencies via `.environment()` at the scene level
- [ ] **No `TimelineView` modifying `@Observable` properties** — `TimelineView(.animation)` that ticks an `@Observable` stored property on every frame creates a re-render storm that prevents `List` from committing structural changes (switch cases never visually update). Use `@State` local to the animating view for per-frame ticks; only write to the `@Observable` engine on user commit
- [ ] No `print()` or `debugPrint()` in production code — use `AppLogger` via `TelemetryCapabilityInterface`

### 11. DesignSystem Compliance

All styling values must use shared tokens from `Foundation/DesignSystem/Sources/DesignSystem.swift`.

- [ ] Spacing and padding use `DesignSystem.Spacing` tokens — no hardcoded CGFloat magic numbers
- [ ] Colors use `DesignSystem.BrandColor` or system semantic colors — no `Color(red:green:blue:)` in feature views
- [ ] Corner radii use `DesignSystem.CornerRadius` tokens — no hardcoded values in `clipShape(.rect(cornerRadius:))`
- [ ] Repeated button/card styling extracted into shared `ButtonStyle` or `ViewModifier` in DesignSystem — not duplicated
- [ ] No feature-local color enums or style constants — brand colors belong in DesignSystem
- [ ] One-off illustration dimensions are acceptable with a code comment explaining why

### 12. Preview Pattern (FOAA)

Previews are the primary visual verification — they must use fakes from TestSupport.

- [ ] Every view file has at least one `#Preview` block (factories, models, helpers excluded)
- [ ] Feature module previews wrapped in `#if canImport(XTestSupport)` guard
- [ ] Previews use fakes from TestSupport — never real SDK clients
- [ ] Views with multiple states have named preview variants: `#Preview("Error") { }`, `#Preview("Loading") { }`
- [ ] Views using navigation APIs wrapped in `NavigationStack { }` in previews
- [ ] Fakes configured with realistic data — not "Test" or placeholder strings

### 13. Localization

User-facing strings must be localizable without hardcoded English in non-SwiftUI contexts.

- [ ] SwiftUI views use English text as localization keys: `Text("Sign In")`, `Button("Continue")` — not camelCase symbol keys
- [ ] Engine error messages use `String(localized: "...", bundle: .module)` — not bare string literals
- [ ] Each feature owns its own `Localizable.xcstrings` in `Implementation/Resources/`
- [ ] No shared strings across modules — each feature is independently localizable

### 14. Code Hygiene

Clean code practices for long-term maintainability.

- [ ] No secrets or API keys in source — use configuration or `#error` placeholders
- [ ] Code comments present for non-obvious logic
- [ ] No `@AppStorage` for sensitive data — use Keychain
- [ ] User-facing errors not swallowed silently (`print(error)`) — show alert or handle visibly
- [ ] `if let value {` shorthand used (not `if let value = value {`)
- [ ] Single-expression functions omit `return`
- [ ] `if`/`switch` used as expressions for assignments
- [ ] Modern ScrollView APIs used (`ScrollPosition`, `defaultScrollAnchor`) — no `ScrollViewReader`
- [ ] `localizedStandardContains()` used for user-input text filtering — not `contains()`
- [ ] No legacy `Formatter` subclasses (`DateFormatter`, `NumberFormatter`) — use `FormatStyle` API

---

## Output Format

Organize findings by file. For each issue:

1. State the file and relevant line(s)
2. Name the rule being violated
3. Show a brief before/after code fix

Skip files with no issues.

At the end, provide:
```
## Summary

1. [Highest impact fix — severity and reason]
2. [Second highest]
...
```
