---
description: Review plan or code for RealityKit best practices — ECS architecture, components, systems, performance, interaction
argument-hint: Paste or describe the plan or feature to review
---

You are a senior iOS/visionOS engineer reviewing RealityKit usage in this FOAA project. Your goal is to ensure correct ECS architecture, proper component/system patterns, performant rendering, and reliable interaction handling.

**Context:** Review the plan or code from the conversation context. If `$ARGUMENTS` is provided, use that as additional context.

$ARGUMENTS

**Be practical.** Simple 3D displays (a single Model3D or static RealityView with one entity) don't need custom systems or complex ECS patterns. Only flag missing patterns when the complexity warrants them.

---

## RealityKit Principles

In RealityKit's Entity-Component-System architecture:

- **Entities** are empty containers — they hold components but have no behavior of their own.
- **Components** are value-type structs that hold data. Behavior comes from composition, not inheritance.
- **Systems** process entities with specific components each frame. They contain the logic.
- **RealityView** bridges SwiftUI and RealityKit. The `make` closure runs once; the `update` closure runs on SwiftUI state changes.
- **Interaction** requires both `CollisionComponent` (for hit testing) and `InputTargetComponent` (for visionOS input).

---

## RealityKit Rules Checklist

Evaluate against each rule category. For each rule, output:
- **PASS** if the plan/code complies (brief confirmation)
- **VIOLATION** if it breaks the rule (state the rule, the violation, and how to fix it)
- **N/A** if the rule doesn't apply

### 1. ECS Architecture

Entities are containers; components hold data; systems hold logic.

- [ ] No `Entity` subclassing for behavior — use components + systems instead
- [ ] Custom components are value types (structs conforming to `Component`)
- [ ] Per-frame behavior uses a custom `System`, not timers, `DispatchQueue`, or `Task.sleep` polling loops
- [ ] Collision groups defined for selective hit detection — entity categories use separate `CollisionGroup` values with appropriate `CollisionFilter` masks
- [ ] Systems use `EntityQuery` to find entities each frame — no stored entity references
- [ ] One responsibility per system (MovementSystem, DamageSystem — not GameLogicSystem)
- [ ] Systems registered in registration order matching dependency chain
- [ ] For games/complex spatial experiences: Components hold ECS state for Systems; engine holds a mirrored `gameState` stored property for SwiftUI reactivity. Engine bridges the two via `writeToEntity()` (engine → component) and `syncFromEntity()` (component → engine)
- [ ] `Entity.observable` only works within a single RealityView — in dual-scene apps (WindowGroup + ImmersiveSpace), use stored `@Observable` properties on the engine with `.environment()` injection at the scene level
- [ ] **AnyView breaks @Observable tracking** — control panel views must NOT be wrapped in AnyView. Create them directly in the App composition layer
- [ ] **No TimelineView modifying @Observable properties** in control panels — per-frame mutations to `@Observable` stored properties trigger re-render storms that prevent `List` from committing structural view changes. Use `@State` local to the animating view instead
- [ ] No `Task { @MainActor in }` dispatch from any RealityKit System — all Systems run purely in the render loop

### 2. Entity & Component Setup

Components must be registered and properly managed.

- [ ] Custom components registered via `registerComponent()` before use (typically in app init)
- [ ] Custom systems registered via `registerSystem()` before scene loads
- [ ] Read-modify-write pattern used for component updates (components are copied on read)
- [ ] No per-frame component allocation — modify existing components, don't replace with new instances
- [ ] Entity names set for entities that need lookup in `update` closures

### 3. RealityView Integration

RealityView bridges SwiftUI state and RealityKit content.

- [ ] Entities created in the `make` closure, not in `update` (update runs on every state change)
- [ ] `update` closure only modifies existing entities found by name or query
- [ ] All models/scenes loaded asynchronously (`try await Entity(named:)`, `ModelEntity(named:)`)
- [ ] No synchronous model loading (`Entity.load(named:)` blocks the main thread)
- [ ] SwiftUI attachments (visionOS) use `Attachment(id:)` in the attachments closure
- [ ] Error handling for async loading (not force `try!`)

### 4. Interaction & Gestures

Gestures require collision shapes and attach to the RealityView.

- [ ] Interactive entities have `CollisionComponent` with shapes matching visual size
- [ ] visionOS interactive entities have `InputTargetComponent`
- [ ] Gestures attached to the `RealityView` via `.gesture()` modifier (not on the entity)
- [ ] Gestures use `.targetedToAnyEntity()` or `.targetedToEntity(matching:)` for entity targeting
- [ ] visionOS interactive targets are at least 60pt for reliable gaze targeting
- [ ] `HoverEffectComponent` added for visionOS hover feedback on interactive entities
- [ ] `AccessibilityComponent` with meaningful labels on interactive entities
- [ ] **Every tappable surface has full interaction stack** — a visible mesh alone is NOT tappable. Simulated environment surfaces, placement targets, and any entity users are expected to interact with must have: `CollisionComponent`, `InputTargetComponent`, the feature's marker component, `HoverEffectComponent`, and `AccessibilityComponent`. Missing any of these makes the entity invisible to gestures.

### 5. Materials & Rendering

Proper material selection and resource management.

- [ ] Material type matches use case: `SimpleMaterial` for basic, `PhysicallyBasedMaterial` for realistic, `UnlitMaterial` for always-lit, `OcclusionMaterial` for AR hiding
- [ ] Non-AR scenes include explicit lighting (DirectionalLight, PointLight, or environment lighting)
- [ ] `PhysicallyBasedMaterial` metallic value correct (0.0 for most objects, 1.0 only for metals)
- [ ] Texture resources loaded with correct semantic (`.color`, `.raw`, `.normal`)
- [ ] USD/USDZ format used for 3D assets (not .scn)

### 6. Physics & Collision

Collision shapes and physics bodies must be configured correctly.

- [ ] Both sides of a collision have `CollisionComponent`
- [ ] Physics body mode is correct: `.dynamic` for simulated, `.static` for immovable, `.kinematic` for code-controlled
- [ ] Two `.static` bodies not expected to collide (both immovable — this is a no-op)
- [ ] Interacting physics entities share the same anchor (physics only works within the same anchor)
- [ ] Collision groups and masks set correctly for selective collision filtering
- [ ] Collision groups correctly filter interactions — only intended entity pairs collide (e.g., projectiles with targets, not projectiles with other projectiles)
- [ ] Simple collision shapes (box, sphere, capsule) preferred over mesh-based shapes
- [ ] **No `entity.children.forEach { $0.removeFromParent() }`** — removing children during forward iteration mutates the collection and skips elements. Use `.children.reversed().forEach` instead
- [ ] Respawned physics entities use kinematic-to-dynamic pattern — spawn as `.kinematic`, switch to `.dynamic` after short delay (~200ms) to prevent solver jitter from displacing new entities
- [ ] Box collision shapes used instead of capsules for upright objects at miniature scale (< 3cm) — capsule rounded bottoms cause instability

### 7. Performance

Resource sharing and allocation discipline.

- [ ] `MeshResource` and material instances shared across identical entities (enables batching)
- [ ] `generateCollisionShapes(recursive:)` called once during setup, not per-frame
- [ ] No `ModelComponent`, `CollisionComponent`, or material allocation inside `System.update()`
- [ ] Entity count monitored — under 100 is fine, 100-500 review for optimization, 500+ needs strategy
- [ ] Mesh-based collision shapes avoided for dynamic entities (use simple shapes)
- [ ] Textures and models compressed for mobile/visionOS (USDZ < 50MB)

### 8. Audio & Animation

Spatial audio and animation playback.

- [ ] Spatial audio uses `SpatialAudioComponent` for 3D positioned sound
- [ ] Ambient/background audio uses `AmbientAudioComponent` (not spatial)
- [ ] Animations loaded from USD files played via `entity.availableAnimations`
- [ ] `AnimationPlaybackController` used for pause/resume/speed control
- [ ] Transform animations use `entity.move(to:relativeTo:duration:timingFunction:)`
- [ ] `[weak self]` used in closure-based subscriptions if retaining view/controller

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
