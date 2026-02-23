#!/usr/bin/env bash
# Generic webhook escalation notification
# Usage: escalation.sh "Your message here"
# Requires: NOTIFICATION_WEBHOOK_URL env var (or in .env)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

for ENV_CANDIDATE in "$SCRIPT_DIR/../../../.env" "$SCRIPT_DIR/../../../../.claude/.env"; do
  if [ -f "$ENV_CANDIDATE" ]; then
    source "$ENV_CANDIDATE"
    break
  fi
done

if [ -z "${NOTIFICATION_WEBHOOK_URL:-}" ]; then
  echo "Warning: NOTIFICATION_WEBHOOK_URL not set. Skipping notification." >&2
  exit 0
fi

MESSAGE="${1:-No message provided}"

curl -s -X POST "$NOTIFICATION_WEBHOOK_URL" \
  -H 'Content-type: application/json' \
  -d "{\"text\": \"$MESSAGE\", \"source\": \"bender-pipeline\"}" \
  > /dev/null 2>&1

exit 0
