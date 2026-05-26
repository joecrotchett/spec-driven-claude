---
description: Run iOS quality checks — build (zero warnings), SwiftFormat lint, and all tests
---

Run the iOS quality check script to verify code quality. Execute the following shell command with a 10-minute timeout and report the results:

```
"$HOME/.claude/hooks/ios-quality-check.sh"
```

**Use a timeout of 600000ms** when running this command — builds and tests can take several minutes. If the script times out, tell the user and suggest running `tuist build` and `tuist test AllTests` manually.

The script auto-detects the project type:
- **Tuist projects** (detected via `Tuist.swift`): uses `tuist build` and `tuist test`, auto-runs `tuist generate` if no workspace exists, lints all source directories (App/, Features/, Capabilities/, Foundation/)
- **Standard Xcode projects**: uses `xcodebuild` with auto-detected scheme

The script runs these checks:
1. **Build** — zero tolerance for errors and warnings
2. **SwiftFormat lint** — may be SKIPPED if SwiftFormat is not installed (this is fine, not a failure)
3. **CI compatibility** — catches commas in backtick function identifiers that compile locally but fail on CI runners with older Swift toolchains
4. **Unit tests** — all test targets
5. **UI tests** — if any exist (Tuist projects only)
6. **Localization** (Tuist only) — warns if feature modules with SwiftUI views are missing `Localizable.xcstrings`, or if the string catalog exists but `Implementation/Resources` isn't enabled in `buildableFolders`

After the script completes, analyze the output:

- If all checks pass (or lint is SKIPPED), confirm everything is green.
- If any check fails, diagnose the failures and fix them. Follow these rules:
  - **Build failures**: Fix the code causing errors or warnings. For Tuist projects, if the build fails because the workspace is stale, run `tuist generate` first.
  - **SwiftFormat failures**: Run `swiftformat` to auto-fix, or fix manually if the rule conflicts with project conventions.
  - **Test failures**: Test failures indicate bugs in the CODE, not in the tests. Always fix the code to match expected behavior. Never change a test to match buggy code.
  - **Tuist manifest errors**: If errors mention `Project.swift` or manifest issues, check `Tuist/ProjectDescriptionHelpers/` and feature `Project.swift` files for syntax or dependency issues.

After fixing, re-run the quality check to confirm all checks pass.

## Refactoring Review

After the automated checks pass (or while diagnosing failures), perform a manual refactoring review of the files changed in the current session.

Specifically look for:
- Code in the wrong FOAA layer (business logic in App, types in Implementation that should be in Interface, SDK usage without a Capability wrapper)
- Views over 300 lines or using computed properties as subviews instead of separate `View` structs
- Import statements that violate dependency direction (Feature importing another Feature's Implementation, Feature importing a 3rd-party SDK directly)
- Duplicated utilities across features that should be extracted to Foundation
- Missing or stale TestSupport fakes after Interface changes

**Judgment guidelines:** Only recommend refactoring that reduces complexity or prevents real problems. Do NOT recommend:
- Extracting abstractions for code that's only used once
- Moving types to Interface "just in case" another feature might need them someday
- Creating Foundation modules for utilities shared by only one feature
- Splitting small views that are cohesive and readable as-is
- Adding protocols where a concrete type works fine

The goal is less complexity, not more structure. Three similar lines of code are better than a premature abstraction.

Report any findings as **refactoring recommendations** — these are suggestions, not blockers. Format as:

```
REFACTORING RECOMMENDATIONS:
- [file:line] [description of what to refactor and why]
```

If no refactoring opportunities are found, output `REFACTORING: No recommendations.`
