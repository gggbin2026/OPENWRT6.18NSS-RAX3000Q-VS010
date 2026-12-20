#!/bin/sh
# VS010-6.18-R186 · 编译期把 LED 策略两份模板落进 openwrt/files/ + rc.d 链接
# 只 3 个落地物：init.d(一次性) + hotplug.d/net(事件驱动) + S98 链接。
# 不注入任何其它 files 层配置/主题/界面/开机脚本（R183 干净精简口径不变）。
set -eu
WS=${1:-${GITHUB_WORKSPACE:-$(pwd)}}
TREE="$WS/openwrt"; SRC="$WS/nwrt/scripts/ci"; F="$TREE/files"
[ -d "$TREE" ] || { echo "::error::R186 编译树 $TREE 不存在"; exit 1; }
for f in led-wifi.initd led-wifi.hotplug; do
  [ -s "$SRC/$f" ] || { echo "::error::R186 本仓缺 LED 模板 $f"; exit 1; }
done
mkdir -p "$F/etc/init.d" "$F/etc/hotplug.d/net" "$F/etc/rc.d"
cp "$SRC/led-wifi.initd"   "$F/etc/init.d/nwrt-led-wifi"
cp "$SRC/led-wifi.hotplug" "$F/etc/hotplug.d/net/90-nwrt-led-wifi"
chmod 755 "$F/etc/init.d/nwrt-led-wifi" "$F/etc/hotplug.d/net/90-nwrt-led-wifi"
ln -sfn ../init.d/nwrt-led-wifi "$F/etc/rc.d/S98nwrt-led-wifi"
# 静态护栏：模板里不许有任何开机周期闪 / 常驻守护痕迹
for f in "$SRC/led-wifi.initd" "$SRC/led-wifi.hotplug"; do
  # 只扫代码行：注释里说明历史守护名 / diag.sh 的 timer blink 不算违规
  code=$(grep -v '^[[:space:]]*#' "$f")
  for bad in 'nwrt-led-traffic' 'heartbeat' 'echo timer' 'blink' 'sleep ' '>/dev/null 2>&1 &'; do
    printf '%s\n' "$code" | grep -qF "$bad" && { echo "::error::R186 LED 模板代码行含禁止项 '$bad'（会开机闪/常驻）"; exit 1; } || true
  done
done
grep -q 'USE_PROCD=0' "$SRC/led-wifi.initd" || { echo "::error::R186 initd 不是一次性"; exit 1; }
grep -q 'echo 0 > "$R/link"' "$SRC/led-wifi.initd" || { echo "::error::R186 缺 link=0（插线会闪）"; exit 1; }
echo "[led] R186 PASS：开机静态绿 + 仅真实 WiFi 收发包闪黄（内核 netdev，零常驻）"
