#!/usr/bin/env bash
# Slack escalation notification via webhook
# Usage: escalation.sh "Your message here"
# Requires: SLACK_WEBHOOK_URL env var (or in .env)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

for ENV_CANDIDATE in "$SCRIPT_DIR/../../../.env" "$SCRIPT_DIR/../../../../.claude/.env"; do
  if [ -f "$ENV_CANDIDATE" ]; then
    source "$ENV_CANDIDATE"
    break
  fi
done

if [ -z "${SLACK_WEBHOOK_URL:-}" ]; then
  echo "Warning: SLACK_WEBHOOK_URL not set. Skipping notification." >&2
  exit 0
fi

MESSAGE="${1:-No message provided}"

curl -s -X POST "$SLACK_WEBHOOK_URL" \
  -H 'Content-type: application/json' \
  -d "{\"text\": \"$MESSAGE\"}" \
  > /dev/null 2>&1

exit 0
