#!/bin/sh
# VS010-6.18 · R444 清仓门禁：只核验现行编译链的运行代码与配置真值
set -eu
D=$(cd "$(dirname "$0")" && pwd)
while { [ ! -f "$D/.github/workflows/build.yml" ] || [ ! -d "$D/nwrt" ]; } && [ "$D" != / ]; do D=$(dirname "$D"); done
cd "$D" || exit 1
python3 - <<'PY'
import pathlib, hashlib, yaml, re, subprocess, sys, json, ast
R = pathlib.Path.cwd(); F = []; TOT = [0]
def ck(name, cond, detail=''):
    TOT[0] += 1
    if cond: print('  PASS ', name)
    else: print('  FAIL ', name, '|', str(detail)[:220]); F.append(name)
def rd(p): return (R/p).read_text(encoding='utf-8', errors='replace')
def ex(p): return (R/p).is_file()
def bashn(p): return subprocess.run(['bash','-n',str(R/p)],capture_output=True).returncode
def pyok(p):
    try: ast.parse((R/p).read_text(encoding='utf-8',errors='replace')); return True
    except Exception: return False
# ── A 结构 ──────────────────────────────────────────────────────────
try:
    y = rd('.github/workflows/build.yml'); d = yaml.safe_load(y)
    ck('A1 build.yml YAML 可解析', bool(d))
except Exception as e:
    print('[ci-gate] ❌ YAML', e); sys.exit(1)
ck('A2 两份 workflow 逐字节一致', (R/'.github/workflows/build.yml').read_bytes()==(R/'nwrt/.github/workflows/build.yml').read_bytes())
ck('A3 两份门禁逐字节一致', (R/'ci-gate.sh').read_bytes()==(R/'nwrt/scripts/ci-gate.sh').read_bytes())
ck('A4 无 git 冲突标记', not any(k in y for k in ('<<<<<<<','=======','>>>>>>>')))
BS = d['jobs']['build']['steps']; M = d['jobs']['build']['strategy']['matrix']
bad = []; over = []
for jn, j in d['jobs'].items():
    for st in j.get('steps', []):
        r = st.get('run')
        if not isinstance(r, str): continue
        L = len(r.encode()) + 10*len(r.splitlines())
        if '${{' in r and L > 20000: over.append((jn, st.get('name'), L))
        t = re.sub(r'\$\{\{[^}]*\}\}', 'X', r)
        if subprocess.run(['bash','-n'], input=t, capture_output=True, text=True).returncode: bad.append((jn, st.get('name')))
ck('A5 全部 run 块 bash -n', not bad, bad)
ck('A6 含表达式 run 块 <20000', not over, over)
ck('A7 矩阵 3 机型 × 3 模式', M.get('device')==['vs010','rax3000q','mr3000d-ci'] and M.get('mode')==['ap','wds-master','wds-client'], M)
names = [s.get('name','') for s in BS]
MAIN = ['Checkout 上游源码树','本仓已验证快照强制写回','板级注入','ZTJM 单包接入','固化本模式出厂真值','关 IPv6 与 LED 回读','Assemble .config','Download sources','编译','定位产物并改名','上传本套']
pos = [next((i for i,n in enumerate(names) if n.startswith(k)), -1) for k in MAIN]
ck('A8 编译主线 11 步齐且顺序正确', all(i>=0 for i in pos) and pos==sorted(pos), pos)
ck('A9 单轨 mode：无 suite 合包分支', 'if [ "$PKG_TRACK" = "suite" ]' not in y and 'PKG_TRACK' in y)
# ── B 文件齐 ────────────────────────────────────────────────────────
CI = ['apply-mode-profile.sh','assemble-config.sh','check-dualband.py','check-uhttpd-security.sh',
 'check-ztjm-data-chain.sh','fetch-release-dl.sh','inject-bdf.sh','inject-dts.sh','inject-led-wifi.sh',
 'inject-pinned-upstream.sh','keep-five.sh','led-wifi.hotplug','led-wifi.initd','make-release-page.py',
 'make-vendor-dl-manifest.sh','nwrt-entry-heal.initd','nwrt-iperf3-server.initd','nwrt-wifi-heal.initd',
 'prefetch-dl-critical.sh','rpcd-acl-ztjm.json','rpcd-ztjm','stage-vendor-dl.sh',
 'ztjm-apk-extract-shim.py','ztjm-fetch-apk.sh','ztjm-install-suite.sh','ztjm-prefetch-api.py',
 'ztjm-speed.cgi','ztjm-speed.sh']
ck('B1 编译链 28 件运行代码全在', all(ex('nwrt/scripts/ci/'+x) for x in CI), [x for x in CI if not ex('nwrt/scripts/ci/'+x)])
CFG = ['common.seed','gen-config.sh','plugin-manifest.conf','shadow.default','ttl-login.sh','ttyd.config','wds-ap.fragment',
 'ztjm-mode-profiles/ap.conf','ztjm-mode-profiles/wds-master.conf','ztjm-mode-profiles/wds-client.conf']
ck('B2 配置真值 10 件全在', all(ex('nwrt/config/'+x) for x in CFG), [x for x in CFG if not ex('nwrt/config/'+x)])
BOARD = ['cmcc_rax3000q','cmcc_mr3000d-ci','cucc_vs010']
DTS = {'cmcc_rax3000q':'ipq5018-rax3000q.dts','cmcc_mr3000d-ci':'ipq5018-mr3000d-ci.dts','cucc_vs010':'ipq5018-cucc-vs010.dts'}
ck('B3 三机型 DTS + 6 份 BDF 全在',
   all(ex(f'nwrt/board/{b}/dts/{n}') for b,n in DTS.items())
   and all(ex(f'nwrt/board/{b}/bdf/board-{b}.{e}') for b in BOARD for e in ('ipq5018','qcn6122')),
   [b for b in BOARD if not ex(f'nwrt/board/{b}/bdf/board-{b}.ipq5018')])
ck('B4 共享 dtsi 3 份 + flyfish pinned 快照在',
   all(ex('nwrt/board/shared/dtsi/'+x) for x in ('ipq5018-ess.dtsi','ipq5018-nss.dtsi','ipq5018-qcn6122.dtsi'))
   and all(ex('nwrt/board/baselines/flyfish-6.18-nss/upstream/'+x) for x in
           ('feeds.conf.default','ci-common.config','ci-kmods-extra.config','ci-h3c.config','config-6.18','ipq-wifi-Makefile','image-ipq50xx.mk')))
ck('B5 上游红线体检 + 基线 + 离线资产清单在',
   ex('nwrt/scripts/check-upstream-fixes.py') and ex('nwrt/baseline.env')
   and ex('nwrt/vendor/dl/RELEASE-DL.sha256') and ex('CHECKSUMS.sha256'))
ck('B6 现行说明 2 件在', ex('README.md') and ex('清仓核验报告.md'))
# ── C 语法 ──────────────────────────────────────────────────────────
shs = sorted(str(p.relative_to(R)) for p in R.rglob('*')
             if p.is_file() and (p.suffix in ('.sh','.initd','.hotplug','.cgi') or p.name in ('rpcd-ztjm','ci-gate.sh'))
             and '.git' not in p.parts)
pys = sorted(str(p.relative_to(R)) for p in R.rglob('*.py') if p.is_file() and '.git' not in p.parts)
jsons = sorted(str(p.relative_to(R)) for p in R.rglob('*.json') if p.is_file() and '.git' not in p.parts)
ck('C1 全部 sh/initd/hotplug/cgi bash -n', not [x for x in shs if bashn(x)], [x for x in shs if bashn(x)])
ck('C2 全部 py 可 ast 解析', not [x for x in pys if not pyok(x)], [x for x in pys if not pyok(x)])
jb = []
for x in jsons:
    try: json.loads(rd(x))
    except Exception: jb.append(x)
ck('C3 全部 json 可解析', not jb, jb)
# ── D 编译链真值（面向运行代码） ─────────────────────────────────────
_pin = rd('nwrt/scripts/ci/inject-pinned-upstream.sh'); _dts = rd('nwrt/scripts/ci/inject-dts.sh'); _bdf = rd('nwrt/scripts/ci/inject-bdf.sh')
_gen = rd('nwrt/config/gen-config.sh'); _seed = rd('nwrt/config/common.seed'); _frag = rd('nwrt/config/wds-ap.fragment')
_pre = rd('nwrt/scripts/ci/ztjm-prefetch-api.py'); _ins = rd('nwrt/scripts/ci/ztjm-install-suite.sh')
_amp = rd('nwrt/scripts/ci/apply-mode-profile.sh'); _heal = rd('nwrt/scripts/ci/nwrt-wifi-heal.initd')
_li = rd('nwrt/scripts/ci/led-wifi.initd'); _lh = rd('nwrt/scripts/ci/led-wifi.hotplug')
_dat = rd('nwrt/scripts/ci/check-ztjm-data-chain.sh'); _page = rd('nwrt/scripts/ci/make-release-page.py')
_ilw = rd('nwrt/scripts/ci/inject-led-wifi.sh'); _speed = rd('nwrt/scripts/ci/ztjm-speed.cgi')
ck('D1 PIN 上游 ref 与 baseline.env 一致',
   "1ccf836b4a649ea1170a9b492a5170d3b3cd4561" in y and 'PIN_FLYFISH_6_18_NSS=1ccf836' in rd('nwrt/baseline.env'))
ck('D2 pinned 快照 7 项 CRITICAL + 6 份 BDF create + 红线体检调用',
   all(k in _pin for k in ("pin 'feeds.conf.default'","pin 'ci-common.config'","pin 'ci-kmods-extra.config'",
      "pin 'ci-h3c.config'","pin 'config-6.18'","pin 'ipq-wifi-Makefile'","pin 'image-ipq50xx.mk'",
      'for dev in cucc_vs010 cmcc_rax3000q cmcc_mr3000d-ci','check-upstream-fixes.py')))
ck('D3 DTS 强制注入 3 份 + 共享 dtsi + 开机绿锚点',
   all(k in _dts for k in ('ipq5018-rax3000q.dts','ipq5018-mr3000d-ci.dts','ipq5018-cucc-vs010.dts',
      'ipq5018-ess.dtsi','ipq5018-nss.dtsi','R106-LED-BOOT-GREEN','led-boot = &led_status_green','LED_COLOR_ID_GREEN')))
ck('D4 BDF 双总线 + 逐机型归属',
   all(k in _bdf for k in ('IPQ5018','QCN6122','board-2.bin','hw1.0')))
ck('D5 gen-config / seed / fragment 关键符号',
   all(k in _gen for k in ('common.seed','wds-ap.fragment','CONFIG_PACKAGE_iperf3=y'))
   and 'CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y' in _frag
   and 'CONFIG_PACKAGE_apk=y' in (_seed+_frag)
   and 'R435 ip-full=y' in y)
ck('D6 主题拉最新：权威清单 + compat.MODE + 拒降级/拒混存',
   all(k in _pre for k in ('latest-release.json','compat','releases/latest'))
   and all(k in y for k in ('latest-release.json','ZTJM_PACKAGE_TRACK','混入多个主题 apk','R405 stamp')))
ck('D7 主题装机主件 STRICT=1 + 34 项映射 + cgi_prefix 接线',
   'ZTJM_STRICT' in _ins and '34 项映射' in _ins and 'cgi_prefix' in (_amp+_dat))
ck('D8 出厂真值按模式固化：role/conffile/wireless/uhttpd/shadow/rpcd',
   all(k in _amp for k in ('SSID5_EFF','KEY5_EFF','/etc/config/rpcd','/etc/config/wireless',
      'uhttpd','shadow','mode-locked','R442 AP 出厂实证'))
   and 'apply-mode-profile.sh' in y)
ck('D9 登录链：luci.sauth / ubuspath / ubus_socket / rpcd 全 ACL',
   all(k in _amp for k in ("luci.sauth='internal'",'luci.sauth.sessiontime','luci.main.ubuspath','ubus_socket',
      "option password '\\$p\\$root'"))
   and 'www/cgi-bin/luci' in y and 'ubus call session get' in _speed)
ck('D10 R443 开机绿灯：default-on + 删 led_wan 抢灯段 + 唯一写者',
   "uci -q set system.nwrt_green.trigger='default-on'" in _amp
   and 'uci -q delete system.led_wan' in _amp
   and '97:nwrt-led' not in y and '98:nwrt-led-color' not in y
   and 'S98nwrt-led-wifi' in _ilw)
ck('D11 S98/hotplug 同向保绿 + 红灯 netdev 随真实收发包',
   all(k in _li for k in ('echo none > "$G/trigger"','max_b "$G"','echo netdev > "$R/trigger"',
      'echo 1 > "$R/tx"','echo 1 > "$R/rx"','echo 0 > "$R/link"','USE_PROCD=0'))
   and all(k in _lh for k in ('echo none > "$G/trigger"','"$IFC" > "$R/device_name"')))
ck('D12 S97 无线自愈：射频稳定窗口 + 全部 path + wifi up + VAP 判定',
   all(k in _heal for k in ('R442 ieee80211 射频稳定','skip[pt]','wifi up','R442 有限重试后仍无 VAP'))
   and '/sys/class/ieee80211/phy*' in y)
ck('D13 rc.local 有限等 phy 再 wifi up',
   '[wifi] R422' in y and '/sys/class/ieee80211/phy*' in y and 'sleep 10' in y)
ck('D14 产物层回读：BDF 归属 / S50 / S97 / S98 / CGIBIN / rpcd / 绿灯',
   all(k in y for k in ('sha256sum "$b"','S50uhttpd','S97nwrt-wifi-heal','S98nwrt-led-wifi',
      'www/cgi-bin/luci','CONFIG_PACKAGE_rpcd=y','/sbin/rpcd','R443 缺开机绿灯真值键')))
# ── E 主题界面取数链（真实有效 / 显示正常） ──────────────────────────
SEG = ['wireless','w24','traffic','self','peer','system','network','time','links','interfaces','routes','leases','log']
FIELD = ['rate_mbps','rx_rate_mbps','tx_rate_mbps','ht_mhz','freq_mhz','rssi','snr_db','noise',
         'ccq','txpower','ssid','assoc_count','connected_s','rx_bytes','tx_bytes',
         'expected_throughput_mbps','authed','ports','operstate']
ck('E1 取数链实证脚本 13 段 + 契约字段 + 采集命令全在',
   all(k in _dat for k in SEG+FIELD+['iwinfo','jsonfilter','ht_mhz()','ztjm.location.latitude',
      'config location',"option cgi_prefix '/cgi-bin'",'Content-Type: application/json']))
ck('E2 取数链编译期实际调用 + 缺件拒编',
   'check-ztjm-data-chain.sh' in y and 'R416' in _dat)
ck('E3 出厂 conffile 有距离坐标入口（禁 RSSI 反推）',
   'config location' in rd('nwrt/config/ztjm-mode-profiles/ap.conf')
   or "config location 'location'" in y)
ck('E4 下载页生成器无失效文档链接',
   '清仓核验报告.md' in _page and 'VS010-6.18-配置清单-R179.md' not in _page
   and 'nwrt/docs/' not in _page)
ck('E5 拉取最新主题包且模式对应包不串',
   'MODE_PKG' in y and 'latest_url' in y and '按模式拉对应包' in y)
# ── F CHECKSUMS 自洽 ────────────────────────────────────────────────
lines = [l for l in rd('CHECKSUMS.sha256').splitlines() if l.strip()]
entries = {}
for l in lines:
    h, p = l.split('  ', 1); entries[p] = h
disk = {str(p.relative_to(R)) for p in R.rglob('*') if p.is_file() and '.git' not in p.parts} - {'CHECKSUMS.sha256'}
ck('F1 CHECKSUMS 无缺失/无多余条目', set(entries) == disk, {'缺': sorted(disk-set(entries))[:5], '多': sorted(set(entries)-disk)[:5]})
bad = [p for p, h in entries.items() if not ex(p) or hashlib.sha256((R/p).read_bytes()).hexdigest() != h]
ck('F2 CHECKSUMS 逐项 sha256 一致', not bad, bad)
print('[ci-gate] %s %d/%d PASS' % ('✅' if not F else '❌', TOT[0]-len(F), TOT[0]))
sys.exit(1 if F else 0)
PY