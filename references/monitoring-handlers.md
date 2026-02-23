# Monitoring Handlers — Step 5 Message Processing

Read this file when entering the monitoring loop (Step 5). Each handler specifies: state updates, message to send, and escalation conditions.

In all handlers below:
- `{PROJECT_ROOT}` refers to the project directory
- `{WORKTREE_ROOT}` refers to `{PROJECT_ROOT}/.claude/worktrees/pipeline-{N}`
- `{STATE_FILE}` refers to the pipeline state file path (see pipeline-state-schema.md)
- `{CONFIG}` refers to the parsed `.claude/bender.yaml` configuration
- Notification dispatch: `{SKILL_ROOT}/adapters/notifications/{CONFIG.notifications.adapter}/escalation.sh "{message}"`
  (skip if adapter is "none")

---

## Handler: IMPLEMENTATION COMPLETE

**Trigger**: dev-N reports "IMPLEMENTATION COMPLETE for story {id}"

1. **Verify clean git status** in the worktree before dispatching review:
   ```bash
   cd {WORKTREE_ROOT}/{repo} && git status --porcelain
   ```
   - If dirty (uncommitted changes): SendMessage to dev-{N}: "Commit all changes before review. `git status` shows uncommitted work in {repo}."
   - If clean: proceed to step 2

2. Record the current commit SHA for diff-based re-reviews:
   ```bash
   cd {WORKTREE_ROOT}/{repo} && git rev-parse HEAD
   ```
   Store as `review_base_commit` in state file for this story.

3. Update state file: set story status -> `"review"`, current_phase -> `"review"`
4. Log: "Pipeline {N}: Story {id} implementation done. Sending to review."
5. **Check findings ledger** for related findings from other pipelines. If any overlap with this story's affected files/modules, include them as advisories.
6. SendMessage to rev-{N}:
```
Review story at {story_path} on branch {CONFIG.pipeline.branch_prefix}{id}.
Worktree: {WORKTREE_ROOT}
Repos: {repo_list}

Acceptance Criteria to validate:
{list of ACs from the story file}

{ADVISORY: if findings_ledger has related entries, include them here}
```

---

## Handler: REVIEW CLEAN

**Trigger**: rev-N reports "REVIEW CLEAN for story {id}"

1. Update state file: set story status -> `"complete"`, add to completed list
2. TaskUpdate story task: status -> completed
3. Log: "Pipeline {N}: Story {id} PASSED review."
4. If stories remain in queue:
   a. Pick next pending story
   b. Create worktree branches (Step 3 pattern) — reuse pipeline-{N} worktree directory:
      ```bash
      # Remove old worktree
      cd {PROJECT_ROOT}/{repo.path} && git worktree remove {WORKTREE_ROOT}/{repo.name} --force
      # Create new worktree for next story
      git worktree add {WORKTREE_ROOT}/{repo.name} -b {CONFIG.pipeline.branch_prefix}{next-id} {repo.default_branch}
      ```
   c. TaskUpdate: status -> in_progress, owner -> dev-{N}
   d. Update state file: set new story status -> `"development"`, assign pipeline/agents
   e. SendMessage to dev-{N} with new story (Step 4 pattern)
5. If no stories remain: Pipeline {N} idle.

---

## Handler: REVIEW FINDINGS

**Trigger**: rev-N reports "REVIEW FINDINGS for story {id}: X High, Y Medium, Z Low"

1. Update state file: increment `review_iterations`, set current_phase -> `"fixing"`, store `findings_summary`
2. **Add findings to findings_ledger** in state file (story_id, severity, category, file, summary)
3. **Read `review_iterations` from state file** (source of truth, not memory)
4. If iteration < {CONFIG.pipeline.max_review_iterations}:
   - SendMessage to dev-{N}:
   ```
   Review findings for story {id} (iteration {iter}/{max}).

   MANDATORY: Send me your FIX PLAN before making ANY code changes.
   Do NOT commit fixes until I approve the plan.

   Findings to address:
   {paste complete findings verbatim from rev-N}
   ```
5. If iteration >= {CONFIG.pipeline.max_review_iterations} AND HIGH findings remain:
   - Update state file: add to escalations, set status -> `"complete_with_warnings"`
   - Auto-decision: Defer remaining HIGH findings, mark story complete with warnings
   - Log remaining findings in story file's Dev Agent Record -> Completion Notes
   - **Add deferred findings to findings_ledger** with `deferred: true`
   - Send notification:
     `"Story {id}: {max} review iterations exhausted. {N} HIGH findings deferred. Story marked complete with warnings."`
   - Continue pipeline — assign next story to this pipeline

---

## Handler: FIX PLAN

**Trigger**: dev-N sends "FIX PLAN for story {id}: {plan}"

1. Review the plan:
   - Does it address ALL findings?
   - Is risk ordering correct (trivial -> logic -> architectural)?
   - Are affected files within story scope?
2. If good: SendMessage to dev-{N}: "Plan approved. Proceed with fixes."
3. If issues: SendMessage to dev-{N}: "Plan revision needed: {feedback}"

---

## Handler: FIXES APPLIED

**Trigger**: dev-N reports fixes are complete

1. **Verify clean git status** (same check as IMPLEMENTATION COMPLETE handler step 1)
2. Record current commit SHA as `prev_review_commit` in state for diff-based re-review
3. Update state file: set current_phase -> `"review"`
4. SendMessage to rev-{N}:
```
Re-review story at {story_path} on branch {CONFIG.pipeline.branch_prefix}{id}.
Worktree: {WORKTREE_ROOT}
Repos: {repo_list}

Previous findings that were fixed:
{summary of findings from last review}

For incremental review, diff since last review:
cd {WORKTREE_ROOT}/{repo} && git diff {prev_review_commit}..HEAD

Verify fixes and check for new issues.
```

---

## Handler: BLOCKED

**Trigger**: dev-N reports "BLOCKED on story {id}: {reason}"

1. Update state file: set story status -> `"blocked"`, add to escalations
2. **Add block reason to findings_ledger** (for cross-pipeline awareness)
3. Send notification: `"Story {id} BLOCKED: {reason}. Skipping to next story."`
4. Skip this story and assign next pending story to this pipeline (Step 4 pattern)
5. If no stories remain: Pipeline {N} idle.

---

## Handler: REVIEW TIMEOUT / REVIEW ERROR

**Trigger**: rev-N reports "REVIEW TIMEOUT" or "REVIEW ERROR for story {id}"

**Note**: Rev-agent already retries once before reporting. This handler fires only after retry exhaustion.

1. Update state file: add to escalations, set story status -> `"complete_no_review"`
2. **Add to findings_ledger** with category "review_failure"
3. Send notification: `"Story {id}: Review {timeout/error} after retry. Marking complete without review — needs manual review later."`
4. Mark story complete (skip review) and continue pipeline with next story

---

## Termination: All Pipelines Idle

When ALL pipelines are idle AND task queue is empty -> proceed to Step 6 (Merge Phase).
