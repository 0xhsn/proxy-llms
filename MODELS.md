# Models

What the gateway serves today, and how to add more.

## Wired via OAuth (no key needed)

| Model id | Backend | Runs from |
| --- | --- | --- |
| gpt-5.6-sol, gpt-5.6-terra, gpt-5.6-luna, gpt-5.5, ... | ChatGPT Pro | Codex tab, Claude tab (via claude-proxy) |
| claude-fable-5-1, claude-opus-5, claude-sonnet-5, ... | Claude Max | Claude tab, Codex tab |

Run `proxyctl models` for the live list.

## Adding an external model

Each provider needs a base URL, a model name, and an API key. Register it with
`proxyctl add-openai NAME URL MODEL KEY [ALIAS]`. Add `[ALIAS]` as a `claude-*`
slug to make it selectable in the Claude tab.

Base URLs for the common ones:

| Provider | Base URL | Example model |
| --- | --- | --- |
| Zhipu GLM | https://open.bigmodel.cn/api/paas/v4 | glm-5 |
| Moonshot Kimi K3 | https://api.moonshot.ai/v1 | kimi-k3 |
| DeepSeek | https://api.deepseek.com/v1 | deepseek-chat |
| OpenRouter | https://openrouter.ai/api/v1 | any `vendor/model` slug |

Example, GLM in both tabs:

```
proxyctl add-openai glm https://open.bigmodel.cn/api/paas/v4 glm-5 "$GLM_KEY"
proxyctl add-openai glm-claude https://open.bigmodel.cn/api/paas/v4 glm-5 "$GLM_KEY" claude-fable-5
```

The first line makes `glm-5` appear in the Codex tab. The second aliases the same
model to the `claude-fable-5` slot so picking that slot in the Claude tab runs GLM.

Kimi also has a first-class OAuth path if you have a Kimi Code subscription:
`~/proxy-llms/bin/cli-proxy-api -kimi-login`. That avoids needing an API key.

## Notes

- The alias is the id clients pick. Repeating one alias across several `name`
  entries builds a fallback pool behind that alias.
- Removing a provider file and reloading drops its models from the catalog at
  once. In-flight threads on that model then fail; pick another model.
