#!/bin/sh
# rax3000q-6.18-R201 累积补丁覆盖：sh 覆盖.sh <固件仓根目录>
# 🔴 本脚本与包内元数据文件【不要】传进仓根（#40~#43 上传误传过）。
set -eu
SRC=$(cd "$(dirname "$0")" && pwd); D=${1:-.}; cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
cat > "$SRC/.r201_changed" <<'EOF'
.github/workflows/build.yml
CHECKSUMS.sha256
README.md
VS010-6.18-配置清单-R179.md
VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt
ci-gate.sh
nwrt/.github/workflows/build.yml
nwrt/config/common.seed
nwrt/config/flyfish-6.18-nss.seed
nwrt/config/gen-config.sh
nwrt/config/wds-ap.fragment
nwrt/docs/修复日志-全量合并-R1-R179.md
nwrt/scripts/ci-gate.sh
EOF
while IFS= read -r f; do [ -n "$f" ] && { mkdir -p "$(dirname "$f")"; cp -f "$SRC/$f" "$f"; }; done < "$SRC/.r201_changed"
chmod +x nwrt/scripts/ci/ztjm-apk-extract-shim.py nwrt/scripts/ci/ztjm-install-suite.sh nwrt/scripts/ci/ztjm-fetch-apk.sh 2>/dev/null || true
if [ -s "$SRC/删除清单-R201.txt" ]; then while IFS= read -r f; do [ -n "$f" ] && rm -f "$f"; done < "$SRC/删除清单-R201.txt"; fi
rm -f "$SRC/.r201_changed"
echo "[覆盖] R201 已覆盖（13 文件）+ 删 0 个误传碎片：断 luci 元包 / 白名单"
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
python3 nwrt/scripts/consolidate-logs.py --check .
sh nwrt/scripts/clean-logs.sh
