#!/bin/sh
# VS010-6.18 R178 累积补丁覆盖：sh 覆盖.sh <固件仓根目录>
set -eu
SRC=$(cd "$(dirname "$0")" && pwd)
D=${1:-.}
cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
for f in $(cd "$SRC" && find . -type f | sed 's|^\./||' | grep -vE '^(覆盖.sh|补丁文件清单.txt|逐行核验说明.md|变更.diff|删除清单-R178.txt)$'); do
  mkdir -p "$(dirname "$f")" 2>/dev/null || true
  cp -f "$SRC/$f" "$f"
done
# 唯一主日志 / 唯一现行清单：删旧名
rm -f VS010-6.18-配置清单-R176.md VS010-6.18-配置清单-R177.md \
      nwrt/docs/修复日志-全量合并-R1-R176.md nwrt/docs/修复日志-全量合并-R1-R177.md
chmod +x nwrt/scripts/ci/*.sh nwrt/scripts/*.sh 2>/dev/null || true
echo "[覆盖] R178 累积补丁已覆盖到 $D"
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
