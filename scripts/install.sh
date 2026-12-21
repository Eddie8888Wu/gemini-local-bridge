#!/usr/bin/env bash
# Gemini LocalBridge — one-click install (macOS first, Linux best-effort).
# Does: Node check -> cloudflared download -> safe-default setup ->
#       ask which directory to expose -> Tailscale hint -> next steps.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
HUB_DIR="${ROOT_DIR}/hub"
BIN_DIR="${ROOT_DIR}/bin"
CONFIG_PATH="${HUB_DIR}/config.json"

echo "============================================================"
echo " Gemini LocalBridge — 一键安装"
echo " 让 Gemini 网页端串连你的本地电脑，安全默认，最小权限。"
echo "============================================================"

# ---------- 1. Node.js >= 20 ----------
if ! command -v node >/dev/null 2>&1; then
  echo ""
  echo "[缺少 Node.js] LocalBridge 需要 Node.js 20 或更新版本。"
  echo "  安装方法（任选其一）："
  echo "    - 官网下载安装包：https://nodejs.org （选 LTS 版，装完重开终端）"
  echo "    - 有 Homebrew 的话：brew install node"
  echo "  装好后重新运行：bash scripts/install.sh"
  exit 1
fi
NODE_MAJOR="$(node -p "parseInt(process.versions.node.split('.')[0], 10)")"
if [ "${NODE_MAJOR}" -lt 20 ]; then
  echo ""
  echo "[Node.js 太旧] 当前 $(node -v)，需要 20+。请到 https://nodejs.org 升级 LTS 版后重试。"
  exit 1
fi
echo "[OK] Node.js $(node -v)"

# ---------- 2. cloudflared into repo bin/ ----------
OS="$(uname -s)"
ARCH="$(uname -m)"
case "${ARCH}" in
  arm64|aarch64) CF_ARCH="arm64" ;;
  x86_64|amd64)  CF_ARCH="amd64" ;;
  *) CF_ARCH="" ;;
esac

CF_BIN="${BIN_DIR}/cloudflared"
if [ -x "${CF_BIN}" ] && "${CF_BIN}" --version >/dev/null 2>&1; then
  echo "[OK] cloudflared 已就绪：$("${CF_BIN}" --version 2>/dev/null | head -1)"
elif command -v cloudflared >/dev/null 2>&1; then
  echo "[OK] 系统已有 cloudflared：$(cloudflared --version 2>/dev/null | head -1)"
else
  mkdir -p "${BIN_DIR}"
  CF_OK=0
  if [ "${OS}" = "Darwin" ] && [ -n "${CF_ARCH}" ]; then
    CF_URL="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-darwin-${CF_ARCH}.tgz"
    echo "[下载] cloudflared (${CF_ARCH}) ..."
    if curl -fL --progress-bar "${CF_URL}" | tar -xz -C "${BIN_DIR}" && [ -x "${CF_BIN}" ]; then
      CF_OK=1
    fi
  elif [ "${OS}" = "Linux" ] && [ -n "${CF_ARCH}" ]; then
    CF_URL="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${CF_ARCH}"
    echo "[下载] cloudflared (${CF_ARCH}) ..."
    if curl -fL --progress-bar -o "${CF_BIN}" "${CF_URL}"; then
      chmod +x "${CF_BIN}"
      CF_OK=1
    fi
  fi
  if [ "${CF_OK}" = "1" ] && "${CF_BIN}" --version >/dev/null 2>&1; then
    echo "[OK] cloudflared 已安装到 bin/：$("${CF_BIN}" --version 2>/dev/null | head -1)"
  else
    echo "[警告] cloudflared 自动下载失败（网络或架构问题）。不影响本地模式；"
    echo "       需要公网隧道时可手动安装：https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/"
    echo "       或改用 Tailscale（见下方固定地址说明）。"
  fi
fi

# ---------- 3. Safe-default setup (deps + config) ----------
echo ""
bash "${SCRIPT_DIR}/setup.sh"

# ---------- 4. Ask which directory to expose ----------
echo ""
echo "------------------------------------------------------------"
echo " 要把哪个目录开放给 Gemini？（它只能读写这个目录）"
echo " 建议先填一个测试文件夹，验证没问题再在控制台扩到正式工程。"
echo " 直接回车 = 暂不开放任何目录，之后在本地控制台里选。"
echo "------------------------------------------------------------"
EXPOSE_DIR=""
if [ -t 0 ]; then
  read -r -p "目录路径（可拖拽文件夹到终端）: " EXPOSE_DIR || EXPOSE_DIR=""
fi
# Trim whitespace and surrounding quotes (drag-and-drop adds escapes/quotes)
EXPOSE_DIR="$(printf '%s' "${EXPOSE_DIR}" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e "s/^'//" -e "s/'$//" -e 's/^"//' -e 's/"$//' -e 's/\\ / /g')"
if [ -n "${EXPOSE_DIR}" ]; then
  case "${EXPOSE_DIR}" in
    "~"*) EXPOSE_DIR="${HOME}${EXPOSE_DIR#\~}" ;;
  esac
  if [ -d "${EXPOSE_DIR}" ]; then
    CONFIG_PATH="${CONFIG_PATH}" EXPOSE_DIR="${EXPOSE_DIR}" node -e '
      const fs = require("fs");
      const p = process.env.CONFIG_PATH;
      const dir = process.env.EXPOSE_DIR;
      const cfg = JSON.parse(fs.readFileSync(p, "utf8"));
      cfg.allowedRoots = [dir];
      cfg.defaultWorkspaceDir = dir;
      cfg.defaultCwd = dir;
      fs.writeFileSync(p, JSON.stringify(cfg, null, 2) + "\n", { mode: 0o600 });
      console.log("[OK] 已开放目录：" + dir + "（权限档 standard，只开 core+git 工具）");
    '
  else
    echo "[警告] 目录不存在：${EXPOSE_DIR}，已跳过。之后在控制台 http://127.0.0.1:28791 里选。"
  fi
else
  echo "[OK] 暂不开放任何目录。启动后在控制台 http://127.0.0.1:28791 里选。"
fi

# ---------- 5. Tailscale / fixed address ----------
echo ""
echo "------------------------------------------------------------"
echo " 关于固定地址（重要）"
echo "------------------------------------------------------------"
TS_BIN=""
if command -v tailscale >/dev/null 2>&1; then
  TS_BIN="tailscale"
elif [ -x "/Applications/Tailscale.app/Contents/MacOS/Tailscale" ]; then
  TS_BIN="/Applications/Tailscale.app/Contents/MacOS/Tailscale"
fi
if [ -n "${TS_BIN}" ] && "${TS_BIN}" status >/dev/null 2>&1; then
  echo "[OK] 检测到 Tailscale 已安装并登录。"
  echo "     用 --tailscale 启动即可拿到永久不变的 https 地址，Gemini 里关联一次就不用再动。"
  START_CMD="bash scripts/start.sh --tailscale --open-ui"
else
  echo "默认的 Cloudflare 临时隧道每次重启都会换地址，Gemini 里要重新关联。"
  echo "装 Tailscale（免费）可以拿到永久不变的地址，一劳永逸："
  echo "  1. 下载安装：https://tailscale.com/download （macOS 选 App Store 或官网包）"
  echo "  2. 打开 Tailscale 登录（Google 账号即可）"
  echo "  3. 之后用 bash scripts/start.sh --tailscale --open-ui 启动"
  echo "不装也能先用临时隧道验证，命令在下面。"
  START_CMD="bash scripts/start.sh --quick --open-ui"
fi

# ---------- 6. Next steps ----------
echo ""
echo "============================================================"
echo " 安装完成。接下来三步："
echo "============================================================"
echo ""
echo " 1) 启动服务（终端别关，关了网页端就连不上；想开机自动跑见第 3 步）："
echo "      cd \"${ROOT_DIR}\""
echo "      ${START_CMD}"
echo ""
echo " 2) 在 Gemini 网页端关联（只需一次，固定地址时永久有效）："
echo "      打开 gemini.google.com → 左侧栏「更多」→「自定义」→ 顶部「关联应用」"
echo "      → 右上角「＋自定义」→ 粘贴完整地址 → 下一个 → 勾选 → 关联"
echo "      完整地址在启动后生成的文件里：hub/current-public-url.txt"
echo "      注意：粘贴时别带上终端提示符（末尾的 % 不是地址的一部分）；"
echo "      地址含密钥，当密码保管，不要截图外发。"
echo ""
echo " 3) 开机自启（装一次，以后开机打开 Gemini 就能用，不用开终端）："
echo "      bash scripts/autostart.sh install"
echo "      查看状态：bash scripts/autostart.sh status"
echo "      卸载自启：bash scripts/autostart.sh uninstall"
echo ""
echo " 本地控制台：http://127.0.0.1:28791（改目录、切权限档、换密钥都在这）"
echo "============================================================"
