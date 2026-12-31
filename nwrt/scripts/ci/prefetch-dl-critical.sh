#!/bin/sh
# ==========================================================================
# VS010-6.18-R438 · 关键源码包「尽力补齐」纯辅助（永不判红）
#
#   历史：R437 为修 #78（源码包下载失败被吞、拖 2 小时到 make world 炸）引入
#   本脚本 + 下载步早停。但 R437 第 ② 步直接把 Makefile 的 PKG_SOURCE 字面串
#   当文件名；OpenWrt 的 backports 写的是
#     PKG_SOURCE:=backports-$(PKG_SOURCE_VERSION).tar.zst
#   含未展开的 Make 变量 → 被当成真缺件去三个镜像下载 → 必然全失败 →
#   脚本 exit 1 → 下载步 `|| exit 1` → #79 九套全在 STEP16 7 分钟早停。
#   （3 errors + 8 warnings = 11 标注，与截图逐字对齐。）
#
#   R438 结构性根治（一次性、不再有第三次同类）：
#     ① 所有候选统一过 valid_fn()：只允许 [A-Za-z0-9_.+~-] + 白名单扩展名，
#        含 `$` `(` `)` `/` `*` 空格等未展开 Make 变量/路径片段一律丢弃
#     ② 本脚本**永不 exit 1、永不 ::error::**：全镜像失败只 ::warning:: 汇总，
#        返回 0。兜底只是"尽力补齐"，没有判红权
#     ③ 唯一裁判 = Download sources 步 `make download -j1` 的 rc：
#        复核成功即编译（哪怕兜底全失败，dl/ 实际齐了就行）；
#        复核仍失败才由工作流 `::error::R437` 在下载步早停并给缺件名
#     ④ 编译步首轮失败同样只做尽力补齐（|| true），保留 R432 三次重试语义
#
#   安全边界：不编造 sha、不改 .config、不碰主题包链、不写运行期配置；
#   探测型赋值遵循 R433 统一 `|| true` 免疫（-eo pipefail 下不静默杀）。
# ==========================================================================
TREE=${1:-openwrt}
WS=${2:-${GITHUB_WORKSPACE:-$(pwd)}}
DL="$TREE/dl"
LOG=/tmp/nwrt-download.log
LIST=/tmp/nwrt-dl-critical.list
mkdir -p "$DL" 2>/dev/null || true
: > "$LIST"

# 唯一合法文件名判据：纯字面、无 Make 变量、无路径、白名单扩展名
valid_fn() {
  case "$1" in
    ''|*[!A-Za-z0-9_.+~-]*) return 1 ;;
  esac
  case "$1" in
    *.tar.gz|*.tar.bz2|*.tar.xz|*.tar.zst|*.tgz|*.tbz|*.zip|*.tar) return 0 ;;
  esac
  return 1
}
add_fn() {
  valid_fn "$1" || return 0
  [ -s "$DL/$1" ] || printf '%s\n' "$1" >> "$LIST"
}

# ── ① 从下载日志取失败文件名（两种形态：dl/xxx 与 全路径/xxx）──
if [ -s "$LOG" ]; then
  grep -oE '[A-Za-z0-9_.+~-]+\.(tar\.(gz|bz2|xz|zst)|tgz|tbz|zip|tar)' "$LOG" 2>/dev/null \
    | sed 's|^.*/||' | sort -u > "$LIST.raw" || true
  [ -s "$LIST.raw" ] && while IFS= read -r f; do add_fn "$f"; done < "$LIST.raw"
fi

# ── ② 叠加编译树关键包的 PKG_SOURCE（先过 valid_fn，再只补 dl/ 缺的）──
for MK in $(find "$TREE/package" "$TREE/target" -maxdepth 5 -type f -name Makefile 2>/dev/null | head -600); do
  SRC=$(sed -n 's/^PKG_SOURCE[:?]*=[[:space:]]*//p' "$MK" 2>/dev/null | head -1 | tr -d "\"' ") || true
  case "$SRC" in
    *ath11k-firmware*|linux-*|backports-*|*nss-firmware*|*ipq-wifi*) add_fn "$SRC" ;;
  esac
done
sort -u "$LIST" -o "$LIST" 2>/dev/null || true
# 上限保护：异常日志不许把几百个包拖进兜底链
head -40 "$LIST" > "$LIST.tmp" 2>/dev/null || true
mv "$LIST.tmp" "$LIST" 2>/dev/null || true

N=0; OK=0; FAIL=0; : > /tmp/nwrt-dl-critical.failed
while IFS= read -r fn; do
  [ -n "$fn" ] || continue
  case "$fn" in ''|'#'*) continue ;; esac
  valid_fn "$fn" || continue
  [ -s "$DL/$fn" ] && { echo "[dl] R438 已在 dl/，跳过：$fn"; continue; }
  N=$((N+1))
  # 找该包的 Makefile，读 PKG_HASH 与 PKG_SOURCE_URL（取不到只验非空，不编造 sha）
  HASH=''; URLS=''
  MK=$(grep -rlF "PKG_SOURCE:=$fn" "$TREE/package" "$TREE/target" --include=Makefile 2>/dev/null | head -1) || true
  [ -n "$MK" ] || MK=$(grep -rlF "PKG_SOURCE=$fn" "$TREE/package" "$TREE/target" --include=Makefile 2>/dev/null | head -1) || true
  if [ -n "$MK" ]; then
    HASH=$(sed -n 's/^PKG_HASH[:?]*=[[:space:]]*//p' "$MK" 2>/dev/null | head -1 | tr -d "\"' ") || true
    RAW=$(sed -n 's/^PKG_SOURCE_URL[:?]*=[[:space:]]*//p' "$MK" 2>/dev/null | head -1 | tr -d "\"' ") || true
    case "$RAW" in ''|@*|git:*|*'://github.com'*) ;; *) URLS="$RAW" ;; esac
  fi
  case "$HASH" in
    *[!0-9a-f]*|'') HASH='' ;;
    *) [ "${#HASH}" = 64 ] || HASH='' ;;
  esac
  CAND="https://sources.openwrt.org/$fn
https://mirror2.openwrt.org/sources/$fn
https://sources.cdn.openwrt.org/$fn"
  [ -n "$URLS" ] && CAND="$CAND
$URLS/$fn"
  printf '%s\n' "$CAND" | while IFS= read -r u; do
    [ -n "$u" ] || continue
    [ -s "$DL/$fn" ] && continue
    tmp="$DL/$fn.R437tmp"
    if curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 20 --max-time 300 \
        -o "$tmp" "$u" 2>/dev/null && [ -s "$tmp" ]; then
      if [ -n "$HASH" ]; then
        got=$(sha256sum "$tmp" 2>/dev/null | awk '{print $1}') || true
        [ "$got" = "$HASH" ] || { rm -f "$tmp"; continue; }
      fi
      mv -f "$tmp" "$DL/$fn" 2>/dev/null || { rm -f "$tmp"; continue; }
      echo "[dl] R438 镜像兜底命中：$u"
    else
      rm -f "$tmp" 2>/dev/null || true
    fi
  done
  if [ -s "$DL/$fn" ]; then
    OK=$((OK+1))
    echo "[dl] R438 关键源码包已拉齐：$fn（sha256 $( [ -n "$HASH" ] && echo 校验通过 || echo 无哈希仅验非空 )）"
  else
    FAIL=$((FAIL+1))
    printf '%s\n' "$fn" >> /tmp/nwrt-dl-critical.failed
    echo "::warning::R438 多镜像均未拉到：$fn（本脚本只尽力补齐，不判红；由 make download -j1 复核裁决）"
  fi
done < "$LIST"

if [ "$N" = 0 ]; then
  echo "[dl] R438 无需兜底：无合法失败包候选，关键包 dl/ 齐"
  exit 0
fi
# 🔴 R438：绝不 exit 1、绝不 ::error::。唯一裁判是 make download -j1 的 rc。
[ "$FAIL" = 0 ] || echo "[dl] R438 尽力补齐完成：$FAIL 个候选未拉到（$(tr '\n' ' ' < /tmp/nwrt-dl-critical.failed)），交 make download -j1 复核"
echo "[dl] R438 PASS：候选 $N 个（成功 $OK / 未拉到 $FAIL），本脚本不判红"
exit 0
