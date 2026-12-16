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
exit 0
