#!/bin/bash
# ============================================================
# assemble-config.sh  ——  build.yml "Assemble .config" 的适配层（R162）
# ------------------------------------------------------------
# 【为什么有这个文件】
#   R175: build.yml 调 assemble-config.sh --device X --profile Y（6 套编译）；
#   --image 可选，默认 both：一套 .config 一次 make 同时出 factory + sysupgrade（同 5.4 r29.31）。
#   仓里真正干活的却是: nwrt/config/gen-config.sh <WS> <DEV> <MODE> <BASE> <NSS>
#   两者签名不一致，且旧 build.yml 引用的 assemble-config.sh 根本不存在
#   → "Assemble .config" 步 exit 127 直接红（Actions #30 之后一直失败的真正根因）。
#
#   本脚本把 build.yml 的 --device/--profile 翻译成 gen-config.sh 的位置参数，
#   并补齐 gen-config.sh 缺失的 mr3000d-ci 机型与 image 口径（默认 both）。
#
# 【机型映射】build.yml 名 → 上游 DEVICE 符号
#   vs010       → cucc_vs010
#   rax3000q    → cmcc_rax3000q
#   mr3000d-ci  → cmcc_mr3000d-ci   （gen-config.sh 白名单里没有，这里补）
#
# 【image 口径】factory / sysupgrade 都产出同一套 .config；
#   两种镜像由 OpenWrt 的 TARGET_ROOTFS_* / 镜像目标决定，默认两者都会编，
#   "定位产物" 步按 *.bin 名挑 factory / sysupgrade。这里只做记录与可选裁剪。
# ============================================================
set -uo pipefail

DEVICE=""; PROFILE=""; IMAGE="both"; BASELINE="flyfish-6.18-nss"; NSS="1"; STRICT="0"
while [ $# -gt 0 ]; do
  case "$1" in
    --device)   DEVICE="${2:-}";   shift 2 ;;
    --profile)  PROFILE="${2:-}";  shift 2 ;;
    --image)    IMAGE="${2:-}";    shift 2 ;;
    --baseline) BASELINE="${2:-}"; shift 2 ;;
    --nss)      NSS="${2:-1}";     shift 2 ;;
    --strict)   STRICT="1";        shift 1 ;;
    *) echo "[assemble] ::warning::未知参数 $1，忽略"; shift 1 ;;
  esac
done

# ---- 定位路径 ----
#   本脚本在 nwrt/scripts/ci/ ；NWRT_ROOT = nwrt/ ；WORKSPACE = 仓根
SELF_DIR="$(cd "$(dirname "$0")" && pwd)"
NWRT_ROOT="$(cd "$SELF_DIR/../.." && pwd)"
WORKSPACE="$(cd "$NWRT_ROOT/.." && pwd)"
OPENWRT_DIR="${OPENWRT_DIR:-$WORKSPACE/openwrt}"
GEN="$NWRT_ROOT/config/gen-config.sh"

log()  { echo "[assemble] $*"; }
die()  { echo "::error::[assemble] $*"; exit 1; }

# working-directory 可能是 openwrt/，确保 make defconfig 在 openwrt 树里跑
if [ ! -f "$OPENWRT_DIR/Makefile" ] && [ -f "$WORKSPACE/openwrt/Makefile" ]; then
  OPENWRT_DIR="$WORKSPACE/openwrt"
fi

log "device=$DEVICE profile=$PROFILE image=$IMAGE baseline=$BASELINE nss=$NSS"
log "WORKSPACE=$WORKSPACE OPENWRT_DIR=$OPENWRT_DIR"

# ---- 机型名归一（build.yml: mr3000d-ci ↔ gen-config 需要的符号）----
case "$DEVICE" in
  vs010|rax3000q|mr3000d-ci) : ;;
  "") die "未指定 --device" ;;
  *)  echo "[assemble] ::warning::未知机型 $DEVICE，透传给 gen-config 由其判定" ;;
esac

# ---- 模式归一 ----
case "$PROFILE" in
  wds|ap) : ;;
  "") PROFILE="wds"; log "未指定 --profile，默认 wds" ;;
  *)  echo "[assemble] ::warning::未知模式 $PROFILE（gen-config 当前主要按机型，模式差异多半已在 seed/fragment）" ;;
esac

[ -f "$GEN" ] || die "缺 gen-config.sh（$GEN）——无法组装 .config"

# ---- 调真正的组装脚本（位置参数签名）----
#   gen-config.sh 内部会 cd "$W/openwrt" 并 make defconfig
#   W 传 WORKSPACE（其下应有 openwrt/ 与 config/）
# R181 修复：旧写法 `if ! bash ...; then RC=$?` 里 $? 被 `!` 改写成 0，
# 于是 gen-config 真失败时打印"返回 0"、strict=0 静默继续，拿着坏 .config 白编 1 小时。
RC=0
if bash "$GEN" "$WORKSPACE" "$DEVICE" "$PROFILE" "$BASELINE" "$NSS" 2>&1 | tee /tmp/nwrt-gen-config.log; then
  RC=0
else
  RC=${PIPESTATUS[0]:-$?}
  echo "::error::[assemble] gen-config.sh 失败（真实 rc=$RC）——不拿不完整 .config 继续编译"
  echo "::group::[assemble] gen-config 失败摘要"
  grep -nE '::error::|make.*\*\*\*|Error [0-9]+|error:|No rule to make|not found|defconfig 丢了|不要编一个假|必须 12.2|精简未落地|当前机型|另一机型' /tmp/nwrt-gen-config.log | tail -60 || true
  tail -40 /tmp/nwrt-gen-config.log || true
  echo "::endgroup::"
  exit 1
fi

# ---- 叠加本仓第 4 片段 wds-ap.fragment（后写覆盖，last-fragment-wins）----
#   上游 CI 口径：cat common+kmods+h3c+<wds-ap.fragment> > .config && make defconfig
#   gen-config 已铺好主体，这里把 wds-ap.fragment 的 CONFIG_* 追加后再 defconfig 一次，
#   保证 WDS/AP 精简项、三机型无线包、产品标识等定制真正落到 .config。
FRAG="$NWRT_ROOT/config/wds-ap.fragment"
if [ -f "$FRAG" ] && [ -f "$OPENWRT_DIR/.config" ]; then
  log "叠加 wds-ap.fragment → .config"
  # 只转发真正的 CONFIG_* 与 "is not set" 行，跳过注释/空行，去掉行尾注释
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      CONFIG_*=*)
        line="${line%%#*}"; line="$(printf '%s' "$line" | sed 's/[[:space:]]*$//')"
        printf '%s\n' "$line" ;;
      '# CONFIG_'*' is not set')
        printf '%s\n' "$line" ;;
      *) : ;;
    esac
  done < "$FRAG" >> "$OPENWRT_DIR/.config"
  # 🔴 R432 / #76：二次 defconfig 失败旧写法只 echo ::warning::，坏 .config 照样
  #   流进编译步（编译步再重复 defconfig 时静默判红）。现在失败即停编 + 完整日志，
  #   把 .config 正确性强保证收口在 Assemble 步，编译步不再需要重复 defconfig。
  if ! ( cd "$OPENWRT_DIR" && make defconfig >/tmp/nwrt-defconfig2.log 2>&1 ); then
    echo "::group::[assemble] 二次 defconfig 失败日志（最后 80 行）"
    tail -80 /tmp/nwrt-defconfig2.log || true
    echo "::endgroup::"
    die "R432 二次 defconfig 失败（含 wds-ap.fragment），拒绝拿不完整 .config 继续编译"
  fi
  log "二次 defconfig OK（含 wds-ap.fragment）"
else
  echo "[assemble] ::warning::未叠加 wds-ap.fragment（缺文件或缺 .config）"
fi

# ---- R181 · .config 最小契约（防"gen-config 过了但 .config 空的"白编） ----
CFG="$OPENWRT_DIR/.config"
[ -s "$CFG" ] || die "R181 .config 为空/不存在（gen-config 或二次 defconfig 没产出）"
grep -qxF 'CONFIG_TARGET_qualcommax_ipq50xx=y' "$CFG" || die "R181 .config 缺 qualcommax/ipq50xx 目标"
# R202 / #45：🔴 机型符号真值口径是 CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_<dev>
#   （上游 h3c.config / gen-config 第 128 行 / 6.6 段单机型校验 / fragment 的
#    CONFIG_TARGET_DEVICE_PACKAGES_* 全是这个前缀）。
#   旧前缀 CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_<dev> 是【单 profile 的 choice 符号】，
#   本仓 CONFIG_TARGET_MULTI_PROFILE=y 时 Kconfig 隐藏它 → defconfig 直接规整掉，
#   拿它数机型必然 0（#45 三个 job 全挂在「机型数应为 1，实为 0」）。
#   gen-config 第一次 defconfig 后 R49 PASS 靠的就是真值符号，不是这个幽灵 choice。
ND=$(grep -cE '^CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_[^=]+=y$' "$CFG" || true)
[ "$ND" = "1" ] || {
  echo "::error::[assemble] R181 机型符号诊断（两种前缀实际行，最多 20 行）"
  grep -E '^CONFIG_TARGET_(DEVICE_)?qualcommax_ipq50xx_DEVICE_' "$CFG" | tail -20 || true
  echo "::error::[assemble] 真值前缀 =y 计数 $ND / MULTI_PROFILE：$(grep -E '^CONFIG_TARGET_MULTI_PROFILE' "$CFG" | tail -1 || true)"
  die "R181 .config 机型数应为 1，实为 $ND（多机型会撑爆 256MB rootfs）"
}
grep -qxF 'CONFIG_NSS_FIRMWARE_VERSION_12_2=y' "$CFG" || die "R181 .config 缺 NSS 12.2"
grep -qxF 'CONFIG_NSS_MEM_PROFILE_LOW=y' "$CFG" || die "R181 .config 缺 NSS LOW"
# R203 / #47：最终 .config（含二次 defconfig 后）的 IMG_PREFIX 安全硬校验。
#   R60 只在 wds-ap.fragment 删了 CONFIG_VERSION_DIST，overlay seed 里那行在
#   R200 修好 seed 路径后复活 → 真 make 1 小时才炸。这里最后一道关拦在编译前。
if grep -q '^CONFIG_VERSION_DIST=' "$CFG"; then
  VD="$(grep '^CONFIG_VERSION_DIST=' "$CFG" | tail -1 | sed 's/^CONFIG_VERSION_DIST=//; s/^"//; s/"$//')"
  case "$VD" in
    */*|*[[:space:]]*) die "R203 CONFIG_VERSION_DIST 含 / 或空格（$VD）→ IMG_PREFIX 拆路径（#18/#47），禁止编译" ;;
  esac
  if printf '%s' "$VD" | LC_ALL=C grep -q '[^ -~]'; then die "R203 CONFIG_VERSION_DIST 含非 ASCII（$VD）→ 产物路径污染，禁止编译"; fi
  log "R203 IMG_PREFIX 安全：VERSION_DIST=$VD"
else
  log "R203 IMG_PREFIX 安全：VERSION_DIST 未设（回退上游默认 OpenWrt）"
fi
log "R181 .config 契约 PASS：目标 OK / 单机型 / NSS 12.2 + LOW / IMG_PREFIX 安全"

# ---- image 口径记录 ----
#   factory(UBOOT) 与 sysupgrade 均由同一 .config 编译；产物由 "定位产物" 步按名挑选。
#   此处只写入标记文件，供核验与后续裁剪使用。
mkdir -p "$OPENWRT_DIR/files/etc" 2>/dev/null || true
{
  echo "ZTJM_IMAGE=$IMAGE"
  echo "ZTJM_DEVICE=$DEVICE"
  echo "ZTJM_PROFILE=$PROFILE"
  echo "ZTJM_BASELINE=$BASELINE"
  echo "ZTJM_NSS=$NSS"
  echo "ZTJM_ASSEMBLE_RC=$RC"
  echo "ZTJM_ASSEMBLE_DATE=$(date -u +%FT%TZ)"
} > "$OPENWRT_DIR/files/etc/nwrt-build.profile" 2>/dev/null || true

# ---- 主题相关 .config 核验（沿用旧 build.yml 的核验口径）----
if [ -f "$OPENWRT_DIR/.config" ]; then
  HIT="$(grep -n 'luci-theme' "$OPENWRT_DIR/.config" | head -20 || true)"
  if [ -n "$HIT" ]; then
    log ".config 主题相关行:"; echo "$HIT" | sed 's/^/    /'
  else
    echo "[assemble] ::warning::.config 里没有 luci-theme 行（主题可能走 files/ 静态注入，不一定需要 CONFIG）"
  fi
fi

log "Assemble .config 完成（image=$IMAGE 两种镜像由同一 .config 产出）"
exit 0
