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

**当前版本 0.2.0（第 2 版）**：一键安装 + 开机自启 + agent 代装，
Mac / Windows 双版。完整分步教程见 **[USAGE.md](USAGE.md)**：
方法一临时地址零配置（不用装额外软件），方法二固定地址
（装 Tailscale 一次设置永久不变），照着走即可。

## 最简单装法（推荐）

**让你的 agent 装**：把这句话发给你的 AI agent（Muse、Codex 等
能操作你电脑的 agent 都行），它会自己装好，你只需最后在 Gemini 里
粘贴一次关联地址：

> 帮我安装 Gemini LocalBridge：https://github.com/Eddie8888Wu/gemini-local-bridge
> 按仓库根目录 SKILL.md 的流程装，装好把关联地址和步骤发我。

**自己一条命令装**（需 Node.js 20+）：

macOS / Linux：

```bash
git clone https://github.com/Eddie8888Wu/gemini-local-bridge.git ~/gemini-local-bridge && cd ~/gemini-local-bridge && bash scripts/install.sh --yes
```

Windows（PowerShell）：

```powershell
git clone https://github.com/Eddie8888Wu/gemini-local-bridge.git $env:USERPROFILE\gemini-local-bridge; cd $env:USERPROFILE\gemini-local-bridge; powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -Yes
```

非交互全自动：下载隧道工具、装依赖、安全默认配置、建示例目录
`~/localbridge-test` 并授权、装开机自启、启动服务，最后打印关联
地址文件路径和 Gemini 关联步骤。默认 Cloudflare 临时隧道，
**不用装任何额外软件、不用注册**。之后开机打开 Gemini 就能用，
不用开终端。

**下载包装**：到仓库 [Releases](https://github.com/Eddie8888Wu/gemini-local-bridge/releases)
下载最新版压缩包，解压后在目录里运行
`bash scripts/install.sh --yes`（Mac/Linux）或
`powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -Yes`（Windows），
不带 `--yes` / `-Yes` 则交互式选目录。

装好后唯一要你亲手做的一步：在 Gemini 网页端
「更多」→「自定义」→「关联应用」→「＋自定义」，粘贴
`hub/current-public-url.txt` 里的完整地址（带密钥，当密码保管）。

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

## 一键安装（macOS / Linux / Windows）

前置只有 Node.js 20+（没有的话脚本会告诉你怎么装）。

```bash
git clone https://github.com/Eddie8888Wu/gemini-local-bridge.git
cd gemini-local-bridge
bash scripts/install.sh
```

一键安装自动完成：检查 Node、下载 cloudflared 隧道工具到仓库 `bin/`
（不需要 Homebrew）、装依赖、生成安全默认配置（`standard` 档、只开
core+git、默认不暴露任何目录）、询问你要开放的目录（可回车跳过，
之后在控制台选），最后打印启动与关联步骤。加 `--yes` 则全自动：
跳过询问、建示例目录 `~/localbridge-test` 并授权、装开机自启、
等服务起来后打印关联地址文件路径（见上「最简单装法」）。
Windows 对应 `scripts\install.ps1`（`-Yes` 非交互），
逻辑与 Mac 版对齐，示例目录为 `%USERPROFILE%\localbridge-test`。

然后：

1. **启动**：按脚本打印的命令启动（默认 `--quick` 临时隧道，零配置；
   `--yes` 已自动装好自启则不用手动启动）。
2. **接入 Gemini**（只需一次）：网页版 Gemini → 左侧栏「更多」→
   「自定义」→ 顶部「关联应用」→ 右上角「＋自定义」，粘贴
   `hub/current-public-url.txt` 里的**完整链接**（legacy 模式要用这条
   带密钥的地址，`/mcp` 地址连不上）。粘贴时别带上终端提示符
   （末尾的 `%` 不是地址的一部分）。链接含密钥，当密码保管，
   不要截图外发；怀疑泄露就在控制台一键换锁。
3. **验证**：让 Gemini 在测试目录里读一个文件、建一个小文件，
   确认无误后再把 `allowedRoots` 扩到正式工程目录。

## 开机自启：以后不用开终端

macOS / Linux：

```bash
bash scripts/autostart.sh install     # macOS launchd / Linux systemd user
bash scripts/autostart.sh status      # 看自启与服务状态
bash scripts/stop.sh                  # 停服务（自启保留，下次开机还会起）
bash scripts/autostart.sh uninstall   # 卸载自启并停服务
```

Windows（任务计划程序，登录触发）：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 install
powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 status
powershell -ExecutionPolicy Bypass -File scripts\stop.ps1
powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 uninstall
```

装好后服务在后台自动运行，**每次使用只需开机后打开 Gemini**，
不用再开终端手动启动。日志在 `hub/logs/`。自启默认走
Cloudflare 临时隧道（零配置）；只有检测到 Tailscale 已登录且
Funnel 已启用时才自动用固定地址，也可显式指定
`bash scripts/autostart.sh install --tailscale`。

## 固定地址（Tailscale，可选升级）

默认的 Cloudflare 临时隧道不用装任何额外软件、不用注册，
开箱就能用；代价是每次重启地址会变，Gemini 里要重新关联一次。
嫌麻烦再做这个可选升级：装 [Tailscale](https://tailscale.com/download)
（免费）并登录，运行 `tailscale funnel 28790`，若提示 Funnel
未启用，它会打印一条 `login.tailscale.com/f/funnel` 链接，
打开点「启用」（只需一次），然后
`bash scripts/autostart.sh install --tailscale`
（Windows：`powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 install -Tailscale`），
即可拿到永久
不变的 `*.ts.net` HTTPS 地址，Gemini 里重新关联一次，
以后永不变动。不升级也完全能用。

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
