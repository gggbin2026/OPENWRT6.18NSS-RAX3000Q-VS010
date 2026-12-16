#!/bin/sh
# ---------------------------------------------------------------------------
# apply-patch.sh  把本补丁包“覆盖”进你的 OPENWRT6.18NSS-RAX3000Q-VS010 仓库
# 用法：
#   cd 你的仓库根（含 nwrt/ .github/ 的那层）
#   sh /path/to/apply-patch.sh            # 预览，不改动
#   sh /path/to/apply-patch.sh --apply    # 真覆盖
# 幂等：重复覆盖安全；已存在的文件会被本补丁版本替换。
# ---------------------------------------------------------------------------
set -e
APPLY=0
[ "$1" = "--apply" ] && APPLY=1
SRC="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
DST="$(pwd)"

say() { echo "[ztjm-patch] $*"; }
die() { echo "[ztjm-patch][FATAL] $*" >&2; exit 1; }

# 粗校验：应在仓库根（有 nwrt 目录）
[ -d "$DST/nwrt" ] || die "当前目录没有 nwrt/，请在仓库根执行（含 nwrt/ 和 .github/）"

copy_one() {
  rel="$1"
  if [ "$APPLY" = 1 ]; then
    mkdir -p "$DST/$(dirname "$rel")"
    cp -f "$SRC/$rel" "$DST/$rel"
    say "覆盖  $rel"
  else
    if [ -e "$DST/$rel" ]; then say "将覆盖 $rel（已存在）"; else say "将新增 $rel"; fi
  fi
}

# 补丁自带的文件清单（相对路径）
FILES="
nwrt/config/ztjm.feed.snippet
nwrt/config/build.yml.step.snippet.yml
nwrt/scripts/40_ztjm_theme_feed.sh
nwrt/files/etc/ztjm-release.in
"
for f in $FILES; do
  [ -f "$SRC/$f" ] || die "补丁包缺文件：$f"
  copy_one "$f"
done

if [ "$APPLY" = 1 ]; then
  chmod +x "$DST/nwrt/scripts/40_ztjm_theme_feed.sh"
  say "已赋予 40_ztjm_theme_feed.sh 可执行权限"
  say ""
  say "覆盖完成。下一步："
  say "  1) 把 nwrt/config/build.yml.step.snippet.yml 里的 step 粘进 .github/workflows/build.yml"
  say "     （放在拉上游源码到 openwrt/ 之后、make defconfig 之前）"
  say "  2) git add -A && git commit -m 'feat: 编译期拉取 ZTJM 主题 + 内核/大小标识' && git push"
  say "  3) Actions → Run workflow，编译日志看 [ztjm-feed] 行"
  say "  4) 刷机后：cat /etc/ztjm-release   区分内核与大小"
else
  say ""
  say "这是预览（未改动）。确认无误后加 --apply 真覆盖："
  say "  sh $0 --apply"
fi
