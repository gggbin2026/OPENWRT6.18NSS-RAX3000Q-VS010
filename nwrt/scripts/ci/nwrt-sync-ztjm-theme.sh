#!/bin/sh
# R159 从主题仓 AP-WDS-ZTJM 拉取界面/主题到固件树（按内核分流 + 内核/大小标识）
# 原则：界面与主题只从主题仓取；拉不到就回落固件自带 ubnt，绝不拦编译
# 用法: nwrt-sync-ztjm-theme.sh [KERNEL_VER] [OUT_DIR]
#
# R159 相对 R158 的变化（只增不减，行为兼容）：
#   - 落盘后统计主题资源体积，写入 .ztjm-build 与 /etc/ztjm-release
#   - 标识含：内核大版本/完整版本、资源目录、commit、资源大小(KB/Bytes)、文件数、包格式
#   - 刷机后 cat /etc/ztjm-release 或 cat /www/luci-static/ztjm/.ztjm-build
#     即可区分本固件是 6.18 还是 5.4、主题多大
set -u
# pipefail 是 bash 特性，/bin/sh(dash) 不支持；脚本按 POSIX 写，bash 下才启用
if [ -n "${BASH_VERSION:-}" ]; then set -o pipefail; fi

REPO="${ZTJM_REPO:-https://github.com/gggbin2026/AP-WDS-ZTJM.git}"
BRANCH="${ZTJM_BRANCH:-main}"
KVER="${1:-${KERNEL_VER:-6.18}}"
OUT="${2:-${ZTJM_OUT:-openwrt/files/www/luci-static/ztjm}}"
# 固件级标识落点（可改）。OPENWRT_DIR 由 workflow 传入，默认 openwrt
OPDIR="${OPENWRT_DIR:-openwrt}"
RELFILE="${ZTJM_RELEASE:-$OPDIR/files/etc/ztjm-release}"
VARIANT="${ZTJM_FIRMWARE_VARIANT:-VS010-6.18-6.18NSS}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

log()  { echo "[ztjm] $*"; }
warn() { echo "::warning::[ztjm] $*"; }

# ---- 1. 内核 → 资源目录映射（绝不可混用）----
case "$KVER" in
  6|6.*) FAM="6.18"; PKGFMT="apk"; TPL="ap.ut wds.ut";   BAD='*.htm' ;;
  5|5.*) FAM="5.4";  PKGFMT="ipk"; TPL="ap.htm wds.htm"; BAD='*.ut' ;;
  *) warn "未知内核 $KVER，跳过主题拉取，使用固件自带 ubnt"; exit 0 ;;
esac
# 内核大版本 / 完整版本
KMAJOR="$FAM"
KFULL="$KVER"

# ---- 2. 浅克隆主题仓（失败不拦编译）----
log "clone $REPO @$BRANCH  (kernel=$KVER family=$FAM)"
if ! git clone --depth 1 -b "$BRANCH" "$REPO" "$WORK/ztjm" >/dev/null 2>&1; then
  warn "克隆主题仓失败，使用固件自带 ubnt 主题（编译继续）"
  exit 0
fi

# ---- 3. 定位资源目录：resources-<fam> → 主题包源码-<fam> → resources ----
SRC=""
for c in "resources-$FAM" "主题包源码-$FAM" "resources" "主题包源码-$FAM/resources"; do
  if [ -d "$WORK/ztjm/$c" ]; then SRC="$WORK/ztjm/$c"; break; fi
done
if [ -z "$SRC" ]; then
  warn "主题仓内找不到 resources-$FAM 目录，使用 ubnt"
  exit 0
fi

# ---- 4. 落到固件树 ----
mkdir -p "$OUT" || { warn "无法创建 $OUT"; exit 0; }
if ! cp -R "$SRC/." "$OUT/" 2>/dev/null; then
  warn "拷贝主题资源失败，使用 ubnt"
  exit 0
fi

# ---- 5. 防白屏：清掉另一内核的业务模板 ----
#  6.18 用 ucode(.ut)，不该带 .htm 业务页；5.4 用 Lua 模板(.htm)，不该带 .ut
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

# ---- 6. 统计大小（R159 新增）----
#   资源实际占用（du，KB）与字节数；文件数；cascade.css 单独大小
SZ_KB="$(du -sk "$OUT" 2>/dev/null | awk '{print $1}')"; SZ_KB="${SZ_KB:-0}"
SZ_BYTES="$(du -sb "$OUT" 2>/dev/null | awk '{print $1}')"; SZ_BYTES="${SZ_BYTES:-0}"
FILECNT="$(find "$OUT" -type f 2>/dev/null | wc -l)"; FILECNT="${FILECNT:-0}"
CSS_BYTES="$( [ -f "$OUT/cascade.css" ] && wc -c < "$OUT/cascade.css" || echo 0 )"
THEME_VER="$( [ -f "$WORK/ztjm/VERSION" ] && head -n1 "$WORK/ztjm/VERSION" || echo unknown )"

# ---- 7. 留痕：主题级 .ztjm-build（兼容 R158，追加大小字段）----
CID="$(git -C "$WORK/ztjm" rev-parse --short HEAD 2>/dev/null || echo unknown)"
{
  echo "repo=$REPO"
  echo "branch=$BRANCH"
  echo "commit=$CID"
  echo "family=$FAM"
  echo "kernel=$KMAJOR"
  echo "kernel_full=$KFULL"
  echo "pkg_fmt=$PKGFMT"
  echo "theme_ver=$THEME_VER"
  echo "source=$SRC"
  echo "size_kb=$SZ_KB"
  echo "size_bytes=$SZ_BYTES"
  echo "file_count=$FILECNT"
  echo "css_bytes=$CSS_BYTES"
  echo "variant=$VARIANT"
  echo "date=$(date -u +%FT%TZ)"
} > "$OUT/.ztjm-build"

# ---- 8. 固件级 /etc/ztjm-release（内核 + 大小标识，5.4/6.18 一眼区分）----
#   放在 files/etc 下，刷机即进固件；已存在则覆盖（本仓是唯一来源）
mkdir -p "$(dirname "$RELFILE")" || true
if [ -f "$OPDIR/files/etc/ztjm-release" ] && [ "$RELFILE" != "$OPDIR/files/etc/ztjm-release" ]; then
  RELFILE="$OPDIR/files/etc/ztjm-release"
fi
{
  echo "# ZTJM 固件主题标识（编译期自动生成，勿手改）"
  echo "ZTJM_KERNEL=$KMAJOR"
  echo "ZTJM_LINUX_FULL=$KFULL"
  echo "ZTJM_PKG_FMT=$PKGFMT"
  echo "ZTJM_THEME_VER=$THEME_VER"
  echo "ZTJM_THEME_RES=$SRC"
  echo "ZTJM_THEME_SIZE_KB=$SZ_KB"
  echo "ZTJM_THEME_SIZE_BYTES=$SZ_BYTES"
  echo "ZTJM_THEME_FILES=$FILECNT"
  echo "ZTJM_CSS_BYTES=$CSS_BYTES"
  echo "ZTJM_FIRMWARE_VARIANT=$VARIANT"
  echo "ZTJM_COMMIT=$CID"
  echo "ZTJM_DATE=$(date -u +%FT%TZ)"
} > "$RELFILE"

log "主题已就位: $OUT (commit=$CID family=$FAM size=${SZ_KB}KB files=$FILECNT fmt=$PKGFMT)"
log "标识已写: $OUT/.ztjm-build 与 $RELFILE"
exit 0
