# Configuration Schema — `.claude/bender.yaml`

This file documents the format of the configuration file that bender-pipeline reads at startup.

---

## Full Schema

```yaml
# .claude/bender.yaml
version: 1                            # Config schema version (required)

# ── Project Layout ────────────────────────────────────────────────────
project:
  stories_dir: "docs/stories/"         # Where story files live (relative to project root)
  story_pattern: "*.story.md"          # Glob pattern for story files within epic dirs

# ── Repositories ──────────────────────────────────────────────────────
repos:                                 # List of git repositories in this project
  - name: my-backend                   # Short name (used in logs, worktree dirs)
    path: "./my-backend"               # Path relative to project root
    default_branch: main               # Branch to merge into (main, master, etc.)
    test_command: "pytest tests/ -v"   # Command to run tests (executed from repo root)
    test_timeout: 120                  # Test timeout in seconds (default: 120)

  - name: my-frontend
    path: "./my-frontend"
    default_branch: main
    test_command: "npx vitest run"
    test_timeout: 120

# ── Pipeline Settings ─────────────────────────────────────────────────
pipeline:
  max_pipelines: 4                     # Max concurrent Dev+Review pairs (1-4)
  max_review_iterations: 3             # Before auto-escalation
  branch_prefix: "story/"              # Branch naming: {prefix}{story-id}

# ── Dev Workflow ──────────────────────────────────────────────────────
dev_workflow:
  adapter: simple                      # Options: simple | bmad | custom
  # --- bmad adapter options ---
  # bmad_root: "./_bmad"
  # dev_agent_command: ".claude/commands/bmad-agent-bmm-dev.md"
  # workflow_engine: "_bmad/core/tasks/workflow.xml"
  # workflow_config: "_bmad/bmm/workflows/4-implementation/dev-story/workflow.yaml"
  # --- custom adapter options ---
  # prompt_file: "./my-custom-dev-prompt.md"

# ── Review Tool ───────────────────────────────────────────────────────
review_tool:
  adapter: claude-self-review          # Options: claude-self-review | codex-cli | custom
  # --- codex-cli adapter options ---
  # codex_path: "codex"                # Will use `which codex` if not set
  # review_prompt: ".codex/prompts/code-review.md"
  # timeout: 900                       # First attempt timeout (seconds)
  # retry_timeout: 1200                # Retry timeout (seconds)
  # --- custom adapter options ---
  # prompt_file: "./my-custom-review-prompt.md"

# ── Notifications (optional) ──────────────────────────────────────────
notifications:
  adapter: none                        # Options: none | telegram | slack | webhook
  # --- telegram ---
  # bot_token_env: "TELEGRAM_BOT_TOKEN"
  # chat_id_env: "TELEGRAM_CHAT_ID"
  # --- slack ---
  # webhook_url_env: "SLACK_WEBHOOK_URL"
  # --- webhook ---
  # url_env: "NOTIFICATION_WEBHOOK_URL"
  # method: POST

# ── Hooks (optional) ─────────────────────────────────────────────────
hooks:
  pre_commit_tests: true               # Enable pre-commit test gating
  auto_commit_push: true               # Auto-commit and push after merge phase
  commit_skill: "/commit"              # Skill to invoke for committing
```

---

## Field Reference

| Field | Required | Default | Description |
|-------|----------|---------|-------------|
| `version` | Yes | — | Must be `1` |
| `project.stories_dir` | Yes | — | Relative path to story files |
| `project.story_pattern` | No | `"*.md"` | Glob for story files |
| `repos` | Yes | — | At least one repo required |
| `repos[].name` | Yes | — | Short identifier |
| `repos[].path` | Yes | — | Relative path from project root |
| `repos[].default_branch` | Yes | — | Branch to merge into |
| `repos[].test_command` | Yes | — | Shell command to run tests |
| `repos[].test_timeout` | No | `120` | Timeout in seconds |
| `pipeline.max_pipelines` | No | `4` | 1-4 |
| `pipeline.max_review_iterations` | No | `3` | Before escalation |
| `pipeline.branch_prefix` | No | `"story/"` | Branch name prefix |
| `dev_workflow.adapter` | No | `"simple"` | Dev workflow engine |
| `review_tool.adapter` | No | `"claude-self-review"` | Review tool |
| `notifications.adapter` | No | `"none"` | Notification channel |
| `hooks.pre_commit_tests` | No | `true` | Gate commits on tests |
| `hooks.auto_commit_push` | No | `true` | Push after merge |
| `hooks.commit_skill` | No | `"/commit"` | Commit skill command |
