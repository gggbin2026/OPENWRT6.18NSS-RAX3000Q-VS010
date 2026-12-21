#!/bin/sh
# rax3000q-6.18-R198 累积补丁覆盖：sh 覆盖.sh <固件仓根目录>
# 🔴 本脚本与包内元数据文件【不要】传进仓根（#40/#41 上传误传过）。
set -eu
SRC=$(cd "$(dirname "$0")" && pwd); D=${1:-.}; cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
cat > "$SRC/.r198_changed" <<'EOF'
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
while IFS= read -r f; do [ -n "$f" ] && { mkdir -p "$(dirname "$f")"; cp -f "$SRC/$f" "$f"; }; done < "$SRC/.r198_changed"
chmod +x nwrt/scripts/ci/ztjm-apk-extract-shim.py nwrt/scripts/ci/ztjm-install-suite.sh nwrt/scripts/ci/ztjm-fetch-apk.sh 2>/dev/null || true
while IFS= read -r f; do [ -n "$f" ] && rm -f "$f"; done < "$SRC/删除清单-R198.txt"
rm -f "$SRC/.r198_changed"
echo "[覆盖] R198 已覆盖（9 文件）+ 删 6 个误传碎片：锚点 R347 / 命名 R198 / CHECKSUMS 重算"
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
python3 nwrt/scripts/consolidate-logs.py --check .
sh nwrt/scripts/clean-logs.sh
