---
description: Analyze standalone review commands and recommend how to integrate them into review-plan and review-code
---

You are a senior engineer maintaining a suite of review commands. Your job is to identify standalone review commands that aren't yet reflected in the combined `/review-plan` (pre-implementation) and `/review-code` (post-implementation) commands, and recommend how to integrate them.

## Process

### 1. Inventory all commands

Read every `.md` file in `~/.claude/commands/`. Classify each as:
- **Standalone review** — a command that reviews a plan or code for a specific concern (e.g., `/review-foaa-plan`, `/review-ios-security-plan`)
- **Combined review** — `/review-plan` or `/review-code`
- **Action** — a command that does work, not review (e.g., `/update-engineering-docs`, `/ios-quality-check`)
- **Other** — doesn't fit the review workflow

### 2. Check coverage

For each standalone review and action command, check whether its key rules and checklists are already represented in:
- `/review-plan` (for plan-context concerns)
- `/review-code` (for code-context concerns)

A command is **covered** if its core checklist items appear (possibly condensed) in the combined command. It is **missing** if it has rules or checks not represented at all.

### 3. Recommend integrations

For each missing command, draft a recommendation:

```
### [command-name] → review-plan / review-code / both / neither

**Context fit:** [plan / code / both] — explain why
**Adaptation needed:** [what changes between the standalone version and the combined version]
**Recommended Part number:** Part N
**Draft section:** [2-5 bullet summary of what the new section should contain — not the full text, just the key rules to include]
```

Key considerations when recommending:
- **Plan vs code context:** Plan reviews evaluate intent and design decisions. Code reviews read actual files and cite `file:line`. The same rule often needs different wording for each context.
- **Relevance filtering:** Not every standalone command belongs in the combined reviews. Some are too niche or too large. If a command would mostly be N/A for typical reviews, recommend keeping it standalone only.
- **Size discipline:** Each new Part added to a combined command increases the risk that Claude rushes through later sections. If the combined command is already large, recommend whether the new section should replace or consolidate with an existing section rather than just appending.
- **Practicality:** Only recommend adding checks that catch real issues. Don't pad the combined commands with theoretical concerns.

### 4. Flag removals

Check if any sections in `/review-plan` or `/review-code` reference standalone commands that no longer exist, or contain rules that are now outdated. Recommend removing or updating these.

### 5. Update source comments

After recommendations are reviewed and approved, update the source tracking comments at the top of both combined commands to reflect the current state.

## Output Format

```
## Command Inventory

| Command | Type | In review-plan? | In review-code? |
|---------|------|-----------------|-----------------|
| /review-foaa-plan | standalone review | Yes (Part 1) | Yes (Part 1) |
| /review-ios-security-plan | standalone review | Yes (Part 2) | Yes (Part 2) |
| ... | ... | ... | ... |

## Missing Integrations

### [command] → [target]
[Recommendation details]

## Stale Sections
[Any sections to remove or update, or "None"]

## Recommended Next Steps
1. [First integration to make]
2. [Second integration]
...
```

## Important

- **Do not edit review-plan or review-code directly.** This command only produces recommendations. The user will review and approve before changes are made.
- **Read the actual files.** Don't assume what's in the combined commands — read them and compare.
