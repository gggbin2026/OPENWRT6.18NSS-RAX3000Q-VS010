#!/bin/sh
# ztjm 主题 - 固件仓编译期浅克隆拉取（按内核取对应分支/目录）
# 用法: KERNEL=6.18 BRANCH=6.18 DEST=openwrt/package/luci-theme-ap-wds-ztjm/root/www/luci-static/ztjm \
#       sh ztjm-fetch-by-kernel.sh.example
# 设计: 绕开 feeds 布局问题, 直取 resources-<内核>/ 落到静态目录; 不依赖仓根 Makefile 位置
set -e

REPO="${REPO:-https://github.com/your/luci-theme-ap-wds-ztjm.git}"
KERNEL="${KERNEL:-6.18}"          # 6.18 或 5.4
BRANCH="${BRANCH:-$KERNEL}"       # 分支名默认同内核号; 取不到退回 main
DEST="${DEST:-openwrt/package/luci-theme-ap-wds-ztjm/root/www/luci-static/ztjm}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "[ztjm] 目标内核=$KERNEL 分支=$BRANCH -> $DEST"

clone() {  # $1=ref
  git clone --depth 1 -b "$1" "$REPO" "$TMP/src" >/dev/null 2>&1
}

if ! clone "$BRANCH"; then
  echo "[ztjm] 分支 $BRANCH 不存在, 退回 main 的 resources-$KERNEL/"
  clone main || { echo "[ztjm] 拉取失败(main 也不可用)"; exit 1; }
fi

SRC="$TMP/src/resources-$KERNEL"
[ -d "$SRC" ] || { echo "[ztjm] 致命: 仓内无 resources-$KERNEL/ 目录, 拒绝安装(防白屏/防旧ubnt)"; exit 1; }

# 断言: 6.18 目录不得有业务 .htm(Lua 残留); login.htm 为两内核共用, 放行
if [ "$KERNEL" = "6.18" ]; then
  for f in "$SRC"/*.htm; do
    [ -e "$f" ] || continue
    b="$(basename "$f")"
    [ "$b" = "login.htm" ] && continue
    echo "[ztjm] 致命: 6.18 目录发现 Lua 模板残留 $b, 拒绝(会白屏)"; exit 1
  done
  ls "$SRC"/*.ut >/dev/null 2>&1 || echo "[ztjm] 警告: 6.18 目录未见 .ut 业务模板"
fi

# 断言: 5.4 目录不得混入 ucode .ut
if [ "$KERNEL" = "5.4" ]; then
  for f in "$SRC"/*.ut; do
    [ -e "$f" ] || continue
    echo "[ztjm] 致命: 5.4 目录发现 ucode 模板 $(basename "$f"), 拒绝"; exit 1
  done
fi

mkdir -p "$DEST"
cp -a "$SRC/." "$DEST/"
echo "[ztjm] 已落地 $(ls "$DEST" | wc -l) 项到 $DEST"
echo "[ztjm] 完成. mediaurlbase 由固件侧 luci-fix 设置, 本脚本不改 UCI"
