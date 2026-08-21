#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${SUB2API_CLAUDE_ENV_FILE:-${SCRIPT_DIR}/.env}"

if [[ "${1:-}" == "--env" ]]; then
  [[ $# -ge 2 ]] || { echo "error: --env requires a file path" >&2; exit 2; }
  ENV_FILE="$2"
  shift 2
elif [[ "${1:-}" == --env=* ]]; then
  ENV_FILE="${1#--env=}"
  shift
fi

if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
elif [[ -n "${SUB2API_CLAUDE_ENV_FILE:-}" ]]; then
  echo "error: env file not found: $ENV_FILE" >&2
  exit 2
fi

SUB2API_BASE_URL="${SUB2API_BASE_URL:-http://127.0.0.1:8080}"
SUB2API_BASE_URL="${SUB2API_BASE_URL%/}"

: "${SUB2API_API_KEY:?Set SUB2API_API_KEY or put it in $ENV_FILE}"
: "${SUB2API_MODEL:?Set SUB2API_MODEL to a model exposed by your Sub2API group}"

command -v curl >/dev/null 2>&1 || { echo "error: curl is required" >&2; exit 127; }

printf '1/2 health: '
if curl -fsS "${SUB2API_BASE_URL}/health" >/dev/null; then
  echo "OK"
else
  echo "FAILED" >&2
  exit 1
fi

TMP_BODY="$(mktemp)"
trap 'rm -f "$TMP_BODY"' EXIT

REQUEST_BODY="$(cat <<JSON
{
  "model": "${SUB2API_MODEL}",
  "max_tokens": 64,
  "messages": [
    {"role": "user", "content": "Reply with exactly SUB2API_OK and nothing else."}
  ]
}
JSON
)"

printf '2/2 /v1/messages: '
HTTP_CODE="$(curl -sS \
  -o "$TMP_BODY" \
  -w '%{http_code}' \
  -X POST "${SUB2API_BASE_URL}/v1/messages" \
  -H "Authorization: Bearer ${SUB2API_API_KEY}" \
  -H 'Content-Type: application/json' \
  -H 'anthropic-version: 2023-06-01' \
  --data-binary "$REQUEST_BODY")"

if [[ "$HTTP_CODE" != 2* ]]; then
  echo "FAILED (HTTP $HTTP_CODE)" >&2
  cat "$TMP_BODY" >&2
  echo >&2
  exit 1
fi

echo "HTTP $HTTP_CODE"
cat "$TMP_BODY"
echo

if command -v python3 >/dev/null 2>&1; then
  python3 - "$TMP_BODY" <<'PY'
import json
import sys

path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    payload = json.load(f)

texts = []
for block in payload.get("content", []):
    if isinstance(block, dict) and block.get("type") == "text":
        texts.append(str(block.get("text", "")))

text = "\n".join(texts)
if "SUB2API_OK" not in text:
    raise SystemExit("error: request succeeded but expected SUB2API_OK was not found")

print("gateway response marker: OK")
PY
fi
