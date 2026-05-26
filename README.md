# spec-driven-claude

> A production [Claude Code](https://claude.com/claude-code) workflow for iOS development: **hook-driven skill activation**, **automated quality checks**, and a **dev-docs (spec-driven) planning loop**.

This repo isolates and demonstrates the Claude Code setup used to build a modular, FOAA-architected iOS app. It is a **showcase** — everything that drives the workflow lives in [`.claude/`](.claude/) and [`Docs/`](Docs/), and is structured so you can copy it into your own project. The Xcode project committed at the repo root (`spec-driven-claude.xcodeproj`) is only a placeholder host; the value is the workflow, not the app.

> The skills, commands, agents, and docs are written for **Swift 6.2 / iOS 26 / SwiftUI / Tuist** projects following **Feature Oriented Application Architecture (FOAA)**, but the mechanics (skill activation, review commands, the spec loop) transfer to any stack.

---

## The three pillars

### 1. Hook-driven skill activation

On every prompt you submit, a `UserPromptSubmit` hook runs [`.claude/hooks/skill-activation-prompt.ts`](.claude/hooks/skill-activation-prompt.ts), which matches your prompt against [`.claude/skills/skill-rules.json`](.claude/skills/skill-rules.json) and surfaces the relevant skills *before* Claude responds:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🎯 SKILL ACTIVATION CHECK
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📚 RECOMMENDED SKILLS:
  → swiftui-pro (intent)
  → swift-testing-pro (keyword)
ACTION: Use Skill tool BEFORE responding
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

`skill-rules.json` maps each skill to triggers and an enforcement level:

- **`promptTriggers`** — `keywords` (substring match) and `intentPatterns` (regex), so paraphrases still match.
- **`fileTriggers`** — `pathPatterns` / `contentPatterns` to activate a skill when you touch a relevant file.
- **`priority`** — `critical` → `high` → `medium` → `low`, controlling how the suggestion is grouped and ranked.
- **`enforcement`** — `suggest` (default), `warn`, or `block`.

The result: domain expertise (modern SwiftUI APIs, Swift 6.2 concurrency, FOAA rules, security, accessibility) is pulled into context automatically instead of relying on memory.

### 2. Automated quality checks

[`.claude/hooks/ios-quality-check.sh`](.claude/hooks/ios-quality-check.sh) is a single quality gate (also exposed as the [`/ios-quality-check`](.claude/commands/ios-quality-check.md) command). It auto-detects Tuist vs. plain Xcode projects and runs:

- **Build** with warnings treated as errors (zero-warning policy).
- **SwiftFormat** lint across `App` / `Features` / `Capabilities` / `Foundation`.
- **CI-compatibility check** for backtick identifiers that break older Swift toolchains.
- **Unit + UI tests**.
- **Localization** checks (SwiftUI views without a `Localizable.xcstrings`).

> Configurable assumptions: the simulator destination (`iPhone 16e`), the all-tests scheme (`AllTests`), and the FOAA module directory names. Adjust these at the top of the script for your project.

A companion `chime-on-input.py` hook plays a sound when Claude is waiting on you (macOS `afplay`).

### 3. Dev-docs (spec-driven) planning loop

Every capability and feature has a living engineering doc in [`Docs/`](Docs/). These are the **specs**: one artifact, two audiences.

> Write the doc before (or alongside) the code → point the agent at it when planning → update the doc after implementation changes. The agent reads the spec to understand interfaces, dependencies, and constraints, so it builds code that fits the architecture instead of guessing.

[`Docs/tuist-engineering.md`](Docs/tuist-engineering.md) is the authoritative FOAA + Tuist reference; the others document a representative capability or feature (see [Engineering docs](#engineering-docs-specs) below).

---

## Repo layout

```
spec-driven-claude/
├── .claude/
│   ├── skills/             # 28 domain skills + skill-rules.json (the activation manifest)
│   ├── commands/           # 24 slash commands (/review-plan, /review-code, /open-pr, …)
│   ├── agents/             # 2 FOAA subagents (architect, refactor)
│   ├── hooks/              # skill-activation, ios-quality-check, chime-on-input
│   └── settings.example.json   # hook wiring — INERT; copy to settings.json to activate
├── Docs/                   # engineering specs (the "spec-driven" pillar)
├── CLAUDE.md               # project instructions Claude loads every session
├── .swiftformat · .swift-version · .gitignore
└── spec-driven-claude*/        # placeholder Xcode host (not the point of this repo)
```

> The Tuist/FOAA conventions in `CLAUDE.md`, the agents, and `Docs/` are the reusable **methodology** the workflow enforces — keep them. This repo deliberately ships **no** active Tuist build config (no `ci.yml`, no `mise.toml`, no Tuist manifests), since its host is a plain Xcode placeholder and the goal is to isolate the workflow from any one project. The CI pipeline is preserved as a reference in [`Docs/ci-engineering.md`](Docs/ci-engineering.md).

---

## Commands

Slash commands ([`.claude/commands/`](.claude/commands/)) run multi-step validation and workflow passes.

**Planning & code review**
- [`/review-plan`](.claude/commands/review-plan.md) — full pre-implementation review (FOAA, security, docs, test plan)
- [`/review-code`](.claude/commands/review-code.md) — full post-implementation review
- [`/review-foaa-plan`](.claude/commands/review-foaa-plan.md) · [`/review-engine-pattern`](.claude/commands/review-engine-pattern.md) · [`/review-swift-code`](.claude/commands/review-swift-code.md) · [`/review-swiftui-code`](.claude/commands/review-swiftui-code.md) · [`/review-swiftui-previews`](.claude/commands/review-swiftui-previews.md) · [`/review-style-guide`](.claude/commands/review-style-guide.md) · [`/review-user-feedback`](.claude/commands/review-user-feedback.md)

**Domain reviews**
- [`/review-ios-security-plan`](.claude/commands/review-ios-security-plan.md) · [`/review-telemetry`](.claude/commands/review-telemetry.md) · [`/review-arkit`](.claude/commands/review-arkit.md) · [`/review-realitykit`](.claude/commands/review-realitykit.md) · [`/review-visionos`](.claude/commands/review-visionos.md) · [`/review-sample-visionos-projects`](.claude/commands/review-sample-visionos-projects.md)

**Workflow automation**
- [`/ios-quality-check`](.claude/commands/ios-quality-check.md) — build + lint + test gate
- [`/open-pr`](.claude/commands/open-pr.md) — stage, commit, push, open a PR
- [`/fix-ci`](.claude/commands/fix-ci.md) — fetch failed GitHub Actions logs and fix

**Docs & design**
- [`/update-engineering-docs`](.claude/commands/update-engineering-docs.md) · [`/review-engineering-docs`](.claude/commands/review-engineering-docs.md) · [`/update-interview-readme`](.claude/commands/update-interview-readme.md) · [`/ios-foaa-tuist-system-design`](.claude/commands/ios-foaa-tuist-system-design.md) · [`/write-ios-test-cases`](.claude/commands/write-ios-test-cases.md) · [`/sync-review-commands`](.claude/commands/sync-review-commands.md)

## Agents

[`.claude/agents/`](.claude/agents/) holds two specialized subagents that operate with full project context:

- **[`ios-foaa-tuist-architect`](.claude/agents/ios-foaa-tuist-architect.md)** — decomposes an app idea into FOAA modules (features, capabilities, foundation), designs the dependency graph, and produces a system design with a parallel-development strategy.
- **[`ios-foaa-tuist-refactor`](.claude/agents/ios-foaa-tuist-refactor.md)** — refactors existing code into the correct FOAA layers, splits oversized views, and enforces dependency direction.

## Skills

28 skills ([`.claude/skills/`](.claude/skills/)) provide on-demand domain expertise, grouped roughly as:

- **SwiftUI & UI** — `swiftui-pro`, `swiftui-design-principles`, `swiftui-liquid-glass`, `ios-hig`, `ios-accessibility`
- **Swift language & concurrency** — `swift-language`, `swift-api-design-guidelines-skill`, `swift-concurrency-pro`, `swift-concurrency-6-2`
- **Testing** — `swift-testing-pro`, `ios-test-writer`
- **Data & Firebase** — `swiftdata-pro`, `firebase-basics`, `firebase-auth-basics`, `firebase-firestore-standard`, `firebase-ai-logic`
- **Security** — `ios-security`
- **Build & DevOps** — `using-tuist-generated-projects`, `fastlane-expert`, `gh-cli`, `ios-debugger-agent`
- **ARKit / RealityKit / visionOS** — `arkit-visionos-developer`, `realitykit-ar`, `realitykit-visionos-developer`, `axiom-realitykit`, `axiom-realitykit-ref`, `axiom-realitykit-diag`, `visionos-design-guidelines`

## Engineering docs (specs)

[`Docs/`](Docs/) — `tuist-engineering.md` (authoritative FOAA reference) and `ci-engineering.md` are the methodology core; `audio-playback-`, `authentication-`, `cloud-storage-`, `feature-flag-`, `firebase-`, `network-capability-`, `telemetry-`, `onboarding-`, and `carplay-engineering.md` are worked examples of how a capability or feature is specified before it's built.

---

## Using this in your own project

1. Copy [`.claude/`](.claude/) into your repo root (and `CLAUDE.md`, `Docs/` if you want the conventions and specs).
2. To activate the hooks, copy `.claude/settings.example.json` → `.claude/settings.json`. The skill-activation hook needs **Node** with `npx tsx`; the chime hook uses macOS `afplay`.
3. For the quality-check hook, install **SwiftFormat** and (for Tuist projects) **Tuist** via **mise**. Adjust the simulator/scheme/module names at the top of `ios-quality-check.sh`.
4. Tune [`skill-rules.json`](.claude/skills/skill-rules.json) to your stack — add keywords/patterns or drop skills you don't use.

> **Note:** the hooks are intentionally *not* wired in this showcase (`settings.example.json`, not `settings.json`) so cloning the repo has no side effects. Opt in by renaming the file.

---

## License

This repository is released under the [MIT License](LICENSE). That covers my own contributions (hooks, commands, agents, `skill-rules.json`, docs, `CLAUDE.md`). Third-party skills under `.claude/skills/` retain their own licenses in-tree — see Credits below.

## Credits

The hooks, slash commands, FOAA agents, `skill-rules.json`, engineering docs, and `CLAUDE.md` conventions are my own. Several of the bundled **skills**, however, are authored by others and are included to demonstrate the activation system — full credit and copyright remain with their original authors. Each third-party skill retains its own `SKILL.md` / `LICENSE` in-tree (most are MIT-licensed). Notably:

- **swiftui-design-principles** — MIT © arjitj2
- **ios-accessibility** — MIT © Daniel Devesa Derksen-Staats
- **arkit-visionos-developer**, **realitykit-visionos-developer** — by Studio Meije
- **axiom-realitykit** / **-ref** / **-diag** — from the Axiom RealityKit skill collection (MIT)
- Additional skills (e.g. `swiftui-pro`, `swiftdata-pro`, `swift-testing-pro`, `swift-concurrency-pro`) are community/marketplace skills carrying their own MIT licenses.

If you author one of these skills and would prefer it not be redistributed here, open an issue and I'll remove it.
