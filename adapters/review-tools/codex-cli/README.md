# Codex CLI Review Adapter

This adapter uses [Codex CLI](https://github.com/openai/codex) for **cross-LLM adversarial code review**. A different LLM (via Codex) reviews code written by Claude — catching issues that same-LLM review might miss.

## Prerequisites

1. **Codex CLI installed and in PATH**:
   ```bash
   npm install -g @openai/codex
   which codex    # Must return a valid path
   ```

2. **A code review prompt file** in your project. If using BMAD:
   ```bash
   ls .codex/prompts/bmad-bmm-workflows-code-review.md
   ```
   Or create your own review prompt file with instructions for the reviewer.

3. **BMAD installed for Codex** (if using BMAD review prompts): The review prompt file references BMAD workflows and checklists. Both Claude Code (dev agent) and Codex (review agent) need access to the `_bmad/` directory.

## Configuration

In `.claude/bender.yaml`:

```yaml
review_tool:
  adapter: codex-cli
  codex_path: "codex"                                          # or full path
  review_prompt: ".codex/prompts/bmad-bmm-workflows-code-review.md"
  timeout: 900                                                 # 15 min first attempt
  retry_timeout: 1200                                          # 20 min retry
```

## How It Works

The review agent:
1. Generates a git diff of all story changes
2. Invokes Codex CLI with `--full-auto --ephemeral` flags
3. Passes the review prompt + diff + story path to Codex
4. Parses the structured `CODE REVIEW FINDINGS TABLE` from Codex output
5. Reports findings (or clean) to the team-lead
6. On timeout/error: retries once with increased timeout, then escalates

## Reliability Notes

From production experience:
- Codex CLI can have ~50% failure rate (timeouts + crashes)
- The retry mechanism handles most transient failures
- Diff-based review scope reduces context and improves reliability
- The structured output format (`CODE REVIEW FINDINGS TABLE`) ensures parseable results
- After 2 failures, the pipeline marks the story as `complete_no_review` and continues
