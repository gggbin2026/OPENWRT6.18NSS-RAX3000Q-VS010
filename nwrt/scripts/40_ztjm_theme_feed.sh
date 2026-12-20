#!/bin/sh
# ---------------------------------------------------------------------------
# 40_ztjm_theme_feed.sh
# 编译期把 AP-WDS-ZTJM 主题仓作为自定义 feed 拉进编译树，按内核版本选资源，
# 并在固件根文件系统写入 /etc/ztjm-release（内核名称 + 大小标识），
# 用于和 5.4 老仓固件做区分。
#
# 调用时机：上游源码已 checkout 到 openwrt/ 之后、make defconfig 之前。
# 典型位置：.github/workflows/build.yml 里 "make defconfig" 前一步。
# 幂等：可重复执行，不会重复追加 feed 行。
# ---------------------------------------------------------------------------
set -e

# ---- 路径：本脚本在 nwrt/scripts/，编译树在仓库根的 openwrt/ -------------
SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
NWRT_DIR="$(dirname "$SCRIPT_DIR")"
REPO_ROOT="$(dirname "$NWRT_DIR")"
OPENWRT_DIR="${OPENWRT_DIR:-$REPO_ROOT/openwrt}"
FEED_SNIPPET="$NWRT_DIR/config/ztjm.feed.snippet"
RELEASE_IN="$NWRT_DIR/files/etc/ztjm-release.in"
RELEASE_OUT_DIR="$OPENWRT_DIR/files/etc"
RELEASE_OUT="$RELEASE_OUT_DIR/ztjm-release"

log() { echo "[ztjm-feed] $*"; }
die() { echo "[ztjm-feed][FATAL] $*" >&2; exit 1; }

[ -d "$OPENWRT_DIR" ] || die "找不到编译树 openwrt/：$OPENWRT_DIR（设 OPENWRT_DIR=... 覆盖）"
[ -f "$FEED_SNIPPET" ] || die "找不到 feed 片段：$FEED_SNIPPET"

cd "$OPENWRT_DIR"

# ---- 1. 识别内核版本（5.4 / 6.18 / 其它）--------------------------------
# 优先从编译树 Makefile 的 LINUX_VERSION 读；读不到则回落 uname。
KERNEL_FULL="$(sed -n 's/^LINUX_VERSION[:=]\s*//p' Makefile 2>/dev/null | head -n1 | tr -d ' ')"
[ -n "$KERNEL_FULL" ] || KERNEL_FULL="$(uname -r 2>/dev/null || echo unknown)"
KERNEL_MAJOR_MINOR="$(echo "$KERNEL_FULL" | sed -n 's/^\([0-9]*\.[0-9]*\).*/\1/p')"
case "$KERNEL_MAJOR_MINOR" in
  5.4)  KERNEL_TAG="5.4";  THEME_RES="主题包源码-5.4/resources" ;;
  6.18) KERNEL_TAG="6.18"; THEME_RES="主题包源码-6.18/resources" ;;
  *)    KERNEL_TAG="other"; THEME_RES="主题包源码-6.18/resources"
        log "警告：未识别内核 $KERNEL_FULL，默认按 6.18 资源处理" ;;
esac
log "内核：${KERNEL_FULL}（${KERNEL_TAG}）→ 主题资源 ${THEME_RES}"

# ---- 2. 追加 feed 行（幂等）--------------------------------------------
FEED_LINE="$(grep -E '^src-git[[:space:]]+ztjm[[:space:]]+' "$FEED_SNIPPET" | head -n1)"
[ -n "$FEED_LINE" ] || die "feed 片段里没找到 src-git ztjm 行"
touch feeds.conf.default
if grep -Eq '^src-git[[:space:]]+ztjm[[:space:]]+' feeds.conf.default; then
  log "feeds.conf.default 已有 ztjm 行，跳过追加"
else
  printf '%s\n' "$FEED_LINE" >> feeds.conf.default
  log "已追加 feed：${FEED_LINE}"
fi

# ---- 3. feeds update / install ----------------------------------------
log "feeds update ztjm ..."
./scripts/feeds update ztjm
log "feeds install ztjm ..."
./scripts/feeds install -a -p ztjm

# ---- 4. 写 .config 勾选（DEFAULT:=y 已自动，这里显式兜底）-------------
{
  echo 'CONFIG_PACKAGE_luci-theme-ap-wds-ztjm=y'
  echo 'CONFIG_PACKAGE_ztjm-autoupdate=y'
  # 主题更新按钮依赖 luci-app-commands（系统→自定义命令）
  echo 'CONFIG_PACKAGE_luci-app-commands=y'
} >> .config
log "已写入 .config 勾选（主题 + 更新器 + luci-app-commands）"

# ---- 5. 生成 /etc/ztjm-release 标识（内核名称 + 大小）-----------------
mkdir -p "$RELEASE_OUT_DIR"
FEED_REPO="$(echo "$FEED_LINE" | sed -n 's#.*github.com/\([^ ;]*\).*#\1#p')"
FEED_COMMIT="main"
case "$FEED_LINE" in
  *'^'*) FEED_COMMIT="$(echo "$FEED_LINE" | sed -n 's#.*\^\([^ ;]*\).*#\1#p')" ;;
  *';'*) FEED_COMMIT="$(echo "$FEED_LINE" | sed -n 's#.*;\([^ ;]*\).*#\1#p')" ;;
esac
THEME_VER="$(cat package/feeds/ztjm/luci-theme-ap-wds-ztjm/VERSION 2>/dev/null \
             || sed -n 's/^PKG_VERSION[:=]\s*//p' package/feeds/ztjm/luci-theme-ap-wds-ztjm/Makefile 2>/dev/null \
             || echo unknown)"
# 主题静态资源大小（刷机后 du /www/luci-static/ztjm 可复核；这里算 feed 里资源目录）
THEME_DIR="feeds/ztjm/${THEME_RES%/*}"
THEME_SIZE="$(du -sh "$THEME_DIR" 2>/dev/null | awk '{print $1}' || echo '?')"
FIRMWARE_VARIANT="${ZTJM_FIRMWARE_VARIANT:-VS010-6.18-${KERNEL_TAG}NSS}"
BUILD_DATE="$(TZ='CST-8' date '+%Y-%m-%d %H:%M:%S %Z')"

sed -e "s#@ZTJM_KERNEL@#${KERNEL_TAG}#g" \
    -e "s#@ZTJM_KERNEL_FULL@#${KERNEL_FULL}#g" \
    -e "s#@ZTJM_THEME_RES@#${THEME_RES}#g" \
    -e "s#@ZTJM_THEME_VER@#${THEME_VER}#g" \
    -e "s#@ZTJM_FEED_REPO@#${FEED_REPO}#g" \
    -e "s#@ZTJM_FEED_COMMIT@#${FEED_COMMIT}#g" \
    -e "s#@ZTJM_BUILD_DATE@#${BUILD_DATE}#g" \
    -e "s#@ZTJM_THEME_SIZE@#${THEME_SIZE}#g" \
    -e "s#@ZTJM_FIRMWARE_VARIANT@#${FIRMWARE_VARIANT}#g" \
    "$RELEASE_IN" > "$RELEASE_OUT"
log "已生成标识文件：$RELEASE_OUT"
log "  内核=${KERNEL_TAG}  资源=${THEME_RES}  版本=${THEME_VER}  大小=${THEME_SIZE}"
log "刷机后区分：cat /etc/ztjm-release"
