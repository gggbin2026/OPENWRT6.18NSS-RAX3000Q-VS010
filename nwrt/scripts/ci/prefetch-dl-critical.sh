#!/bin/sh
# ==========================================================================
# VS010-6.18-R437 · #78 真因根治：关键源码包「编译前拉齐 + 多镜像兜底 + 失败早停」
#
#   旧链（#78 实测）：9 套 job 并发各自 make download 撞官方源 → 2 套
#   ath11k-firmware-2024.10.14~15f05012.tar.zst 下载失败；Download sources
#   步只 ::warning:: 继续，编译步 2 小时后炸 8 条 make 级联 error。
#
#   本脚本在 Download sources 步 make download 失败后调用（编译步首轮失败也调一次）：
#     ① 从 make download 日志解析出报失败的源码包文件名（含 /dl/ 全路径形态）
#     ② 叠加编译树里若干关键包（ath11k-firmware / linux- / backports /
#        nss-firmware）的 PKG_SOURCE，只补 dl/ 里确实缺失的
#     ③ 对每个缺件按官方 sources 镜像 + Makefile 的 PKG_SOURCE_URL 逐个
#        curl 重试；PKG_HASH 是 64 位 sha256 时严格校验，否则只验非空
#     ④ 全候选失败才 ::error::R437 早停在下载步，不再拖 2 小时到 make world
#
#   安全边界：不编造 sha、不改 .config、不碰主题包链、不写运行期配置；
#   所有探测型赋值遵循 R433 统一 `|| true` 免疫（-eo pipefail 下不静默杀）。
#   解析不到任何文件/找不到 Makefile 时只 warning 返回 0，绝不新增拒编点。
# ==========================================================================
TREE=${1:-openwrt}
WS=${2:-${GITHUB_WORKSPACE:-$(pwd)}}
DL="$TREE/dl"
LOG=/tmp/nwrt-download.log
LIST=/tmp/nwrt-dl-critical.list
mkdir -p "$DL" 2>/dev/null || true
: > "$LIST"

# ── ① 从下载日志取失败文件名（两种形态：dl/xxx 与 全路径/xxx）──
if [ -s "$LOG" ]; then
  grep -oE '[A-Za-z0-9_.+~-]+\.(tar\.(gz|bz2|xz|zst)|tgz|tbz|zip|tar)' "$LOG" 2>/dev/null \
    | sed 's|^.*/||' | sort -u >> "$LIST" || true
fi

# ── ② 叠加编译树关键包的 PKG_SOURCE（只补 dl/ 里确实没有的）──
for MK in $(find "$TREE/package" "$TREE/target" -maxdepth 5 -type f -name Makefile 2>/dev/null | head -600); do
  SRC=$(sed -n 's/^PKG_SOURCE[:?]*=[[:space:]]*//p' "$MK" 2>/dev/null | head -1 | tr -d "\"' ") || true
  case "$SRC" in
    *ath11k-firmware*|linux-*|backports-*|*nss-firmware*|*ipq-wifi*)
      case "$SRC" in
        *.tar.*|*.tgz|*.zip|*.tar) [ -s "$DL/$SRC" ] || printf '%s\n' "$SRC" >> "$LIST" ;;
      esac ;;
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
  [ -s "$DL/$fn" ] && { echo "[dl] R437 已在 dl/，跳过：$fn"; continue; }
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
      echo "[dl] R437 镜像兜底命中：$u"
    else
      rm -f "$tmp" 2>/dev/null || true
    fi
  done
  if [ -s "$DL/$fn" ]; then
    OK=$((OK+1))
    echo "[dl] R437 关键源码包已拉齐：$fn（sha256 $( [ -n "$HASH" ] && echo 校验通过 || echo 无哈希仅验非空 )）"
  else
    FAIL=$((FAIL+1))
    printf '%s\n' "$fn" >> /tmp/nwrt-dl-critical.failed
    echo "::warning::R437 多镜像均未拉到：$fn（候选见上行 [dl] 日志）"
  fi
done < "$LIST"

if [ "$N" = 0 ]; then
  echo "[dl] R437 无需兜底：make download 日志未解析到失败包，关键包 dl/ 齐"
  exit 0
fi
if [ "$FAIL" != 0 ]; then
  echo "::error::R437 关键源码包未拉齐（$(tr '\n' ' ' < /tmp/nwrt-dl-critical.failed)）：已试官方多镜像 + PKG_SOURCE_URL，禁止拖到 make world 才炸"
  echo "::error::R437 早停归因：Download sources 步，旧链会 2 小时后报 8 条 make 级联 Error，这里直接定位到缺件名"
  exit 1
fi
echo "[dl] R437 PASS：缺件 $N 个全部兜底拉齐（成功 $OK / 失败 $FAIL），make download 可安全重试"
exit 0
