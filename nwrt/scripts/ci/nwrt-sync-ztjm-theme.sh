#!/bin/sh
# R158 从主题仓 AP-WDS-ZTJM 拉取界面/主题到固件树（按内核分流）
# 原则：界面与主题只从主题仓取；拉不到就回落固件自带 ubnt，绝不拦编译
# 用法: nwrt-sync-ztjm-theme.sh [KERNEL_VER] [OUT_DIR]
set -u
# pipefail 是 bash 特性，/bin/sh(dash) 不支持；脚本按 POSIX 写，bash 下才启用
if [ -n "${BASH_VERSION:-}" ]; then set -o pipefail; fi

REPO="${ZTJM_REPO:-https://github.com/gggbin2026/AP-WDS-ZTJM.git}"
BRANCH="${ZTJM_BRANCH:-main}"
KVER="${1:-${KERNEL_VER:-6.18}}"
OUT="${2:-${ZTJM_OUT:-openwrt/files/www/luci-static/ztjm}}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

log()  { echo "[ztjm] $*"; }
warn() { echo "::warning::[ztjm] $*"; }

# ---- 1. 内核 → 资源目录映射（绝不可混用）----
case "$KVER" in
  6|6.*) FAM="6.18"; TPL="ap.ut wds.ut";      BAD='*.htm' ;;
  5|5.*) FAM="5.4";  TPL="ap.htm wds.htm";    BAD='*.ut' ;;
  *) warn "未知内核 $KVER，跳过主题拉取，使用固件自带 ubnt"; exit 0 ;;
esac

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

# ---- 6. 留痕：刷机后 cat 这个文件就知道主题来自哪 ----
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

log "主题已就位: $OUT (commit=$CID family=$FAM)"
exit 0
