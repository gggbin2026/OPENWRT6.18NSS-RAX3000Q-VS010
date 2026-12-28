#!/bin/sh
# R222-A · 按模式固化出厂真值（配置由固件仓自己解决，不再依赖运行期切模式）
# 用法: apply-mode-profile.sh <ap|wds-master|wds-client> <openwrt/files 目录> [suite|mode]
# R405：第三参 mode = 主题仓三模式包轨（主题包零配置下发），固件仓再固化
#       uhttpd(index_page=ztjm.html) + /etc/config/wireless(编译期 radio 段)；
#       suite = 合包 schema 轨，沿用 R222-C 链、不写 uhttpd/wireless（R411：轨判定与版本号无关）。
# 真值源: nwrt/config/ztjm-mode-profiles/<mode>.conf（主题仓最新设置清单 R386+R387~R403
#         补编 + 5.4.213 三份备份语义真值，逐字固化在本仓）。
# 机理: 主题仓 ztjm-entry 根入口按 /etc/ztjm/role 真值分流 ap.htm / wds.htm；
#       引擎 boot 读到 role 后 apply "<role>" force=1 一次落齐该模式全部配置。
#       本仓编译期把 role / mode-locked / conffile 写进 files/，
#       include/image.mk 的 prepare_rootfs 在 apk 装包之后用 files/ 覆盖 → 出厂即锁定。
set -eu
MODE="${1:-}"; FILES="${2:-}"
TRACK="${3:-${ZTJM_PACKAGE_TRACK:-suite}}"
[ "$TRACK" = "mode" ] || TRACK=suite
case "$MODE" in
  ap)          ROLE=ap;      PAGE=ap.htm;  IP=172.10.10.241; LABEL='AP 模式';
               HOST='AP-<MAC>'; HOST_KIND=ap-mac; SSID5=WDS-Z;  KEY5=WDS123456; SSIDAP=AP_WIFI; KEYAP=12345678;
               STP=0; SNOOP=1; MODE5=ap;  WDS=0; BAND24=1; SSID24=AP_WIFI; KEY24=12345678 ;;
  wds-master)  ROLE=master;  PAGE=wds.htm; IP=172.10.10.241; LABEL='WDS 主模式';
               HOST=WDS-Z;    HOST_KIND=fixed; SSID5=WDS-Z;  KEY5=WDS123456; SSIDAP=AP_WIFI; KEYAP=12345678;
               STP=1; SNOOP=0; MODE5=ap;  WDS=1; BAND24=0; SSID24=AP_WIFI; KEY24=12345678 ;;
  wds-client)  ROLE=client;  PAGE=wds.htm; IP=172.10.10.242; LABEL='WDS 客户端模式';
               HOST=WDS-K;    HOST_KIND=fixed; SSID5=WDS-Z;  KEY5=WDS123456; SSIDAP=AP_WIFI; KEYAP=12345678;
               STP=1; SNOOP=0; MODE5=sta; WDS=1; BAND24=0; SSID24=AP_WIFI; KEY24=12345678 ;;
  *) echo "::error::R222-A 未知模式 $MODE（只允许 ap / wds-master / wds-client）"; exit 1 ;;
esac
[ -n "$FILES" ] && [ -d "$FILES" ] || { echo "::error::R222-A files 目录不存在：$FILES"; exit 1; }
SRC="$(cd "$(dirname "$0")/../../config/ztjm-mode-profiles" && pwd)/$MODE.conf"
[ -s "$SRC" ] || { echo "::error::R222-A 模式出厂真值缺失：$MODE.conf"; exit 1; }
# 🔴 R407 分轨前置：
#   suite 轨（旧合包）→ 主题包必须已解包 /etc/config/ztjm（34 项映射由主件保证），本仓覆写；
#   mode 轨（v1.0.62 三模式包）→ 主题包零配置下发、不装 /etc/config/ztjm，
#     由本仓下面 cp "$SRC" 自己创建（固件仓出厂真值，不依赖主题包）。
if [ "$TRACK" != "mode" ]; then
  [ -s "$FILES/etc/config/ztjm" ] || { echo "::error::R222-A 主题包 /etc/config/ztjm 未落地，不能覆写"; exit 1; }
fi
mkdir -p "$FILES/etc/ztjm"
# 🔴 R407：mode 轨主题包零配置下发、不装 /etc/config/ 目录；本仓自己建目录再 cp 出厂 conffile。
mkdir -p "$FILES/etc/config"
cp -f "$SRC" "$FILES/etc/config/ztjm"
printf '%s\n' "$ROLE" > "$FILES/etc/ztjm/role"
printf '%s\n' "$MODE" > "$FILES/etc/ztjm/mode-locked"
# 🔴 R222-B · 配置由固件仓自己解决（用户定调）：编译期按模式固化 uci 真值，
#   不再把 network / system / dhcp 全交给主题包运行期下发。
#   真值依据：主题仓 firmware-integration/最新配置与设置清单-R386.md（含 R387~R403 补编）
#             + 5.4.213 三份备份语义真值（network.lan.ipaddr / hostname / wireless iface）。
#   R222-C 补：AP 设备名 = AP-<本机 MAC>（同 mac_id() 取法）；用户后台改 IP/设备名后
#   （/etc/ztjm/user-config 标记）本出厂链整体跳过，绝不回滚用户值。
#   只 `uci set` 关键键、不覆盖整份 /etc/config/network（保留上游 6.18 DSA br-lan 与
#   bridge-netfix 按 sysfs 补桥成员）。R405 mode 轨按主题仓建议编译期就产出
#   带 wifi-device(radio) 的段（band/type 归一，不编造 path/phy，S97 仍作兜底）；
#   suite 轨仍由 wifi config / 本仓 S97 在射频就绪后生成，避开 R221-X 的时序坑。
mkdir -p "$FILES/etc/uci-defaults"
cat > "$FILES/etc/ztjm/mode-profile.env" <<EOF
# R222-B · 本仓编译期按模式固化的出厂真值（只读数据，供 uci-defaults / 诊断 / 产物实证）
MODE_ID='$MODE'
MODE_ROLE='$ROLE'
MODE_LABEL='$LABEL'
MODE_PAGE='$PAGE'
MODE_IP='$IP'
MODE_MASK='255.255.252.0'
MODE_HOST='$HOST'
MODE_HOST_KIND='$HOST_KIND'
MODE_SSID5='$SSID5'
MODE_KEY5='$KEY5'
MODE_SSID_AP='$SSIDAP'
MODE_KEY_AP='$KEYAP'
MODE_SSID24='$SSID24'
MODE_KEY24='$KEY24'
MODE_STP='$STP'
MODE_SNOOP='$SNOOP'
MODE_5G_MODE='$MODE5'
MODE_WDS='$WDS'
MODE_BAND24='$BAND24'
MODE_TRACK='$TRACK'
MODE_ENTRY_PAGE='ztjm.html'
MODE_WIFI='AX-ONLY'
EOF
cat > "$FILES/etc/uci-defaults/99-nwrt-mode-profile" <<'EOS'
#!/bin/sh
# R222-B · 固件仓按模式固化出厂真值（uci-defaults 首次开机跑一次后自删）
# 只 uci set 关键键；不覆盖整份 /etc/config/network、不写 wifi-device(radio) 探测段。
# 🔴 R408 用户定调「无线一定要 AX 模式，其它模式不要」：出厂链把任何非 HE 的 htmode
#   归一回 5G HE160 / 2G HE40，不动用户 SSID / 信道 / 加密 / 功率；用户配置标记存在时
#   仍按 R222-C 守卫整体跳过，不回滚用户值（只拦「非 AX 模式」，不拦 AX 内频宽）。
. /etc/ztjm/mode-profile.env 2>/dev/null || exit 0
# 🔴 R222-C · 用户已在系统后台保存过配置（改 IP / 设备名等）→ 本仓出厂链一律不碰 uci，
#   用户值原样保留、开机不回滚。/etc/ztjm/user-config 由后台 cfgsave 落的标记，
#   主题仓引擎 boot 见它也不 force 回灌；本仓 uci-defaults 自身跑完一次即被系统删除。
if [ -f /etc/ztjm/user-config ]; then
  logger -t nwrt-mode-profile "R222-C 已存在用户配置标记，跳过出厂 uci 固化（IP / 设备名可保存不回滚）"
  exit 0
fi
[ -f /etc/config/network ] && {
  uci -q set network.lan.proto='static'
  uci -q set network.lan.ipaddr="$MODE_IP"
  uci -q set network.lan.netmask="$MODE_MASK"
  uci -q commit network
}
[ -f /etc/config/system ] && {
  # R222-C · AP 设备名 = AP-<本机 MAC>（R393 口径）；与主题仓引擎 mac_id() 同取法，
  #   由固件仓自己生成，不依赖主题包运行期写主机名。取不到 MAC 时同款回退 000000000000。
  _hn="$MODE_HOST"
  if [ "$MODE_HOST_KIND" = "ap-mac" ]; then
    _mid=$(uci -q get network.globals.ila_mac 2>/dev/null)
    [ -z "$_mid" ] && _mid=$(cat /sys/class/net/br-lan/address 2>/dev/null)
    [ -z "$_mid" ] && _mid=$(cat /sys/class/net/eth0/address 2>/dev/null)
    [ -z "$_mid" ] && _mid="000000000000"
    _mid=$(echo "$_mid" | tr -d ':' | tr '[:lower:]' '[:upper:]')
    _hn="AP-$_mid"
  fi
  uci -q set system.@system[0].hostname="$_hn"
  uci -q set system.@system[0].zonename='Asia/Shanghai'
  uci -q set system.@system[0].timezone='CST-8'
  uci -q commit system
}
[ -f /etc/config/dhcp ] && { uci -q set dhcp.lan.ignore='1'; uci -q commit dhcp; }
# 🔴 R408 · AX 唯一模式收敛（用户定调：无线一定要 AX，其它模式不要）
#   运行期 wifi config / 引擎若写出 VHT/HT/NOHT 等非 HE htmode，首启即按 band 归一回 HE；
#   只改 htmode 一项，SSID/信道/加密/功率/用户配置一律不动；R222-C 守卫已在上方先行生效。
if [ -f /etc/config/wireless ] && uci show wireless 2>/dev/null | grep -q '=wifi-device$'; then
  _axfix=0
  for _d in $(uci show wireless 2>/dev/null | sed -n 's/^wireless\.\([^=]*\)=wifi-device$/\1/p'); do
    _hm=$(uci -q get "wireless.$_d.htmode" 2>/dev/null || true)
    case "$_hm" in HE20|HE40|HE80|HE160) continue ;; *) ;; esac
    _bd=$(uci -q get "wireless.$_d.band" 2>/dev/null || true)
    case "$_bd" in 5g) _new=HE160 ;; 2g) _new=HE40 ;; *) _new=HE160 ;; esac
    uci -q set "wireless.$_d.htmode=$_new"
    logger -t nwrt-mode-profile "R408 AX-only 归一：wireless.$_d.htmode $_hm -> $_new（拒绝非 AX 模式）"
    _axfix=1
  done
  [ "$_axfix" = "1" ] && uci -q commit wireless
fi
[ -f /etc/config/ztjm ] && {
  uci -q set ztjm.global.ip_ap='172.10.10.241'
  uci -q set ztjm.global.ip_master='172.10.10.241'
  uci -q set ztjm.global.ip_client='172.10.10.242'
  uci -q set ztjm.global.mask="$MODE_MASK"
  uci -q set ztjm.global.lan_proto='static'
  uci -q set ztjm.global.stp="$MODE_STP"
  uci -q set ztjm.global.dhcp_snooping="$MODE_SNOOP"
  uci -q set ztjm.global.country='CN'
  uci -q set ztjm.global.timezone='Asia/Shanghai'
  uci -q set ztjm.global.ntp='172.10.10.254'
  uci -q set ztjm.global.txpower='28'
  uci -q set ztjm.global.channel='auto'
  uci -q commit ztjm
}
# 无线业务真值：**仅 suite 轨**在已有 wifi-iface 段时按模式补写；不建 radio 段、不改探测产物。
# R405 mode 轨：/etc/config/wireless 已由固件仓编译期固化（radio 段 + 业务 iface 段），
#   主题包零配置下发，这里不再二次写，避免覆盖编译期真值。
# 射频就绪后由本仓 S97 的 wifi config + wifi reload 与引擎 apply 同值收敛兜底。
if [ "$MODE_TRACK" = "suite" ] && [ -f /etc/config/wireless ] && uci show wireless 2>/dev/null | grep -q '=wifi-iface'; then
  _n=0
  for _s in $(uci show wireless 2>/dev/null | sed -n 's/^wireless\.\([^=]*\)=wifi-iface$/\1/p'); do
    _n=$((_n + 1))
    if [ "$_n" = "1" ]; then
      uci -q set "wireless.$_s.ssid=$MODE_SSID5"
      uci -q set "wireless.$_s.key=$MODE_KEY5"
      uci -q set "wireless.$_s.mode=$MODE_5G_MODE"
      uci -q set "wireless.$_s.encryption=psk2+ccmp"
      uci -q set "wireless.$_s.network=lan"
      uci -q set "wireless.$_s.disabled=0"
      [ "$MODE_WDS" = "1" ] && uci -q set "wireless.$_s.wds=1" || uci -q delete "wireless.$_s.wds" 2>/dev/null
    else
      uci -q set "wireless.$_s.ssid=$MODE_SSID24"
      uci -q set "wireless.$_s.key=$MODE_KEY24"
      uci -q set "wireless.$_s.mode=ap"
      uci -q set "wireless.$_s.encryption=psk2+ccmp"
      uci -q set "wireless.$_s.network=lan"
      uci -q set "wireless.$_s.disabled=$((1 - MODE_BAND24))"
      uci -q delete "wireless.$_s.wds" 2>/dev/null
    fi
  done
  uci -q commit wireless
fi
logger -t nwrt-mode-profile "R405/R222-C $MODE_ID（轨=$MODE_TRACK）：固件仓出厂真值已落（role=$MODE_ROLE ip=$MODE_IP host=$_hn；用户配置存在则跳过不回滚）"
exit 0
EOS
chmod 755 "$FILES/etc/uci-defaults/99-nwrt-mode-profile"
# 🔴 R405 · 主题仓三模式包轨：主题包不再下发任何配置，固件仓编译期全固化。
#   R411 消歧：suite 轨（合包 schema）保持 R222-C 原链，下面整段不执行；与版本号无关。
if [ "$TRACK" = "mode" ]; then
  # ① 根入口：主题包装 /www/ztjm.html（内含跳 /cgi-bin/ztjm-entry），固件仓写 uhttpd。
  #    不装 /www/index.html（归 luci-base）、不写 /etc/config/uhttpd 之外任何主题包配置。
  mkdir -p "$FILES/etc/config"
  cat > "$FILES/etc/config/uhttpd" <<'EOU'
config uhttpd 'main'
	option cgi_prefix '/cgi-bin'
	list index_page 'ztjm.html'
EOU
  # ② 无线：编译期就产出带 wifi-device(radio) 的段，按模式分 AP 双频 / WDS 主 5G / WDS 客 5G。
  #    🔴 R408 补记用户定调：WDS 2.4G 整段关（radio0 + iface 均 disabled=1）、只开 5G；
  #    AP 双频全开（radio0 + radio1 均 disabled=0）。下面 _d24=$((1 - BAND24)) 即该口径。
  #    6.18 mainline mac80211：只写 band/type/htmode/country/channel/txpower 与业务 iface，
  #    path/phy 由驱动探测（不编造），S97 在射频就绪后仍作有限兜底。
  _wdsopt=''; [ "$WDS" = "1" ] && _wdsopt="	option wds '1'
"
  _d24=$((1 - BAND24))
  cat > "$FILES/etc/config/wireless" <<EOW
# R408 · 固件仓编译期固化的模式无线真值（$LABEL / role=$ROLE / AX-ONLY：仅 802.11ax HE）
config wifi-device 'radio1'
	option type 'mac80211'
	option band '5g'
	option country 'CN'
	option channel 'auto'
	option htmode 'HE160'
	option txpower '28'
	option disabled '0'

config wifi-iface 'default_radio1'
	option device 'radio1'
	option network 'lan'
	option mode '$MODE5'
	option ssid '$SSID5'
	option encryption 'psk2+ccmp'
	option key '$KEY5'
	option disabled '0'
$(printf '%b' "$_wdsopt")
config wifi-device 'radio0'
	option type 'mac80211'
	option band '2g'
	option country 'CN'
	option channel 'auto'
	option htmode 'HE40'
	option txpower '28'
	option disabled '$_d24'

config wifi-iface 'default_radio0'
	option device 'radio0'
	option network 'lan'
	option mode 'ap'
	option ssid '$SSID24'
	option encryption 'psk2+ccmp'
	option key '$KEY24'
	option disabled '$_d24'
EOW
  # 🔴 R408 · AX-only 硬断言：编译期 wireless 里每个 wifi-device 的 htmode 只允许 HE*，
  #   禁止 VHT/HT/NOHT/11a/11g/11ac/11n 等任何非 AX 模式；radio1 必 HE160、radio0 必 HE40。
  W="$FILES/etc/config/wireless"
  ! grep -qE "option htmode '(VHT|HT|NOHT|11a|11g|11ac|11n)" "$W" \
    || { echo "::error::R408 编译期 wireless 混入非 AX 的 htmode（只允许 HE160/HE40）"; exit 1; }
  [ "$(grep -c "^[[:space:]]*option htmode 'HE" "$W")" = "2" ] \
    || { echo "::error::R408 编译期 wireless 的 HE htmode 段数不是 2"; exit 1; }
  grep -qF "option htmode 'HE160'" "$W" || { echo "::error::R408 5G 未固化 HE160（AX 160MHz）"; exit 1; }
  grep -qF "option htmode 'HE40'" "$W" || { echo "::error::R408 2.4G 未固化 HE40（AX 40MHz）"; exit 1; }
  ! grep -qE "option (hwmode|htmode) '[^H]" "$W" \
    || { echo "::error::R408 编译期 wireless 混入非 HE 模式项"; exit 1; }
  # 真值源 conffile 同样锁 AX（主题仓 R386 口径：11axa/11axg + HE160/HE40）
  grep -qF "option hwmode_5g '11axa'" "$SRC" || { echo "::error::R408 真值源 5G 非 11axa"; exit 1; }
  grep -qF "option hwmode_24 '11axg'" "$SRC" || { echo "::error::R408 真值源 2.4G 非 11axg"; exit 1; }
  grep -qF "option htmode_5g 'HE160'" "$SRC" || { echo "::error::R408 真值源 5G 非 HE160"; exit 1; }
  grep -qF "option htmode_24 'HE40'" "$SRC" || { echo "::error::R408 真值源 2.4G 非 HE40"; exit 1; }
  echo "[mode] R408 AX-only 硬断言：wireless 仅 HE160/HE40 + conffile 11axa/11axg，其它模式不要 ✅"
  # 🔴 R408 补记 · 用户补充定调：WDS 模式下 2.4G 关闭、只开启 5G；AP 模式 2.4G 和 5G 都开启。
  #   与产物 rootfs 断言共用 check-dualband.py 一份真值：逐段核 radio + iface 的 disabled。
  _exp=$((1 - BAND24))
  python3 "$(dirname "$0")/check-dualband.py" "$W" "$_exp" \
    || { echo "::error::R408 补记 编译期 wireless 双频开闭与模式不符（WDS 只开 5G / AP 双频全开）"; exit 1; }
  # ③ 登录口令：files/etc/shadow 由本仓 R209 已固化 admin hash，此处只回读不重写。
  grep -qF 'root:$1$nwrt2026$' "$FILES/etc/shadow" 2>/dev/null || { echo "::error::R405 固件仓 root 口令 hash 缺失（主题包不碰 /etc/shadow）"; exit 1; }
  echo "[mode] R405 mode 轨：uhttpd index_page=ztjm.html / wireless radio 段($LABEL) / shadow 口令回读 OK"
fi
# 系统后台仍可设置配置；R407 分轨处理「切换模式」歧义：
#   suite 轨（旧合包带模式页签）→ 隐藏页签与三枚切模式按钮；
#   mode 轨（R405 三模式包天然无切换、无角色按钮）→ 反向核验不许混入，天然锁定。
ADMIN="$FILES/www/luci-static/ztjm/admin.htm"
if [ "$TRACK" = "mode" ]; then
  [ -s "$ADMIN" ] || { echo "::error::R407 模式包装配树缺 admin.htm（系统后台）"; exit 1; }
  ! grep -qE 'data-tab="mode"|data-ztjm-role=' "$ADMIN" \
    || { echo "::error::R407 模式包混入切换模式页签/按钮（R405 真包应天然无）"; exit 1; }
  echo "[mode] R407 mode 轨：admin.htm 天然无模式切换页签/按钮，无需注入 hidden"
else
  if [ -s "$ADMIN" ]; then
    sed -i 's/data-tab="mode"/data-tab="mode" hidden/' "$ADMIN"
    sed -i 's/data-ztjm-role=/data-ztjm-role-hidden=/g' "$ADMIN"
    grep -q 'data-tab="mode" hidden' "$ADMIN" || { echo "::error::R222-A 系统后台模式页签未锁定"; exit 1; }
  fi
fi
# 硬断言：三件逐字节一致 + role 真值 + 入口分流目标
[ "$(cat "$FILES/etc/ztjm/role")" = "$ROLE" ] || { echo "::error::R222-A role 真值不符"; exit 1; }
[ "$(cat "$FILES/etc/ztjm/mode-locked")" = "$MODE" ] || { echo "::error::R222-A mode-locked 不符"; exit 1; }
cmp -s "$SRC" "$FILES/etc/config/ztjm" || { echo "::error::R222-A 出厂 conffile 与本仓真值源不一致"; exit 1; }
grep -q "role=$ROLE" "$SRC" || { echo "::error::R222-A 真值源缺 role 声明"; exit 1; }
[ -s "$FILES/etc/ztjm/mode-profile.env" ] || { echo "::error::R222-B 模式真值数据缺失"; exit 1; }
[ -x "$FILES/etc/uci-defaults/99-nwrt-mode-profile" ] || { echo "::error::R222-B 模式 uci-defaults 缺失或不可执行"; exit 1; }
grep -qF "MODE_IP='$IP'" "$FILES/etc/ztjm/mode-profile.env" || { echo "::error::R222-B 模式 IP 真值不符"; exit 1; }
grep -qF "MODE_HOST='$HOST'" "$FILES/etc/ztjm/mode-profile.env" || { echo "::error::R222-B 模式主机名真值不符"; exit 1; }
grep -qF "MODE_HOST_KIND='$HOST_KIND'" "$FILES/etc/ztjm/mode-profile.env" || { echo "::error::R222-C 主机名取法标记不符"; exit 1; }
grep -qF '/etc/ztjm/user-config' "$FILES/etc/uci-defaults/99-nwrt-mode-profile" || { echo "::error::R222-C 用户配置不回滚守卫缺失"; exit 1; }
grep -qF '_hn="AP-$_mid"' "$FILES/etc/uci-defaults/99-nwrt-mode-profile" || { echo "::error::R222-C AP-MAC 设备名生成缺失"; exit 1; }
grep -qF "MODE_WDS='$WDS'" "$FILES/etc/ztjm/mode-profile.env" || { echo "::error::R222-B 模式 WDS 真值不符"; exit 1; }
grep -qF "MODE_STP='$STP'" "$FILES/etc/ztjm/mode-profile.env" || { echo "::error::R222-B 模式 STP 真值不符"; exit 1; }
grep -qF 'network.lan.ipaddr="$MODE_IP"' "$FILES/etc/uci-defaults/99-nwrt-mode-profile" || { echo "::error::R222-B uci-defaults 未固化 network 真值"; exit 1; }
grep -qF "MODE_TRACK='$TRACK'" "$FILES/etc/ztjm/mode-profile.env" || { echo "::error::R405 模式包轨标记不符"; exit 1; }
if [ "$TRACK" = "mode" ]; then
  grep -qF "list index_page 'ztjm.html'" "$FILES/etc/config/uhttpd" || { echo "::error::R405 固件仓未固化 uhttpd 根入口 ztjm.html"; exit 1; }
  grep -qF "option cgi_prefix '/cgi-bin'" "$FILES/etc/config/uhttpd" || { echo "::error::R405 uhttpd cgi_prefix 未固化"; exit 1; }
  grep -qF 'config wifi-device' "$FILES/etc/config/wireless" || { echo "::error::R405 编译期 radio 段缺失"; exit 1; }
  grep -qF "option ssid '$SSID5'" "$FILES/etc/config/wireless" || { echo "::error::R405 5G SSID 真值未固化"; exit 1; }
  grep -qF "option country 'CN'" "$FILES/etc/config/wireless" || { echo "::error::R405 国家码 CN 未固化"; exit 1; }
  if [ "$WDS" = "1" ]; then
    grep -qF "option wds '1'" "$FILES/etc/config/wireless" || { echo "::error::R405 WDS 真值未固化"; exit 1; }
  fi
  [ ! -s "$FILES/www/index.html" ] || { echo "::error::R405 mode 轨不应装 /www/index.html"; exit 1; }
fi
echo "[mode] R405/R222-C 出厂 uci 真值已固化（轨=$TRACK）：$MODE / ip=$IP/22 / host=$HOST / stp=$STP / snoop=$SNOOP / 5G=$MODE5 wds=$WDS"
echo "[mode] R222-A 已固化 $LABEL：role=$ROLE / $PAGE / $IP/22 / conffile=$MODE.conf / 模式页签已锁"
echo "[mode] R222-A 出厂配置由固件仓自己解决，刷完输 IP 即该模式界面，无需切换"
