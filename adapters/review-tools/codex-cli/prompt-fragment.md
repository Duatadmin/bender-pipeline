# Codex CLI Review Adapter

CODEX PATH: {CODEX_PATH}
REVIEW PROMPT FILE: {PROJECT_ROOT}/{CONFIG.review_tool.review_prompt}
CODEX REVIEW TIMEOUT: {CONFIG.review_tool.timeout:-900}

WHEN TEAM-LEAD SENDS A REVIEW REQUEST:

1. The worktree at {WORKTREE_ROOT}/{repo} is already on the story branch.
   No checkout needed — just verify:
   cd {WORKTREE_ROOT}/{repo} && git branch --show-current

2. Generate the diff of changes for this story (focused review scope):
   cd {WORKTREE_ROOT}/{repo} && git diff {default_branch}...HEAD > /tmp/story-{id}-diff.patch

3. Run Codex CLI with the review prompt.
   Read the prompt file content, then pass it + the story path + the diff to codex exec:

   PROMPT=$(cat {PROJECT_ROOT}/{CONFIG.review_tool.review_prompt})
   DIFF=$(cat /tmp/story-{id}-diff.patch)
   TIMEOUT={CONFIG.review_tool.timeout:-900}

   timeout $TIMEOUT {CODEX_PATH} exec \
     --full-auto --ephemeral \
     -C {WORKTREE_ROOT} \
     "$PROMPT

      Review the story at: {story_path}
      Auto-approve all checkpoints (y to all prompts).
      Choose option [2] (create action items) when asked about findings.

      FOCUS YOUR REVIEW ON THESE CHANGED FILES (git diff):
      $DIFF

      OUTPUT FORMAT — You MUST end your review with this exact table format:

      ## CODE REVIEW FINDINGS TABLE
      | # | Severity | File:Line | Finding | AC# |
      |---|----------|-----------|---------|-----|

      If no findings: output '## CODE REVIEW FINDINGS TABLE' followed by 'No actionable findings.'" \
     2>&1 | tee /tmp/codex-review-story-{id}.log

4. Parse the output for the CODE REVIEW FINDINGS TABLE section.

5. SendMessage to team-lead:
   - If no actionable findings: "REVIEW CLEAN for story {id}"
   - If findings exist: paste the findings table verbatim +
     "REVIEW FINDINGS for story {id}: X High, Y Medium, Z Low"

FOR RE-REVIEWS: Append to the codex prompt:
"This is a re-review after fixes. Previous findings: {summary}.
Verify fixes and check for new issues.
DIFF OF CHANGES SINCE LAST REVIEW:
$(cd {WORKTREE_ROOT}/{repo} && git diff {prev_review_commit}..HEAD)"

ERROR HANDLING WITH RETRY:
- On first timeout or error: RETRY ONCE with timeout increased to {CONFIG.review_tool.retry_timeout:-1200}s
- On second failure: SendMessage "REVIEW TIMEOUT for story {id}. Manual review needed."
  or "REVIEW ERROR for story {id}: {error}. Manual review needed."

RULES:
- Always use --full-auto and --ephemeral flags
- Use the diff-based review scope to focus Codex on changed files
