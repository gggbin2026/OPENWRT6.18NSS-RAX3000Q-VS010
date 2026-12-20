#!/bin/bash
# ==========================================================================
# VS010-6.18-R104 · 编译前强制注入三机型 DTS
#
# 🔴 为什么必须有这个脚本：R86 起编译树是每次 checkout 的上游 FlyFish，
#    board-fallback.sh(R87 老口径) 是「上游已有 → 一致跳过 / 不一致只 warning
#    不覆盖」。所以【只把改好的 DTS 存进 nwrt/board/*/dts/ 永远不会生效】。
#    本脚本在 Checkout 之后、make 之前【强制覆盖】编译树 DTS，并做值断言。
#
# 🔴 R194 用户定调（怕上游老改动才存的）：三机型的 DTS / BDF / dtsi 全在本仓
#    `nwrt/board/<机型>/dts|bdf/` 与 `nwrt/board/shared/dtsi/`，**强制读咱自己的，
#    上游删不删、改不改，跟这没关系**。故本脚本：
#      ① 目标目录不存在 → mkdir -p 直接建，不再因上游改目录停编；
#      ② 3 份共享 dtsi 不存在/哈希漂移 → 从本仓 shared/dtsi 强制写回；
#      ③ 3 份 DTS 无条件 cp 本仓存档（上游红灯版/删了/改了都被盖掉）；
#      ④ 值断言只针对本仓存档落进编译树后的结果，不看上游原值。
#    内核 / 驱动 / NSS / caldata / 编译链配置仍以上游为准，不在本脚本覆盖范围内。
# ==========================================================================
set -eu
WS=${GITHUB_WORKSPACE:-$(pwd)}
TREE="$WS/openwrt"
BOARD="$WS/nwrt/board"
DST="$TREE/target/linux/qualcommax/dts"
# R194：上游目录改了/删了都自己建，绝不因上游形态停编（只认本仓存档）
mkdir -p "$DST"
# dtsi 三份：本仓 shared/dtsi 是唯一真值源，上游缺/漂移都强制写回
# （ipq5018.dtsi 来自内核源码树 arch/arm64/boot/dts/qcom/，不在本目录，不收不写）
for di in ipq5018-ess.dtsi ipq5018-nss.dtsi ipq5018-qcn6122.dtsi; do
  src="$BOARD/shared/dtsi/$di"; dst="$DST/$di"
  [ -s "$src" ] || { echo "::error::R194 本仓缺 dtsi 存档 $src"; exit 1; }
  a=$(sha256sum "$src" | cut -d' ' -f1)
  b=$(sha256sum "$dst" 2>/dev/null | cut -d' ' -f1 || echo missing)
  if [ "$a" != "$b" ]; then
    cp "$src" "$dst"
    echo "[dts] R194 强制写回本仓 dtsi $di（上游=${b:0:12}… / 本仓=${a:0:12}…）"
  fi
done

for pair in \
  'cucc_vs010|ipq5018-cucc-vs010.dts' \
  'cmcc_rax3000q|ipq5018-rax3000q.dts' \
  'cmcc_mr3000d-ci|ipq5018-mr3000d-ci.dts'; do
  dev=${pair%%|*}; fn=${pair##*|}
  src="$BOARD/$dev/dts/$fn"; dst="$DST/$fn"
  [ -s "$src" ] || { echo "::error::R104-hotfix1 本仓缺 DTS 存档 $src"; exit 1; }
  old=$(sha256sum "$dst" 2>/dev/null | cut -d' ' -f1 || echo 'absent')
  cp "$src" "$dst"   # R194：无条件覆盖，上游 absent/红灯/改过都被本仓绿灯存档盖掉
  echo "[dts] R194 强制注入本仓绿灯版 $fn（上游原 sha=${old:0:12}…）"
done

# 值断言：VS010 的红灯根因必须真被改掉
V="$DST/ipq5018-cucc-vs010.dts"
grep -q 'led-running = &led_status' "$V" || { echo "::error::R104-hotfix1 VS010 DTS led-running 未改指绿灯"; exit 1; }
grep -q 'LED_COLOR_ID_GREEN' "$V"        || { echo "::error::R104-hotfix1 VS010 DTS 缺绿灯 color 标签"; exit 1; }
grep -q 'LED_COLOR_ID_RED' "$V"          || { echo "::error::R104-hotfix1 VS010 DTS 缺红灯 color 标签"; exit 1; }
grep -q 'default-state = "on"' "$V"      || { echo "::error::R104-hotfix1 VS010 DTS 绿灯 default-state 缺失"; exit 1; }
grep -q 'default-state = "off"' "$V"     || { echo "::error::R104-hotfix1 VS010 DTS 红灯 default-state 缺失"; exit 1; }
for pair in 'cmcc_rax3000q|ipq5018-rax3000q.dts' 'cmcc_mr3000d-ci|ipq5018-mr3000d-ci.dts'; do
  fn=${pair##*|}; D="$DST/$fn"
  grep -q 'R106-LED-BOOT-GREEN' "$D" \
    || { echo "::error::R106-hotfix7 $fn 缺开机绿修复标记（本仓存档被改？）"; exit 1; }
  grep -q 'led-boot = &led_status_green' "$D" \
    || { echo "::error::R106-hotfix7 $fn 的 led-boot 仍指红灯（开机红）"; exit 1; }
  grep -q 'led-running = &led_status_green' "$D" \
    || { echo "::error::R104-hotfix1 $fn 的 led-running 不再是绿灯（本仓存档需复核）"; exit 1; }
  awk '/led_status_green:/,/};/' "$D" | grep -q 'default-state = "on"' \
    || { echo "::error::R106-hotfix7 $fn 绿灯节点未补 default-state on"; exit 1; }
  awk '/led_status_red:/,/};/' "$D" | grep -q 'default-state = "off"' \
    || { echo "::error::R106-hotfix7 $fn 红灯节点未补 default-state off"; exit 1; }
done
echo "[dts] R194 PASS：3 份 DTS 强制覆盖 + 3 份 dtsi 本仓写回 + 开机全绿值断言过（上游形态无关）"
