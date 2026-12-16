<<<<<<< HEAD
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
=======
#!/bin/sh
# ============================================================
# R160 从主题仓 AP-WDS-ZTJM 拉取界面/主题到固件树（按内核分流）
# ------------------------------------------------------------
# R160 修复（对应 Actions #30 失败 "[ztjm] 缺 nwrt-sync-ztjm-theme.sh"）：
#   * 路径双兜底：不管调用时 cwd 是 openwrt/ 还是 workspace 根，
#     都能正确解析 nwrt/ 与 OUT，不再依赖调用方 cd
#   * OUT 自适应：默认 openwrt/files/...，若 cwd 已在 openwrt/ 则自动前缀修正
#   * 新增内核 + 大小标识：写 .ztjm-kernel / .ztjm-build / etc/ztjm-release
#   * ZTJM_STRICT=true 时，拉取失败直接非零退出（排查用），默认仍不拦编译
#
# 原则：界面与主题只从主题仓取；拉不到就回落固件自带 ubnt，绝不拦编译
# 用法: nwrt-sync-ztjm-theme.sh [KERNEL_VER] [OUT_DIR]
# ============================================================
set -u
# pipefail 是 bash 特性，/bin/sh(dash) 不支持；脚本按 POSIX 写，bash 下才启用
if [ -n "${BASH_VERSION:-}" ]; then set -o pipefail; fi

REPO="${ZTJM_REPO:-https://github.com/gggbin2026/AP-WDS-ZTJM.git}"
BRANCH="${ZTJM_BRANCH:-main}"
KVER="${1:-${KERNEL_VER:-6.18}}"
STRICT="${ZTJM_STRICT:-false}"
VARIANT="${ZTJM_FIRMWARE_VARIANT:-VS010-6.18-${KVER}}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

log()  { echo "[ztjm] $*"; }
warn() { echo "::warning::[ztjm] $*"; }
die()  { echo "::error::[ztjm] $*"; [ "$STRICT" = "true" ] && exit 1 || exit 0; }

# ---- 0. 路径自适应（R160 核心修复）----
#   runner 上 cwd 可能是 workspace 根，也可能是 openwrt/（job 设了 working-directory）
#   这里两种都吃：OUT 缺省时按 cwd 推断
case "${2:-}" in
  "") OUT="" ;;
  *)  OUT="$2" ;;
esac
if [ -z "$OUT" ]; then
  # cwd=openwrt/（job 设了 working-directory）→ files/ 就在当前目录
  # cwd=workspace 根           → 需加 openwrt/ 前缀
  if [ -d "files" ] || [ -d "openwrt/files" ]; then
    if [ -d "files" ]; then
      OUT="files/www/luci-static/ztjm"
    else
      OUT="openwrt/files/www/luci-static/ztjm"
    fi
  else
    OUT="${ZTJM_OUT:-openwrt/files/www/luci-static/ztjm}"
  fi
fi
# OPENWRT_DIR 供写 /etc/ztjm-release（files/etc 落地处）——必须先于下方防重组
OWD="${OPENWRT_DIR:-}"
if [ -z "$OWD" ]; then
  case "$OUT" in
    openwrt/*) OWD="openwrt" ;;
    *)         OWD="$(pwd)"  ;;
  esac
fi
# 防重：若 OWD 已指向 openwrt 且 OUT 还带 openwrt/ 前缀，去掉重复
case "$OWD" in
  */openwrt|openwrt)
    case "$OUT" in openwrt/*) OUT="${OUT#openwrt/}" ;; esac ;;
esac
log "cwd=$(pwd) OUT=$OUT OPENWRT_DIR=$OWD strict=$STRICT"

# ---- 1. 内核 → 资源目录映射（绝不可混用）----
case "$KVER" in
  6|6.*) FAM="6.18"; TPL="ap.ut wds.ut";      BAD='*.ut' ;;
  5|5.*) FAM="5.4";  TPL="ap.htm wds.htm";    BAD='*.htm' ;;
  *) warn "未知内核 $KVER，跳过主题拉取，使用固件自带 ubnt"; exit 0 ;;
esac

# ---- 2. 浅克隆主题仓（失败按 STRICT 决定）----
log "clone $REPO @$BRANCH  (kernel=$KVER family=$FAM)"
if ! git clone --depth 1 -b "$BRANCH" "$REPO" "$WORK/ztjm" >/dev/null 2>&1; then
  die "克隆主题仓失败，使用固件自带 ubnt 主题（编译继续）"
  exit 0
fi

# ---- 3. 定位资源目录：主题包源码-<fam>/resources → resources-<fam> → resources ----
SRC=""
for c in "主题包源码-$FAM/resources" "主题包源码-$FAM" "resources-$FAM" "resources"; do
  if [ -d "$WORK/ztjm/$c" ]; then SRC="$WORK/ztjm/$c"; break; fi
done
if [ -z "$SRC" ]; then
  die "主题仓内找不到 $FAM 资源目录，使用 ubnt"
  exit 0
fi

# ---- 4. 落到固件树 ----
mkdir -p "$OUT" || die "无法创建 $OUT"
if ! cp -R "$SRC/." "$OUT/" 2>/dev/null; then
  die "拷贝主题资源失败，使用 ubnt"
  exit 0
fi

# ---- 5. 防白屏：清掉另一内核的业务模板 ----
#  6.18 用 ucode(.ut)，不该带 .htm 业务页；5.4 用 Lua 模板(.htm)，不该带 .ut
#  注意：BAD 按 FAM 定向删异类，下面这行保证 6.18 删 .htm、5.4 删 .ut
case "$FAM" in
  6.18) BAD='*.htm' ;;
  5.4)  BAD='*.ut'  ;;
esac
for pat in $BAD; do
  for f in "$OUT"/$pat; do
    [ -f "$f" ] || continue
    case "$f" in */login.htm) continue ;; esac   # login.htm 两代通用，保留
    rm -f "$f" && log "已剔除异内核模板 $(basename "$f")"
  done
done
for f in $TPL; do
  [ -f "$OUT/$f" ] || warn "缺必需模板 $f（该内核下可能白屏）"
done
[ -f "$OUT/cascade.css" ] || warn "缺 cascade.css（界面样式会崩）"

# ---- 6. 留痕：commit / 来源 ----
CID="$(git -C "$WORK/ztjm" rev-parse --short HEAD 2>/dev/null || echo unknown)"
{
  echo "repo=$REPO"
  echo "branch=$BRANCH"
  echo "commit=$CID"
  echo "family=$FAM"
  echo "kernel=$KVER"
  echo "source=$SRC"
  echo "date=$(date -u +%FT%TZ)"
} > "$OUT/.ztjm-build"

# ---- 7. R160 新增：内核版本 + 大小标识（你要的区分依据）----
#  大小用 du -sk（KB），POSIX 友好；主题级写 .ztjm-kernel，固件级写 etc/ztjm-release
SZ_KB="$(du -sk "$OUT" 2>/dev/null | awk '{print $1+0}' | head -1)"
[ -n "$SZ_KB" ] || SZ_KB=0
SZ_B=$((SZ_KB * 1024))
NFILES="$(find "$OUT" -type f 2>/dev/null | wc -l | tr -d ' ')"
FMT="apk"; [ "$FAM" = "5.4" ] && FMT="ipk"
VER="$(cat "$WORK/ztjm/VERSION" 2>/dev/null | tr -d '\r' | head -1)"
[ -n "$VER" ] || VER="1.0.0-1"

{
  echo "ZTJM_KERNEL=$FAM"
  echo "ZTJM_LINUX_FULL=$KVER"
  echo "ZTJM_THEME_VER=$VER"
  echo "ZTJM_THEME_RES=主题包源码-$FAM/resources"
  echo "ZTJM_PKG_FMT=$FMT"
  echo "ZTJM_THEME_SIZE_KB=$SZ_KB"
  echo "ZTJM_THEME_SIZE_BYTES=$SZ_B"
  echo "ZTJM_THEME_FILES=$NFILES"
  echo "ZTJM_FIRMWARE_VARIANT=$VARIANT"
  echo "ZTJM_COMMIT=$CID"
  echo "ZTJM_BUILD_DATE=$(date -u +%FT%TZ)"
} > "$OUT/.ztjm-kernel"

# 固件级：/etc/ztjm-release（追加不覆盖，与上一轮固件补丁共存）
REL_DIR="$OWD/files/etc"
if mkdir -p "$REL_DIR" 2>/dev/null; then
  REL="$REL_DIR/ztjm-release"
  if [ -f "$REL" ] && grep -q '^ZTJM_KERNEL=' "$REL" 2>/dev/null; then
    # 已存在（上一轮补丁模板）→ 只更新动态字段，保留 VARIANT 等人工设定
    for kv in ZTJM_KERNEL ZTJM_LINUX_FULL ZTJM_THEME_VER ZTJM_THEME_RES \
              ZTJM_PKG_FMT ZTJM_THEME_SIZE_KB ZTJM_THEME_SIZE_BYTES \
              ZTJM_THEME_FILES ZTJM_COMMIT ZTJM_BUILD_DATE; do
      line="$(grep "^${kv}=" "$OUT/.ztjm-kernel" | head -1)"
      [ -z "$line" ] && continue
      if grep -q "^${kv}=" "$REL" 2>/dev/null; then
        # POSIX sed -i 不可移植，用临时文件
        grep -v "^${kv}=" "$REL" > "$REL.tmp.$$" && mv "$REL.tmp.$$" "$REL"
      fi
      printf '%s\n' "$line" >> "$REL"
    done
    # VARIANT 若模板里没有则补上
    grep -q '^ZTJM_FIRMWARE_VARIANT=' "$REL" 2>/dev/null \
      || printf 'ZTJM_FIRMWARE_VARIANT=%s\n' "$VARIANT" >> "$REL"
    log "已更新 $REL"
  else
    cp "$OUT/.ztjm-kernel" "$REL"
    log "已写入 $REL"
  fi
fi

log "主题已就位: $OUT (commit=$CID family=$FAM size=${SZ_KB}KB files=$NFILES fmt=$FMT)"
log "标识: $OUT/.ztjm-kernel + $REL_DIR/ztjm-release"
>>>>>>> 2f66117c8ec8e0aa55d4ae4645c46ab19a3dd942
exit 0
