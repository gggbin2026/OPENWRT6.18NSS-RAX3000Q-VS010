#!/bin/sh
# ztjm-model.sh — ZTJM 型号/平台识别（IPQ5000 / qualcommax-ipq50xx 优化版）
#
# 设计原则（对应仓库《配置清单》铁律）：
#   1. 只读设备真实信息，不硬编码任何机型、速率、dBm
#   2. 取不到一律返回 "--"，禁止回退到示例值
#   3. 型号显示优先用 model，board_name 只作补充，避免 IPQ 平台显示成
#      "Qualcomm Technologies, Inc. IPQ5018/AP-MP02.1" 这种开发板串
#
# 依赖：ubus(可选) / iwinfo / iw / uci；均无输出时返回 "--"

ZTJM_NA="--"

# ---------- 基础读取 ----------
_ztjm_trim() { echo "$1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'; }

# 读 /tmp/sysinfo/{model,board_name}，缺失返回空
_ztjm_sysinfo() {
	local f="/tmp/sysinfo/$1"
	[ -r "$f" ] || return 0
	head -n1 "$f" 2>/dev/null | tr -d '\000'
}

# ---------- 平台判定 ----------
# 返回: qcom | mtk | other
ztjm_platform() {
	local bn
	bn="$(_ztjm_sysinfo board_name)"
	case "$bn" in
		qcom,*|ipq*) echo "qcom" ;;
		mediatek,*|mtk*|ralink,*) echo "mtk" ;;
		*) echo "other" ;;
	esac
}

# SoC 代号：从 board_name / compatible 提取，如 qcom,ipq5018-mp02.1 -> IPQ5018
ztjm_soc() {
	local bn up comp
	bn="$(_ztjm_sysinfo board_name)"
	bn="${bn##*,}"
	up="$(echo "$bn" | tr '[:lower:]' '[:upper:]')"
	# 用通配符包裹，兼容 "IPQ5018"、"IPQ5018-MP02.1"、"QCOM,IPQ5018-AP-MP02.1"
	case "$up" in
		*IPQ5018*|*IPQ5000*) echo "IPQ5000"; return ;;  # RAX3000Q / VS010 等
		*IPQ6018*) echo "IPQ6000"; return ;;
		*IPQ807*)  echo "IPQ807x"; return ;;
		*MT7981*)  echo "MT7981"; return ;;
		*MT7986*)  echo "MT7986"; return ;;
	esac
	# 回退：board_name 是 "qcom,cmcc-rax3000q" 这类厂商型号写法时不含 SoC 代号，
	# 改从 /proc/device-tree/compatible 的后续项取（如 qcom,ipq5018）
	comp="$(tr '\000' '\n' < /proc/device-tree/compatible 2>/dev/null | tail -n +2)"
	up="$(echo "$comp" | tr '[:lower:]' '[:upper:]')"
	case "$up" in
		*IPQ5018*|*IPQ5000*) echo "IPQ5000" ;;
		*IPQ6018*) echo "IPQ6000" ;;
		*IPQ807*)  echo "IPQ807x" ;;
		*MT7981*)  echo "MT7981" ;;
		*MT7986*)  echo "MT7986" ;;
		*)        echo "$ZTJM_NA" ;;
	esac
}

# ---------- 型号（界面“设备型号”栏用这个）----------
# 规则：
#   * model 字段可用时，清洗掉厂商前缀噪音（Qualcomm Technologies, Inc. 等）
#   * 清洗后仍是开发板串（含 IPQ5018/AP-MP0x 这类）时，回退到 board_name 的可读部分
#   * 全都没读到 -> "--"
ztjm_hw_model() {
	local m bn plat
	m="$(_ztjm_sysinfo model)"
	[ -n "$m" ] || m="$(tr -d '\000' < /proc/device-tree/model 2>/dev/null)"
	m="$(_ztjm_trim "$m")"

	# 去掉常见厂商/开发板前缀噪音
	m="$(echo "$m" | sed \
		-e 's/^Qualcomm Technologies, Inc\.//I' \
		-e 's/^Qualcomm[^,]*Inc\.//I' \
		-e 's/^CMCC //I' -e 's/^China Mobile //I' \
		-e 's/^GL-iNet //I' -e 's/^Yuncore //I' \
		-e 's/  */ /g')"

	# 开发板串特征：IPQ5018/AP-MP、IPQ5018/AP-RDP、含 "Reference Board" 等
	if echo "$m" | grep -qiE 'IPQ[0-9]+/AP-(MP|RDP)|Reference ?Board|EVK|Development'; then
		bn="$(_ztjm_sysinfo board_name)"
		bn="${bn##*,}"
		# qcom,cmcc-rax3000q -> CMCC RAX3000Q（按 - 拆厂商与型号）
		case "$bn" in
			*-*)
				vendor="$(echo "${bn%%-*}" | tr '[:lower:]' '[:upper:]')"
				# 每个连字符段整体大写（RAX3000Q / AX850 这类型号串）
				model="$(echo "${bn#*-}" | tr '-' ' ' | tr '[:lower:]' '[:upper:]')"
				m="$vendor $model"
				;;
			*) m="$(ztjm_soc)" ;;
		esac
	fi

	[ -n "$m" ] || { echo "$ZTJM_NA"; return 0; }
	plat="$(ztjm_platform)"
	# qcom 平台额外标注 SoC，便于现场区分 IPQ5000 / IPQ807x
	if [ "$plat" = "qcom" ] && ! echo "$m" | grep -qi "$(ztjm_soc)"; then
		echo "$m ($(ztjm_soc))"
	else
		echo "$m"
	fi
}

# ---------- 无线接口枚举（ath11k: phy0-ap0 / phy0-sta0 / phy1-ap0）----------
# 输出：每行 "ifname phy mode band channel"
ztjm_wifi_list() {
	if command -v ubus >/dev/null 2>&1 && ubus list iwinfo >/dev/null 2>&1; then
		ubus call iwinfo devices 2>/dev/null | \
		jsonfilter -a -e '@.devices[@]' 2>/dev/null | while read -r dev; do
			info="$(ubus call iwinfo info "{\"device\":\"$dev\"}" 2>/dev/null)"
			phy="$(echo "$info" | jsonfilter -e '@.phy' 2>/dev/null)"
			mode="$(echo "$info" | jsonfilter -e '@.mode' 2>/dev/null)"
			ch="$(echo "$info" | jsonfilter -e '@.channel' 2>/dev/null)"
			freq="$(echo "$info" | jsonfilter -e '@.frequency' 2>/dev/null)"
			band="?"
			case "$freq" in
				24[0-9][0-9]|5[0-9][0-9]|6[0-9][0-9]) band="2.4G" ;;
				49[0-9][0-9]|5[0-9][0-9][0-9]) band="5G" ;;
			esac
			# 频率粗判：<= 3000 视为 2.4G，否则 5G
			case "${freq:-0}" in ''|0) band="?" ;; *)
				if [ "${freq}" -le 3000 ]; then band="2.4G"; else band="5G"; fi
			esac
			echo "$dev ${phy:-?} ${mode:-?} $band ${ch:-$ZTJM_NA}"
		done
		return 0
	fi
	# 回退：直接读 /sys/class/net
	iw dev 2>/dev/null | awk '/^Interface/{n=$2} /^[[:space:]]*wiphy/{print n, $2}' | \
	while read -r n p; do
		[ -n "$n" ] && echo "$n phy${p} ? ? $ZTJM_NA"
	done
}

# 5G 无线接口名（WDS/AP 取速率、RSSI 用这个；取不到返回 "--"）
ztjm_wifi_5g_ifname() {
	ztjm_wifi_list | awk '$4=="5G"{print $1; exit}'
	[ -n "$(ztjm_wifi_list | awk '$4=="5G"{print $1; exit}')" ] || echo "$ZTJM_NA"
}

# ---------- 运行模式（WDS 主端 / WDS 客户端 / AP）----------
# 读 /etc/config/wireless 的 wifi-iface.mode + wds，不写死
ztjm_wifi_role() {
	local mode wds n
	mode="$(uci get wireless.@wifi-iface[0].mode 2>/dev/null)"
	wds="$(uci get wireless.@wifi-iface[0].wds 2>/dev/null)"
	case "$mode" in
		ap)
			if [ "$wds" = "1" ]; then echo "WDS 主模式"; else echo "AP"; fi
			;;
		sta|wds)
			if [ "$mode" = "sta" ] && [ "$wds" = "1" ]; then echo "WDS 客户端"
			elif [ "$mode" = "wds" ]; then echo "WDS 主模式"
			else echo "AP"; fi
			;;
		*) echo "$ZTJM_NA" ;;
	esac
}

# ---------- 自检输出（wg05 用）----------
ztjm_model_selftest() {
	echo "platform : $(ztjm_platform)"
	echo "soc      : $(ztjm_soc)"
	echo "model    : $(ztjm_hw_model)"
	echo "role     : $(ztjm_wifi_role)"
	echo "wifi     :"
	ztjm_wifi_list | sed 's/^/  /'
}

[ "$1" = "--selftest" ] && ztjm_model_selftest
# 直接 source 时不执行；命令行调用才跑
if [ "$1" = "--selftest" ] && [ -n "$0" ] && [ "$0" != "sh" ] && [ "$0" != "bash" ]; then
	:
fi
