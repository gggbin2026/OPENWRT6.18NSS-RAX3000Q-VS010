#!/bin/sh
# R106 最小补包施放：把包内仓库路径文件写入目标仓库（文件名含空格安全）
set -eu
D=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
T=$(pwd); N=0
while IFS= read -r f; do
  [ -z "$f" ] && continue
  case "$f" in
    apply.sh|verify.sh|包内校验.sha256|包内文件清单.txt|包大小与校验.txt|固件包区分清单.txt|VS010-6.18-R106-最小核验报告.md|发布403-用户侧操作.txt|变更文件列表.txt) continue ;;
  esac
  mkdir -p "$T/$(dirname -- "$f")"
  cp -f "$D/$f" "$T/$f"; N=$((N+1)); echo "  + $f"
done < "$D/包内文件清单.txt"
echo "[apply] 写入 $N 个文件 -> $T；再执行 sh verify.sh 复核"
