#!/bin/sh
# rax3000q-25.12-6.18.64-R211 补丁覆盖（修 #48）：sh 覆盖.sh <固件仓根目录>
# 🔴 本脚本与包内元数据文件【不要】传进仓根。
set -eu
SRC=$(cd "$(dirname "$0")" && pwd); D=${1:-.}; cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
cat > "$SRC/.r211_changed" <<'EOF'
.github/workflows/build.yml
CHECKSUMS.sha256
README.md
VS010-6.18-配置清单-R179.md
VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt
ci-gate.sh
nwrt/.github/workflows/build.yml
nwrt/docs/修复日志-全量合并-R1-R179.md
nwrt/scripts/ci-gate.sh
EOF
while IFS= read -r f; do [ -n "$f" ] && { mkdir -p "$(dirname "$f")"; cp -f "$SRC/$f" "$f"; }; done < "$SRC/.r211_changed"
while IFS= read -r f; do [ -n "$f" ] && rm -f "$f"; done < "$SRC/删除清单-R211.txt"
rm -f "$SRC/.r211_changed"
echo "[覆盖] R211 已覆盖（9 文件）+ 删 5 个误传碎片：修 #48 回读步读尚未生成的 .config"
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
python3 nwrt/scripts/consolidate-logs.py --check .
sh nwrt/scripts/clean-logs.sh
