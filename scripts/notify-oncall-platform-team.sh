#!/usr/bin/env bash
# IDP utility: tell the on-call Platform Engineers that the harness needs a human.
#
# Usage: notify-oncall-platform-team.sh "<short summary>"
#
# Posts a message to ONCALL_WEBHOOK_URL. Any webhook that accepts a JSON body
# of the form {"text": "..."} works, for example a Slack incoming webhook or a
# Microsoft Teams workflow webhook. If ONCALL_WEBHOOK_URL is not set, the script
# writes a warning to the job log and exits 0, so the workflow's own gate
# decides whether the job fails.
#
# Optional environment:
#   JEV_RESPONSE  Jev's JSON answer, included so the human sees the classification.
set -euo pipefail

SUMMARY="${1:-Harness failure needs attention}"
RUN_URL="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-unknown/repo}/actions/runs/${GITHUB_RUN_ID:-0}"

CLASSIFICATION="not classified"
if [ -n "${JEV_RESPONSE:-}" ]; then
  CLASSIFICATION=$(jq -r '.answers.root_cause.choice // "not classified"' <<<"$JEV_RESPONSE" 2>/dev/null || echo "not classified")
fi

MESSAGE="${SUMMARY} in ${GITHUB_REPOSITORY:-this repository} (workflow: ${GITHUB_WORKFLOW:-local}, Jev classification: ${CLASSIFICATION}). Run: ${RUN_URL}"

if [ -z "${ONCALL_WEBHOOK_URL:-}" ]; then
  echo "::warning::ONCALL_WEBHOOK_URL is not set, so nobody was paged. Message was: ${MESSAGE}"
  exit 0
fi

PAYLOAD=$(jq -n --arg text "$MESSAGE" '{text: $text}')
curl --fail --silent --show-error --max-time 30 \
  -H "Content-Type: application/json" \
  --data "$PAYLOAD" \
  "$ONCALL_WEBHOOK_URL" > /dev/null

echo "On-call Platform Engineers notified."
