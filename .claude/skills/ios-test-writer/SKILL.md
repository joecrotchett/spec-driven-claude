---
name: ios-test-writer
description: iOS testing methodology, conventions, and test planning for Swift Testing and XCTest. Use when writing, planning, or reviewing tests for native iOS apps.
---

## 1. Testing Philosophy

### Confidence Per Minute

Optimize for **high-signal tests that run fast**. The goal is not maximum coverage, but maximum confidence with minimum friction.

**Guiding questions:**
- Does this test catch real bugs?
- Will this test stay stable as the codebase evolves?
- Is there a simpler way to get the same confidence?

### Test Behavior, Not Implementation

Assert what the user or calling code can observe:
- Given inputs and state, what output or result happens?
- What side effects occur at boundaries? (persistence, navigation, notifications)
- What errors surface?

Avoid asserting internal details:
- View hierarchy or modifier chains
- Private method calls or internal state variable names
- Exact layout, pixel values, or styling

### Agile Testing Pyramid

```
            /\            FEW UI tests
           /  \           (critical flows only, XCTest)
          /----\
         /      \         SOME integration tests
        /        \        (SwiftData, repository seams)
       /----------\
      /            \      MANY unit tests
     /              \     (fast, deterministic, pure logic)
    ------------------
```

**Rationale:**
- Unit tests are cheap, fast, and stable
- Integration tests catch real SwiftData and repository issues
- UI tests are expensive and flaky — use sparingly for critical flows

### Risk-Based Coverage

Focus testing effort on **high-risk areas**:
- Data integrity (SwiftData writes, cascading deletes, model relationships)
- Validation and normalization rules
- Business logic in view models
- Error handling (fetch failures, save failures)
- State transitions (loading, success, error, empty)

Don't waste effort on:
- Testing SwiftUI framework behavior
- Trivial getters/setters
- One-liner computed properties

### Not Strict TDD

Write tests **as part of feature completion**, not as a gate before writing code:
1. Write the feature to satisfy product requirements
2. Add tests that capture expected behavior and highest-risk areas
3. Refactor safely once tests are green

---

## 2. Tooling and Structure

### Frameworks

| Layer | Framework | Runs on |
|-------|-----------|---------|
| Unit tests | Swift Testing | Host (Mac), fast |
| Integration tests | Swift Testing | Host (Mac), uses in-memory SwiftData |
| UI tests | XCTest (XCUI) | Simulator, slow |

Swift Testing is the default for all new tests. XCTest is only used for UI tests (Swift Testing does not support them).

### Test Commands

```bash
# Xcode
Cmd+U                        # Run all tests
Cmd+Ctrl+U                   # Run test at cursor

# CLI
xcodebuild test -scheme FeatureOrientedArchitecture -destination 'platform=iOS Simulator,name=iPhone 16'
swift test                    # SPM projects only
```

### Project Structure

```
FeatureOrientedArchitectureTests/
├── Mocks/                   # Protocol-based mock implementations
│   ├── MockTodoRepository.swift
│   └── MockCategoryRepository.swift
├── Models/                  # Model unit tests
│   ├── TodoItemTests.swift
│   └── PriorityTests.swift
├── ViewModels/              # ViewModel unit tests
│   ├── TodoListViewModelTests.swift
│   ├── TodoDetailViewModelTests.swift
│   ├── TodoEditorViewModelTests.swift
│   └── SidebarViewModelTests.swift
└── Repositories/            # Integration tests (in-memory SwiftData)
    ├── TodoRepositoryIntegrationTests.swift
    └── CategoryRepositoryIntegrationTests.swift
```

---

## 3. Swift Testing Conventions

### Test Suites Are Structs

```swift
// Correct
struct TodoListViewModelTests {
    @Test("Given empty repo, when loaded, then items is empty")
    func loadEmptyRepository() { ... }
}

// Wrong — no XCTestCase inheritance
class TodoListViewModelTests: XCTestCase { ... }
```

### Assertions

| Need | Use |
|------|-----|
| Check a condition | `#expect(value == expected)` |
| Unwrap optional or stop test | `let x = try #require(optional)` |
| Verify an error is thrown | `#expect(throws: MyError.self) { try riskyCall() }` |
| Record a failure manually | `Issue.record("Explanation")` |

Never use `XCTAssert*` in Swift Testing tests. Never force-unwrap — use `try #require` instead.

### Descriptive Test Names

Use the `@Test("...")` display name to describe behavior in Given/When/Then format:

```swift
@Test("Given completed item, when toggled, then isCompleted becomes false")
func toggleCompletedItem() { ... }
```

### Parameterized Tests

When testing the same logic with multiple inputs:

```swift
@Test("Priority sort weight", arguments: [
    (Priority.high, 3),
    (Priority.medium, 2),
    (Priority.low, 1)
])
func prioritySortWeight(priority: Priority, expected: Int) {
    #expect(priority.sortWeight == expected)
}
```

### Tags

Use tags to organize tests by concern:

```swift
extension Tag {
    @Tag static var model: Self
    @Tag static var viewModel: Self
    @Tag static var integration: Self
}

@Test("...", .tags(.viewModel))
func myTest() { ... }
```

### Known Issues

Use `withKnownIssue` for tests that document a known bug without failing CI:

```swift
@Test("...")
func brokenBehavior() {
    withKnownIssue("Tracked in issue #42") {
        #expect(result == expected)
    }
}
```

---

## 4. What to Test

### Test Type Decision Matrix

| If you're testing... | Use this test type |
|----------------------|-------------------|
| Pure logic (validators, formatters, mappers) | Unit |
| ViewModel behavior (state transitions, filtering, sorting) | Unit |
| Model properties and computed values | Unit |
| SwiftData queries, writes, and relationships | Integration |
| Repository contract compliance | Integration |
| Critical user flows (onboarding, data entry) | UI (XCTest) |

### Risk Hotspots to Prioritize

| Risk Area | What to Test | Example |
|-----------|--------------|---------|
| **Data integrity** | SwiftData writes, cascading deletes | Deleting a category removes its items |
| **Validation** | Input rules, format checks | Title cannot be empty, due date must be future |
| **ViewModel logic** | Filtering, sorting, search, state transitions | Filter by active excludes completed |
| **Error handling** | Repository failures, missing data | Fetch failure sets errorMessage |
| **State transitions** | Loading, empty, populated, error | Empty repo shows empty state |

---

## 5. Writing Tests for New Features

### Step-by-Step Process

1. **Identify risk hotspots** — What could go wrong? What's expensive if broken?
2. **Choose lowest effective layer** — Unit if possible, integration only if SwiftData is involved
3. **Map tests to outcomes** — "When X happens, user sees Y"
4. **Assert state, not method calls** — Check final values, not internal implementation

### Unit Test Pattern

```swift
@Test("Given items, when filter is active, then completed items are excluded")
func filterActiveExcludesCompleted() {
    let repo = MockTodoRepository()
    let active = TodoItem(title: "Active")
    let completed = TodoItem(title: "Completed")
    completed.isCompleted = true
    repo.items = [active, completed]
    let vm = TodoListViewModel(todoRepository: repo)

    vm.loadItems()
    vm.filter = .active

    #expect(vm.filteredItems.count == 1)
    #expect(vm.filteredItems.first?.title == "Active")
}
```

### Integration Test Pattern (SwiftData)

```swift
@Test("Given saved item, when fetched, then properties match")
func roundTripPersistence() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: TodoItem.self, configurations: config)
    let context = container.mainContext

    let item = TodoItem(title: "Persist me", priority: .high)
    context.insert(item)
    try context.save()

    let descriptor = FetchDescriptor<TodoItem>()
    let fetched = try context.fetch(descriptor)

    let result = try #require(fetched.first)
    #expect(result.title == "Persist me")
    #expect(result.priority == .high)
}
```

### SVIBE: Test Identification Methodology

When planning tests for a new feature, systematically identify all test cases using these five lenses:

**S — States:** Map every conditional state that controls what the user sees.
- List each flag, toggle, or selection that changes the UI
- Each state combination becomes at least one test

**V — Validation:** List every rule that gates an action.
- Decompose compound conditions into individual rules
- Each rule needs a passing and failing test

**I — Interactions:** Map user action sequences.
- Toggle on, fill, toggle off, toggle back on — does state reset or persist?
- Cascading effects: changing a parent option clears child state

**B — Boundaries:** Test edge values for every input.
- Empty, single item, at limit, over limit
- Min/max values, min equals max

**E — Errors:** Map every failure path.
- Validation error messages
- Network/persistence failures with recovery
- Loading and pending states

### Quick-Reference Checklist

```markdown
## Test Plan: [Feature Name]

### States
- [ ] Listed all conditional renders
- [ ] Test: each state shows/hides correct content

### Validation
- [ ] Listed all gating conditions
- [ ] Test: each condition failing independently blocks action
- [ ] Test: all conditions passing allows action

### Interactions
- [ ] Test: toggle on/off sequences
- [ ] Test: cascading state clears on deselect

### Boundaries
- [ ] Test: empty inputs / no selections
- [ ] Test: min/max values
- [ ] Test: character limits

### Errors
- [ ] Test: each error state shows appropriate message
- [ ] Test: persistence failure shows error and recovery
```

---

## 6. Mocks, Fakes, and Test Data

### Preference Order

| Type | When to Use | Example |
|------|-------------|---------|
| **Real** | Fast, deterministic dependencies | In-memory SwiftData, pure utilities |
| **Fake** | Working in-memory implementation | In-memory ModelContainer |
| **Stub** | Simple canned responses | Mock repository returning fixed items |
| **Mock** | Verify boundary interactions | Checking save/delete call counts |

**Default:** Real > Fake > Stub > Mock

### Protocol-Based Dependency Injection

All repositories conform to protocols, making them trivially mockable:

```swift
// Production
final class TodoRepository: TodoRepositoryProtocol { ... }

// Test
final class MockTodoRepository: TodoRepositoryProtocol, @unchecked Sendable {
    var items: [TodoItem] = []
    var saveCallCount = 0
    var shouldThrowOnFetch = false
    // ...
}
```

### Test Data Builders

Prefer builder helpers over raw initializers with many fields:

```swift
extension TodoItem {
    static func fixture(
        title: String = "Test Task",
        priority: Priority = .medium,
        isCompleted: Bool = false
    ) -> TodoItem {
        let item = TodoItem(title: title, priority: priority)
        item.isCompleted = isCompleted
        return item
    }
}
```

### Anti-Patterns

| Anti-Pattern | Why It's Wrong | What to Do Instead |
|--------------|----------------|-------------------|
| Mocking too much | Tests only verify mocks, not real behavior | Use in-memory SwiftData for integration tests |
| Interaction-heavy assertions | Brittle, tests implementation | Assert final state instead |
| Testing framework behavior | SwiftData/SwiftUI already tested by Apple | Test your logic, not the framework |
| Force-unwrapping in tests | Crash instead of clear failure | Use `try #require` |

---

## 7. Addressing Test Failures

### The Golden Rule

> Tests verify expected behavior, not existing implementation.

When a test fails, ask: "What should the correct behavior be?" — not "What does the code currently do?"

### Decision Tree

```
Test Failure
    │
    ▼
┌─────────────────────────────────────────┐
│ Did we intentionally change behavior?   │
└─────────────────────────────────────────┘
    │                    │
   YES                   NO
    │                    │
    ▼                    ▼
┌─────────────┐    ┌─────────────────────┐
│ Update the  │    │ This is a REGRESSION│
│ test to     │    │ Fix the code, not   │
│ match new   │    │ the test            │
│ expected    │    └─────────────────────┘
│ behavior    │
└─────────────┘
```

### Anti-Patterns

| Anti-Pattern | What to Do Instead |
|--------------|-------------------|
| Updating test to match buggy code | Fix the bug |
| Deleting failing tests | Investigate why it fails |
| Commenting out assertions | Fix or update properly |
| Making assertions less specific | Keep assertions precise |

---

## 8. Definition of Done

### For Each New Feature

- [ ] Unit tests for non-trivial ViewModel and model logic
- [ ] Integration tests for SwiftData operations (if applicable)
- [ ] 0-1 UI tests for critical user flows only

### Always

- [ ] Tests assert behavior and outcomes, not view trees or method calls
- [ ] Deterministic test data (builders, not random values)
- [ ] Mocks only at boundaries (repositories, external services)
- [ ] Tests pass locally before pushing

### Never

- [ ] Don't add tests just for coverage metrics
- [ ] Don't test SwiftUI or SwiftData framework internals
- [ ] Don't leave flaky tests in CI

**Note**: This skill is ideal to use AFTER exiting plan mode when you have a clear vision of what needs to be done. It will create the persistent task structure that survives context resets.
