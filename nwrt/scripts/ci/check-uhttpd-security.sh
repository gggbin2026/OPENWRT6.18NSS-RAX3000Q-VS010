#!/bin/sh
# ==========================================================================
# R414 · uhttpd / /ubus 未认证堆破坏漏洞防回归校验（GHSA-788h-w5m4-j5xv）
#
# 官方 25.12.7 服务版修复：uhttpd-mod-ubus 的 /ubus JSON-RPC `list` 方法在
# 认证之前应答，重复对象路径把响应撑到 libubox blob 16 MiB 上限后，
# blobmsg_open_table() 返回 NULL 未检查即 close → 越界写破坏堆内存，
# 已演示以 root 执行命令（CVSS 9.8，无 CVE）。缺陷代码自 2013 年存在，
# 凡带 uhttpd-mod-ubus 的版本均受影响。修复提交 93b05e0b，包版本
# 2026.11.05~93b05e0b；25.12.7 / 2026-11-06 之后的 snapshot 已含。
#
# 本仓实证：Checkout 上游固定 PIN 1ccf836 的
#   package/network/services/uhttpd/Makefile 已是
#     PKG_SOURCE_DATE:=2026-11-05
#     PKG_SOURCE_VERSION:=93b05e0b65d91c23c5aa8fdde378df1f174ec71d
#     PKG_MIRROR_HASH:=8305c6d4c63aa3c8f6471c55256a378dd9ee3b2898e0b3c096540ba4ec23f2db
#   即 uhttpd 与 uhttpd-mod-ubus 同源码的修复版，本仓不在受影响版本内。
#
# 为什么还要这个脚本：R185 原则「PIN 不跟进滚动分支」保住了当前安全态，
# 但一旦以后手填 source_ref 跟进别的上游 commit、或上游漂移把 Makefile 换回
# 旧版，没有断言就会静默退回有漏洞的 uhttpd。本脚本在 Feeds 之前（与
# inject-pinned-upstream.sh 同一 step 的末尾）挡住任何低于修复版的源码锚点。
#
# 触发点：编译树缺 Makefile / 版本锚点不是修复版 / 日期不对 / 镜像哈希缺失。
# 不改上游任何文件、不装包、不写 UCI、不碰主题包、不动 NSS/满速链。
# ==========================================================================
set -eu
WS=${1:-${GITHUB_WORKSPACE:-$(pwd)}}
MK="$WS/openwrt/package/network/services/uhttpd/Makefile"

FIX_DATE='2026-11-05'
FIX_COMMIT='93b05e0b65d91c23c5aa8fdde378df1f174ec71d'
FIX_HASH='8305c6d4c63aa3c8f6471c55256a378dd9ee3b2898e0b3c096540ba4ec23f2db'

[ -s "$MK" ] || {
  echo "::error::R414 uhttpd Makefile 缺失/为空（$MK）；无法证明 /ubus 漏洞已修，拒编"
  exit 1
}

getval() { sed -n "s/^$1:=\([^[:space:]]*\).*/\1/p" "$MK" | head -1; }
D=$(getval 'PKG_SOURCE_DATE')
V=$(getval 'PKG_SOURCE_VERSION')
H=$(getval 'PKG_MIRROR_HASH')
P=$(getval 'PKG_SOURCE_PROTO')

[ "$P" = 'git' ] || {
  echo "::error::R414 uhttpd PKG_SOURCE_PROTO='$P'（应为 git，无法核对修复 commit）"; exit 1
}
[ "$V" = "$FIX_COMMIT" ] || {
  echo "::error::R414 uhttpd PKG_SOURCE_VERSION='$V' 不是修复 commit 93b05e0b…（GHSA-788h-w5m4-j5xv 未修，拒编）"
  exit 1
}
[ "$D" = "$FIX_DATE" ] || {
  echo "::error::R414 uhttpd PKG_SOURCE_DATE='$D' 与修复版 2026-11-05 不符（拒编）"; exit 1
}
[ -n "$H" ] || {
  echo "::error::R414 uhttpd PKG_MIRROR_HASH 缺失（镜像 tarball 来源不可核，拒编）"; exit 1
}

echo "[sec] R414 uhttpd 已含 GHSA-788h-w5m4-j5xv 修复：2026.11.05~93b05e0b ✅"
echo "[sec] R414 同批 GHSA-p2hf-3hpj-hfpc(7.5 脚本槽位) / GHSA-8m22-f4hp-hpp4(3.7 越界读) 同源码修复"
echo "[sec] R414 本仓口径：4 口全 LAN 无 WAN、无防火墙；管理面 172.10.10.241/22 仅内网可达，勿把 80/443 映射到公网"
