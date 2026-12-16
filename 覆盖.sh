#!/bin/sh
# 用法: sh 覆盖.sh <固件仓根目录>
D="${1:-.}"; S="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$D/nwrt/vendor/ztjm-theme" "$D/nwrt/scripts/ci"
cp -r "$S/nwrt/vendor/ztjm-theme/." "$D/nwrt/vendor/ztjm-theme/"
cp "$S/nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh" "$D/nwrt/scripts/ci/"
[ -f "$S/nwrt/scripts/ci/ztjm-fetch-by-kernel.sh" ] && cp "$S/nwrt/scripts/ci/ztjm-fetch-by-kernel.sh" "$D/nwrt/scripts/ci/"
chmod +x "$D/nwrt/scripts/ci/"*.sh
echo "✅ 已覆盖。主题资源自带在 nwrt/vendor/ztjm-theme/ (编译期零联网)"
