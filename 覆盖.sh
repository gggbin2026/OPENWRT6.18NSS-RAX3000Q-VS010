#!/bin/sh
# VS010-6.18 R186 累积补丁覆盖：sh 覆盖.sh <固件仓根目录>
set -eu
SRC=$(cd "$(dirname "$0")" && pwd); D=${1:-.}; cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
CHANGED="nwrt/scripts/ci/inject-led-wifi.sh nwrt/scripts/ci/led-wifi.hotplug nwrt/scripts/ci/led-wifi.initd .github/workflows/build.yml CHECKSUMS.sha256 VS010-6.18-配置清单-R179.md VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt ci-gate.sh nwrt/.github/workflows/build.yml nwrt/config/wds-ap.fragment nwrt/docs/修复日志-全量合并-R1-R179.md nwrt/scripts/ci-gate.sh"
for f in $CHANGED; do mkdir -p "$(dirname "$f")"; cp -f "$SRC/$f" "$f"; done
chmod +x nwrt/scripts/ci/inject-led-wifi.sh 2>/dev/null || true
echo "[覆盖] R186 已覆盖（12 文件：开机静态绿/有真实 WiFi 数据才闪黄）"
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
python3 nwrt/scripts/consolidate-logs.py --check .
sh nwrt/scripts/clean-logs.sh
