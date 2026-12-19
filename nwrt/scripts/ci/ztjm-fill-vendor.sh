#!/bin/sh
# R172 · 参考 5.4 仓 R196「仓内全量补齐」：只补缺、不覆盖在线拉到的新版
# 主题来源链路（5.4 运行方式）：
#   主路径 Release 3 个 apk 解包（ztjm-fetch-apk.sh） → 失败/files 层兜底
#   本步：仓内 vendor 全量 + files 预置层补齐缺项 → 断言 → 必不白屏、必有实时数据
set -u
WS="${GITHUB_WORKSPACE:-$(pwd)}"
FILES="$WS/openwrt/files"
V="$WS/nwrt/vendor/ztjm-theme/resources-6.18"
PRE="$WS/nwrt/files"
Z="$FILES/www/luci-static/ztjm"
say(){ echo "[ztjm-fill] $*"; }
mkdir -p "$Z" "$FILES/www/ztjm" "$FILES/www/www/cgi-bin"
fill(){
  s="$1"; d="$FILES/$2"
  [ -s "$d" ] && return 0
  [ -f "$s" ] || return 0
  mkdir -p "$(dirname "$d")"; cp -f "$s" "$d" 2>/dev/null || return 0
  say "补齐 $2"; return 0
}
# ① 仓内 vendor 主题全量（6.18 平铺布局：css/js/ut/login）
for f in cascade.css ztjm.js login.htm admin.ut ap.ut wds.ut \
         nwrt-hw.css nwrt-hw.js nwrt-page.css nwrt-page.js; do
  fill "$V/$f" "www/luci-static/ztjm/$f"
done
fill "$V/cascade.css" "www/luci-static/ztjm/css/cascade.css"
fill "$V/ztjm.js"     "www/luci-static/ztjm/js/ztjm.js"
# ② 静态界面页（/www/ztjm/<mode>.htm，uhttpd 直吐纯 HTML，零模板引擎）
for q in ap wds admin; do fill "$PRE/www/ztjm/$q.htm" "www/ztjm/$q.htm"; done
fill "$PRE/www/ztjm.html" "www/ztjm.html"
# ③ 取数转发层（ztjm.js 硬编码 /www/cgi-bin/ztjm-data 的 URL 兼容）
fill "$PRE/www/www/cgi-bin/ztjm-data" "www/www/cgi-bin/ztjm-data"
[ -s "$FILES/www/www/cgi-bin/ztjm-data" ] && chmod 755 "$FILES/www/www/cgi-bin/ztjm-data" 2>/dev/null || true
# ③之二 R178 · 安装包必件从预置层补齐（apk/raw 两路都失败时也不缺件）
# 实时数据 CGI 也列入补齐：API/CDN 全失败时 fetch-apk 走 except 回退，没执行 CGI 落地
fill "$PRE/www/cgi-bin/ztjm-data" "www/cgi-bin/ztjm-data"
[ -s "$FILES/www/cgi-bin/ztjm-data" ] && chmod 755 "$FILES/www/cgi-bin/ztjm-data" 2>/dev/null || true
for qe in usr/sbin/ztjm-role usr/sbin/ztjm-update usr/libexec/rpcd/ztjm \
          usr/lib/rpcd/acl.d/ztjm.json usr/lib/ztjm/ztjm-role.js \
          usr/share/luci/menu.d/ztjm-role.json www/cgi-bin/ztjm-role etc/config/ztjm \
          etc/init.d/ztjm-role etc/uci-defaults/30_ztjm-role \
          etc/uci-defaults/31_ztjm-plugin-policy etc/ztjm/plugin-policy-6.18.conf \
          usr/lib/ztjm/policy/plugin-policy-6.18.conf etc/uci-defaults/32_ztjm-version-adapt \
          etc/ztjm/version-adapt-matrix.conf lib/upgrade/keep.d/ztjm \
          etc/ztjm/i18n/zh-cn.json usr/share/luci/menu.d/ztjm-zh-cn.json \
          etc/uci-defaults/30_ztjm-rpcd; do
  fill "$PRE/$qe" "$qe"
done
for qe in usr/sbin/ztjm-role usr/sbin/ztjm-update usr/libexec/rpcd/ztjm \
          www/cgi-bin/ztjm-role etc/init.d/ztjm-role \
          etc/uci-defaults/30_ztjm-role etc/uci-defaults/31_ztjm-plugin-policy; do
  [ -s "$FILES/$qe" ] && chmod 755 "$FILES/$qe" 2>/dev/null || true
done
# ④ 标识最小兜底（不覆盖 vendor 同步脚本写好的详细版）
[ -s "$FILES/etc/ztjm-release" ] || { mkdir -p "$FILES/etc"; printf 'ZTJM_KERNEL=6.18\nZTJM_PKG_FMT=apk\nZTJM_THEME_RES=resources-6.18\n' > "$FILES/etc/ztjm-release"; say "补 /etc/ztjm-release"; }
[ -s "$Z/.ztjm-kernel" ] || printf 'ZTJM_KERNEL=6.18\nZTJM_LINUX_FULL=6.18.64\nZTJM_PKG_FMT=apk\n' > "$Z/.ztjm-kernel"
# ⑤ 防白屏护栏：6.18 主题目录不许混业务 .htm（login.htm 例外）
for e in "$Z"/*.htm; do
  [ -e "$e" ] || continue
  case "$(basename "$e")" in login.htm) continue ;; esac
  rm -f "$e"; say "删 6.18 业务 htm（防白屏）: $(basename "$e")"
done
# ⑥ 断言（参考 5.4 ZTJM_REQUIRED=1 防白屏/防空壳，默认判红拒编）
MISS=0
for q in 'www/luci-static/ztjm/cascade.css' 'www/luci-static/ztjm/ztjm.js' \
         'www/luci-static/ztjm/css/cascade.css' 'www/luci-static/ztjm/js/ztjm.js' \
         'www/luci-static/ztjm/ap.ut' 'www/luci-static/ztjm/wds.ut' 'www/luci-static/ztjm/admin.ut' \
         'www/luci-static/ztjm/login.htm' 'www/ztjm/ap.htm' 'www/ztjm/wds.htm' 'www/ztjm/admin.htm' \
         'www/cgi-bin/ztjm-data' 'www/www/cgi-bin/ztjm-data' 'www/ztjm.html' 'etc/ztjm-release' \
         'usr/sbin/ztjm-role' 'usr/sbin/ztjm-update' 'www/cgi-bin/ztjm-role' \
         'etc/uci-defaults/31_ztjm-plugin-policy' 'usr/lib/ztjm/policy/plugin-policy-6.18.conf' \
         'etc/uci-defaults/32_ztjm-version-adapt' 'etc/ztjm/i18n/zh-cn.json' \
         'usr/share/luci/menu.d/ztjm-zh-cn.json' 'etc/uci-defaults/30_ztjm-rpcd'; do
  [ -s "$FILES/$q" ] || { echo "::error::[ztjm-fill] 缺 $q"; MISS=$((MISS+1)); }
done
if [ "$MISS" -gt 0 ]; then
  if [ "${ZTJM_REQUIRED:-1}" = 1 ]; then echo "::error::[ztjm-fill] 补齐后仍缺 $MISS 项，拒编（防白屏/防空壳）"; exit 1; fi
  say "⚠ 缺 $MISS 项，ZTJM_REQUIRED≠1 仅警告继续"; exit 0
fi
say "✅ 主题+界面+实时数据（含转发层）已补齐，只补缺未覆盖在线新版"

# ⑦ R177 · 不静默刷旧版：preflight 确认最新 + 要求最新时，落地来源必须是 apk 且 tag 一致
if [ "${ZTJM_REQUIRE_LATEST:-1}" = 1 ] && [ "${ZTJM_LATEST_OK:-0}" = 1 ]; then
  grep -qE 'ZTJM_PKG_SRC=(apk|raw-tag)' "$FILES/etc/ztjm-release" \
    || { echo "::error::[ztjm-fill] 已确认主题仓有最新包，但本轮落地来源不是 apk/raw-tag 缓存，拒绝刷旧版"; exit 1; }
  V="$(sed -n 's/^ZTJM_PKG_TAG=//p' "$FILES/etc/ztjm-release" | head -1)"
  [ "$V" = "${ZTJM_LATEST_TAG:-}" ] \
    || { echo "::error::[ztjm-fill] 落地 tag '$V' 与 preflight 核验的 '${ZTJM_LATEST_TAG:-}' 不一致"; exit 1; }
  say "✅ 版本核验：本轮固件锁定主题仓最新 $V（preflight 已核验）"
fi
