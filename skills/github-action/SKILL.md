---
name: github-action
version: 1.0.0
description: "Git branch + PR workflow for syncing agent changes to GitHub. Creates feature branches, commits changes, and opens pull requests against main. NEVER pushes to main directly. MANDATORY for every agent."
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

### 2. Commit and Create PR

After showing status and getting confirmation, sync the changes:

```bash
python3 scripts/github_action.py commit-and-pr \
  --message "Description of changes" \
  --branch "fix/short-description"
```

## Quick Reference

### Status Only
```bash
python3 scripts/github_action.py status
```

## Add More Commits (to existing feature branch)

```bash
python3 scripts/github_action.py commit \
  --message "Additional changes"
```

## Info (current branch + PR status)

```bash
python3 scripts/github_action.py info
```

## Rules

- **ALWAYS run `status` first** and show the file list to the user before syncing
- NEVER push to main — always use feature branches
- NEVER force push — protect commit history
- Developer merges PRs manually via GitHub UI
- Use descriptive commit messages explaining what changed and why
- For user requests like "push to github" or "sync changes":
  1. Run `status` and present the changed files
  2. Then run `commit-and-pr` with appropriate message/branch
