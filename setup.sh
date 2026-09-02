#!/usr/bin/env bash
# One-command setup for proxy-llms.
# Downloads the gateway, builds local config and auth from your existing Codex
# and Claude logins, starts the gateway, and routes the t3 Codex tab through it.
# Idempotent: safe to run again. Reads secrets from your machine, writes none
# into this repo. See README.md.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOME_DIR="$HOME/.cli-proxy-api"
KEY="sk-local-7asan"
say() { echo "setup: $*"; }

# ***** 1. gateway binary *****
mkdir -p "$REPO/bin"
if [ ! -x "$REPO/bin/cli-proxy-api" ]; then
  case "$(uname -m)" in
    x86_64) arch=amd64 ;;
    aarch64|arm64) arch=aarch64 ;;
    *) echo "setup: unsupported arch $(uname -m)" >&2; exit 1 ;;
  esac
  say "downloading gateway (linux_$arch)"
  url="$(curl -fsSL https://api.github.com/repos/router-for-me/CLIProxyAPI/releases/latest \
    | grep browser_download_url | grep "linux_${arch}.tar.gz\"" | grep -v no-plugin | head -1 | cut -d'"' -f4)"
  [ -n "$url" ] || { echo "setup: could not find a release asset" >&2; exit 1; }
  tmp="$(mktemp -d)"
  curl -fsSL "$url" -o "$tmp/cpa.tar.gz"
  tar -xzf "$tmp/cpa.tar.gz" -C "$tmp"
  src="$(find "$tmp" -type f -name 'cli-proxy-api' | head -1)"
  cp "$src" "$REPO/bin/cli-proxy-api"
  chmod +x "$REPO/bin/cli-proxy-api"
  rm -rf "$tmp"
fi
say "gateway: $("$REPO/bin/cli-proxy-api" --version 2>/dev/null | head -1)"

# ***** 2. runtime dirs and config *****
mkdir -p "$HOME_DIR/providers.d"
[ -f "$HOME_DIR/config.base.yaml" ] || cp "$REPO/config/config.base.yaml" "$HOME_DIR/config.base.yaml"

# ***** 3. auth from existing Codex and Claude logins *****
python3 - "$HOME_DIR" <<'PY'
import json, base64, time, os, sys
home = sys.argv[1]
def rfc(ts): return time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(ts))
def jwt_exp(tok):
  try:
    p = tok.split('.')[1]; p += '=' * (-len(p) % 4)
    return json.loads(base64.urlsafe_b64decode(p)).get('exp', time.time() + 3600)
  except Exception:
    return time.time() + 3600
now = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())

codex_src = os.path.expanduser('~/.codex/auth.json')
if os.path.exists(codex_src):
  c = json.load(open(codex_src)); tk = c.get('tokens', {})
  if tk.get('refresh_token'):
    json.dump({
      'id_token': tk.get('id_token', ''), 'access_token': tk.get('access_token', ''),
      'refresh_token': tk['refresh_token'], 'account_id': tk.get('account_id', ''),
      'last_refresh': c.get('last_refresh') or now, 'email': '', 'type': 'codex',
      'expired': rfc(jwt_exp(tk.get('access_token', ''))),
    }, open(os.path.join(home, 'codex-ops.json'), 'w'))
    print('setup: wrote codex auth')
else:
  print('setup: no ~/.codex/auth.json, skip GPT backend (run: proxy-llms/bin/cli-proxy-api -codex-login)')

claude_src = os.path.expanduser('~/.claude/.credentials.json')
if os.path.exists(claude_src):
  cc = json.load(open(claude_src)).get('claudeAiOauth', {})
  if cc.get('refreshToken'):
    json.dump({
      'access_token': cc.get('accessToken', ''), 'refresh_token': cc['refreshToken'],
      'last_refresh': now, 'email': '', 'type': 'claude',
      'expired': rfc(cc.get('expiresAt', time.time() * 1000) / 1000),
    }, open(os.path.join(home, 'claude-ops.json'), 'w'))
    print('setup: wrote claude auth')
else:
  print('setup: no ~/.claude/.credentials.json, skip Claude backend (run: proxy-llms/bin/cli-proxy-api -claude-login)')
PY
chmod 600 "$HOME_DIR"/*.json 2>/dev/null || true

# ***** 4. install the skill *****
mkdir -p "$HOME/.claude/skills"
rm -rf "$HOME/.claude/skills/proxy-models"
ln -s "$REPO/skill/proxy-models" "$HOME/.claude/skills/proxy-models"

# ***** 5. PATH and key *****
grep -q 'proxy-llms/bin' "$HOME/.bashrc" 2>/dev/null || echo 'export PATH="$HOME/proxy-llms/bin:$PATH"' >> "$HOME/.bashrc"
grep -q 'CLIPROXY_API_KEY' "$HOME/.bashrc" 2>/dev/null || echo "export CLIPROXY_API_KEY=\"$KEY\"" >> "$HOME/.bashrc"
export CLIPROXY_API_KEY="$KEY"

# ***** 6. start and plug the Codex tab *****
"$REPO/bin/proxyctl" start
"$REPO/bin/proxyctl" codex-plug

cat <<DONE

setup: done.
  proxyctl status              # check state
  proxyctl models              # what the gateway serves
  proxyctl add-openai ...      # add GLM, Kimi K3, DeepSeek, ... (see MODELS.md)
  ~/proxy-llms/bin/t3-plugged  # launch t3 with both tabs on the gateway
Open a new shell so PATH picks up proxyctl, or run: export PATH="\$HOME/proxy-llms/bin:\$PATH"
DONE
