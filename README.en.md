# Claude Code / Cursor setup guide for KeyRoute

[简体中文](README.md) · Website: [keyroute.io](https://keyroute.io)

This repository explains how to point **Claude Code**, **Cursor (renamed Grok Build on 2026-11-30)** and the **OpenAI SDKs** at the KeyRoute API, and ships a one-command script that writes the Claude Code configuration for you.

> KeyRoute is an independent third-party API gateway. It is not affiliated with, endorsed by, or partnered with Anthropic, Cursor (Grok Build) or OpenAI. Product names are used only to describe compatible clients.

## Endpoints

| Client | Base URL | Auth |
| --- | --- | --- |
| Claude Code | `https://api.keyroute.io` (**no** `/v1`) | `ANTHROPIC_AUTH_TOKEN=sk-...` |
| Cursor / OpenAI SDK / curl | `https://api.keyroute.io/v1` | `Authorization: Bearer sk-...` |

Why: Claude Code appends `/v1/messages` to the base URL itself, while OpenAI-compatible clients expect a base URL that already ends in `/v1`.

## Before you start

1. Open the console at [api.keyroute.io](https://api.keyroute.io), sign up and create an API key (starts with `sk-`).
2. KeyRoute is prepaid pay-as-you-go with no monthly fee; your account needs balance. To top up, send USDT-TRC20 and send the transaction hash (TxID) to Telegram [@KeyRouteSupportBot](https://t.me/KeyRouteSupportBot). After verification a redemption code is issued automatically; redeem it in the console under Wallet → Redemption code. Community group: [t.me/keyroute_io](https://t.me/keyroute_io).
3. KeyRoute connects only to official commercial API upstreams.

## Claude Code: 1-minute setup

### Option 1: setup script (recommended, persistent)

**Download the script and read it before running it.** Avoid piping `curl` straight into `bash`.

macOS / Linux:

```bash
curl -fsSLO https://raw.githubusercontent.com/KeyRoute-io/claude-code-cursor-api-guide/main/setup.sh
less setup.sh        # inspect the script
bash setup.sh        # the key prompt does not echo
```

Windows PowerShell:

```powershell
Invoke-WebRequest https://raw.githubusercontent.com/KeyRoute-io/claude-code-cursor-api-guide/main/setup.ps1 -OutFile setup.ps1
notepad setup.ps1    # inspect the script
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

What the script does:

- Writes `ANTHROPIC_BASE_URL` and `ANTHROPIC_AUTH_TOKEN` into the `env` block of `~/.claude/settings.json` (`%USERPROFILE%\.claude\settings.json` on Windows) and **leaves every other setting untouched**.
- Backs up an existing `settings.json` to `settings.json.keyroute-backup-<timestamp>` first.
- Restricts file permissions to your user (`600` on macOS/Linux; a current-user-only ACL on Windows).
- Needs no sudo / administrator rights and does not edit shell profiles.
- Optionally sends one request to `https://api.keyroute.io/v1/models` to check the key. The key is not sent anywhere else.

Other commands:

```bash
bash setup.sh --status      # show current config (key masked)
bash setup.sh --check       # check a key only, change nothing
bash setup.sh --uninstall   # undo: remove what the script set and restore previous values
```

On Windows the switches are `-Status`, `-Check` and `-Uninstall`.

> `setup.sh` needs Python 3.6+ to merge JSON safely. macOS and most Linux distributions ship it.
>
> `setup.ps1` was tested with PowerShell 7.4 on Linux. It has **not been tested on Windows / Windows PowerShell 5.1**. If it fails on Windows, use the manual setup below.

### Option 2: manual setup

Current terminal session only:

```bash
# macOS / Linux
export ANTHROPIC_BASE_URL="https://api.keyroute.io"
export ANTHROPIC_AUTH_TOKEN="sk-your-key"
claude
```

```powershell
# Windows PowerShell
$env:ANTHROPIC_BASE_URL = "https://api.keyroute.io"
$env:ANTHROPIC_AUTH_TOKEN = "sk-your-key"
claude
```

Persistent: edit `~/.claude/settings.json` (`%USERPROFILE%\.claude\settings.json` on Windows) and add `env`:

```json
{
  "env": {
    "ANTHROPIC_BASE_URL": "https://api.keyroute.io",
    "ANTHROPIC_AUTH_TOKEN": "sk-your-key"
  }
}
```

If the file already has other fields, add or merge only the `env` part instead of replacing the file. **Do not** put the key in a project's `.claude/settings.json`; that file gets committed.

VS Code extension: add this to your user settings JSON:

```json
{
  "claudeCode.environmentVariables": [
    { "name": "ANTHROPIC_BASE_URL", "value": "https://api.keyroute.io" },
    { "name": "ANTHROPIC_AUTH_TOKEN", "value": "sk-your-key" }
  ]
}
```

### Verify

Start `claude` and run `/status`:

- the `Anthropic base URL` line should show `https://api.keyroute.io`;
- the credential source should name `ANTHROPIC_AUTH_TOKEN`, not a claude.ai login.

Then send any message. A normal reply means the setup works.

## Model names

Model names must match the names listed on KeyRoute **exactly**. List the models available to your key:

```bash
curl -s https://api.keyroute.io/v1/models \
  -H "Authorization: Bearer sk-your-key"
```

`data[].id` in the response is the model name to use. If the key has a model allowlist, only allowlisted models are returned.

Examples of model names configured on KeyRoute as of 2026-12-22:

| Provider | Model names |
| --- | --- |
| Anthropic | `claude-sonnet-4-6`, `claude-sonnet-4-5-20250929`, `claude-opus-4-6`, `claude-haiku-4-5-20251001` |
| OpenAI | `gpt-4.1`, `gpt-4o`, `gpt-5`, `gpt-5.2` |
| Google | `gemini-3.1-pro-preview`, `gemini-3.8-flash` |
| DeepSeek | `deepseek-chat`, `deepseek-v3.2`, `deepseek-r1-0528` |
| xAI | `grok-4.5`, `grok-4.7` |

Short names such as `claude-sonnet-4` and `claude-opus-4` are **not** in the current list. The catalog changes; `/v1/models` is authoritative.

Switching models in Claude Code: run `/model` in a session, start with `claude --model claude-sonnet-4-6`, or set `ANTHROPIC_MODEL`.

## Verify with curl

```bash
# 1. List models: HTTP 200 with a model list means the key is valid
curl -sS -w '\nHTTP %{http_code}\n' https://api.keyroute.io/v1/models \
  -H "Authorization: Bearer sk-your-key"

# 2. Native Anthropic endpoint (used by Claude Code)
curl -sS -w '\nHTTP %{http_code}\n' -X POST https://api.keyroute.io/v1/messages \
  -H "Authorization: Bearer sk-your-key" \
  -H "anthropic-version: 2023-06-01" \
  -H "content-type: application/json" \
  -d '{"model": "claude-sonnet-4-6", "max_tokens": 16, "messages": [{"role": "user", "content": "hi"}]}'

# 3. OpenAI-compatible endpoint (used by Cursor / OpenAI SDKs)
curl -sS -w '\nHTTP %{http_code}\n' https://api.keyroute.io/v1/chat/completions \
  -H "Authorization: Bearer sk-your-key" \
  -H "Content-Type: application/json" \
  -d '{"model": "gpt-4.1", "messages": [{"role": "user", "content": "hi"}]}'
```

Windows PowerShell:

```powershell
Invoke-RestMethod -Uri "https://api.keyroute.io/v1/models" -Headers @{ Authorization = "Bearer sk-your-key" }
```

If step 2 or 3 says the model does not exist but the key was authenticated, only the model name is wrong; use a name from `/v1/models`.

## Cursor (Grok Build)

Cursor was renamed Grok Build on 2026-11-30; newer builds call the settings screen “Grok Build Settings”.

1. Open **Settings → Models** (Cursor Settings → Models in older builds).
2. In the API Keys section, enable **OpenAI API Key** and paste `sk-your-key`.
3. Enable **Override OpenAI Base URL** and enter `https://api.keyroute.io/v1`.
4. Click **Verify** if the button is shown.
5. For models whose names are not OpenAI model names (for example `claude-sonnet-4-6`), add the name with **Add Custom Model**, then select it in the chat model picker. Cursor does not read the model list from your endpoint.

Known limits (from the official docs and community reports; check your installed version):

- Official docs: custom API keys **only work with chat models**. Tab completion keeps using Cursor's built-in models.
- Official docs: with your own key, requests still pass through Cursor's servers.
- Community reports: Cursor chooses the route by model name, and names starting with `claude-` or `gemini-`, or names identical to Cursor's built-in models, may bypass your custom Base URL. If that happens, confirm with curl that KeyRoute serves the model, check which model name is actually selected in Cursor, and look at the usage log in the KeyRoute console to see whether the request arrived.
- The scripts in this repository do **not** change Cursor settings; configure Cursor manually as above.

## OpenAI SDKs

Python (`pip install openai`), see [examples/python_openai.py](examples/python_openai.py):

```python
import os
from openai import OpenAI

client = OpenAI(
    api_key=os.environ["KEYROUTE_API_KEY"],
    base_url="https://api.keyroute.io/v1",
)

resp = client.chat.completions.create(
    model="gpt-4.1",
    messages=[{"role": "user", "content": "Hello!"}],
)
print(resp.choices[0].message.content)
```

Node.js (`npm install openai`), see [examples/node_openai.mjs](examples/node_openai.mjs):

```js
import OpenAI from "openai";

const client = new OpenAI({
  apiKey: process.env.KEYROUTE_API_KEY,
  baseURL: "https://api.keyroute.io/v1",
});

const resp = await client.chat.completions.create({
  model: "gpt-4.1",
  messages: [{ role: "user", content: "Hello!" }],
});
console.log(resp.choices[0].message.content);
```

With the Anthropic Python SDK, set `base_url` to `https://api.keyroute.io` (no `/v1`). See [examples/python_anthropic.py](examples/python_anthropic.py).

## Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| `401` with `Invalid token` | Wrong or incomplete key, deleted key, or the key is in a variable the client does not read | Copy the full key again and run curl step 1 above. Claude Code should use `ANTHROPIC_AUTH_TOKEN` (Bearer) |
| `404` with `Invalid URL (POST /v1/v1/messages)` | `ANTHROPIC_BASE_URL` ends with `/v1` | Use `https://api.keyroute.io` |
| HTTP 200 but the body is a web page; Claude Code reports an empty or malformed response | Wrong path (missing `/v1`) or the website domain `keyroute.io` | OpenAI-compatible clients: `https://api.keyroute.io/v1`. Claude Code: `https://api.keyroute.io` |
| Model not found / no available channel | Typo, a short alias, or the key's model allowlist excludes it | Check `/v1/models` and copy the name exactly |
| Insufficient quota / balance | Account balance used up, or the key's own quota limit reached | Check balance and key limits in the console; top up or raise the limit |
| Changed config but nothing changed | An old terminal still has old environment variables; editors started from the Dock / Start menu do not see shell exports | Open a new terminal; prefer the `env` block in `settings.json`; check the actual URL with `/status` |
| Auth-conflict warning at startup, or usage still billed to a claude.ai login | `ANTHROPIC_API_KEY`, an old `ANTHROPIC_AUTH_TOKEN`, or a saved login is also present | Follow the warning; run `/status` to see the active credential; `/logout` clears a saved login if needed. `ANTHROPIC_AUTH_TOKEN` replaces a saved login directly |
| Connection errors / timeouts | Local network, proxy or firewall cannot reach `api.keyroute.io` | Test with curl on the same network |

## Key security

- Never commit keys to Git, screenshot them, or post them in public groups.
- Create separate keys per device or team member, with quota limits, expiry and model allowlists, so a leaked key can be deleted on its own.
- `~/.claude/settings.json` stores the key in plain text. Do not share your home directory or backups (the backup files created by the script contain your previous config).
- If you suspect a leak, delete the key in the console, create a new one and rerun the setup script.

## Undo

- Configured with the script: run `bash setup.sh --uninstall` (Windows: `.\setup.ps1 -Uninstall`). Only the two variables the script wrote are removed; values that existed before setup are restored; if `settings.json` did not exist before, it is deleted. The original backup file is kept and can be deleted manually.
- Configured manually: remove `ANTHROPIC_BASE_URL` and `ANTHROPIC_AUTH_TOKEN` from `env` in `~/.claude/settings.json`, and remove any matching export lines from shell profiles (`~/.zshrc`, `~/.bashrc`) or the PowerShell `$PROFILE`.
- Cursor: turn off OpenAI API Key and Override OpenAI Base URL in Settings → Models.

## Teams using their own official key

If your team shares an official API key that you created yourselves with providers such as DeepSeek, Kimi, Qwen or Zhipu GLM, we are preparing a bring-your-own-key team gateway: one entry point, per-member usage stats, member limits and team cost split. It is **not open yet**; we are only collecting interest and take no payment. Details and sign-up: <https://keyroute.io/team>

## License

[MIT](LICENSE) © KeyRoute
