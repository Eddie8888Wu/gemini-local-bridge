<div align="center">
  <img src="assets/logo.svg" width="96" height="96" alt="Gemini LocalBridge logo">
  <h1>Gemini LocalBridge</h1>
  <p>让 Gemini 网页端串连你的本地电脑 —— 安全默认，最小权限。</p>
</div>

Gemini LocalBridge 在你的电脑上运行一个本地 MCP 服务，经你自己的 HTTPS 隧道
（Tailscale Funnel / Cloudflare Tunnel / ngrok）接入 Gemini 网页端的
「关联应用（Custom apps）」。连上之后，网页里的 Gemini 可以读写你**指定目录**内的
文件、查看代码结构、使用 Git，帮你完成真实的本地开发工作；
其他支持远程 MCP / OpenAPI 的云端 AI 也可以接入同一服务。

> 本项目是 [Gemini Local Master Hub](https://github.com/441777523/gemini-local-master-hub)
> 的 fork（二创），基于其 v2.11.5。感谢原作者 441777523 及贡献者。
> 核心引擎、工具实现与安全机制来自上游；本 fork 的改动见 [NOTICE.md](NOTICE.md)。

## 与原版的区别：安全默认

原版功能完整，但默认配置是全开的：最高权限档、整个 home 目录可读写、
53 个工具全部启用。本 fork 把默认值改成最小权限，**先收紧、再按需放开**：

| 项目 | 原版默认 | LocalBridge 默认 |
| --- | --- | --- |
| 权限档 `securityProfile` | `power`（任意终端命令） | `standard`（可改文件，禁终端/派活） |
| 目录白名单 `allowedRoots` | 整个 home 目录 | 空 —— 不暴露任何目录，需手动指定 |
| 工具组 `enabledToolGroups` | 9 组 53 个全开 | 只开 `core` + `git` |
| 更新检查 `disableUpdateCheck` | 开（每 2 小时外联） | 关 |
| 防休眠 `preventSleep` | 开 | 关 |
| `/health` 接口 | 未鉴权返回详细配置 | 未鉴权只返回 `{"ok":true}`，详细状态需 Bearer token |

其余能力与上游一致：敏感路径拦截、符号链接逃逸防护、Secret Shield 密钥打码、
OAuth 2.1 + 一次性 PIN、本地管理控制台、改码检查点回滚等。

## 功能概览

- **文件与代码**：批量读文件、搜索、看代码结构、编辑并自动留检查点，可整批回滚。
- **Git**：状态、差异、提交等常用操作。
- **可选工具组**（默认关闭，按需在控制台开启）：持久终端、浏览器 DevTools、
  桌面控制、派活给本机其他 AI CLI、多客户端独立入口与权限中心。
- **接入方式**：Gemini 网页/桌面/手机端（Custom apps）、其他远程 MCP 客户端、
  OpenAPI 3.1 接口、本地 stdio 模式（Claude Code / Cursor / VS Code 等）。
- **平台**：Windows / macOS / Linux，Node.js 20+。桌面控制在 macOS 上能力有限，
  以文件与 Git 工作流为主。

## 最小权限安装

前置：Node.js 20+；公网隧道三选一（推荐 Tailscale，免费固定 HTTPS 地址）。

```bash
git clone https://github.com/Eddie8888Wu/gemini-local-bridge.git
cd gemini-local-bridge
bash scripts/setup.sh        # macOS / Linux；Windows 用 scripts/setup.ps1
```

安装脚本只做三件事：装依赖、生成带随机密钥的 `hub/config.json`（权限 0600）、
探测本机装了哪些 AI CLI（不自动启用）。**生成的新配置默认不暴露任何目录。**

然后按顺序来，顺序不要反：

1. **先指定目录**：编辑 `hub/config.json`，把 `allowedRoots` 改成你要开放的
   项目目录（建议先用一个测试文件夹验证），`defaultWorkspaceDir` / `defaultCwd`
   同步改。也可以启动后在本地控制台（`http://127.0.0.1:28791`）里选。
2. **先本地启动确认**：`node hub/run-all.mjs --local --open-ui`，在控制台确认
   权限档是 `standard`、工具组只有 core + git。
3. **再开隧道**：`node hub/run-all.mjs --tailscale --open-ui`
   （Cloudflare 临时隧道用 `--quick`、自有域名用 `--named`，ngrok 用 `--ngrok`）。
4. **接入 Gemini**：网页版 Gemini → 设置 → 关联应用 → 添加自定义应用，
   粘贴 `hub/current-public-url.txt` 里的完整链接。链接含密钥，当密码保管，
   不要截图外发；怀疑泄露就在控制台一键换锁。
5. **验证**：让 Gemini 在测试目录里建一个小文件、改一处内容，确认无误后
   再把 `allowedRoots` 扩到正式工程目录。

## 权限三档

在 `hub/config.json` 的 `securityProfile` 或控制台中切换：

- **`readonly`**：只能读。适合先让 AI 看代码、出方案。
- **`standard`**（默认）：能读写白名单目录内的文件、能用 Git；
  禁止终端命令、脚本执行与派活。日常编码推荐这一档，测试由你自己跑，
  或临时切档再跑。
- **`power`**：任意终端命令，等于完整电脑控制权。注意：终端命令不受
  `allowedRoots` 约束。只在你盯着的时候临时开启，用完切回 `standard`。

不用时停掉服务，隧道随之关闭。

## 安全说明

- 本项目供**个人单机自用**。不要改造成多人共享账号池或对外公开代理。
- 连接链接（SecretPath）本身就是凭证，泄露等于交出对应权限档的全部能力。
- 已有旧配置的用户升级时，默认值不会覆盖你的现有 `config.json`；
  建议对照上表手动收紧一次。
- 发现安全问题请看 [SECURITY.md](SECURITY.md)。

## 许可

[AGPL-3.0](LICENSE)。**允许商用**，但分发修改版、或把修改版作为网络服务
对外提供时，必须以 AGPL-3.0 开源全部对应源码，并保留版权与许可声明。
闭源商用需另行取得原作者的商业授权。

## 致谢

- 上游项目：[441777523/gemini-local-master-hub](https://github.com/441777523/gemini-local-master-hub)，
  核心功能与安全机制均来自上游，本 fork 仅做品牌与安全默认值调整（见 [NOTICE.md](NOTICE.md)）。
- 上游更新日志见 [CHANGELOG.md](CHANGELOG.md)。
