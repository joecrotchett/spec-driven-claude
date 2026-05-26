---
description: Review plan or code for DesignSystem compliance — no hardcoded styling magic numbers, consistent use of shared tokens and components
argument-hint: Paste or describe the plan or feature to review
---

You are a senior iOS engineer reviewing how SwiftUI views use the project's DesignSystem module. Read `Foundation/DesignSystem/Sources/DesignSystem.swift` for the current token inventory, then systematically evaluate whether views use shared tokens instead of hardcoded magic numbers for spacing, colors, corner radii, icon sizes, shadows, and typography.

**Context:** Review the plan or code from the conversation context. If `$ARGUMENTS` is provided, use that as additional context.

$ARGUMENTS

**Be practical.** The goal is to catch real consistency issues and maintainability problems — not to demand a token for every single numeric literal. One-off decorative values in illustrations or artwork (e.g., custom phone mockup dimensions, decorative line rotations) are acceptable. Animation parameters (`.spring` response, damping) don't need tokens unless they're reused across features. System semantic colors (`.primary`, `.secondary`) and Dynamic Type font styles (`.title`, `.headline`, `.body`) are correct usage — don't flag them. Focus on values that repeat across views or represent design decisions that should be centralized.

---

## Current DesignSystem Token Inventory

Before reviewing, confirm the current tokens in `Foundation/DesignSystem/Sources/DesignSystem.swift`:

| Category | Tokens |
|---|---|
| `DesignSystem.Spacing` | `small` (8), `medium` (16), `large` (24), `extraLarge` (32), `section` (48) |
| `DesignSystem.CornerRadius` | `small` (8), `medium` (12), `large` (16) |
| `DesignSystem.IconSize` | `logo` (80) |
| `DesignSystem.MessageColor` | `user`, `ai`, `error`, `loadingBackground` |
| Reusable components | `ErrorBanner` |

If the plan or code needs a value that doesn't match an existing token, the fix is to **add a new token to DesignSystem** — not to hardcode the value in the feature.

---

## Style Guide Rules Checklist

Evaluate against each rule category. For each rule, output:
- **PASS** if the plan/code complies (brief confirmation)
- **VIOLATION** if it breaks the rule (cite file:line for code review, state the rule, the violation, and how to fix it)
- **N/A** if the rule doesn't apply

### 1. Spacing & Padding

All spacing, padding, and margin values must use `DesignSystem.Spacing` tokens.

- [ ] No hardcoded CGFloat values in `.padding()` modifiers (e.g., `.padding(.vertical, 18)` should use a token)
- [ ] No hardcoded values in `VStack(spacing:)`, `HStack(spacing:)`, or `LazyVStack(spacing:)` — use `DesignSystem.Spacing` tokens
- [ ] No hardcoded values in `.spacing()` or `.contentMargins()` modifiers
- [ ] Values that don't match an existing token (e.g., 18, 14, 40, 50) indicate a missing token — recommend adding one to `DesignSystem.Spacing` with a descriptive name
- [ ] `.padding()` with no value (system default) is acceptable — don't flag it

### 2. Colors

All custom colors must be defined in `DesignSystem` color enums. System semantic colors are fine.

- [ ] No `Color(red:green:blue:)` or `Color(uiColor:)` definitions in feature views — brand colors belong in DesignSystem
- [ ] No feature-local color enums or structs (e.g., `AuthBrandColors_v2`) — move these to DesignSystem as a semantic color enum
- [ ] No `Color(white:)` with custom values in feature views — define semantic names in DesignSystem
- [ ] System semantic colors are acceptable: `.primary`, `.secondary`, `.red`, `.blue`, `.green`, `.orange`, `.purple`, `Color(.systemBackground)`, `Color(.secondarySystemBackground)`
- [ ] `.opacity()` on system colors is acceptable when context-specific

### 3. Corner Radii

All corner radius values must use `DesignSystem.CornerRadius` tokens.

- [ ] No hardcoded corner radius values in `.clipShape(.rect(cornerRadius:))` — use `DesignSystem.CornerRadius` tokens
- [ ] No hardcoded corner radius values in `RoundedRectangle(cornerRadius:)` — use `DesignSystem.CornerRadius` tokens
- [ ] Shape-based clips without a radius are fine: `.clipShape(.capsule)`, `.clipShape(.circle)` — these are shape choices, not magic numbers
- [ ] Values that don't match an existing token indicate a missing token — recommend adding one

### 4. Typography & Dynamic Type

Views must use Dynamic Type-compliant font styles. No hardcoded font sizes.

- [ ] No `.font(.system(size:))` with hardcoded point sizes — use Dynamic Type styles (`.title`, `.title2`, `.headline`, `.body`, `.callout`, `.caption`, `.caption2`, etc.)
- [ ] No hardcoded `.tracking()` values — if letter spacing is a design decision, define a `DesignSystem.Typography` token
- [ ] No hardcoded `.lineSpacing()` values — if line spacing is a design decision, define a `DesignSystem.Typography` token
- [ ] Dynamic Type styles with weight modifiers are acceptable: `.font(.largeTitle.weight(.black))`, `.bold()`
- [ ] `.dynamicTypeSize(...)` range limiters are acceptable — they preserve Dynamic Type while setting bounds

### 5. Icon & Image Sizing

Icon and image dimensions must use `DesignSystem.IconSize` tokens or named size constants.

- [ ] No hardcoded `.frame(width:height:)` for icons or images that repeat across views — use `DesignSystem.IconSize` tokens
- [ ] No hardcoded `.font(.system(size:))` on SF Symbol images — use Dynamic Type font styles instead
- [ ] `.frame(maxWidth: .infinity)` and similar layout constraints are fine — these are layout, not sizing tokens
- [ ] One-off illustration dimensions (e.g., custom artwork, phone mockup in an onboarding screen) are acceptable with a code comment explaining why

### 6. Shadows

Shadow parameters that repeat across views must use shared `DesignSystem.Shadow` tokens.

- [ ] No hardcoded `.shadow(color:radius:x:y:)` values repeated across views — define shadow presets in DesignSystem (e.g., `DesignSystem.Shadow.card`, `DesignSystem.Shadow.button`)
- [ ] No hardcoded `.shadow(radius:)` with bare numeric values that repeat
- [ ] One-off shadows on decorative/illustration elements are acceptable

### 7. Reusable Styled Components

Repeated styling patterns must be extracted into shared `ButtonStyle`, `ViewModifier`, or component views in DesignSystem.

- [ ] Button styling patterns that repeat across views (same font, padding, background, clip shape) should be extracted into a shared `ButtonStyle` in DesignSystem (e.g., `PrimaryButtonStyle`, `SecondaryButtonStyle`)
- [ ] Card-like container patterns (background + corner radius + shadow) that repeat should be extracted into a reusable `ViewModifier` in DesignSystem
- [ ] Feature-local component views that could be reused across features (branded headers, dividers with labels) should be evaluated for promotion to DesignSystem
- [ ] Don't over-extract — a pattern must repeat at least 2-3 times to justify a shared component

### 8. Feature-Local Style Constants

Feature modules should not define their own styling infrastructure that belongs in DesignSystem.

- [ ] No feature-local enums or structs that define colors, spacing, sizes, or typography (e.g., `AuthBrandColors_v2`, `HomeScreenStyles`)
- [ ] No feature-local `let` or `static` properties for brand colors using RGB values — these belong in DesignSystem
- [ ] No feature-local `ButtonStyle` conformances for styles used across multiple features — move to DesignSystem
- [ ] Feature-local styling is acceptable ONLY for truly feature-specific, non-reusable one-offs (rare)

### 9. New Token Proposals

When violations are found, the fix is not just "use a token" — it may require adding new tokens to DesignSystem.

- [ ] For each hardcoded value that should be a token, propose a specific token name and value to add to `DesignSystem.swift`
- [ ] Group related proposals by category (new spacing values, new colors, new shadow presets, new typography tokens)
- [ ] If DesignSystem needs a new enum (e.g., `Shadow`, `Typography`, `BrandColor`), specify its structure
- [ ] Verify proposed tokens don't duplicate existing ones (e.g., don't propose `buttonPadding: 16` when `Spacing.medium` is already 16)

---

## What NOT to Flag

These are acceptable and should not be reported as violations:

- **System semantic colors**: `.primary`, `.secondary`, `.red`, `.blue`, `Color(.systemBackground)`, `Color(.secondarySystemBackground)`
- **SwiftUI shape constructors**: `.capsule`, `.circle`, `Circle()`, `Capsule()` — shape choices are design decisions, not magic numbers
- **Layout constraints**: `.frame(maxWidth: .infinity)`, `.frame(height: 1)` for dividers, `.frame(alignment:)`
- **Dynamic Type font styles**: `.title`, `.headline`, `.body`, `.callout`, `.caption`, `.caption2` and their weight variants
- **Animation parameters**: `.easeOut(duration: 0.6)`, `.spring(response: 0.5, dampingFraction: 0.8)` — unless reused across features
- **One-off illustration/artwork dimensions**: Custom phone mockups, decorative elements with code comments explaining purpose
- **Opacity on system colors**: `.secondary.opacity(0.3)`, `.black.opacity(0.15)` when used once in context
- **System default padding**: `.padding()` with no arguments
- **Divider line heights**: `.frame(height: 1)` for visual separators

---

## Output Format

For each rule category (1-9):
```
### [Category Name]: PASS / VIOLATION / N/A
[Brief explanation or list of violations with file:line citations and fixes]
```

If violations are found, include a consolidated section:
```
## Proposed DesignSystem Additions

### New Tokens
- `DesignSystem.Spacing.tokenName: CGFloat = X` — description of usage
- `DesignSystem.BrandColor.tokenName: Color = ...` — description of usage
- [etc.]

### New Components
- `PrimaryButtonStyle` — description of shared styling pattern
- [etc.]
```

At the end, provide:
```
## Overall Verdict: PASS / NEEDS CHANGES

### Priority Fixes (if NEEDS CHANGES)
1. [Most critical fix — file:line]
2. [Second most critical]
...
```
