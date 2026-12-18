#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""R104-hotfix1 · 产物级全量回读（make 前验 openwrt/files/，make 后验解包 squashfs）。
   用法: verify-rootfs.py <root> <ap|wds> <src|image>
   任何一项不成立 → ::error:: + exit 1（编译成功也绝不发半残固件）。
"""
import sys, pathlib, os, re   # R143: marksync() 用 re.search 读 NEWMARK，缺 import 会 NameError 停编

REV='VS010-6.18-R104'
root=pathlib.Path(sys.argv[1]); P=sys.argv[2]; mode=sys.argv[3]
assert P in ('ap','wds') and mode in ('src','image'), 'usage: verify-rootfs.py ROOT ap|wds src|image'
bad=[]; n=0
def f(rel, note=''):
    global n; n+=1
    p=root/rel
    if not p.is_file() or p.stat().st_size==0:
        bad.append(f'文件缺/空 {rel} {note}')
def t(rel, needle, note=''):
    global n; n+=1
    p=root/rel
    if not p.is_file() or needle not in p.read_text(errors='replace'):
        bad.append(f'{rel} 缺字面串 {needle!r} {note}')
def no(rel, needle, note=''):
    global n; n+=1
    p=root/rel
    if p.is_file() and needle in p.read_text(errors='replace'):
        bad.append(f'{rel} 不该含 {needle!r} {note}')
def eq(rel, val):
    global n; n+=1
    p=root/rel
    if not p.is_file() or p.read_text(errors='replace').strip()!=val:
        bad.append(f'{rel} != {val!r}')
def marksync(rel, cssrel, note=''):
    # R143 · 本 helper 用 re.search（上方 import re 由 R143 补齐，run #26 根因）
    # R142 · 不再把 NEWMARK 写死成某一轮的版本串：theme-fix 的幂等标记值
    # 必须在 ubnt-dark.css 里有同名皮段标记，才算「皮与标记同步」。
    # 这样 R143 起再升标记也不会像 run #25 那样 6 个 job 全挂在产物回读。
    global n; n+=1
    p, c = root/rel, root/cssrel
    if not p.is_file() or not c.is_file():
        bad.append(f'{rel}/{cssrel} 缺文件 {note}'); return
    m = re.search(r"NEWMARK='([^']+)'", p.read_text(errors='replace'))
    if not m:
        bad.append(f'{rel} 无 NEWMARK 定义 {note}'); return
    mark = m.group(1)
    if mark not in c.read_text(errors='replace'):
        bad.append(f'{cssrel} 无与 NEWMARK={mark!r} 同步的皮段标记 {note}')

# ── ① 版本标记：证明本次补丁真进了镜像（R99 翻车就栽在这）──
eq('etc/nwrt/patch-rev', REV)
# ── ①-bis hotfix2 · 编译成功后的免责声明（src + image 双回读，证明真进镜像）──
f('etc/nwrt/DISCLAIMER.txt', '编译成功声明文件')
t('etc/nwrt/DISCLAIMER.txt', '没有用于商业行为')
t('etc/nwrt/DISCLAIMER.txt', '没有侵权的意思表示')

# R147 · 登录页 UBNT 深色皮（R69 删段后恢复；src + image 双回读）
t('www/luci-static/ubnt/ubnt-dark.css', 'R147-UBNT-LOGIN', '登录页专属段 R69 被删后恢复')
t('www/luci-static/ubnt/ubnt-dark.css', '390px', '5.4 登录卡度量 6.18 化')
t('www/luci-static/ubnt/ubnt-dark.css',
  '--nw-login-title:"%s"' % ('WDS 网桥' if P == 'wds' else 'AP 接入点'),
  '登录页 profile 文案编译期烤死')
no('www/luci-static/ubnt/ubnt-dark.css', 'keep_password', '老仓口令口径禁入 6.18 登录页')
no('www/luci-static/ubnt/ubnt-dark.css', '192.168.1.1', '老仓兼容地址禁入 6.18 登录页')



# R150 · 两模式 5.4 登录页 + 后台彩色图标 + 丝滑前端（src + image 双回读）
t('www/luci-static/ubnt/ubnt-dark.css', 'R150-UBNT54-LOGIN', '两模式 5.4 登录皮')
t('www/luci-static/ubnt/ubnt-dark.css', 'R150-UBNT-SMOOTH', '丝滑皮段')
t('www/luci-static/ubnt/ubnt-dark.css', 'R151-UBNT-RESPONSIVE-FIX', 'R151 自适应与零白控件皮段')
t('www/luci-static/ubnt/nwrt-txpower.js', 'R151', 'R151 中文兜底/白色/5G双值 JS')
t('etc/init.d/luci-fix', 'nwrt-txpower.js', 'R151 功率与中文 JS 注入点')
t('etc/init.d/luci-fix', "luci.@core[0].lang", 'R151 中文双写')
t('www/cgi-bin/nwrt-state', 'r1_tx_iw', 'R151 iw 实测功率真值')
t('usr/lib/lua/luci/view/admin_nwrt/overview.htm', 'iw 实测', 'R151 功率双值卡')
t('www/luci-static/ubnt/ubnt-dark.css', 'R152-UBNT-LOGIN-FIELD', 'R152 登录输入框铺满皮段')
t('www/index.html', 'nwSyncRoleIp', 'R152 角色 IP 前端联动')
t('www/index.html', 'scan-card', 'R152 扫描结果大面板')
t('usr/lib/lua/luci/controller/admin/nwrt.lua', 'R152', 'R152 保存时角色 IP 归一')
t('usr/sbin/nwrt-apply-config', 'R152', 'R152 role/IP 一致性兜底')
t('www/luci-static/ubnt/ubnt-dark.css', 'R152-UBNT-LOGIN-FIELD', 'R152 登录输入框铺满（src+image 双回读）')

# ── R153 · ztjm 在场时双向不打架 ──────────────────────────────
#   主题仓 AP-WDS-ZTJM 若真进镜像（THEME_OK=ztjm），不得因 ubnt 断言判红；
#   但 ubnt 兜底皮必须仍在（拉不到主题时的回落）。两边并存，不互相压盖。
def _ztjm_present():
    if os.path.isdir(os.path.join(ROOT, 'www/luci-static/ztjm')):
        return True
    return os.path.exists(os.path.join(ROOT, 'www/luci-static/ztjm/css/cascade.css'))

if _ztjm_present():
    t('www/luci-static/ztjm/css/cascade.css', '', 'R176 ztjm 主题在场：cascade.css 必须存在（子目录布局）')
    print('[R153] THEME_OK=ztjm：ztjm 在场，ubnt 断言继续生效（兜底皮不被移除）')
else:
    print('[R153] THEME_OK=ubnt：无 ztjm，走固件自带 UBNT 皮')


t('www/luci-static/ubnt/ubnt-dark.css', 'R149-UBNT54-ICONS', '两模式后台 5.4 彩色图标皮')
t('www/luci-static/ubnt/fonts/argon.woff2', '', '两模式后台图标字体静态资源')
t('www/luci-static/ubnt/ubnt-dark.css',
  '--nw-login-mark:"%s"' % ('W' if P == 'wds' else 'A'), '%s 登录页品牌方块按 profile 烤死' % P)
t('www/luci-static/ubnt/ubnt-dark.css',
  '--nw-login-title:"%s"' % ('WDS 网桥' if P == 'wds' else 'AP 接入点'),
  '%s 登录页本方标题' % P)
t('www/index.html', '_nwInflight', '默认界面请求不堆积')
t('www/index.html', '_nwHtmlCache', '默认界面渲染不重排')
t('www/index.html', 'AbortController', '默认界面超时保护')
t('www/luci-static/ubnt/nwrt-port-status.js', '_busy', '端口面板单次飞行')
# R149 · 5.4 系统图彩色图标字形（src + image 双回读）
t('www/luci-static/ubnt/ubnt-dark.css', 'R149-UBNT54-ICONS', '5.4 图标皮段')
t('www/luci-static/ubnt/ubnt-dark.css', "font-family:'nw-icon'", '图标字体族')
t('www/luci-static/ubnt/ubnt-dark.css', 'content:"\\e906"', '状态 dashboard 码位')
t('www/luci-static/ubnt/ubnt-dark.css', 'content:"\\e915"', '退出/返回 app 蓝色立方体码位')
t('www/luci-static/ubnt/ubnt-dark.css', 'content:"\\e90f"', '右箭头 angle-right 码位')
t('www/luci-static/ubnt/fonts/argon.woff2', '', '5.4 图标字体静态资源（存在即通过）')
# R148 · 5.4 系统图左栏 + AP 无线模式固化（src + image 双回读）
t('www/luci-static/ubnt/ubnt-dark.css', 'R148-UBNT54-MENU', '5.4 系统图菜单皮段')
t('www/luci-static/ubnt/ubnt-dark.css',
  '--nw-menu-title:"%s"' % ('WDS 网桥' if P == 'wds' else 'AP 接入点'), '左栏品牌编译期烤死')
t('www/luci-static/ubnt/nwrt-port-status.js', 'nw-backlink', '返回运行界面同位链接')
t('usr/sbin/nwrt-apply-mode', 'R148 AP 无线模式归一', '开机归一防旧 overlay wds 残留')
t('www/cgi-bin/nwrt-state', 'radio_mode_label', '无线模式真值下发')
if P == 'ap':
    no('etc/config/wireless', "option wds '1'", 'AP 无线模式禁带 WDS 标志')
    no('etc/config/wireless', "option mode 'ap-wds'", 'AP 无线模式禁 ap-wds 字面')
    t('etc/config/wireless', "option mode 'ap'", 'AP 接入点模式')
# ── ② 固件身份 / 开机默认 AP 或 WDS 界面 ──
eq('etc/nwrt/profile', P)
eq('etc/nwrt/cfg-rev', '4')
t('www/index.html', f'content="{P}"', '编译期烤死的 profile meta（CGI 挂了也对）')
t('www/index.html', 'nwrt-profile')
# R146 · 5.4 骨架移植皮真进 src/image（只借布局度量，不借白色组件）
t('www/luci-static/ubnt/ubnt-dark.css', 'R146-UBNT54-LAYOUT')
t('www/index.html', 'R103-UBNT')
t('www/index.html', 'class="side"')
t('www/index.html', 'f-ht24', 'AP 界面 2.4G 频宽')
no('www/index.html', '倚频'); no('www/index.html', '&#x5032;')
t('www/cgi-bin/nwrt-state', 'lan_ip_src', 'AP 实际管理地址回读')
t('www/cgi-bin/nwrt-state', 'profile_src')
# ── ②-bis R138 · 时间格式 / 完整时区名 / 界面单模式化 / 皮与内存同口径 ──
for s in ("option clock_hourcycle 'h23'", "option clock_timestyle '1'"):
    t('etc/config/system', s, 'LuCI 常规设置 24h + 完整时区名')
t('etc/init.d/luci-fix', "clock_hourcycle='h23'", 'S18 兜底')
t('etc/init.d/nwrt-entry-guard', "clock_timestyle='1'", 'S99 兜底')
t('www/index.html', '高级设置（OpenWrt 后台）', 'AP/WDS 都能进高级后台')
t('www/index.html', 'mib(', '默认界面内存按 MiB 显示')
t('www/cgi-bin/nwrt-state', 'mem_avail_kb', 'MemAvailable 精确 kB 真值')
t('www/cgi-bin/nwrt-state', 'l2guard', '无线侧 DHCP Snooping 实际落表状态')
t('www/luci-static/ubnt/ubnt-dark.css', 'R138-UBNT-FULL', '5.4 比例压实 + 去白新皮')
# R142 · run #25 唯一真错误：原写死 R138 标记，R139 升标记后 6 个 job 全挂；改语义同步
marksync('usr/sbin/nwrt-theme-fix', 'www/luci-static/ubnt/ubnt-dark.css', '皮与幂等标记同步（不绑版本号）')
no('www/index.html', '<!-- R138:', '编译期块标记已清理')
if P=='ap':
    for k in ('WDS 桥接链路','WDS 网桥','WDS/AP','WDS 角色','搜索周边 WDS 主端','5G 4addr 回程'):
        no('www/index.html', k, 'AP 产物不该含 WDS 界面')
else:
    for k in ('AP 接入点','双频统一 SSID','AP 固件','已关联终端 · 射频信号'):
        no('www/index.html', k, 'WDS 产物不该含 AP 界面')
# ── ②-ter R139 · 全界面梳理产物级回读 ──
t('www/luci-static/ubnt/ubnt-dark.css', 'R139-UI-PASS', '窄屏让位回归修复新皮')
t('usr/sbin/nwrt-theme-fix', "NEWMARK='R139-UI-PASS'", '幂等标记 R139')
t('etc/init.d/nwrt-entry-guard', 'R139-UI-PASS', 'S99 feed_css 判定同步')
t('www/luci-static/ubnt/nwrt-traffic.js', '/dt/1000000', '速率十进制 MB/s 口径')
t('www/cgi-bin/nwrt-state', 'v=(n-o)/t/1000000', '主机路径观测速率同口径')
t('www/index.html', '/dt/1000000', '默认界面速率同口径')
t('usr/lib/lua/luci/view/admin_nwrt/status.htm', 'string.format("%.1f MiB", n / 1024)', '运行状态 MemAvailable MiB')
t('usr/lib/lua/luci/view/admin_nwrt/status.htm', '<%=nwname%> · UBNT', '状态页品牌单模式化')
t('usr/lib/lua/luci/view/admin_nwrt/overview.htm', '<%=nwname%> · UBNT', '概览页品牌单模式化')
t('www/luci-static/ubnt/nwrt-port-status.js', '状态不可测', '端口 carrier 三态不推测')
t('usr/lib/lua/luci/view/admin_nwrt/setup.htm', f'aria-label="{"AP 接入点" if P=="ap" else "WDS 网桥"} 界面导航"',
  '分固件设置页 aria 单模式化')

# ── ②-quater R140 · 界面分家 / 互通 / 网口实际速率（产物级硬回读）──
t('www/index.html', '高级设置（OpenWrt 后台）', '与高级后台互访入口')
t('www/index.html', '🔧 在高级设置里改', '设置页高级后台互访入口')
t('www/index.html', '运行界面 ↔ 高级后台双向互通', '页脚互通声明')
t('www/index.html', '.port-rate.slow', '低于 1G 速率红色样式')
t('www/index.html', '低于 1G 标红', '物理接口卡口径')
t('www/index.html', '<span class="tag t-ok">已连接</span>', '已连接状态')
t('usr/lib/lua/luci/view/admin_nwrt/overview.htm', '.nw-rate-slow', '高级概览低于 1G 标红')
t('usr/lib/lua/luci/view/admin_nwrt/overview.htm', '<% if not isap then %>', 'WDS 诊断块按 profile 显隐')
t('www/luci-static/ubnt/nwrt-port-status.js', 'nw-port-slow', '状态总览端口低于 1G 标红')
t('usr/lib/lua/luci/view/admin_nwrt/status.htm', '运行界面 ↔ 高级后台互通', '状态页互通声明')
no('www/index.html', '<!-- R140:', 'R140 块标记必须已被编译期清理')
no('www/index.html', '/* R140:', 'R140 JS 块标记必须已被编译期清理')
# ── ②-quinquies R141 · 三界面低于 1G 提示 + 已连接恒绿（产物级硬回读）──
t('www/index.html', 'port-slow-alert', '默认界面低于 1G 提示条')
t('www/index.html', '低于 1G 提示', '默认界面提示文案')
t('www/index.html', '已连接恒绿', '默认界面已连接恒绿口径')
t('www/index.html', '<span class="tag t-ok">已连接</span>', '已连接绿色徽标')
t('usr/lib/lua/luci/view/admin_nwrt/overview.htm', 'nw-slow-note', '高级概览低于 1G 提示条')
t('usr/lib/lua/luci/view/admin_nwrt/overview.htm', '.nw-rate-slow', '高级概览只有速率数值红')
t('usr/lib/lua/luci/view/admin_nwrt/overview.htm', '已连接恒绿', '高级概览已连接恒绿')
t('www/luci-static/ubnt/nwrt-port-status.js', 'nw-port-slow-alert', '状态总览整页提示条')
t('www/luci-static/ubnt/nwrt-port-status.js', 'nw-port-slow-note', '状态总览逐口提示')
t('www/luci-static/ubnt/ubnt-dark.css', 'nw-port-slow-alert', '主题皮提示条样式')
no('usr/lib/lua/luci/view/admin_nwrt/overview.htm', '.nw-port.slow{', 'R140 整颗 pill 红已移除')

if P == 'ap':
    t('www/index.html', 'lc-sta-simple', 'AP 4 列简表')
    no('www/index.html', 'lc-sta-body', 'AP 不该有 WDS 多客户端大表')
    no('www/index.html', '信号 RSSI / 均值', 'AP 不该有 WDS 信号质量诊断块')
    no('www/index.html', '协商速率明细', 'AP 不该有 WDS 协商速率诊断块')
    no('usr/lib/lua/luci/view/admin_nwrt/setup.htm', '不可切到 WDS', 'AP 设置页不提对方名字')
else:
    t('www/index.html', 'lc-sta-body', 'WDS 多客户端大表')
    t('www/index.html', '③ 速率 · 双向协商 + 吞吐', 'WDS 复杂链路诊断在')
    no('www/index.html', 'lc-sta-simple', 'WDS 不该有 AP 简表')
    no('www/index.html', '已关联终端（简要）', 'WDS 不该有 AP 简表标题')

# ── ③ 界面 / 主题 / 根入口 ──
for c in ('cascade.css','ubnt-dark.css','r96-dark.css','login.css','main.css','nwrt-traffic.js'):
    f('www/luci-static/ubnt/'+c)
t('etc/config/uhttpd', "'index.html'", 'IP 根入口')
t('etc/config/luci', '/luci-static/ztjm', 'R174 默认主题 ZTJM（旧 UBNT 口径已废）')
f('usr/lib/lua/luci/controller/admin/nwrt.lua')
f('usr/lib/lua/luci/view/admin_nwrt/setup.htm', '本模式设置页')
t('usr/lib/lua/luci/view/admin_nwrt/setup.htm', f'data-profile="{P}"')
f('usr/lib/lua/luci/view/admin_nwrt/status.htm')
f('usr/lib/lua/luci/view/admin_nwrt/overview.htm')
t('usr/lib/lua/luci/view/admin_nwrt/setup.htm', 'class="nw-nav"')
t('etc/init.d/luci-fix', '/rom/www/luci-static/ubnt')
f('etc/init.d/nwrt-entry-guard')
# ── ④ 静态无线出厂基线（不再靠开机动作层生成）──
f('etc/config/wireless')
for s in ("option htmode 'HE160'", "option txpower '28'", "option channel 'auto'",
          "option band '5g'", "option band '2g'", "option country 'CN'"):
    t('etc/config/wireless', s)
no('etc/config/wireless', "option ssid 'OpenWrt'")
if P=='ap':
    t('etc/config/wireless', "option ssid 'AP-WIFI'")
    t('etc/config/wireless', "option htmode 'HE40'", '2.4G HE40')
    no('etc/config/wireless', "option ssid 'WDS-Z'")
else:
    t('etc/config/wireless', "option ssid 'WDS-Z'")
    t('etc/config/wireless', "option wds '1'")
    # WDS 的 2.4G iface 保留 AP-WIFI 作占位但 disabled=1，不能按 SSID 字面禁
    t('etc/config/wireless', "option disabled '1'")
# ── ⑤ user.cfg 出厂值 ──
for s in ('txpower=28','ch5g=auto','htmode=HE160','ht24=HE40','ch24g=auto','wmm=1'):
    t('etc/nwrt/user.cfg', s)
if P=='ap':
    t('etc/nwrt/user.cfg','lan_proto=static'); t('etc/nwrt/user.cfg','ssid5=AP-WIFI')
else:
    t('etc/nwrt/user.cfg','lan_proto=static'); t('etc/nwrt/user.cfg','ssid5=WDS-Z')
# ── ⑥ 有线 / 纯二层桥 / 不委派 IPv6 ──
for s in ("option delegate '0'", "option stp '0'", "option igmp_snooping '0'", "option ipv6 '0'"):
    t('etc/config/network', s)
if P=='ap':
    # R137：AP 出厂静态 .241/22（5.4 同款「刷完能进 WEB」），不再 proto dhcp
    t('etc/config/network', "option proto 'static'")
    t('etc/config/network', "option ipaddr '172.10.10.241'")
    t('etc/config/network', "option netmask '255.255.252.0'")
else:
    t('etc/config/network', "option proto 'static'")
    t('etc/config/network', "option ipaddr '172.10.10.241'")
# ── ⑦ 本机 DHCP 服务端恒关（AP 明确要求）──
for s in ("option ignore '1'", "option dhcpv6 'disabled'", "option ra 'disabled'", "option ndp 'disabled'"):
    t('etc/config/dhcp', s)
t('etc/uci-defaults/99-nwrt-firstboot','dnsmasq')
t('etc/uci-defaults/99-nwrt-firstboot','odhcpd')
t('etc/uci-defaults/99-nwrt-firstboot','disable')
t('etc/init.d/nwrt-entry-guard','dnsmasq')
t('etc/init.d/nwrt-entry-guard','disable')
t('usr/sbin/nwrt-apply-config',"dhcp.lan.ignore='1'")
# ── ⑧ AP：无上级 DHCP 时默认有 172.10.10.241（即时回落，不写 UCI）──
f('usr/sbin/nwrt-ap-fallback'); f('etc/init.d/nwrt-ap-fallback')
f('etc/hotplug.d/iface/89-nwrt-ap-fallback'); f('etc/hotplug.d/iface/90-nwrt-devname')
f('usr/sbin/nwrt-devname')
# 🔴 R104-hotfix2 回归：这里原写成 'R104-hotfix1 开机即时回落'，但源文件
#    usr/sbin/nwrt-ap-fallback 的日志字面串一直是 'R103 开机即时回落'，
#    ci-gate.sh 的门禁断言、init.d 注释也都是 R103；清单 D4 只要求「开机即时
#    回落、不写 UCI」，并未要求版本标签。该错字让 src/ap 144 项里唯一 1 项
#    假 FAIL、6 个 job 全在「合并 rootfs」停编。改为与源文件/门禁一致。
for s in ('FBIP=172.10.10.241','FBMASK=22','has_real_ipv4','R103 开机即时回落'):
    t('usr/sbin/nwrt-ap-fallback', s)
t('etc/hotplug.d/iface/89-nwrt-ap-fallback','172.10.10.241/22')
# ── ⑨ LED：WiFi 有数据 → 黄绿交替 ──
for s in ('LED_TRAFFIC_MODE=alternate','LED_GREEN_PS=0,1','LED_AMBER_PS=1,1','LED_COLOR=green',
          'LED_TRAFFIC_HOLD=3','LED_TRAFFIC_SCAN_EVERY=5','LED_TRAFFIC_BUSY=0.2'):
    t('etc/nwrt/led.conf', s)
t('etc/init.d/nwrt-led-color','"$MODE" = alternate')
t('etc/init.d/nwrt-led-color','phy*-ap*')
t('etc/init.d/nwrt-led-color','NWRT_LED_SCAN_EVERY')
t('etc/init.d/nwrt-led-color','NWRT_LED_HOLD')
# R104-hotfix1 用户点名：WiFi 有数据 → 绿↔红黄闪烁 / 无数据绿常亮
for s in ('rescan','THROTTLE','rx_packets','tx_packets','NWRT_LED_HOLD','NWRT_LED_SCAN_EVERY',
          'WiFi 有数据','绿常亮'):
    t('usr/sbin/nwrt-led-traffic', s)
t('etc/config/system',"config led 'nwrt_traffic'")
t('etc/config/system',"config led 'nwrt_green'")
t('etc/config/system',"config led 'nwrt_traffic'")
t('etc/config/system',"option zonename 'Asia/Shanghai'")
t('etc/config/system',"option enabled '1'")
# R145 · 满屏对齐 / 自研网口面板 / WDS 主·客户端模式
for s in ('R145-UI-FILL-ALIGN','nw-port-panel','nw-nav-mode'):
    t('www/luci-static/ubnt/ubnt-dark.css', s)
t('www/luci-static/ubnt/nwrt-port-status.js', 'nw-port-panel')
t('www/cgi-bin/nwrt-state', 'o mode_label')
t('usr/lib/lua/luci/view/admin_nwrt/status.htm', 'nw-nav-mode')
# ── ⑩ 开机动作层：14 条有效 rc.d 链接（R99 实机只有 8 条全断）──
LINKS=['S02nwrt-time','S18luci-fix','S19nwrt-passwd','S21bridge-netfix','S22l2-guard',
       'S23nwrt-wifi-bringup','S23no-firewall','S24nwrt-mode','S25nwrt-mem-tune',
       'S26nwrt-longrun','S28nwrt-ap-fallback','S97nwrt-led','S98nwrt-led-color',
       'S99nwrt-entry-guard']
for l in LINKS:
    global_ok=False
    p=root/'etc/rc.d'/l
    n+=1
    if not os.path.lexists(str(p)) or not p.exists():
        bad.append(f'etc/rc.d/{l} 缺失或断链')
for s in ('nwrt-time','luci-fix','nwrt-passwd','bridge-netfix','l2-guard','nwrt-wifi-bringup',
          'no-firewall','nwrt-mode','nwrt-mem-tune','nwrt-longrun','nwrt-ap-fallback',
          'nwrt-led','nwrt-led-color','nwrt-entry-guard'):
    f('etc/init.d/'+s)
t('etc/init.d/nwrt-mode','nwrt-apply-mode boot')
t('usr/sbin/nwrt-apply-mode','wifi up')
t('usr/sbin/nwrt-apply-mode','cfg ch5g')
t('etc/hotplug.d/ieee80211/20-nss-wifi-netifd','nwrt-apply-mode')
f('etc/uci-defaults/99-nwrt-firstboot')
f('etc/sysupgrade.conf')
# ── ⑪ 出厂密码 / 长稳 / 自检 ──
f('usr/sbin/nwrt-factory-check'); f('usr/sbin/nwrt-entry-check')
f('usr/sbin/nwrt-boot-check'); f('etc/nwrt/log.sh'); f('etc/nwrt/log-level')
f('etc/sysctl.d/99-nwrt-no-ipv6.conf')
f('etc/banner'); f('etc/config/aurora'); f('etc/shadow') if (root/'etc/shadow').exists() else None
# ── ⑫ R104-hotfix5 · 默认 admin 密码安全提示（用户点名，三处都要在）──
f('usr/sbin/nwrt-passwd-notice', '默认密码检测/提示脚本')
for s in ('DEFHASH=', '--check', 'WARN 当前仍是出厂默认密码', '/etc/nwrt/passwd-notice'):
    t('usr/sbin/nwrt-passwd-notice', s)
t('etc/init.d/nwrt-passwd', 'nwrt-passwd-notice', 'S19 开机链路接线')
t('etc/banner', '请立即修改', 'SSH/TTYD/串口静态兜底')
t('www/cgi-bin/nwrt-state', 'passwd_default', 'CGI 实时判定')
t('www/index.html', 'passwd-warn')
t('www/index.html', '前往「系统 → 管理权」修改密码')
t('usr/lib/lua/luci/view/admin_nwrt/overview.htm', 'nwrt-passwd-notice')
t('usr/sbin/nwrt-logs', '请立即修改密码')

if bad:
    for b in bad: print('::error::R104-hotfix2 产物回读 FAIL：'+b)
    print(f'[verify-rootfs] {mode}/{P}: {len(bad)} 项 FAIL / 共 {n} 项')
    sys.exit(1)
print(f'[verify-rootfs] ✅ R104-hotfix2 {mode}/{P}: {n}/{n} PASS（版本 / 身份 / 免责声明 / 界面 / 无线 / 有线 / 241 / DHCP关 / LED / rc.d）')
