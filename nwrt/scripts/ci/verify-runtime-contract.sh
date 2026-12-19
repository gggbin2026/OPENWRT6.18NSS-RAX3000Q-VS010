#!/bin/sh
# R170 · 主题/界面/实时数据/配置/入口 编译期契约核验（主题落地后跑）
set -eu
WS=${GITHUB_WORKSPACE:-$(pwd)}
R="$WS/openwrt/files"
Z="$R/www/luci-static/ztjm"
P=${NWRT_PROFILE:-ap}; case "$P" in wds|ap) ;; *) P=ap ;; esac
[ -s "$Z/cascade.css" ] || { echo "::error::ZTJM 主题 CSS 不在（白屏风险）"; exit 1; }
[ -s "$Z/ztjm.js" ] || { echo "::error::ZTJM 界面 JS 不在（实时数据无前端）"; exit 1; }
[ -s "$R/www/cgi-bin/ztjm-data" ] || { echo "::error::ZTJM 实时数据 CGI 不在（数字全是 --）"; exit 1; }
[ -s "$R/www/www/cgi-bin/ztjm-data" ] || { echo "::error::取数转发层不在（ztjm.js 的 /www/cgi-bin/ztjm-data 会 404，数字全是 --）"; exit 1; }
[ -s "$R/etc/ztjm-release" ] || { echo "::error::内核/大小标识 /etc/ztjm-release 不在"; exit 1; }
[ -s "$Z/.ztjm-kernel" ] || { echo "::error::主题级内核/大小标识不在"; exit 1; }
grep -q 'ZTJM_KERNEL=6.18' "$R/etc/ztjm-release" || { echo "::error::内核标识不是 6.18"; exit 1; }
grep -q '172.10.10.241' "$R/etc/config/network" || { echo "::error::默认管理IP不是172.10.10.241"; exit 1; }
grep -q 'Asia/Shanghai' "$R/etc/config/system" || { echo "::error::时区不是Asia/Shanghai"; exit 1; }
grep -q "172.10.10.254" "$R/etc/config/system" || { echo "::error::NTP客户端172.10.10.254不在"; exit 1; }
grep -q '/luci-static/ztjm' "$R/etc/config/luci" || { echo "::error::默认主题不是/luci-static/ztjm"; exit 1; }
# R170 入口链：uhttpd → ztjm.html → /ztjm/<profile>.htm（最新主题静态界面）
grep -qE "option[[:space:]]+index_page[[:space:]]+'ztjm.html'" "$R/etc/config/uhttpd" || { echo "::error::IP 根入口不是 ztjm.html"; exit 1; }
grep -q "index_page='ztjm.html'" "$R/etc/init.d/luci-fix" || { echo "::error::luci-fix 开机会把入口改回旧界面"; exit 1; }
grep -q 'luci.themes.ZTJM' "$R/etc/init.d/luci-fix" || { echo "::error::主题下拉没注册 ZTJM"; exit 1; }
[ -s "$R/www/ztjm.html" ] || { echo "::error::ZTJM 跳转页 ztjm.html 缺失"; exit 1; }
grep -q "/ztjm/$P.htm" "$R/www/ztjm.html" || { echo "::error::跳转页没烤成 $P 目标"; exit 1; }
! grep -q '__ZTJM_' "$R/www/ztjm.html" || { echo "::error::跳转页占位符没清"; exit 1; }
[ -s "$R/www/ztjm/$P.htm" ] || { echo "::error::最新主题界面 /ztjm/$P.htm 不在"; exit 1; }
[ -s "$Z/css/cascade.css" ] || { echo "::error::界面引用的 css/cascade.css 不在"; exit 1; }
[ -s "$Z/js/ztjm.js" ] || { echo "::error::界面引用的 js/ztjm.js 不在"; exit 1; }
BAD=$(find "$Z" -maxdepth 1 -name '*.htm' ! -name 'login.htm' | head -1)
[ -z "$BAD" ] || { echo "::error::6.18 混入业务htm($BAD)会白屏"; exit 1; }

# ── R177 · 主题版本可查 + 适用 6.18 + 长稳零新增常驻 ──────────────────
[ -s "$R/etc/ztjm-release" ] || { echo "::error::主题版本标识 /etc/ztjm-release 不在（刷机后无法查版本）"; exit 1; }
grep -q 'ZTJM_THEME_VER=' "$R/etc/ztjm-release" || { echo "::error::缺 ZTJM_THEME_VER（不知道这版固件装的是哪个主题版本）"; exit 1; }
grep -q 'ZTJM_KERNEL=6.18' "$R/etc/ztjm-release" || { echo "::error::主题内核标识不是 6.18（不适用于本系统）"; exit 1; }
if [ "${ZTJM_REQUIRE_LATEST:-1}" = 1 ] && [ "${ZTJM_LATEST_OK:-0}" = 1 ]; then
  VT="$(sed -n 's/^ZTJM_PKG_TAG=//p' "$R/etc/ztjm-release" | head -1)"
  [ "$VT" = "${ZTJM_LATEST_TAG:-}" ] || { echo "::error::固件主题 tag '$VT' ≠ 主题仓最新 '${ZTJM_LATEST_TAG:-}'"; exit 1; }
  echo "[R177] ✅ 主题为编译前核验过的最新版 $VT（可拉取/可落地/适用6.18）"
fi
# 新版本若偷偷引入 procd 常驻，长时间跑会吃内存 → 编译期拦下
RES="$(grep -rl 'USE_PROCD=1\|procd_set_param respawn' "$Z" "$R/etc/init.d" 2>/dev/null | head -3)"
[ -z "$RES" ] || { echo "::error::主题/固件 init.d 出现常驻守护 $RES（长稳红线）"; exit 1; }
echo "[R177] ✅ 主题版本可查 / 6.18 适用 / 零新增常驻（长时间用有据可依）"
echo "[R170] ✅ 主题/界面/实时数据/配置/入口契约 PASS (kernel=6.18 ip=172.10.10.241 entry=/ztjm/$P.htm)"
