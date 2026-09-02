# proxy-llms

Run any model in [t3](https://t3.chat)'s Codex and Claude tabs. A GPT model in the Claude tab, GLM or Kimi K3 in the Codex tab, whatever you want, plugged and unplugged on demand.

One local gateway does the work. [CLIProxyAPI](https://github.com/router-for-me/CLIProxyAPI) listens on `127.0.0.1:8317` and speaks the OpenAI, Responses, and Anthropic wire formats at once, routing each request to a backend by model id. You register a model once, then run it from either tab. Nothing here touches t3's database, so unplugging leaves your setup exactly as it was.

## Setup

```
git clone https://github.com/0xhsn/proxy-llms ~/proxy-llms && ~/proxy-llms/setup.sh
```

That downloads the gateway, turns your existing Codex and Claude logins into gateway credentials, starts it, and routes the Codex tab through it. The script reads secrets from your machine and writes none into the repo. Run it again anytime; it is idempotent.

You need a ChatGPT login (`~/.codex/auth.json`) for GPT models and a Claude login (`~/.claude/.credentials.json`) for Claude models. Missing one just skips that backend.

## How a model reaches each tab

The two tabs find models differently, and that decides how you wire a new one.

The Codex tab lists whatever the `codex` CLI reports. Point Codex at the gateway with `proxyctl codex-plug` and the list becomes the gateway's whole catalog. Any registered model shows up and runs, GPT or GLM or Kimi K3.

The Claude tab is stricter. It lists only `claude-*` slugs from t3's manifest. The `claude` CLI honors `ANTHROPIC_BASE_URL`, so `t3-plugged` sends its traffic to the gateway. To run a non-Claude model here, register it under a `claude-*` alias so it fills a slot the tab already shows.

## Daily commands

```
proxyctl status                 # gateway and plug state
proxyctl models [filter]        # every model id the gateway serves
proxyctl codex-plug             # Codex tab -> gateway (codex-unplug to revert)
t3-plugged                      # launch t3 with both tabs on the gateway; plain `t3` to unplug
```

Add or drop an external model:

```
proxyctl add-openai glm https://open.bigmodel.cn/api/paas/v4 glm-5 "$GLM_KEY"
proxyctl add-openai glm https://open.bigmodel.cn/api/paas/v4 glm-5 "$GLM_KEY" claude-fable-5
proxyctl remove glm
```

The first line puts `glm-5` in the Codex tab. The second aliases it to a Claude slot so picking that slot in the Claude tab runs GLM. Base URLs for the common providers live in [MODELS.md](MODELS.md).

Standalone, outside t3:

```
claude-proxy gpt-5.6-sol        # Claude Code on a GPT model
claude-sol                      # same, preset to gpt-5.6-sol with 921k context
```

## What is already wired

GPT models (`gpt-5.6-sol`, ...) come from your ChatGPT token. Claude models (`claude-fable-5-1`, ...) come from your Claude token. Both refresh themselves every 15 minutes. External models you add bring their own API key.

## Layout

```
bin/proxyctl        operate the gateway and manage models
bin/t3-plugged      launch t3 with both tabs routed through the gateway
bin/claude-proxy    run the standalone claude CLI on any served model
setup.sh            one-command install
config/             the static gateway config template
skill/proxy-models  a Claude Code skill to plug models on demand
```

Runtime state lives in `~/.cli-proxy-api`, outside the repo: your credentials, the assembled config, and one file per external model in `providers.d`.

## Two things worth knowing

Anthropic rejects the gateway's default Claude Code identity for Fable 5.1. The config sets `claude-header-defaults.user-agent: claude-cli/2.1.255` to fix it. Leave that in place or Fable requests fail with a version error.

The gateway runs as a plain background process, not a service. After a reboot, run `proxyctl start`.

The api key (`sk-local-7asan`) and management key only guard `127.0.0.1`, and remote access is off. Change them in `config/config.base.yaml` before exposing the port.
