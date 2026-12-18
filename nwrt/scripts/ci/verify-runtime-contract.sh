#!/bin/sh
# R169 · 主题/界面/实时数据/配置 编译期契约核验（主题落地后跑）
set -eu
WS=${GITHUB_WORKSPACE:-$(pwd)}
R="$WS/openwrt/files"
Z="$R/www/luci-static/ztjm"
[ -s "$Z/cascade.css" ] || { echo "::error::ZTJM 主题 CSS 不在（白屏风险）"; exit 1; }
[ -s "$Z/ztjm.js" ] || { echo "::error::ZTJM 界面 JS 不在（实时数据无前端）"; exit 1; }
[ -s "$R/www/cgi-bin/ztjm-data" ] || { echo "::error::ZTJM 实时数据 CGI 不在（数字全是 --）"; exit 1; }
[ -s "$R/etc/ztjm-release" ] || { echo "::error::内核/大小标识 /etc/ztjm-release 不在"; exit 1; }
[ -s "$Z/.ztjm-kernel" ] || { echo "::error::主题级内核/大小标识不在"; exit 1; }
grep -q 'ZTJM_KERNEL=6.18' "$R/etc/ztjm-release" || { echo "::error::内核标识不是 6.18"; exit 1; }
grep -q '172.10.10.241' "$R/etc/config/network" || { echo "::error::默认管理IP不是172.10.10.241"; exit 1; }
grep -q 'Asia/Shanghai' "$R/etc/config/system" || { echo "::error::时区不是Asia/Shanghai"; exit 1; }
grep -q "172.10.10.254" "$R/etc/config/system" || { echo "::error::NTP客户端172.10.10.254不在"; exit 1; }
grep -q '/luci-static/ztjm' "$R/etc/config/luci" || { echo "::error::默认主题不是/luci-static/ztjm"; exit 1; }
BAD=$(find "$Z" -maxdepth 1 -name '*.htm' ! -name 'login.htm' | head -1)
[ -z "$BAD" ] || { echo "::error::6.18 混入业务htm($BAD)会白屏"; exit 1; }
echo "[R169] ✅ 主题/界面/实时数据/配置契约 PASS (kernel=6.18 ip=172.10.10.241)"
