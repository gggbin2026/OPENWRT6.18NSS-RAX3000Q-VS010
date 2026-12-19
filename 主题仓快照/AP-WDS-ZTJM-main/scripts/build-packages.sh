#!/bin/sh
# 本地自检 + 出包引导。真包需 SDK；无 SDK 只做语法与口径自检。
set -u
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
say(){ printf '[ztjm] %s\n' "$*"; }
say "版本: $(cat "$ROOT/VERSION" 2>/dev/null)"
say "[1/3] 语法自检"
sh -n "$ROOT/package/ztjm-rpcd/files/usr/bin/ztjm-data.sh" && say "  ztjm-data.sh OK"
say "[2/3] 写死实测值扫描"
if grep -rnE '(1200|2400|1000)[[:space:]]*Mbps|-[0-9]{2}[[:space:]]*dBm' "$ROOT/package" 2>/dev/null | grep -v 'data-k\|禁止\|不假设'; then
  say "  [ERR] 有写死值"; else say "  OK"; fi
say "[3/3] 出真包请在 SDK 内执行:"
say "  5.4: make -C <5.4-SDK> package/luci-theme-ap-wds-ztjm/compile package/ztjm-rpcd/compile"
say "  6.18: make -C <6.18-SDK> package/luci-theme-ap-wds-ztjm/compile package/ztjm-rpcd/compile"
