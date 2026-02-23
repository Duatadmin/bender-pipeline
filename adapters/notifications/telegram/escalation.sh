#!/usr/bin/env bash
# Telegram escalation notification
# Usage: escalation.sh "Your message here"
# Requires: TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID env vars (or in .env)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Try loading .env from project root (walk up from script location)
for ENV_CANDIDATE in "$SCRIPT_DIR/../../../.env" "$SCRIPT_DIR/../../../../.claude/.env"; do
  if [ -f "$ENV_CANDIDATE" ]; then
    source "$ENV_CANDIDATE"
    break
  fi
done

if [ -z "${TELEGRAM_BOT_TOKEN:-}" ] || [ -z "${TELEGRAM_CHAT_ID:-}" ]; then
  echo "Warning: TELEGRAM_BOT_TOKEN or TELEGRAM_CHAT_ID not set. Skipping notification." >&2
  exit 0
fi

MESSAGE="${1:-No message provided}"

curl -s -X POST "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
  -d chat_id="$TELEGRAM_CHAT_ID" \
  -d text="$MESSAGE" \
  -d parse_mode="Markdown" \
  > /dev/null 2>&1

exit 0
