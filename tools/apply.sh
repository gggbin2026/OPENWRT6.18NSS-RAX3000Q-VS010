#!/bin/sh
# R99 patch installer (overlay, with backup). usage: sh apply.sh /path/to/repo
set -eu
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
REPO=${1:-.}
[ -d "$REPO/nwrt/files" ] || { echo "ERROR: $REPO 不是本仓（缺 nwrt/files/）"; exit 1; }
REPO=$(CDPATH= cd -- "$REPO" && pwd)
# 备份放仓库【外面】：ci-gate ㉔ 会扫仓内所有文件，放里面会被误判「未登记文件」
BK="${REPO}.r99-backup-$(date +%s)"
mkdir -p "$BK"
N=0
for f in $(cd "$HERE/overlay" && find . -type f | sed 's|^\./||'); do
  if [ -f "$REPO/$f" ]; then
    mkdir -p "$BK/$(dirname "$f")"
    cat "$REPO/$f" > "$BK/$f"
  fi
  mkdir -p "$REPO/$(dirname "$f")"
  cat "$HERE/overlay/$f" > "$REPO/$f"
  N=$((N+1))
done
echo "[R99] 已覆盖 $N 个文件 -> $REPO"
echo "[R99] 原文件备份: $BK"
echo "[R99] 下一步: sh $HERE/verify.sh $REPO"
echo "[R99] PASS 后 git add -A && git commit，再 Run workflow 重编"
exit 0
