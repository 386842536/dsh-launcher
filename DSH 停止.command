#!/bin/bash
# ============================================================================
#  DSH 停止 — 停止正在运行的 DSH Web UI（端口 3080）
# ============================================================================
set -u

DSH_PORT="${DSH_LAUNCHER_PORT:-3080}"

# Finder 双击环境 PATH 极简，补上 lsof 所在目录
case ":$PATH:" in
  *":/usr/sbin:"*) ;;
  *) export PATH="/usr/sbin:$PATH" ;;
esac

PIDS="$(lsof -tiTCP:"$DSH_PORT" -sTCP:LISTEN 2>/dev/null)"
if [ -z "$PIDS" ]; then
  echo "DSH 没有在运行（端口 $DSH_PORT 无监听进程）。"
else
  kill $PIDS 2>/dev/null
  sleep 1
  STILL="$(lsof -tiTCP:"$DSH_PORT" -sTCP:LISTEN 2>/dev/null)"
  if [ -z "$STILL" ]; then
    echo "已停止 DSH（PID：${PIDS}）。"
  else
    echo "部分进程仍在运行（PID：${STILL}），可能正在处理请求，请稍后再试。"
  fi
fi
echo ""
read -r -p "按回车键关闭窗口..." </dev/tty 2>/dev/null || true
