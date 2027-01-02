#!/bin/sh
# ==========================================================================
# R451 · 关键源码清单「编译前幂等补齐 + 下载步收尾可见核验」（纯辅助，永不判红）
#
# 背景：#85 的 R449 树里 vendor-dl 无资产、R450 未上传，下载步 8 句
#   "R441 Releases 未拉到" 后由 make download 从外网拉；make download -j1 复核
#   rc=0 进了编译，但 ath11k-firmware-2024.10.14~15f05012.tar.zst 最终没在 dl/
#   合法落盘 → 编译期 Makefile:153 才去取 → Error 1 → world Error 2。
#   R450 已在下载步前把 Releases/官方三镜像预取前移，但编译步没有第二道核验。
#
# 本脚本两模式（均只做辅助，唯一裁判仍是 make download 的 rc）：
#   post-download  下载步收尾：逐条 sha 核验并给缺件名 warning（不补取、不判红）
#   pre-compile    编译步开头/首轮失败后：缺件时幂等调 fetch-release-dl.sh
#                  （Releases vendor-dl → 官方三镜像）+ prefetch-dl-critical.sh
#                  （编译树关键包兜底），再核验一次；全在位时零网络请求
#
# 安全边界：永不 exit 1、永不 ::error::；不编造 sha（逐条取 RELEASE-DL.sha256）；
#   不改 .config、不碰主题包链、不写运行期配置；探测型赋值统一 || true。
# ==========================================================================
MODE=${1:-post-download}
TREE=${2:-openwrt}
WS=${3:-${GITHUB_WORKSPACE:-$(pwd)}}
LIST="$WS/nwrt/vendor/dl/RELEASE-DL.sha256"
DL="$TREE/dl"
MISS=/tmp/nwrt-r451-missing.list
mkdir -p "$DL" 2>/dev/null || true
: > "$MISS"
[ -s "$LIST" ] || { echo "[dl] R451 无关键源码清单，跳过核验"; exit 0; }

count() {
  N=0; OKC=0; MISSC=0
  : > "$MISS"
  while IFS= read -r line; do
    case "$line" in ''|'#'*) continue ;; esac
    set -- $line
    h=$1; fn=${2:-}
    [ -n "$h" ] && [ -n "$fn" ] || continue
    case "$h" in *[!0-9a-f]*|'') continue ;; esac
    [ "${#h}" = 64 ] || continue
    case "$fn" in ''|*[!A-Za-z0-9_.+~-]*) continue ;; esac
    N=$((N+1))
    got=$(sha256sum "$DL/$fn" 2>/dev/null | awk '{print $1}') || true
    if [ -s "$DL/$fn" ] && [ "$got" = "$h" ]; then
      OKC=$((OKC+1))
    else
      MISSC=$((MISSC+1))
      printf '%s\n' "$fn" >> "$MISS"
    fi
  done < "$LIST"
}

count
echo "[dl] R451 清单落盘核验（$MODE）：清单 $N / 在位且 sha256 通过 $OKC / 缺或坏 $MISSC"
if [ "$MISSC" -gt 0 ] && [ "$MODE" = pre-compile ]; then
  echo "[compile] R451 编译前幂等补齐：Releases vendor-dl → 官方三镜像 → 编译树关键包兜底"
  sh "$WS/nwrt/scripts/ci/fetch-release-dl.sh" "$TREE" "$WS" || true
  sh "$WS/nwrt/scripts/ci/prefetch-dl-critical.sh" "$TREE" "$WS" || true
  count
  echo "[dl] R451 补齐后复验：在位且 sha256 通过 $OKC / 缺或坏 $MISSC"
fi
if [ "$MISSC" -gt 0 ]; then
  while IFS= read -r fn; do
    [ -n "$fn" ] || continue
    echo "::warning::R451 关键清单件 $fn 未在 dl/ 合法落盘（不判红；唯一裁判仍是 make download 的 rc）"
  done < "$MISS"
fi
echo "[dl] R451 PASS：本脚本不判红；缺件名已逐条可见，编译期不再静默拖到 make world"
exit 0
