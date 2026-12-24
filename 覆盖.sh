#!/bin/sh
# R219 累积补丁覆盖脚本（从包外临时目录运行）
# 用法: sh 覆盖.sh <固件仓根>
set -eu
ROOT="${1:-}"; [ -n "$ROOT" ] || { echo "用法: sh 覆盖.sh <固件仓根>"; exit 1; }
SRC="$(cd "$(dirname "$0")" && pwd)"
while IFS= read -r f; do
  case "$f" in ''|'#'*) continue;; esac
  mkdir -p "$ROOT/$(dirname "$f")"
  cp -f "$SRC/$f" "$ROOT/$f"
done < "$SRC/补丁文件清单.txt"
while IFS= read -r f; do
  case "$f" in ''|'#'*) continue;; esac
  rm -f "$ROOT/$f"
done < "$SRC/删除清单-R219.txt"
echo "[R219] 覆盖完成：$(grep -cv '^#\|^$' "$SRC/补丁文件清单.txt") 改/增 + $(grep -cv '^#\|^$' "$SRC/删除清单-R219.txt") 删"
echo "[R219] 请跑: bash $ROOT/ci-gate.sh   # 期望 228/228"
