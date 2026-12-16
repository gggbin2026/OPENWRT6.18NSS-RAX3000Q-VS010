#!/bin/sh
# 最小改动覆盖：只更新 4 个编译代码文件，绝不删 board/UBOOT/vendor/files*/docs
set -eu
REPO="${1:-.}"; H=$(dirname "$0")
[ -d "$REPO/nwrt" ] || { echo "✗ $REPO 下没找到 nwrt/，请在固件仓根目录执行"; exit 1; }
cp "$H/.github/workflows/build.yml"             "$REPO/.github/workflows/build.yml"
cp "$H/nwrt/scripts/ci/assemble-config.sh"      "$REPO/nwrt/scripts/ci/"
cp "$H/nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh" "$REPO/nwrt/scripts/ci/"
cp "$H/nwrt/config/gen-config.sh"               "$REPO/nwrt/config/"
mkdir -p "$REPO/nwrt/files/etc"
cp "$H/nwrt/files/etc/ztjm-release"             "$REPO/nwrt/files/etc/" 2>/dev/null || true
chmod +x "$REPO/nwrt/scripts/ci/"*.sh
echo "✅ 已更新 4 个编译代码文件；板级/UBOOT/vendor/files*/docs 未动"
echo "下一步： bash $REPO/nwrt/scripts/ci-gate.sh   然后  git add -A && commit && push"
