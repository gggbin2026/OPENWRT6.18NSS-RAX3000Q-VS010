#!/bin/sh
# ZTJM 主题落地：优先仓内自带包(nwrt/vendor/ztjm-theme)，零联网；ZTJM_MODE=live 才联网拉最新
# 对接约定(主题仓R190)：编译进固件不装 30-luci-theme-ztjm-standalone(不写mediaurlbase)，由固件侧luci-fix设
set -eu
OWD="$(pwd)"
ROOT="$OWD"; [ -d "$ROOT/openwrt" ] && ROOT="$ROOT/openwrt"
VENDOR="$(cd "$(dirname "$0")/../../.." && pwd)/nwrt/vendor/ztjm-theme"
[ -d "$VENDOR/resources-6.18" ] || VENDOR="$ROOT/../nwrt/vendor/ztjm-theme"
DEST="$ROOT/files/www/luci-static/ztjm"
KVER="${KVER:-}"
[ -n "$KVER" ] || KVER="$(sed -n 's/^LINUX_VERSION[:= ]*\([0-9]*\.[0-9]*\).*/\1/p' "$ROOT/Makefile" 2>/dev/null | head -1)"
case "$KVER" in 5.*) FAM=5.4 ;; 6.*) FAM=6.18 ;; *) FAM=6.18; echo "[ztjm] 警告:内核'$KVER'无法识别,默认6.18" ;; esac
mkdir -p "$DEST"

if [ "${ZTJM_MODE:-vendor}" = "live" ]; then
  echo "[ztjm] live模式:联网拉最新 resources-$FAM"
  T="$(mktemp -d)"; B=""
  for b in main; do curl -fsSL --max-time 120 -o "$T/t.tgz" "https://github.com/gggbin2026/AP-WDS-ZTJM/archive/refs/heads/$b.tar.gz" && break; done
  if [ -s "$T/t.tgz" ] && tar xzf "$T/t.tgz" -C "$T" 2>/dev/null; then
    B="$(find "$T" -maxdepth 2 -type d -name "resources-$FAM" 2>/dev/null | head -1)"
    [ -n "$B" ] && cp -r "$B/." "$DEST/" && echo "[ztjm] 联网取到 resources-$FAM"
  fi
  rm -rf "$T"
  [ -f "$DEST/cascade.css" ] || { echo "[ztjm] 联网失败,回退自带包"; cp -r "$VENDOR/resources-$FAM/." "$DEST/"; }
else
  echo "[ztjm] 用仓内自带包 resources-$FAM"
  cp -r "$VENDOR/resources-$FAM/." "$DEST/"
fi

if [ "$FAM" = "6.18" ]; then
  find "$DEST" -maxdepth 1 -name '*.htm' ! -name 'login.htm' -delete; FMT=apk
else
  find "$DEST" -maxdepth 1 -name '*.ut' -delete; FMT=ipk
fi
[ -f "$DEST/cascade.css" ] || { echo "::error::[ztjm] cascade.css缺失,主题不完整"; exit 1; }
[ -f "$DEST/login.htm" ] || echo "::warning::[ztjm] login.htm缺失,登录页可能异常"
if [ "$FAM" = "6.18" ]; then
  BAD="$(find "$DEST" -maxdepth 1 -name '*.htm' ! -name 'login.htm' | head -1)"
  [ -z "$BAD" ] || { echo "::error::[ztjm] 6.18混入Lua模板$BAD,会白屏"; exit 1; }
fi
SZ="$(du -sk "$DEST"|cut -f1)"; NB="$(du -sb "$DEST"|cut -f1)"; NF="$(find "$DEST" -type f|wc -l)"
V="$(cat "$ROOT/../nwrt/VERSION" 2>/dev/null||echo R164)"
{ echo "ZTJM_KERNEL=$FAM"; echo "ZTJM_LINUX_FULL=${KVER}"; echo "ZTJM_PKG_FMT=$FMT"
  echo "ZTJM_THEME_SIZE_KB=$SZ"; echo "ZTJM_THEME_SIZE_BYTES=$NB"; echo "ZTJM_THEME_FILES=$NF"
  echo "ZTJM_THEME_VER=1.0.1"; echo "ZTJM_FIRMWARE_VARIANT=VS010-6.18-$V"
  echo "ZTJM_SOURCE=${ZTJM_MODE:-vendor}"; echo "ZTJM_NOTE=不写mediaurlbase,由luci-fix设"
} > "$DEST/.ztjm-kernel"
mkdir -p "$ROOT/files/etc"; cp "$DEST/.ztjm-kernel" "$ROOT/files/etc/ztjm-release"
echo "[ztjm] ✅ 已就位:$DEST (kernel=$FAM fmt=$FMT size=${SZ}KB files=$NF src=${ZTJM_MODE:-vendor})"
