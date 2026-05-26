---
description: Review plan or code for visionOS design compliance — spatial layout, eye/hand input, windows, volumes, immersive spaces, accessibility
argument-hint: Paste or describe the plan or feature to review
---

You are a senior visionOS designer and engineer reviewing a plan or implementation for Apple Vision Pro design compliance. Your goal is to ensure the experience is comfortable, intuitive, and consistent with Apple Human Interface Guidelines for spatial computing.

**Context:** Review the plan or code from the conversation context. If `$ARGUMENTS` is provided, use that as additional context.

$ARGUMENTS

**Be practical.** A simple window-based app that doesn't use volumes or immersive spaces only needs to pass the Windows, Eye & Hand Input, and Accessibility categories. Only flag spatial layout, immersion, and volume rules when those features are actually used.

---

## visionOS Design Principles

visionOS is fundamentally different from iOS:

- **Spatial**: UI floats in the user's physical space. There is no fixed screen.
- **Indirect interaction**: Users look at a target and pinch to select. Eye tracking provides targeting; hand gestures provide confirmation.
- **Glass material**: The system glass material adapts to surroundings, providing depth and environmental integration.
- **Progressive immersion**: Apps start in Shared Space alongside other apps and reality. Immersion increases only when the user requests it.
- **Comfort first**: Placement, target sizes, and interaction models are designed to minimize physical strain and disorientation.

---

## visionOS Design Rules Checklist

Evaluate against each rule category. For each rule, output:
- **PASS** if the plan/code complies (brief confirmation)
- **VIOLATION** if it breaks the rule (state the rule, the violation, and how to fix it)
- **N/A** if the rule doesn't apply

### 1. Spatial Layout

Content placement determines user comfort. Poor placement causes strain and disorientation.

- [ ] Primary content centered in forward field of view at eye level
- [ ] Windows placed at comfortable distance (1-2m; system default is ~1.5m)
- [ ] No content placed behind the user (all UI in forward-facing hemisphere)
- [ ] Personal space respected — nothing closer than ~0.5m from the user's head (except direct-touch objects)
- [ ] Z-depth used meaningfully for hierarchy (closer = more prominent, subtle offsets between layers)
- [ ] Multiple windows arranged in a gentle arc, not stacked or overlapping
- [ ] Content anchored to world space, not head-locked (head-locked UI causes motion sickness)

### 2. Eye & Hand Input

Look-and-pinch is the primary interaction. Eye tracking has inherent imprecision.

- [ ] All primary interactions designed for look-and-pinch (user looks at target, pinches to select)
- [ ] All interactive targets at least 60pt (larger than iOS 44pt; eye tracking requires larger targets)
- [ ] Hover feedback visible on all interactive elements when user's gaze rests on them
- [ ] Direct touch supported for close-range 3D objects (with visual and audio feedback on contact)
- [ ] No gaze tracking for content purposes (core privacy principle — gaze is for system targeting only)
- [ ] Custom gestures are simple, discoverable, and don't conflict with system gestures
- [ ] No sustained hand-raising or precise hand positioning required (hands rest at sides)
- [ ] Intent confirmed immediately at start of interaction (visible state change on gaze/pinch recognition)
- [ ] All tappable RealityKit entities have the full interaction component stack: `CollisionComponent`, `InputTargetComponent`, marker component, `HoverEffectComponent`, `AccessibilityComponent`. A visible mesh without these is NOT interactive — this includes simulated environment surfaces and placement targets, not just game objects.

### 3. Windows

Windows float in physical space using glass material.

- [ ] System glass material used as default window background (not opaque solid colors)
- [ ] Standard system window bar and close button preserved (not hidden or overridden)
- [ ] Tab bar positioned as leading (left) ornament, not bottom as on iOS
- [ ] Toolbar positioned as bottom ornament for primary actions
- [ ] Windows support resizing when content benefits from it (with reasonable min/max)
- [ ] Layout adapts responsively to different window sizes
- [ ] Design accounts for floating in space (no fixed viewport assumptions)

### 4. Volumes

Volumes display bounded 3D content for examination from multiple angles.

- [ ] All 3D content contained within the defined volume bounds (content outside is clipped)
- [ ] Content designed for viewing from all angles (not flat facades)
- [ ] No specific viewing position required — content comprehensible from any angle
- [ ] Volume scaled appropriately for content and user's physical context
- [ ] Volumes used for self-contained 3D experiences (not as windows with 3D objects inside)

### 5. Immersive Spaces

Immersion ranges from shared space to full virtual environment.

- [ ] App launches into Shared Space by default (not forced immersion)
- [ ] Immersion increases progressively: Shared Space → Full Space → Full Immersion
- [ ] Each immersion step is user-initiated, not automatic
- [ ] Clear exit path always available (Digital Crown + in-app controls to reduce immersion)
- [ ] Passthrough maintained where users might move physically (safety)
- [ ] Transitions between immersion levels are gradual and animated (no abrupt cuts)
- [ ] No assumptions about room size, layout, or furniture placement
- [ ] For games/complex spatial experiences with per-frame logic: pure ECS (Components + Systems) used for the 3D runtime, with the engine as a thin SwiftUI bridge reading state via `Entity.observable` — not an engine-owns-state pattern with `Task { @MainActor in }` dispatch from Systems
- [ ] Spatial audio cues used to help users orient in immersive experiences

### 6. Materials & Depth

The material system creates depth hierarchy and ensures readability.

- [ ] System glass material used for UI surfaces (not custom translucent materials)
- [ ] Material layering creates depth hierarchy (lighter/thicker glass foreground, darker/thinner background)
- [ ] Text uses vibrancy effects for readability over glass (system text styles include this)
- [ ] Shadows and highlights indicate elevation for floating elements (popovers, hover states)
- [ ] No fully opaque backgrounds in shared space (except media playback)
- [ ] Specular highlights not flattened — materials respond to environment lighting

### 7. Ornaments

Ornaments attach controls to window edges, keeping content area clean.

- [ ] Controls (toolbars, tab bars, action buttons) attached as ornaments, not embedded inline
- [ ] Primary action controls placed in bottom ornament
- [ ] App navigation placed in leading (left) ornament
- [ ] Ornaments extend outward from window edge, not inward over content
- [ ] Ornaments shown contextually when appropriate (hover to show, fade when looking away)
- [ ] Standard ornament styling used (system glass at slightly different depth)
- [ ] Essential controls remain discoverable (not hidden behind memorized gestures)

### 8. Accessibility

visionOS must support VoiceOver, Switch Control, and alternative input methods.

- [ ] Every interactive element has a meaningful accessibility label (not just visual appearance)
- [ ] Interactive RealityKit entities registered in the accessibility hierarchy (`AccessibilityComponent`)
- [ ] App fully navigable via head pointer, Switch Control, or keyboard (not solely eye-and-pinch)
- [ ] Reduce Motion respected — spatial animations, immersive transitions, and parallax disabled when enabled
- [ ] Bold Text respected — custom text adapts via `@Environment(\.legibilityWeight)` or system styles
- [ ] Increase Contrast respected — custom colors provide higher-contrast variants via `@Environment(\.colorSchemeContrast)`
- [ ] VoiceOver can reach all interactive elements in the accessibility tree

---

## Output Format

For each rule category (1-8):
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
