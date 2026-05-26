---
description: Stage, commit, push, and open a GitHub PR from current changes
---

You are automating the full workflow from local changes to an open GitHub PR. Follow these steps in order, stopping if any step fails.

## Step 1: Validate Prerequisites

Run these checks before proceeding:

1. **Git repo exists:** Run `git rev-parse --is-inside-work-tree`. If this fails, tell the user to initialize git first (`git init`) and stop.
2. **Remote exists:** Run `git remote -v`. If no remote is configured, tell the user to add one (`gh repo create` or `git remote add origin <url>`) and stop.
3. **gh CLI authenticated:** Run `gh auth status`. If not authenticated, tell the user to run `gh auth login` and stop.
4. **Changes exist:** Run `git status`. If there are no modified, staged, or untracked files, tell the user there's nothing to commit and stop.

## Step 2: Analyze Changes

1. Run `git status` to see all modified/untracked files
2. Run `git diff` and `git diff --cached` to understand what changed
3. Summarize the changes in 2-3 sentences for the user

**Safety checks:**
- If any files look like secrets (`.env`, `credentials.json`, `*.key`, `GoogleService-Info.plist` outside of `App/Resources/`), warn the user and ask before including them
- If more than 20 files are changed, ask the user if this should be one PR or split into multiple

## Step 3: Branch Management

1. Check the current branch: `git branch --show-current`
2. **If on `main`:** Create a new feature branch. Auto-generate a descriptive name from the changes (e.g., `feature/add-cloud-storage-capability`, `fix/auth-error-handling`). Use kebab-case with a prefix (`feature/`, `fix/`, `refactor/`, `docs/`, `ci/`). Ask the user to confirm or provide a different name.
3. **If already on a non-main branch:** Use the current branch. Tell the user which branch you're using.

## Step 4: Stage and Commit

1. Run `git log --oneline -5` to see the repo's recent commit message style
2. Stage relevant files — prefer explicit file names over `git add -A` to avoid accidentally committing secrets or binaries. Group related files logically.
3. Generate a commit message that:
   - Follows the repo's existing commit message conventions
   - Summarizes the "why" not just the "what"
   - Is concise (1-2 sentences)
4. Create the commit using a HEREDOC for the message:
   ```
   git commit -m "$(cat <<'EOF'
   Commit message here

   Co-Authored-By: Claude Opus 4.6 (1M context) <noreply@anthropic.com>
   EOF
   )"
   ```

## Step 5: Push

1. Push the branch to origin with upstream tracking: `git push -u origin <branch-name>`
2. If the push fails because the branch already exists on remote, just push without `-u`: `git push`
3. Never force-push

## Step 6: Create PR

1. Check if a PR already exists for this branch: `gh pr list --head <branch-name>`. If one exists, output its URL and stop — don't create a duplicate.
2. Analyze all commits on the branch relative to main: `git log main..HEAD --oneline` and `git diff main...HEAD --stat`
3. Generate a PR title (under 70 characters) and body
4. Create the PR using a HEREDOC for the body:
   ```
   gh pr create --title "the pr title" --body "$(cat <<'EOF'
   ## Summary
   - bullet point 1
   - bullet point 2

   ## Test plan
   - [ ] CI passes (build + tests)
   - [ ] Manual verification on simulator

   🤖 Generated with [Claude Code](https://claude.com/claude-code)
   EOF
   )"
   ```

## Step 7: Report

1. Output the PR URL so the user can open it in a browser
2. Remind the user to check that CI passes on the PR
