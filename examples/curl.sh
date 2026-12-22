#!/usr/bin/env bash
# Quick checks against KeyRoute. Usage: KEYROUTE_API_KEY=sk-... bash examples/curl.sh
set -euo pipefail
: "${KEYROUTE_API_KEY:?set KEYROUTE_API_KEY}"
BASE="https://api.keyroute.io"

echo "== GET /v1/models"
printf 'Authorization: Bearer %s\n' "$KEYROUTE_API_KEY" | curl -sS -w '\nHTTP %{http_code}\n' -H @- "$BASE/v1/models"

echo "== POST /v1/chat/completions"
printf 'Authorization: Bearer %s\n' "$KEYROUTE_API_KEY" | curl -sS -w '\nHTTP %{http_code}\n' -H @- \
  -H 'Content-Type: application/json' "$BASE/v1/chat/completions" \
  -d '{"model": "gpt-4.1", "messages": [{"role": "user", "content": "hi"}]}'
