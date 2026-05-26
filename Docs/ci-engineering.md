# CI Engineering Guide

This document covers the continuous integration system. It explains how the GitHub Actions workflow builds and tests code, how the `/open-pr` command streamlines the PR workflow, and how to troubleshoot the CI pipeline.

---

## Overview

Every push to `main` and every PR triggers an automated build and full test suite on a macOS runner. This catches compilation errors, test regressions, and missing dependencies before code reaches the main branch.

---

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    GitHub Repository                     │
├─────────────────────────────────────────────────────────┤
│                                                          │
│  Push to main ──► CI Workflow (macos-15)                 │
│                   ├── mise install (Tuist)               │
│                   ├── tuist install (SPM deps)           │
│                   ├── tuist generate                     │
│                   ├── tuist build                        │
│                   └── tuist test AllTests                  │
│                                                          │
│  PR opened ────► CI Workflow (same as above)             │
│                                                          │
└─────────────────────────────────────────────────────────┘
```

One workflow file in `.github/workflows/`:

| Workflow | File | Runner | Trigger |
|----------|------|--------|---------|
| CI | `ci.yml` | `macos-15` | Push to `main`, PRs targeting `main` |

---

## CI Workflow (`ci.yml`)

> This showcase repo's host is a plain Xcode project (no Tuist manifests), so no live GitHub Action ships in `.github/`. The Tuist CI is preserved below as the reference artifact — drop it into `.github/workflows/ci.yml` in a real Tuist/FOAA project.

```yaml
name: CI

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

jobs:
  build-and-test:
    runs-on: macos-15
    timeout-minutes: 30

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Install mise & tools
        uses: jdx/mise-action@v2

      - name: Cache SPM packages
        uses: actions/cache@v4
        with:
          path: Tuist/.build
          key: spm-${{ runner.os }}-${{ hashFiles('Tuist/Package.swift') }}
          restore-keys: |
            spm-${{ runner.os }}-

      - name: Resolve dependencies
        run: tuist install

      - name: Generate project
        run: tuist generate --no-open

      - name: Build
        run: tuist build

      - name: Test
        run: tuist test AllTests
```

### Trigger Events

- **Push to `main`** — validates that merged code compiles and passes tests
- **Pull request targeting `main`** — validates PR changes before merge

### Runner

Uses `macos-15` because iOS builds require Xcode and the iOS simulator. Linux runners cannot build iOS targets.

### Steps

1. **Checkout** — `actions/checkout@v4`
2. **Install mise & tools** — `jdx/mise-action@v2` reads `mise.toml` and installs Tuist at the pinned version (4.99.0). No manual Tuist installation needed.
3. **Cache SPM packages** — Caches `Tuist/.build` keyed on `Tuist/Package.swift` hash. Firebase SDK resolution is slow (~5-10 minutes uncached), so this cache is critical for CI performance.
4. **Resolve dependencies** — `tuist install` fetches SPM packages declared in `Tuist/Package.swift`.
5. **Generate project** — `tuist generate --no-open` creates `.xcodeproj`, `.xcworkspace`, and `Derived/` files from Tuist manifests.
6. **Build** — `tuist build` compiles all targets with zero tolerance for errors and warnings.
7. **Test** — `tuist test AllTests` runs all unit test targets across all modules in the iOS simulator. The `AllTests` scheme is defined in `Workspace.swift` and explicitly lists every test target — without it, Tuist's auto-generated scheme silently skips feature, capability, and foundation tests.

### Concurrency

Uses a concurrency group keyed on `workflow-ref` with `cancel-in-progress: true`. When you push multiple commits quickly, only the latest CI run continues — earlier runs are cancelled to save runner minutes.

### Timeout

30 minutes. Most runs complete in 10-15 minutes. The timeout catches CI hangs without being too aggressive.

---

## `/open-pr` Command

A custom Claude Code command (`~/.claude/commands/open-pr.md`) that automates the full PR workflow:

```
Local changes → Feature branch → Commit → Push → PR with description
```

### Usage

In Claude Code, run:
```
/open-pr
```

### What It Does

1. **Validates** — checks for git repo, remote, `gh` auth, and uncommitted changes
2. **Branches** — creates a feature branch from `main` (auto-generates name like `feature/add-cloud-storage`) or uses current non-main branch
3. **Commits** — stages files explicitly (avoids secrets), generates commit message matching repo conventions
4. **Pushes** — pushes branch with upstream tracking
5. **Creates PR** — uses `gh pr create` with auto-generated title and body (summary + test plan checklist)
6. **Reports** — outputs the PR URL

### Branch Naming

Auto-generated names use kebab-case with a prefix:
- `feature/` — new functionality
- `fix/` — bug fixes
- `refactor/` — code restructuring
- `docs/` — documentation changes
- `ci/` — CI/CD changes

---

## Troubleshooting

### CI Build Fails: "SDK not found"

iOS 26 SDK requires Xcode 26+. If the GitHub-hosted `macos-15` runner doesn't include the required Xcode version:
- Check available Xcode versions on the runner: add a step `xcodebuild -version`
- Select a specific Xcode: `sudo xcode-select -s /Applications/Xcode_16.x.app`
- Consider using a newer runner label when available (e.g., `macos-16`)

### CI Build Fails: "external dependencies not found"

The `tuist install` step failed or was skipped. This means SPM packages weren't resolved. Check:
- Is `Tuist/Package.swift` present and valid?
- Did the cache restore a stale `Tuist/.build`? Clear the cache by updating the cache key.

### SPM Resolution Is Slow

First run without cache takes 5-10 minutes due to Firebase SDK's large dependency tree. Subsequent runs use the cached `Tuist/.build` directory. If the cache key changes (because `Tuist/Package.swift` was modified), resolution runs again.

### Tests Fail in CI but Pass Locally

- **Timing issues:** CI runners are slower. Tests with `Task.sleep` or timing-dependent assertions may be flaky. Use deterministic waits or increase tolerances.
- **Simulator differences:** CI uses a default simulator. Specify a device if needed: `tuist test -- -destination 'platform=iOS Simulator,name=iPhone 16'`
- **Missing entitlements:** HealthKit entitlements work in the simulator but may require additional configuration for certain test scenarios.

### Concurrency: Previous Run Still Active

The `cancel-in-progress: true` setting should handle this. If stale runs persist, check the concurrency group key matches `${{ github.workflow }}-${{ github.ref }}`.
