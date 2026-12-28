#!/bin/sh
# ==========================================================================
# R417 · /cgi-bin/ztjm-role 的 mode 轨只读测速兜底（ztjm.js 1.2s CGI 兜底路径）
#
# 主题仓 R405 三模式包不装 ztjm-role CGI；ztjm.js speedOnce() 在 ubus 路径
# 1.2 秒没回时兜底 GET /cgi-bin/ztjm-role?speed=1&ip=<对端>。
# 本仓补一个**只处理 speed** 的精简 CGI：
#   · 其它参数一律回 JSON 明确拒绝，不实现任何写类动作（mode 轨无切换、零配置下发）；
#   · 不改 uci、不碰主题包、不落盘、不启后台；只调本仓 nwrt-speed 出真值。
# suite 轨不注入本文件（主题包自带完整 ztjm-role CGI），避免覆盖。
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

if [ -n "$(qsv speed)" ]; then
  IP=$(urldecode "$(qsv ip)")
  /usr/sbin/nwrt-speed "$IP" 2>/dev/null
else
  printf '%s\n' '{"ok":false,"err":"R417 mode 轨 CGI 只提供测速（?speed=1）；无模式切换/无写类动作"}'
fi
exit 0
