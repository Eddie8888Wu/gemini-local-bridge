#!/usr/bin/env bash
# Gemini LocalBridge — stop the background service (keeps autostart installed;
# it will come back next login. Use autostart.sh uninstall to remove both).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
LABEL="com.gemini-local-bridge"
OS="$(uname -s)"

case "${OS}" in
  Darwin)
    if launchctl bootout "gui/$(id -u)/${LABEL}" >/dev/null 2>&1; then
      echo "[OK] 服务已停止（开机自启仍保留，下次登录会自动启动）。"
    else
      echo "[提示] 自启服务没在运行。若是手动在终端启动的，去那个终端按 Ctrl+C。"
    fi
    ;;
  Linux)
    if command -v systemctl >/dev/null 2>&1 && systemctl --user stop gemini-local-bridge.service >/dev/null 2>&1; then
      echo "[OK] 服务已停止（开机自启仍保留，下次登录会自动启动）。"
    else
      echo "[提示] 自启服务没在运行。若是手动在终端启动的，去那个终端按 Ctrl+C。"
    fi
    ;;
  *)
    echo "[不支持] stop.sh 支持 macOS 与 Linux。手动启动的服务请在终端按 Ctrl+C。"
    exit 1
    ;;
esac
echo "重新启动：bash \"${ROOT_DIR}/scripts/autostart.sh\" install"
