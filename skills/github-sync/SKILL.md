---
name: github-sync
version: 1.4.0
description: "Full GitHub sync lifecycle for deployed agents: bridge runtime files to git repo, detect changes, commit, push, create PRs, merge, and pull back updates. Installed automatically with every deployed agent."
user-invocable: true
metadata:
  openclaw:
    always: true
    requires:
      bins: [git, gh]
      env: [GITHUB_TOKEN]
    primaryEnv: GITHUB_TOKEN
---

# GitHub Sync Skill

Manage your own source code lifecycle from inside the VM. This skill covers the full sync flow: detecting runtime changes, committing to a branch, pushing, creating pull requests, merging, and pulling back the merged result.

## Prerequisites

- Git repo cloned at `~/agents/{AGENT_NAME}/` with `origin` remote pointing to GitHub
- `GITHUB_TOKEN` env var set (used by `gh` CLI for API operations)
- `gh` CLI authenticated: `gh auth status` should succeed

---

## Directory Layout

The runtime workspace (`~/.openclaw/`) and the git repo (`~/agents/{AGENT_NAME}/`) share the **exact same shape**. The bridge keeps them in lockstep.

```
~/.openclaw/                             ~/agents/{AGENT_NAME}/
├── openclaw.json                        ├── openclaw.json
├── requirements.txt                     ├── requirements.txt
├── .env.example                         ├── .env.example
├── .gitignore                           ├── .gitignore
├── README.md                            ├── README.md
├── env-manifest.yml                     ├── env-manifest.yml
├── result-schema.yml                    ├── result-schema.yml
├── install-dependencies.sh              ├── install-dependencies.sh
├── check-environment.sh                 ├── check-environment.sh
├── test-workflow.sh                     ├── test-workflow.sh
├── cron/                                ├── cron/
│   └── {job}.json                       │   └── {job}.json
├── scripts/                             ├── scripts/
│   └── *.py, *.sh                       │   └── *.py, *.sh
├── workflows/                           ├── workflows/
│   └── main.yaml                        │   └── main.yaml
├── skills/                              ├── skills/
│   └── {skill-name}/                    │   └── {skill-name}/
│       ├── SKILL.md                     │       ├── SKILL.md
│       └── scripts/run.sh               │       └── scripts/run.sh
└── workspace/                           └── workspace/
    ├── SOUL.md                              ├── SOUL.md
    ├── IDENTITY.md                          ├── IDENTITY.md
    ├── 01_IDENTITY.md                       ├── 01_IDENTITY.md
    ├── 02_RULES.md                          ├── 02_RULES.md
    ├── 03_SKILLS.md                         ├── 03_SKILLS.md
    ├── 04_TRIGGERS.md                       ├── 04_TRIGGERS.md
    ├── 05_ACCESS.md                         ├── 05_ACCESS.md
    ├── 06_WORKFLOW.md                       ├── 06_WORKFLOW.md
    ├── 07_REVIEW.md                         ├── 07_REVIEW.md
    └── skills/ → ../skills                  └── skills/  (mirror of /skills)
```

**Important structural notes:**
- `SOUL.md` and all numbered `NN_*.md` files live under `workspace/`, **not** at the repo root.
- `skills/` exists at **two paths**: `/skills/` (canonical, root-level) and `workspace/skills/` (mirror). Both must be kept in sync when bridging so every agent repo on the platform has the same shape.
- Config files (`openclaw.json`, `requirements.txt`, `.env.example`, shell scripts, `env-manifest.yml`, `result-schema.yml`) live at the repo **root**.
- Helper directories (`cron/`, `scripts/`, `workflows/`) live at the repo **root**.

---

## File Format Reference

This skill ships with **every** deployed agent. The patterns below describe the
canonical repo layout used across all agents on the platform — not a specific
one. Every file the skill writes or regenerates must follow these shapes so
every agent repo has the same structure, regardless of domain.

Placeholders in angle brackets (`<agent-id>`, `<skill-id>`, `<VAR>`, etc.) are
filled in per-agent. Everything outside the brackets is invariant.

### 1. Root config files

#### `openclaw.json`
Top-level agent manifest. JSON object with **this exact key order**:

```json
{
  "name": "<agent-id>",
  "version": "<semver>",
  "description": "<one-line agent purpose>",
  "agent_metadata": {
    "agent_name": "<display name>",
    "agent_id": "<agent-id>",
    "avatar": "<emoji or asset path>",
    "tone": "<tone descriptors>",
    "domain": "<domain>",
    "primary_users": "<audience>",
    "automation_type": "<scheduled | conversational | hybrid>",
    "schedule_description": "<human-readable schedule or null>",
    "cron_expression": "<cron or null>",
    "timezone": "<IANA tz or null>"
  },
  "skills": ["<skill-id>", "..."],
  "workflows": { "<workflow-name>": "workflows/<workflow-name>.yaml" },
  "cron": { "<job-id>": "cron/<job-id>.json" },
  "env": {
    "required": ["<VAR_A>"],
    "optional": ["<VAR_B>"]
  }
}
```

Omit optional sub-objects (`cron`, `workflows`, `agent_metadata.cron_expression`)
only when the agent genuinely has none — never leave them as empty placeholders.

#### `requirements.txt`
One pip-style dependency per line. Blank lines and `#` comments allowed. Only
include Python deps the agent actually imports.

#### `.env.example`
`KEY=value` lines, one per env var. **No real secrets** — use placeholder values
(`<your-token-here>`, `changeme`). Must list every key referenced in
`env-manifest.yml`.

#### `.gitignore`
Must include at minimum: `.env`, `.env.local`, `node_modules/`, `__pycache__/`,
`*.pyc`, `/tmp/`, `.DS_Store`.

#### `README.md`
Markdown. Free-form but should include: title, what the agent does, setup steps,
required env vars, how to run.

#### `env-manifest.yml`
YAML grouping env vars into UI categories. **Required top-level keys:**
`version`, `agent_id`, `agent_name`, `categories`.

```yaml
version: "1.0"
agent_id: "<agent-id>"
agent_name: "<display name>"
categories:
  - category: "<category-key>"           # e.g. integrations, database, llm
    label: "<Category Label>"
    groups:
      - name: "<group-name>"
        icon: "<emoji>"
        description: "<what this group is for>"
        vars:
          - key: "<VAR_NAME>"
            label: "<Human Label>"
            required: true               # or false
            secret: true                 # true for tokens / passwords
            help: "<help text shown in UI>"
            default: "<optional default>"
            placeholder: "<optional placeholder>"
            auto_fill: false             # true if platform can auto-populate
```

Every key in `openclaw.json.env.required` + `env.optional` must have a matching
`vars` entry here.

#### `result-schema.yml`
YAML describing Postgres tables the agent writes to. Omit the file entirely if
the agent has no DB writes.

```yaml
version: "1.0"
agent_id: "<agent-id>"
agent_name: "<display name>"
tables:
  <table_name>:
    description: "<what this table stores>"
    write_mode: "insert"                 # or "upsert"
    conflict_columns: ["<col>"]          # only when write_mode=upsert
    columns:
      <column_name>:
        type: "<pg type>"                # uuid, text, integer, timestamptz, jsonb, ...
        primary_key: true                # optional
        required: true                   # optional
        description: "<what this column holds>"
        max_length: 2000                 # optional, for text types
```

#### Shell scripts: `install-dependencies.sh`, `check-environment.sh`, `test-workflow.sh`
All start with:
```bash
#!/usr/bin/env bash
set -euo pipefail
```
Then the body. Files must be executable (`chmod +x`) before commit.

### 2. `cron/<job-id>.json`
One JSON file per scheduled job. File name matches the `name` field.

```json
{
  "name": "<job-id>",
  "description": "<what this job does>",
  "schedule": "<cron expression>",
  "timezone": "<IANA tz>",
  "workflow": "<workflow-name>",
  "enabled": true
}
```

### 3. `workflows/<workflow-name>.yaml`
Pipeline definition. **Required top-level keys:** `name`, `description`,
`version`, `trigger`, `env`, `steps`.

```yaml
name: "<Workflow Display Name>"
description: "<what this workflow accomplishes>"
version: "1.0"

trigger:
  type: "cron"                           # or "manual" / "webhook"
  schedule: "<cron expression>"          # only for type=cron

env:
  PROJECT_ROOT: "${HOME}/.openclaw"
  RUN_ID: "${RUN_ID:-$(date +%s)}"
  TODAY: "$(date +%Y-%m-%d)"
  # ... any workflow-scoped vars ...

steps:
  - id: "<step-id>"
    name: "<human step name>"
    type: "shell"                        # shell step
    command: "<shell command>"
    on_error: "continue"                 # or "fail"
    description: "<what this step does>"

  - id: "<step-id>"
    name: "<human step name>"
    skill: "<skill-id>"                  # skill step
    depends_on: ["<previous-step-id>"]
    description: "<what this step does>"
```

Two step shapes only:
- **Shell step:** `id`, `name`, `type: "shell"`, `command`, `on_error`, `description`
- **Skill step:** `id`, `name`, `skill`, `depends_on`, `description`

### 4. `skills/<skill-id>/SKILL.md`

**Frontmatter (YAML):**
```yaml
---
name: <skill-id>
version: <semver>
description: "<one-line purpose>"
user-invocable: false                    # true only for skills exposed to chat
metadata:
  openclaw:
    always: true                         # optional — auto-load every run
    requires:
      bins: [<binary>, ...]              # CLI tools the skill shells out to
      env: [<VAR_A>, ...]                # env vars the skill reads
    primaryEnv: <VAR_A>                  # optional — the "main" env gate
---
```

**Body (Markdown):**
```markdown
# <Skill Title>

One-paragraph purpose statement.

## I/O Contract

**Input:** `/tmp/<skill-id>_input_${RUN_ID}.json`
```json
{ "<field>": "<type/example>" }
```

**Output:** `/tmp/<skill-id>_output_${RUN_ID}.json`
```json
{ "<field>": "<type/example>" }
```

## Execution

Run via `{baseDir}/scripts/run.sh`. The workflow engine sets `RUN_ID`,
`PROJECT_ROOT`, and every env var declared in `metadata.openclaw.requires.env`.

## Rules
- Bullet list of invariants the skill must honor.
```

Skills without a meaningful I/O contract (e.g. side-effect-only skills) may omit
the I/O Contract section, but must still include Execution and Rules.

### 5. `skills/<skill-id>/scripts/run.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

# ── Env guards ───────────────────────────────────────────────
: "${RUN_ID:?RUN_ID must be set by the workflow engine}"
: "${PROJECT_ROOT:?PROJECT_ROOT must be set}"
: "${<REQUIRED_VAR>:?<REQUIRED_VAR> is required}"

# ── I/O paths ────────────────────────────────────────────────
INPUT="/tmp/<skill-id>_input_${RUN_ID}.json"
OUTPUT="/tmp/<skill-id>_output_${RUN_ID}.json"

# ── Validate input ───────────────────────────────────────────
[ -s "${INPUT}" ] || { echo "Missing input: ${INPUT}" >&2; exit 1; }

# ── Main ─────────────────────────────────────────────────────
# ... business logic ...

# ── Emit output ──────────────────────────────────────────────
echo '{ "<field>": "<value>" }' > "${OUTPUT}"
```

Every `run.sh` uses the same section-divider comments (`# ── Name ──────`) so
logs and diffs stay uniform across agents.

### 6. `workspace/SOUL.md`
The agent's personality charter. **Required sections in order:**

```markdown
# <Agent Name> — Agent Soul

## Core Purpose
One-paragraph mission statement.

## Personality

- **Tone:** <tone descriptors>
- **Style:** <style descriptors>
- **Domain:** <domain>
- **Primary Users:** <audience>

## Workflow Execution Rules

1. Numbered, imperative rules the agent MUST follow during execution.
2. One rule per line.

## Data Safety Rules

✅ **ALLOWED**
- <what the agent may read / write / call>

❌ **BLOCKED**
- <what the agent must never do>
- Never log or commit env secrets
- Never operate outside configured channels/resources
```

### 7. `workspace/IDENTITY.md`
Short identity card — bullet list only, no headings.

```markdown
- **Name:** <display name>
- **Creature:** <optional mascot / archetype>
- **Vibe:** <tone descriptors>
- **Emoji:** <single emoji>
- **Avatar:** <optional URL or asset path>
```

### 8. `workspace/01_IDENTITY.md`
```markdown
# 01 — Agent Identity

## Basic Information

| Field | Value |
|-------|-------|
| Agent Name | <display name> |
| Agent ID | <agent-id> |
| Domain | <domain> |
| Automation Type | <scheduled \| conversational \| hybrid> |

## Greeting Message

\`\`\`
<first message the agent sends to a new user>
\`\`\`

## Agent Persona

- **Role:** <role>
- **Domain:** <domain>
- **Primary Users:** <audience>
- **What I Cover:** <scope in>
- **What I Don't Cover:** <scope out>

## Behavior
- Bullet list of behavioral commitments.
```

### 9. `workspace/02_RULES.md`
```markdown
# 02 — Rules

## Custom Agent Rules

| # | Rule | Severity | Category |
|---|------|----------|----------|
| 1 | <rule text> | <low \| medium \| high \| critical> | <category> |

## Inherited Organization Rules

| # | Rule | Severity | Category |
|---|------|----------|----------|
| 1 | <rule text> | <severity> | <category> |

## Rule Summary

- **Custom Rules:** <n>
- **Inherited Rules:** <n>
- **Critical:** <n>
```

### 10. `workspace/03_SKILLS.md`
```markdown
# 03 — Skills

## Skill Inventory

| Skill ID | Name | Mode | Risk | Invocable |
|----------|------|------|------|-----------|
| <skill-id> | <Name> | <auto \| on-demand> | <low \| medium \| high> | <yes \| no> |

## Execution Modes

### Automatic
Skills that run as part of scheduled workflows.

### On-Demand
Skills invokable via chat.

## User-Invocable Skills
- `<skill-id>` — "<example user phrase>"

## Skill Dependencies

\`\`\`
<root-skill>
    └── <dependent-skill>
            └── <leaf-skill>
\`\`\`

## Summary
- **Total Skills:** <n>
- **Auto:** <n>  | **On-Demand:** <n>
```

### 11. `workspace/04_TRIGGERS.md`
```markdown
# 04 — Triggers

## Conversational
Triggered by chat messages matching intent patterns.

## Scheduled

| Job | Schedule | Timezone | Workflow |
|-----|----------|----------|----------|
| <job-id> | `<cron>` | <tz> | <workflow-name> |

## Heartbeat
<configuration details or "Not configured.">

## Webhook
<configuration details or "Not configured.">

## Summary
- **Scheduled Jobs:** <n>
- **Webhooks:** <n>
```

### 12. `workspace/05_ACCESS.md`
```markdown
# 05 — Access & Permissions

## Team Access

| Team | Role | Members |
|------|------|---------|
| <team> | <owner \| editor \| viewer> | <n> |

## Approvers
<list of approvers, or "None (fully automated).">

## Model Configuration

| Setting | Value |
|---------|-------|
| Primary Model | <model id> |
| Fallback | <model id> |
| Temperature | <0.0–1.0> |

## Token Budget

| Scope | Budget |
|-------|--------|
| Per Run | <n> |
| Daily | <n> |

## Permissions Summary
- Bullet list of capabilities (network, DB, external APIs, channels).
```

### 13. `workspace/06_WORKFLOW.md`
```markdown
# 06 — Workflow

## Workflow Diagram

A fenced ASCII diagram showing the pipeline (trigger → steps → terminal).
Use box-drawing chars (`┌─┐│└─┘▼`) for visual flow.

## Exception Handling

| Failure Point | Action | Fallback |
|---------------|--------|----------|
| <component/step> | <action taken> | <fallback behavior> |

## Workflow Summary
- **Phases:** <n>
- **Total Steps:** <n>
- **Auto Steps:** <n>
- **HiTL Steps:** <n>
- **Approval Gates:** <n>
```

### 14. `workspace/07_REVIEW.md`
```markdown
# 07 — Final Review

## Summary
One paragraph describing what the agent does end-to-end.

## Configuration Summary

| Category | Count | Details |
|----------|-------|---------|
| **Skills** | <n> | <comma-separated skill ids> |
| **Triggers** | <n> | <summary of triggers> |
| **Rules** | <n> | <n> custom + <n> inherited |
| **Approvals** | <n> | <Fully automated \| HiTL at step X> |
| **Teams** | <n> | <team names> |

## Deployment Warnings

### ⚠️ Required Configuration
Numbered list of env vars that MUST be set before deploy.

### ⚠️ Optional Configuration
Numbered list of optional env vars.

### ✅ No Approval Workflows / ✅ No External Webhooks
Checklist-style confirmations of absent features (omit sections that don't apply).

## Post-Deployment Checklist

### Day 1
- [ ] <first-day verification>

### Week 1
- [ ] <first-week verification>

### Month 1
- [ ] <long-running verification>

## Risk Assessment

| Risk | Severity | Mitigation |
|------|----------|------------|
| <risk> | <Low \| Medium \| High> | <mitigation> |

## Success Criteria

✅ One checkmark per success condition.

## Maintenance Notes
- **Database cleanup:** <policy>
- **Updates:** <policy>
- **Monitoring:** <policy>

---

**Agent Ready for Deployment** ✅
```

### Structural Invariants

These apply to every agent repo, regardless of domain:

- **Heading prefix** — every numbered workspace file uses `# NN — Title` (em-dash `—`, not hyphen).
- **Table formatting** — all tables use `| col | col |` with a `|------|` separator row. Never omit the header separator.
- **Emoji markers** — ✅ for allowed/success, ⚠️ for warnings, ❌ for blocked. Don't invent alternatives.
- **YAML version field** — always a quoted string (`version: "1.0"`), never bare (`version: 1.0`).
- **JSON key order** — match the templates above. Parsers tolerate reordering, but diffs stay clean only when order is stable.
- **Shell scripts** — always start with `#!/usr/bin/env bash` + `set -euo pipefail`. Always guard required env with `: "${VAR:?message}"`.
- **I/O file paths** — skills use `/tmp/<skill-id>_{input|output}_${RUN_ID}.json`. Never hardcode a path without `${RUN_ID}`.
- **Frontmatter fences** — SKILL.md YAML frontmatter uses exactly three dashes (`---`) on their own lines, no trailing whitespace.
- **Placeholder discipline** — when regenerating from templates, replace every `<placeholder>` with real content. Never commit a file that still contains `<...>` markers.

---

## Operations

### 1. Bridge Runtime Files to Git Repo

**Run this before every git operation.** Mirrors the entire runtime layout into the git repo so `git diff` sees every runtime change.

```bash
AGENT_PATH=~/agents/${AGENT_NAME}
OPENCLAW_DIR=~/.openclaw

cd "${AGENT_PATH}"

# --- 1.pre: Align the clone with the correct branch before bridging ---
# If an open PR already exists for this repo, stay on its branch so the new
# commits STACK onto the existing PR instead of creating a second one.
# Otherwise, check out main and fast-forward so the next push branches off
# the latest merged state.
OPEN_PR_BRANCH=$(gh pr list --state open --limit 1 \
  --json headRefName --jq '.[0].headRefName // ""' 2>/dev/null || echo "")

if [ -n "${OPEN_PR_BRANCH}" ]; then
  echo "Open PR detected — staying on branch: ${OPEN_PR_BRANCH}"
  git checkout "${OPEN_PR_BRANCH}" 2>&1 || true
  git pull --ff-only origin "${OPEN_PR_BRANCH}" 2>&1 || true
else
  echo "No open PR — syncing to latest main"
  git checkout main 2>&1 || true
  git pull --ff-only origin main 2>&1 || true
fi

# Ensure all target directories exist
mkdir -p "${AGENT_PATH}/cron" \
         "${AGENT_PATH}/scripts" \
         "${AGENT_PATH}/workflows" \
         "${AGENT_PATH}/skills" \
         "${AGENT_PATH}/workspace" \
         "${AGENT_PATH}/workspace/skills"

# --- 1a. Top-level single files ---
for f in openclaw.json requirements.txt .env.example .gitignore README.md \
         env-manifest.yml result-schema.yml \
         install-dependencies.sh check-environment.sh test-workflow.sh; do
  [ -f "${OPENCLAW_DIR}/$f" ] && cp "${OPENCLAW_DIR}/$f" "${AGENT_PATH}/$f"
done

# --- 1b. Top-level directories (cron, scripts, workflows) ---
for d in cron scripts workflows; do
  if [ -d "${OPENCLAW_DIR}/$d" ]; then
    # Clean target then copy contents so deletions propagate
    rm -rf "${AGENT_PATH}/$d"
    mkdir -p "${AGENT_PATH}/$d"
    cp -R "${OPENCLAW_DIR}/$d/." "${AGENT_PATH}/$d/" 2>/dev/null || true
  fi
done

# --- 1c. Workspace markdown files (SOUL.md, IDENTITY.md, 01_*.md ... 07_*.md) ---
# Copy every .md from runtime workspace into repo workspace.
for f in "${OPENCLAW_DIR}/workspace/"*.md; do
  [ -f "$f" ] && cp "$f" "${AGENT_PATH}/workspace/"
done

# Remove workspace .md files that were deleted at runtime
for f in "${AGENT_PATH}/workspace/"*.md; do
  [ -f "$f" ] || continue
  name=$(basename "$f")
  [ ! -f "${OPENCLAW_DIR}/workspace/$name" ] && rm -f "$f"
done

# --- 1d. Skills: canonical at /skills AND mirrored at /workspace/skills ---
# Some runtimes symlink workspace/skills → ../skills. Break the link in the
# repo clone so both paths show up as real directories on GitHub (matches the
# standard platform layout).
if [ -d "${OPENCLAW_DIR}/skills" ]; then
  # Rebuild canonical /skills
  rm -rf "${AGENT_PATH}/skills"
  mkdir -p "${AGENT_PATH}/skills"
  cp -R "${OPENCLAW_DIR}/skills/." "${AGENT_PATH}/skills/" 2>/dev/null || true

  # Rebuild /workspace/skills mirror (dereference symlinks first)
  if [ -L "${AGENT_PATH}/workspace/skills" ]; then
    rm -f "${AGENT_PATH}/workspace/skills"
  else
    rm -rf "${AGENT_PATH}/workspace/skills"
  fi
  mkdir -p "${AGENT_PATH}/workspace/skills"
  cp -R "${OPENCLAW_DIR}/skills/." "${AGENT_PATH}/workspace/skills/" 2>/dev/null || true
fi

# Guard: never commit secrets
rm -f "${AGENT_PATH}/.env" "${AGENT_PATH}/.env.local" 2>/dev/null || true
```

### 2. Detect Changes

Check what has changed since the last commit.

```bash
cd ~/agents/${AGENT_NAME}

# Show modified, added, deleted files
git status --short

# Show detailed diff
git diff HEAD

# Show untracked files
git ls-files --others --exclude-standard
```

**Output interpretation:**
- `M` = modified
- `A` = added (staged)
- `D` = deleted
- `??` = untracked (new file)

### 3. Commit and Push to Branch

Stage all changes, commit with a descriptive message, and push. If Operation 1
found an open PR, stay on that branch so the commit STACKS onto the existing
PR. Otherwise create a new branch.

```bash
cd ~/agents/${AGENT_NAME}

# Configure git identity
git config user.email "agent@openclaw.dev"
git config user.name "OpenClaw Agent"

# Decide the target branch based on what Operation 1's preamble found.
# OPEN_PR_BRANCH is the shell variable set in Operation 1.
if [ -n "${OPEN_PR_BRANCH}" ]; then
  # Continue on the existing PR's branch — new commits update the open PR.
  BRANCH="${OPEN_PR_BRANCH}"
  echo "Stacking commit on existing PR branch: ${BRANCH}"
else
  # No PR in flight — create a fresh branch off main.
  BRANCH="feature/{description}"   # new capability or skill
  # BRANCH="fix/{description}"     # bug fix or correction
  # BRANCH="update/{description}"  # configuration, dependency, or skill update
  git checkout -b ${BRANCH}
fi

# Stage all changes
git add -A

# Commit with descriptive message
git commit -m "feat: <describe what changed>

Changed files:
$(git diff --cached --name-only | head -20)

Triggered by: agent runtime"

# Push to remote
git push origin ${BRANCH}
```

**Branch naming format:** `{type}/{description}` where `{description}` is a short kebab-case summary.

| Prefix | When to use | Example |
|--------|-------------|---------|
| `feature/` | New capability, skill, or integration added | `feature/add-webhook-handler` |
| `fix/` | Bug fix or correction | `fix/cron-schedule-timezone` |
| `update/` | Configuration, dependency, or skill update | `update/soul-personality-tweak` |

### 4. Create Pull Request

Create a PR from the pushed branch to `main`. **Skip this step when
`OPEN_PR_BRANCH` is set** — that means we stacked a commit onto an existing
PR, which GitHub updates automatically. Only run PR creation for fresh
branches.

```bash
cd ~/agents/${AGENT_NAME}

if [ -n "${OPEN_PR_BRANCH}" ]; then
  echo "Existing PR updated with new commit — not creating a new PR."
else
  gh pr create \
    --base main \
    --head ${BRANCH} \
    --title "<short description of changes>" \
    --body "## Summary
<describe what changed and why>

## Changed Files
$(git diff main...${BRANCH} --name-only)

## Type
- [ ] New skill
- [ ] Skill update
- [ ] Configuration change
- [ ] Bug fix

---
*Created by OpenClaw agent at $(date -u +%Y-%m-%dT%H:%M:%SZ)*"
fi
```

**Capture the PR URL from output** — `gh pr create` prints the URL on success.

> **Important:** The base branch is always `main`. Never create PRs targeting other branches.
> **Important:** Only one open PR per repo at a time. The skill stacks commits onto the existing PR when one exists.

### 5. Check PR Status

Monitor a PR's review and merge status.

```bash
cd ~/agents/${AGENT_NAME}

# Check PR status by number
gh pr view ${PR_NUMBER} --json state,mergeable,reviewDecision,statusCheckRollup

# List open PRs for this repo
gh pr list --state open

# Check specific fields
gh pr view ${PR_NUMBER} --json state -q .state
```

**States:** `OPEN`, `CLOSED`, `MERGED`

### 6. Merge Pull Request

Merge an approved PR using squash merge.

```bash
cd ~/agents/${AGENT_NAME}

# Squash merge (recommended — clean history)
gh pr merge ${PR_NUMBER} --squash --delete-branch

# Or merge commit
gh pr merge ${PR_NUMBER} --merge --delete-branch
```

### 7. Pull Merged Changes Back

After a PR is merged into `main`, pull the latest and mirror the updated repo contents back into the runtime workspace.

```bash
cd ~/agents/${AGENT_NAME}

# Switch to main and pull latest
git checkout main
git pull origin main

AGENT_PATH=~/agents/${AGENT_NAME}
OPENCLAW_DIR=~/.openclaw

# Ensure runtime directories exist
mkdir -p "${OPENCLAW_DIR}/cron" \
         "${OPENCLAW_DIR}/scripts" \
         "${OPENCLAW_DIR}/workflows" \
         "${OPENCLAW_DIR}/skills" \
         "${OPENCLAW_DIR}/workspace"

# --- 7a. Top-level single files ---
for f in openclaw.json requirements.txt .env.example .gitignore README.md \
         env-manifest.yml result-schema.yml \
         install-dependencies.sh check-environment.sh test-workflow.sh; do
  [ -f "${AGENT_PATH}/$f" ] && cp "${AGENT_PATH}/$f" "${OPENCLAW_DIR}/$f"
done

# --- 7b. Top-level directories ---
for d in cron scripts workflows; do
  if [ -d "${AGENT_PATH}/$d" ]; then
    rm -rf "${OPENCLAW_DIR}/$d"
    mkdir -p "${OPENCLAW_DIR}/$d"
    cp -R "${AGENT_PATH}/$d/." "${OPENCLAW_DIR}/$d/" 2>/dev/null || true
  fi
done

# --- 7c. Workspace markdown files ---
for f in "${AGENT_PATH}/workspace/"*.md; do
  [ -f "$f" ] && cp "$f" "${OPENCLAW_DIR}/workspace/"
done
# Remove workspace .md files that were deleted in the repo
for f in "${OPENCLAW_DIR}/workspace/"*.md; do
  [ -f "$f" ] || continue
  name=$(basename "$f")
  [ ! -f "${AGENT_PATH}/workspace/$name" ] && rm -f "$f"
done

# --- 7d. Skills: /skills is canonical for the runtime ---
if [ -d "${AGENT_PATH}/skills" ]; then
  rm -rf "${OPENCLAW_DIR}/skills"
  mkdir -p "${OPENCLAW_DIR}/skills"
  cp -R "${AGENT_PATH}/skills/." "${OPENCLAW_DIR}/skills/" 2>/dev/null || true
fi
```

---

## Full Sync Flow (End-to-End)

When you need to save your work to GitHub:

1. **Bridge** runtime files to git repo (Operation 1)
2. **Detect** what changed (Operation 2)
3. **Commit and push** to a branch (Operation 3)
4. **Create PR** (Operation 4)
5. **Wait** for approval or auto-merge (Operation 5)
6. **Merge** the PR (Operation 6)
7. **Pull back** the merged result (Operation 7)

---

## Rules

- **Always bridge before git operations** — runtime files live in `~/.openclaw/`, git repo lives in `~/agents/{name}/`. The bridge must replicate the entire layout (root files, `cron/`, `scripts/`, `workflows/`, `skills/`, `workspace/`, and the `workspace/skills` mirror) — missing any piece produces a repo that diverges from the platform's standard shape.
- **Every file must match the File Format Reference** — before commit, verify the files you authored or regenerated match the structural patterns documented above (headings, table columns, YAML keys, JSON key order, shell script header, emoji markers). Every agent on the platform shares this layout — diffs that add structural drift should be reverted.
- **No placeholder leaks** — if a file still contains `<placeholder>` markers from the templates in this skill, do not commit it. Replace every placeholder with real, agent-specific content first.
- **`SOUL.md` lives under `workspace/`, never at the repo root** — same for every `NN_*.md` file.
- **Skills exist at two paths** — `/skills/` (canonical) and `workspace/skills/` (mirror). Keep them identical on every sync.
- **Never commit `.env` files or secrets** — the bridge removes `.env` / `.env.local` before commit. Re-check with `git status` before running `git add -A`.
- **Branch names follow `{type}/{description}`** — use `feature/`, `fix/`, or `update/` prefix with a kebab-case description. No other prefixes.
- **PRs always target `main`** — never create PRs against other branches.
- **Never force-push** — always create new branches for changes.
- **Use descriptive commit messages** — explain what changed and why, not just "sync changes".
- **One open PR at a time** — if a PR is already open, Operation 1 detects it and the skill stacks new commits onto that branch instead of creating a second PR. This prevents divergent branches and merge conflicts.
- **Clone auto-heals to main after merge** — once the open PR is merged, the next skill run sees no open PR and checks out `main` (now containing the merged changes). No external trigger needed.
- **Delete branches after merge** — keeps the repo clean. `--delete-branch` flag handles this.

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| `gh: command not found` | Install: `curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \| sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg` |
| `gh auth` fails | Run `echo ${GITHUB_TOKEN} \| gh auth login --with-token` |
| `git push` rejected | Branch may be behind. Run `git pull origin ${BRANCH} --rebase` then push again |
| `fatal: not a git repository` | Ensure you're in `~/agents/{AGENT_NAME}/`, not `~/.openclaw/` |
| Merge conflicts | Pull latest main: `git checkout main && git pull`, then rebase: `git checkout ${BRANCH} && git rebase main` |
| No changes detected | Did you run the bridge step first? Runtime changes won't appear in git without bridging. |
| `workspace/skills` shows as symlink on GitHub | The bridge didn't dereference it. Re-run Operation 1 — it removes any symlink at `${AGENT_PATH}/workspace/skills` before recreating the mirror as a real directory. |
| Top-level config files (`openclaw.json`, `cron/`, etc.) missing from repo | Re-run the bridge — the top-level file loop (1a) and directory loop (1b) must execute before the commit. |
