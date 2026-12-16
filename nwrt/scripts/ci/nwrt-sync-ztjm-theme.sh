#!/usr/bin/env bash
# nwrt-sync-ztjm-theme.sh —— 编译期拉取 AP-WDS-ZTJM 主题仓界面，按内核选资源，写内核+大小标识
# 被 build.yml「拉取主题仓界面」步调用。工作目录默认 openwrt/（编译树），本仓定制层在 ../nwrt 或 $GITHUB_WORKSPACE/nwrt
# 兼容：裸机调试也能跑（自动探测 openwrt 树）
set -uo pipefail

ZTJM_REPO="${ZTJM_REPO:-https://github.com/gggbin2026/AP-WDS-ZTJM.git}"
ZTJM_BRANCH="${ZTJM_BRANCH:-main}"
DEVICE=""; PROFILE=""; STRICT=0
while [ $# -gt 0 ]; do
  case "$1" in
    --device)  DEVICE="${2:-}"; shift 2 ;;
    --profile) PROFILE="${2:-}"; shift 2 ;;
    --strict)  STRICT=1; shift ;;
    *) shift ;;
  esac
done

# ---- 路径探测：脚本在 nwrt/scripts/ci/ 下 ----
SELF_DIR="$(cd "$(dirname "$0")" && pwd)"
NWRT_ROOT="$(cd "$SELF_DIR/../.." && pwd)"          # → nwrt/
# 编译树（openwrt/）：优先当前目录是编译树，否则向上/向 WORKSPACE 找
if [ -f "./Makefile" ] && [ -d "./scripts/feeds" ]; then
  OWD="$(pwd)"
elif [ -d "../openwrt/scripts/feeds" ]; then
  OWD="$(cd ../openwrt && pwd)"
elif [ -n "${GITHUB_WORKSPACE:-}" ] && [ -d "$GITHUB_WORKSPACE/openwrt/scripts/feeds" ]; then
  OWD="$GITHUB_WORKSPACE/openwrt"
else
  OWD="$(pwd)"   # 兜底：就地（调试用）
fi
CLONE_DIR="${CLONE_DIR:-/tmp/ztjm-theme-src}"
FILES_WWW="$OWD/files/www/luci-static/ztjm"
FILES_ETC="$OWD/files/etc"

log()  { echo "[ztjm] $*"; }
warn() { echo "::warning::[ztjm] $*"; }
die()  { echo "::error::[ztjm] $*"; [ "$STRICT" = "1" ] && exit 1 || { warn "$*（非 strict，回退 ubnt）"; exit 0; }; }

# ---- 内核大版本判定：优先编译树 Makefile 的 LINUX_VERSION，其次环境/参数 ----
detect_kernel() {
  local kv=""
  if [ -f "$OWD/include/kernel-version.mk" ]; then
    kv="$(grep -E '^LINUX_VERSION-' "$OWD/include/kernel-version.mk" 2>/dev/null | head -1 | sed -E 's/.*LINUX_VERSION-([0-9]+\.[0-9]+).*/\1/')"
  fi
  [ -z "$kv" ] && [ -f "$OWD/Makefile" ] && kv="$(grep -E 'LINUX_VERSION' "$OWD/Makefile" 2>/dev/null | head -1 | sed -E 's/.*([0-9]+\.[0-9]+).*/\1/')"
  [ -z "$kv" ] && kv="${ZTJM_KERNEL:-}"
  echo "$kv"
}
KV="$(detect_kernel)"
KMAJOR="${KV%%.*}"
case "$KMAJOR" in
  5) FAMILY="5.4"; FMT="ipk" ;;
  6) FAMILY="6.18"; FMT="apk" ;;
  *) FAMILY="6.18"; FMT="apk"; warn "内核版本识别失败(KV='$KV')，默认按 6.18" ;;
esac
# 资源目录多候选（主题仓真实结构：顶层 resources-6.18 / resources-5.4；兼容旧 主题包源码-X/resources）
if [ "$FAMILY" = "5.4" ]; then
  RES_CANDIDATES="resources-5.4 主题包源码-5.4/resources 主题包源码-5.4 resources"
else
  RES_CANDIDATES="resources-6.18 主题包源码-6.18/resources 主题包源码-6.18 resources"
fi
log "内核=$KV family=$FAMILY fmt=$FMT candidates=$RES_CANDIDATES"

# ---- 拉取主题仓（浅克隆） ----
rm -rf "$CLONE_DIR"
if ! git clone --depth 1 -b "$ZTJM_BRANCH" "$ZTJM_REPO" "$CLONE_DIR" >/dev/null 2>&1; then
  die "主题仓克隆失败：$ZTJM_REPO (branch=$ZTJM_BRANCH)"
fi
COMMIT="$(git -C "$CLONE_DIR" rev-parse --short HEAD 2>/dev/null || echo unknown)"
log "主题仓已克隆 commit=$COMMIT"

# ---- 定位资源目录：按候选顺序挑第一个含 cascade.css 的目录 ----
SRC_RES=""
RES_DIR=""
for c in $RES_CANDIDATES; do
  if [ -f "$CLONE_DIR/$c/cascade.css" ]; then
    SRC_RES="$CLONE_DIR/$c"; RES_DIR="$c"; break
  fi
done
if [ -z "$SRC_RES" ]; then
  # 兜底：全仓找任一 cascade.css 所在目录
  hit="$(find "$CLONE_DIR" -name cascade.css -type f 2>/dev/null | head -1)"
  if [ -n "$hit" ]; then
    SRC_RES="$(dirname "$hit")"; RES_DIR="${SRC_RES#$CLONE_DIR/}"
    warn "按候选未命中，兜底用：$RES_DIR"
  else
    die "资源目录不存在：候选[$RES_CANDIDATES]均无 cascade.css"
  fi
fi
log "选定资源目录：$RES_DIR"

# ---- 安装主题静态资源到编译树 files/ ----
rm -rf "$FILES_WWW"; mkdir -p "$FILES_WWW"
cp -a "$SRC_RES/." "$FILES_WWW/" 2>/dev/null || die "拷贝主题资源失败"
# uci-defaults：首次开机切主题
UDEF_SRC="$CLONE_DIR/package/luci-theme-ap-wds-ztjm/files/root/etc/uci-defaults/30_luci-theme-ap-wds-ztjm"
mkdir -p "$FILES_ETC/uci-defaults"
if [ -f "$UDEF_SRC" ]; then cp -a "$UDEF_SRC" "$FILES_ETC/uci-defaults/"; fi

# ---- 内核 + 大小标识 ----
RES_KB="$(du -sk "$FILES_WWW" 2>/dev/null | cut -f1 | tr -d ' ')"
RES_BYTES="$(du -sb "$FILES_WWW" 2>/dev/null | cut -f1 | tr -d ' ')"
RES_FILES="$(find "$FILES_WWW" -type f 2>/dev/null | wc -l | tr -d ' ')"
VARIANT="${ZTJM_FIRMWARE_VARIANT:-VS010-6.18-${KV:-6.18}}"
KERNEL_ID="$FILES_WWW/.ztjm-kernel"
{
  echo "ZTJM_KERNEL=$FAMILY"
  echo "ZTJM_LINUX_FULL=${KV:-unknown}"
  echo "ZTJM_THEME_RES=$RES_DIR"
  echo "ZTJM_PKG_FMT=$FMT"
  echo "ZTJM_THEME_SIZE_KB=$RES_KB"
  echo "ZTJM_THEME_SIZE_BYTES=${RES_BYTES:-0}"
  echo "ZTJM_THEME_FILES=$RES_FILES"
  echo "ZTJM_COMMIT=$COMMIT"
  echo "ZTJM_FIRMWARE_VARIANT=$VARIANT"
} > "$KERNEL_ID"
# 固件级 /etc/ztjm-release（追加不覆盖已存在的 VARIANT 行由调用方负责；此处写全量）
REL="$FILES_ETC/ztjm-release"
{
  echo "ZTJM_KERNEL=$FAMILY"
  echo "ZTJM_LINUX_FULL=${KV:-unknown}"
  echo "ZTJM_THEME_RES=$RES_DIR"
  echo "ZTJM_PKG_FMT=$FMT"
  echo "ZTJM_THEME_SIZE_KB=$RES_KB"
  echo "ZTJM_THEME_SIZE_BYTES=${RES_BYTES:-0}"
  echo "ZTJM_THEME_FILES=$RES_FILES"
  echo "ZTJM_COMMIT=$COMMIT"
  echo "ZTJM_FIRMWARE_VARIANT=$VARIANT"
  echo "ZTJM_DEVICE=${DEVICE:-}"
  echo "ZTJM_PROFILE=${PROFILE:-}"
} > "$REL"

log "主题已就位: files/www/luci-static/ztjm (commit=$COMMIT family=$FAMILY size=${RES_KB}KB fmt=$FMT files=$RES_FILES)"
rm -rf "$CLONE_DIR"
exit 0
