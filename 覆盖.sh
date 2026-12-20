#!/bin/sh
# VS010-6.18 R189 累积补丁覆盖：sh 覆盖.sh <固件仓根目录>
set -eu
SRC=$(cd "$(dirname "$0")" && pwd); D=${1:-.}; cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
CHANGED=".github/workflows/build.yml CHECKSUMS.sha256 VS010-6.18-配置清单-R179.md VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt ci-gate.sh nwrt/.github/workflows/build.yml nwrt/docs/修复日志-全量合并-R1-R179.md nwrt/scripts/ci-gate.sh nwrt/scripts/ci/inject-dts.sh"
for f in $CHANGED; do mkdir -p "$(dirname "$f")"; cp -f "$SRC/$f" "$f"; done
chmod +x nwrt/scripts/ci/ztjm-install-suite.sh nwrt/scripts/ci/ztjm-fetch-apk.sh 2>/dev/null || true
# 删 4 个补丁包文档碎片（包内产物误传仓根，非固件资产）
while IFS= read -r f; do [ -n "$f" ] && rm -f "$f"; done < "$SRC/删除清单-R189.txt"
echo "[覆盖] R189 已覆盖（9 文件）+ 删除 4 个碎片：build.yml 切 R329 单步接入 / ZTJM_STRICT=1"
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
python3 nwrt/scripts/consolidate-logs.py --check .
sh nwrt/scripts/clean-logs.sh
