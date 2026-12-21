# NOTICE

## 上游出处

Gemini LocalBridge 是以下开源项目的 fork（二创）：

- 项目：Gemini Local Master Hub
- 作者：441777523 及贡献者
- 地址：https://github.com/441777523/gemini-local-master-hub
- 基线版本：v2.11.5（commit `c7f13a1`）

核心引擎、53 个本地工具、安全机制（敏感路径拦截、符号链接逃逸防护、
Secret Shield、OAuth 2.1 + PIN、本地管理控制台等）均来自上游项目。
本 fork 不主张对上游代码的原创性，相关版权归原作者所有。

## 许可说明

本项目整体遵循 **GNU Affero General Public License v3.0（AGPL-3.0）**，
全文见 [LICENSE](LICENSE)。

- 允许个人使用、修改与商用；
- 分发本项目或其修改版时，必须以 AGPL-3.0 提供全部对应源码，
  并保留版权声明与本 NOTICE；
- 把修改版作为网络服务对外提供时，同样须向用户提供对应源码；
- 闭源商用不在 AGPL 授权范围内，需另行取得原作者的商业授权。

## 本 fork 的主要改动

本 fork 当前版本 **0.2.0（第 2 版）**。相对上游 v2.11.5，
本 fork（Gemini LocalBridge）做了以下调整：

1. **品牌**：项目名改为 Gemini LocalBridge，换用新 logo（`assets/logo.svg`），
   README 重写，用户可见文案（安装脚本标题、OAuth 授权页、OpenAPI 标题、
   控制台提示等）同步更名；`hub/package.json` 包名改为 `gemini-local-bridge`。
2. **安全默认**：新生成配置默认 `securityProfile: "standard"`（原为缺省 `power`）、
   `allowedRoots: []`（原为整个 home 目录）、`enabledToolGroups: ["core", "git"]`
   （原为 9 组全开）、`disableShell: true`、`disableUpdateCheck: true`、
   `preventSleep: false`。覆盖 `scripts/setup.sh`、`scripts/setup.ps1`、
   `hub/server.mjs` 与 `hub/run-all.mjs` 的自动生成配置及 `hub/config.example.json`。
3. **`/health` 接口收紧**：未鉴权请求只返回 `{"ok":true}`；详细状态需携带
   `Authorization: Bearer <bearerToken>`。内部调用方（ask-gemini-mcp、doctor）
   已改为自动携带本机配置中的 token。
4. **一键安装与开机自启（0.2.0 第 2 版）**：`scripts/install.sh` /
   `scripts/install.ps1`（Mac/Linux/Windows，含非交互 `--yes` / `-Yes`
   供 agent 代装）、`scripts/autostart.sh` / `scripts/autostart.ps1`
   （launchd / systemd / 任务计划程序）、`scripts/stop.sh` / `stop.ps1`；
   默认零配置 Cloudflare 临时隧道，Tailscale 固定地址为可选升级。
5. **agent 安装技能与使用文档**：仓库根目录 `SKILL.md`（用户一句话、
   agent 自主装好）与 `USAGE.md`（临时/固定两种方法分步教程）。
6. **版本号**：`hub/package.json` 版本改为本 fork 自己的 `0.2.0`
   （上游基线仍为 v2.11.5，见上）。

为保持兼容，以下内容**故意未改**：配置键名、工具名与协议字段、环境变量名
（`GEMINI_HUB_*`）、本地数据目录名（`.gemini-local-master-hub`）、
旧 bin 名（`gemini-local-master-hub` 等保留为别名）、MCP 注册表命名空间
（`io.github.441777523/...`）与上游仓库引用。
