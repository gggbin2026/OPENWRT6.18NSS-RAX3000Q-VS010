#!/bin/sh
# VS010-6.18 R181 累积补丁覆盖：sh 覆盖.sh <固件仓根目录>
set -eu
SRC=$(cd "$(dirname "$0")" && pwd); D=${1:-.}; cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
CHANGED='CHECKSUMS.sha256 VS010-6.18-配置清单-R179.md VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt ci-gate.sh nwrt/docs/修复日志-全量合并-R1-R179.md nwrt/scripts/ci-gate.sh nwrt/scripts/ci/assemble-config.sh .github/workflows/build.yml nwrt/.github/workflows/build.yml'
for f in $CHANGED; do cp -f "$SRC/$f" "$f"; done
echo "[覆盖] R181 累积补丁已覆盖到 $D（9 文件）"
chmod +x nwrt/scripts/ci/*.sh nwrt/scripts/*.sh 2>/dev/null || true
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
python3 nwrt/scripts/consolidate-logs.py --check .
sh nwrt/scripts/clean-logs.sh
