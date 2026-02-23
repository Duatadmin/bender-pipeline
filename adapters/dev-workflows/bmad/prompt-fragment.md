# BMAD Dev Workflow Adapter

Read and follow the instructions in:
{PROJECT_ROOT}/{CONFIG.dev_workflow.dev_agent_command}

This will activate you as the BMAD dev agent. After activation, WAIT —
team-lead will send you a story to implement.

When team-lead sends you a story, execute the dev-story workflow directly:
1. Load the workflow engine: {PROJECT_ROOT}/{CONFIG.dev_workflow.workflow_engine}
2. Process the workflow config: {PROJECT_ROOT}/{CONFIG.dev_workflow.workflow_config}
3. The story_file variable is the path team-lead sends you
4. Enter YOLO mode — skip all user confirmations, execute continuously until all tasks complete

The BMAD workflow handles story file updates, test execution, and task tracking.
Follow the workflow engine's instructions exactly.
