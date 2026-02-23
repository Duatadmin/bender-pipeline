# bender-pipeline — Version History

> "Bite my shiny metal pipeline!"

Track changes between versions. After each pipeline run, add a **Run Report** entry under the current version noting what worked, what didn't, and any adjustments made.

---

## v2.0.0 — 2026-02-23 (First Public Release)

Extracted from the nodl_beta auto-dev-loop skill and made generic with pluggable adapters.

### Features
- **Pluggable dev workflows**: simple (built-in), bmad, custom
- **Pluggable review tools**: claude-self-review (built-in), codex-cli, custom
- **Pluggable notifications**: none, telegram, slack, webhook
- **Configuration via `.claude/bender.yaml`** — no hardcoded repo names, test commands, or paths
- **Interactive setup wizard** — auto-detects repos on first run
- **npm install** with automatic skill symlink via postinstall
- **Git worktree isolation** — each pipeline gets its own working directory
- **Persistent pipeline state** — survives context compaction and crashes
- **Cross-pipeline findings ledger** — knowledge sharing between parallel pipelines
- **Structured review output** — `CODE REVIEW FINDINGS TABLE` for machine-parseable findings
- **Codex CLI retry + backoff** — handles ~50% failure rate gracefully
- **Diff-based review scope** — focuses review on changed files only
- **Pre-commit test hook** — config-driven, blocks on timeout
- **Adaptive escalation** — `findings_history[]` for trend-based iteration decisions

### Based on Production Experience
Developed from running parallel pipelines on mobile app stories 1.2–1.6:
- 3 of 5 stories merged, 2 blocked (environment dependency)
- Git worktree isolation fixed the #1 bug (wrong branch bases from shared checkout)
- Cross-LLM review (Codex) found issues same-LLM review missed
- 14 context compactions survived via persistent state
- 85 total agents spawned (dev agents spawn research subagents — this is normal)

---

## Run Report Template

After each pipeline run, copy this template and fill it in:

```
### Run: {date} — {description}
**Session**: {session-id}
**Stories**: {list}
**Result**: {X of Y merged, Z blocked}
**Config**: {adapter combo, e.g., bmad + codex-cli + telegram}

#### What worked
- ...

#### What didn't work
- ...

#### Adjustments made
- ...
```
