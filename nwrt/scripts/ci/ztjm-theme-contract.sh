#!/bin/sh
# R174 主题契约校验：ztjm 目录存在就按 ztjm 断言，不存在就 SKIP（由 ztjm-fill-vendor.sh 兜底，不回落旧 UBNT 皮）
# 用法: ztjm-theme-contract.sh [DIR] [KERNEL_VER]
D="${1:-${ZTJM_DIR:-openwrt/files/www/luci-static/ztjm}}"
KVER="${2:-${KERNEL_VER:-6.18}}"

if [ ! -d "$D" ]; then
  echo "主题契约 SKIP（无 ztjm 目录，由 ztjm-fill-vendor.sh 补齐）"
  exit 0
fi
# 目录存在但是空的 = 没装主题，不算错
if [ -z "$(ls -A "$D" 2>/dev/null)" ]; then
  echo "主题契约 SKIP（ztjm 目录为空，由 ztjm-fill-vendor.sh 补齐）"
  exit 0
fi

case "$KVER" in
  6|6.*) NEED="cascade.css login.htm ap.ut wds.ut"; BADGLOB='*.lua' ;;
  5|5.*) NEED="cascade.css login.htm ap.htm wds.htm"; BADGLOB='*.ut' ;;
  *) echo "主题契约 SKIP（未知内核 $KVER）"; exit 0 ;;
esac

rc=0
for f in $NEED; do
  if [ ! -f "$D/$f" ]; then echo "主题契约 FAIL 缺必需文件 $f"; rc=1; fi
done

# 防白屏：6.18 不该有 Lua 模板；5.4 不该有 ucode 模板
hit=""
for f in "$D"/$BADGLOB; do
  [ -f "$f" ] || continue
  hit="$hit $(basename "$f")"
done
if [ -n "$hit" ]; then
  echo "主题契约 FAIL 混入异内核模板:$hit（必然白屏）"
  rc=1
fi

if [ ! -f "$D/.ztjm-build" ]; then
  echo "::warning::[ztjm] 无 .ztjm-build 留痕（非本次拉取装入？）"
else
  echo "主题契约 来源: $(sed -n 's/^commit=//p' "$D/.ztjm-build" 2>/dev/null) / $(sed -n 's/^family=//p' "$D/.ztjm-build" 2>/dev/null)"
fi

if [ "$rc" = 0 ]; then echo "主题契约 PASS（内核=$KVER）"; fi
exit $rc
