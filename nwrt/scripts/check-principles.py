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
            and '修复日志-全量合并-R1-R130.md' in _gen130)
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
ck("日志类文档只 1 份 + 零单轮报告 + 零 pyc + 唯一现行清单 + 标题到最新轮 + R126 左菜单/端口真值齐",
   len(logs) == 1 and not _junk and not _pyc and len(_lists) == 1
   and _r126_ok and _r127_ok and _r127_boot and _r128_ok and _r129_ok and _r130_ok and f"R1 → R{_newest}" in _main,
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
