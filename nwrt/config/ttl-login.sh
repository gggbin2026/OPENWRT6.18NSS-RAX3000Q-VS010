#!/bin/sh
# R209 · TTL 串口 / SSH 登录后只读显示框（沿用 etc/banner 双线框风格 + 紫色着色）
#   🔴 用户 R209 定调的密码显示口径：
#     · 没改之前（出厂 /etc/shadow 仍是 admin hash）→ 显示「默认密码 admin」，
#       并【每次登录都提示】「这是默认密码，回头需要修改密码」（passwd / 系统→管理权）；
#     · 人家改完以后 → 【不显示密码，也不再显示默认密码提示】，
#       避免「一进 TTL 大家就都知道密码」；想查状态可用框内命令 grep '^root:' /etc/shadow。
#     · 明文密码系统不存，不反查、不编造；命令只能看 hash/状态，看不出明文。
#   取值链（全部只读真实文件/配置，取不到显示 --，绝不写死任何 IP / 账号字面量）：
#     IP      : br-lan 实际地址 → uci ztjm.global.ip_master / ip_ap → uci network.lan.ipaddr
#     MASK    : uci ztjm.global.mask
#     ROLE    : uci ztjm.role.role
#     账号    : /etc/passwd 中 uid=0 的真实用户名
#     密码    : /etc/shadow 该账号第二字段真值判定（出厂 admin hash / 未设置 / 已修改）。
#   不写 /etc/config、不 uci set/commit、不启服务、不常驻；只在登录时 printf 一次。
#   🔴 R411 消歧：配置真值由本仓编译期固化（mode 轨）；仅 suite 合包轨才由
#   主题包 ztjm-suite 的 /etc/config/ztjm + S96ztjm-role 承接。
#   R111 的 10-nwrt-ip.sh 在 nwrt/files/ 历史留档（R183/R191 起不进固件），
#   主题包 50 文件也没有 profile.d；本片段由底座 cp 进 files/etc/profile.d/。
DEFHASH='$1$nwrt2026$yJQ9zGnXogHBr0F0UY/db.'
IP=$(ip -4 -o addr show dev br-lan 2>/dev/null | awk '{print $4}' | head -1)
[ -n "$IP" ] || IP=$(uci -q get ztjm.global.ip_master 2>/dev/null)
[ -n "$IP" ] || IP=$(uci -q get ztjm.global.ip_ap 2>/dev/null)
[ -n "$IP" ] || IP=$(uci -q get network.lan.ipaddr 2>/dev/null)
IP=${IP%%/*}
MASK=$(uci -q get ztjm.global.mask 2>/dev/null)
ROLE=$(uci -q get ztjm.role.role 2>/dev/null)
# 🔴 R217：/etc/ztjm-release 是多行 KV（ZTJM_PKG_FMT=… / ZTJM_SINGLE_PACKAGE=… 等），
#   旧版直接 cat 进单行 box() 会把紫色框撑破（实机串口日志实证）。现压成单行真值摘要：
#   只取 ZTJM_PKG_TAG / ZTJM_FIRMWARE_KERNEL 两项，取不到显示 --，不编造、不截断出框。
TAGV=$(sed -n 's/^ZTJM_SINGLE_PACKAGE=//p' /etc/ztjm-release 2>/dev/null | head -1)
TAGK=$(sed -n 's/^ZTJM_FIRMWARE_KERNEL=//p' /etc/ztjm-release 2>/dev/null | head -1)
TAGM=$(sed -n 's/^ZTJM_PKG_MANAGER=//p' /etc/ztjm-release 2>/dev/null | head -1)
TAG=${TAGV:-"--"}; [ -n "$TAGK" ] && TAG="$TAG / k$TAGK"; [ -n "$TAGM" ] && TAG="$TAG / $TAGM"
ACCOUNT=$(awk -F: '$3==0{print $1;exit}' /etc/passwd 2>/dev/null)
[ -n "$ACCOUNT" ] || ACCOUNT=--
PWHASH=$(awk -F: -v u="$ACCOUNT" '$1==u{print $2;exit}' /etc/shadow 2>/dev/null)
# 紫色：TTY/串口登录时着色与右框线绝对列定位，非交互输出不喷转义；
#   亮品紫高亮真实 IP（之前的紫色继续显示），框线紫色沿用 etc/banner 的 ╔═╗ 风格。
# R207：TTYD / 串口窄屏也正常显示 —— 按真实终端列数自适应框宽与右框线绝对列，
#   不再写死 64 列；≥40 列按真实列数闭合框线与右框线，<40 列 / stty 取不到退回 80 列
#   （ttyd xterm.js 默认 80 列）；全程 2>/dev/null 零报错，TTYD 手机竖屏也正常显示。
COLS=$(stty size 2>/dev/null | awk '{print $2+0}')
case "$COLS" in ''|*[!0-9]*) COLS=80 ;; esac
[ "$COLS" -ge 40 ] 2>/dev/null || COLS=80
W=$((COLS-2))
L=$(awk -v n="$W" 'BEGIN{while(i++<n)printf "═"}')
if [ -t 1 ]; then
  P=$(printf '\033[1;35m'); HP=$(printf '\033[1;95m'); Z=$(printf '\033[0m')
  RIGHT=$(printf "\033[%dG" "$COLS")
else
  P=''; HP=''; Z=''; RIGHT=''
fi
box() { printf '%s║%s %s%s%s║%s\n' "$P" "$Z" "$1" "$RIGHT" "$P" "$Z"; }
# ── R209 密码显示三态：出厂 admin 显示+反复提示 / 已改整行不显示 ──
PWLINE=''; PWTIP=''
case "$PWHASH" in
  "$DEFHASH")
      PWLINE="登录密码    : ${HP}admin${Z}（出厂默认密码）"
      PWTIP='🔴 这是默认密码，请及时修改登录密码：passwd / 系统→管理权'
      ;;
  ''|'!'|'*'|'x')
      PWLINE='登录密码    : 未设置/锁定（/etc/shadow 为空或锁定标记）'
      PWTIP='🔴 请尽快用 passwd 设置登录密码（未固化出厂态）'
      ;;
  *)
      # 用户改过密码：密码行与默认密码提示【都不打印】，明文不可反查。
      ;;
esac
printf '\n'
printf '%s╔%s╗%s\n' "$P" "$L" "$Z"
box "ZTJM 6.18NSS · TTL 登录信息（全部真实值）"
box "设备真实 IP : ${HP}http://${IP:-"--"}${Z}   掩码 ${MASK:-"--"}"
box "账号        : ${HP}${ACCOUNT}${Z}"
[ -n "$PWLINE" ] && box "$PWLINE"
[ -n "$PWTIP" ] && box "$PWTIP"
box "版本/角色   : ${TAG:-"--"} / ${ROLE:-"--"}"
box "操作        : uci show ztjm | wifi status | uci show wireless | logread"
# R217：只读诊断 —— 实际 IP 与主题包出厂地址不一致时明确提示，不写 uci、不启服务。
WANT=$(uci -q get ztjm.global.ip_ap 2>/dev/null); [ -n "$WANT" ] || WANT=$(uci -q get ztjm.global.ip_master 2>/dev/null)
if [ -n "$WANT" ] && [ -n "$IP" ] && [ "$IP" != "$WANT" ]; then
  box "🔴 开机收敛链未落地：当前 ${IP} ≠ 出厂 ${WANT}，跑 ztjm-role boot 后查 uci show network.lan（仅 suite 合包轨；mode 轨由固件仓编译期固化）"
fi
box "密码状态    : grep '^root:' /etc/shadow（只显示 hash/状态，明文系统不存）"
printf '%s╚%s╝%s\n\n' "$P" "$L" "$Z"
