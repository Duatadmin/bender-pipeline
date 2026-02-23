# BMAD Dev Workflow Adapter

This adapter integrates with the [BMAD Method](https://github.com/bmadcode/BMAD-METHOD) for story implementation.

## Prerequisites

1. **BMAD installed in your project**: Clone or install BMAD into your project root:
   ```bash
   # The _bmad/ directory must exist at your project root
   ls _bmad/core/tasks/workflow.xml     # Workflow engine
   ls _bmad/bmm/workflows/              # Workflow configs
   ls _bmad/bmm/agents/dev.md           # Dev agent persona
   ```

2. **BMAD dev agent command**: A Claude Code command file that activates the BMAD dev persona:
   ```bash
   ls .claude/commands/bmad-agent-bmm-dev.md
   ```

3. **BMAD installed in Codex** (if using codex-cli review adapter): The code review prompt must reference BMAD's review workflow:
   ```bash
   ls .codex/prompts/bmad-bmm-workflows-code-review.md
   ```

## Configuration

In `.claude/bender.yaml`:

```yaml
dev_workflow:
  adapter: bmad
  bmad_root: "./_bmad"
  dev_agent_command: ".claude/commands/bmad-agent-bmm-dev.md"
  workflow_engine: "_bmad/core/tasks/workflow.xml"
  workflow_config: "_bmad/bmm/workflows/4-implementation/dev-story/workflow.yaml"
```

## How It Works

The dev agent:
1. Loads the BMAD agent command (activating the dev persona "Amelia")
2. Loads the BMAD workflow engine (XML-based step executor)
3. Processes the dev-story workflow config (YAML-based workflow definition)
4. Executes all workflow steps: read story, implement tasks, run tests, update story file
5. Reports IMPLEMENTATION COMPLETE when done
