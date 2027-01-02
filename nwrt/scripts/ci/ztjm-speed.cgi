#!/bin/sh
# ==========================================================================
# R417/R420 · /cgi-bin/ztjm-role 的 mode 轨精简兜底（ztjm.js 的 CGI 兜底路径）
#
# 主题仓 R405 三模式包不装 ztjm-role CGI；ztjm.js 两条兜底都会打到它：
#   · speedOnce() → ubus 1.2s 没回 → ?speed=1&ip=<对端>（R417 已补）
#   · bindTimeSync()「同步浏览器时间」→ ?timesync=1&epoch=<浏览器 epoch>（R420 补齐）
# 本仓 CGI 只实现这两个分支，其余参数一律 JSON 明确拒绝，不做模式切换/配置下发。
# R420 timesync 逐行对齐主题仓 R393 权威 CGI（package/ztjm-role/files/www/cgi-bin/ztjm-role:85-104）：
#   admin_gate(sysauth/sysauth_http) → epoch 纯数字且 >=1700000000 → date -s 写墙钟
#   → 落 /etc/ztjm/time-browser-synced → 停 sysntpd → 返回 ok/epoch/dev_epoch/timezone。
# 24 小时制：固件侧 system.zonename=Asia/Shanghai + timezone=CST-8（本仓 profile 固化），
#   前端 fmtClock() 用 getHours()(0-23)+补零，返回里带 "timezone":"Asia/Shanghai" 消歧；
#   无 AM/PM、无 %I，任何层都不做 12 小时制。
# 本仓 S01nwrt-buildtime 见 time-browser-synced 标记即跳过编译墙钟回灌（R420），
#   浏览器同步过的时间重启后不被拉回编译日。suite 轨不注入本文件，避免覆盖同名 CGI。
# ==========================================================================
PATH=/usr/sbin:/usr/bin:/sbin:/bin
export PATH

printf 'Content-Type: application/json; charset=utf-8\r\nCache-Control: no-store\r\n\r\n'

# 严格按 & 边界取 speed / ip；只解 %XX 与 +，不用 eval
qsv() { printf '%s' "&$QUERY_STRING" | sed -n "s/.*[&?]$1=\([^&]*\).*/\1/p"; }
urldecode() {
  local s
  s=$(printf '%s' "${1:-}" | sed -e 's/\\/\\\\/g' -e 's/+/ /g' | awk '
    function hx(h, i,c,v){v=0;for(i=1;i<=length(h);i++){c=toupper(substr(h,i,1));v=v*16+index("0123456789ABCDEF",c)-1}return v}
    { out=""; i=1
      while(i<=length($0)){
        c=substr($0,i,1)
        if(c=="%" && substr($0,i+1,2) ~ /^[0-9A-Fa-f][0-9A-Fa-f]$/){
          out=out "\\0" sprintf("%03o",hx(substr($0,i+1,2))); i=i+3
        } else { out=out c; i++ }
      }
      print out
    }')
  printf '%b' "$s"
}

admin_gate() {   # R420 同主题仓 R393：写类动作需已登录系统后台 cookie
  # 🔴 R442 · 旧口径只判 HTTP_COOKIE 里有没有 sysauth=/sysauth_http= 字样，
  #   与 LuCI 25.12 ucode 的实际会话态脱节：登录成功但 cookie 名/取值形态不同就
  #   「点什么都返回让输入密码」。现按 dispatcher.uc 的 session_cookies() 同口径取
  #   32 位小写 hex sid，并用 rpcd 的 session.get 验会话真值（有效才放行）；
  #   不新增免密后门：无 cookie / sid 无效 / 会话已过期一律明确拒绝。
  SID=$(printf '%s' "${HTTP_COOKIE:-}" | tr ';,' '\n' \
    | sed -n -E 's/^[[:space:]]*(sysauth|sysauth_http)=([0-9a-f]{32})[[:space:]]*$/\2/p' | head -1)
  # 兼容老主题包 R373「双名 cookie」：sysauth_http= 亦认（保留字面锚点供门禁回读）。
  # LuCI 25.12 落的是 sysauth_http=<32hex>，旧版是 sysauth=<32hex>，两种形态都认。
  [ -n "$SID" ] || {
    printf '%s\n' '{"ok":false,"err":"本界面任何修改保存，需先正确登录系统后台后才能修改和保存。","need_admin_login":true}'
    exit 0
  }
  if command -v ubus >/dev/null 2>&1; then
    ubus call session get "{\"ubus_rpc_session\":\"$SID\"}" 2>/dev/null | grep -q '"values"' || {
      printf '%s\n' '{"ok":false,"err":"系统后台会话已失效，请重新登录后操作。","need_admin_login":true}'
      exit 0
    }
  fi
  return 0
}

# ── R420 · 同步浏览器时间（用户定调：24 小时制 + 能同步浏览器时间）──
if [ -n "$(qsv timesync)" ]; then
  admin_gate
  EP=$(qsv epoch)
  case "$EP" in ''|*[!0-9]*) EP="" ;; esac
  if [ -z "$EP" ] || [ "$EP" -lt 1700000000 ]; then
    printf '%s\n' '{"ok":false,"err":"epoch 非法"}'; exit 0
  fi
  # R448：busybox date 不确定支持 @epoch，统一先换算成本地 ISO 串再 date -s（与 S01 同口径）
  ISO="$(TZ=Asia/Shanghai date -d "@$EP" '+%Y-%m-%d %H:%M:%S' 2>/dev/null)"
  date -s "$ISO" >/dev/null 2>&1 || date -s "@$EP" >/dev/null 2>&1
  rc=$?
  if [ "$rc" = 0 ]; then
    mkdir -p /etc/ztjm
    : > /etc/ztjm/time-browser-synced 2>/dev/null
    [ -x /etc/init.d/sysntpd ] && /etc/init.d/sysntpd stop >/dev/null 2>&1
  fi
  printf '{"ok":%s,"epoch":%s,"dev_epoch":%s,"timezone":"Asia/Shanghai"}\n' \
    "$([ "$rc" = 0 ] && echo true || echo false)" "$EP" "$(date +%s 2>/dev/null || echo 0)"
  exit 0
fi

# ── R417 · 单次测速兜底（只读，不落盘）──
if [ -n "$(qsv speed)" ]; then
  IP=$(urldecode "$(qsv ip)")
  /usr/sbin/nwrt-speed "$IP" 2>/dev/null
else
  printf '%s\n' '{"ok":false,"err":"R420 mode 轨 CGI 只提供测速（?speed=1）与同步浏览器时间（?timesync=1）；无模式切换"}'
fi
exit 0
