---
name: bender
description: >
  Parallel story development pipelines with Dev+Review agent pairs using
  Claude Code Team Agents. Runs up to 4 concurrent pipelines with automated
  code review, fix-plan approval loops, git worktree isolation, merge
  verification, and configurable notifications. Supports pluggable dev
  workflows (simple, BMAD, custom) and review tools (claude-self-review,
  codex-cli, custom). Invoke as /bender [story-paths or epic-name].
argument-hint: "[story-paths or epic-name]"
disable-model-invocation: true
---

# Bender Pipeline — Parallel Story Development

> "Bite my shiny metal pipeline!"

Orchestrate parallel story development with up to 4 Dev+Review agent pairs. Each pipeline pairs a Dev Agent with a Review Agent. Fully configurable via `.claude/bender.yaml`.

**Argument** (optional): space-separated story file paths, OR an epic name/number.
If no argument provided, the command discovers and asks interactively.

**Mode**: Fully unattended — all escalations are auto-decided with optional notifications.

---

## Step 0: Load Configuration

Read the configuration file at `{PROJECT_ROOT}/.claude/bender.yaml`.

If the file does NOT exist, enter **interactive setup**:
1. Auto-detect repos (directories with `.git/` in the project root)
2. For each repo, ask: default branch, test command, test timeout
3. Ask: stories directory, story file pattern
4. Ask: dev workflow adapter (simple / bmad / custom)
5. Ask: review tool adapter (claude-self-review / codex-cli / custom)
6. Ask: notification adapter (none / telegram / slack / webhook)
7. Write the generated config to `.claude/bender.yaml`
8. Proceed with the pipeline using the new config

If the file exists, parse it:
```bash
python3 -c "
import yaml, json, sys
with open('{PROJECT_ROOT}/.claude/bender.yaml') as f:
    cfg = yaml.safe_load(f)
print(json.dumps(cfg, indent=2))
"
```

Store the parsed config as `{CONFIG}` for use in all subsequent steps.

---

## Step 0.5: Pre-Run Cleanup

Before starting, clean up artifacts from any previous pipeline runs in each configured repo:

```bash
# For each repo in {CONFIG}.repos:
cd {PROJECT_ROOT}/{repo.path}

# Delete leftover story branches
git branch --list '{CONFIG.pipeline.branch_prefix}*' | xargs -r git branch -D

# Drop leftover stash entries from previous story branches
for i in $(seq $(git stash list | grep -c '{CONFIG.pipeline.branch_prefix}') -1 0); do
  ref=$(git stash list | grep '{CONFIG.pipeline.branch_prefix}' | tail -1 | cut -d: -f1)
  [ -n "$ref" ] && git stash drop "$ref" 2>/dev/null
done

# Remove leftover worktrees
git worktree prune
rm -rf {PROJECT_ROOT}/.claude/worktrees/
```

---

## Step 1: Discover & Select Stories

### If no argument provided (interactive mode):
1. Scan `{CONFIG.project.stories_dir}` for epic directories
2. Present available epics with story counts
3. Ask user: "Which epic or stories should we develop?"
   - User can pick an entire epic
   - User can list specific story paths
   - User can pick a range (e.g., "1.1 through 1.6")

### If specific story paths provided:
1. Validate that each file exists

### Then for all selected stories:
1. Read each story file, extract: story ID (from filename), title, AC count, task count
2. Scan File List / Tasks to determine **affected repos** (match against `{CONFIG}.repos[].name`)
3. Build a summary table:

```
| # | Story ID | Title | ACs | Tasks | Affected Repos | Status |
|---|----------|-------|-----|-------|----------------|--------|
```

4. **Conflict detection**: If two stories modify the same files, flag them — queue them on the same pipeline (not in parallel)
5. Display summary. Auto-proceed to Step 2.

---

## Step 2: Team Setup

**Path resolution**: Before spawning agents, resolve these values:
- `{PROJECT_ROOT}` = the current project directory (e.g., result of `pwd` in the project root)
- For codex-cli adapter: `{CODEX_PATH}` = result of `which codex`

### Create Team
```
TeamCreate: name "bender-pipeline", description "Parallel story development pipeline"
```

### Determine Pipeline Count
- 1-2 stories: 1-2 pipelines
- 3-4 stories: 3-4 pipelines
- 5+ stories: min(story_count, {CONFIG.pipeline.max_pipelines}) pipelines

### Load Adapter Prompt Fragments

Read the selected adapter prompt fragments and store them for agent prompt assembly:

```bash
# Dev workflow adapter
DEV_FRAGMENT=$(cat {SKILL_ROOT}/adapters/dev-workflows/{CONFIG.dev_workflow.adapter}/prompt-fragment.md)

# Review tool adapter
REV_FRAGMENT=$(cat {SKILL_ROOT}/adapters/review-tools/{CONFIG.review_tool.adapter}/prompt-fragment.md)
```

Where `{SKILL_ROOT}` is the directory containing this SKILL.md file.

### Spawn Dev Agents (dev-1 through dev-N)

For each pipeline, spawn a `general-purpose` agent with `team_name: "bender-pipeline"`, `name: "dev-{N}"`.

Read the prompt template from [references/dev-agent-prompt.md](references/dev-agent-prompt.md). Substitute:
- `{PROJECT_ROOT}` with the resolved path
- `{WORKTREE_ROOT}` with `{PROJECT_ROOT}/.claude/worktrees/pipeline-{N}`
- `{DEV_WORKFLOW_FRAGMENT}` with the loaded dev adapter prompt fragment
- `{REPOS_CONFIG}` with a summary of configured repos (names, paths, test commands)
- `{BRANCH_PREFIX}` with `{CONFIG.pipeline.branch_prefix}`

### Spawn Review Agents (rev-1 through rev-N)

For each pipeline, spawn a `general-purpose` agent with `team_name: "bender-pipeline"`, `name: "rev-{N}"`.

Read the prompt template from [references/rev-agent-prompt.md](references/rev-agent-prompt.md). Substitute:
- `{PROJECT_ROOT}` with the resolved path
- `{WORKTREE_ROOT}` with `{PROJECT_ROOT}/.claude/worktrees/pipeline-{N}`
- `{REVIEW_TOOL_FRAGMENT}` with the loaded review adapter prompt fragment
- `{REPOS_CONFIG}` with repo config summary

### Create Task Queue

For each story:
```
TaskCreate:
  subject: "Story {story_id}: {title}"
  description: "Implement and review. Path: {story_path}. Repos: {repos}. ACs: {ac_count}."
  activeForm: "Processing story {story_id}"
```

### Initialize Pipeline State File

Read the schema from [references/pipeline-state-schema.md](references/pipeline-state-schema.md). Create the state file at the path specified in the schema. Update this file after EVERY status change.

---

## Step 3: Create Branches (via Worktrees)

For each story, in each of its affected repos, create an **isolated git worktree** so parallel pipelines don't interfere with each other.

```bash
# For each repo in the story's affected repos:
cd {PROJECT_ROOT}/{repo.path}
git worktree add {PROJECT_ROOT}/.claude/worktrees/pipeline-{N}/{repo.name} -b {CONFIG.pipeline.branch_prefix}{story-id} {repo.default_branch}
```

This creates `.claude/worktrees/pipeline-{N}/{repo.name}/` with a fresh checkout branched from the correct default. Each pipeline gets its own directory — no branch switching, no stash operations, no conflicts between parallel pipelines.

**WORKTREE_ROOT**: `{PROJECT_ROOT}/.claude/worktrees/pipeline-{N}` — pass this to dev and rev agents.

**Note**: Story files in `{PROJECT_ROOT}/{CONFIG.project.stories_dir}` live in the parent repo (no worktree needed). Dev agents edit them directly.

---

## Step 4: Dispatch Initial Batch

Assign the first N stories (N = pipeline count) to pipelines.

For each pipeline (1 through N):
1. TaskUpdate the story task: status -> in_progress, owner -> dev-{N}
2. Update state file: set story status -> "development", assign pipeline/agents
3. SendMessage to dev-{N}:

```
Your worktree root is: {WORKTREE_ROOT}
Work in these repo directories (already on branch {CONFIG.pipeline.branch_prefix}{story-id}):
- {WORKTREE_ROOT}/{repo1.name}
- {WORKTREE_ROOT}/{repo2.name}

Now implement the story at: {story_path}
Follow your workflow instructions. YOLO mode — no pauses.
Remember: update the story file (tasks [x], File List, Dev Agent Record, Change Log, Status).
```

---

## Step 5: Monitor & Dispatch Loop

Wait for agent messages. Read [references/monitoring-handlers.md](references/monitoring-handlers.md) for detailed handler implementations. Summary dispatch table:

| Message Pattern | Action |
|----------------|--------|
| `IMPLEMENTATION COMPLETE` | Verify clean git status in worktree, update state -> review, send review request to rev-{N} |
| `REVIEW CLEAN` | Mark complete, dispatch next story to pipeline |
| `REVIEW FINDINGS` | Check iteration count; if < max: send findings to dev for fix plan; if >= max: escalate + defer |
| `FIX PLAN` | Review plan, approve or request revision |
| `FIXES APPLIED` | Send re-review request to rev-{N} |
| `BLOCKED` | Skip story + notification, dispatch next |
| `REVIEW TIMEOUT/ERROR` (after retry) | Skip review + notification, dispatch next |
| All pipelines idle | Proceed to Step 6 |

---

## Step 6: Merge Phase

Read [references/merge-procedure.md](references/merge-procedure.md) for the complete merge sequence.

Summary: merge each completed story (ordered by story ID) from worktree branches into default branches, run tests after each merge, revert on >2 failures, clean up worktrees and branches.

---

## Step 7: Final Report

```
### Bender Pipeline — Run Complete

**Stories**: {completed}/{total}
**Pipelines Used**: {N}
**Total Review Iterations**: {sum across all stories}

| # | Story ID | Title | Review Iterations | Escalations | Status |
|---|----------|-------|-------------------|-------------|--------|

**Test Status**:
{for each repo in CONFIG.repos: repo.name: pass/fail}

**Merge Status**: All branches merged to default branches
**Escalations**: {count}
**Stories Needing Manual Review**: {list if any}

Pipeline complete.
```

---

## Step 7.5: Auto-Commit & Push (if enabled)

If `{CONFIG.hooks.auto_commit_push}` is true:
- Run the commit skill specified in `{CONFIG.hooks.commit_skill}` (default: `/commit`)
- No user confirmation needed — the pipeline handles this end-to-end.

---

## Step 8: Shutdown Team

1. Send `shutdown_request` to all agents (dev-1..N, rev-1..N)
2. Wait for shutdown confirmations
3. `TeamDelete` to clean up

---

## Escalation Rules

All escalations are auto-decided. Notifications sent via the configured adapter.

| Condition | Action |
|-----------|--------|
| >2 test regressions in a fix batch | Dev HALTs, team-lead notifies + skips story |
| {CONFIG.pipeline.max_review_iterations} review iterations with HIGH findings | Auto-defer findings, mark complete with warnings + notify |
| Dev agent blocked | Skip story + notify |
| Review tool timeout (after retry) | Skip review, mark needs manual review + notify |
| Review tool error/crash (after retry) | Skip review, mark needs manual review + notify |
| Merge conflict unresolvable | Abort merge for that story + notify |
| >2 test failures after merge | Revert merge + notify |
| All pipelines halted | Full stop, send summary |

Notification dispatch (if adapter != "none"):
```bash
{SKILL_ROOT}/adapters/notifications/{CONFIG.notifications.adapter}/escalation.sh "{message}"
```

---

## Rules

- NEVER push to remote during development — only auto-commit in Step 7.5 pushes
- NEVER let dev agents modify files outside their story's scope
- NEVER force-push or delete branches with unmerged work
- ALWAYS run full test suites between fix batches and after merges
- ALWAYS use git worktrees for parallel pipeline isolation (Step 3)
- ALWAYS update pipeline state file on every status change
- Pipeline runs fully unattended — auto-decide on all escalations
- If a finding is invalid, dev agent explains why in fix plan — team-lead decides

---

## Reference Files

| File | Load When | Contents |
|------|-----------|----------|
| [references/dev-agent-prompt.md](references/dev-agent-prompt.md) | Step 2 (agent spawn) | Dev agent prompt template with {DEV_WORKFLOW_FRAGMENT} insertion |
| [references/rev-agent-prompt.md](references/rev-agent-prompt.md) | Step 2 (agent spawn) | Review agent prompt template with {REVIEW_TOOL_FRAGMENT} insertion |
| [references/monitoring-handlers.md](references/monitoring-handlers.md) | Step 5 (monitoring loop) | Detailed message handler implementations |
| [references/merge-procedure.md](references/merge-procedure.md) | Step 6 (merge phase) | Merge sequence, conflict handling, test suites, revert logic |
| [references/pipeline-state-schema.md](references/pipeline-state-schema.md) | Step 2 (state init) + after context compaction | State JSON structure, transitions, recovery |
| [references/config-schema.md](references/config-schema.md) | Step 0 (config load) | Configuration file format reference |
