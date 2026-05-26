# FeatureFlagCapability

## Overview

FeatureFlagCapability wraps Firebase Remote Config behind a `FeatureFlagClient` protocol, allowing the App layer to remotely enable or disable features without app updates. Feature flags are a **composition-layer concern only** — no Feature module depends on this Capability. The App layer reads flag values and decides which features to show.

## Architecture

### Module Structure

| Target | Purpose |
|--------|---------|
| `FeatureFlagCapabilityInterface` | `FeatureFlagClient` protocol, `FeatureFlag` enum, `FeatureFlagError` enum |
| `FeatureFlagCapability` | `FirebaseFeatureFlagClient` wrapping Firebase Remote Config |

### Dependencies

```
FeatureFlagCapabilityInterface → (nothing — zero deps)
FeatureFlagCapability → FeatureFlagCapabilityInterface
                      → FirebaseRemoteConfig (external)
```

**Consumed by:**
- App layer only (imports Implementation for wiring, checks flags to gate feature tabs)
- No Feature module depends on `FeatureFlagCapabilityInterface`

### Key FOAA Pattern: Feature Flags Are Composition Concerns

Unlike `AuthenticationCapabilityInterface` (which features depend on for the `AuthenticationClient` protocol), no feature module imports `FeatureFlagCapabilityInterface`. Feature gating happens entirely in `ContentView.swift`:

```swift
if flagValues[.stepCounterEnabled] ?? FeatureFlag.stepCounterEnabled.defaultValue {
    Tab("Steps", systemImage: "figure.step.training") { ... }
}
```

Features remain unaware of whether they're behind a flag. This keeps them pure and independently testable.

## Interface

### FeatureFlag Enum

The `FeatureFlag` enum is the single source of truth for all feature flag keys and their defaults:

```swift
public enum FeatureFlag: String, Sendable, CaseIterable, Hashable {
    case stepCounterEnabled = "ff_step_counter_enabled"
    case badgesEnabled = "ff_badges_enabled"
    case chatEnabled = "ff_chat_enabled"

    public var defaultValue: Bool { ... }
}
```

- Raw values are Firebase Remote Config keys
- Defaults are `true` — features are visible unless explicitly disabled remotely
- `CaseIterable` enables bulk operations (setting defaults, reading all values)

### FeatureFlagClient Protocol

```swift
public protocol FeatureFlagClient: Sendable {
    func fetchAndActivate() async throws
    func boolValue(for flag: FeatureFlag) -> Bool
    var flagChanges: AsyncStream<[FeatureFlag: Bool]> { get }
}
```

- `fetchAndActivate()` — fetches remote values and activates them; called once at startup
- `boolValue(for:)` — synchronous read of current value (defaults if not yet fetched)
- `flagChanges` — real-time stream emitting whenever any flag changes

## Implementation

`FirebaseFeatureFlagClient` wraps Firebase Remote Config:

- Sets in-app defaults from `FeatureFlag.allCases` in `init()`
- Uses `remoteConfig.fetchAndActivate()` for initial fetch
- Uses `remoteConfig.addOnConfigUpdateListener` for real-time updates — logs a warning via `os.Logger` if an update fails (previously these errors were silently swallowed)
- Maps errors to `FeatureFlagError` domain enum (pure error types, no `LocalizedError` conformance)
- Listener handle cleaned up via `onTermination` on the `AsyncStream`

## Adding a New Feature Flag

1. **Add a case to `FeatureFlag`** in `Capabilities/FeatureFlagCapability/Interface/Sources/FeatureFlag.swift`:
   ```swift
   case profileEnabled = "ff_profile_enabled"
   ```
   Add the default value in the `defaultValue` computed property.

2. **Add the key in Firebase Console** → Remote Config → Create parameter with the same key string and a default boolean value.

3. **Add conditional logic in `App/Sources/ContentView.swift`**:
   ```swift
   if flagValues[.profileEnabled] ?? FeatureFlag.profileEnabled.defaultValue {
       Tab("Profile", systemImage: "person") { ... }
   }
   ```

4. **Update the `allCases` count test** in `App/Tests/FeatureFlagTests.swift` to match the new count.

## Firebase Console Setup

In the Firebase Console for this project:

1. Navigate to Remote Config
2. Create boolean parameters matching `FeatureFlag` raw values:
   - `ff_step_counter_enabled` → default `true`
   - `ff_badges_enabled` → default `true`
3. Publish the config

Without this setup, the app uses in-app defaults (all `true`) and behaves as if all features are enabled.

## Testing

Since no Feature module depends on `FeatureFlagCapabilityInterface`, there is no feature-level TestSupport for this Capability. Instead:

- `FakeFeatureFlagClient` lives in `App/Tests/` for App-layer test use
- Tests cover: `FeatureFlag` enum values, `FeatureFlagError` descriptions, `FakeFeatureFlagClient` behavior (overrides, fetch, stream)
- Run with `tuist test Sample`

## Known Limitations

- **No string/number flags:** Only boolean flags are supported via `boolValue(for:)`. Adding string or numeric Remote Config values would require extending the protocol.
- **Fetch interval:** Production fetch interval is 1 hour. During development, manually set `minimumFetchInterval` to 0 in `FirebaseFeatureFlagClient.init()`.
- **No per-user targeting:** Remote Config conditions (targeting by user property, analytics audience, etc.) are configured in the Firebase Console, not in code.
- **Tab animation:** When flags change at runtime via real-time listener, tabs appearing/disappearing may cause abrupt UI changes. Consider debouncing or animating the transition in a follow-up.
