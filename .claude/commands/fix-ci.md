---
description: Fetch failed CI run logs from GitHub Actions and fix the issues
---

You are diagnosing and fixing a failed GitHub Actions CI run. Follow these steps in order.

## Step 1: Find the Failed Run

1. Run `gh run list --limit 5 --json databaseId,status,conclusion,headBranch,displayTitle` to find recent runs
2. Identify the most recent failed run (conclusion: "failure")
3. If no failed runs exist, tell the user all recent runs passed and stop

## Step 2: Fetch the Failure Logs

1. Run `gh run view <run-id> --log-failed` to get only the failed step logs
2. If the output is very long, focus on the last 200 lines: `gh run view <run-id> --log-failed 2>&1 | tail -200`
3. Read the logs carefully and identify the root cause

## Step 3: Diagnose the Issue

Categorize the failure:

- **Compilation error** — a Swift file has syntax errors, missing imports, or type mismatches. Identify the exact file and line.
- **Test failure** — a test assertion failed. Identify which test and what the expected vs actual values were. Remember: test failures indicate bugs in the CODE, not in the tests. Fix the code, not the test.
- **Dependency resolution** — `tuist install` failed. Check `Tuist/Package.swift` for issues.
- **Generation error** — `tuist generate` failed. Check `Project.swift` manifests for issues.
- **Infrastructure** — runner issue, timeout, or Xcode version mismatch. These may not be fixable from code — explain what happened and suggest workarounds.

## Step 4: Fix the Issue

1. Read the file(s) causing the failure
2. Fix the issue
3. Run the fix locally if possible (e.g., `tuist build` or `tuist test <TargetTests>`) to verify before pushing
4. Tell the user what you fixed and why

## Step 5: Verify Locally (if applicable)

If the fix involves code changes (not infrastructure issues), try to verify locally:
- For compilation errors: run `tuist build`
- For test failures: run `tuist test <FailingTestTarget>`

If local verification passes, tell the user. If it fails, diagnose further.

Do NOT automatically commit or push the fix — let the user decide when to commit using `/open-pr` or by asking you to commit.
