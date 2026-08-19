#!/bin/bash
# ============================================================================
#  安装 DSH — 检查并安装 DeepSeek Harness 命令行（@deepseek-ai/dsh）
#  需要 Node.js 20+（未安装时请先到 https://nodejs.org 安装）
# ============================================================================
set -u

say() { printf '%s\n' "$*"; }

# ---------- 补全 PATH ----------
add_path() {
  [ -d "$1" ] || return 0
  case ":$PATH:" in
    *":$1:"*) ;;
    *) export PATH="$1:$PATH" ;;
  esac
}
add_path "$HOME/.npm-global/bin"
add_path /usr/local/bin
add_path /opt/homebrew/bin
for d in "$HOME"/.nvm/versions/node/*/bin; do add_path "$d"; done

pause() { read -r -p "按回车键退出..." </dev/tty 2>/dev/null || true; }

say "=============================================="
say "  DSH 环境检查 / 安装"
say "=============================================="

NODE_BIN="$(command -v node 2>/dev/null || true)"
if [ -z "$NODE_BIN" ]; then
  say "✗ 未找到 Node.js"
  say "  请先安装 Node.js 20 或更高版本："
  say "    - 官网下载：https://nodejs.org"
  say "    - 或 Homebrew：brew install node"
  pause
  exit 1
fi
say "✓ Node.js：$NODE_BIN"

DSH_BIN="$(command -v dsh 2>/dev/null || true)"
if [ -n "$DSH_BIN" ]; then
  VERSION="$("$DSH_BIN" --version 2>/dev/null || true)"
  say "✓ dsh 已安装：$DSH_BIN${VERSION:+（版本 ${VERSION}）}"
  LATEST="$(npm view @deepseek-ai/dsh version 2>/dev/null || true)"
  if [ -n "$LATEST" ] && [ "$LATEST" != "$VERSION" ]; then
    say "  提示：npm 最新版为 ${LATEST}，如需升级请重新运行本脚本。"
  fi
  pause
  exit 0
fi

# 安装目标版本：默认 latest；可用环境变量固定版本，例如
#   DSH_INSTALL_VERSION=0.1.0-rc.7 open ~/Desktop/"安装 DSH.command"
SPEC="${DSH_INSTALL_VERSION:-latest}"
if [ "$SPEC" = "latest" ]; then
  LATEST="$(npm view @deepseek-ai/dsh version 2>/dev/null || true)"
  say "即将安装：@deepseek-ai/dsh@latest${LATEST:+（当前最新版 ${LATEST}）}"
else
  say "即将安装（固定版本）：@deepseek-ai/dsh@$SPEC"
fi
say "命令：npm install -g @deepseek-ai/dsh@$SPEC"
say "----------------------------------------------"
npm install -g "@deepseek-ai/dsh@$SPEC"
STATUS=$?
say "----------------------------------------------"
if [ $STATUS -eq 0 ] && command -v dsh >/dev/null 2>&1; then
  NEW_BIN="$(command -v dsh)"
  say "✓ 安装成功：${NEW_BIN}（版本 $("$NEW_BIN" --version 2>/dev/null || true)）"
  say "  现在可以双击「DSH 启动器.app」了。"
else
  say "✗ 安装失败（exit=${STATUS}）"
  say "  请手动执行上面的命令，或检查网络 / npm 权限。"
  say "  如果报权限错误，可尝试：sudo npm install -g @deepseek-ai/dsh"
fi
pause
