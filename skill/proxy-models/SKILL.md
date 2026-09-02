---
name: proxy-models
description: Plug or unplug any model (GLM, Kimi K3, GPT, Claude, DeepSeek, OpenRouter, ...) into t3's Codex and Claude tabs through the local CLIProxyAPI gateway. Use when the user wants to run a non-OpenAI model in the Codex tab, a non-Anthropic model in the Claude tab, add or remove a model from either tab, or check what the gateway serves. Triggers: "run X in codex/claude", "add model", "plug/unplug model", "set me up with GLM/Kimi/K3".
---

# proxy-models

Route t3's two agent tabs through one local gateway so either tab can run any
model, and unplug cleanly when done. Full reference in `~/proxy-llms/README.md` and
`~/proxy-llms/MODELS.md`. The operator script is `~/proxy-llms/bin/proxyctl`.

## The one invariant

The gateway `cli-proxy-api` on `127.0.0.1:8317` is the only interface. Register
each model there once. Never edit t3's database or caches; they are rewritten by
t3's server and hand-edits break the model picker. Every change here is a config
file or an environment variable, so unplugging restores the exact original.

## Before anything

Confirm the gateway is up: `~/proxy-llms/bin/proxyctl status`. If stopped, `proxyctl
start`. GPT and Claude models are already served via OAuth; external providers
need a key.

## Plug a model into the Codex tab

The Codex tab lists whatever the `codex` CLI reports, so pointing Codex at the
gateway exposes the whole catalog.

1. If the model is external (GLM, Kimi K3, DeepSeek, OpenRouter), register it:
   `proxyctl add-openai NAME BASE_URL MODEL API_KEY`. Get the base URL from
   `~/proxy-llms/MODELS.md`. Ask the user for the API key; never guess it.
2. `proxyctl codex-plug`.
3. Make sure `CLIPROXY_API_KEY=sk-local-7asan` is in the t3 server's environment,
   then have the user start t3 (or use `~/proxy-llms/bin/t3-plugged`). New Codex
   threads list the model; pick it in the tab.

## Plug a model into the Claude tab

The Claude tab lists only `claude-*` slugs, so a non-Claude model has to borrow a
slot by alias.

1. Register the model with a `claude-*` alias:
   `proxyctl add-openai NAME BASE_URL MODEL API_KEY claude-fable-5` (pick any
   `claude-*` slug the tab shows). A native Claude model needs no registration.
2. Have the user launch `~/proxy-llms/bin/t3-plugged` instead of plain `t3`. That sets
   `ANTHROPIC_BASE_URL` and `ANTHROPIC_AUTH_TOKEN` so the spawned `claude` CLI
   hits the gateway.
3. In the Claude tab, pick the slot you aliased. It now runs the mapped model.

## Unplug

- Codex tab: `proxyctl codex-unplug` restores `~/.codex/config.toml`.
- Both tabs: start t3 the normal way (`t3`), not `t3-plugged`. No env, nothing to
  undo.
- Drop an external model from the catalog: `proxyctl remove NAME`.

## Verify, do not assume

After registering, run `proxyctl models <name>` to confirm the id is served.
Prove routing with a direct call before telling the user it works:

```
curl -s http://127.0.0.1:8317/v1/chat/completions \
  -H "Authorization: Bearer sk-local-7asan" -H "content-type: application/json" \
  -d '{"model":"MODEL_OR_ALIAS","max_tokens":15,"messages":[{"role":"user","content":"say OK"}]}'
```

## Honest boundaries

- The Codex-tab path is verified end to end: the `codex` CLI runs gateway models.
- The Claude-tab path relies on the `claude` CLI honoring `ANTHROPIC_BASE_URL`,
  which is verified for the standalone CLI. It needs t3 launched via `t3-plugged`.
  If t3 pins its own Anthropic credentials and ignores the env, fall back to
  native Claude models in that tab and keep non-Claude models in the Codex tab.
- Restarting the t3 server drops the user's live threads. Never restart it
  yourself; tell the user to relaunch.
