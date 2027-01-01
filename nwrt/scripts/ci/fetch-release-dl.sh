#!/bin/sh
# ==========================================================================
# R441 · 从本仓 Releases 的固定 tag `vendor-dl` 预取源码包进 dl/（纯辅助）
#
#   用户把 RELEASE-DL.sha256 里登记的包上传成 Release 资产后，本脚本在
#   Download sources 步、make download 之前把它们按 sha256 校验后放进 dl/，
#   9 套 job 各自命中本地，不再重复从外网拉 86MB 大包。
#
#   安全边界（与 R438 同口径）：
#     · 永不 exit 1、永不 ::error::：拉不到/校验不过只 warning 返回 0；
#       唯一裁判仍是 make download -j1 的 rc，绝不新增拒编点。
#     · 不编造 sha：哈希逐条取自 nwrt/vendor/dl/RELEASE-DL.sha256，
#       与 pinned 上游 Makefile 的 PKG_HASH / MIRROR_HASH / HASH 一致。
#     · 不写 .config、不碰主题包、不动运行期配置；探测型赋值统一 || true（R433）。
#     · 已有且非空的文件直接跳过；清掉上次失败残留的 dl/*.dl 锁。
# ==========================================================================
TREE=${1:-openwrt}
WS=${2:-${GITHUB_WORKSPACE:-$(pwd)}}
LIST="$WS/nwrt/vendor/dl/RELEASE-DL.sha256"
DL="$TREE/dl"
TAG=vendor-dl
REPO=${GITHUB_REPOSITORY:-gggbin2026/OPENWRT6.18NSS-RAX3000Q-VS010}
mkdir -p "$DL" 2>/dev/null || true
find "$DL" -maxdepth 1 -type f -name '*.dl' -delete 2>/dev/null || true
[ -s "$LIST" ] || { echo "[dl] R441 无 Releases 源码包清单，跳过"; exit 0; }

valid_fn() {
  case "$1" in
    ''|*[!A-Za-z0-9_.+~-]*) return 1 ;;
  esac
  case "$1" in
    *.tar.gz|*.tar.bz2|*.tar.xz|*.tar.zst|*.tgz|*.tbz|*.zip|*.tar) return 0 ;;
  esac
  return 1
}

N=0; HIT=0; MISS=0; SKIP=0; BAD=0
while IFS= read -r line; do
  case "$line" in ''|'#'*) continue ;; esac
  set -- $line
  h=$1; fn=${2:-}
  [ -n "$h" ] && [ -n "$fn" ] || continue
  case "$h" in *[!0-9a-f]*|'') continue ;; esac
  [ "${#h}" = 64 ] || continue
  valid_fn "$fn" || continue
  N=$((N+1))
  if [ -s "$DL/$fn" ]; then SKIP=$((SKIP+1)); continue; fi
  url="https://github.com/$REPO/releases/download/$TAG/$fn"
  tmp="$DL/$fn.R441tmp"
  if curl -fsSL --retry 2 --retry-delay 2 --connect-timeout 20 --max-time 600 \
      -o "$tmp" "$url" 2>/dev/null && [ -s "$tmp" ]; then
    got=$(sha256sum "$tmp" 2>/dev/null | awk '{print $1}') || true
    if [ "$got" = "$h" ]; then
      mv -f "$tmp" "$DL/$fn" 2>/dev/null || { rm -f "$tmp" 2>/dev/null || true; BAD=$((BAD+1)); continue; }
      HIT=$((HIT+1))
      echo "[dl] R441 Releases 命中：$fn（sha256 校验通过）"
    else
      rm -f "$tmp" 2>/dev/null || true
      BAD=$((BAD+1))
      echo "::warning::R441 $fn sha256 不符（本地 $got / 清单 $h），丢弃不用坏包"
    fi
  else
    rm -f "$tmp" 2>/dev/null || true
    MISS=$((MISS+1))
    echo "::warning::R441 Releases 未拉到：$fn（仍走外网 make download + R438 三镜像兜底）"
  fi
done < "$LIST"
echo "[dl] R441 PASS：清单 $N 个（Releases 命中 $HIT / 已在 dl/ $SKIP / 未拉到 $MISS / 坏包丢弃 $BAD），本脚本不判红"
exit 0
