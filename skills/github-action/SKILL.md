---
name: github-action
version: 1.1.0
description: "Git branch + PR workflow for syncing agent changes to GitHub. PR-aware: stacks commits onto an existing open PR instead of creating a second one. NEVER pushes to main directly. MANDATORY for every agent."
user-invocable: true
metadata:
  openclaw:
    always: true
    requires:
      bins: [git, gh]
      env: [GITHUB_TOKEN, GITHUB_OWNER, AGENT_REPO_NAME]
    primaryEnv: GITHUB_TOKEN
---

# GitHub Action — Branch + PR Workflow

Syncs workspace changes to GitHub via feature branches and pull requests.
This agent NEVER pushes to main directly — all changes go through PRs.

## PR-Aware Lifecycle

The skill picks the right branch target automatically based on GitHub state:

| Situation | What the skill does |
|-----------|---------------------|
| No open PR for this repo | Refresh local `main`, create a new feature branch, commit, push, open a new PR |
| An open PR already exists | Check out that PR's branch, pull the latest, stack the new commit on top, push → the existing PR is **updated** (no new PR is created) |
| The open PR was just merged | Next run sees no open PR → checks out `main` (now containing the merged changes), branches off fresh |

**Why this matters:** without PR awareness, making a second change while a PR is open would create a second concurrent PR containing overlapping changes — causing merge conflicts when one lands. Stacking onto the open PR prevents this.

## Standard Workflow (ALWAYS follow this order)

### 1. Check Status First (MANDATORY)

Always run `status` before syncing to show what files changed:

```bash
python3 scripts/github_action.py status
```

This outputs JSON with:
- List of modified/added/deleted files
- File paths and change types (M/A/D/?)
- Summary counts

**Present this output to the user** before proceeding to step 2.

### 2. Commit and Create (or Update) PR

After showing status and getting confirmation, sync the changes:

```bash
python3 scripts/github_action.py commit-and-pr \
  --message "Description of changes" \
  --branch "fix/short-description"
```

The `--branch` argument is only used when **no** open PR exists. If an open PR is detected, the skill ignores `--branch` and uses the PR's existing branch so the commit stacks onto the open PR.

The JSON response includes a `stacked_onto_existing_pr` boolean so you can tell the user which of the two paths was taken:

```json
{
  "status": "success",
  "branch": "fix/calendar-tz-bug",
  "commit_sha": "def456a...",
  "pr_url": "https://github.com/org/repo/pull/42",
  "pr_number": "42",
  "stacked_onto_existing_pr": true,
  "message": "Commit stacked onto existing PR #42 on branch 'fix/calendar-tz-bug'."
}
```

## Quick Reference

### Status Only
```bash
python3 scripts/github_action.py status
```

### Add More Commits (to current feature branch)

Use this only when you already know you're on the right feature branch and want to append another commit to it. For the normal flow prefer `commit-and-pr` — it handles branch selection (including open-PR stacking) automatically.

```bash
python3 scripts/github_action.py commit \
  --message "Additional changes"
```

### Info (current branch + PR status)

```bash
python3 scripts/github_action.py info
```

## Rules

- **ALWAYS run `status` first** and show the file list to the user before syncing.
- **NEVER push to main** — always use feature branches.
- **NEVER force push** — protect commit history.
- **One open PR at a time** — the skill auto-stacks onto an existing open PR instead of creating a second one. Do not bypass this.
- **Developer merges PRs manually** via the GitHub UI.
- **Clone auto-heals to main after merge** — once the open PR is merged, the next `commit-and-pr` run sees no open PR and branches off the latest `main` automatically. No extra cleanup required.
- Use descriptive commit messages explaining what changed and why.
- For user requests like "push to github" or "sync changes":
  1. Run `status` and present the changed files
  2. Then run `commit-and-pr` with an appropriate message/branch
