#!/bin/bash
# ============================================================================
#  打包分发版：把启动器收集到一个文件夹并打成 zip（保留可执行权限）
#  产物：dist/DSH启动器-分发.zip
# ============================================================================
set -euo pipefail
cd "$(dirname "$0")/.."

DIST_DIR="dist/DSH启动器-分发"
ZIP="dist/DSH启动器-分发.zip"

rm -rf "$DIST_DIR" "$ZIP"
mkdir -p "$DIST_DIR"

cp -R "DSH 启动器.app" "$DIST_DIR/"
cp "DSH 启动器.command" "$DIST_DIR/"
cp "DSH 停止.command" "$DIST_DIR/"
cp "安装 DSH.command" "$DIST_DIR/"
cp "使用说明.txt" "$DIST_DIR/"

# 确保脚本可执行
chmod 755 "$DIST_DIR/DSH 启动器.app/Contents/MacOS/dsh-launcher" \
          "$DIST_DIR/DSH 启动器.command" \
          "$DIST_DIR/DSH 停止.command" \
          "$DIST_DIR/安装 DSH.command"

# 清理系统垃圾文件
find "$DIST_DIR" -name ".DS_Store" -delete

# ditto 打 zip：保留 Unix 权限（.command 的可执行位）
ditto -c -k --sequesterRsrc --keepParent "$DIST_DIR" "$ZIP"

echo "已生成：$PWD/$ZIP"
echo "大小：$(du -h "$ZIP" | cut -f1)"
