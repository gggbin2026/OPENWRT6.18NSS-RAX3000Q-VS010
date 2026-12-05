#!/bin/sh
# R87 · 编译前板级兜底：上游树缺的 DTS / dtsi / BDF 从 nwrt/board/ 补齐。
#   sh nwrt/scripts/board-fallback.sh openwrt "$GITHUB_WORKSPACE"
# 规则：上游已有 → 哈希一致跳过 / 不一致只 warning 不覆盖；上游缺失 → 才 cp。
# 绝不反向覆盖上游：内核/驱动/NSS/caldata/DTS 修复永远以上游最新为准。
set -eu
TREE=${1:-openwrt}
WS=${2:-$(pwd)}
BOARD="$WS/nwrt/board"
[ -d "$BOARD" ] || { echo "::error::[board] nwrt/board/ 不存在"; exit 1; }
[ -d "$TREE" ]  || { echo "::error::[board] 编译树 $TREE 不存在"; exit 1; }

# ① 本仓资料自检（坏一份就停编，不拿坏 BDF 编半残固件）
( cd "$BOARD" && sha256sum -c CHECKSUMS.sha256 >/dev/null ) || {
  echo "::error::[board] nwrt/board/CHECKSUMS.sha256 校验未过"; exit 1; }

INJ=0; SAME=0; DIFF=0
sync_one() {
  _src="$1"; _dst="$2"; _tag="$3"
  [ -f "$_src" ] || { echo "::error::[board] 本地缺 $_src"; exit 1; }
  mkdir -p "$(dirname "$_dst")"
  if [ -f "$_dst" ]; then
    _a=$(sha256sum "$_src" | awk '{print $1}')
    _b=$(sha256sum "$_dst" | awk '{print $1}')
    if [ "$_a" = "$_b" ]; then SAME=$((SAME+1)); return 0; fi
    echo "::warning::[board] 上游已有 $_tag 但与本地快照不同 → 保留上游（不覆盖）"
    DIFF=$((DIFF+1)); return 0
  fi
  cp "$_src" "$_dst"
  echo "[board] 兜底注入 $_tag"
  INJ=$((INJ+1))
}

BDFDST="$TREE/package/firmware/ipq-wifi/files"
DTSDST="$TREE/target/linux/qualcommax/dts"
QCMDST="$TREE/target/linux/qualcommax/files/arch/arm64/boot/dts/qcom"
[ -d "$BDFDST" ] || { echo "::error::[board] 上游树缺 package/firmware/ipq-wifi/files（checkout 的不是 6.18NSS 树）"; exit 1; }

for dev in cucc_vs010 cmcc_rax3000q cmcc_mr3000d-ci; do
  for ext in ipq5018 qcn6122; do
    f="board-$dev.$ext"
    sync_one "$BOARD/$dev/bdf/$f" "$BDFDST/$f" "BDF/$f"
  done
  case "$dev" in
    cucc_vs010)       d=ipq5018-cucc-vs010.dts ;;
    cmcc_rax3000q)    d=ipq5018-rax3000q.dts ;;
    cmcc_mr3000d-ci)  d=ipq5018-mr3000d-ci.dts ;;
  esac
  sync_one "$BOARD/$dev/dts/$d" "$DTSDST/$d" "DTS/$d"
done
for d in ipq5018-qcn6122.dtsi ipq5018-ess.dtsi ipq5018-nss.dtsi; do
  case "$d" in
    ipq5018-qcn6122.dtsi) dst="$DTSDST/$d" ;;
    *)                     dst="$QCMDST/$d" ;;
  esac
  sync_one "$BOARD/shared/dtsi/$d" "$dst" "DTSI/$d"
done

echo "[board] PASS：本仓资料 $(wc -l < "$BOARD/CHECKSUMS.sha256") 项自检 / 上游已有且一致 $SAME 份 / 差异保留上游 $DIFF 份 / 兜底注入 $INJ 份"
