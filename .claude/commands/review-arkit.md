---
description: Review plan or code for ARKit best practices — session lifecycle, authorization, data providers, anchor processing
argument-hint: Paste or describe the plan or feature to review
---

You are a senior iOS/visionOS engineer reviewing ARKit usage in this FOAA project. Your goal is to ensure proper ARKitSession lifecycle management, authorization handling, correct data provider usage, and reliable anchor processing with RealityKit integration.

**Context:** Review the plan or code from the conversation context. If `$ARGUMENTS` is provided, use that as additional context.

$ARGUMENTS

**Be practical.** Simple AR experiences that only use `AnchorEntity` with plane detection on iOS don't need full `ARKitSession` management — `RealityView` handles tracking automatically via `RealityViewCameraContent`. Only flag session/provider patterns when visionOS providers or advanced iOS tracking is involved.

---

## ARKit Principles

ARKit on visionOS and iOS use different APIs:

- **visionOS**: `ARKitSession` with data providers (`WorldTrackingProvider`, `HandTrackingProvider`, `PlaneDetectionProvider`, etc.). Providers expose `anchorUpdates` async sequences.
- **iOS (18+)**: `RealityView` handles world tracking automatically. `AnchorEntity` provides surface-based placement. `SpatialTrackingSession` enables advanced tracking modes.
- **iOS (pre-18)**: `ARView` with `ARSession` and configuration objects.
- **Both**: Authorization must be requested before accessing tracking data. Device capability varies.

---

## ARKit Rules Checklist

Evaluate against each rule category. For each rule, output:
- **PASS** if the plan/code complies (brief confirmation)
- **VIOLATION** if it breaks the rule (state the rule, the violation, and how to fix it)
- **N/A** if the rule doesn't apply

### 1. Session Lifecycle

ARKit sessions must be properly created, maintained, and torn down.

- [ ] `ARKitSession` instance kept as a strong reference (sessions stop on deinit)
- [ ] One session per immersive experience — providers reused when possible
- [ ] Session started with `run(_:)` passing required providers
- [ ] Session stopped and all async tasks cancelled when leaving the immersive space
- [ ] Session not started until the immersive space or AR view is active
- [ ] No blocking the main actor while awaiting provider updates

### 2. Authorization

Authorization must be requested before tracking data is accessed.

- [ ] `requestAuthorization(for:)` called before running the session with providers that require it
- [ ] Authorization denial handled gracefully — fallback UI shown, not a crash or blank screen
- [ ] Required Info.plist keys present: `NSWorldSensingUsageDescription` (world/plane/scene), `NSHandsTrackingUsageDescription` (hands), `NSCameraUsageDescription` (camera on iOS)
- [ ] On iOS, camera permission checked and requested before showing AR view
- [ ] `ARKitSession.events` observed for authorization changes during the session

### 3. Data Providers

Correct provider selection and configuration for the feature.

- [ ] Provider matches the tracking need: `WorldTrackingProvider` for device pose, `PlaneDetectionProvider` for surfaces, `HandTrackingProvider` for hands, `SceneReconstructionProvider` for mesh, etc.
- [ ] Provider presentation requirements met (some require immersive space, others work in shared space)
- [ ] Simulator limitations considered: `WorldTrackingProvider` is the only provider that works in the visionOS Simulator — all other providers (Plane, Hand, Scene, Room, Image, Object) require a physical device
- [ ] Code using `WorldTrackingProvider` in the simulator tested on device — the simulator does NOT require an open `ImmersiveSpace` for world tracking, but the device DOES
- [ ] Platform-appropriate API used: `ARKitSession` + providers on visionOS, `RealityViewCameraContent` on iOS 18+
- [ ] `ARView` not used on visionOS — `RealityView` is the correct choice
- [ ] On iOS, `SpatialTrackingSession.Configuration` used for advanced tracking modes (iOS 18+)
- [ ] Unsupported tracking modes handled from `SpatialTrackingSession.run()` result

### 4. Anchor Processing

Anchor updates must be consumed and reconciled with RealityKit entities.

- [ ] `anchorUpdates` async sequence consumed to process added, updated, and removed anchors
- [ ] Anchor IDs normalized to an internal state model for reliable entity mapping
- [ ] Removed anchors trigger corresponding entity removal from the scene
- [ ] Updated anchors update the corresponding entity transforms
- [ ] Anchor processing runs in a structured `Task` that is cancelled on teardown

### 5. RealityKit Integration

ARKit data should bridge cleanly into RealityKit rendering.

- [ ] `RealityView` used for presentation (not `ARView` on visionOS)
- [ ] `AnchorEntity` used for surface-based placement on iOS (`.plane(.horizontal)`, `.plane(.vertical)`)
- [ ] `AnchorEntity` minimum bounds sized appropriately (smaller = faster detection, larger = more stable)
- [ ] ARKit streams treated as authoritative — rendering logic stays in RealityKit
- [ ] Image tracking anchors reference images in "AR Resources" asset catalog

### 6. Device & Permission Checks

Not all devices support all AR features.

- [ ] AR device capability checked before presenting AR UI (`ARWorldTrackingConfiguration.isSupported` on iOS)
- [ ] Fallback UI shown on unsupported devices (e.g., `ContentUnavailableView`)
- [ ] Camera permission denial shows actionable message directing to Settings
- [ ] Provider-specific hardware requirements checked (LiDAR for scene reconstruction, TrueDepth for face tracking)
- [ ] No assumption about room size, lighting, or physical environment

### 7. Error Handling

Session errors and authorization changes handled gracefully.

- [ ] `ARKitSession.events` observed for `.dataProviderStateChanged`, `.authorizationChanged`, and errors
- [ ] Provider errors do not crash — degraded experience shown instead
- [ ] User-facing error messages follow the project's user feedback guidelines (no raw error strings)
- [ ] Transient tracking loss handled with visual feedback (coaching overlay or retry)
- [ ] In FOAA, ARKit session management wrapped in a Capability — features depend on Interface only

---

## Output Format

For each rule category (1-7):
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
