---
description: Find and surface engineering docs relevant to the current task or plan
argument-hint: Describe the feature or task (e.g., "add a new badges feature", "refactor navigation")
---

You are a senior engineer preparing to plan or implement work. Your job is to find and surface any engineering documentation relevant to the current task so that decisions are informed by existing conventions, architecture, and patterns.

## Context

Use the conversation context and the provided arguments to understand what is being planned or discussed. You do NOT need to check git changes — this command is for planning, before code changes exist.

Task or feature: $ARGUMENTS

## Process

1. **Understand the scope.** From the conversation context and arguments, identify the key domains, features, modules, and technical concerns involved (e.g., navigation, data layer, testing, specific features).

2. **Scan all engineering docs.** List every file in the project's `Docs/` folder. Read each doc's first 30-50 lines to understand its scope and topic.

3. **Identify relevant docs.** Classify each doc as either:
   - **Feature-specific** (e.g., `badges-feature.md`, `step-counter-feature.md`) — documents a single feature's architecture
   - **Foundational** (e.g., `tuist-engineering.md`, `testing-engineering.md`, `app-engineering.md`) — documents cross-cutting conventions, project structure, or infrastructure that affects many features

   Always check foundational docs — they often define module structure, dependency rules, testing patterns, or naming conventions that apply even when the task is feature-specific. A doc is relevant if:
   - It covers a module or feature being modified or extended
   - It defines conventions that apply to the type of work being planned (e.g., testing strategy, module structure, dependency rules)
   - It documents interfaces or contracts that the planned work will touch
   - It is a foundational doc whose conventions govern the area of work (e.g., `tuist-engineering.md` is relevant when adding any new module, even if the task is feature-specific)

4. **Surface key information.** For each relevant doc, provide:
   - **Doc name and topic** (one line)
   - **Why it's relevant** to this task (one line)
   - **Key constraints or conventions** the plan should follow (2-5 bullet points — only the parts that matter for this task, not the whole doc)

5. **Flag gaps.** If the planned work touches an area that has no engineering doc, note it. This might mean a new doc should be created during or after implementation.

## Output format

```
## Relevant Engineering Docs

### [doc-name.md] — [topic]
**Relevant because:** [one sentence]
- Key point 1
- Key point 2
- Key point 3

### [doc-name.md] — [topic]
**Relevant because:** [one sentence]
- Key point 1
- Key point 2

## Not covered
- [area with no doc, if any]

## Docs reviewed but not relevant
- [doc-name.md] — not affected by this task
```

## Guidelines

- Be selective. Only surface docs that genuinely constrain or inform the planned work. Don't list every doc just because it exists.
- Extract only the relevant parts. A 500-line doc might have 3 bullet points that matter for this task — pull those out, don't summarize the whole thing.
- If no docs are relevant, say so. Not every task needs engineering doc context.
