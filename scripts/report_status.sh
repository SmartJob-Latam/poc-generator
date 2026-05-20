#!/usr/bin/env bash
# report_status.sh <status> <message> [output_json]
# Env requeridas: REQUIREMENT_ID, USER_ID, CLIENT_ID,
#                 WORKFLOW_STATUS_URL, WORKFLOW_STATUS_API_KEY
set -euo pipefail

STATUS="$1"
MESSAGE="$2"
OUTPUT="${3:-}"

BODY=$(jq -n \
  --arg agent_id  "poc_generator" \
  --arg client_id "$CLIENT_ID" \
  --arg req_id    "$REQUIREMENT_ID" \
  --arg user_id   "$USER_ID" \
  --arg status    "$STATUS" \
  --arg message   "$MESSAGE" \
  --arg output    "$OUTPUT" \
  '{
    agent_id:       $agent_id,
    client_id:      $client_id,
    requirement_id: $req_id,
    user_id:        $user_id,
    status:         $status,
    metadata:       { message: $message },
    input:          "",
    output:         $output
  }')

curl -sf -X POST "${WORKFLOW_STATUS_URL}/status" \
  -H "Content-Type: application/json" \
  -H "X-API-Key: ${WORKFLOW_STATUS_API_KEY}" \
  -d "$BODY" \
  || echo "WARN: No se pudo reportar estado '$STATUS' al workflow-status"
