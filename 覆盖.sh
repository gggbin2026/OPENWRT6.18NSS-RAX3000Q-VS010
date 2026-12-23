#!/bin/sh
# rax3000q-25.12-6.18.64-R213 补丁覆盖（刷机复盘）：sh 覆盖.sh <固件仓根目录>
# 🔴 本脚本与包内元数据文件【不要】传进仓根。
set -eu
SRC=$(cd "$(dirname "$0")" && pwd); D=${1:-.}; cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
cat > "$SRC/.r213_changed" <<'EOF'
.github/workflows/build.yml
CHECKSUMS.sha256
README.md
README.wds-ap.md
UPSTREAM-SYNC.md
VS010-6.18-配置清单-R179.md
VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt
ci-gate.sh
nwrt/.github/workflows/build.yml
nwrt/docs/修复日志-全量合并-R1-R179.md
nwrt/scripts/ci-gate.sh
EOF
while IFS= read -r f; do [ -n "$f" ] && { mkdir -p "$(dirname "$f")"; cp -f "$SRC/$f" "$f"; }; done < "$SRC/.r213_changed"
while IFS= read -r f; do [ -n "$f" ] && rm -f "$f"; done < "$SRC/删除清单-R213.txt"
rm -f "$SRC/.r213_changed"
echo "[覆盖] R213 已覆盖（11 文件）+ 删 9 个误传碎片：factory.ubi 保留 / lan_proto 口径统一"
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
python3 nwrt/scripts/consolidate-logs.py --check .
sh nwrt/scripts/clean-logs.sh
