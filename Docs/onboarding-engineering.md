# OnboardingFeature

## Overview

OnboardingFeature guides new users through location and notification permission requests after authentication (or after skipping auth). It's a two-step flow: location permission → notification permission. Users can skip individual steps or the entire flow. Completion is persisted to the user's Firestore profile for authenticated users; anonymous users complete without Firestore interaction.

## Architecture

### Module Structure

| Target | Purpose |
|--------|---------|
| `OnboardingFeatureInterface` | `OnboardingFeatureFactory` protocol, `LocationPermissionRequester` protocol, `NotificationPermissionRequester` protocol |
| `OnboardingFeature` | `DefaultOnboardingFeatureFactory`, `OnboardingEngine`, step views, concrete permission requesters |
| `OnboardingFeatureTestSupport` | `FakeAppLogger`, `FakeErrorReporter`, `FakeLocationPermissionRequester`, `FakeNotificationPermissionRequester` |
| `OnboardingFeatureTests` | Swift Testing unit tests for engine (41 tests) |
| `OnboardingFeatureExampleApp` | Standalone app using fakes |

### Dependencies

```
OnboardingFeatureInterface → (nothing — zero deps)
OnboardingFeature → OnboardingFeatureInterface
                  → AuthenticationFeatureInterface (UserProfileRepository, UserProfile)
                  → AuthenticationCapabilityInterface (transitive)
                  → TelemetryCapabilityInterface (AppLogger, ErrorReporter)
                  → DesignSystem
                  → CommonFoundation
OnboardingFeatureTestSupport → OnboardingFeatureInterface
                              → AuthenticationFeatureInterface
                              → TelemetryCapabilityInterface
OnboardingFeatureTests → all above + AuthenticationFeatureTestSupport (FakeUserProfileRepository)
```

## Key Types

### `OnboardingEngine` (`@Observable @MainActor`)

State: `currentStep` (`.location` / `.notifications`), `isLoading`, `errorMessage`

Dependencies: `any UserProfileRepository`, `any AppLogger`, `any ErrorReporter`, `any LocationPermissionRequester`, `any NotificationPermissionRequester`, `userId: String?`, `onComplete: () -> Void`

Methods:
- `continueAction()` — requests permission for current step, advances
- `skipStep()` — advances without requesting permission
- `skipAll()` — skips entire flow, marks complete
- `markOnboardingComplete()` — saves to Firestore (authenticated) or completes directly (anonymous)

### Permission Requester Protocols

Defined in Interface for testability:
- `LocationPermissionRequester` — wraps `CLLocationManager.requestWhenInUseAuthorization()`
- `NotificationPermissionRequester` — wraps `UNUserNotificationCenter.requestAuthorization()`

Concrete implementations in Implementation; configurable fakes in TestSupport.

### `OnboardingStep` (enum, `String` raw values)

`.location`, `.notifications` — raw values enable structured log attributes.

## Flows

### Authenticated User
1. Sign in/sign up → ContentView shows onboarding
2. Location step → tap Continue → native permission dialog → advance to notifications
3. Notification step → tap Continue → native permission dialog → `markOnboardingComplete()`
4. Fetch profile, set `hasCompletedOnboarding = true`, save to Firestore → `onComplete()`
5. ContentView transitions to TabView

### Anonymous User (skipped auth)
1. Tap Skip on welcome screen → ContentView bypasses onboarding entirely, goes directly to TabView (Music tab)

### Skip Behavior
- **Skip button (onboarding screens):** Skips the entire remaining onboarding flow immediately via `skipAll()` — calls `markOnboardingComplete()` and transitions to TabView
- **Continue button:** Requests permission for the current step, then advances to the next step

## Error Handling

- **Firestore save failure:** `ErrorBanner` shown above buttons, Continue/Skip remain active for retry
- **Error message:** `"Something went wrong. Please try again."` via `String(localized:bundle:.module)`
- **Permission denial:** Not an error — logged as `.info`, flow advances normally

## Telemetry

Structured `.info` logging at each state transition with `["feature": "onboarding", "step": step.rawValue]` attributes.

| Event | Level | Report? |
|-------|-------|---------|
| Step transition, permission result | `.info` | No |
| Onboarding completed / skipped | `.info` | No |
| Onboarding completed (anonymous) | `.info` | No |
| Firestore save failure | `.error` | Yes — `capture(error:)` |

## Testing

41 engine tests organized by SVIBE methodology: States (8), Validation (4), Interactions (6), Boundaries (2), Errors (5), Telemetry (8), Persistence (2), Anonymous (5), plus version test.

All tests inject fakes via `makeEngine()` helper. Recording fakes (`FakeAppLogger.loggedMessages`, `FakeErrorReporter.capturedErrors`) enable telemetry assertions.
