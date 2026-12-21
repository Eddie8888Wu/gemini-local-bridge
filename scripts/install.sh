#!/usr/bin/env bash
# Gemini LocalBridge — one-click install (macOS first, Linux best-effort).
# Does: Node check -> cloudflared download -> safe-default setup ->
#       ask which directory to expose -> Tailscale hint -> next steps.
#
# Non-interactive (for agents / one-shot installs):
#   bash scripts/install.sh --yes
#   LOCALBRIDGE_YES=1 bash scripts/install.sh
#   LOCALBRIDGE_DIR=/path/to/dir bash scripts/install.sh --yes
# --yes skips the directory question (creates + exposes ~/localbridge-test
# unless LOCALBRIDGE_DIR is set or a root is already configured), installs
# autostart with the zero-config Cloudflare quick tunnel, waits for the
# service, and prints the link file path + Gemini linking steps.
set -euo pipefail

ASSUME_YES=0
for arg in "$@"; do
  case "${arg}" in
    --yes|-y) ASSUME_YES=1 ;;
    *) echo "[ERROR] 未知参数：${arg}（只支持 --yes）"; exit 1 ;;
  esac
done
if [ "${LOCALBRIDGE_YES:-}" = "1" ]; then ASSUME_YES=1; fi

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

# ---------- 4. Directory to expose ----------
# Helper: write allowedRoots etc. into config (0600).
expose_dir() {
  CONFIG_PATH="${CONFIG_PATH}" EXPOSE_DIR="$1" node -e '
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
}
# Does config already expose something? (reinstall: keep user's choice)
CONFIG_HAS_ROOTS="$(CONFIG_PATH="${CONFIG_PATH}" node -e '
  try {
    const cfg = JSON.parse(require("fs").readFileSync(process.env.CONFIG_PATH, "utf8"));
    console.log(Array.isArray(cfg.allowedRoots) && cfg.allowedRoots.length ? "1" : "0");
  } catch { console.log("0"); }
' 2>/dev/null || echo 0)"

if [ "${ASSUME_YES}" = "1" ]; then
  # Non-interactive: user-specified dir wins; else keep existing roots;
  # else create the sample dir so Gemini can be tried immediately.
  if [ -n "${LOCALBRIDGE_DIR:-}" ]; then
    EXPOSE_DIR="${LOCALBRIDGE_DIR}"
    case "${EXPOSE_DIR}" in "~"*) EXPOSE_DIR="${HOME}${EXPOSE_DIR#\~}" ;; esac
    if [ -d "${EXPOSE_DIR}" ]; then
      expose_dir "${EXPOSE_DIR}"
    else
      echo "[警告] LOCALBRIDGE_DIR 不存在：${EXPOSE_DIR}，已跳过开放目录。"
    fi
  elif [ "${CONFIG_HAS_ROOTS}" = "1" ]; then
    echo "[OK] 已有开放目录配置，保持不变（改目录去控制台 http://127.0.0.1:28791）。"
  else
    EXPOSE_DIR="${HOME}/localbridge-test"
    mkdir -p "${EXPOSE_DIR}"
    if [ ! -f "${EXPOSE_DIR}/hello.txt" ]; then
      printf 'hello localbridge\n' > "${EXPOSE_DIR}/hello.txt"
    fi
    expose_dir "${EXPOSE_DIR}"
    echo "     这是示例目录，立刻能试；正式工程目录之后在控制台里加。"
  fi
else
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
      expose_dir "${EXPOSE_DIR}"
    else
      echo "[警告] 目录不存在：${EXPOSE_DIR}，已跳过。之后在控制台 http://127.0.0.1:28791 里选。"
    fi
  else
    echo "[OK] 暂不开放任何目录。启动后在控制台 http://127.0.0.1:28791 里选。"
  fi
fi

# ---------- 5. Tailscale fixed address (OPTIONAL upgrade) ----------
# Default path needs zero extra software: Cloudflare quick tunnel.
# Tailscale only buys a permanent address; never block install on it.
echo ""
echo "------------------------------------------------------------"
echo " 固定地址（可选升级，不装也能用）"
echo "------------------------------------------------------------"
TS_BIN=""
if command -v tailscale >/dev/null 2>&1; then
  TS_BIN="tailscale"
elif [ -x "/usr/local/bin/tailscale" ]; then
  TS_BIN="/usr/local/bin/tailscale"
fi
START_CMD="bash scripts/start.sh --quick --open-ui"
if [ -n "${TS_BIN}" ] && "${TS_BIN}" status >/dev/null 2>&1; then
  echo "[可选] 检测到 Tailscale 已登录。临时隧道已可直接用；想要永久不变的地址："
  echo "       1. 运行：${TS_BIN} funnel 28790"
  echo "          若提示 Funnel 未启用，它会打印一条 login.tailscale.com/f/funnel"
  echo "          链接，打开点「启用」即可（只需一次）。"
  echo "       2. 再运行：bash scripts/autostart.sh install --tailscale"
  echo "       3. 在 Gemini 里用新地址重新关联一次，以后永不变动。"
  echo "     不想折腾就跳过，临时隧道照常用，只是重启后要重新关联。"
else
  echo "默认用 Cloudflare 临时隧道：不用装任何额外软件、不用注册，立刻能用。"
  echo "代价是每次重启地址会变，Gemini 里要重新关联一次。"
  echo "以后嫌麻烦，可装 Tailscale（免费）升级固定地址：https://tailscale.com/download"
  echo "装好登录后运行 bash scripts/autostart.sh install --tailscale 即可，现在不用管。"
fi

# ---------- 6. Autostart + next steps ----------
LINK_STEPS() {
  echo " 在 Gemini 网页端关联（只需粘贴一次）："
  echo "   打开 gemini.google.com → 左侧栏「更多」→「自定义」→ 顶部「关联应用」"
  echo "   → 右上角「＋自定义」→ 粘贴完整地址 → 下一个 → 勾选 → 关联"
  echo "   完整地址在文件里：${HUB_DIR}/current-public-url.txt"
  echo "   注意：粘贴时别带上终端提示符（末尾的 % 不是地址的一部分）；"
  echo "   legacy 模式必须用这条带密钥的完整地址，/mcp 地址连不上；"
  echo "   地址含密钥，当密码保管，不要截图外发。"
}

if [ "${ASSUME_YES}" = "1" ]; then
  echo ""
  echo "------------------------------------------------------------"
  echo " 装开机自启并启动服务（临时隧道，零配置）..."
  echo "------------------------------------------------------------"
  if bash "${SCRIPT_DIR}/autostart.sh" install --quick; then
    # Wait for the tunnel link file (quick tunnel usually < 30s).
    URL_FILE="${HUB_DIR}/current-public-url.txt"
    WAITED=0
    while [ "${WAITED}" -lt 60 ]; do
      if [ -s "${URL_FILE}" ]; then break; fi
      sleep 2; WAITED=$((WAITED + 2))
    done
    echo ""
    echo "============================================================"
    if [ -s "${URL_FILE}" ]; then
      echo " 安装完成，服务已在后台运行（开机自启）。"
      echo " 关联地址文件：${URL_FILE}"
    else
      echo " 安装完成，自启已装，但关联地址还没生成（隧道可能还在连）。"
      echo " 稍等半分钟看这个文件：${URL_FILE}"
      echo " 一直没有就查日志：${HUB_DIR}/logs/autostart.err.log"
    fi
    echo "============================================================"
    echo ""
    LINK_STEPS
    echo ""
    echo " 验证：Gemini 新对话选 Neon，发一句"
    echo "   「用 Gemini LocalBridge 读取 ~/localbridge-test/hello.txt，并把内容告诉我」"
    echo " 以后每次使用：开机后打开 Gemini 直接说需求即可，不用开终端。"
    echo " 本地控制台：http://127.0.0.1:28791（改目录、切权限档、换密钥都在这）"
    echo "============================================================"
  else
    echo "[警告] 开机自启安装失败，改手动启动："
    echo "      cd \"${ROOT_DIR}\" && ${START_CMD}"
    echo ""
    LINK_STEPS
  fi
else
  echo ""
  echo "============================================================"
  echo " 安装完成。接下来三步："
  echo "============================================================"
  echo ""
  echo " 1) 启动服务（终端别关，关了网页端就连不上；想开机自动跑见第 3 步）："
  echo "      cd \"${ROOT_DIR}\""
  echo "      ${START_CMD}"
  echo ""
  echo " 2)"
  LINK_STEPS
  echo ""
  echo " 3) 开机自启（装一次，以后开机打开 Gemini 就能用，不用开终端）："
  echo "      bash scripts/autostart.sh install --quick"
  echo "      查看状态：bash scripts/autostart.sh status"
  echo "      卸载自启：bash scripts/autostart.sh uninstall"
  echo ""
  echo " 本地控制台：http://127.0.0.1:28791（改目录、切权限档、换密钥都在这）"
  echo "============================================================"
fi
