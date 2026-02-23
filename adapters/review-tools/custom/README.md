# Custom Review Tool Adapter

Use this adapter to provide your own review tool instructions.

## Configuration

In `.claude/bender.yaml`:

```yaml
review_tool:
  adapter: custom
  prompt_file: "./my-custom-review-prompt.md"
```

## Interface Contract

Your custom prompt file will be inserted into the review agent's prompt at the `{REVIEW_TOOL_FRAGMENT}` insertion point. The review agent already has basic rules (read-only, no push, work in worktree).

Your prompt fragment should instruct the review agent on **how to perform a code review**. It will receive:
- `{PROJECT_ROOT}` — project root path
- `{WORKTREE_ROOT}` — isolated worktree path (already on story branch)
- Story path, acceptance criteria, and repo list from the team-lead's review request

Your prompt MUST ensure the review agent sends one of these messages:
- `"REVIEW CLEAN for story {id}"` — no issues found
- `"REVIEW FINDINGS for story {id}: X High, Y Medium, Z Low"` — with findings table
- `"REVIEW TIMEOUT for story {id}. Manual review needed."` — on failure
- `"REVIEW ERROR for story {id}: {error}. Manual review needed."` — on error

The findings MUST include a structured table:
```
## CODE REVIEW FINDINGS TABLE
| # | Severity | File:Line | Finding | AC# |
|---|----------|-----------|---------|-----|
```

These messages and the table format are how the pipeline tracks review status and extracts findings. Without them, the pipeline hangs or loses findings.
