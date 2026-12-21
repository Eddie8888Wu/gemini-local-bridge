#!/usr/bin/env bash
# Gemini LocalBridge — start on login (macOS launchd / Linux systemd user).
# Usage:
#   bash scripts/autostart.sh install [--quick|--tailscale|--named|--ngrok|--local]
#   bash scripts/autostart.sh uninstall
#   bash scripts/autostart.sh status
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
HUB_DIR="${ROOT_DIR}/hub"
LOG_DIR="${HUB_DIR}/logs"
LABEL="com.gemini-local-bridge"
OS="$(uname -s)"

ACTION="${1:-status}"
MODE="${2:-}"
# Default tunnel: zero-config Cloudflare quick, unless Tailscale is logged
# in AND Funnel is already enabled (otherwise the tunnel would flap).
# Fixed address stays an explicit opt-in: install --tailscale.
if [ -z "${MODE}" ]; then
  MODE="--quick"
  TS_BIN=""
  if command -v tailscale >/dev/null 2>&1; then
    TS_BIN="tailscale"
  elif [ -x "/usr/local/bin/tailscale" ]; then
    TS_BIN="/usr/local/bin/tailscale"
  fi
  if [ -n "${TS_BIN}" ] && "${TS_BIN}" status >/dev/null 2>&1 \
     && "${TS_BIN}" funnel status >/dev/null 2>&1; then
    MODE="--tailscale"
  fi
fi
case "${MODE}" in
  --quick|--tailscale|--named|--ngrok|--local) ;;
  *) echo "[ERROR] 未知隧道模式：${MODE}（可选 --quick / --tailscale / --named / --ngrok / --local）"; exit 1 ;;
esac

NODE_BIN="$(command -v node || true)"
if [ -z "${NODE_BIN}" ]; then
  echo "[ERROR] 找不到 node。请先装 Node.js 20+（https://nodejs.org）再装自启。"
  exit 1
fi

# PATH for the daemon: repo bin (cloudflared) + node dir + system dirs.
DAEMON_PATH="${ROOT_DIR}/bin:$(dirname "${NODE_BIN}"):/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

xml_escape() {
  printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'
}

mac_install() {
  local plist="${HOME}/Library/LaunchAgents/${LABEL}.plist"
  mkdir -p "${HOME}/Library/LaunchAgents" "${LOG_DIR}"
  cat > "${plist}" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>$(xml_escape "${NODE_BIN}")</string>
    <string>$(xml_escape "${HUB_DIR}/run-all.mjs")</string>
    <string>${MODE}</string>
  </array>
  <key>WorkingDirectory</key>
  <string>$(xml_escape "${ROOT_DIR}")</string>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>$(xml_escape "${DAEMON_PATH}")</string>
  </dict>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <dict>
    <key>SuccessfulExit</key>
    <false/>
  </dict>
  <key>StandardOutPath</key>
  <string>$(xml_escape "${LOG_DIR}/autostart.out.log")</string>
  <key>StandardErrorPath</key>
  <string>$(xml_escape "${LOG_DIR}/autostart.err.log")</string>
</dict>
</plist>
EOF
  # Reload: bootout old (ignore failure), then bootstrap + kickstart.
  # bootstrap occasionally fails with "5: Input/output error" right after
  # bootout (seen on real hardware); retry up to 3 times, 2s apart.
  launchctl bootout "gui/$(id -u)/${LABEL}" >/dev/null 2>&1 || true
  local attempt=1
  until launchctl bootstrap "gui/$(id -u)" "${plist}"; do
    if [ "${attempt}" -ge 3 ]; then
      echo "[ERROR] launchctl bootstrap 连续失败 3 次。自启文件已写好：${plist}"
      echo "        可稍后重跑：bash scripts/autostart.sh install ${MODE}"
      exit 1
    fi
    echo "[重试] launchctl bootstrap 失败，2 秒后第 $((attempt + 1)) 次尝试..."
    attempt=$((attempt + 1))
    sleep 2
  done
  launchctl kickstart -k "gui/$(id -u)/${LABEL}" >/dev/null 2>&1 || true
  echo "[OK] 开机自启已安装（隧道模式 ${MODE}）。"
  echo "     以后开机自动运行，打开 Gemini 就能用，不用开终端。"
  echo "     日志：${LOG_DIR}/autostart.out.log"
  echo "     完整关联地址（启动几秒后生成）：${HUB_DIR}/current-public-url.txt"
  echo "     停止：bash scripts/stop.sh    卸载自启：bash scripts/autostart.sh uninstall"
}

mac_uninstall() {
  local plist="${HOME}/Library/LaunchAgents/${LABEL}.plist"
  launchctl bootout "gui/$(id -u)/${LABEL}" >/dev/null 2>&1 || true
  rm -f "${plist}"
  echo "[OK] 开机自启已卸载，服务已停止。"
}

mac_status() {
  local plist="${HOME}/Library/LaunchAgents/${LABEL}.plist"
  if [ -f "${plist}" ]; then
    echo "自启：已安装（${plist}）"
  else
    echo "自启：未安装（bash scripts/autostart.sh install）"
  fi
  if launchctl print "gui/$(id -u)/${LABEL}" >/dev/null 2>&1; then
    echo "服务：运行中"
  else
    echo "服务：未运行"
  fi
  if [ -f "${HUB_DIR}/current-public-url.txt" ]; then
    echo "当前关联地址文件：${HUB_DIR}/current-public-url.txt（含密钥，别截图外发）"
  fi
  echo "控制台：http://127.0.0.1:28791"
}

linux_install() {
  if ! command -v systemctl >/dev/null 2>&1; then
    echo "[不支持] 这台 Linux 没有 systemd，无法自动装自启。"
    echo "         可手动把启动命令加进你的桌面自启或 crontab @reboot："
    echo "         cd \"${ROOT_DIR}\" && PATH=\"${DAEMON_PATH}\" node hub/run-all.mjs ${MODE}"
    exit 1
  fi
  local unit_dir="${HOME}/.config/systemd/user"
  local unit="${unit_dir}/gemini-local-bridge.service"
  mkdir -p "${unit_dir}" "${LOG_DIR}"
  cat > "${unit}" <<EOF
[Unit]
Description=Gemini LocalBridge
After=network-online.target

[Service]
Type=simple
WorkingDirectory=${ROOT_DIR}
Environment=PATH=${DAEMON_PATH}
ExecStart=${NODE_BIN} ${HUB_DIR}/run-all.mjs ${MODE}
Restart=on-failure
RestartSec=5
StandardOutput=append:${LOG_DIR}/autostart.out.log
StandardError=append:${LOG_DIR}/autostart.err.log

[Install]
WantedBy=default.target
EOF
  systemctl --user daemon-reload
  systemctl --user enable --now gemini-local-bridge.service
  echo "[OK] 开机自启已安装（systemd user，隧道模式 ${MODE}）。"
  echo "     日志：${LOG_DIR}/autostart.out.log"
  echo "     停止：bash scripts/stop.sh    卸载自启：bash scripts/autostart.sh uninstall"
}

linux_uninstall() {
  systemctl --user disable --now gemini-local-bridge.service >/dev/null 2>&1 || true
  rm -f "${HOME}/.config/systemd/user/gemini-local-bridge.service"
  systemctl --user daemon-reload >/dev/null 2>&1 || true
  echo "[OK] 开机自启已卸载，服务已停止。"
}

linux_status() {
  if [ -f "${HOME}/.config/systemd/user/gemini-local-bridge.service" ]; then
    echo "自启：已安装（systemd user）"
  else
    echo "自启：未安装（bash scripts/autostart.sh install）"
  fi
  if command -v systemctl >/dev/null 2>&1 && systemctl --user is-active --quiet gemini-local-bridge.service; then
    echo "服务：运行中"
  else
    echo "服务：未运行"
  fi
  echo "控制台：http://127.0.0.1:28791"
}

case "${OS}" in
  Darwin)
    case "${ACTION}" in
      install) mac_install ;;
      uninstall) mac_uninstall ;;
      status) mac_status ;;
      *) echo "用法：bash scripts/autostart.sh install|uninstall|status [--quick|--tailscale|--named|--ngrok|--local]"; exit 1 ;;
    esac
    ;;
  Linux)
    case "${ACTION}" in
      install) linux_install ;;
      uninstall) linux_uninstall ;;
      status) linux_status ;;
      *) echo "用法：bash scripts/autostart.sh install|uninstall|status [--quick|--tailscale|--named|--ngrok|--local]"; exit 1 ;;
    esac
    ;;
  *)
    echo "[不支持] 开机自启目前支持 macOS 与 Linux（systemd）。Windows 请用任务计划程序手动添加启动命令。"
    exit 1
    ;;
esac
