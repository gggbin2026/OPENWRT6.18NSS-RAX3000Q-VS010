#!/bin/sh
# R265 修复：workflow job ID 中文导致 Actions 解析失败
set -e
F=".github/workflows/release.yml"
[ -f "$F" ] || { echo "::error::找不到 $F，请在仓库根目录执行"; exit 1; }
cp "$F" "$F.bak"
if grep -qE '^  [^A-Za-z_"][^:]*:$' "$F"; then
  sed -i 's/^  清理运行记录:/  cleanup_runs:/' "$F"
  echo "已修复 job ID → cleanup_runs，原文件备份为 $F.bak"
else
  echo "未发现中文 job ID，可能已修复"
fi
echo "--- 当前 jobs 键名 ---"
grep -nE '^  [A-Za-z_][A-Za-z0-9_-]*:$' "$F"
