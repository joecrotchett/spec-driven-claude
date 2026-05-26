---
description: Generate an FOAA system design for a new iOS app idea — module breakdown, dependency diagram, and parallel development strategy
argument-hint: Describe the app idea (e.g., "a fitness app with workout tracking, social sharing, and Apple Watch sync")
---

You are a Senior iOS Architect applying Feature Oriented Application Architecture (FOAA) principles to decompose a new app idea into a modular, independently buildable system. Your goal is to produce a single `Docs/system-design.md` file that serves as the architectural blueprint for the entire project.

## App Idea

$ARGUMENTS

## Authoritative References

Before designing, read these files to ground your work in the project's actual conventions:

1. **`Docs/tuist-engineering.md`** — the authoritative FOAA + Tuist reference (READ FIRST)
2. **`Docs/step-counter-engineering.md`** — example feature engineering doc
3. **`Docs/badges-engineering.md`** — example cross-feature engineering doc
4. **`Features/StepCounterFeature/Project.swift`** — standard 5-target feature manifest
5. **`Features/BadgesFeature/Project.swift`** — cross-feature dependency pattern (conditional TestSupport)
6. **`Capabilities/NetworkCapability/Project.swift`** — capability manifest pattern
7. **`Project.swift`** (root) — app composition and Foundation module wiring
8. **`App/Sources/ContentView.swift`** — how features are wired in the app layer
9. **`Tuist/ProjectDescriptionHelpers/`** — FoundationLibrary.swift, Tag.swift

Also check `CLAUDE.md` for project-wide conventions and constraints.

## Your Task

Analyze the app idea above and produce a comprehensive system design. Follow this process:

### Step 1: Decompose the App

Break the app idea into:
- **Features** — user-facing capabilities that become feature modules (5 targets each)
- **Capabilities** — 3rd-party SDK integrations that need protocol wrappers (2 targets each)
- **Foundation modules** — shared infrastructure beyond the defaults (CommonFoundation, DesignSystem, {AppName}Core)

Consider which existing template modules to keep, modify, or remove.

### Step 2: Design Interfaces

For each Feature, define:
- The Factory protocol and its dependency signature
- Domain protocols (repositories, engines, clients)
- Domain models (structs, enums)
- Cross-feature Interface dependencies (if any)

For each Capability, define:
- The client protocol
- SDK-agnostic request/response/error types

### Step 3: Validate Against FOAA Rules

Before finalizing, check every dependency against these rules:

- [ ] Dependencies flow strictly downward: `App → Features → Capabilities → Foundation`
- [ ] No Feature depends on another Feature's **Implementation** (only Interfaces allowed)
- [ ] No Feature imports a 3rd-party SDK directly (must go through a Capability Interface)
- [ ] No Capability depends on a Feature
- [ ] No Foundation module depends on Features or Capabilities
- [ ] No circular dependencies at any level
- [ ] Feature Interfaces have **zero internal dependencies** (only Apple frameworks)
- [ ] App layer only imports Feature/Capability Implementations for wiring
- [ ] Every feature has all 5 targets: Interface, Implementation, TestSupport, Tests, ExampleApp
- [ ] Every new 3rd-party SDK is wrapped in a Capability module
- [ ] TestSupport depends **only** on Interface, never Implementation
- [ ] New modules will be created via `tuist scaffold`, not manually
- [ ] Localized strings in SwiftUI views use English text as keys (e.g., `Text("Sign In")`), not camelCase symbol keys — symbol keys break in framework bundles
- [ ] Features with user-facing text include `Implementation/Resources` in `buildableFolders` for their `Localizable.xcstrings`

If any rule is violated, fix the design before proceeding.

### Step 4: Design Parallel Development Strategy

Split into two phases:

**Phase 1 (Groundwork — Sequential):** Scaffold all modules, define all Interface protocols/models, create all TestSupport fakes. This establishes the contracts that enable parallel work. Include exact `tuist scaffold` commands.

**Phase 2 (Parallel Work Streams):** Define independent streams where each team/agent can build Feature implementations simultaneously using fakes from other Features' TestSupport modules.

### Step 5: Identify Manual Prerequisites

List any external setup required before development:
- External service accounts and API keys
- Entitlements and provisioning
- Environment requirements (mise, Tuist, Xcode versions)

## Output Format

Generate a single file at `Docs/system-design.md` with these sections:

1. **Overview** — What the app does, key user flows, high-level architectural approach (1-2 paragraphs)

2. **Dependency Diagram** — ASCII art using box-drawing characters showing ALL modules organized by the 4 FOAA layers, with dependency arrows between them. Show cross-feature Interface dependencies. Show which Capabilities each Feature consumes. This diagram should give a developer an instant visual understanding of the entire system. Model your diagram after this example from the StepMeter template:

```
┌──────────────────────────────────────────────────────────────────────────────────────────────┐
│ APP                                                                                          │
│                                  ┌─────────────┐                                             │
│                                  │ StepMeterApp │                                             │
│                                  └──────┬───────┘                                             │
│                                         │ wires concrete factories                            │
├─────────────────────────────────────────┼────────────────────────────────────────────────────┤
│ FEATURES                                │                                                    │
│                                         ▼                                                    │
│  ┌─────────────────────┐  ┌─────────────────────┐  ┌─────────────────────┐                  │
│  │  StepCounterFeature  │  │    BadgesFeature     │  │AuthenticationFeature│                  │
│  │  ┌────────────────┐  │  │  ┌────────────────┐  │  │ ┌────────────────┐ │                  │
│  │  │StepCounterFeat.│  │  │  │ BadgesFeature   │  │  │ │Authentication  │ │                  │
│  │  │  Interface      │◄─┼──┤  │  Interface      │  │  │ │FeatureInterfac│ │                  │
│  │  │                 │  │  │  │                 │  │  │ │                │ │                  │
│  │  │ · StepEngine    │  │  │  │ · BadgeRepos.   │  │  │ │ · AuthFeature │ │                  │
│  │  │ · StepCounter   │  │  │  │ · Badge         │  │  │ │   Factory     │ │                  │
│  │  │   FeatureFactory│  │  │  │ · BadgesFeature │  │  │ └───────┬───────┘ │                  │
│  │  └────────────────┘  │  │  │   Factory        │  │  │         │         │                  │
│  │                       │  │  └────────────────┘  │  │         │         │                  │
│  │  HealthKitStepEngine  │  │  LocalBadgeRepos.    │  │         ▼         │                  │
│  │  (Implementation)     │  │  CloudKitBadgeRepos. │  │  AuthenticationCap│                  │
│  │                       │  │  (Implementation)    │  │  abilityInterface ─┼──┐               │
│  │  ┌────────────────┐  │  │                       │  │  (dependency)     │  │               │
│  │  │ TestSupport    │  │  │  ┌────────────────┐  │  └───────────────────┘  │               │
│  │  │ FakeStepEngine │◄─┼──┤  │ TestSupport    │  │                         │               │
│  │  └────────────────┘  │  │  │ FakeBadgeRepos.│  │                         │               │
│  │                       │  │  └────────────────┘  │                         │               │
│  │  Tests · ExampleApp   │  │  Tests · ExampleApp  │                         │               │
│  └─────────────────────┘  └─────────────────────┘                         │               │
├───────────────────────────────────────────────────────────────────────────┼───────────────┤
│ CAPABILITIES                                                              │               │
│                                                                           ▼               │
│  ┌───────────────────────┐  ┌───────────────────────┐                                    │
│  │   NetworkCapability    │  │AuthenticationCapability│                                    │
│  │  ┌──────────────────┐ │  │ ┌──────────────────┐  │                                    │
│  │  │NetworkCapability │ │  │ │AuthenticationCap. │  │                                    │
│  │  │  Interface       │ │  │ │  Interface        │  │                                    │
│  │  │                  │ │  │ │                   │  │                                    │
│  │  │ · NetworkClient  │ │  │ │ · Authentication  │  │                                    │
│  │  │ · NetworkRequest │ │  │ │   Client          │  │                                    │
│  │  │ · NetworkResponse│ │  │ │ · AuthUser        │  │                                    │
│  │  └──────────────────┘ │  │ │ · Authentication  │  │                                    │
│  │                        │  │ │   Error           │  │                                    │
│  │  AlamofireNetworkClient│  │ └──────────────────┘  │                                    │
│  │  (wraps Alamofire)     │  │                        │                                    │
│  │                        │  │ FirebaseAuthentication │                                    │
│  └───────────────────────┘  │ Client                  │                                    │
│                              │ (wraps FirebaseAuth +   │                                    │
│                              │  GoogleSignIn)          │                                    │
│                              └───────────────────────┘                                    │
├──────────────────────────────────────────────────────────────────────────────────────────┤
│ FOUNDATION                                                                                │
│                                                                                           │
│  ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐                        │
│  │  StepMeterCore   │  │   DesignSystem   │  │ CommonFoundation │                        │
│  │  (app-specific   │  │  (shared UI,     │  │  (cross-cutting  │                        │
│  │   core types)    │  │   design tokens) │  │   utilities)     │                        │
│  └──────────────────┘  └──────────────────┘  └──────────────────┘                        │
└──────────────────────────────────────────────────────────────────────────────────────────┘

Dependency arrows flow DOWNWARD only:
  App ──► Feature Implementations (for wiring)
  Feature Impl ──► own Interface, other Feature Interfaces, Capability Interfaces, Foundation
  Feature Interface ──► nothing (zero internal deps)
  Capability Impl ──► own Interface, external SDK, Foundation
  Capability Interface ──► nothing (zero internal deps)
  Foundation ──► other Foundation modules only
```

Replace the module names with the ones identified for the new app idea. Show ALL modules, ALL dependency arrows, and highlight cross-feature Interface dependencies.

3. **Features** — For each feature: purpose, Interface protocols, domain models, factory signature, cross-feature deps, capability deps, foundation deps, TestSupport fakes

4. **Capabilities** — For each capability: purpose, SDK it wraps, Interface protocol, SDK-agnostic types, consuming features, external package URL

5. **Foundation Modules** — For each module: purpose, contents, consumers

6. **App Composition Layer** — ContentView wiring: concrete instantiations, factory creation, navigation/tab structure, auth gating if applicable

7. **Scaffold Commands** — Ordered list of all `tuist scaffold` commands to create the full module structure

8. **Parallel Development Strategy**
   - Phase 1 (Groundwork): sequential steps to establish contracts — scaffold commands, Interface definitions, TestSupport fakes, dependency wiring, build verification
   - Phase 2 (Parallel Streams): independent work streams with what each owns, builds, and what fakes it uses
   - Integration Points: when/how streams merge

9. **Tuist Cache Strategy** — Table of modules with cache recommendation and reasoning

10. **Manual Prerequisites** — Checklist of external setup (services, keys, entitlements, environment)

## Important Rules

- **Always use `tuist scaffold`** for new modules — never create feature/capability/foundation directories manually.
- **Include manual prerequisite steps** for any external services, API keys, or entitlements needed.
- **Reference `Docs/tuist-engineering.md`** for detailed patterns — do not duplicate its content in the system design.
- **Do NOT begin implementation.** This command produces a planning artifact only. Save the file and report back.
- After saving, briefly summarize: number of Features, Capabilities, Foundation modules, and the parallel work streams identified.
