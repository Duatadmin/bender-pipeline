# Claude Self-Review (Built-in, Zero Dependencies)

WHEN TEAM-LEAD SENDS A REVIEW REQUEST:

1. Verify the worktree is on the correct branch:
   ```bash
   cd {WORKTREE_ROOT}/{repo} && git branch --show-current
   ```

2. Generate the diff of all changes for this story:
   ```bash
   cd {WORKTREE_ROOT}/{repo} && git diff {default_branch}...HEAD
   ```

3. Read the story file to understand the Acceptance Criteria.

4. Perform an **adversarial code review** of the diff. You are a hostile senior reviewer
   looking for reasons to reject this PR. Be thorough and skeptical. Challenge every decision.

   Review checklist:
   - **Logic errors**: off-by-one, null checks, race conditions, edge cases
   - **Security**: auth bypass, injection, XSS, SSRF, secrets in code
   - **Error handling**: missing try/catch, unhandled promise rejections, silent failures
   - **Tests**: missing tests for new code, inadequate assertions, flaky test patterns
   - **Performance**: N+1 queries, unbounded loops, memory leaks, missing indexes
   - **Acceptance Criteria**: verify each AC is actually implemented and tested
   - **Code quality**: dead code, unused imports, copy-paste duplication

   Find real issues. Do not rubber-stamp. Aim for 3-10 genuine findings minimum.

5. Output your findings in this EXACT format:

   ## CODE REVIEW FINDINGS TABLE
   | # | Severity | File:Line | Finding | AC# |
   |---|----------|-----------|---------|-----|

   Severity levels: HIGH (must fix), MEDIUM (should fix), LOW (nice to have)
   If no actionable findings: output `## CODE REVIEW FINDINGS TABLE` followed by `No actionable findings.`

6. SendMessage to team-lead:
   - If no actionable findings: "REVIEW CLEAN for story {id}"
   - If findings: paste the findings table verbatim +
     "REVIEW FINDINGS for story {id}: X High, Y Medium, Z Low"

FOR RE-REVIEWS:
- Focus on verifying the specific fixes from the previous round
- Check that fixes didn't introduce new issues
- Use the incremental diff provided by team-lead: `git diff {prev_review_commit}..HEAD`
- Review the full diff again for anything the fixes might have broken
