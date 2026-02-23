# Merge Procedure — Step 6

Read this file when entering the merge phase (Step 6). All stories have completed review.

In all commands below:
- `{PROJECT_ROOT}` refers to the project directory
- `{CONFIG}` refers to the parsed `.claude/bender.yaml` configuration
- Repo default branches and test commands come from `{CONFIG}.repos[]`

---

## Merge Sequence

1. Announce: "All stories complete. Beginning merge phase."

2. For each completed story (**ordered by story ID**), for each affected repo:
   ```bash
   cd {PROJECT_ROOT}/{repo.path}
   git checkout {repo.default_branch}
   git merge {CONFIG.pipeline.branch_prefix}{story-id} --no-ff -m "Merge story {story-id}: {title}"
   ```

   Note: The story branch exists in the main repo (created by `git worktree add -b`).
   The worktree is just a checkout of that branch — the branch itself lives in the main repo's refs.

3. **If merge conflict**:
   - Attempt auto-resolution for simple conflicts
   - If unresolvable: abort merge (`git merge --abort`), send notification:
     `"Story {id}: Unresolvable merge conflict in {repo.name}. Files: {conflicting_files}. Story skipped from merge."`
   - Continue with remaining stories

4. **After each merge**, run the full test suite for that repo:
   ```bash
   cd {PROJECT_ROOT}/{repo.path} && {repo.test_command}
   ```
   Timeout: `{repo.test_timeout}` seconds.

5. **If >2 test failures after a merge**:
   - Revert: `git reset --hard HEAD~1`
   - Send notification:
     `"Story {id}: >2 test failures after merge in {repo.name}. Merge reverted. Story excluded from final merge."`
   - Continue with remaining stories

6. **After ALL merges**: run final full test suite across all repos

7. **Clean up worktrees and branches** for each merged story:
   ```bash
   # Remove the worktree first
   cd {PROJECT_ROOT}/{repo.path}
   git worktree remove {PROJECT_ROOT}/.claude/worktrees/pipeline-{N}/{repo.name} --force 2>/dev/null

   # Delete the story branch
   git branch -d {CONFIG.pipeline.branch_prefix}{story-id}
   ```

8. **Final worktree cleanup**:
   ```bash
   # Prune any orphaned worktree references
   cd {PROJECT_ROOT}/{repo.path} && git worktree prune

   # Remove the worktrees directory if empty
   rm -rf {PROJECT_ROOT}/.claude/worktrees/
   ```

9. **Stash cleanup** (safety net — worktrees should prevent stash creation):
   ```bash
   # In each repo, drop any stash entries referencing story branches
   cd {PROJECT_ROOT}/{repo.path}
   for ref in $(git stash list | grep '{CONFIG.pipeline.branch_prefix}' | cut -d: -f1); do
     git stash drop "$ref" 2>/dev/null
   done
   ```
