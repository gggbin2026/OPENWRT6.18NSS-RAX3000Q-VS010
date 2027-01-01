#!/bin/sh
# ==========================================================================
# R417 · 桥接链路测速执行器（本仓编译期落的 /usr/sbin/nwrt-speed）
#
# 用户定调：测速软件装上、文件传输插件装上且能用；WDS 两端都能点测速，
#   点一下就出值，测的是「这一端 ↔ 那一端」的 WDS 4addr 网桥连接速率。
#
# 现行 mode 轨（主题仓 R405 三模式包）界面 ztjm.js 的 speedOnce() 走
#   POST /ubus {method:'call',params:['ztjm','speed',{ip}]}，1.2s 后 CGI 兜底
#   GET /cgi-bin/ztjm-role?speed=1&ip=。但 mode 轨包不装 ztjm-role 引擎，
#   没有 ubus 对象 ztjm、没有该 CGI → 点了直接「测速：未取到结果」（真断链）。
#   本仓 R417 注入 /usr/libexec/rpcd/ztjm + ACL + CGI 兜底，都调本执行器。
#
# 真值口径与主题仓 R394 speed_once() 同款：
#   · 只做 iperf3 -c <对端> -t 3 -P 1 -J 单次 3 秒单流，8 秒超时护栏；
#   · iperf3 -J 用 jsonfilter 精确取 sum_received / sum_sent 的 bits_per_second，
#     无 jsonfilter 才 awk 兜底取首个数值，绝不假设 1000/1200/2400；
#   · 目标 IP 留空自动按本端 role 取对端（client→ip_master .241 / 其余→ip_client .242），
#     与主题仓 speed_peer_ip() 一致，测的就是 WDS 桥接链路不是外网宽带；
#   · 失败明确报原因（缺 iperf3 / 对端 -s 没起 / 取不到数值），绝不编造 Mbps。
# 只读 uci、不写任何配置、不启后台进程、不常驻；对端 -s 由本仓 R221-U S99 自带。
# ==========================================================================
PATH=/usr/sbin:/usr/bin:/sbin:/bin
export PATH
SECS=3

jerr() { printf '{"ok":false,"err":"%s"}' "$1"; }

valid_ipv4() {
  case "$1" in ''|*[!0-9.]*) return 1 ;; esac
  # 四段、每段 0~255，不用 eval/不拼命令
  printf '%s' "$1" | awk -F. 'NF==4 && $1>=0 && $1<=255 && $2>=0 && $2<=255 && $3>=0 && $3<=255 && $4>=0 && $4<=255 {ok=1} END{exit !ok}' 2>/dev/null
}

peer_ip() {
  local role v
  role=$(cat /etc/ztjm/role 2>/dev/null || echo ap)
  case "$role" in
    client) v=$(uci -q get ztjm.global.ip_master 2>/dev/null); [ -n "$v" ] || v='172.10.10.241' ;;
    *)      v=$(uci -q get ztjm.global.ip_client 2>/dev/null); [ -n "$v" ] || v='172.10.10.242' ;;
  esac
  printf '%s' "$v"
}

IP=${1:-}
[ -n "$IP" ] || IP=$(peer_ip)
if ! valid_ipv4 "$IP"; then jerr 'IP 格式不合法（仅 IPv4）'; exit 1; fi

command -v iperf3 >/dev/null 2>&1 || {
  jerr '固件未安装 iperf3（R417 产物断言应已拦下，请核对编译日志）'; exit 1
}

if command -v timeout >/dev/null 2>&1; then
  OUT=$(timeout 8 iperf3 -c "$IP" -t "$SECS" -P 1 -J 2>/dev/null)
else
  OUT=$(iperf3 -c "$IP" -t "$SECS" -P 1 -J 2>/dev/null)
fi
[ -n "$OUT" ] || {
  jerr "未取到测速结果：请确认对端 WDS 已由 S99 起 iperf3 -s、两端 IP 互通"; exit 1
}

RX=''; TX=''
if command -v jsonfilter >/dev/null 2>&1; then
  RX=$(printf '%s' "$OUT" | jsonfilter -e '@.end.sum_received.bits_per_second' 2>/dev/null)
  TX=$(printf '%s' "$OUT" | jsonfilter -e '@.end.sum_sent.bits_per_second' 2>/dev/null)
fi
BPS="$RX"
# iperf3 -J 美化输出 "bits_per_second": 943450000 —— 正则容忍空白（主题仓 R300 实桩同款根修）
[ -n "$BPS" ] || BPS=$(printf '%s' "$OUT" | awk 'match($0,/"bits_per_second"[[:space:]]*:[[:space:]]*[0-9.]+/){v=substr($0,RSTART,RLENGTH);sub(/.*:/,"",v);gsub(/[^0-9.]/,"",v);print v;exit}' 2>/dev/null)
case "$BPS" in ''|*[!0-9.]*) BPS='' ;; esac
case "$RX" in ''|*[!0-9.]*) RX='' ;; esac
case "$TX" in ''|*[!0-9.]*) TX='' ;; esac
[ -n "$BPS" ] || { jerr '测速完成但未取到吞吐数值（对端 iperf3 -s 是否在跑？）'; exit 1; }

MBPS=$(awk -v b="$BPS" 'BEGIN{printf "%.1f",b/1000000}' 2>/dev/null)
RXM=$( [ -n "$RX" ] && awk -v b="$RX" 'BEGIN{printf "%.1f",b/1000000}' 2>/dev/null || printf 'null' )
TXM=$( [ -n "$TX" ] && awk -v b="$TX" 'BEGIN{printf "%.1f",b/1000000}' 2>/dev/null || printf 'null' )
[ -n "$MBPS" ] || { jerr '吞吐数值换算失败'; exit 1; }
logger -t nwrt-speed "R417 speed: ip=$IP tool=iperf3 ${MBPS}Mbps ${SECS}s（WDS 桥接链路单流）" 2>/dev/null || true
printf '{"ok":true,"ip":"%s","tool":"iperf3","mbps":%s,"rx_mbps":%s,"tx_mbps":%s,"secs":%s,"msg":"本端↔对端无线桥接链路，单次 %s 秒单流"}' \
  "$IP" "$MBPS" "$RXM" "$TXM" "$SECS" "$SECS"
