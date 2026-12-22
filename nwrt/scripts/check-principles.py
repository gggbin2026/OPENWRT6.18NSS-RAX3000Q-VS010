#!/usr/bin/env python3
# 🔴 R205 勘误：_r129_ok 原为「只按 WF_ID 清理、禁止全局」的 R129 口径，
#   用户 R205 要求「编译页面除本仓条目外还有其他的，保留最新5条其余删除」，已升级为全局 /actions/runs。
# 🔴 R204 勘误：本文件读取 nwrt/files* / files.ap / files.wds 做 6/6 大原则断言，
#   这些是【历史留档/护栏素材】，R183/R191 起编译链零引用、不进固件。
#   现行主题/界面/配置全由主题仓 ztjm-suite 单包提供，勿拿本文件断言当现行固件口径。
# R80 · 大原则落地检查（独立脚本，ci-gate 只调用一次，不改动原 17 项逻辑）
import pathlib, re, sys
R = pathlib.Path(__file__).resolve().parent.parent   # nwrt/
F = []
def ck(name, ok, extra=""):
    print(("  PASS  " if ok else "  FAIL  ") + name + (("  " + extra) if extra and not ok else ""))
    if not ok: F.append(name)

HTM = [R/"files.wds/usr/lib/lua/luci/view/admin_nwrt/setup.htm",
       R/"files.ap/usr/lib/lua/luci/view/admin_nwrt/setup.htm",
       R/"files/usr/lib/lua/luci/view/admin_nwrt/status.htm"]
for p in HTM:
    s = p.read_text(encoding="utf-8") if p.exists() else ""
    ck("标红 ping 提示 " + p.parent.parent.name + "/" + p.name.split("/")[-1],
       "nw-ping" in s and "ping" in s.lower() and "#ff5c5c" in s)

doc = (R/"docs/刷机与验收.md").read_text(encoding="utf-8")
chk = ("🔴" in doc and "ping 通" in doc and "不发 DHCP" in doc and "br-lan" in doc)
ck("刷机文档含标红 ping 不通排查章节", chk)
pr = (R/"docs/VS010-6.18-修改大原则.md").read_text(encoding="utf-8")
ck("大原则卡 12 条齐全", all(k in pr for k in ["12.2-156","零常驻","首次启动","ping 通","标红","日志合并"]))
logs = sorted((R/"docs").glob("修复日志-全量合并-*"))
# R124 日志治理：单轮说明/报告一律不新建文件，结论只追加到唯一主日志
# R176：扩展碎片模式（核验日志/清单/逐行检查/包大小标识/对齐说明），防每轮补丁又堆日志
_junk_pat = re.compile(r"^(VS010-6\.18-R\d+.*(说明|报告|核验|简报|复盘)|核验日志-R\d+|清单-R\d+|逐行检查报告-R\d+|包大小标识-核验.*|配置与保留5-核验清单.*|本次改了什么-.*)\.(md|txt)$")
_white = {"VS010-6.18-R104-离线资产与编译防失败说明.md"}  # 专题技术文档，被基准清单 A14 引用
_junk = []
REPO = R.parent   # R 是 nwrt/，根目录单轮报告要扫仓库根
for _dir in (REPO, R/"docs"):
    for _p in _dir.glob("*.md"):
        if _junk_pat.match(_p.name) and _p.name not in _white \
           and "基准清单" not in _p.name and "配置优化清单" not in _p.name \
           and "全仓文件清单" not in _p.name:
            _junk.append(_p.name)
    for _p in _dir.glob("*.txt"):
        if _junk_pat.match(_p.name) and "全仓文件清单" not in _p.name:
            _junk.append(_p.name)
_main = logs[0].read_text(encoding="utf-8") if logs else ""
_newest = max([int(x) for x in re.findall(r"R(\d+)", logs[0].name)] or [0]) if logs else 0
_pyc = list(R.parent.rglob("*.pyc")) + [p for p in R.parent.rglob("__pycache__") if p.is_dir()]
_lists = sorted(R.parent.glob("*配置优化清单*.md")) + sorted(R.parent.glob("*基准清单*.md"))
_r126_css = (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_r126_js  = (R/"files/www/luci-static/ubnt/nwrt-port-status.js").is_file()
_r126_mf  = "www/luci-static/ubnt/nwrt-port-status.js" in (R/"files.manifest").read_text(encoding="utf-8")
_r127_css = _r126_css
_r127_ok  = ("R127-UNIFORM-DARK" in _r127_css
             and "appearance:none" in _r127_css
             and "input[type=checkbox]:checked" in _r127_css
             and "body:not(.nw-ui)" in _r127_css)
_wb = (R/"files/etc/init.d/nwrt-wifi-bringup").read_text(encoding="utf-8")
_gen128 = (R/"scripts/make-download-page.py").read_text(encoding="utf-8")
_wf129 = (R.parent/'.github/workflows/build.yml').read_text(encoding="utf-8")
_r129_ok = ('actions/workflows/$WF_ID/runs' in _wf129
            and 'keep_history = max(0, KEEP - 1)' in _wf129
            and '编译时只留5条编译条目' in _wf129 and 'keep-five' in _wf129
            and _wf129.find('name: 自动清理历史运行条目（每次编译都执行') < _wf129.find('  build:', _wf129.find('jobs:'))
            and 'repos/$GITHUB_REPOSITORY/actions/runs?per_page=100' in _wf129
            and 'actions/workflows/$WF_ID/runs?per_page=100' not in _wf129
            and '全局口径（含其他来源条目）' in _wf129)
_gen130 = (R/"scripts/make-download-page.py").read_text(encoding="utf-8")
_doc130a = (R/"docs/主题与UBNT界面.md").read_text(encoding="utf-8")
_doc130b = (R/"docs/固件下载页说明.md").read_text(encoding="utf-8")
_r130_ok = ('vars.KEEP_RUNS || 5' in _wf129
            and 'gh api' in _wf129
            and 'keep_history = max(0, KEEP - 1)' in _wf129
            and "KEEP = int(os.environ.get('KEEP', '5'))" in _wf129
            and '页面共保留 %d 条' in _wf129
            and all('修复日志-全量合并-R1-R128.md' not in x for x in (_gen130, _doc130a, _doc130b))
            and 'nwrt/docs/修复日志-全量合并-R1-R' in _gen130)
_clist131 = (REPO/'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-配置优化清单.md').read_text(encoding="utf-8")
_r131_ok = ('## 9.5 🔴 运行条目 / Release 清理契约' in _clist131
            and '清理契约 7 零件齐（见 9.5，删/改坏即拦）' in _clist131
            and 'KEEP_RUNS: 5（全局 env）' in _clist131 or '全局 env 双定义' in _clist131
            and '--paginate --jq' in _clist131
            and 'total_count = 5' in _clist131
            and '改错 / 误删症状 → 根因 → 恢复对照表' in _clist131
            and '唯一落点文件表' in _clist131)
_r131_ok = bool(_r131_ok and all(k in _clist131 for k in
            ('## 9.5 🔴 运行条目 / Release 清理契约',
             '清理契约 7 零件齐（见 9.5，删/改坏即拦）',
             '全局 env 双定义', '--paginate --jq', 'total_count = 5',
             '改错 / 误删症状 → 根因 → 恢复对照表', '唯一落点文件表',
             'actions/workflows/$WF_ID/runs', 'keep_history = max(0, KEEP - 1)')))
_css132 = (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_ov132 = (R/"files/usr/lib/lua/luci/view/admin_nwrt/overview.htm").read_text(encoding="utf-8")
_lr132 = (R/"files/etc/init.d/nwrt-longrun").read_text(encoding="utf-8")
_fb132 = (R/"files/usr/sbin/nwrt-ap-fallback").read_text(encoding="utf-8")
_hp132 = (R/"files/etc/hotplug.d/iface/89-nwrt-ap-fallback").read_text(encoding="utf-8")
_r132_ok = all(k in _css132 for k in ('R132-UBNT54-PORT','@media(min-width:1600px)',
            '@media(max-width:600px)','nw-nav-back','#maincontent'))
_r132_ok = bool(_r132_ok
            and 'nw-tz24' in _ov132 and 'IANA 完整名' in _lr132 and "printf 'CST-8" in _lr132
            and 'WAIT=${NWRT_FB_WAIT:-30}' in _fb132 and 'ifup-failed' in _hp132
            and all('nw-nav-back' in (R/f).read_text(encoding='utf-8')
                    for f in ('files/usr/lib/lua/luci/view/admin_nwrt/status.htm',
                              'files.ap/usr/lib/lua/luci/view/admin_nwrt/setup.htm',
                              'files.wds/usr/lib/lua/luci/view/admin_nwrt/setup.htm'))
            and '## 9.5 🔴 运行条目 / Release 清理契约' in _clist131)
_ov133 = (R/"files/usr/lib/lua/luci/view/admin_nwrt/overview.htm").read_text(encoding="utf-8")
_st133 = (R/"files/www/cgi-bin/nwrt-state").read_text(encoding="utf-8")
_css133 = (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_hp133 = (R/"files/etc/hotplug.d/ieee80211/20-nss-wifi-netifd").read_text(encoding="utf-8")
_wfc133 = (R/"files/usr/sbin/nwrt-wifi-check").read_text(encoding="utf-8")
_r133_ok = ('## 9.6 🔴 R133 全量体检 / 内核适配清单' in _clist131
            and '移植界面必适配 6.18（见 9.6）' in _clist131
            and 'R133-KERNEL54-ADAPT' in _css133
            and 'nw-kadapt' in _ov133 and 'nw-dash' in _ov133
            and 'nw-topo-nodes' in _ov133 and 'nw-stations' in _ov133
            and 'r133=1' in _ov133 and 'r133=1' in _st133
            and 'o stations' in _st133 and 'iw dev' in _st133
            and '/sys/class/thermal/thermal_zone0/temp' in _st133
            and '[ "$n" -lt 90 ]' in _hp133 and 'ACS' in _wfc133
            and '## 9.5 🔴 运行条目 / Release 清理契约' in _clist131)
_cl134 = _clist131
_fl134 = (R/"docs/刷机与验收.md").read_text(encoding="utf-8")
_mp134 = (R/"docs/文件地图与迁移核对.md").read_text(encoding="utf-8")
_th134 = (R/"docs/主题与UBNT界面.md").read_text(encoding="utf-8")
_ld134 = (R/"docs/LED行为.md").read_text(encoding="utf-8")
_ip134 = (R/"docs/IPV6口径实证.md").read_text(encoding="utf-8")
_wr134 = [(R/w).read_text(encoding="utf-8") for w in
          ("files/etc/config/wireless","files.ap/etc/config/wireless","files.wds/etc/config/wireless")]
_css134 = _css133
_r134_seg = _css134[_css134.index('/* ══ R127'):_css134.index('/* R127-UNIFORM-DARK')]
_r134_ok = ('## 9.7 🔴 R134 防误导声明 / 5.4 禁用清单 / 断源修复对账' in _cl134
            and '5.4 白色/坏口径禁用 + 防误导（见 9.7）' in _cl134
            and '白色输入框 / 白底卡片 / 白色勾选内容' in _cl134
            and 'reference/old54/' in _cl134 and '149/HE80/20' in _cl134
            and '## 9.6 🔴 R133' in _cl134 and '## 9.5 🔴' in _cl134
            and 'R134-UBNT-LEFT-CLEAN' in _css134
            and 'position:fixed !important;left:0 !important' in _css134
            and 'width:104px' in _css134 and '覆盖 R132' in _css134
            and not re.search(r'(?:color|background):#fff\b', _r134_seg)
            and all(k in _r134_seg for k in ('#eaf3ff','#cfe3ff','#dbeaff'))
            and 'auto / HE160 / 28（或 20）' in _fl134 and '149/HE80 已作废' in _fl134
            and 'R134 勘误' in _mp134 and 'ch5g=auto / htmode=HE160' in _mp134
            and '唯一主日志 `## R69`' in _th134 and '唯一主日志 `## R63`' in _ld134
            and '不作修复依据' in _ip134
            and all('reference/old54/STANDARDS.md 第' not in w for w in _wr134))
_cl128 = (R/"scripts/cleanup-all.sh").read_text(encoding="utf-8")
_r128_ok = ("/tree/h3c-magic/最新UBOOT" in _gen128
            and "/blob/h3c-magic/nwrt/docs/64位U-Boot必读.md" in _gen128
            and "R1-R74" not in _gen128
            and "gggbin2026-vs010-rax3000q-6.18" not in _gen128
            and "/tree/main/" not in _gen128 and "/blob/main/" not in _gen128
            and "NEW=gggbin2026/OPENWRT6.18NSS-RAX3000Q-VS010" in _cl128)
_r127_boot = ("( boot ) >/dev/null 2>&1 &" in _wb
              and "-lt 90" in _wb and "/dev/console" in _wb)
_r126_ok  = "R126-LUCI-LEFT-MENU" in _r126_css and "#topmenu" in _r126_css and _r126_js and _r126_mf
_rm135 = (R/"docs/刷机与验收.md").read_text(encoding="utf-8")
_cur176 = (REPO/"VS010-6.18-配置清单-R179.md").read_text(encoding="utf-8")
_fl135 = (R/"docs/刷机与验收.md").read_text(encoding="utf-8")
_rw135 = (REPO/"README.wds-ap.md").read_text(encoding="utf-8")
_cl135 = _clist131
_r135_ok = ('🔴' in _rm135 and '刷机' in _rm135
            and 'MR3000D-CI' in _rm135 and '没有实际机器测试过' in _rm135
            and 'RAX3000Q' in _rm135 and '有实机' in _rm135 and 'VS010' in _rm135
            and '无实机测试' in _cur176 and '实机 7×24 未测' in _cur176
            and '## 9.8 🔴 R135 编译成功通知契约' in _cl135
            and '编译成功通知契约' in _cl135 and '6 组直链' in _cl135
            and '实机验证标注 + 编译通知契约（见 9.8）' in _cl135
            and '3000Q 没有实机试' in _cl135 and '口误' in _cl135
            and 'R135' in _cl135 and '9.5 🔴' in _cl135 and '9.6 🔴' in _cl135 and '9.7 🔴' in _cl135
            and '没有实际机器测试过' in _fl135 and '没有实际机器测试过' in _rw135)
_css136 = _r126_css
_seg136 = _css136.split('R136-UBNT-READABLE',1)[-1]
_js136 = (R/"files/www/luci-static/ubnt/nwrt-24h.js")
_js136t = _js136.read_text(encoding="utf-8") if _js136.is_file() else ""
_lf136 = (R/"files/etc/init.d/luci-fix").read_text(encoding="utf-8")
_eg136 = (R/"files/etc/init.d/nwrt-entry-guard").read_text(encoding="utf-8")
_ov136 = (R/"files/usr/lib/lua/luci/view/admin_nwrt/overview.htm").read_text(encoding="utf-8")
_mf136 = (R/"files.manifest").read_text(encoding="utf-8")
_tf136 = (R/"files/usr/sbin/nwrt-theme-fix").read_text(encoding="utf-8")
_cl136 = _cl135
_r136_ok = ('## 9.9 🔴 R136 后台可读性契约' in _cl136
            and '后台可读性契约（见 9.9）' in _cl136
            and 'R136-UBNT-READABLE' in _css136
            and '--nw-side:216px' in _css136 and 'clamp(13.5px,1.05vw,16px)' in _css136
            and '.cbi-tabmenu li > a' in _seg136 and '.cbi-button' in _seg136
            and '.cbi-dropdown' in _seg136 and 'display:block !important' in _seg136
            and not re.search(r'(?:color|background):#fff\b', _seg136)
            and 'R103-24H' in _js136t and 'NWRT_24H' in _js136t
            and 'www/luci-static/ubnt/nwrt-24h.js' in _mf136
            and 'nwrt-24h.js' in _tf136 and 'nwrt-24h.js' in _eg136
            and 'nwrt-24h.js' in _lf136 and "zonename='Asia/Shanghai'" in _lf136
            and "zonename='Asia/Shanghai'" in _eg136
            and 'nwrt-24h.js' in _ov136 and 'has24' in _ov136
            and '9.5 🔴' in _cl136 and '9.6 🔴' in _cl136 and '9.7 🔴' in _cl136 and '9.8 🔴' in _cl136)
_apnet = (R/"files.ap/etc/config/network").read_text(encoding="utf-8")
_apcfg = (R/"files.ap/etc/nwrt/user.cfg").read_text(encoding="utf-8")
_eg137 = (R/"files/etc/init.d/nwrt-entry-guard").read_text(encoding="utf-8")
_fb137 = (R/"files/usr/sbin/nwrt-ap-fallback").read_text(encoding="utf-8")
_hp137 = (R/"files/etc/hotplug.d/iface/89-nwrt-ap-fallback").read_text(encoding="utf-8")
_g137  = (R/"scripts/ci-gate.sh").read_text(encoding="utf-8")
_i137  = (R/"scripts/ci/inject-rootfs.sh").read_text(encoding="utf-8")
_v137  = (R/"scripts/ci/verify-rootfs.py").read_text(encoding="utf-8")
_cl137 = _cl135
_r137_ok = ('## 9.10 🔴 R137 AP 管理地址契约' in _cl137
            and 'AP 管理地址契约（见 9.10）' in _cl137
            and "option proto 'static'\n\toption ipaddr '172.10.10.241'" in _apnet
            and 'R137 · AP 接入点固件出厂：静态管理地址' in _apnet
            and "option ipaddr '172.10.10.241'" in _apnet
            and "option netmask '255.255.252.0'" in _apnet
            and 'lan_proto=static' in _apcfg
            and '手动静态 IP · 出厂默认' in (R/"files.ap/usr/lib/lua/luci/view/admin_nwrt/setup.htm").read_text(encoding="utf-8")
            and 'R137-MGMT' in _eg137 and 'feed_mgmt_ip' in _eg137
            and 'ip addr replace 172.10.10.241/22' in _eg137
            and 'ip addr replace' in _fb137 and 'ip addr replace' in _hp137
            and '[ "$LP" = dhcp ]' in _hp137
            and '⑪' in _g137 and '固件仓不写' in _g137 and "'172.10.10.'" in _g137  # R191：门禁不再写死 IP，改为断言固件仓不写任何配置值
            and 'lan_proto=static' in _i137 and 'lan_proto=static' in _v137
            and 'AP 出厂静态 172.10.10.241/22' in (R/"files/usr/sbin/nwrt-entry-check").read_text(encoding="utf-8")
            and 'AP=静态管理地址' in (R/"files/usr/sbin/nwrt-factory-check").read_text(encoding="utf-8")
            and '9.5 🔴' in _cl137 and '9.6 🔴' in _cl137 and '9.7 🔴' in _cl137
            and '9.8 🔴' in _cl137 and '9.9 🔴' in _cl137)
_ui138 = (R/"files/www/index.html").read_text(encoding="utf-8")
_cg138 = (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_st138 = (R/"files/www/cgi-bin/nwrt-state").read_text(encoding="utf-8")
_tf138 = (R/"files/usr/sbin/nwrt-theme-fix").read_text(encoding="utf-8")
_eg138 = (R/"files/etc/init.d/nwrt-entry-guard").read_text(encoding="utf-8")
_lf138 = (R/"files/etc/init.d/luci-fix").read_text(encoding="utf-8")
_inj138 = (R/"scripts/ci/inject-rootfs.sh").read_text(encoding="utf-8")
_uip138 = (R/"scripts/ci/inject-ui-profile.py")
_cl138 = _cl135
_r138_ok = ('## 9.11 🔴 R138' in _cl138
            and 'AP 管理地址契约（见 9.10）' in _cl138
            and _uip138.is_file() and 'inject-ui-profile.py' in _inj138
            and '<!-- R138:WDS_ONLY -->' in _ui138
            and '<!-- R138:AP_ONLY -->' in _ui138
            and 'var _nwstub=' in _ui138 and 'mib(' in _ui138
            and '高级设置（OpenWrt 后台）' in _ui138
            and "option clock_hourcycle 'h23'" in (R/"files/etc/config/system").read_text(encoding="utf-8")
            and "option clock_timestyle '1'" in (R/"files/etc/config/system").read_text(encoding="utf-8")
            and "clock_hourcycle='h23'" in _lf138 and "clock_timestyle='1'" in _eg138
            and 'R138-UBNT-FULL' in _cg138 and '--nw-side:220px' in _cg138
            and 'linear-gradient(90deg,#2f7bff,#4b8dff)' in _cg138
            and 'ifacebox-head' in _cg138
            and ("NEWMARK='R138-UBNT-FULL'" in _tf138 or "NEWMARK='R139-UI-PASS'" in _tf138)
            and ('R138-UBNT-FULL' in _eg138 or 'R139-UI-PASS' in _eg138)
            and 'mem_avail_kb' in _st138 and 'l2guard' in _st138
            and "option enabled '1'" in (R/"files/etc/config/l2guard").read_text(encoding="utf-8")
            and '9.5 🔴' in _cl138 and '9.6 🔴' in _cl138 and '9.7 🔴' in _cl138
            and '9.8 🔴' in _cl138 and '9.9 🔴' in _cl138 and '9.10 🔴' in _cl138)
_ui139 = (R/"files/www/index.html").read_text(encoding="utf-8")
_cg139 = (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_cl139 = _cl135
_r139_ok = ('## 9.12 🔴 R139' in _cl139
            and '界面根治契约（见 9.11）' in _cl139
            # 四视图单模式化补完（R138 只做了 /www/index.html）
            and '<%=nwname%> · UBNT' in (R/"files/usr/lib/lua/luci/view/admin_nwrt/status.htm").read_text(encoding="utf-8")
            and '<%=nwname%> · UBNT' in (R/"files/usr/lib/lua/luci/view/admin_nwrt/overview.htm").read_text(encoding="utf-8")
            and 'aria-label="AP 接入点 界面导航"' in (R/"files.ap/usr/lib/lua/luci/view/admin_nwrt/setup.htm").read_text(encoding="utf-8")
            and 'aria-label="WDS 网桥 界面导航"' in (R/"files.wds/usr/lib/lua/luci/view/admin_nwrt/setup.htm").read_text(encoding="utf-8")
            and ('三页互访 · 后台互通' in (R/"files/usr/lib/lua/luci/view/admin_nwrt/status.htm").read_text(encoding="utf-8")
                or '运行界面 ↔ 高级后台互通' in (R/"files/usr/lib/lua/luci/view/admin_nwrt/status.htm").read_text(encoding="utf-8"))
            and 'data-profile=' not in (R/"files/usr/lib/lua/luci/view/admin_nwrt/overview.htm").read_text(encoding="utf-8")
            # 单位口径：速率十进制 MB/s；累计与内存二进制 MiB
            and '/dt/1000000' in _ui139
            and (R/"files/www/luci-static/ubnt/nwrt-traffic.js").read_text(encoding="utf-8").count('/dt/1000000') >= 2
            and 'v=(n-o)/t/1000000' in (R/"files/www/cgi-bin/nwrt-state").read_text(encoding="utf-8")
            and 'string.format("%.1f MiB", n / 1024)' in (R/"files/usr/lib/lua/luci/view/admin_nwrt/status.htm").read_text(encoding="utf-8")
            and "toFixed(1)+' MiB'" in (R/"files/www/luci-static/ubnt/nwrt-port-status.js").read_text(encoding="utf-8")
            and '状态不可测' in (R/"files/www/luci-static/ubnt/nwrt-port-status.js").read_text(encoding="utf-8")
            # 窄屏让位回归修复 + 幂等标记升级
            and 'R139-UI-PASS' in _cg139
            # R139：R138 段 + R139 窄屏段各一处让位，缺一不可（防只改一处蒙混）
            and _cg139.count('margin-left:var(--nw-side) !important;margin-right:0 !important') >= 2
            and "NEWMARK='R139-UI-PASS'" in _tf138
            and 'R139-UI-PASS' in _eg138
            and 'R144-UBNT-RESPONSIVE' in (R/'files/www/luci-static/ubnt/ubnt-dark.css').read_text(encoding='utf-8')
            and 'R145-UI-FILL-ALIGN' in (R/'files/www/luci-static/ubnt/ubnt-dark.css').read_text(encoding='utf-8')
            and 'nw-port-panel' in (R/'files/www/luci-static/ubnt/nwrt-port-status.js').read_text(encoding='utf-8')
            and 'o mode_label' in (R/'files/www/cgi-bin/nwrt-state').read_text(encoding='utf-8')
            and '工作模式（WDS 主 / WDS 客户端）' in (R/'files/www/index.html').read_text(encoding='utf-8')
            and '9.5 🔴' in _cl139 and '9.6 🔴' in _cl139 and '9.7 🔴' in _cl139
            and '9.8 🔴' in _cl139 and '9.9 🔴' in _cl139 and '9.10 🔴' in _cl139
            and '9.11 🔴' in _cl139)
_ui140 = (R/"files/www/index.html").read_text(encoding="utf-8")
_ip140 = (R/"scripts/ci/inject-ui-profile.py").read_text(encoding="utf-8")
_ov140 = (R/"files/usr/lib/lua/luci/view/admin_nwrt/overview.htm").read_text(encoding="utf-8")
_pj140 = (R/"files/www/luci-static/ubnt/nwrt-port-status.js").read_text(encoding="utf-8")
_cl140 = _cl139
_r140_ok = ('## 9.13 🔴 R140' in _cl140
            and '全界面梳理契约（见 9.12）' in _cl140
            # 界面分家：母版两类块标记 + 编译期裁块逻辑 + 两边禁词
            and '<!-- R140:WDS_FULL -->' in _ui140
            and '<!-- R140:AP_SIMPLE -->' in _ui140
            and '/* R140:WDS_FULL */' in _ui140
            and '/* R140:AP_SIMPLE */' in _ui140
            and '无线连接用户' in _ui140 and 'lc-users-ap' in _ui140
            and 'lc-sta-simple' in _ui140
            and '_other140' in _ip140 and '_p140js' in _ip140
            and '① 链路身份' in _ip140 and '已关联终端（简要）' in _ip140
            and "if '<!-- R138:' in s or '<!-- R140:' in s or '/* R140:' in s" in _ip140
            # 与高级后台互通（双向锚点）
            and 'class="adv" href="/cgi-bin/luci/"' in _ui140
            and '🔧 在高级设置里改' in _ui140
            and '运行界面 ↔ 高级后台双向互通' in _ui140
            and '运行界面 ↔ 高级后台互通' in _ov140
            and '↩ 返回运行界面' in _ov140
            # 网口实际速率 / 低于 1G 红 / 已连接（三处同口径）
            and '.port-rate.slow' in _ui140
            and "sp<1000?'slow':'ok'" in _ui140
            and '<span class="tag t-ok">已连接</span>' in _ui140
            and '状态不可测' in _ui140
            and '低于 1G 标红' in _ui140
            and '.nw-rate-slow' in _ov140
            and 'slow = (sn > 0 and sn < 1000)' in _ov140
            and 'nw-port-slow' in _pj140
            and 'slow:(n>0 && n<1000)' in _pj140
            # AP 高级设置页不再出现对方名字
            and '不可切到 WDS' not in (R/"files.ap/usr/lib/lua/luci/view/admin_nwrt/setup.htm").read_text(encoding="utf-8")
            and '高级后台兼容皮硬断言仍在' in (R/"scripts/ci-gate.sh").read_text(encoding="utf-8")
            and 'R140' in (R/"scripts/ci/verify-rootfs.py").read_text(encoding="utf-8")
            and 'R140' in (R/"scripts/verify-inject-once.py").read_text(encoding="utf-8")
            and '9.5 🔴' in _cl140 and '9.6 🔴' in _cl140 and '9.7 🔴' in _cl140
            and '9.8 🔴' in _cl140 and '9.9 🔴' in _cl140 and '9.10 🔴' in _cl140
            and '9.11 🔴' in _cl140 and '9.12 🔴' in _cl140)
_ui141 = (R/"files/www/index.html").read_text(encoding="utf-8")
_ov141 = (R/"files/usr/lib/lua/luci/view/admin_nwrt/overview.htm").read_text(encoding="utf-8")
_pj141 = (R/"files/www/luci-static/ubnt/nwrt-port-status.js").read_text(encoding="utf-8")
_cs141 = (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_cl141 = _cl140
_r141_ok = ('## 9.14 🔴 R141' in _cl141
            and '界面分家与网口速率契约（见 9.13）' in _cl141
            # 界面一：自研默认界面提示条 + 已连接恒绿
            and 'port-slow-alert' in _ui141
            and '.port-alert' in _ui141
            and '低于 1G 提示' in _ui141
            and '已连接恒绿' in _ui141
            and "if(sp<1000) _slow.push" in _ui141
            and '_pa.className=_slow.length?' in _ui141
            and '<span class="tag t-ok">已连接</span>' in _ui141
            and "sp<1000?'slow':'ok'" in _ui141
            # 界面二：高级概览提示条 + pill 恒绿 / 速率值红
            and '.nw-rate-slow' in _ov141
            and 'nw-slow-note' in _ov141
            and 'local slow_txt = table.concat(slow_list' in _ov141
            and '已连接恒绿' in _ov141
            and '低于 1G 提示' in _ov141
            # 界面三：状态总览提示条 + 行恒绿 / 速率片段红
            and 'nw-port-slow-alert' in _pj141
            and 'nw-port-slow-note' in _pj141
            and '已连接状态恒绿' in _pj141
            and 'el.className=st.cls;' in _pj141
            and 'class="nw-port-slow"' in _pj141
            # 主题皮：提示条样式 + 已连接恒绿兜底；R140 整颗红已移除
            and 'R141 · 三界面' in _cs141
            and 'nw-port-slow-alert' in _cs141
            and '.nw-port.slow{' not in _ov141
            # 编译期 / 产物级 / 自检同步
            and 'port-slow-alert' in (R/"scripts/ci/inject-ui-profile.py").read_text(encoding="utf-8")
            and 'R141' in (R/"scripts/ci/inject-rootfs.sh").read_text(encoding="utf-8")
            and 'R141' in (R/"scripts/ci/verify-rootfs.py").read_text(encoding="utf-8")
            and 'R141' in (R/"scripts/verify-inject-once.py").read_text(encoding="utf-8")
            and 'R141' in (R/"scripts/ci-gate.sh").read_text(encoding="utf-8")
            and '9.5 🔴' in _cl141 and '9.6 🔴' in _cl141 and '9.7 🔴' in _cl141
            and '9.8 🔴' in _cl141 and '9.9 🔴' in _cl141 and '9.10 🔴' in _cl141
            and '9.11 🔴' in _cl141 and '9.12 🔴' in _cl141 and '9.13 🔴' in _cl141)
_vr142 = (R/"scripts/ci/verify-rootfs.py").read_text(encoding="utf-8")
_r142_ok = ('## 9.15 🔴 R142' in _cl141
            and '界面分家与网口速率契约（见 9.13）' in _cl141
            and 'def marksync(' in _vr142
            and '皮与幂等标记同步' in _vr142
            and r"NEWMARK='([^']+)'" in _vr142   # helper 用正则读标记，不绑任何轮次版本号
            and "t('usr/sbin/nwrt-theme-fix', \"NEWMARK='R138-UBNT-FULL'\"" not in _vr142
            and '⑫' in (R/"scripts/ci-gate.sh").read_text(encoding="utf-8")
            and '9.14 🔴' in _cl141)
_vr143 = (R/"scripts/ci/verify-rootfs.py").read_text(encoding="utf-8")
_cg143 = (R/"scripts/ci-gate.sh").read_text(encoding="utf-8")
_cs146 = (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_tf146 = (R/"files/usr/sbin/nwrt-theme-fix").read_text(encoding="utf-8")
_eg146 = (R/"files/etc/init.d/nwrt-entry-guard").read_text(encoding="utf-8")
_r146_ok = ('## 9.19 🔴 R146' in _cl141
            and '## 9.20 🔴 R146' in _cl141
            and '5.4 布局骨架移植契约（见 9.20）' in _cl141
            and 'R146-UBNT54-LAYOUT' in _cs146
            and '--nw-side:15rem' in _cs146
            and '@media(max-width:1366px)' in _cs146
            and 'flex-grow:1 !important;min-width:0' in _cs146
            and 'R146-UBNT54-LAYOUT' in _tf146
            and 'R146-UBNT54-LAYOUT' in _eg146
            and '⑫' in _cg143 and '⑮' in _cg143
            and 'R146' in _vr143
            and '9.18 🔴' in _cl141)
_r143_ok = ('## 9.16 🔴 R143' in _cl141
            and '编译期脚本真跑契约（见 9.16）' in _cl141
            and 'import re' in _vr143
            and 'R143' in _vr143
            and 'verify-rootfs.py' in _cg143
            and 'subprocess.run' in _cg143
            and '⑯' in _cg143
            and '⑪' in _cg143
            and '9.15 🔴' in _cl141)

_cs147 = (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_r147_ok = ('## 9.21 🔴 R147' in _cl141
            and '登录页 UBNT 皮段禁删（见 9.21）' in _cl141
            and 'R147-UBNT-LOGIN' in _cs147
            and '--nw-login-title' in _cs147
            and '@media(max-width:420px)' in _cs147
            and 'R147-UBNT-LOGIN' in _tf146
            and 'R147-UBNT-LOGIN' in _eg146
            and 'R147' in (R/"scripts/ci/inject-rootfs.sh").read_text(encoding="utf-8")
            and 'R147' in _vr143
            and '⑯' in _cg143
            and '高级后台兼容皮硬断言仍在' in _cg143)

_cs148 = (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_r148_ok = ('## 9.22 🔴 R148' in _cl141
            and '5.4 系统图左栏移植（见 9.22）' in _cl141
            and 'R148-UBNT54-MENU' in _cs148
            and '--nw-menu-title' in _cs148
            and 'nw-backlink' in (R/"files/www/luci-static/ubnt/nwrt-port-status.js").read_text(encoding="utf-8")
            and 'R148 AP 无线模式归一' in (R/"files/usr/sbin/nwrt-apply-mode").read_text(encoding="utf-8")
            and 'radio_mode_label' in (R/"files/www/cgi-bin/nwrt-state").read_text(encoding="utf-8")
            and 'R148-UBNT54-MENU' in _tf146
            and 'R148-UBNT54-MENU' in _eg146
            and 'R148' in _cg143
            and 'R148-UBNT54-MENU' in (R/"scripts/ci/inject-rootfs.sh").read_text(encoding="utf-8")
            and 'R148' in _vr143
            and '9.21 🔴' in _cl141)

_cs149 = _cs148 if False else (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_r149_ok = ('## 9.23 🔴 R149' in _cl141
            and '5.4 图标字形移植（见 9.23）' in _cl141
            and 'R149-UBNT54-ICONS' in _cs149
            and "font-family:'nw-icon'" in _cs149
            and "content:\"\\e906\"" in _cs149
            and "content:\"\\e915\"" in _cs149
                        and "content:\"\\e90f\"" in _cs149
            and (R/"files/www/luci-static/ubnt/fonts/argon.woff2").is_file()
            and 'R149-UBNT54-ICONS' in _tf146
            and 'R149-UBNT54-ICONS' in _eg146
            and 'R149' in _cg143
            and 'R149' in _vr143
            and '9.22 🔴' in _cl141)

_cs150 = (R/"files/www/luci-static/ubnt/ubnt-dark.css").read_text(encoding="utf-8")
_ui150 = (R/"files/www/index.html").read_text(encoding="utf-8")
_ps150 = (R/"files/www/luci-static/ubnt/nwrt-port-status.js").read_text(encoding="utf-8")
_lf151 = (R/"files/etc/init.d/luci-fix").read_text(encoding="utf-8")
_tx151 = (R/"files/www/luci-static/ubnt/nwrt-txpower.js").read_text(encoding="utf-8")
_r150_ok = ('## 9.24 🔴 R150' in _cl141
            and '5.4 登录页两模式（见 9.24）' in _cl141
            and 'R150-UBNT54-LOGIN' in _cs150
            and 'R150-UBNT-SMOOTH' in _cs150
            and 'R151-UBNT-RESPONSIVE-FIX' in _cs150
            and 'R152-UBNT-LOGIN-FIELD' in _cs150
            and 'nwSyncRoleIp' in _ui150
            and 'AP-WDS-ZTJM' in (R.parent/'VS010-RAX3000Q-MR3000DCI-k6.18.64-R152-配置清单.md').read_text(encoding='utf-8')
            and 'nwrt-txpower.js' in _lf151
            and 'R151' in _tx151
            and '--nw-login-mark' in _cs150
            and 'contain:layout style' in _cs150
            and '_nwInflight' in _ui150
            and 'if(_nwInflight || document.hidden) return;' in _ui150
            and '_nwInflight=false;' in _ui150
            and '_nwHtmlCache' in _ui150
            and 'AbortController' in _ui150
            and 'requestAnimationFrame' in _ui150
            and 'visibilitychange' in _ui150
            and '_busy' in _ps150
            and 'R150-UBNT54-LOGIN' in _tf146
            and 'R150-UBNT54-LOGIN' in _eg146
            and 'R150' in _cg143
            and 'R150' in _vr143
            and '9.23 🔴' in _cl141)
ck("日志类文档只 1 份 + 零单轮报告 + 零 pyc + 唯一现行清单 + 标题到最新轮 + 首页介绍/固定清单已锁 + R126 左菜单/端口真值齐",
   len(logs) == 1 and not _junk and not _pyc and len(_lists) == 1
   and '# VS010-6.18 · 三机型 WDS / AP 分固件' in (REPO/'README.md').read_text(encoding='utf-8')
   and '十九、首页介绍与固定文件口径' in (REPO/'VS010-6.18-配置清单-R179.md').read_text(encoding='utf-8')
   and _r126_ok and _r127_ok and _r127_boot and _r128_ok and _r129_ok and _r130_ok and _r131_ok and _r132_ok and _r133_ok and _r134_ok and _r135_ok and _r136_ok and _r137_ok and _r138_ok and _r139_ok and _r140_ok and _r141_ok and _r142_ok and _r143_ok and _r146_ok and _r147_ok and _r148_ok and _r149_ok and _r150_ok and f"R1 → R{_newest}" in _main,
   str([p.name for p in logs]) + " junk=" + str(sorted(set(_junk)))
   + " pyc=" + str(len(_pyc)) + " lists=" + str([p.name for p in _lists]))
bad = []
for p in sorted((R/"files").rglob("*")):
    if p.is_file() and p.suffix in (".sh", ".htm", ".lua", ".conf", ""):
        t = p.read_text(encoding="utf-8", errors="replace")
        if ">> /etc/config/" in t or re.search(r"uci add network", t): bad.append(p.name)
ck("无重复/追加式注入 UCI", not bad, str(bad[:4]))
main = logs[0].read_text(encoding="utf-8") if logs else ""
ck("主日志已追加 R80（未新建日志）", "## R80" in main)
print("[principles] " + ("✅ 6/6 PASS" if not F else "❌ %d 项未过" % len(F)))
sys.exit(1 if F else 0)
