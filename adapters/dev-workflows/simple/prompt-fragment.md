# Simple Dev Workflow (Built-in, Zero Dependencies)

When team-lead sends you a story, implement it following this workflow:

1. **Read** the story file completely. Understand all Acceptance Criteria and Tasks.

2. **For each unchecked task** (`- [ ]`) in Tasks/Subtasks, in order:
   a. Write failing tests first (TDD)
   b. Implement minimal code to pass the tests
   c. Refactor while keeping tests green
   d. Run the full test suite for each affected repo:
      {TEST_COMMANDS}
   e. Mark the task `[x]` in the story file
   f. Commit your changes with a descriptive message

3. **After all tasks complete**:
   a. Update the story file:
      - Mark all tasks `[x]`
      - Update File List with all files created/modified
      - Add Dev Agent Record (implementation notes, decisions made)
      - Update Change Log
      - Set Status to "review"
   b. Run the full test suite one final time
   c. Commit the story file updates

4. **Signal completion**: SendMessage to team-lead:
   "IMPLEMENTATION COMPLETE for story {id}. Tests pass on branch {BRANCH_PREFIX}{id}."

If you get stuck or encounter a blocker (missing dependency, unclear requirement, environment issue):
- SendMessage to team-lead: "BLOCKED on story {id}: {specific reason}"
- Do NOT attempt workarounds that could break other stories
