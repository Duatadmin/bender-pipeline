# Custom Dev Workflow Adapter

Use this adapter to provide your own dev workflow instructions.

## Configuration

In `.claude/bender.yaml`:

```yaml
dev_workflow:
  adapter: custom
  prompt_file: "./my-custom-dev-prompt.md"
```

## Interface Contract

Your custom prompt file will be inserted into the dev agent's prompt at the `{DEV_WORKFLOW_FRAGMENT}` insertion point. The dev agent already has:
- Worktree isolation instructions
- Story file update requirements
- Fix procedure for review findings
- Team communication rules

Your prompt fragment should instruct the dev agent on **how to implement a story**. It will receive:
- `{PROJECT_ROOT}` — project root path
- `{WORKTREE_ROOT}` — isolated worktree path
- `{TEST_COMMANDS}` — test commands for each repo (from config)

Your prompt MUST ensure the dev agent:
1. Implements all tasks from the story file
2. Runs tests and ensures they pass
3. Commits all changes
4. Sends `"IMPLEMENTATION COMPLETE for story {id}"` when done
5. Sends `"BLOCKED on story {id}: {reason}"` if stuck

These messages are how the pipeline tracks progress. Without them, the pipeline hangs.
