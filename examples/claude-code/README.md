# Claude Code through this Sub2API fork

This directory is a small integration kit for routing Claude Code through this
Sub2API fork without putting upstream provider credentials into every project.

## Why it works

Claude Code supports:

- `ANTHROPIC_BASE_URL` to override the Anthropic API endpoint.
- `ANTHROPIC_AUTH_TOKEN` to send a custom `Authorization: Bearer <token>` header.

Sub2API accepts Bearer API-key authentication and exposes the Anthropic-compatible
`POST /v1/messages` endpoint, so a Sub2API API key can be used directly as the
Claude Code gateway token.

## 1. Run the fork, not the upstream image

The upstream local compose file uses the published upstream image. This fork adds
an override that builds the repository's own `Dockerfile` instead, while keeping
the upstream compose file untouched for easier future merges.

From `deploy/`:

```bash
cp .env.example .env
mkdir -p data postgres_data redis_data

docker compose \
  -f docker-compose.local.yml \
  -f docker-compose.fork.yml \
  up -d --build
```

Check it:

```bash
curl -fsS http://127.0.0.1:8080/health
```

Then open `http://127.0.0.1:8080`, configure an upstream account/group, and
create a Sub2API API key for Claude Code.

## 2. Configure the Claude Code integration

```bash
cp examples/claude-code/.env.example examples/claude-code/.env
```

Edit `.env`:

```dotenv
SUB2API_BASE_URL=http://127.0.0.1:8080
SUB2API_API_KEY=sk-your-sub2api-key
SUB2API_MODEL=your-enabled-model
```

`SUB2API_MODEL` is required by the smoke test. It is optional for the launcher;
leave it blank if you want Claude Code's normal model selection to be used.

## 3. Run a real gateway smoke test

```bash
bash examples/claude-code/smoke-test.sh
```

The test checks both:

1. `GET /health`
2. authenticated `POST /v1/messages`

A successful model call should contain `SUB2API_OK`.

## 4. Launch Claude Code through Sub2API

```bash
bash examples/claude-code/claude-sub2api.sh
```

All normal Claude Code arguments are passed through:

```bash
bash examples/claude-code/claude-sub2api.sh -p 'Reply with SUB2API_CLAUDE_OK'
```

The launcher exports:

```text
ANTHROPIC_BASE_URL=<SUB2API_BASE_URL>
ANTHROPIC_AUTH_TOKEN=<SUB2API_API_KEY>
```

It also unsets `ANTHROPIC_API_KEY` so a stale official Anthropic key cannot
accidentally win over the gateway token.

## 5. Recommended pattern for many projects

Use one Sub2API key per project instead of sharing one key everywhere. That gives
you per-project usage, limits, revocation, and easier runaway-agent diagnosis.

Example:

```text
~/.config/sub2api/
├── claude-code.env
├── myth-engine.env
├── corpus-miner.env
├── novel-analysis.env
└── automation-agent.env
```

Example project env file:

```dotenv
SUB2API_BASE_URL=http://127.0.0.1:8080
SUB2API_API_KEY=sk-project-specific-key
SUB2API_MODEL=
```

Launch Claude Code for a specific project:

```bash
cd /path/to/myth-engine
bash /path/to/sub2api/examples/claude-code/claude-sub2api.sh \
  --env ~/.config/sub2api/myth-engine.env
```

Or point the launcher at an env file without changing the command:

```bash
export SUB2API_CLAUDE_ENV_FILE="$HOME/.config/sub2api/myth-engine.env"
bash /path/to/sub2api/examples/claude-code/claude-sub2api.sh
```

## 6. Existing Python projects

For Anthropic-compatible code, centralize the gateway in environment variables:

```python
import os
from anthropic import Anthropic

client = Anthropic(
    api_key=os.environ["AI_API_KEY"],
    base_url=os.environ.get("AI_BASE_URL", "http://127.0.0.1:8080"),
)

message = client.messages.create(
    model=os.environ["AI_MODEL"],
    max_tokens=256,
    messages=[{"role": "user", "content": "Reply with PROJECT_OK"}],
)

print(message.content[0].text)
```

Project env:

```dotenv
AI_BASE_URL=http://127.0.0.1:8080
AI_API_KEY=sk-project-specific-key
AI_MODEL=your-enabled-model
```

## 7. Existing Node/TypeScript projects

```ts
import Anthropic from "@anthropic-ai/sdk";

export const ai = new Anthropic({
  apiKey: process.env.AI_API_KEY!,
  baseURL: process.env.AI_BASE_URL ?? "http://127.0.0.1:8080",
});
```

The important rule is that downstream projects own only a Sub2API key. Provider
credentials remain inside Sub2API.

## 8. Dockerized projects

A container calling Sub2API on a Mac/Windows host can normally use:

```dotenv
AI_BASE_URL=http://host.docker.internal:8080
```

When the app and Sub2API share the same Compose network, use the service name:

```dotenv
AI_BASE_URL=http://sub2api:8080
```

## Security notes

- Never commit the real `.env` file or Sub2API API keys.
- Prefer a separate API key per project/agent.
- Give batch agents lower quotas/concurrency than interactive Claude Code.
- If Sub2API is exposed outside localhost, put it behind TLS and restrict access.
- Claude Code disables MCP tool search by default for non-Anthropic base URLs.
  Only set `ENABLE_TOOL_SEARCH=true` if the gateway/provider path actually
  forwards the relevant `tool_reference` blocks.
