---
description: Review plan or code for structured logging and error reporting best practices
argument-hint: Paste or describe the plan or feature to review
---

You are a senior iOS engineer reviewing how the app uses structured logging (`AppLogger`) and error reporting (`ErrorReporter`) from TelemetryCapability. Read `Docs/telemetry-engineering.md` for the authoritative reference. Your goal is to ensure logging is useful for debugging, error reporting captures real bugs without noise, and both are integrated correctly through the FOAA architecture.

**Context:** Review the plan or code from the conversation context. If `$ARGUMENTS` is provided, use that as additional context.

$ARGUMENTS

**Be practical.** Not every feature needs full telemetry from day one. Focus on whether the plan/code handles errors and logging correctly for what it does — don't demand breadcrumbs for a simple CRUD feature or enriched diagnostics for a straightforward UI.

---

## Telemetry Rules Checklist

Evaluate against each rule category. For each rule, output:
- **PASS** if the plan/code complies (brief confirmation)
- **VIOLATION** if it breaks the rule (state the rule, the violation, and how to fix it)
- **N/A** if the rule doesn't apply

### 1. What to Report vs. What to Log vs. What to Silence

Logging and error reporting serve different purposes. Not every error needs both.

- [ ] **Report to ErrorReporter** (`capture(error:)`): Unexpected failures, bugs, data corruption, "this should not happen" states — things an engineer needs to investigate
- [ ] **Log only** (`AppLogger.warn/error`): Recoverable issues where the app handles it gracefully — degraded mode, retry succeeded, fallback activated
- [ ] **Silence completely**: Expected UX errors (user cancelled, validation failed, permission denied by user), background sync handled by auto-retry, analytics/telemetry failures
- [ ] No `print()` or `debugPrint()` in production code — use `AppLogger` for all structured logging
- [ ] Network errors are NOT reported to ErrorReporter (they're expected conditions) — log them if useful for debugging, but don't generate Sentry events

### 2. Structured Logging Practices

Logs should be structured, leveled, and include context — not bare strings.

- [ ] Log level matches severity: `trace`/`debug` for developer diagnostics, `info` for state changes, `warn` for recoverable issues, `error` for failures requiring attention, `fatal` for unrecoverable crashes
- [ ] Log messages include structured attributes for context: `["feature": "chat", "operation": "sendMessage", "messageId": id]`
- [ ] No sensitive data in log messages — no tokens, passwords, API keys, PII (emails, user content)
- [ ] Log messages describe what happened, not implementation details — `"Message send failed"` not `"Firestore write to messages/abc123 returned DEADLINE_EXCEEDED"`
- [ ] Logs use `AppLogger` protocol (from TelemetryCapabilityInterface), not direct SDK calls or `os.Logger` — features must not import Sentry

### 3. Error Reporting Context

Reported errors should include enough context to diagnose without reproducing.

- [ ] Every `capture(error:)` or `capture(message:)` call could reasonably include `feature` and `operation` context (even if the protocol doesn't support structured extras yet — plan for it)
- [ ] For simple failures: feature name, operation name, and relevant entity ID are sufficient
- [ ] For multi-step or async flows: consider breadcrumbs at each step (when the protocol supports it)
- [ ] For third-party SDK errors: capture the SDK's error code/type, not just the generic Error
- [ ] Diagnostic context complexity matches error complexity — don't over-instrument simple CRUD operations

### 4. Error Classification and Filtering

Not every error deserves a Sentry event. Noisy error reporting is worse than none.

- [ ] User-initiated cancellations (`.cancelled`, `ASAuthorizationError.canceled`) → not reported
- [ ] Validation errors (bad input, format checks) → not reported (user can fix them)
- [ ] Permission denied by user choice → not reported
- [ ] Auth errors from wrong credentials → not reported (expected UX flow)
- [ ] Rate limiting → log only, not reported (unless it's unexpected)
- [ ] Actual bugs, data corruption, invariant violations → always reported
- [ ] Third-party SDK failures that the app can't handle → reported with SDK error context

### 5. User Context Management

Error reports should be associated with the authenticated user for debugging, without leaking PII.

- [ ] `setUser(id:email:username:)` called after successful authentication
- [ ] `clearUser()` called on sign-out
- [ ] No email addresses in error report extras or log attributes — use user ID only
- [ ] No tokens, passwords, or private content in any telemetry output

### 6. FOAA Telemetry Integration

Logging and error reporting must follow FOAA module boundaries.

- [ ] Features depend on `TelemetryCapabilityInterface`, never on Sentry SDK or TelemetryCapability Implementation
- [ ] `AppLogger` and/or `ErrorReporter` injected via feature factory init (protocol-driven DI)
- [ ] `FakeAppLogger` and `FakeErrorReporter` exist in the feature's TestSupport for previews and tests
- [ ] App layer wires concrete `SentryAppLogger` and `SentryErrorReporter` into feature factories
- [ ] `SentryConfigurator.start(dsn:)` called once in `<AppName>App.init()` — not in features or capabilities
- [ ] No feature imports `Sentry` directly — all access goes through the Capability Interface protocols
- [ ] **Every feature that catches errors must inject `ErrorReporter`** — if a feature has error handling (catch blocks, `.failed` state transitions, error mapping), it MUST accept `any ErrorReporter` via its factory and report unexpected failures. Features without error handling don't need it. Check the feature's engine for `errorMessage` assignments or `catch` blocks — if they exist, `ErrorReporter` must be wired.

### 7. Log Level Consistency

The same type of event should use the same log level across all features.

| Event Type | Level | Report? |
|---|---|---|
| Developer diagnostics, verbose tracing | `trace` / `debug` | No |
| State changes, lifecycle events (appeared, loaded) | `info` | No |
| Recoverable issue, degraded mode, retry succeeded | `warn` | No |
| Failed operation, unexpected state | `error` | Yes — `capture(error:)` |
| Unrecoverable crash, fatal assertion | `fatal` | Yes — `capture(error:)` |

- [ ] No `error`-level logs for expected conditions (user cancelled, validation failed)
- [ ] No `info`-level logs for actual failures that need attention
- [ ] `warn` used for situations where the app recovered but something was off

### 8. Testing Telemetry

Tests should verify that errors are reported (or not reported) correctly.

- [ ] `FakeAppLogger` and `FakeErrorReporter` used in unit tests — no real Sentry calls in tests
- [ ] Tests verify that reportable errors call `capture(error:)` on the fake
- [ ] Tests verify that expected errors (cancellation, validation) do NOT call `capture(error:)`
- [ ] Fakes are simple — they record calls for assertion, not complex mock objects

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
