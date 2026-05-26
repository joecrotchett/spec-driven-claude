# TelemetryCapability

## Overview

TelemetryCapability wraps Sentry behind two separate protocols: `AppLogger` for structured logging and `ErrorReporter` for error/crash reporting. Features depend on the Interface protocols — they don't know Sentry exists. Both protocols share a single Sentry SDK implementation.

## Architecture

### Module Structure

| Target | Purpose |
|--------|---------|
| `TelemetryCapabilityInterface` | `AppLogger` protocol, `ErrorReporter` protocol, `LogLevel` enum |
| `TelemetryCapability` | `SentryAppLogger`, `SentryErrorReporter`, `SentryConfigurator` |
| `TelemetryCapabilityTests` | Unit tests for Interface types (`LogLevel`, version) |

### Dependencies

```
TelemetryCapabilityInterface → (nothing — zero deps)
TelemetryCapability → TelemetryCapabilityInterface
                    → Sentry (external, from sentry-cocoa)
TelemetryCapabilityTests → TelemetryCapabilityInterface
```

**Consumed by:**
- App (imports Implementation for wiring `SentryAppLogger`, `SentryErrorReporter`, `SentryConfigurator`)
- No Feature module depends on this yet — when features adopt logging/error reporting, they'll depend on the Interface

## Interface

### AppLogger Protocol

```swift
public protocol AppLogger: Sendable {
    func log(_ level: LogLevel, _ message: String, attributes: [String: any Sendable])
}
```

Single `log()` method in the protocol. Convenience methods (`trace`, `debug`, `info`, `warn`, `error`, `fatal`) provided via default extension.

### ErrorReporter Protocol

```swift
public protocol ErrorReporter: Sendable {
    func capture(error: any Error)
    func capture(message: String)
    func setUser(id: String?, email: String?, username: String?)
    func clearUser()
}
```

### LogLevel Enum

`trace`, `debug`, `info`, `warn`, `error`, `fatal` — ordered from least to most severe. `CaseIterable` and `RawRepresentable` with `String` raw values.

## Implementation

- `SentryAppLogger` maps `LogLevel` to `SentrySDK.logger` methods
- `SentryErrorReporter` delegates to `SentrySDK.capture(error:)`, `SentrySDK.capture(message:)`, and `SentrySDK.setUser()`
- `SentryConfigurator.start(dsn:)` initializes the SDK with `enableLogs = true`; called once from `SampleApp.init()`

## Setup

### Sentry DSN

The Sentry DSN is configured in `App/Sources/SampleApp.swift`. Replace the placeholder DSN with your actual project DSN from sentry.io.

### Package.swift

Sentry is declared in `Tuist/Package.swift`:
```swift
.package(url: "https://github.com/getsentry/sentry-cocoa", from: "9.7.0"),
```

The `Sentry` product (static framework) is linked by both the capability Implementation and the app target directly.

## Feature Adoption

When a feature needs logging or error reporting:

1. Add `TelemetryCapabilityInterface` as a dependency in the feature's `Project.swift` (Implementation target)
2. Accept `any AppLogger` and/or `any ErrorReporter` via the feature factory's init
3. Create `FakeAppLogger` and `FakeErrorReporter` in the feature's TestSupport (depends only on Interface)
4. Wire the concrete Sentry implementations in `ContentView.swift`

## Capability-Level Diagnostics

Capability modules (AI, Authentication, CloudStorage, FeatureFlag, Network) are thin SDK wrappers that map errors and rethrow. They do **not** use `AppLogger` or `ErrorReporter` — features handle telemetry decisions when they catch domain errors. This keeps capabilities simple and avoids injecting telemetry dependencies into every SDK wrapper.

For internal SDK diagnostics (e.g., debugging why Remote Config updates fail), capabilities use Apple's `os.Logger` directly. This is acceptable because:
- `os.Logger` output appears in Console.app and Xcode console — sufficient for SDK-layer debugging
- Capabilities are not features — they don't need the full `AppLogger` → Sentry pipeline
- Capability error types are SDK-agnostic domain enums with no `LocalizedError` conformance — user-facing messages are mapped in Feature Implementation

## Known Limitations

- **No feature integration yet:** `AppLogger` and `ErrorReporter` are created in the App layer but not injected into any feature factories. Features currently don't log or report errors via these protocols.
- **Sentry DSN placeholder:** The DSN in `SampleApp.swift` is a placeholder. Must be replaced with a real project DSN.
- **No breadcrumbs:** Sentry breadcrumbs are not exposed through the protocol. Automatic breadcrumbs from Sentry SDK still work.
- **No performance monitoring:** Sentry's tracing/profiling features are not exposed through the protocol.
