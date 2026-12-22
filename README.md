# Claude Code / Cursor 接入 KeyRoute 配置指南

[English](README.en.md) · 官网：[keyroute.io](https://keyroute.io)

本仓库说明如何把 **Claude Code**、**Cursor（2026-11-30 起更名为 Grok Build）** 以及 **OpenAI SDK** 指向 KeyRoute 的 API 地址，并提供一个一键写入 Claude Code 配置的脚本。

> KeyRoute 是独立的第三方 API 中转服务，与 Anthropic、Cursor（Grok Build）、OpenAI 没有任何隶属或合作关系。文中出现的产品名仅用于说明兼容的客户端。

## 接入地址

| 客户端 | 地址 | 鉴权 |
| --- | --- | --- |
| Claude Code | `https://api.keyroute.io`（**不要**加 `/v1`） | `ANTHROPIC_AUTH_TOKEN=sk-...` |
| Cursor / OpenAI SDK / curl | `https://api.keyroute.io/v1` | `Authorization: Bearer sk-...` |

原因：Claude Code 会自己在地址后面拼 `/v1/messages`；OpenAI 兼容客户端的 base URL 本身就包含 `/v1`。

## 准备工作

1. 打开控制台 [api.keyroute.io](https://api.keyroute.io)，注册并创建一个 API Key（以 `sk-` 开头）。
2. KeyRoute 按量预付、无月租，账户需要有余额才能调用。充值：通过 USDT-TRC20 转账，把交易哈希（TxID）发给 Telegram [@KeyRouteSupportBot](https://t.me/KeyRouteSupportBot)，核验后自动发放兑换码，在控制台「钱包 → 兑换码」兑换。使用交流群：[t.me/keyroute_io](https://t.me/keyroute_io)。
3. KeyRoute 只接入官方商业 API 上游。

## Claude Code：1 分钟接入

### 方法一：配置脚本（推荐，持久生效）

**先下载、看一遍脚本内容，再运行。** 不要直接 `curl | bash`。

macOS / Linux：

```bash
curl -fsSLO https://raw.githubusercontent.com/KeyRoute-io/claude-code-cursor-api-guide/main/setup.sh
less setup.sh        # 检查脚本
bash setup.sh        # 提示输入 Key 时不回显
```

Windows PowerShell：

```powershell
Invoke-WebRequest https://raw.githubusercontent.com/KeyRoute-io/claude-code-cursor-api-guide/main/setup.ps1 -OutFile setup.ps1
notepad setup.ps1    # 检查脚本
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

脚本做的事：

- 把 `ANTHROPIC_BASE_URL` 和 `ANTHROPIC_AUTH_TOKEN` 写进 `~/.claude/settings.json`（Windows 为 `%USERPROFILE%\.claude\settings.json`）的 `env` 块，**其他设置原样保留**。
- 如果原来已有 `settings.json`，先备份为 `settings.json.keyroute-backup-<时间>`。
- 文件权限设为仅本人可读写（macOS/Linux 为 `600`；Windows 为仅当前用户的 ACL）。
- 不需要 sudo / 管理员权限，不修改 shell 配置文件。
- 可选：向 `https://api.keyroute.io/v1/models` 发一次请求检查 Key 是否有效。除此之外 Key 不会被发送到任何地方。

其他用法：

```bash
bash setup.sh --status      # 查看当前配置（Key 打码显示）
bash setup.sh --check       # 只检查 Key，不改任何文件
bash setup.sh --uninstall   # 撤销：移除脚本写入的配置，恢复原来的值
```

Windows 对应参数为 `-Status`、`-Check`、`-Uninstall`。

> `setup.sh` 需要 Python 3.6+（用于安全地合并 JSON），macOS 和常见 Linux 发行版一般都已自带。
>
> `setup.ps1` 已在 Linux 上用 PowerShell 7.4 测试通过；**尚未在 Windows / Windows PowerShell 5.1 上实测**。如果在 Windows 上遇到问题，请按下面的方法二手动配置，或到交流群反馈。

### 方法二：手动配置

临时生效（只对当前终端有效）：

```bash
# macOS / Linux
export ANTHROPIC_BASE_URL="https://api.keyroute.io"
export ANTHROPIC_AUTH_TOKEN="sk-你的Key"
claude
```

```powershell
# Windows PowerShell
$env:ANTHROPIC_BASE_URL = "https://api.keyroute.io"
$env:ANTHROPIC_AUTH_TOKEN = "sk-你的Key"
claude
```

持久生效：编辑 `~/.claude/settings.json`（Windows：`%USERPROFILE%\.claude\settings.json`），加入 `env`：

```json
{
  "env": {
    "ANTHROPIC_BASE_URL": "https://api.keyroute.io",
    "ANTHROPIC_AUTH_TOKEN": "sk-你的Key"
  }
}
```

如果文件里已有其他字段，只添加或合并 `env` 部分，不要整文件覆盖。**不要**把 Key 写进项目目录里的 `.claude/settings.json`，这个文件会被提交到仓库。

VS Code 扩展：在用户设置 JSON 中加入：

```json
{
  "claudeCode.environmentVariables": [
    { "name": "ANTHROPIC_BASE_URL", "value": "https://api.keyroute.io" },
    { "name": "ANTHROPIC_AUTH_TOKEN", "value": "sk-你的Key" }
  ]
}
```

### 确认生效

启动 `claude`，输入 `/status`：

- `Anthropic base URL` 一行应显示 `https://api.keyroute.io`；
- 凭证来源应显示 `ANTHROPIC_AUTH_TOKEN`，而不是 claude.ai 登录。

然后随便发一条消息，能正常回复即接入成功。

## 模型名称

模型名必须和 KeyRoute 上架的名称**完全一致**。列出你的 Key 可用的模型：

```bash
curl -s https://api.keyroute.io/v1/models \
  -H "Authorization: Bearer sk-你的Key"
```

返回结果里 `data[].id` 就是可用的模型名。如果创建 Key 时设置了模型白名单，只会列出白名单内的模型。

截至 2026-12-22，KeyRoute 渠道中配置的部分模型名示例：

| 厂商 | 模型名 |
| --- | --- |
| Anthropic | `claude-sonnet-4-6`、`claude-sonnet-4-5-20250929`、`claude-opus-4-6`、`claude-haiku-4-5-20251001` |
| OpenAI | `gpt-4.1`、`gpt-4o`、`gpt-5`、`gpt-5.2` |
| Google | `gemini-3.1-pro-preview`、`gemini-3.8-flash` |
| DeepSeek | `deepseek-chat`、`deepseek-v3.2`、`deepseek-r1-0528` |
| xAI | `grok-4.5`、`grok-4.7` |

注意：`claude-sonnet-4`、`claude-opus-4` 这类简写**不在**当前列表中，请使用上表或 `/v1/models` 返回的完整名称。上架模型会变化，以 `/v1/models` 为准。

在 Claude Code 中切换模型：会话里输入 `/model`，或启动时 `claude --model claude-sonnet-4-6`，也可以设置环境变量 `ANTHROPIC_MODEL`。

## 用 curl 验证

先验证 Key 和地址是否可用（不消耗或极少消耗额度）：

```bash
# 1. 列出模型：返回 200 和模型列表说明 Key 有效
curl -sS -w '\nHTTP %{http_code}\n' https://api.keyroute.io/v1/models \
  -H "Authorization: Bearer sk-你的Key"

# 2. Anthropic 原生接口（Claude Code 使用的接口）
curl -sS -w '\nHTTP %{http_code}\n' -X POST https://api.keyroute.io/v1/messages \
  -H "Authorization: Bearer sk-你的Key" \
  -H "anthropic-version: 2023-06-01" \
  -H "content-type: application/json" \
  -d '{"model": "claude-sonnet-4-6", "max_tokens": 16, "messages": [{"role": "user", "content": "hi"}]}'

# 3. OpenAI 兼容接口（Cursor / OpenAI SDK 使用的接口）
curl -sS -w '\nHTTP %{http_code}\n' https://api.keyroute.io/v1/chat/completions \
  -H "Authorization: Bearer sk-你的Key" \
  -H "Content-Type: application/json" \
  -d '{"model": "gpt-4.1", "messages": [{"role": "user", "content": "hi"}]}'
```

Windows PowerShell 示例：

```powershell
Invoke-RestMethod -Uri "https://api.keyroute.io/v1/models" -Headers @{ Authorization = "Bearer sk-你的Key" }
```

如果第 2 或第 3 步提示模型不存在，但 Key 已经通过鉴权，说明只是模型名不对，换成 `/v1/models` 里的名称即可。

## Cursor（Grok Build）

Cursor 于 2026-11-30 更名为 Grok Build，新版界面中的设置入口叫 “Grok Build Settings”。配置步骤：

1. 打开 **Settings → Models**（旧版本为 Cursor Settings → Models）。
2. 在 API Keys 区域，打开 **OpenAI API Key**，填入 `sk-你的Key`。
3. 打开 **Override OpenAI Base URL**，填入 `https://api.keyroute.io/v1`。
4. 点击 **Verify**（如果有）。
5. 如需使用非 OpenAI 名称的模型（例如 `claude-sonnet-4-6`），用 **Add Custom Model** 手动添加模型名，再到聊天的模型选择器里选中它。Cursor 不会自动读取你的接口的模型列表。

已知限制（来自官方文档和社区反馈，具体以你安装的版本为准）：

- 官方文档说明：自定义 API Key **只对聊天模型生效**，Tab 补全继续使用 Cursor 自带的模型。
- 官方文档说明：使用自定义 Key 时，请求仍会经过 Cursor 的服务器处理。
- 社区反馈：Cursor 会根据模型名决定请求走哪里，名称以 `claude-` 或 `gemini-` 开头、或与 Cursor 内置模型同名的模型，可能不走你设置的 Base URL。遇到这种情况，先用 curl 确认 KeyRoute 能正常调用该模型，再检查 Cursor 里实际选中的模型名，并在 KeyRoute 控制台的用量日志里确认请求是否到达。
- 本仓库的脚本**不会**修改 Cursor 的设置，Cursor 需要按上面步骤手动配置。

## OpenAI SDK

Python（`pip install openai`），见 [examples/python_openai.py](examples/python_openai.py)：

```python
import os
from openai import OpenAI

client = OpenAI(
    api_key=os.environ["KEYROUTE_API_KEY"],
    base_url="https://api.keyroute.io/v1",
)

resp = client.chat.completions.create(
    model="gpt-4.1",
    messages=[{"role": "user", "content": "你好"}],
)
print(resp.choices[0].message.content)
```

Node.js（`npm install openai`），见 [examples/node_openai.mjs](examples/node_openai.mjs)：

```js
import OpenAI from "openai";

const client = new OpenAI({
  apiKey: process.env.KEYROUTE_API_KEY,
  baseURL: "https://api.keyroute.io/v1",
});

const resp = await client.chat.completions.create({
  model: "gpt-4.1",
  messages: [{ role: "user", content: "你好" }],
});
console.log(resp.choices[0].message.content);
```

用 Anthropic Python SDK 调用 Claude 原生接口时，`base_url` 填 `https://api.keyroute.io`（不加 `/v1`），见 [examples/python_anthropic.py](examples/python_anthropic.py)。

## 常见问题排查

| 现象 | 可能原因 | 处理 |
| --- | --- | --- |
| `401`，返回 `Invalid token` | Key 错误、复制不全、已被删除；或 Key 填在了客户端不读取的变量里 | 重新复制完整的 Key；用上面的 curl 第 1 步确认。Claude Code 请使用 `ANTHROPIC_AUTH_TOKEN`（Bearer 方式） |
| `404`，返回 `Invalid URL (POST /v1/v1/messages)` | Claude Code 的 `ANTHROPIC_BASE_URL` 末尾多写了 `/v1` | 改成 `https://api.keyroute.io` |
| 返回 HTTP 200 但内容是网页，Claude Code 提示响应为空或格式错误 | 地址写错（例如漏了 `/v1`，或用了官网域名 `keyroute.io`） | OpenAI 兼容客户端用 `https://api.keyroute.io/v1`；Claude Code 用 `https://api.keyroute.io` |
| 模型不存在 / model not found / 无可用渠道 | 模型名拼写不对、用了简写，或该 Key 的模型白名单不包含此模型 | 用 `/v1/models` 查看可用名称并原样填写 |
| 余额不足 / insufficient quota / 额度不足 | 账户余额用完，或该 Key 单独设置的额度上限已用完 | 在控制台查看余额和 Key 的额度设置，充值或调整上限 |
| 改了配置但没生效 | 旧终端仍保留旧的环境变量；从 Dock / 开始菜单启动的编辑器读不到终端里 export 的变量 | 新开一个终端；优先使用 `settings.json` 的 `env` 配置；在 `/status` 里确认实际使用的地址 |
| 启动时提示凭证冲突（auth conflict），或仍在使用 claude.ai 登录计费 | 同时存在 `ANTHROPIC_API_KEY`、旧的 `ANTHROPIC_AUTH_TOKEN` 或已保存的登录 | 按提示处理；运行 `/status` 查看当前凭证来源；必要时 `/logout` 清除已保存的登录。`ANTHROPIC_AUTH_TOKEN` 会直接替代已保存的登录 |
| 连接失败 / 超时 | 本地网络、代理或防火墙无法访问 `api.keyroute.io` | 先用 curl 测试同一网络能否访问 |

## Key 安全

- 不要把 Key 提交到 Git 仓库、截图或发到公开群里。
- 给不同设备或团队成员分别创建 Key，并设置额度上限、有效期和模型白名单，泄露时只需删除对应的 Key。
- `~/.claude/settings.json` 中保存的是明文 Key，注意不要共享你的用户目录或备份文件（脚本生成的备份文件同样含有原配置）。
- 怀疑泄露时，在控制台删除该 Key 并新建一个，然后重新运行配置脚本。

## 撤销配置

- 用脚本配置的：运行 `bash setup.sh --uninstall`（Windows：`.\setup.ps1 -Uninstall`）。脚本只移除自己写入的两个变量；如果这两个变量在配置前已有值，会恢复原值；配置前不存在 `settings.json` 的，会删除该文件。原始备份文件会保留，可手动删除。
- 手动配置的：从 `~/.claude/settings.json` 的 `env` 中删除 `ANTHROPIC_BASE_URL` 和 `ANTHROPIC_AUTH_TOKEN`，并删除 shell 配置文件（如 `~/.zshrc`、`~/.bashrc`）或 PowerShell `$PROFILE` 中对应的 export 行。
- Cursor：在 Settings → Models 中关闭 OpenAI API Key 和 Override OpenAI Base URL。

## 团队共用自己的官方 Key

如果你的团队共用的是自己在 DeepSeek、Kimi、通义千问、智谱等官方平台申请的 API Key，我们正在准备一个自带 Key 的团队网关：统一入口、按成员统计用量、成员限额和团队费用分摊。该服务**尚未开放**，目前只做意向登记，不收款。详情与登记：<https://keyroute.io/team>

## 许可证

[MIT](LICENSE) © KeyRoute
