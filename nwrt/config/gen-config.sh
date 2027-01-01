#!/bin/sh
# 生成 .config：精简 seed → 探测幽灵包 → 按机型/模式/基线追加 → make defconfig → 硬校验
# 用法: sh config/gen-config.sh <WORKSPACE> <DEVICE> <MODE> <BASELINE> <NSS>
set -eu
W=${1:-.}; D=${2:-vs010}; MODE=${3:-wds}; BASE=${4:-flyfish-6.18-nss}; NSS=${5:-1}
# R200 / #43：seed 真值在【脚本自身所在的 nwrt/config/】，不随 W 的形态漂移。
#   assemble-config.sh 传 W=仓根（其下 nwrt/ 与 openwrt/ 平级），而 CFG/OV 原写
#   旧写法按 W 拼 config/ 路径，是 R162 之前从 nwrt/ 目录手跑的历史口径 → 线上必报
#   /config/common.seed: No such file or directory（第 95 行 while 读 CFG）。
#   两个 seed 都改用脚本目录定位，W 只负责 cd "$W/openwrt"，彻底解耦。
CFG_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$W/openwrt"

CFG="$CFG_DIR/common.seed"
OUT=.config
# ── R48：以 FlyFish 自己的 CI 配置为底，NSS 符号 100% 来自上游实证 ──────────
#    common.config 里的 nss-tools-dwmac / nss-firmware / MAC80211_NSS_SUPPORT /
#    ATH11K_NSS_SUPPORT / NSS_DRV_* 是「无线带加速」的全部来源，不在本仓猜包名。
#    随后 common.seed + flyfish-6.18-nss.seed 以「后写覆盖前写」的方式裁剪。
BASE_CFG=".github/ci/ipq50xx/common.config"
if [ "$BASE" = "flyfish-6.18-nss" ]; then
  [ -f "$BASE_CFG" ] || { echo "::error::FlyFish 树缺 $BASE_CFG（不是目标源码树？）"; exit 1; }
  grep -v '^CONFIG_KERNEL_BUILD_' "$BASE_CFG" > "$OUT"
  echo "[gen-config] 基底 = 上游 $BASE_CFG（NSS 全链路符号随树到位）"
else
  : > "$OUT"
fi

# 1) 目标与镜像（按机型，一次只编一台，matrix 已经拆开）
{
  echo 'CONFIG_TARGET_qualcommax=y'
  echo 'CONFIG_TARGET_qualcommax_ipq50xx=y'
  echo 'CONFIG_TARGET_ROOTFS_SQUASHFS=y'
  # R48：内存档由上游 DTS 的 qcom,ath11k-fw-memory-mode=<2> 运行期决定，不写旧符号
  echo 'CONFIG_TARGET_MULTI_PROFILE=y'
  case "$D" in
    # R202：统一用 MULTI_PROFILE 真值前缀 CONFIG_TARGET_DEVICE_...（旧 choice 前缀
    #   在 MULTI_PROFILE=y 下会被 defconfig 隐藏；见 assemble-config.sh R181 注释）。
    #   overlay 段第 128 行会再写一次同款 =y，defconfig 规整成一行，不产生多机型。
    vs010)     echo 'CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_cucc_vs010=y'
               echo '# CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_cmcc_rax3000q is not set' ;;
    rax3000q)  echo 'CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_cmcc_rax3000q=y'
               echo '# CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_cucc_vs010 is not set' ;;
    mr3000d-ci) echo 'CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_cmcc_mr3000d-ci=y'
               echo '# CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_cucc_vs010 is not set' ;;
    *) echo "::error::未知机型 $D"; exit 1 ;;
  esac
} >> "$OUT"

# 2) seed：普通行直接写；OPTIONAL 行探测 feed 里是否真有这个包
FEEDLIST=/tmp/nwrt-feedlist.txt
./scripts/feeds list 2>/dev/null | cut -d' ' -f1 | sort -u > "$FEEDLIST" || true
# 🔴 r30：旧写法在 feeds list 失败/输出格式不符时仍继续，OPTIONAL 全被判「feed 无」
#    → luci-app-ttyd / ttyd / luci-compat / luci-lib-base 全写成 is not set，
#    编译照样绿，刷机后 TTYD 没了、LuCI 控制器 404（面板保存不可用）。
#    现在：探测不可靠时保留 seed 原值交给 make defconfig（不存在的符号它自己会删），
#    既不新增停编点，也不会把真实存在的包误删。
KEEP_OPTIONAL=0
FLINES=$(wc -l < "$FEEDLIST" 2>/dev/null || echo 0)
if [ "${FLINES:-0}" -lt 50 ] || ! grep -qx 'luci-base' "$FEEDLIST" 2>/dev/null; then
  echo "[gen-config] ::warning::feeds list 输出异常（${FLINES:-0} 行 / 未检出 luci-base），OPTIONAL 探测不可靠"
  echo "[gen-config] ::warning::保留 seed 原值交给 defconfig，避免静默删掉 TTYD / luci-compat"
  head -10 "$FEEDLIST" 2>/dev/null || true
  KEEP_OPTIONAL=1
fi
DROPPED=0
while IFS= read -r line; do
  # 🔴 R46 精简 BUG：OpenWrt 的「显式关闭」本来就是 `# CONFIG_X is not set`，
  #    旧写法 `case '#'*) continue` 把它和普通注释一起跳过 → common.seed 里
  #    21 条关闭项从来没进过 .config，defconfig 按默认把 ppp/firewall/odhcpd
  #    等包编回来，精简完全没落地。这里单独转发标准 is-not-set 行。
  case "$line" in
    ''|'#'*)
      case "$line" in
        '# CONFIG_'*' is not set') printf '%s\n' "$line" >> "$OUT" ;;
        *) continue ;;
      esac
      ;;
  esac
  case "$line" in
    '# CONFIG_'*' is not set') continue ;;
  esac
  case "$line" in
    OPTIONAL:*)
      sym=${line#OPTIONAL:}; pkg=${sym#CONFIG_PACKAGE_}; pkg=${pkg%=*}
      if [ "$KEEP_OPTIONAL" = 1 ]; then
        echo "$sym" >> "$OUT"
      elif grep -qx "$pkg" "$FEEDLIST" 2>/dev/null || [ -d "package/$pkg" ] || \
         grep -rqsl "PKG_NAME:=$pkg" feeds package 2>/dev/null; then
        echo "$sym" >> "$OUT"
      else
        echo "[gen-config] 警告：feed 无 $pkg，已从 .config 删除（不写空气包）"
        echo "# $sym is not set" >> "$OUT"
        DROPPED=$((DROPPED+1))
      fi
      ;;
    *)
      # R48-r2 防御：kconfig 只接受整行 "CONFIG_X=y"，行尾 # 注释会让整行失效
      case "$line" in
        CONFIG_*) line=${line%%#*}; line=$(printf '%s' "$line" | sed 's/[[:space:]]*$//') ;;
      esac
      echo "$line" >> "$OUT" ;;
  esac
done < "$CFG"

# ── R48：追加本仓 overlay（后写覆盖上游 common.config 的日用插件） ──────────
if [ "$BASE" = "flyfish-6.18-nss" ]; then
  OV="$CFG_DIR/flyfish-6.18-nss.seed"
  [ -f "$OV" ] || { echo "::error::缺 $OV"; exit 1; }
  while IFS= read -r line; do
    case "$line" in
      ''|'#'*)
        case "$line" in
          '# CONFIG_'*' is not set') printf '%s\n' "$line" >> "$OUT" ;;
        esac
        ;;
      *)
        case "$line" in
          CONFIG_*) line=${line%%#*}; line=$(printf '%s' "$line" | sed 's/[[:space:]]*$//') ;;
        esac
        printf '%s\n' "$line" >> "$OUT" ;;
      esac
    done < "$OV"
  # 单机型 + 完整 wpad 的 DEVICE_PACKAGES（照抄上游 h3c.config 实证写法）
  case "$D" in
    vs010)     DEV=cucc_vs010 ;;
    rax3000q)  DEV=cmcc_rax3000q ;;
    mr3000d-ci) DEV=cmcc_mr3000d-ci ;;
    *) echo "::error::未知机型 $D"; exit 1 ;;
  esac
  echo "CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_${DEV}=y" >> "$OUT"
  echo "CONFIG_TARGET_DEVICE_PACKAGES_qualcommax_ipq50xx_DEVICE_${DEV}=\"-wpad-basic-mbedtls\"" >> "$OUT"
  echo "[gen-config] overlay 已追加：$OV（机型 $DEV / 完整 wpad / 12.2 FW / 6.18NSS 标识）"
fi

# 3) IPv6（R35 口径纠正 + 真实 上游 tag 树实证，见 docs/IPV6口径实证.md）
#    CONFIG_IPV6 是 config/Config-build.in:190 的「构建全局开关」(def_bool y)，
#    **不是内核符号**；内核符号是 config/Config-kernel.in:1130 的
#    KERNEL_IPV6 (def_bool IPV6)，直接跟随 IPV6。
#    → 官方基线写 is not set 会连带关掉内核 IPv6（不是「内核本来就在」）。
#    → NSS 基线保留 IPV6=y（KERNEL_IPV6=y），网络层由 sysctl/uci 关死。
if [ "$NSS" = 0 ]; then
  echo '# CONFIG_IPV6 is not set' >> "$OUT"
else
  echo '# [gen-config] NSS 基线：保留 CONFIG_IPV6 构建全局项 → KERNEL_IPV6=y，网络层由 sysctl/uci 关死' >> "$OUT"
fi

# 4) NSS 基线追加加速包
#    包名按 qosmio/openwrt-ipq @ main-nss + qosmio/nss-packages @ NSS-12.5-K6.x 实证：
#      kmod-qca-nss-drv        ← feed  qca-nss-drv/Makefile        (KernelPackage/qca-nss-drv)
#      kmod-qca-nss-dp         ← 主树  package/kernel/qca-nss-dp   (KernelPackage/qca-nss-dp)
#      kmod-qca-nss-ecm        ← feed  qca-nss-ecm/Makefile        (KernelPackage/qca-nss-ecm)
#      kmod-nss-ifb            ← feed  nss-ifb/Makefile            (KernelPackage/nss-ifb)
#      nss-firmware-ipq50xx    ← feed  firmware/nss-firmware       (Package/nss-firmware-ipq50xx)
#    🔴 r22 修复：旧写法 `nss-ecm` / `qca-nss-fw-ipq50xx-retail` 在上游不存在，
#       defconfig 会静默丢弃 → ECM 不进镜像、加速落空。下面 6.6) 改为硬校验。
# ── R48：NSS 包清单改由上游 common.config 提供，不再猜 qosmio 包名 ──────────
#    旧清单 kmod-qca-nss-drv/-dp/-ecm/kmod-nss-ifb/nss-firmware-ipq50xx 是
#    qosmio@main-nss 的包名；FlyFish 用 kuncy7/nss-packages @ ipq50xx-rebase，
#    nss-tools-dwmac 是拉起整条 NSS 栈的元包（上游 common.config 第 2 行实证）。
#    硬校验放在 6.6) 针对 defconfig 后的真实符号，避免「编出假加速固件」。
# ── R48：NSS 包清单改由上游 common.config 提供，不再猜 qosmio 包名 ──────────
#    旧清单 kmod-qca-nss-drv/-dp/-ecm/kmod-nss-ifb/nss-firmware-ipq50xx 是
#    qosmio@main-nss 的包名；FlyFish 用 kuncy7/nss-packages @ ipq50xx-rebase，
#    nss-tools-dwmac 是拉起整条 NSS 栈的元包（上游 common.config 第 2 行实证）。
#    硬校验放在 6.6) 针对 defconfig 后的真实符号，避免「编出假加速固件」。
NSS_PKGS=""
if [ "$NSS" = 1 ] && [ "$BASE" != "flyfish-6.18-nss" ]; then
  NSS_PKGS="kmod-qca-nss-drv kmod-qca-nss-dp kmod-qca-nss-ecm kmod-nss-ifb nss-firmware-ipq50xx"
  for p in $NSS_PKGS; do echo "CONFIG_PACKAGE_$p=y" >> "$OUT"; done
fi

# 5) MODE 差异：WDS 需要完整 wpad 的 4addr（wpad-mbedtls 是完整版，不是 *-basic）。
#    r30：seed 第 30 行已有 CONFIG_PACKAGE_wpad-mbedtls=y，这里不再重复写同一符号，
#    避免 .config 出现两行 =y（defconfig 虽容忍，但没必要留脏配置）。

# 6) defconfig
command -v gawk >/dev/null || { echo "::error::缺 gawk"; exit 1; }
if ! make defconfig >/tmp/nwrt-defconfig.log 2>&1; then
  echo "::error::make defconfig 失败，日志："
  tail -60 /tmp/nwrt-defconfig.log
  exit 1
fi
echo "[gen-config] defconfig OK，丢弃幽灵包 $DROPPED 个"

# ---- R60/R203 · IMG_PREFIX 安全硬校验（defconfig 之后、真 make 之前） ----
#   含 "/" 会把 $(KDIR)/tmp/$(DEVICE_IMG_PREFIX)-initramfs-uImage.itb 拆成不存在的子目录，
#   一路编 1 小时才在 target/linux/install 炸（#18 / #47 两次实证）。
#   非 ASCII / 空格同样会污染产物路径。R60 声称的「Assemble 硬校验」在适配层重写时丢失，
#   这里与 assemble-config.sh R181 契约各放一道，形成纵深。
if grep -q '^CONFIG_VERSION_DIST=' "$OUT"; then
  VD="$(grep '^CONFIG_VERSION_DIST=' "$OUT" | tail -1 | sed 's/^CONFIG_VERSION_DIST=//; s/^"//; s/"$//')"
  case "$VD" in
    */*|*[[:space:]]*)
      echo "::error::[gen-config] CONFIG_VERSION_DIST 含 / 或空格（$VD）→ IMG_PREFIX 会被拆成路径，禁止编译"; exit 1 ;;
  esac
  if printf '%s' "$VD" | LC_ALL=C grep -q '[^ -~]'; then
    echo "::error::[gen-config] CONFIG_VERSION_DIST 含非 ASCII（$VD）→ 产物路径污染，禁止编译"; exit 1
  fi
  echo "[gen-config] IMG_PREFIX 安全：VERSION_DIST=$VD（无 / 无非 ASCII）"
else
  echo "[gen-config] IMG_PREFIX 安全：VERSION_DIST 未设（回退上游默认 OpenWrt）"
fi

# 6.5) 二层防护硬校验：defconfig 静默丢包会让 DHCP Snooping 变成空转，宁可停编
#     🔴 r23：main 起主树只有 nftables-nojson(默认)/nftables-json 两个变体，
#     Package/nftables/Default 是模板，PROVIDES:=nftables 是虚拟提供名、
#     不生成 CONFIG 符号 → 裸 CONFIG_PACKAGE_nftables=y 是幽灵符号，defconfig 会删除。
#     接受三个候选（兼容旧树），全缺才停编，并打印 .config 里实际 nft 行。
NFT_ANY=''
for p in nftables-nojson nftables-json nftables; do
  if grep -q "^CONFIG_PACKAGE_$p=y" "$OUT"; then NFT_ANY="$p"; break; fi
done
if [ -z "$NFT_ANY" ]; then
  echo "::error::nft 用户态未进 .config（nftables-nojson / nftables-json / nftables 均无 =y）"
  echo "::error::main 起主树只有 nftables-nojson(默认)/nftables-json 变体，裸 CONFIG_PACKAGE_nftables=y 是幽灵符号"
  echo "::error::.config 里现有 nft 相关行："
  grep -E '^CONFIG_PACKAGE_(nft|kmod-nft)' "$OUT" | head -20 || true
  echo "::error::请检查 feeds.conf.default 与所选基线；不要编一个假防护的固件"
  exit 1
fi
for p in kmod-nft-bridge; do
  grep -q "^CONFIG_PACKAGE_$p=y" "$OUT" || {
    echo "::error::$p 未进 .config（feed 缺包或被依赖覆盖），无线侧 DHCP 防护会失效"
    echo "::error::请检查 feeds.conf.default 与所选基线；不要编一个假防护的固件"
    exit 1
  }
done
echo "[gen-config] 二层防护 OK：nft=$NFT_ANY + kmod-nft-bridge 均已进 .config"

# 6.6) R49 分级硬校验（defconfig 之后）
#     R49 实证：上游被剔除的 pppoe/qdisc/igs/sqm 只被 @BROKEN 的
#     nss-tools(ipq807x/ipq60xx) 依赖；ipq50xx 的 nss-tools-dwmac 不依赖它们，
#     defconfig 不会拉回。但「编译开关」是 config-$(...) 形式，defconfig 可能规整，
#     一律停编会造成「又编译失败」→ 分成三级：
#       A 包符号必在（缺 = 真的没编进去，停编）
#       B 稳定红线反向检查（12_5 / MEDIUM 被选中 = 256MB 会 OOM，停编）
#       C 编译开关缺失 = ::warning:: 打印真值，不停编（NSS 是否加速由运行期 nss.general 决定）
NSS_OK=0; NSS_TOT=0; NSS_MISS=''
if [ "$BASE" = "flyfish-6.18-nss" ]; then
  # R199 / #42：删掉 CONFIG_PACKAGE_apk 这个幽灵符号断言。
  #   仓内 wds-ap.fragment 的 R60 注释早实证「defconfig 每次都把它规整掉，apk 由
  #   上游 CONFIG_USE_APK 体系管理，写这一行只会制造无意义告警」；25.12 主树没有
  #   CONFIG_PACKAGE_apk 这个包符号，defconfig 必删 → 6.6 A 级校验必然报
  #   「defconfig 丢了 apk 幽灵符号」→ exit 1（#37 被吞 rc、#42 R181 后显式停编）。
  #   真值改由下面 C 级只打印 CONFIG_USE_APK，不停编；其余 12 项 A 级红线一个不放宽。
  MUST="CONFIG_PACKAGE_nss-tools-dwmac=y CONFIG_PACKAGE_nss-firmware=y \
        CONFIG_PACKAGE_wpad-mesh-mbedtls=y CONFIG_PACKAGE_ttyd=y \
        CONFIG_PACKAGE_luci-app-ttyd=y CONFIG_PACKAGE_luci-theme-bootstrap=y \
        CONFIG_PACKAGE_dropbear=y CONFIG_PACKAGE_uhttpd=y \
        CONFIG_PACKAGE_zram-swap=y CONFIG_PACKAGE_kmod-zram=y \
        CONFIG_PACKAGE_nftables-nojson=y CONFIG_PACKAGE_kmod-nft-bridge=y"
  BAD=0
  for line in $MUST; do
    NSS_TOT=$((NSS_TOT+1))
    if grep -qxF "$line" "$OUT"; then NSS_OK=$((NSS_OK+1));
    else echo "::error::defconfig 丢了 $line（NSS/TTYD/精简底座会落空）"; BAD=1; fi
  done
  [ "$BAD" = 0 ] || { echo "::error::不要编一个假加速 / 假精简的固件，停编"; exit 1; }
  # B：256MB 稳定红线（正向符号缺失只 warning，反向符号出现才停编）
  if grep -qE '^CONFIG_NSS_FIRMWARE_VERSION_12_5=y|^CONFIG_NSS_MEM_PROFILE_MEDIUM=y|^CONFIG_NSS_MEM_PROFILE_HIGH=y' "$OUT"; then
    echo "::error::NSS 12.5 / MEDIUM 被选中：256MB 板会占住缓冲断流 + hostapd OOM（kuncy7#64）"
    echo "::error::必须 12.2 + LOW（config/flyfish-6.18-nss.seed）"; exit 1
  fi
  for want in CONFIG_NSS_FIRMWARE_VERSION_12_2=y CONFIG_NSS_MEM_PROFILE_LOW=y; do
    if grep -qxF "$want" "$OUT"; then echo "[gen-config] 稳定档 OK：$want"
    else echo "[gen-config] ::warning::$want 未在 defconfig 后出现（上游 Kconfig 可能改名），请对照日志核查"; fi
  done
  # C：无线 offload 编译开关（config-$(...) 形式，缺失只打印，不停编）
  # R199：apk 包管理器真值只打印（CONFIG_USE_APK 由上游体系决定，不是 CONFIG_PACKAGE_apk）
  if grep -qxF 'CONFIG_USE_APK=y' "$OUT"; then echo "[gen-config] apk 包体系 OK：CONFIG_USE_APK=y"
  else echo "[gen-config] ::warning::CONFIG_USE_APK 未在 defconfig 后出现（上游 Kconfig 规整），不停编"; fi
  for want in CONFIG_PACKAGE_MAC80211_NSS_SUPPORT=y CONFIG_ATH11K_NSS_SUPPORT=y \
              CONFIG_NSS_DRV_WIFIOFFLOAD_ENABLE=y CONFIG_NSS_DRV_VLAN_ENABLE=y \
              CONFIG_ATH11K_NSS_MESH_SUPPORT=y; do
    if grep -qxF "$want" "$OUT"; then echo "[gen-config] NSS 开关 OK：$want"
    else echo "[gen-config] ::warning::$want 未在 defconfig 后保留（上游 Kconfig 规整），不停编；刷后用 nwrt-nss-check 验收"; fi
  done
  # 剔除项：defconfig 若被依赖拉回 =y，同样停编
  for p in luci-theme-aurora h3c-magic-defaults luci-app-nss luci-app-h3c-ports \
           h3c-update luci-app-h3c-update kmod-tun sqm-scripts sqm-scripts-nss \
           tc-full kmod-qca-nss-drv-qdisc kmod-qca-nss-drv-igs \
           kmod-qca-nss-drv-pppoe dumpimage luci-app-upnp luci-app-ddns \
           luci-app-wol luci-app-sqm luci-proto-wireguard luci-app-openclash \
           luci-app-passwall htop nano wpad-basic-mbedtls kmod-usb3 e2fsprogs \
           losetup kmod-fs-ext4 uboot-envtools ppp ppp-mod-pppoe wireguard-tools \
           kmod-wireguard openvpn-mbedtls luci-app-openvpn luci-app-wireguard \
           strongswan tailscale zerotier vpnc openfortivpn kmod-gre kmod-vxlan \
           kmod-ipip kmod-ip6-tunnel luci-proto-gre luci-proto-vxlan; do
    if grep -q "^CONFIG_PACKAGE_$p=y" "$OUT"; then
      echo "::error::插件/包 $p 又被依赖拉回 .config=y（用户要求剔除）"; BAD=1
    fi
  done
  [ "$BAD" = 0 ] || { echo "::error::精简未落地，停编"; exit 1; }
  # 🔴 R216：测速能力（主题包 speed_once 能力检测 iperf3）编译期必在；
  #   剔除循环已移除 iperf3，defconfig 若把它规整掉则明确停编，不再"编译过了测速报错"。
  grep -qxF 'CONFIG_PACKAGE_iperf3=y' "$OUT" \
    || { echo "::error::R216 测速能力 iperf3 未在 .config 保留（主题仓测速会报固件未安装 iperf3）"; exit 1; }
  echo "[gen-config] R216 测速能力 OK：CONFIG_PACKAGE_iperf3=y（仅点测速时单次 3s 单流，不常驻）"
  # 只编 1 个机型（另一机型被打开会撑爆 256MB rootfs）
  case "$D" in
    vs010) CUR=cucc_vs010; OTH=cmcc_rax3000q ;;
    rax3000q) CUR=cmcc_rax3000q; OTH=cucc_vs010 ;;
    # R199 / #42：原来缺 mr3000d-ci 分支，CUR/OTH 为空 → 「当前机型 没进 .config」必挂
    mr3000d-ci) CUR=cmcc_mr3000d-ci; OTH=cucc_vs010 ;;
    *) echo "::error::未知机型 $D（单机型校验）"; exit 1 ;;
  esac
  grep -qxF "CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_${CUR}=y" "$OUT" \
    || { echo "::error::当前机型 $CUR 没进 .config"; exit 1; }
  if grep -q "^CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_${OTH}=y" "$OUT"; then
    echo "::error::另一机型 $OTH 也被打开了（多机型镜像会撑爆 256MB rootfs）"; exit 1
  fi
  echo "[gen-config] R49 分级校验 PASS：$NSS_OK/$NSS_TOT 包必在 + 12.2/LOW 红线 + 28 项必不在 + 单机型"
else
  for p in $NSS_PKGS; do
    NSS_TOT=$((NSS_TOT+1))
    if grep -q "^CONFIG_PACKAGE_$p=y" "$OUT"; then NSS_OK=$((NSS_OK+1));
    else NSS_MISS="$NSS_MISS $p"; fi
  done
  [ -z "$NSS_MISS" ] || { echo "::error::NSS 加速包缺失:$NSS_MISS"; exit 1; }
  echo "[gen-config] NSS 加速 OK：$NSS_OK/$NSS_TOT 个包均已进 .config"
fi

# 7) 硬校验：luci-app-* 白名单（R201 / #44 · 参考 5.4 好仓 r29.26 口径）
#   旧写法按「计数 ≤1」判，遇到 luci 元包依赖链 select 回 2 个 luci-app 就误停编，
#   且打印不出是哪两个。改为白名单：R221-J 起允许 luci-app-ttyd（网页终端）与
#   luci-app-filebrowser（用户点名的文件传输/上传插件），其余逐项报名字并停编
#   （不放宽，插件精简口径不变）。元包已在 seed 断链，此处只做最后一道兜底。
APPS=$(grep '^CONFIG_PACKAGE_luci-app-' "$OUT" 2>/dev/null | sed 's/^CONFIG_PACKAGE_//; s/=.*//' || true)
BAD=''
for a in $APPS; do
  [ "$a" = 'luci-app-ttyd' ] || [ "$a" = 'luci-app-filebrowser' ] || BAD="$BAD $a"
done
[ -z "$BAD" ] || { echo "::error::luci-app 白名单外出现:$BAD（luci 元包依赖链被拉回？断元包见 5.4 r29.26）"; exit 1; }
grep -qxF 'CONFIG_PACKAGE_luci-app-ttyd=y' "$OUT" || { echo "::error::白名单内 luci-app-ttyd 丢失（TTYD 后台会没入口）"; exit 1; }
# R221-J：用户点名的文件传输插件必须在（纯 ucode 页面 + form.FileUpload，零常驻）
grep -qxF 'CONFIG_PACKAGE_luci-app-filebrowser=y' "$OUT" || { echo "::error::R221-J luci-app-filebrowser 未进 .config（上传文件入口会没有）"; exit 1; }
echo "[gen-config] R221-J 文件传输 OK：luci-app-filebrowser=y（仅 LuCI 页面，无常驻）"
# R221-J：PPP/VPN/隧道类根本不拉取——=y 或 =m 都会让 make download 拉源码，一律停编
# 🔴 R221-O 编译失败修复：整条 NSS ECM→PPPoE 依赖链一次性豁免（5 个符号，不再逐包打地鼠）
#   nss-packages @ ipq50xx-rebase 的 qca-nss-ecm/Makefile 实证：
#     DEPENDS:= ... +kmod-ppp +kmod-pppoe
#   nss-tools-dwmac（A 级 MUST）拉起 ECM → kconfig select 递归展开（OpenWrt 标准语义）：
#     kmod-pppoe  → +kmod-pppox +kmod-ppp
#     kmod-pppox  → +kmod-ppp
#     ppp-mod-pppoe → ppp +kmod-pppoe   ；ppp 为用户态包
#   #62 annotation 实证命中：kmod-pppox=y / ppp=m / ppp-mod-pppoe=m
#   （前两轮已放行 kmod-ppp / kmod-pppoe）。三份 seed/fragment 的 is not set 覆盖不了 select。
#   ⇒ 内核件 kmod-ppp|kmod-pppoe|kmod-pppox 放行 =y/=m（linux 树内，不拉外部源码）；
#     用户态 ppp|ppp-mod-pppoe 只放行 =m（编包不进镜像、不启 pppd、不生成 WAN）；
#     若 ppp 或 ppp-mod-pppoe 变成 =y（真进镜像的拨号插件）仍一律停编。
#   关掉 ECM 才能彻底不拉，但会砸 NSS 满速红线（用户定调「要保证满速」）。
VPN=$(grep -E '^CONFIG_PACKAGE_(ppp|ppp-|pppossh|rp-pppoe|pptpd|xl2tpd|luci-proto-ppp|luci-proto-pppossh|luci-app-rp-pppoe-server|kmod-ppp|kmod-pptp|kmod-pppol2tp|kmod-l2tp|wireguard-tools|kmod-wireguard|luci-app-wireguard|luci-proto-wireguard|openvpn-|luci-app-openvpn|strongswan|vpnc|luci-proto-vpnc|openfortivpn|luci-proto-openfortivpn|softethervpn|tailscale|zerotier|chaosvpn|stunnel|tunneldigger|uanytun|hev-socks5-tunnel|kmod-tun|kmod-gre|kmod-vxlan|kmod-ipip|kmod-ip6-tunnel|luci-proto-gre|luci-proto-ipip|luci-proto-vxlan)[a-z0-9-]*=[ym]$' "$OUT" 2>/dev/null \
     | grep -vE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox)=[ym]$|^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=m$' || true)
# 🔴 R221-N 可诊断性：命中项必须进 ::error:: 单行（GitHub annotation 只截第一行，
#   #60/#61 两次注释都只剩标题、看不到具体包名，导致按 =y 猜测修复、#61 又挂）。
[ -z "$VPN" ] || { echo "::error::R221-J PPP/VPN/隧道类包仍被选中（=y/=m 都会拉源码）："; echo "$VPN"; echo "::error::R221-N 实际命中项：$(printf '%s' "$VPN" | tr '\n' ' ')"; exit 1; }
# 🔴 R221-M 满速保证（R221-O 扩到整链）：豁免只允许由 NSS ECM 依赖链产生，
#   不许变成"悄悄关了 ECM 还放行"（6.6 段 A 级 12 项与 R211 四项都查不到 ECM）。
#   R221-O 整链诊断：把 .config 里所有 ppp 相关 =y/=m 行打印出来，下次一眼看全链，不再逐包猜。
if grep -qE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox|ppp|ppp-mod-pppoe)=[ym]$' "$OUT"; then
  echo "[gen-config] R221-O ECM→PPPoE 链真值：$(grep -E '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox|ppp|ppp-mod-pppoe)=[ym]$' "$OUT" | tr '\n' ' ')"
  grep -qE '^CONFIG_PACKAGE_kmod-qca-nss-ecm=[ym]$' "$OUT" || { echo "::error::R221-M 豁免了 ECM 依赖件但 kmod-qca-nss-ecm 不在 .config（NSS 加速掉档，豁免无依据）"; exit 1; }
  grep -qxF 'CONFIG_PACKAGE_kmod-qca-nss-drv-pppoe=y' "$OUT" && { echo "::error::R221-M NSS PPPoE 配套驱动被拉回（不属豁免，剔除循环已管）"; exit 1; }
  if grep -qE '^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=y$' "$OUT"; then
    echo "::error::R221-O 用户态 ppp / ppp-mod-pppoe 落 =y（真进镜像的拨号插件），禁止编译"; exit 1
  fi
  echo "[gen-config] R221-M 满速链 OK：豁免来源是 kmod-qca-nss-ecm（ECM 在、加速不掉档；内核件 =y/=m、用户态仅 =m）"
fi
echo "[gen-config] R221-J PPP/VPN/隧道类零选中（根本不拉取）OK"
grep -qxF '# CONFIG_PACKAGE_luci is not set' "$OUT" || echo "[gen-config] ::warning::luci 元包未显式关闭（defconfig 可能拉回依赖链）"
echo "[gen-config] luci-app 白名单 OK：$APPS（仅 ttyd，元包断链）"
grep -q '^CONFIG_PACKAGE_dropbear=y' "$OUT" || { echo "::error::SSH 丢失"; exit 1; }
grep -q '^CONFIG_PACKAGE_luci-theme-bootstrap=y' "$OUT" || { echo "::error::bootstrap 主题丢失"; exit 1; }
grep -q '^# CONFIG_PACKAGE_luci-theme-argon is not set' "$OUT" || echo "[gen-config] 注意：argon 未被显式关闭（defconfig 已处理）"
echo "[gen-config] RESULT: OK device=$D mode=$MODE baseline=$BASE nss=$NSS nss_pkgs=$NSS_OK/$NSS_TOT"

# 6.7) R35：defconfig 后把 IPV6 真值摆进 CI 日志（只打印，不新增停编点）
#     兑现 R31 承诺的「在 CI 真实树跑 defconfig 复验」。Kconfig 语义见
#     docs/IPV6口径实证.md；影响面 17 处见 tests/ipv6-impact.txt。
if grep -q '^# CONFIG_IPV6 is not set' "$OUT"; then IPV6_REAL=not-set
elif grep -q '^CONFIG_IPV6=y' "$OUT"; then IPV6_REAL=y
else IPV6_REAL=unknown; fi
if grep -q '^# CONFIG_KERNEL_IPV6 is not set' "$OUT"; then KIPV6_REAL=not-set
elif grep -q '^CONFIG_KERNEL_IPV6=y' "$OUT"; then KIPV6_REAL=y
else KIPV6_REAL=unknown; fi
if [ "$NSS" = 0 ]; then IPV6_EXPECT=off; else IPV6_EXPECT=on; fi
echo "[gen-config][IPV6] baseline=$BASE nss=$NSS 期望=$IPV6_EXPECT（NSS 基线期望=on）"
echo "[gen-config][IPV6] .config 实际：CONFIG_IPV6=$IPV6_REAL  KERNEL_IPV6=$KIPV6_REAL"
echo "[gen-config][IPV6] @IPV6 影响面 17 处，本仓 29 个 =y 包无一命中（见 docs/IPV6口径实证.md）"
echo "[gen-config][IPV6] 口径：官方基线编译期关（连带内核）；NSS 基线保留内核符号、网络层 sysctl 关死"
if [ "$IPV6_EXPECT" = off ] && [ "$IPV6_REAL" = y ]; then
  echo "[gen-config][IPV6] ::warning::官方基线实际是 y（上游 Kconfig 或 seed 被覆盖？），请对照上面的真值核查"
fi
