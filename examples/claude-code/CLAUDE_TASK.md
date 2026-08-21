# Claude Code task: validate and adopt Sub2API as the project AI gateway

Use this task when Claude Code is opened in the `rayzh2012/sub2api` fork or when
migrating another project to this gateway.

## Goal

Make Sub2API the single AI gateway for Claude Code and existing AI projects so
that downstream projects only know:

```text
AI_BASE_URL
AI_API_KEY
AI_MODEL
```

Provider credentials must stay inside Sub2API.

## Rules

1. Never print, commit, or echo real API keys/tokens.
2. Do not replace the fork deployment with `weishaw/sub2api:latest`.
3. Preserve upstream-sync friendliness: prefer the fork Compose override instead
   of rewriting `deploy/docker-compose.local.yml` unless there is a concrete bug.
4. Use a separate Sub2API key per project/agent when possible.
5. Do not claim a provider-backed test passed unless a real `/v1/messages`
   request completed successfully.
6. Keep changes minimal and reversible.

## Phase A: verify the fork deployment

Inspect:

```text
deploy/docker-compose.local.yml
deploy/docker-compose.fork.yml
Dockerfile
examples/claude-code/.env.example
examples/claude-code/smoke-test.sh
examples/claude-code/claude-sub2api.sh
```

Then run from `deploy/`:

```bash
cp -n .env.example .env
mkdir -p data postgres_data redis_data

docker compose \
  -f docker-compose.local.yml \
  -f docker-compose.fork.yml \
  up -d --build

docker compose \
  -f docker-compose.local.yml \
  -f docker-compose.fork.yml \
  ps

curl -fsS http://127.0.0.1:8080/health
```

If the build fails, diagnose the actual build error before changing the compose
architecture.

## Phase B: real API smoke test

Use an existing Sub2API API key and a model enabled for its group. Put them in a
local, ignored env file. Never commit it.

Example:

```bash
cp -n examples/claude-code/.env.example examples/claude-code/.env
```

Required local values:

```dotenv
SUB2API_BASE_URL=http://127.0.0.1:8080
SUB2API_API_KEY=<local secret>
SUB2API_MODEL=<model exposed by the selected group>
```

Run:

```bash
bash examples/claude-code/smoke-test.sh
```

Acceptance criteria:

```text
1/2 health: OK
2/2 /v1/messages: HTTP 2xx
gateway response marker: OK
```

If it fails, classify the failure before editing code:

```text
network / health
API-key authentication
group assignment
model mapping
account availability
quota / billing
upstream provider
Sub2API gateway translation
```

## Phase C: Claude Code routing

Verify the launcher without exposing the token:

```bash
bash examples/claude-code/claude-sub2api.sh -p 'Reply with CLAUDE_GATEWAY_OK'
```

The launcher must route using:

```text
ANTHROPIC_BASE_URL = SUB2API_BASE_URL
ANTHROPIC_AUTH_TOKEN = SUB2API_API_KEY
```

Do not add a real provider API key to Claude Code project files.

## Phase D: migrate an existing project

For the target repository:

1. Find all direct Anthropic/OpenAI/Grok/Gemini client construction sites.
2. Find hard-coded base URLs and provider secrets.
3. Centralize client configuration in one module.
4. Replace direct provider configuration with project-level gateway variables:

```dotenv
AI_BASE_URL=http://127.0.0.1:8080
AI_API_KEY=<project-specific Sub2API key>
AI_MODEL=<selected model>
```

5. Preserve the existing SDK when Sub2API supports its protocol; change as little
   application code as possible.
6. Add one smoke/integration test that proves requests go through the configured
   base URL.
7. Ensure `.env`, local credential files, logs, fixtures, and test snapshots do
   not contain live keys.

## Phase E: multi-project key separation

Recommend one key per workload, for example:

```text
claude-code
myth-engine
corpus-miner
novel-analysis
automation-agent
dev-smoke-test
```

Interactive development may receive higher concurrency. Batch/automation keys
should receive tighter quota/concurrency limits so a runaway job cannot consume
the interactive budget.

## Required final report

Return exactly these sections:

```text
DEPLOYMENT
REAL API TEST
CLAUDE CODE TEST
PROJECTS MIGRATED
FILES CHANGED
SECRETS CHECK
FAILURES / BLOCKERS
NEXT HIGHEST-LEVERAGE ACTION
```

For every test, report the command class and pass/fail result. Do not include
secret values in the report.
