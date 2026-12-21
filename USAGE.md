# Gemini LocalBridge 使用方法

让 Gemini 网页端（Neon 模型）读写你电脑上**指定目录**里的文件。
装好之后，日常使用就是：开机 → 打开 Gemini → 直接说需求，
比如「读一下我电脑上某某文件」「帮我改这个工程」。不用开终端，
也不用每次提 LocalBridge 的名字（它装糊涂时在输入框打 `@` 选它即可）。

两种用法，选一种即可：

- **方法一：临时地址（推荐先用这个）**——零配置，不用装额外软件、
  不用注册，几分钟就能用。代价：每次重启电脑/服务，地址会变，
  要在 Gemini 里重新粘贴关联一次（半分钟的事）。
- **方法二：固定地址**——多装一个免费软件 Tailscale 并设置一次，
  地址永久不变，关联一次以后再也不用管。适合天天用的人。

前置条件（两种方法都要）：电脑装了 Node.js 20 或更新版本
（https://nodejs.org 下载 LTS 版），且能打开 gemini.google.com。

---

## 方法一：临时地址（零配置）

### 第 1 步：安装（三选一）

**入口 A：让你的 agent 装（最省事）**

把这句话发给能操作你电脑的 AI agent（Muse、Codex 等）：

> 帮我安装 Gemini LocalBridge：https://github.com/Eddie8888Wu/gemini-local-bridge
> 按仓库根目录 SKILL.md 的流程装，装好把关联地址和步骤发我。

agent 会自己完成全部安装，你只做下面第 2 步。

**入口 B：一条命令自己装**

macOS / Linux（终端里粘贴回车）：

```bash
git clone https://github.com/Eddie8888Wu/gemini-local-bridge.git ~/gemini-local-bridge && cd ~/gemini-local-bridge && bash scripts/install.sh --yes
```

Windows（PowerShell 里粘贴回车）：

```powershell
git clone https://github.com/Eddie8888Wu/gemini-local-bridge.git $env:USERPROFILE\gemini-local-bridge; cd $env:USERPROFILE\gemini-local-bridge; powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -Yes
```

**入口 C：下载安装包**

到仓库 [Releases](https://github.com/Eddie8888Wu/gemini-local-bridge/releases)
下载最新版压缩包，解压到任意目录，在解压目录里运行：

- macOS / Linux：`bash scripts/install.sh --yes`
- Windows：`powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -Yes`

安装脚本自动完成：检查 Node、下载隧道工具、装依赖、生成安全默认
配置（`standard` 权限档、只开 core+git 工具）、建示例目录
`~/localbridge-test`（Windows 为 `%USERPROFILE%\localbridge-test`）
并只开放这一个目录、装开机自启、启动服务。最后会打印
**关联地址文件**的路径：仓库目录下的 `hub/current-public-url.txt`。

### 第 2 步：在 Gemini 里关联（唯一要亲手做的一步）

1. 打开关联地址文件 `hub/current-public-url.txt`，复制里面**整行**
   地址（形如 `https://xxxx.trycloudflare.com/mcp-一串密钥`）。
   - 必须复制整行：只粘 `/mcp` 结尾的地址连不上（见常见问题）。
   - Mac 上从终端复制时注意：末尾的 `%` 是终端提示符，
     不是地址的一部分，要删掉。
   - 这条地址含密钥，等于密码：不要截图、不要发给别人。
2. 打开 gemini.google.com，登录你的账号。
3. 左侧栏点「更多」→「自定义」→ 顶部标签「关联应用」→
   右上角「＋自定义」。
4. 把地址粘贴进「MCP 服务器网址」框，点「下一个」。
5. 出现工具列表（约 17 个工具）后勾选确认，名称可改成
   `Gemini LocalBridge`，点「关联」。

### 第 3 步：验证

Gemini 里发起新对话，模型选 **Neon**，发一句：

> 用 Gemini LocalBridge 读取 ~/localbridge-test/hello.txt，并把内容告诉我

（Windows 把路径换成你用户目录下的 `localbridge-test\hello.txt`。）

它能读出文件内容（`hello localbridge`），就是装通了。

### 之后怎么用

- 开机后服务自动在后台运行，打开 Gemini 直接说需求即可，
  不用开终端、不用手动启动任何东西。
- 默认只能碰示例目录。想让它读写正式工程：打开本地控制台
  http://127.0.0.1:28791 ，把工程目录加进开放目录即可。
- **重启后连不上是正常的**：临时隧道换了新地址。打开
  `hub/current-public-url.txt` 复制新地址，在 Gemini
  「更多 → 自定义 → 关联应用」里删掉旧的、重新关联一次。
  嫌每次重启都要重关联，就升级到方法二。

---

## 方法二：固定地址（装 Tailscale，一次设置永久不变）

先按方法一装好并验证能用，再做这个升级。Tailscale 是免费的
隧道软件，作用是给你电脑一个永久不变的 `*.ts.net` 地址。

### 第 1 步：下载并安装 Tailscale

- 官方下载页：https://tailscale.com/download
  （Mac 版直达：https://tailscale.com/download/mac ）
- **macOS**：下载安装包，打开按提示安装；首次打开会要求授予
  系统权限（网络扩展），都允许；「开机启动」开关保持开着。
- **Windows**：下载安装包，双击安装，装完它会出现在系统托盘。

### 第 2 步：登录 Tailscale

- 打开 Tailscale，点登录（Sign in），用你的谷歌账号登录
  （建议和 Gemini 同一个账号，好记）。
- Mac 上如果点登录按钮没反应、浏览器不弹窗：打开终端粘贴
  下面这条，它会打印一个登录链接，复制到浏览器打开登录：

  ```bash
  /Applications/Tailscale.app/Contents/MacOS/Tailscale up
  ```

  注意这条是粘贴到**终端**回车，不是粘贴到浏览器地址栏。
- 登录成功后 Tailscale 界面显示 Connected / 已连接，
  设备列表里能看到你这台电脑。

### 第 3 步：启用 Funnel（只需一次）

Funnel 是 Tailscale 把你电脑服务暴露给外网的功能，默认没开，
要手动启用一次：

1. 在终端（Mac）/ PowerShell（Windows）运行：

   ```bash
   tailscale funnel 28790
   ```

   （Mac 上若提示找不到命令，用完整路径 `/usr/local/bin/tailscale funnel 28790`。
   注意：Tailscale.app 里装的是图形界面，命令行工具在 `/usr/local/bin/tailscale`。）
2. 若提示 `Funnel is not enabled on your tailnet`，它会打印一条
   `https://login.tailscale.com/f/funnel?...` 链接。
   复制到浏览器打开，勾选保持默认，点「启用漏斗 / Enable Funnel」。
3. 启用后回到终端，按 Ctrl+C 停掉刚才那条命令
   （它只是用来拿启用链接的）。

### 第 4 步：切换到固定地址

在仓库目录里运行：

- macOS / Linux：`bash scripts/autostart.sh install --tailscale`
- Windows：`powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 install -Tailscale`

等约一分钟，打开 `hub/current-public-url.txt`，地址应该变成
`https://你的电脑名.一串字符.ts.net/mcp-密钥` 这种固定域名。
（想只看域名确认：Mac 终端运行
`cut -d/ -f1-3 ~/gemini-local-bridge/hub/current-public-url.txt`。）

### 第 5 步：在 Gemini 里重新关联一次

和方法一第 2 步相同：删掉旧关联，用新地址重新关联。
**这一次之后地址永久不变**，重启电脑、重启服务都不用再关联，
开机打开 Gemini 直接用。

---

## 常见问题

**Gemini 里点关联提示「无法连接」**
多半是地址粘错了：① 只粘了 `/mcp` 结尾的地址——legacy 模式
必须用 `hub/current-public-url.txt` 里带密钥的**完整地址**；
② 地址末尾带了终端提示符 `%`，删掉；③ 服务没在运行，
先看下面「服务没起来」。

**重启电脑后 Gemini 连不上了**
方法一的临时地址变了，复制 `hub/current-public-url.txt` 的
新地址重新关联一次；或升级方法二固定地址，一劳永逸。

**Gemini 不调用工具、装糊涂说看不到本地文件**
在输入框打 `@` 选 Gemini LocalBridge 再发；或在话里提一句
「用 Gemini LocalBridge」。平时不用提，它一般会自动调用。

**服务没起来 / 地址文件没生成**
- macOS / Linux：`bash scripts/autostart.sh status` 看状态，
  日志在 `hub/logs/`；重跑 `bash scripts/autostart.sh install --quick`。
- Windows：`powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 status`，
  日志同样在 `hub\logs\`；重跑 `... autostart.ps1 install`。

**怎么停用 / 卸载**
- 临时停服务（自启保留，下次开机还会起）：
  Mac/Linux `bash scripts/stop.sh`；Windows `powershell -ExecutionPolicy Bypass -File scripts\stop.ps1`。
- 卸载自启并停服务：
  Mac/Linux `bash scripts/autostart.sh uninstall`；
  Windows `powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 uninstall`。
- Gemini 那边在「关联应用」里删掉该应用即可彻底断开。

**密钥地址保管与轮换**
关联地址含密钥，拿到它的人就能在当前权限档下操作你开放的目录。
不要截图外发、不要发群聊。怀疑泄露（比如截图发给过别人）：
打开本地控制台 http://127.0.0.1:28791 一键换锁（轮换密钥），
然后用新地址在 Gemini 里重新关联一次。

**权限会不会太大**
默认 `standard` 档：只能读写你开放的目录、能用 Git，
不能跑终端命令。控制台里可切 `readonly`（只读）；
`power` 档等于完整电脑控制权，只在你盯着时临时开，
用完切回 `standard`。

**Windows 版说明**
Windows 一键安装/自启脚本（`scripts\install.ps1` 等）已随
0.2.0 提供，逻辑与 Mac 版对齐；如遇问题请到仓库提 issue，
并附上 `hub\logs\` 里的日志（注意别带上含密钥的地址）。
