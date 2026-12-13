#!/usr/bin/env python3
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
_junk_pat = re.compile(r"^VS010-6\.18-R\d+.*(说明|报告|核验|简报|复盘)\.(md|txt)$")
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
            and 'name: 自动清理旧 Release（每次编译都执行' in _wf129
            and _wf129.find('name: 自动清理历史运行条目（每次编译都执行') < _wf129.find('  build:', _wf129.find('jobs:'))
            and 'actions/runs?per_page=100' not in _wf129)
_gen130 = (R/"scripts/make-download-page.py").read_text(encoding="utf-8")
_doc130a = (R/"docs/主题与UBNT界面.md").read_text(encoding="utf-8")
_doc130b = (R/"docs/固件下载页说明.md").read_text(encoding="utf-8")
_r130_ok = ('KEEP_RUNS: 5' in _wf129
            and "--paginate \\" in _wf129
            and "@tsv" in _wf129
            and "int(os.environ.get('KEEP') or '5')" in _wf129
            and '[prune] KEEP=%d' in _wf129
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
_rm135 = (REPO/"README.md").read_text(encoding="utf-8")
_fl135 = (R/"docs/刷机与验收.md").read_text(encoding="utf-8")
_rw135 = (REPO/"README.wds-ap.md").read_text(encoding="utf-8")
_cl135 = _clist131
_r135_ok = ('## 🔴 实机验证情况说明（R135' in _rm135
            and 'MR3000D-CI' in _rm135 and '没有实际机器测试过' in _rm135
            and 'RAX3000Q' in _rm135 and '有实机' in _rm135 and 'VS010' in _rm135
            and '编译成功 ≠ 实机可用' in _rm135
            and '## 9.8 🔴 R135 编译成功通知契约' in _cl135
            and '编译成功通知契约' in _cl135 and '6 组直链' in _cl135
            and '实机验证标注 + 编译通知契约（见 9.8）' in _cl135
            and '3000Q 没有实机试' in _cl135 and '口误' in _cl135
            and 'R135' in _cl135 and '9.5 🔴' in _cl135 and '9.6 🔴' in _cl135 and '9.7 🔴' in _cl135
            and '没有实际机器测试过' in _fl135 and '没有实际机器测试过' in _rw135)
ck("日志类文档只 1 份 + 零单轮报告 + 零 pyc + 唯一现行清单 + 标题到最新轮 + R126 左菜单/端口真值齐",
   len(logs) == 1 and not _junk and not _pyc and len(_lists) == 1
   and _r126_ok and _r127_ok and _r127_boot and _r128_ok and _r129_ok and _r130_ok and _r131_ok and _r132_ok and _r133_ok and _r134_ok and _r135_ok and f"R1 → R{_newest}" in _main,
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
