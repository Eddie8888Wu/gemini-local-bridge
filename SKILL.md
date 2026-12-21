---
name: gemini-local-bridge
description: Install and set up Gemini LocalBridge so Gemini web (Neon) can read/write a user-approved local directory via MCP. Use when the user says 安装 Gemini LocalBridge / 把 Gemini 连到我电脑 / install LocalBridge, or asks to connect Gemini web to local files. Agent does the whole install; user only pastes one link into Gemini once.
---

# Gemini LocalBridge — agent 安装技能

用户对你说「安装 Gemini LocalBridge」（或把本仓库链接发给你让你装）时，
按下面流程自主完成，不要把步骤甩回给用户。用户全程只做一件事：
在 Gemini 网页里粘贴一次关联地址。

## 安全红线（先读）

- **目录**：只开放用户明确指定的目录；用户没指定时只开放脚本默认建的
  `~/localbridge-test` 示例目录。绝不把 `allowedRoots` 扩到 home 或用户
  未指定的目录，用户之后可在本地控制台自行扩。
- **权限档**：保持默认 `standard`（可改文件、禁终端命令），工具组只开
  `core` + `git`。不要为了「装得顺利」切到 `power` 或全开工具组。
- **密钥地址**：关联地址（`hub/current-public-url.txt` 内容）含密钥，
  等同密码。只交给用户本人粘贴进 Gemini；不要发到群聊、不要截图外发、
  不要写进任何公开文件或提交到仓库。怀疑泄露时在本地控制台一键换锁。
- 不改安全默认配置；不顺手装用户没要求的东西。

## 安装流程（agent 自主执行）

前置：Node.js 20+（`node -v` 检查；没有就告诉用户到 https://nodejs.org
装 LTS 版，装完你再继续）。macOS / Linux 与 Windows 流程同理，
命令分开写在下面。

1. **拉取仓库**（已有则 `git pull` 更新）：

   ```bash
   # macOS / Linux
   git clone https://github.com/Eddie8888Wu/gemini-local-bridge.git ~/gemini-local-bridge
   cd ~/gemini-local-bridge
   ```

   ```powershell
   # Windows (PowerShell)
   git clone https://github.com/Eddie8888Wu/gemini-local-bridge.git $env:USERPROFILE\gemini-local-bridge
   cd $env:USERPROFILE\gemini-local-bridge
   ```

2. **非交互一键安装**（一条命令全包：下载隧道工具、装依赖、安全默认
   配置、建示例目录并授权、装开机自启、等服务起来）：

   ```bash
   # macOS / Linux
   bash scripts/install.sh --yes
   ```

   ```powershell
   # Windows
   powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -Yes
   ```

   - 用户已明确指定要开放的目录时：Mac/Linux 用
     `LOCALBRIDGE_DIR=/path/to/dir bash scripts/install.sh --yes`；
     Windows 用 `powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -Yes -Dir C:\path\to\dir`
   - 默认走 Cloudflare 临时隧道，零额外软件、零注册，立刻能用。
     不要默认要求用户装 Tailscale（见下方可选升级）。
   - 脚本结束会打印关联地址文件路径和完整关联步骤。

3. **验证服务活着**：

   ```bash
   # macOS / Linux
   bash scripts/autostart.sh status
   curl -s http://127.0.0.1:28790/health   # 应返回 {"ok":true}
   ```

   ```powershell
   # Windows
   powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 status
   Invoke-RestMethod http://127.0.0.1:28790/health   # 应返回 ok=True
   ```

   地址文件 `hub/current-public-url.txt` 应已生成且非空；没生成就等
   30 秒再看，还不行查 `hub/logs/autostart.err.log`。

4. **把最后一步交给用户**（只有这一步必须用户亲手做，因为要在他的
   Gemini 账号里关联）：把关联地址**私下**发给用户，并附这段话：

   > 打开 gemini.google.com → 左侧栏「更多」→「自定义」→ 顶部
   > 「关联应用」→ 右上角「＋自定义」→ 粘贴这条完整地址 → 下一个 →
   > 勾选 → 关联。粘贴时别带上终端提示符（末尾的 `%` 不是地址的
   > 一部分）。这条地址含密钥，当密码保管，别截图发给别人。

   注意：legacy 模式必须用这条带密钥的完整地址，`/mcp` 地址连不上。

5. **验证连通**：让用户在 Gemini 新对话里选 Neon 模型，发一句：

   > 用 Gemini LocalBridge 读取 ~/localbridge-test/hello.txt，并把内容告诉我
   > （Windows 路径为 %USERPROFILE%\localbridge-test\hello.txt）

   能读出内容即安装成功。告诉用户：以后开机服务自动运行，打开 Gemini
   直接说「读一下我电脑上某某文件」即可，不用每次提 LocalBridge，
   也不用开终端。想让 Gemini 碰正式工程目录时，在本地控制台
   http://127.0.0.1:28791 里把目录加上。

## 可选升级：固定地址（Tailscale）

临时隧道每次重启换地址，Gemini 里要重新关联。用户嫌麻烦时再提这个
升级，不要一上来就要求：

1. 用户装 Tailscale（https://tailscale.com/download）并登录
   （这一步要用户亲手登录，你替不了）。
2. 你运行 `tailscale funnel 28790`：若 Funnel 未启用，它会打印一条
   `https://login.tailscale.com/f/funnel?...` 链接，把链接给用户点
   「启用」即可（只需一次）。Mac 上注意：Tailscale.app 里是图形界面，
   命令行在 `/usr/local/bin/tailscale`。
3. 启用后运行 `bash scripts/autostart.sh install --tailscale`
   （Windows：`powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 install -Tailscale`），
   地址变成永久不变的 `*.ts.net`，用户在 Gemini 里重新关联一次，
   以后永不变动。

## 常见问题

- **Gemini 里连不上**：多半粘的是 `/mcp` 地址或末尾带了 `%`，
  换 `hub/current-public-url.txt` 完整内容重粘。
- **重启后连不上**：临时隧道地址变了，重新关联一次；或做上面的
  Tailscale 固定地址升级。
- **服务没起来**：`bash scripts/autostart.sh status` 看状态，
  日志在 `hub/logs/`；重跑 `bash scripts/autostart.sh install --quick`
  （脚本对 launchctl 偶发报错已自动重试）。Windows 对应
  `autostart.ps1 status` / `autostart.ps1 install`。
- **停用**：`bash scripts/stop.sh` 停服务；
  `bash scripts/autostart.sh uninstall` 卸载自启。
  Windows 对应 `scripts\stop.ps1` 与 `autostart.ps1 uninstall`。
