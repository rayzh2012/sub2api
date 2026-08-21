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

# Claude Code officially supports both variables below for routing through a
# custom gateway. ANTHROPIC_AUTH_TOKEN is sent as Authorization: Bearer <token>,
# which Sub2API accepts for API-key authentication.
export ANTHROPIC_BASE_URL="${ANTHROPIC_BASE_URL:-$SUB2API_BASE_URL}"
export ANTHROPIC_AUTH_TOKEN="${ANTHROPIC_AUTH_TOKEN:-$SUB2API_API_KEY}"

# Avoid a stale official API key winning over the gateway token.
unset ANTHROPIC_API_KEY || true

if [[ -n "${SUB2API_MODEL:-}" && -z "${ANTHROPIC_MODEL:-}" ]]; then
  export ANTHROPIC_MODEL="$SUB2API_MODEL"
fi

if [[ -n "${ENABLE_TOOL_SEARCH:-}" ]]; then
  export ENABLE_TOOL_SEARCH
fi

if ! command -v claude >/dev/null 2>&1; then
  echo "error: Claude Code CLI ('claude') is not installed or not on PATH" >&2
  exit 127
fi

exec claude "$@"
