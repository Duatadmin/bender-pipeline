# Pipeline State Schema

The pipeline state file is the single source of truth for all pipeline state. It persists across context compactions.

**CRITICAL**: If your context gets compacted, READ this file FIRST to recover all counters and status.

---

## State File Location

```
{PROJECT_ROOT}/.claude/pipeline-runs/{run-id}/state.json
```

On pipeline start:
1. Generate `{run-id}` from timestamp: `run-YYYYMMDD-HHmmss`
2. Create directory: `mkdir -p {PROJECT_ROOT}/.claude/pipeline-runs/{run-id}`
3. Create symlink: `ln -sfn {run-id} {PROJECT_ROOT}/.claude/pipeline-runs/latest`
4. Write initial state to `state.json`
5. Create `events.jsonl` (append-only event log)

To find the state file after context compaction:
```bash
cat {PROJECT_ROOT}/.claude/pipeline-runs/latest/state.json
```

---

## JSON Structure

```json
{
  "run_id": "{run-id}",
  "session_start": "{ISO timestamp}",
  "project_root": "{PROJECT_ROOT}",
  "stories": {
    "{story_id}": {
      "path": "{story_path}",
      "status": "pending",
      "pipeline": null,
      "dev_agent": null,
      "rev_agent": null,
      "repos": ["{repo_list}"],
      "branch": "{branch_prefix}{story-id}",
      "worktree_root": null,
      "review_iterations": 0,
      "current_phase": "pending",
      "findings_summary": null,
      "review_base_commit": null,
      "prev_review_commit": null,
      "findings_history": []
    }
  },
  "pipelines": {
    "{N}": {
      "worktree_root": "{PROJECT_ROOT}/.claude/worktrees/pipeline-{N}",
      "current_story": null,
      "status": "idle"
    }
  },
  "completed": [],
  "escalations": [],
  "findings_ledger": []
}
```

---

## Findings Ledger

The `findings_ledger` is a cross-pipeline knowledge store. Every review finding, block reason, and review failure gets recorded here so the team-lead can cross-pollinate knowledge.

```json
{
  "findings_ledger": [
    {
      "story_id": "1.2",
      "pipeline": 1,
      "timestamp": "{ISO}",
      "severity": "HIGH",
      "category": "auth",
      "file": "src/auth_bridge.py:42",
      "summary": "JWT validation missing for edge case",
      "ac": "AC3",
      "deferred": false
    }
  ]
}
```

When dispatching a new story, check ledger entries whose `file` or `category` overlaps with the new story's affected files. Include matching entries as ADVISORY warnings to the dev agent.

---

## Events Log

Append to `{PROJECT_ROOT}/.claude/pipeline-runs/{run-id}/events.jsonl` on every state transition:

```json
{"ts": "{ISO}", "event": "story_dispatched", "story_id": "1.2", "pipeline": 1, "agent": "dev-1"}
{"ts": "{ISO}", "event": "implementation_complete", "story_id": "1.2", "pipeline": 1}
{"ts": "{ISO}", "event": "review_findings", "story_id": "1.2", "pipeline": 1, "high": 2, "medium": 1, "low": 0, "iteration": 1}
{"ts": "{ISO}", "event": "review_clean", "story_id": "1.2", "pipeline": 1}
{"ts": "{ISO}", "event": "story_complete", "story_id": "1.2", "pipeline": 1, "status": "complete"}
{"ts": "{ISO}", "event": "escalation", "story_id": "1.3", "reason": "BLOCKED: dependency not available"}
```

---

## State Transitions

```
pending -> development -> review -> fixing -> review -> ... -> complete
                                    |                        ^
                                  (iter >= max) --> complete_with_warnings

pending -> development -> blocked (skip story)
pending -> development -> review -> complete_no_review (review timeout/error after retry)
```

Valid `status` values: `pending`, `development`, `review`, `fixing`, `complete`, `blocked`, `complete_with_warnings`, `complete_no_review`

Valid `current_phase` values: `pending`, `development`, `review`, `fixing`

---

## Update Rules

- Update this file after **EVERY** status change using the Write tool
- Append to events.jsonl on **EVERY** state transition
- On `REVIEW FINDINGS`: increment `review_iterations` — this counter is the source of truth for the escalation rule, **not your memory**
- On `REVIEW FINDINGS`: add entries to `findings_ledger`
- On `REVIEW CLEAN`: move story to `completed` list
- On escalation: add entry to `escalations` list with story_id, reason, and timestamp
- Store `review_base_commit` and `prev_review_commit` SHAs for diff-based re-reviews

---

## Resume Procedure

On pipeline start, check if a previous run exists:
```bash
[ -f {PROJECT_ROOT}/.claude/pipeline-runs/latest/state.json ]
```

If found and state has in-progress stories:
1. Read the state file
2. Check which stories are `development`, `review`, or `fixing`
3. Verify worktrees still exist for active pipelines
4. Resume monitoring loop from current state
5. Re-dispatch agents for any stories that were in-progress
