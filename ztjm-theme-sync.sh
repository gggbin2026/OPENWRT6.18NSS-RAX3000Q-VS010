#!/bin/sh
# ============================================================================
# VS010 固件仓 · ztjm 主题编译期集成（对齐主题仓 R190 官方对接口径）
# ----------------------------------------------------------------------------
# 依据主题仓：BRANCH-MAP.json / README-固件仓对接.md / ztjm-fetch-by-kernel.sh.example
#   · 布局：  顶层 resources-<kernel>/   （6.18 -> resources-6.18/ ...）
#   · 分支：  6.18->6.18, 5.4->5.4, 取不到回落 main 同名 resources-<kernel>/
#   · 断言：  6.18 目录不得有业务 .htm(login.htm 放行); 5.4 目录不得有 .ut  -> 防白屏
#   · mediaurlbase 由固件侧 luci-fix 独占写; 本脚本不改 UCI、不带 uci-defaults
#   · 全容错：任何异常 -> warning + exit 0，回落自带 ubnt 皮，绝不拦编译
# 用法： sh ztjm-theme-sync.sh <openwrt构建根> <6.18|5.4> [repoUrl] [branch]
# ============================================================================
set -u
# 不用 pipefail（dash 不支持），保持 /bin/sh 可移植

OWRT="${1:-openwrt}"
KERNEL="${2:-6.18}"
REPO="${3:-https://github.com/gggbin2026/AP-WDS-ZTJM.git}"
BRANCH="${4:-$KERNEL}"          # 分支名默认同内核号；取不到回落 main
DEST_REL="package/lean/luci-theme-bootstrap/root/www/luci-static/ztjm"
TMP="$(mktemp -d /tmp/ztjm.XXXXXX)"
LOG()  { echo "::warning::[ztjm-theme] $*"; }
INFO() { echo "[ztjm-theme] $*"; }
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

# ---- 内核归一 --------------------------------------------------------------
case "$KERNEL" in
  6.18|25.12) KERNEL=6.18; [ "${4:-x}" = "x" ] && BRANCH=6.18 ;;
  5.4|24.10)  KERNEL=5.4;  [ "${4:-x}" = "x" ] && BRANCH=5.4  ;;
  *) LOG "未知内核 '$KERNEL'，跳过主题集成，用 ubnt 皮"; exit 0 ;;
esac

command -v git >/dev/null 2>&1 || { LOG "无 git，跳过，用 ubnt 皮"; exit 0; }

INFO "内核=$KERNEL 分支=$BRANCH 浅克隆 $REPO"

# ---- 浅克隆：先试内核同名分支，失败回落 main --------------------------------
clone_ref() { git clone --depth 1 --single-branch -b "$1" "$REPO" "$TMP/src" >/dev/null 2>&1; }
if ! clone_ref "$BRANCH"; then
  if [ "$BRANCH" != "main" ] && clone_ref main; then
    INFO "分支 $BRANCH 不存在，已回落 main 的 resources-$KERNEL/"
  else
    LOG "克隆失败(网络/分支不可用)，跳过，固件用自带 ubnt 皮"; exit 0
  fi
fi

# ---- 定位 resources-<kernel>/（主题仓官方布局） ----------------------------
SRC="$TMP/src/resources-$KERNEL"
if [ ! -f "$SRC/cascade.css" ]; then
  # 兼容旧布局：主题包源码-<kernel>/resources
  for cand in "$TMP/src/主题包源码-$KERNEL/resources" "$TMP/src/resources"; do
    if [ -f "$cand/cascade.css" ]; then SRC="$cand"; break; fi
  done
fi
if [ ! -f "$SRC/cascade.css" ]; then
  LOG "resources-$KERNEL/ 无 cascade.css，跳过(不静默装空目录)，用 ubnt 皮"; exit 0
fi

# ---- 白屏断言（对齐主题仓 example） ----------------------------------------
if [ "$KERNEL" = "6.18" ]; then
  for f in "$SRC"/*.htm; do
    [ -e "$f" ] || continue
    b="$(basename "$f")"
    [ "$b" = "login.htm" ] && continue
    LOG "6.18 目录发现 Lua 模板残留 $b，拒绝集成(会白屏)，用 ubnt 皮"; exit 0
  done
else
  for f in "$SRC"/*.ut; do
    [ -e "$f" ] || continue
    LOG "5.4 目录发现 ucode 模板 $(basename "$f")，拒绝集成，用 ubnt 皮"; exit 0
  done
fi

# ---- 落盘 ------------------------------------------------------------------
DEST="$OWRT/$DEST_REL"
mkdir -p "$DEST"
cp -a "$SRC/." "$DEST/" || { LOG "拷贝失败，用 ubnt 皮"; exit 0; }
CNT="$(ls "$DEST" | wc -l | tr -d ' ')"
INFO "已集成 ztjm($KERNEL) $CNT 项 -> $DEST_REL"
printf 'ztjm kernel=%s branch=%s commit=%s src=resources-%s\n' \
  "$KERNEL" "$BRANCH" "$(git -C "$TMP/src" rev-parse --short HEAD 2>/dev/null || unknown)" "$KERNEL" \
  > "$DEST/.ztjm-build" 2>/dev/null || true
INFO "mediaurlbase 由固件 S18 luci-fix 设置；编译期不带 uci-defaults（不抢键）"
exit 0
