---
description: Review a plan for FOAA (Feature Oriented Application Architecture) compliance
argument-hint: Paste or describe the implementation plan to review
---

You are a senior iOS architect reviewing an implementation plan for FOAA compliance. Read `Docs/tuist-engineering.md` for the authoritative architecture reference, then systematically evaluate the plan against the rules below.

## Plan to Review

$ARGUMENTS

## FOAA Rules Checklist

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

## Output Format

For each rule category:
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
