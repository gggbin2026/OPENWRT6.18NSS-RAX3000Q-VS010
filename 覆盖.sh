#!/bin/sh
# rax3000q-6.18-R194 累积补丁覆盖：sh 覆盖.sh <固件仓根目录>
set -eu
SRC=$(cd "$(dirname "$0")" && pwd); D=${1:-.}; cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
CHANGED="nwrt/scripts/ci/ztjm-prefetch-api.py .github/workflows/build.yml CHECKSUMS.sha256 README.md VS010-6.18-配置清单-R179.md VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt ci-gate.sh nwrt/.github/workflows/build.yml nwrt/board/README.md nwrt/board/cmcc_mr3000d-ci/板级摘要.md nwrt/board/cmcc_rax3000q/板级摘要.md nwrt/board/cucc_vs010/板级摘要.md nwrt/docs/修复日志-全量合并-R1-R179.md nwrt/scripts/board-fallback.sh nwrt/scripts/ci-gate.sh nwrt/scripts/ci/inject-bdf.sh nwrt/scripts/ci/inject-dts.sh nwrt/scripts/ci/inject-pinned-upstream.sh"
for f in $CHANGED; do mkdir -p "$(dirname "$f")"; cp -f "$SRC/$f" "$f"; done
chmod +x nwrt/scripts/ci/ztjm-install-suite.sh nwrt/scripts/ci/ztjm-fetch-apk.sh 2>/dev/null || true
while IFS= read -r f; do [ -n "$f" ] && rm -f "$f"; done < "$SRC/删除清单-R194.txt"
echo "[覆盖] R194 已覆盖（18 文件）+ 删除 0 个非固件资产：板级全强制读本仓 + 修#38"
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
python3 nwrt/scripts/consolidate-logs.py --check .
sh nwrt/scripts/clean-logs.sh
