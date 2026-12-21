#!/bin/sh
# R170 · 按 profile 烤死 ZTJM 根入口跳转目标（纯静态页，无模板引擎，不会白屏）
set -eu
WS=${GITHUB_WORKSPACE:-$(pwd)}
R="$WS/openwrt/files"
P=${NWRT_PROFILE:-${2:-ap}}
case "$P" in wds) PROF=wds; TITLE='WDS 网桥' ;; ap) PROF=ap; TITLE='AP 接入点' ;; *) PROF=ap; TITLE='AP 接入点' ;; esac
F="$R/www/ztjm.html"
[ -s "$F" ] || { echo "::error::[R170] /www/ztjm.html 缺（files.manifest 未注入？）"; exit 1; }
sed -i "s|__ZTJM_PROFILE__|$PROF|g; s|__ZTJM_TITLE__|$TITLE|g" "$F"
grep -q "/ztjm/$PROF.htm" "$F" || { echo "::error::[R170] 跳转目标没烤成 $PROF"; exit 1; }
! grep -q '__ZTJM_' "$F" || { echo "::error::[R170] 占位符未清干净"; exit 1; }
echo "[R170] ✅ 根入口 ztjm.html -> /ztjm/$PROF.htm（$TITLE）"
