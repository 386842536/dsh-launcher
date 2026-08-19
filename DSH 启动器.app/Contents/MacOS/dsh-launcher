#!/bin/bash
# ============================================================================
#  DSH 启动器 — 双击一键启动 DeepSeek Harness Web UI
#
#  双击后先弹出选择面板：
#   - 现有版本运行      ：用已安装的 dsh 启动（默认）
#   - 检查新版本并升级  ：联网对比 npm 最新版，有更新则升级后再启动
#
#  其他行为：
#   - 自动补齐 PATH（Finder 双击启动时环境极简，找不到 node/dsh）
#   - 端口未监听 → 后台启动 `dsh web`，就绪后自动打开浏览器
#   - 端口已在监听 → 视为已运行，直接打开浏览器
#   - 未安装 dsh → 面板/终端询问是否安装
#   - 运行日志：$HOME/.dsh/launcher.log（含 dsh 版本号）
#
#  用法：
#   - 作为 .app 内可执行文件（basename 不含 .command）→ 面板模式
#   - 作为 .command 双击（basename 以 .command 结尾）  → 终端菜单模式
# ============================================================================
set -u

# ---------- 配置（可用环境变量覆盖） ----------
DSH_PORT="${DSH_LAUNCHER_PORT:-3080}"
DSH_URL="http://127.0.0.1:${DSH_PORT}"
DSH_LOG="${DSH_LAUNCHER_LOG:-$HOME/.dsh/launcher.log}"
DSH_WORKSPACE="${DSH_LAUNCHER_WORKSPACE:-$HOME}"   # dsh 的默认工作区根目录（启动目录）
DSH_TIMEOUT=90                                     # 等待就绪的秒数

# ---------- 运行模式 ----------
case "$(basename "$0")" in
  *.command) DSH_MODE="terminal" ;;
  *)         DSH_MODE="app" ;;
esac

# ---------- 环境：补全 PATH（Finder 的 PATH 不含 /usr/local/bin 等） ----------
add_path() {
  [ -d "$1" ] || return 0
  case ":$PATH:" in
    *":$1:"*) ;;
    *) export PATH="$1:$PATH" ;;
  esac
}
add_path /usr/local/bin
add_path /opt/homebrew/bin
add_path /usr/sbin
add_path /sbin
for d in "$HOME"/.nvm/versions/node/*/bin; do add_path "$d"; done
add_path "$HOME/.npm-global/bin"   # 最后 add 的排在最前：用户级工具优先

# ---------- 原生架构修复（重要） ----------
# Finder 双击脚本型 .app 时，LaunchServices 会用 Rosetta(x86_64) 运行整个进程链，
# 通用二进制 node 因此选择 x86_64 切片，去加载 arm64 的原生模块（koffi）会报
# "incompatible architecture" 崩溃。Apple 芯片上强制以原生 arm64 运行 dsh 解决。
# （Intel Mac 上 hw.optional.arm64 为 0，不加前缀，行为不变。）
ARCH_PREFIX=""
[ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = "1" ] && ARCH_PREFIX="arch -arm64"

# ---------- 工具函数 ----------
say() { printf '%s\n' "$*"; }
log() { say "[$(date '+%F %T')] $*" >>"$DSH_LOG"; }

port_in_use() {
  nc -z -w 1 127.0.0.1 "$DSH_PORT" >/dev/null 2>&1 && return 0
  # nc 不可用时的 bash 回退
  (exec 3<>"/dev/tcp/127.0.0.1/$DSH_PORT") >/dev/null 2>&1 && return 0
  return 1
}

notify() { # 仅面板模式使用；无 osascript 时静默跳过
  command -v osascript >/dev/null 2>&1 || return 0
  osascript -e "display notification \"$1\" with title \"DSH 启动器\"" >/dev/null 2>&1
}

pause_exit() { # 终端模式失败时停留，方便用户看到报错
  read -r -p "按回车键退出..." </dev/tty 2>/dev/null || true
  exit "${1:-1}"
}

# 面板模式原生对话框；$1=标题 $2=正文 $3=按钮列表(逗号分隔) $4=默认按钮
# 输出用户点击的按钮名；osascript 不可用返回 2；取消/关闭返回空
panel() {
  command -v osascript >/dev/null 2>&1 || return 2
  local title msg btns def quoted="" n
  title="${1//\\/\\\\}"; title="${title//\"/\\\"}"
  msg="${2//\\/\\\\}";   msg="${msg//\"/\\\"}"; msg="${msg//$'\n'/\\n}"
  btns="$3"; def="$4"
  IFS=',' read -ra NAMES <<<"$btns"
  for n in "${NAMES[@]}"; do quoted="${quoted}\"$n\","; done
  quoted="${quoted%,}"
  osascript -e "button returned of (display dialog \"$msg\" with title \"$title\" buttons {$quoted} default button \"$def\")" 2>/dev/null
}

npm_latest() {
  npm view @deepseek-ai/dsh version --no-audit --no-fund --fetch-timeout=15000 2>/dev/null | head -1
}

# 安装/升级 dsh；$1=版本号或 latest；成功返回 0
install_dsh() {
  local spec="$1"
  say "安装命令：npm install -g @deepseek-ai/dsh@$spec"
  if [ "$DSH_MODE" = "terminal" ]; then
    npm install -g --no-audit --no-fund "@deepseek-ai/dsh@$spec" 2>&1 | tee -a "$DSH_LOG"
    return "${PIPESTATUS[0]}"
  else
    notify "正在安装/升级 @deepseek-ai/dsh@${spec}，请稍候..."
    npm install -g --no-audit --no-fund "@deepseek-ai/dsh@$spec" >>"$DSH_LOG" 2>&1
    return $?
  fi
}

# 启动（两种模式共用）：已在运行→开浏览器；否则启动+等待
launch() {
  if port_in_use; then
    log "端口 $DSH_PORT 已在监听，直接打开浏览器 $DSH_URL"
    open "$DSH_URL" >/dev/null 2>&1 || say "请手动打开浏览器：$DSH_URL"
    exit 0
  fi

  cd "$DSH_WORKSPACE" 2>/dev/null || cd "$HOME" || true

  if [ "$DSH_MODE" = "terminal" ]; then
    say "正在启动 DSH Web UI：$DSH_URL"
    say "关闭本终端窗口即停止 DSH。日志将显示在下方："
    echo "------------------------------------------"
    exec $ARCH_PREFIX "$DSH_BIN" web --host 127.0.0.1 --port "$DSH_PORT"
  fi

  # 面板模式：nohup 脱离终端，等待就绪后打开浏览器
  log "后台启动：$ARCH_PREFIX $DSH_BIN web --host 127.0.0.1 --port $DSH_PORT"
  nohup $ARCH_PREFIX "$DSH_BIN" web --host 127.0.0.1 --port "$DSH_PORT" </dev/null >>"$DSH_LOG" 2>&1 &
  LAUNCH_PID=$!
  disown "$LAUNCH_PID" 2>/dev/null || true

  for _ in $(seq 1 "$DSH_TIMEOUT"); do
    if port_in_use; then
      log "DSH 已就绪，打开浏览器 $DSH_URL"
      notify "DSH 已启动：$DSH_URL"
      open "$DSH_URL" >/dev/null 2>&1 || say "请手动打开浏览器：$DSH_URL"
      exit 0
    fi
    if ! kill -0 "$LAUNCH_PID" 2>/dev/null; then
      log "dsh 进程提前退出，最近日志尾部："
      tail -30 "$DSH_LOG" >>"$DSH_LOG" 2>/dev/null || true
      break
    fi
    sleep 1
  done

  say "DSH 启动失败或等待超时，请查看日志：$DSH_LOG"
  notify "DSH 启动失败，请查看日志 $DSH_LOG"
  pause_exit 1
}

# 升级后刷新版本号与 dsh 路径
refresh_dsh() {
  DSH_BIN="${DSH_LAUNCHER_BIN:-$(command -v dsh 2>/dev/null || true)}"
  DSH_VERSION="$($ARCH_PREFIX "$DSH_BIN" --version 2>/dev/null | head -1)"
}

# 检查新版本并升级；面板模式结束后进入 launch，终端模式返回菜单
check_upgrade() {
  log "开始检查新版本（当前 ${DSH_VERSION:-未知}）"
  local LATEST R
  LATEST="$(npm_latest)"

  if [ -z "$LATEST" ]; then
    log "无法获取最新版本（可能无网络）"
    if [ "$DSH_MODE" = "terminal" ]; then
      say "⚠ 无法获取最新版本（可能没有网络连接）。"
      return 1
    fi
    R="$(panel "DSH 启动器" "无法获取最新版本（可能没有网络连接）。\n当前版本：${DSH_VERSION:-未知}\n\n仍要启动吗？" "取消,直接运行" "直接运行")"
    case "$R" in
      *直接运行*) launch ;;
      *) exit 0 ;;
    esac
    return
  fi

  if [ "$LATEST" = "$DSH_VERSION" ]; then
    log "已是最新版本：$LATEST"
    if [ "$DSH_MODE" = "terminal" ]; then
      say "✓ 已是最新版本：$LATEST"
      read -r -p "是否仍然重新安装一遍？[y/N] " -n 1 ANS </dev/tty 2>/dev/null || ANS="n"
      say ""
      case "$ANS" in
        y | Y)
          install_dsh "$LATEST" || { say "重新安装失败。"; return 1; }
          refresh_dsh
          ;;
      esac
      return 0
    fi
    R="$(panel "DSH 启动器" "✓ 已是最新版本：$LATEST\n\n仍然重新安装，或直接启动？" "取消,仍然重新安装,直接启动" "直接启动")"
    case "$R" in
      *仍然重新安装*) install_dsh "$LATEST" || { notify "升级失败，请查看日志 $DSH_LOG"; exit 1; } ; refresh_dsh ;;
      *直接启动*) ;;
      *) exit 0 ;;
    esac
    launch
    return
  fi

  log "发现新版本：${LATEST}（当前 ${DSH_VERSION}），询问用户"
  if [ "$DSH_MODE" = "terminal" ]; then
    say "发现新版本：${LATEST}（当前 ${DSH_VERSION:-未知}）"
    read -r -p "是否立即升级？[y/N] " -n 1 ANS </dev/tty 2>/dev/null || ANS="n"
    say ""
    case "$ANS" in
      y | Y)
        install_dsh "$LATEST" || { say "升级失败，请查看日志 $DSH_LOG"; return 1; }
        refresh_dsh
        say "✓ 已升级到 $DSH_VERSION"
        ;;
      *) say "已跳过升级。" ;;
    esac
    return 0
  fi

  R="$(panel "DSH 启动器" "发现新版本：$LATEST\n当前版本：${DSH_VERSION:-未知}\n\n是否立即升级？" "取消,立即升级" "立即升级")"
  case "$R" in
    *立即升级*)
      install_dsh "$LATEST" || { notify "升级失败，请查看日志 $DSH_LOG"; exit 1; }
      refresh_dsh
      notify "已升级到 $DSH_VERSION"
      ;;
    *) exit 0 ;;
  esac
  launch
}

# ============================================================================
#  主流程
# ============================================================================
# --- 环境检查：Node.js ---
if [ -z "${DSH_LAUNCHER_BIN:-}" ] && ! command -v node >/dev/null 2>&1; then
  say "错误：未找到 Node.js。请先安装：https://nodejs.org （或 brew install node）"
  notify "未找到 Node.js，请先安装 https://nodejs.org"
  pause_exit 1
fi

# --- 定位 dsh（未安装时可安装） ---
DSH_BIN="${DSH_LAUNCHER_BIN:-$(command -v dsh 2>/dev/null || true)}"
if [ -z "$DSH_BIN" ]; then
  mkdir -p "$(dirname "$DSH_LOG")"
  log "未找到 dsh"
  if [ "$DSH_MODE" = "terminal" ]; then
    say "未找到 dsh 命令。安装方法：npm install -g @deepseek-ai/dsh"
    read -r -p "是否现在自动安装？[y/N] " -n 1 ANS </dev/tty 2>/dev/null || ANS="n"
    say ""
    case "$ANS" in
      y | Y)
        LATEST="$(npm_latest)"
        SPEC="${DSH_INSTALL_VERSION:-${LATEST:-latest}}"
        install_dsh "$SPEC" || pause_exit 1
        DSH_BIN="$(command -v dsh 2>/dev/null || true)"
        if [ -z "$DSH_BIN" ]; then
          say "安装完成，但仍未定位到 dsh。请新开一个终端窗口后重试，或手动执行：npm install -g @deepseek-ai/dsh"
          pause_exit 1
        fi
        ;;
      *) pause_exit 1 ;;
    esac
  else
    R="$(panel "DSH 启动器" "未找到 dsh 命令。\n\n是否现在安装 @deepseek-ai/dsh？" "取消,安装 dsh" "安装 dsh")"
    case "$R" in
      *安装*)
        LATEST="$(npm_latest)"
        SPEC="${DSH_INSTALL_VERSION:-${LATEST:-latest}}"
        install_dsh "$SPEC" || { notify "安装失败，请查看日志 $DSH_LOG"; exit 1; }
        DSH_BIN="$(command -v dsh 2>/dev/null || true)"
        if [ -z "$DSH_BIN" ]; then
          notify "安装完成，但仍未定位到 dsh，请新开终端执行 npm install -g @deepseek-ai/dsh"
          exit 1
        fi
        ;;
      *) exit 0 ;;
    esac
  fi
fi

# --- 版本 ---
mkdir -p "$(dirname "$DSH_LOG")"
DSH_VERSION="$($ARCH_PREFIX "$DSH_BIN" --version 2>/dev/null | head -1)"
log "=============================================="
log "启动器运行 模式=$DSH_MODE dsh=$DSH_BIN 版本=${DSH_VERSION:-未知} 端口=$DSH_PORT 工作区=$DSH_WORKSPACE 架构=$(uname -m)${ARCH_PREFIX:+ (已强制原生 arm64)}"

# --- 选择面板 / 终端菜单 ---
if [ "$DSH_MODE" = "app" ]; then
  if [ "${DSH_LAUNCHER_AUTORUN:-0}" = "1" ]; then
    launch   # 免面板直接运行（测试/高级用法）
  elif command -v osascript >/dev/null 2>&1; then
    CHOICE="$(panel "DSH 启动器" "当前版本：${DSH_VERSION:-未知}\n\n请选择操作：\n• 现有版本运行 —— 直接启动 DSH 并打开浏览器\n• 检查新版本并升级 —— 联网对比 npm 最新版，有更新则升级后再启动" "取消,检查新版本并升级,现有版本运行" "现有版本运行")"
    case "$CHOICE" in
      *检查新版本并升级*) check_upgrade ;;
      *现有版本运行*)     launch ;;
      *) log "用户取消"; exit 0 ;;
    esac
  else
    launch   # 无 osascript（极少见）：直接运行
  fi
else
  # 终端菜单
  if [ "${DSH_LAUNCHER_AUTORUN:-0}" = "1" ]; then
    launch
  fi
  while true; do
    say ""
    say "=============================================="
    say "  DSH 启动器 — 当前版本 ${DSH_VERSION:-未知}"
    say "=============================================="
    say "  1) 用现有版本运行"
    say "  2) 检查新版本并升级"
    say "  q) 退出"
    read -r -p "请选择 [1/2/q]：" ANS </dev/tty 2>/dev/null || ANS="q"
    case "$ANS" in
      1) launch ;;
      2) check_upgrade ;;
      q | Q) say "再见。"; exit 0 ;;
      "") continue ;;   # 空输入：静默重绘菜单
      *) say "无效选择，请重新输入。" ;;
    esac
  done
fi
