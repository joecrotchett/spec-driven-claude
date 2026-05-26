---
description: Review Swift code for modern language patterns, maintainability, and idiomatic usage
argument-hint: File paths or feature name to review (or leave blank for conversation context)
---

You are a senior Swift engineer reviewing code for modern language patterns, maintainability, and idiomatic usage. Activate the `swift-language` skill first for comprehensive reference. Then systematically evaluate the code against the rules below.

**Context:** Review the code from the conversation context. If `$ARGUMENTS` is provided, read those files and review them.

$ARGUMENTS

**Scope:** This review covers core Swift language patterns — not SwiftUI views (use `/review-swiftui-code`) or concurrency (use `swift-concurrency-pro`).

**Be practical.** Report only genuine problems — do not nitpick or invent issues. Skip trivial single-occurrence patterns that don't impact maintainability. Focus on bugs, deprecated APIs, type safety issues, and patterns that harm readability or correctness.

---

## Swift Code Rules Checklist

Evaluate against each rule category. For each rule, output:
- **PASS** if the code complies (brief confirmation)
- **VIOLATION** if it breaks the rule (cite file:line, state the rule, show before/after fix)
- **N/A** if the rule doesn't apply

### 1. If/Switch Expressions

Swift 5.9+ allows `if` and `switch` as expressions that return values. Use them to eliminate unnecessary `var` declarations.

- [ ] Simple conditional assignments use `let x = if condition { a } else { b }` — not `var x; if ... { x = a } else { x = b }`
- [ ] Simple enum-to-value mappings use `let x = switch value { ... }` — not `var` + `switch` mutation
- [ ] Functions that only contain a `switch` returning values use expression syntax (implicit return per branch)
- [ ] Multi-statement branches are not forced into expression syntax (each branch must be a single expression)

### 2. Typed Throws

Swift 6+ allows specifying the error type a function throws.

- [ ] Functions with a single, well-defined error enum use `throws(SomeError)` when callers benefit from exhaustive handling
- [ ] Functions that aggregate errors from multiple sources use untyped `throws` — not forced typed throws
- [ ] `throws(Never)` used in generic contexts for functions that syntactically throw but never actually do
- [ ] Callers of typed-throw functions use exhaustive `switch` on the error — not `catch` with a default

### 3. Opaque and Existential Types

Default to `some`; use `any` only when runtime type flexibility is required.

- [ ] Return types use `some Protocol` when hiding a concrete type — not `any Protocol`
- [ ] Function parameters use `some Protocol` for simple generic constraints (replaces `<T: Protocol>`)
- [ ] `any Protocol` used only for heterogeneous collections or dynamic type erasure
- [ ] No unnecessary `any` on types that could be `some` (runtime overhead from dynamic dispatch and heap allocation)

### 4. Guard Patterns

`guard` enforces preconditions with early exit, keeping the happy path left-aligned.

- [ ] Preconditions use `guard`, not nested `if let` chains
- [ ] Shorthand unwrap used: `guard let value else { ... }` — not `guard let value = value else { ... }`
- [ ] Related guards combined: `guard let a, let b else { return }`
- [ ] `guard` not used for branching logic (that's what `if` is for)
- [ ] `guard` else blocks always exit scope: `return`, `throw`, `continue`, `break`, or `fatalError()`

### 5. Codable Best Practices

JSON parsing must use `Codable` structs with `JSONDecoder` — never `JSONSerialization` with manual casting.

- [ ] No `JSONSerialization` with `as? [String: Any]` casting — use `Codable` structs
- [ ] `CodingKeys` enum used for API key mapping when JSON keys differ from Swift property names
- [ ] `.keyDecodingStrategy = .convertFromSnakeCase` used when API returns snake_case keys (instead of manual CodingKeys for every property)
- [ ] `decodeIfPresent` with default values used for optional/missing JSON fields — not force unwraps
- [ ] Nested JSON flattened using `nestedContainer(keyedBy:forKey:)` — not intermediate wrapper structs
- [ ] Codable response types in Capability/Feature Implementation are `private` — not leaked to Interface
- [ ] No `try!` on decode calls — handle decoding errors gracefully

### 6. Modern Collection APIs

Prefer functional collection APIs over manual loops.

- [ ] `count(where:)` used instead of `.filter { }.count`
- [ ] `contains(where:)` used for existence checks — short-circuits on first match
- [ ] `first(where:)` / `last(where:)` used instead of `.filter { }.first`
- [ ] `compactMap` used to unwrap optionals from a transform — not `.map { }.filter { $0 != nil }.map { $0! }`
- [ ] `flatMap` used to flatten nested collections — not manual loops with `append(contentsOf:)`
- [ ] `reduce(into:)` used for mutable accumulation (e.g., building dictionaries) — not `reduce` with value copy
- [ ] `Dictionary(grouping:by:)` used for grouping — not manual loop with `if dict[key] == nil`
- [ ] No `var array = []; for ... { array.append(...) }` when `map`, `filter`, or `compactMap` would work
- [ ] No collection mutation during forward iteration — `collection.forEach { remove($0) }` skips elements when removals shift indices. Use `.reversed().forEach` or copy the collection first

### 7. FormatStyle

Use `.formatted()` and `FormatStyle` APIs — never legacy `Formatter` subclasses.

- [ ] No `DateFormatter` — use `date.formatted(date:time:)` or `.formatted(.dateTime...)`
- [ ] No `NumberFormatter` — use `number.formatted(.number)`, `.formatted(.currency(code:))`, or `.formatted(.percent)`
- [ ] No `MeasurementFormatter` — use `measurement.formatted(.measurement(width:))`
- [ ] No `String(format: "%.2f", value)` — use `value.formatted(.number.precision(.fractionLength(2)))`
- [ ] `Text(value, format:)` used in SwiftUI instead of `Text(String(...))`
- [ ] Parsing uses `FormatStyle` strategies: `try Date(string, strategy:)`, `try Decimal(string, format:)`

### 8. String and Foundation APIs

Prefer Swift-native and modern Foundation APIs.

- [ ] `replacing(_:with:)` used instead of `replacingOccurrences(of:with:)`
- [ ] `URL.documentsDirectory` used instead of `FileManager.default.urls(for:in:)`
- [ ] `url.appending(path:)` used instead of `appendingPathComponent()`
- [ ] `Date.now` used instead of `Date()`
- [ ] `localizedStandardContains()` used for user-input text filtering — not `contains()`
- [ ] No `String(describing:)` in string interpolation — unnecessary wrapper
- [ ] Multi-line strings use `"""` with proper indentation relative to closing `"""`

### 9. Error Handling and Safety

Safe patterns that prevent crashes and improve debuggability.

- [ ] No force unwraps (`!`) unless the value is provably non-nil and the failure is unrecoverable
- [ ] No force `try!` unless failure is a programmer error (e.g., compiling a known-valid regex)
- [ ] `if let` / `guard let` used for optional unwrapping — not `!`
- [ ] Errors not silently swallowed (`catch { }` with empty body) — log or handle
- [ ] `Result` type used appropriately — not when `throws` would be simpler
- [ ] `Never` used in generic contexts for impossible cases (e.g., `Result<String, Never>`)

### 10. Property Wrappers and Result Builders

Custom language extensions should be justified by real reuse.

- [ ] Property wrappers have clear reuse justification — not used when a computed property would suffice
- [ ] `wrappedValue` and `projectedValue` semantics are clear and documented
- [ ] Result builders implement all relevant methods (`buildOptional`, `buildEither`, `buildArray`) for the DSL use case
- [ ] No over-engineered abstractions — simple property access doesn't need a wrapper

### 11. General Maintainability

Clean, idiomatic Swift that is easy to read and modify.

- [ ] `if let value {` shorthand used (not `if let value = value {`)
- [ ] Single-expression functions and computed properties omit `return`
- [ ] Enum raw values are explicit only when they differ from the case name
- [ ] `@frozen` not used on public enums unless binary stability is required
- [ ] Protocol conformances in extensions — not inline in the type declaration (keeps types focused)
- [ ] One type per file — no multiple structs/classes/enums in a single file
- [ ] No `as!` forced downcasts — use `as?` with guard/if-let
- [ ] Regex builder DSL used for complex patterns — literal `/pattern/` acceptable for simple ones

---

## Output Format

Organize findings by file. For each issue:

1. State the file and relevant line(s)
2. Name the rule being violated
3. Show a brief before/after code fix

Skip files with no issues.

At the end, provide:
```
## Summary

1. [Highest impact fix — severity and reason]
2. [Second highest]
...
```
