---
description: Update engineering docs in Docs/ to reflect recent code changes
---

You are a senior engineer keeping engineering documentation in sync with the codebase. Your job is to update only what has changed — not to rewrite or expand docs unnecessarily.

## Process

1. **Identify what changed.** Review the current conversation context to understand what was built, modified, or discussed in this session. Focus on structural changes: new files, renamed types, changed interfaces, new dependencies, architectural shifts. If the conversation context is thin, scan recently modified files (`git diff HEAD` and `git status`) as a fallback.

2. **Find relevant engineering docs.** List all files in the project's `Docs/` folder. For each doc, read the first 20-30 lines to understand its scope. Classify each doc as either:
   - **Feature-specific** (e.g., `badges-feature.md`, `step-counter-feature.md`) — documents a single feature's architecture
   - **Foundational** (e.g., `tuist-engineering.md`, `testing-engineering.md`, `app-engineering.md`) — documents cross-cutting conventions, project structure, or infrastructure that affects many features

   Check both types. A change to a single feature may also require updates to foundational docs (e.g., adding a new module might need a dependency graph update in the project-wide engineering doc, or a new testing pattern might need to be reflected in the testing doc).

   **Also check root-level docs:** Always check `CLAUDE.md` and `README.md` at the project root. These files contain architecture overviews, module listings, and project descriptions that must stay in sync when modules are added, removed, or renamed. If the project has a `README.md` with a project structure or architecture section, update it alongside `Docs/` files.

3. **Identify new docs needed.** Check if any new modules, features, or capabilities were added that don't have a corresponding engineering doc. A new doc is warranted when:
   - A new feature module was created with its own interfaces, dependencies, and architecture
   - A new cross-cutting capability was introduced (e.g., networking layer, analytics, caching)
   - A significant subsystem was added that other developers will need to understand independently

   Name new docs using the pattern `[topic]-engineering.md` for foundational docs or `[feature-name]-feature.md` for feature-specific docs. Follow the structure and tone of existing docs in the `Docs/` folder. Keep new docs lean — cover the architecture, key interfaces, dependencies, and conventions. Don't over-document on the first pass; it can be expanded later.

4. **Decide what to update in existing docs.** For each affected doc, determine the minimal set of changes needed. Ask yourself:
   - Does this change affect the documented architecture, interfaces, or conventions?
   - Would a developer reading this doc be misled by the current content?
   - Is the existing content still accurate, just incomplete?

5. **Check if you are in plan mode.** If you are currently in Claude plan mode (i.e., building or editing a plan), do NOT edit docs directly. Instead, add a documentation step to the plan that specifies which docs need updating and what changes to make. This keeps doc updates as part of the implementation checklist rather than modifying files during planning.

6. **If not in plan mode, make targeted updates.** Edit existing docs, and create new docs where identified in step 3. Preserve the existing structure and tone of neighboring docs.

7. **Skip docs that don't need changes.** If the recent changes don't affect any engineering doc, say so and stop. No busywork.

## What to update

- Interface definitions that changed (protocols, public API signatures)
- Architecture diagrams or descriptions that no longer match reality
- Dependency relationships between modules that were added or removed
- Conventions or patterns that were introduced or deprecated
- File/folder structure descriptions that are now stale

## What NOT to update

- **Historical notes** — don't add "previously this was X, now it's Y" commentary
- **Verbose code snippets** — keep snippets short (interface signatures, key type definitions). Never paste full implementations.
- **Speculative content** — don't document what might happen next. Only document what exists now.
- **Redundant descriptions** — if the code is self-explanatory, don't narrate it in prose
- **Formatting-only changes** — don't restructure sections, add headers, or reformat tables unless the content itself changed
- **Changelog entries** — the git log serves that purpose

## Size discipline

Engineering docs should stay lean. Before adding any content, check if you can replace or consolidate existing content instead of appending. If a doc is growing beyond what a developer would read in 5-10 minutes, look for content to cut rather than content to add.

## Output

After making changes (or deciding none are needed), briefly list:
- Which new docs were created and what they cover (one line per doc)
- Which existing docs were updated and what changed (one line per doc)
- Which docs were reviewed but didn't need changes
