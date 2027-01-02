#!/bin/sh
# ==========================================================================
# R441 · 从本仓 Releases 的固定 tag `vendor-dl` 预取源码包进 dl/（纯辅助）
#
#   用户把 RELEASE-DL.sha256 里登记的包上传成 Release 资产后，本脚本在
#   Download sources 步、make download 之前把它们按 sha256 校验后放进 dl/，
#   9 套 job 各自命中本地，不再重复从外网拉 86MB 大包。
#
#   🔴 R452 · 用户实放资产的 tag 对齐（本轮核验实证）：
#     用户把 8 个包放进了固件 Release `25.12-6.18.64-20261227-1436`（本仓 Releases 页），
#     而 GitHub 资产名会把 `~` 规范化成 `.`，于是 4 个包名在线上是
#       ath11k-legacy-firmware-2024-03-14.795809c7.tar.zst
#       ath11k-firmware-2024.10.14.15f05012.tar.zst
#       ipq-wifi-2026.11.16.c832ed2c.tar.zst
#       hostapd-2026.08.07.831364bf.tar.zst
#     旧脚本只认 tag=vendor-dl 且 URL 用清单原名（含 ~）→ 8 个全部 404。
#     现改为：候选 tag = vendor-dl（优先）→ 用户实放 tag；每个 tag 依次尝试
#     【清单原名】与【~ 换成 . 的 GitHub 规范化名】；下载后一律以清单原名落进 dl/
#     （Makefile 找的是带 ~ 的名字），逐条 sha256 校验，不符丢弃不用坏包。
#     另：已在 dl/ 的文件也先验 sha，坏文件删掉重拉（避免 ensure-dl-critical.sh
#     判缺后补取又被 -s 跳过的空转）。
#
#     keep-five.sh 同步把该固件 tag 列入 pinned 保护，否则下一轮 publish 后
#     「只留 5 条固件 Release」会把它（最老一条）连资产一起删掉。
#
#   🔴 R450 · 根修「一直卡在下载步没去编译」：
#     #85 实证 vendor-dl tag 一个资产没传 → 8 句 "R441 Releases 未拉到" 后 9 套 job
#     各自从外网拉 8 个大包（含 86.35 MiB 的 ath11k-legacy-firmware），make download
#     -j8 长时间无输出（旧链 tail -80 缓冲），页面看着像死卡、编译步起不来。
#     现补第二来源：Releases 未命中时按【同一份清单 sha256】回退 OpenWrt 官方三镜像
#     （与 R438 兜底、make download 自身主源同源），命中即进 dl/，-j8 直接复用本地。
#     注意：这是"预取前移"，不是新增判红点；唯一裁判仍是 make download 的 rc。
#
#   安全边界（与 R438 同口径）：
#     · 永不 exit 1、永不 ::error::：拉不到/校验不过只 warning 返回 0；
#       唯一裁判仍是 make download -j1 的 rc，绝不新增拒编点。
#     · 不编造 sha：哈希逐条取自 nwrt/vendor/dl/RELEASE-DL.sha256，
#       与 pinned 上游 Makefile 的 PKG_HASH / MIRROR_HASH / HASH 一致；镜像命中同样逐条校验。
#     · 不写 .config、不碰主题包、不动运行期配置；探测型赋值统一 || true（R433）。
#     · 已有且非空的文件直接跳过；清掉上次失败残留的 dl/*.dl 锁。
#     · 镜像 curl 带 --connect-timeout/--max-time，单源挂死不拖死整步。
# ==========================================================================
TREE=${1:-openwrt}
WS=${2:-${GITHUB_WORKSPACE:-$(pwd)}}
LIST="$WS/nwrt/vendor/dl/RELEASE-DL.sha256"
DL="$TREE/dl"
# R452：候选 tag 列表（优先固定离线 tag，其次用户实放的固件 Release）
TAGS='vendor-dl
25.12-6.18.64-20261227-1436'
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

MIRRORS='https://sources.openwrt.org
https://mirror2.openwrt.org/sources
https://sources.cdn.openwrt.org'

# R452：按候选 tag + GitHub 资产名规范化（~ → .）逐个尝试，命中即以清单原名落盘
release_fetch() {
  fn=$1; h=$2; tmp=$3
  norm=$(printf '%s' "$fn" | tr '~' '.') || true
  printf '%s\n' "$TAGS" | while IFS= read -r tag; do
    [ -n "$tag" ] || continue
    [ -s "$DL/$fn" ] && break
    last=''
    for an in "$fn" "$norm"; do
      [ -s "$DL/$fn" ] && break
      [ -n "$an" ] || continue
      [ "$an" = "$last" ] && continue
      last=$an
      url="https://github.com/$REPO/releases/download/$tag/$an"
      if curl -fsSL --retry 2 --retry-delay 2 --connect-timeout 20 --max-time 600 \
          -o "$tmp" "$url" 2>/dev/null && [ -s "$tmp" ]; then
        got=$(sha256sum "$tmp" 2>/dev/null | awk '{print $1}') || true
        if [ "$got" = "$h" ]; then
          mv -f "$tmp" "$DL/$fn" 2>/dev/null || { rm -f "$tmp" 2>/dev/null || true; continue; }
          echo "[dl] R452 Releases 命中：$fn ← $tag/$an（sha256 校验通过）"
        else
          rm -f "$tmp" 2>/dev/null || true
          echo "::warning::R452 $fn 来自 $tag/$an 的 sha256 不符，丢弃不用坏包"
        fi
      else
        rm -f "$tmp" 2>/dev/null || true
      fi
    done
  done
  [ -s "$DL/$fn" ]
}

# R450：Releases 未命中后的官方镜像预取；逐条 sha256 校验，命中一个源即停。
mirror_fetch() {
  fn=$1; h=$2; tmp=$3
  printf '%s\n' "$MIRRORS" | while IFS= read -r base; do
    [ -n "$base" ] || continue
    [ -s "$DL/$fn" ] && break
    if curl -fsSL --retry 1 --connect-timeout 15 --max-time 300 \
        -o "$tmp" "$base/$fn" 2>/dev/null && [ -s "$tmp" ]; then
      got=$(sha256sum "$tmp" 2>/dev/null | awk '{print $1}') || true
      if [ "$got" = "$h" ]; then
        mv -f "$tmp" "$DL/$fn" 2>/dev/null || { rm -f "$tmp" 2>/dev/null || true; continue; }
        echo "[dl] R450 官方镜像命中：$fn ← $base（sha256 校验通过）"
        break
      fi
      rm -f "$tmp" 2>/dev/null || true
      echo "::warning::R450 $fn 来自 $base 的 sha256 不符，丢弃不用坏包"
    else
      rm -f "$tmp" 2>/dev/null || true
    fi
  done
  [ -s "$DL/$fn" ]
}

N=0; HIT=0; MIR=0; MISS=0; SKIP=0; BAD=0
while IFS= read -r line; do
  case "$line" in ''|'#'*) continue ;; esac
  set -- $line
  h=$1; fn=${2:-}
  [ -n "$h" ] && [ -n "$fn" ] || continue
  case "$h" in *[!0-9a-f]*|'') continue ;; esac
  [ "${#h}" = 64 ] || continue
  valid_fn "$fn" || continue
  N=$((N+1))
  # R452：已存在也先验 sha（坏文件删掉重拉，避免与 ensure-dl-critical.sh 空转）
  if [ -s "$DL/$fn" ]; then
    got=$(sha256sum "$DL/$fn" 2>/dev/null | awk '{print $1}') || true
    if [ "$got" = "$h" ]; then SKIP=$((SKIP+1)); continue; fi
    echo "::warning::R452 dl/$fn 已存在但 sha256 不符，删除重拉"
    rm -f "$DL/$fn" 2>/dev/null || true
  fi
  tmp="$DL/$fn.R441tmp"
  if release_fetch "$fn" "$h" "$tmp"; then
    HIT=$((HIT+1))
  else
    # R450：Releases 没命中也别让 9 套 job 各自裸等外网，先用官方镜像把包备进 dl/
    if mirror_fetch "$fn" "$h" "$tmp"; then
      MIR=$((MIR+1))
    else
      MISS=$((MISS+1))
      echo "::warning::R452 Releases 双 tag 与官方三镜像均未拉到：$fn（仍走外网 make download + R438 兜底）"
    fi
  fi
done < "$LIST"
echo "[dl] R452 PASS：清单 $N 个（Releases 命中 $HIT / 官方镜像命中 $MIR / 已在 dl/ $SKIP / 未拉到 $MISS / 坏包丢弃 $BAD），本脚本不判红；唯一裁判仍是 make download 的 rc"
exit 0
