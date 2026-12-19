#!/bin/sh
# VS010-6.18 R182 累积补丁覆盖：sh 覆盖.sh <固件仓根目录>
set -eu
SRC=$(cd "$(dirname "$0")" && pwd); D=${1:-.}; cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
CHANGED='README.md VS010-6.18-配置清单-R179.md CHECKSUMS.sha256 VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt ci-gate.sh nwrt/scripts/ci-gate.sh nwrt/scripts/clean-logs.sh nwrt/scripts/consolidate-logs.py nwrt/scripts/check-principles.py nwrt/docs/修复日志-全量合并-R1-R179.md'
for f in $CHANGED; do cp -f "$SRC/$f" "$f"; done
echo "[覆盖] R182 已覆盖（10 文件：首页介绍找回 + 固定清单护栏）"
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
python3 nwrt/scripts/consolidate-logs.py --check .
sh nwrt/scripts/clean-logs.sh
