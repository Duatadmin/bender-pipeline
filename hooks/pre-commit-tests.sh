#!/usr/bin/env bash
set -euo pipefail

# Pre-commit test hook for bender-pipeline
# Reads repo config from .claude/bender.yaml to determine test commands.
# Intercepts git commit commands and runs the relevant test suite.
# Exit 0 = allow, Exit 2 = block

# Read JSON input from stdin
INPUT=$(cat)

# Fast check: skip if input doesn't contain "commit" at all
if ! echo "$INPUT" | grep -q 'commit'; then
  exit 0
fi

# Parse command using python3
COMMAND=$(echo "$INPUT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('tool_input',{}).get('command',''))" 2>/dev/null || echo "")

# Only intercept git commit commands
if ! echo "$COMMAND" | grep -qE 'git\s+commit'; then
  exit 0
fi

# Allow bypass via env var
if [ "${SKIP_TEST_HOOK:-0}" = "1" ]; then
  echo "SKIP_TEST_HOOK=1 set, bypassing pre-commit tests" >&2
  exit 0
fi

# Detect working directory
CWD=$(echo "$INPUT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('cwd',''))" 2>/dev/null || echo "")
CD_TARGET=$(echo "$COMMAND" | grep -oP "cd\s+['\"]?([^'\"&;]+)" | head -1 | sed "s/cd\s*['\"]*//") || true
REPO_HINT="${CD_TARGET:-$CWD}"

# Find project root (walk up to find .claude/bender.yaml)
find_project_root() {
  local dir="$1"
  while [ "$dir" != "/" ]; do
    if [ -f "$dir/.claude/bender.yaml" ]; then
      echo "$dir"
      return 0
    fi
    dir="$(dirname "$dir")"
  done
  return 1
}

PROJECT_ROOT=$(find_project_root "$REPO_HINT" 2>/dev/null) || exit 0
CONFIG_FILE="$PROJECT_ROOT/.claude/bender.yaml"

if [ ! -f "$CONFIG_FILE" ]; then
  exit 0  # No config = no pre-commit gating
fi

# Parse repos from config
REPO_JSON=$(python3 -c "
import yaml, json
with open('$CONFIG_FILE') as f:
    cfg = yaml.safe_load(f)
repos = cfg.get('repos', [])
print(json.dumps(repos))
" 2>/dev/null) || exit 0

# Match current repo against configured repos
MATCHED_REPO=$(python3 -c "
import json, sys
repos = json.loads('$REPO_JSON')
hint = '$REPO_HINT'
for repo in repos:
    if repo['name'] in hint or repo.get('path','').rstrip('/') in hint:
        print(json.dumps(repo))
        sys.exit(0)
sys.exit(1)
" 2>/dev/null) || exit 0

# Extract test command and timeout
TEST_CMD=$(echo "$MATCHED_REPO" | python3 -c "import sys,json; r=json.load(sys.stdin); print(r.get('test_command',''))" 2>/dev/null)
TEST_TIMEOUT=$(echo "$MATCHED_REPO" | python3 -c "import sys,json; r=json.load(sys.stdin); print(r.get('test_timeout', 120))" 2>/dev/null)
REPO_NAME=$(echo "$MATCHED_REPO" | python3 -c "import sys,json; r=json.load(sys.stdin); print(r.get('name','unknown'))" 2>/dev/null)
REPO_PATH=$(echo "$MATCHED_REPO" | python3 -c "import sys,json; r=json.load(sys.stdin); print(r.get('path',''))" 2>/dev/null)

if [ -z "$TEST_CMD" ]; then
  exit 0  # No test command configured
fi

# Determine test directory (worktree-aware)
TEST_DIR="$PROJECT_ROOT/$REPO_PATH"
if echo "$REPO_HINT" | grep -q '.claude/worktrees/'; then
  TEST_DIR="$REPO_HINT"
fi

echo "Pre-commit hook: running $REPO_NAME tests (timeout: ${TEST_TIMEOUT}s)..." >&2

# Run tests with timeout — BLOCK on timeout (exit 2)
EXIT_CODE=0
timeout "$TEST_TIMEOUT" bash -c "cd '$TEST_DIR' && $TEST_CMD" 2>&1 || EXIT_CODE=$?

if [ "$EXIT_CODE" -eq 124 ]; then
  echo "BLOCKED: Tests timed out after ${TEST_TIMEOUT}s. Commit blocked for safety." >&2
  exit 2
fi

if [ "$EXIT_CODE" -ne 0 ]; then
  echo "BLOCKED: $REPO_NAME tests failed (exit code: $EXIT_CODE). Fix before committing." >&2
  exit 2
fi

exit 0
