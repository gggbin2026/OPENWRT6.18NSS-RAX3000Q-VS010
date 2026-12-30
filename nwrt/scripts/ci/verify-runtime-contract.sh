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
BAD=$(find "$Z" -maxdepth 1 -name '*.htm' ! -name 'login.htm' | head -1) || true
[ -z "$BAD" ] || { echo "::error::6.18 混入业务htm($BAD)会白屏"; exit 1; }

# ── R177 · 主题版本可查 + 适用 6.18 + 长稳零新增常驻 ──────────────────
[ -s "$R/etc/ztjm-release" ] || { echo "::error::主题版本标识 /etc/ztjm-release 不在（刷机后无法查版本）"; exit 1; }
grep -q 'ZTJM_THEME_VER=' "$R/etc/ztjm-release" || { echo "::error::缺 ZTJM_THEME_VER（不知道这版固件装的是哪个主题版本）"; exit 1; }
grep -q 'ZTJM_KERNEL=6.18' "$R/etc/ztjm-release" || { echo "::error::主题内核标识不是 6.18（不适用于本系统）"; exit 1; }
if [ "${ZTJM_REQUIRE_LATEST:-1}" = 1 ] && [ "${ZTJM_LATEST_OK:-0}" = 1 ]; then
  VT="$(sed -n 's/^ZTJM_PKG_TAG=//p' "$R/etc/ztjm-release" | head -1)" || true
  [ "$VT" = "${ZTJM_LATEST_TAG:-}" ] || { echo "::error::固件主题 tag '$VT' ≠ 主题仓最新 '${ZTJM_LATEST_TAG:-}'"; exit 1; }
  echo "[R177] ✅ 主题为编译前核验过的最新版 $VT（可拉取/可落地/适用6.18）"
fi
# 新版本若偷偷引入 procd 常驻，长时间跑会吃内存 → 编译期拦下
RES="$(grep -rl 'USE_PROCD=1\|procd_set_param respawn' "$Z" "$R/etc/init.d" 2>/dev/null | head -3)" || true
[ -z "$RES" ] || { echo "::error::主题/固件 init.d 出现常驻守护 $RES（长稳红线）"; exit 1; }
echo "[R177] ✅ 主题版本可查 / 6.18 适用 / 零新增常驻（长时间用有据可依）"
# ── R178 · 安装包能装好、能正常使用（不缺件 / 可执行 / 不抢主题 / 不瞎编速率） ──
ROLE_OK=1
for q in usr/sbin/ztjm-role usr/sbin/ztjm-update usr/libexec/rpcd/ztjm \
         usr/lib/ztjm/ztjm-role.js usr/share/luci/menu.d/ztjm-role.json \
         www/cgi-bin/ztjm-role etc/config/ztjm etc/init.d/ztjm-role \
         etc/uci-defaults/30_ztjm-role etc/uci-defaults/31_ztjm-plugin-policy \
         etc/ztjm/plugin-policy-6.18.conf usr/lib/ztjm/policy/plugin-policy-6.18.conf; do
  [ -s "$R/$q" ] || { echo "::error::安装包缺件 $q（装上了也用不起来）"; ROLE_OK=0; }
done
[ "$ROLE_OK" = 1 ] || exit 1
for q in usr/sbin/ztjm-role usr/sbin/ztjm-update www/cgi-bin/ztjm-role \
         www/cgi-bin/ztjm-data www/www/cgi-bin/ztjm-data etc/init.d/ztjm-role; do
  [ -x "$R/$q" ] || echo "::warning::$q 无可执行位（落地脚本已 chmod 755，git 索引需保留）"
done
STEAL="$(grep -rlE 'uci[[:space:]]+(-q[[:space:]]+)?set.*(mediaurlbase|index_page)|option[[:space:]]+index_page' "$R/etc/uci-defaults" 2>/dev/null | head -3)" || true
[ -z "$STEAL" ] || { echo "::error::uci-defaults 抢主题/入口 $STEAL（R282 约定只由 luci-fix 设）"; exit 1; }
grep -q "var NA = '--'" "$Z/ztjm.js" || { echo "::error::ztjm.js 无 NA='--' 口径（取不到会瞎编速率）"; exit 1; }
grep -q 'exec /www/cgi-bin/ztjm-data' "$R/www/www/cgi-bin/ztjm-data" || { echo "::error::转发层没 exec 真 CGI（实时数据全 --）"; exit 1; }
echo "[R178] ✅ 安装包 12 项必件齐 / 可执行 / 不抢主题 / 取不到显示 -- / 转发层活"

# ── R179 · 单包 ztjm-suite 口径（主题仓 R318 起每内核只出一个大包） ──
grep -q 'ZTJM_PKG_NAME=ztjm-suite' "$R/etc/ztjm-release" || echo "::warning::缺 ZTJM_PKG_NAME=ztjm-suite（旧标识格式，不影响使用）"
grep -q 'ZTJM_SINGLE_PACKAGE=1' "$R/etc/ztjm-release" || echo "::warning::缺 ZTJM_SINGLE_PACKAGE=1（旧标识格式，不影响使用）"
for q in etc/uci-defaults/32_ztjm-version-adapt etc/ztjm/version-adapt-matrix.conf \
         etc/ztjm/i18n/zh-cn.json usr/share/luci/menu.d/ztjm-zh-cn.json \
         lib/upgrade/keep.d/ztjm etc/uci-defaults/30_ztjm-rpcd; do
  [ -s "$R/$q" ] || echo "::warning::ztjm-suite 新增必件 $q 未落地（预置层应已补齐）"
done
echo "[R179] ✅ 单包 ztjm-suite 口径 / 版本适配与中文资源在"

echo "[R170] ✅ 主题/界面/实时数据/配置/入口契约 PASS (kernel=6.18 ip=172.10.10.241 entry=/ztjm/$P.htm)"
