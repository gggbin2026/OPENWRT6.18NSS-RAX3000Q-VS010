# R111 · TTL 串口登录后显示实际管理地址（只读，零 fork 常驻）
IP=$(ip -4 -o addr show dev br-lan 2>/dev/null | awk '{print $4}' | head -1)
case "$IP" in ''|169.254.*) IP='172.10.10.241/22 (默认 · 未生效，跑 health-fix)' ;; esac
printf '  管理地址 : http://%s   [br-lan / 电脑手动设 172.10.10.x / 255.255.252.0]\n' "${IP%%/*}"
printf '  固件     : %s  role=%s  phy=%s 个  5G=%s/%s\n' \
  "$(cat /etc/nwrt/profile 2>/dev/null || echo '?')" \
  "$(grep -m1 '^role=' /etc/nwrt/user.cfg 2>/dev/null | cut -d= -f2-)" \
  "$(ls -1 /sys/class/ieee80211 2>/dev/null | wc -l)" \
  "$(uci -q get wireless.radio1.channel 2>/dev/null || echo '-')" \
  "$(uci -q get wireless.radio1.htmode 2>/dev/null || echo '-')"
