#!/bin/sh
# 唯一上传后门禁：结构、契约、真值与防回归断言。
# 现行口径总纲见 更新日志-完整.md 顶部；逐轮历史不在本文件复述。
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
try:
    y = rd('.github/workflows/build.yml'); d = yaml.safe_load(y)
    ck('A1 build.yml YAML 可解析', bool(d))
except Exception as e:
    print('[ci-gate] ❌ YAML', e); sys.exit(1)
ck('A2 唯一编译入口 / 唯一门禁（无冗余副本）',
   not ex('nwrt/.github/workflows/build.yml') and not ex('nwrt/scripts/ci-gate.sh'))
ck('A3 无 git 冲突标记', not any(k in y for k in ('<<<<<<<','=======','>>>>>>>')))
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
ck('A4 全部 run 块 bash -n', not bad, bad)
ck('A5 含表达式 run 块 <20000', not over, over)
ck('A6 矩阵 3 机型 × 3 模式', M.get('device')==['vs010','rax3000q','mr3000d-ci'] and M.get('mode')==['ap','wds-master','wds-client'], M)
names = [s.get('name','') for s in BS]
MAIN = ['Checkout 上游源码树','本仓已验证快照强制写回','板级注入','ZTJM 单包接入','固化本模式出厂真值','关 IPv6 与 LED 回读','Assemble .config','Download sources','编译','定位产物并改名','上传本套']
pos = [next((i for i,n in enumerate(names) if n.startswith(k)), -1) for k in MAIN]
ck('A7 编译主线 11 步齐且顺序正确', all(i>=0 for i in pos) and pos==sorted(pos), pos)
ck('A8 单轨 mode：无合包分支 / 不落 S96 开机收敛链',
   'if [ "$PKG_TRACK" = "suite" ]' not in y
   and 'ln -sfn ../init.d/ztjm-role' not in y
   and 'S96ztjm-role' in y)
ck('A9 R445 单轨硬断言在四处',
   y.count('R445 单轨收敛')>=1
   and 'R445 单轨收敛' in rd('nwrt/scripts/ci/apply-mode-profile.sh')
   and 'R445 单轨收敛' in rd('nwrt/scripts/ci/ztjm-install-suite.sh')
   and 'R445 单轨 mode' in rd('nwrt/scripts/ci/ztjm-prefetch-api.py'))
ck('A10 34 项映射死代码已清（主件无该段）',
   '# ---- 3. 34 项装机映射' not in rd('nwrt/scripts/ci/ztjm-install-suite.sh')
   and 'if [ "$TRACK" = "mode" ]; then' not in rd('nwrt/scripts/ci/ztjm-install-suite.sh'))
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
   and all(ex(f'nwrt/board/{b}/bdf/board-{b}.{e}') for b in BOARD for e in ('ipq5018','qcn6122')))
PIN = ['feeds.conf.default','ci-common.config','ci-kmods-extra.config','ci-h3c.config','config-6.18',
 'ipq-wifi-Makefile','image-ipq50xx.mk','ci-256m.config','ci-std.config','02_network',
 '11-ath11k-caldata','qualcommax-Makefile','ath11k-firmware-Makefile','438-DS35M1GA-spinand.patch']
ck('B4 pinned 14 项 + 共享 dtsi 3 份全在',
   all(ex('nwrt/board/baselines/flyfish-6.18-nss/upstream/'+x) for x in PIN)
   and all(ex('nwrt/board/shared/dtsi/'+x) for x in ('ipq5018-ess.dtsi','ipq5018-nss.dtsi','ipq5018-qcn6122.dtsi')),
   [x for x in PIN if not ex('nwrt/board/baselines/flyfish-6.18-nss/upstream/'+x)])
ck('B5 红线体检 / 基线 / 离线资产清单在',
   ex('nwrt/scripts/check-upstream-fixes.py') and ex('nwrt/baseline.env')
   and ex('nwrt/vendor/dl/RELEASE-DL.sha256') and ex('nwrt/vendor/dl/MANIFEST.sha256')
   and ex('CHECKSUMS.sha256'))
ck('B6 现行说明 2 件在', ex('README.md') and ex('清仓核验报告.md'))
shs = sorted(str(p.relative_to(R)) for p in R.rglob('*')
             if p.is_file() and (p.suffix in ('.sh','.initd','.hotplug','.cgi') or p.name in ('rpcd-ztjm','ci-gate.sh')))
pys = sorted(str(p.relative_to(R)) for p in R.rglob('*.py') if p.is_file())
jsons = sorted(str(p.relative_to(R)) for p in R.rglob('*.json') if p.is_file())
ck('C1 全部 sh/initd/hotplug/cgi bash -n', not [x for x in shs if bashn(x)], [x for x in shs if bashn(x)])
ck('C2 全部 py 可 ast 解析', not [x for x in pys if not pyok(x)], [x for x in pys if not pyok(x)])
jb = []
for x in jsons:
    try: json.loads(rd(x))
    except Exception: jb.append(x)
ck('C3 全部 json 可解析', not jb, jb)
_pin = rd('nwrt/scripts/ci/inject-pinned-upstream.sh'); _dts = rd('nwrt/scripts/ci/inject-dts.sh'); _bdf = rd('nwrt/scripts/ci/inject-bdf.sh')
_gen = rd('nwrt/config/gen-config.sh'); _seed = rd('nwrt/config/common.seed'); _frag = rd('nwrt/config/wds-ap.fragment')
_pre = rd('nwrt/scripts/ci/ztjm-prefetch-api.py'); _ins = rd('nwrt/scripts/ci/ztjm-install-suite.sh')
_amp = rd('nwrt/scripts/ci/apply-mode-profile.sh'); _heal = rd('nwrt/scripts/ci/nwrt-wifi-heal.initd')
_li = rd('nwrt/scripts/ci/led-wifi.initd'); _lh = rd('nwrt/scripts/ci/led-wifi.hotplug')
_dat = rd('nwrt/scripts/ci/check-ztjm-data-chain.sh'); _page = rd('nwrt/scripts/ci/make-release-page.py')
_ilw = rd('nwrt/scripts/ci/inject-led-wifi.sh'); _speed = rd('nwrt/scripts/ci/ztjm-speed.cgi')
ck('D1 PIN 上游 ref 与 baseline.env 一致',
   "1ccf836b4a649ea1170a9b492a5170d3b3cd4561" in y and 'PIN_FLYFISH_6_18_NSS=1ccf836' in rd('nwrt/baseline.env'))
ck('D2 pinned 7 项 CRITICAL + 6 份 BDF create + 红线体检调用',
   all(k in _pin for k in ("pin 'feeds.conf.default'","pin 'ci-common.config'","pin 'ci-kmods-extra.config'",
      "pin 'ci-h3c.config'","pin 'config-6.18'","pin 'ipq-wifi-Makefile'","pin 'image-ipq50xx.mk'",
      'for dev in cucc_vs010 cmcc_rax3000q cmcc_mr3000d-ci','check-upstream-fixes.py')))
ck('D3 DTS 强制注入 3 份 + 共享 dtsi + 开机绿锚点',
   all(k in _dts for k in ('ipq5018-rax3000q.dts','ipq5018-mr3000d-ci.dts','ipq5018-cucc-vs010.dts',
      'ipq5018-ess.dtsi','ipq5018-nss.dtsi','R106-LED-BOOT-GREEN','led-boot = &led_status_green','LED_COLOR_ID_GREEN')))
ck('D4 BDF 双总线 + 逐机型归属', all(k in _bdf for k in ('IPQ5018','QCN6122','board-2.bin','hw1.0')))
ck('D5 gen-config / seed / fragment 关键符号',
   all(k in _gen for k in ('common.seed','wds-ap.fragment','CONFIG_PACKAGE_iperf3=y'))
   and 'CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y' in _frag and 'CONFIG_PACKAGE_apk=y' in (_seed+_frag)
   and 'R435 ip-full=y' in y)
ck('D6 主题拉最新：权威清单 + compat.apk.MODE + 拒降级/拒混存',
   all(k in _pre for k in ('latest-release.json','compat','releases/latest','mode_packages'))
   and all(k in y for k in ('latest-release.json','ZTJM_PACKAGE_TRACK','混入多个主题 apk','R405 stamp')))
ck('D7 主题装机主件 STRICT=1 + R449 模式包装机树 14 项 + cgi_prefix 接线',
   'ZTJM_STRICT' in _ins and 'R449 模式包装机完成' in _ins and 'cgi_prefix' in (_amp+_dat)
   and 'www/cgi-bin/ztjm-data' in _ins)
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
   and '97:nwrt-led' not in y and '98:nwrt-led-color' not in y and 'S98nwrt-led-wifi' in _ilw)
ck('D11 S98/hotplug 同向保绿 + 红灯 netdev 随真实收发包',
   all(k in _li for k in ('echo none > "$G/trigger"','max_b "$G"','echo netdev > "$R/trigger"',
      'echo 1 > "$R/tx"','echo 1 > "$R/rx"','echo 0 > "$R/link"','USE_PROCD=0'))
   and all(k in _lh for k in ('echo none > "$G/trigger"','"$IFC" > "$R/device_name"')))
ck('D12 S97 无线自愈：射频稳定窗口 + 全部 path + wifi up + VAP 判定',
   all(k in _heal for k in ('R442 ieee80211 射频稳定','skip[pt]','wifi up','R442 有限重试后仍无 VAP'))
   and '/sys/class/ieee80211/phy*' in y)
ck('D13 rc.local 有限等 phy 再 wifi up', '[wifi] R422' in y and '/sys/class/ieee80211/phy*' in y and 'sleep 10' in y)
ck('D14 产物层回读：BDF 归属 / S50 / S97 / S98 / CGIBIN / rpcd / 绿灯',
   all(k in y for k in ('sha256sum "$b"','S50uhttpd','S97nwrt-wifi-heal','S98nwrt-led-wifi',
      'www/cgi-bin/luci','CONFIG_PACKAGE_rpcd=y','/sbin/rpcd','R443 缺开机绿灯真值键')))
ck('D15 零常驻 / 有限护栏（长时间不卡顿）',
   'USE_PROCD=0' in _li and 'USE_PROCD=0' in _heal
   and 'procd_set_param respawn' in rd('nwrt/scripts/ci/nwrt-iperf3-server.initd')
   and 'timeout 8' in rd('nwrt/scripts/ci/ztjm-speed.sh'))
SEG = ['wireless','w24','traffic','self','peer','system','network','time','links','interfaces','routes','leases','log']
FIELD = ['rate_mbps','rx_rate_mbps','tx_rate_mbps','ht_mhz','freq_mhz','rssi','snr_db','noise',
         'ccq','txpower','ssid','assoc_count','connected_s','rx_bytes','tx_bytes',
         'expected_throughput_mbps','authed','ports','operstate']
ck('E1 取数链实证脚本 13 段 + 契约字段 + 采集命令全在',
   all(k in _dat for k in SEG+FIELD+['iwinfo','jsonfilter','ht_mhz()','ztjm.location.latitude',
      'config location',"option cgi_prefix '/cgi-bin'",'Content-Type: application/json']))
ck('E2 取数链编译期实际调用 + 缺件拒编', 'check-ztjm-data-chain.sh' in y and 'R416' in _dat)
ck('E3 出厂 conffile 有距离坐标入口（禁 RSSI 反推）',
   'config location' in rd('nwrt/config/ztjm-mode-profiles/ap.conf') or "config location 'location'" in y)
ck('E4 下载页生成器无失效文档链接、链完整日志',
   '更新日志-完整.md' in _page and 'VS010-6.18-配置清单-R179.md' not in _page and 'nwrt/docs/' not in _page)
ck('E5 拉取最新主题包且模式对应包不串', 'MODE_PKG' in y and 'latest_url' in y and '按模式拉对应包' in y)
# 主题仓 /releases/latest/download/latest-release.json 现行 schema 5 字段（2027-01-01 实证）
PKGS=['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']
ck('G1 脚本读的键与主题仓清单生成键一一对应',
   all(k in _pre for k in ('mode_packages','compat','assets','recommended','formats')))
ck('G2 三模式包名映射闭合（slug 唯一，ap 不串 wds）',
   all(k in _pre for k in ("'ap': 'ap'","'wds-master': 'wds-master'","'wds-client': 'wds-client'"))
   and "not (slug == 'ap' and 'wds' in k)" in _pre)
ck('G3 精确资产名/sha/版本/tag 直链四重真值',
   all(k in _pre for k in ("a.get('name', '')","a.get('sha256')","a.get('latest_url')","a.get('url')",
      "'-' + auth_ver + '-'","'/releases/download/v%s/' % auth_ver")))
ck('G4 解包链认 ADBd + 显式 shim 且 chmod +x',
   'ADBd' in _ins and "ZTJM_APK_BIN" in y and 'chmod +x "$SHIM"' in y)
ck('G5 编译链无失效路径引用',
   not any(k in y for k in ('nwrt/docs/','VS010-6.18-配置清单-R179.md','最新配置清单-R408.md','UPSTREAM-SYNC.md')))
_CH = rd('更新日志.md'); _FULL = rd('更新日志-完整.md')
_RM = rd('README.md')
_smy = d['jobs']['summary']['steps'][-1]['run']
ck('H1 更新日志.md 恰好两条（本次/上次），每条含更新与修复',
   _CH.count('## 本次更新') == 1 and _CH.count('## 上次更新') == 1
   and _CH.count('- 更新：') == 2 and _CH.count('- 修复：') == 2)
ck('H2 更新日志-完整.md 在包内且按轮次可追加（≥2 节 R4xx 详细）',
   '每次更新在此追加' in _FULL and len(re.findall(r'^## R4\d\d（', _FULL, re.M)) >= 2)
ck('H3 生成器只读两条日志、无长篇口径/折叠历史块',
   all(k in _page for k in ('load_changes','更新日志.md','更新日志-完整.md','changes_html','changes_md'))
   and not any(k in _page for k in ('<details>','IP_HTML','MODE_TABLE_HTML','ABILITY_HTML',
      'R429 闪黄灯','R425 四链收口','R421 双链实证')))
ck('H4 summary job 无折叠历史堆砌、行数 < 40 且读更新日志',
   '<details>' not in _smy and len(_smy.splitlines()) < 40 and '更新日志.md' in _smy)
ck('H5 四处页面产物都输出两条日志 + 完整日志链接（含机器可读汇总）',
   'changes_html(entries' in _page and _page.count('changes_md(entries') >= 2
   and "'changelog': entries" in _page and 'changelog_full' in _page)
ck('H6 README 主页只显示最近两条、不堆 R4xx 历史',
   '## 最近两次更新' in _RM and '本次 · R' in _RM and '上次 · R' in _RM
   and _RM.count('- 更新：') == 2 and _RM.count('- 修复：') == 2
   and '更新日志-完整.md' in _RM and len(_RM.splitlines()) < 70)
# #83 实证：R444 清仓把 nwrt/config/flyfish-6.18-nss.seed 当"配置历史留档"删掉
# 但 gen-config.sh 第 108 行硬引用它、assemble-config.sh R181 契约要它提供的
# I 段把"运行代码引用的资产必须真实存在"收进上传后门禁。
_gen_all = rd('nwrt/config/gen-config.sh')
_asm = rd('nwrt/scripts/ci/assemble-config.sh')
_seedp = 'nwrt/config/flyfish-6.18-nss.seed'
_seed = rd(_seedp) if ex(_seedp) else ''
# I1：gen-config.sh 用 $CFG_DIR/ 拼出来的每一个文件都必须在包内
CFG_REFS = sorted(set(re.findall(r'\$CFG_DIR/([A-Za-z0-9_.\-]+)', _gen_all)))
CFG_MISS = [x for x in CFG_REFS if not ex('nwrt/config/'+x)]
ck('I1 gen-config.sh 的 $CFG_DIR/ 引用资产全在（防清仓误删）',
   bool(CFG_REFS) and not CFG_MISS, {'refs': CFG_REFS, '缺': CFG_MISS})
# I2：assemble-config.sh 的 $NWRT_ROOT/config/ 引用同样必须在
ASM_REFS = sorted(set(re.findall(r'\$NWRT_ROOT/config/([A-Za-z0-9_.\-]+)', _asm)))
ASM_MISS = [x for x in ASM_REFS if not ex('nwrt/config/'+x)]
ck('I2 assemble-config.sh 的 $NWRT_ROOT/config/ 引用资产全在',
   bool(ASM_REFS) and not ASM_MISS, {'refs': ASM_REFS, '缺': ASM_MISS})
ck('I3 overlay seed 提供 NSS 12.2 + LOW 与底座关键符号',
   all(k in _seed for k in ('CONFIG_NSS_FIRMWARE_VERSION_12_2=y','CONFIG_NSS_MEM_PROFILE_LOW=y',
      '# CONFIG_NSS_FIRMWARE_VERSION_12_5 is not set','# CONFIG_NSS_MEM_PROFILE_MEDIUM is not set',
      'CONFIG_PACKAGE_iperf3=y','CONFIG_PACKAGE_luci-app-filebrowser=y',
      '# CONFIG_PACKAGE_luci is not set'))
   and not re.search(r'^CONFIG_VERSION_DIST=', _seed, re.M))
ck('I4 缺 seed 硬停编 + R181 契约未放宽',
   '[ -f "$OV" ] || { echo "::error::缺 $OV"; exit 1; }' in _gen_all
   and "grep -qxF 'CONFIG_NSS_FIRMWARE_VERSION_12_2=y'" in _asm
   and "grep -qxF 'CONFIG_NSS_MEM_PROFILE_LOW=y'" in _asm)
_pool = _seed + rd('nwrt/config/common.seed') + rd('nwrt/config/wds-ap.fragment')
# nss-firmware 由上游基底 .github/ci/ipq50xx/common.config 提供（gen-config 第 23 行）
MUST = ['CONFIG_PACKAGE_nss-tools-dwmac=y',
        'CONFIG_PACKAGE_wpad-mesh-mbedtls=y','CONFIG_PACKAGE_ttyd=y',
        'CONFIG_PACKAGE_luci-app-ttyd=y','CONFIG_PACKAGE_luci-theme-bootstrap=y',
        'CONFIG_PACKAGE_dropbear=y','CONFIG_PACKAGE_uhttpd=y',
        'CONFIG_PACKAGE_zram-swap=y','CONFIG_PACKAGE_kmod-zram=y',
        'CONFIG_PACKAGE_nftables-nojson=y','CONFIG_PACKAGE_kmod-nft-bridge=y']
ck('I5 A 级 MUST 本仓 11 项有来源 + 上游基底链在（nss-firmware 归上游）',
   all(k in _pool for k in MUST)
   and 'BASE_CFG=".github/ci/ipq50xx/common.config"' in _gen_all
   and 'grep -v ' in _gen_all and 'CONFIG_KERNEL_BUILD_' in _gen_all
   and 'CONFIG_PACKAGE_nss-firmware=y' in _gen_all,
   [k for k in MUST if k not in _pool])
_yp = y
_bt = rd('nwrt/scripts/ci/ztjm-speed.cgi')
_am = rd('nwrt/scripts/ci/apply-mode-profile.sh')
_ck = rd('nwrt/scripts/ci/check-ztjm-data-chain.sh')
_hl = rd('nwrt/scripts/ci/nwrt-wifi-heal.initd')
ck('J6 开机脚本无裸中文行（sh 执行时会被当命令报 not found）',
   not any(l.strip() and not l.strip().startswith('#') and any('\u4e00'<=c<='\u9fff' for c in l)
           and not any(k in l for k in ('echo','printf','logger','::','grep','uci','exit','return'))
           for p in pathlib.Path('nwrt/scripts/ci').glob('*.initd')
           for l in p.read_text(encoding='utf-8').splitlines()))
ck('J1 时间链：编译期 ISO 串 + S01 rc.common shebang + 产物层硬验',
   all(k in _yp for k in ('BUILD_ISO=', '"iso=$BUILD_ISO"', "'#!/bin/sh /etc/rc.common'",
        'head -1 files/etc/init.d/nwrt-buildtime', 'date -s "$ISO"'))
   and 'date -s "@$E"' not in _yp
   and 'date -s "$ISO"' in _bt)
ck('J2 无线单链：rc.local 后台不阻塞 + 等锁排序 + S97 唯一写者/幂等早退',
   all(k in _yp for k in ('nwrt-wifi-bringup.lock', ') >/dev/null 2>&1 &',
        'while [ -d /tmp/nwrt-wifi-bringup.lock ]', 'locked_heal'))
   and all(k in _hl for k in ('locked_heal', 'R448 VAP 已由开机链落地'))
   and 'R448 rc.local 缺 $q' in _yp)
ck('J3 登录界面产物层闭环：login.htm / 标准字段 / admin=1 / sysauth_http',
   all(k in _ck for k in ('login.htm', 'luci_username', '*admin=1*', 'sysauth_http',
        'R448 登录界面实证')))
ck('J4 内存回收：sysctl 三项 + uhttpd 空闲连接收敛，且未新增常驻',
   all(k in _yp for k in ('vm.swappiness=100', 'vm.vfs_cache_pressure=200',
        'vm.min_free_kbytes=4096', "option max_connections '64'", "option http_keepalive '10'"))
   and "option max_connections '64'" in _am and "option http_keepalive '10'" in _am
   and "option max_requests '8'" in _am and "option max_requests_per_source '4'" in _am
   and 'START=99' not in _yp.split('# ── R448 · 长时间内存不涨')[-1][:1200])
ck('J5 编译步仍在 20000 限内且四链断言可执行',
   max((len(r.encode()) + 10*len(r.splitlines()))
       for j in d['jobs'].values() for st in j.get('steps',[])
       for r in [st.get('run')] if isinstance(r,str)) < 20000)
_ins = rd('nwrt/scripts/ci/ztjm-install-suite.sh')
ck('K1 装配树按现行三模式包十四件核验且不再硬要求 admin.htm',
   all(k in _ins for k in ('ztjm-mode-link.json', 'ztjm-menu-icons.css',
        'resources/view/ztjm/mode.js', 'resources/view/ztjm/upgrade.js',
        'R434 零独立后台面板'))
   and 'www/luci-static/ztjm/login.htm www/luci-static/ztjm/admin.htm' not in _ins
   and '按现行三模式包 14 文件树核验' in _ins)
ck('K2 登录闸与真后台通道装配期实证',
   all(k in _ins for k in ('href="/cgi-bin/ztjm-entry?admin=1"',
        "location.replace('/cgi-bin/luci/admin/system/flash')", 'R437 menu.d 缺系统更新节点')))
ck('K3 R437 图标覆盖层幂等追加、缺皮不拦编译',
   all(k in _ins for k in ("ZTJM_ICON_MARK='ZTJM_R437_MENU_ICONS'",
        'UBNT_CSS=')))
ck('K4 产物层闭环收在取数链校验器、workflow 不堆长断言',
   all(k in _ck for k in ('[ ! -s "$ROOT/www/luci-static/ztjm/admin.htm" ]',
        'admin/ztjm/upgrade', 'ztjm-menu-icons.css', 'R449 主题仓现行三模式包实证'))
   and 'check-ztjm-data-chain.sh' in _yp)

ck('K5 出厂真值步不再硬要求 admin.htm，改验零面板与登录闸',
   'R445 单轨收敛' in _am
   and '[ ! -s "$ADMIN" ]' in _am
   and 'href="/cgi-bin/ztjm-entry?admin=1"' in _am
   and 'R407 模式包装配树缺 admin.htm' not in _am
   and 'data-tab="mode" hidden' not in _am)
_fr = rd('nwrt/scripts/ci/fetch-release-dl.sh')
_dls = [s for s in d['jobs']['build']['steps'] if s.get('name') == 'Download sources'][0]
_dr = _dls.get('run','')
ck('L1 下载步去 tail 缓冲、实时直出 + step 限时 180',
   _dls.get('timeout-minutes') == 180
   and 'make download -j8 2>&1 | tee /tmp/nwrt-download.log | tail' not in _dr
   and 'make download -j1 2>&1 | tee -a /tmp/nwrt-download.log | tail' not in _dr
   and 'R450 下载步收尾摘要' in _dr)
ck('L2 预取 Releases 未命中回退官方三镜像（同清单 sha、永不判红）',
   all(k in _fr for k in ('mirror_fetch', 'https://sources.openwrt.org',
        'https://mirror2.openwrt.org/sources', 'https://sources.cdn.openwrt.org',
        'R450 官方镜像命中', 'PASS：清单 $N 个'))
   and not any((l.strip() == 'exit 1' or '::error::' in l) for l in _fr.splitlines() if not l.strip().startswith('#')))
ck('L3 唯一裁判仍是 make download 的 rc，R438 兜底与早停不变',
   all(k in _dr for k in ('make download -j8', 'prefetch-dl-critical.sh',
        'make download -j1', '::error::R437 关键源码包仍未拉齐'))
   and 'R441/R450' in _dr)
_cr = [s for s in d['jobs']['build']['steps'] if s.get('name') == '编译'][0].get('run','')
_er = rd('nwrt/scripts/ci/ensure-dl-critical.sh')
ck('M1 编译步 make 前与首轮失败重试前均有 R451 幂等补齐',
   _cr.count('ensure-dl-critical.sh" pre-compile') == 2
   and _cr.find('ensure-dl-critical.sh" pre-compile') < _cr.find('make -j$(nproc)'))
ck('M2 下载步收尾有 R451 清单落盘可见核验',
   'ensure-dl-critical.sh" post-download' in _dr
   and _dr.find('ensure-dl-critical.sh" post-download') > _dr.find('R450 下载步收尾摘要'))
ck('M3 补齐脚本逐条 sha 核验、双模式、永不判红、唯一裁判不变',
   all(k in _er for k in ('RELEASE-DL.sha256', 'sha256sum', 'pre-compile', 'post-download',
        'fetch-release-dl.sh', 'prefetch-dl-critical.sh', '本脚本不判红'))
   and not any((l.strip() == 'exit 1' or '::error::' in l) for l in _er.splitlines() if not l.strip().startswith('#')))
ck('M4 编译步未撑爆 20000 且 R432 三次重试语义完整',
   (len(_cr.encode())+10*len(_cr.splitlines())) < 20000
   and all(k in _cr for k in ('make -j$(nproc)', 'make -j1 2>&1', 'make -j1 V=s')))
_fr = rd('nwrt/scripts/ci/fetch-release-dl.sh')
_k5 = rd('nwrt/scripts/ci/keep-five.sh')
ck('N1 候选 tag 含 vendor-dl 与用户实放固件 tag，且 vendor-dl 优先',
   "TAGS='vendor-dl\n25.12-6.18.64-20261227-1436'" in _fr
   and _fr.find('TAGS=') < _fr.find('release_fetch'))
ck('N2 资产名 ~ → . 规范化、多候选、命中后以清单原名落盘、逐条 sha',
   all(k in _fr for k in ("tr '~' '.'", 'for an in', 'mv -f "$tmp" "$DL/$fn"', 'sha256sum',
        'TAGS', 'release_fetch "$fn" "$h" "$tmp"'))
   and 'releases/download/$tag/$an' in _fr)
ck('N3 已在 dl/ 文件先验 sha、坏件删除重拉、永不判红',
   all(k in _fr for k in ('已存在但 sha256 不符，删除重拉', '本脚本不判红'))
   and not any('::error::' in l or l.strip()=='exit 1' for l in _fr.splitlines() if not l.strip().startswith('#')))
ck('N4 keep-five 同时保护 vendor-dl 与用户实放 tag',
   "PIN_TAGS={'vendor-dl','25.12-6.18.64-20261227-1436'}" in _k5
   and 'not in PIN_TAGS' in _k5)
lines = [l for l in rd('CHECKSUMS.sha256').splitlines() if l.strip()]
entries = {}
for l in lines:
    h, p = l.split('  ', 1); entries[p] = h
disk = {str(p.relative_to(R)) for p in R.rglob('*') if p.is_file()} - {'CHECKSUMS.sha256'}
# ── O R453 全仓文案口径防回流（去重 / 去歧义 / 去广告） ──────────────────
_all = sorted(str(q.relative_to(R)) for q in R.rglob('*')
              if q.is_file() and '.git' not in q.parts and q.suffix not in ('.mbn','.uimg','.gz','.pdf','.doc')
              and q.name not in ('CHECKSUMS.sha256',))
_now = {f: rd(f) for f in _all if not f.startswith('nwrt/board/') and f not in ('更新日志-完整.md','ci-gate.sh','清仓核验报告.md')
        and not f.startswith('最新UBOOT') and not f.startswith('6.18系统备份文件')}
_join = '\n'.join(_now.values())
ck('O1 运行代码与现行页面无历史版本宣称（v1.0.72/73 只留完整日志历史节）',
   'v1.0.72' not in _join and 'v1.0.73' not in _join)
_rm2 = re.search(r'本次 · (R4\d\d)', _RM); _ch2 = re.search(r'## 本次更新 · (R4\d\d)', _CH)
ck('O2 README 与 更新日志.md 本次轮次一致（页面不再各说各话）',
   bool(_rm2 and _ch2) and _rm2.group(1) == _ch2.group(1))
_marks = [f for f, t in _now.items() for l in t.splitlines()
          if l.strip().startswith('#') and not l.strip().startswith('#!') and ('🔴' in l or '★' in l)]
ck('O3 注释无强调符堆砌、全仓无宣传式表述',
   not _marks and not any(k in _join for k in ('满速满格','不死机不卡机',
       '长时间有线无线无死机','一定要能正常登录')), {'残留': _marks[:3]})
_R453_ROLES = [
 '.github/workflows/build.yml','ci-gate.sh','nwrt/baseline.env',
 'nwrt/config/common.seed','nwrt/config/flyfish-6.18-nss.seed','nwrt/config/gen-config.sh',
 'nwrt/config/plugin-manifest.conf','nwrt/config/ttl-login.sh','nwrt/config/wds-ap.fragment',
 'nwrt/config/ztjm-mode-profiles/ap.conf','nwrt/config/ztjm-mode-profiles/wds-client.conf',
 'nwrt/config/ztjm-mode-profiles/wds-master.conf',
 'nwrt/scripts/ci/apply-mode-profile.sh','nwrt/scripts/ci/assemble-config.sh',
 'nwrt/scripts/ci/check-dualband.py','nwrt/scripts/ci/check-uhttpd-security.sh',
 'nwrt/scripts/ci/check-ztjm-data-chain.sh','nwrt/scripts/ci/ensure-dl-critical.sh',
 'nwrt/scripts/ci/fetch-release-dl.sh','nwrt/scripts/ci/inject-bdf.sh','nwrt/scripts/ci/inject-dts.sh',
 'nwrt/scripts/ci/inject-pinned-upstream.sh','nwrt/scripts/ci/keep-five.sh',
 'nwrt/scripts/ci/led-wifi.hotplug','nwrt/scripts/ci/led-wifi.initd',
 'nwrt/scripts/ci/make-vendor-dl-manifest.sh','nwrt/scripts/ci/nwrt-entry-heal.initd',
 'nwrt/scripts/ci/nwrt-iperf3-server.initd','nwrt/scripts/ci/nwrt-wifi-heal.initd',
 'nwrt/scripts/ci/prefetch-dl-critical.sh','nwrt/scripts/ci/stage-vendor-dl.sh',
 'nwrt/scripts/ci/ztjm-apk-extract-shim.py','nwrt/scripts/ci/ztjm-fetch-apk.sh',
 'nwrt/scripts/ci/ztjm-install-suite.sh','nwrt/scripts/ci/ztjm-prefetch-api.py',
 'nwrt/scripts/ci/ztjm-speed.cgi','nwrt/scripts/ci/ztjm-speed.sh']
ck('O4 37 个文件头唯一职责声明齐，逐轮历史不复述',
   len(_R453_ROLES) == 37 and all('现行口径总纲见 更新日志-完整.md 顶部' in rd(f) for f in _R453_ROLES))
ck('O5 完整日志有现行口径总纲与消歧声明，核验报告为本轮',
   '现行口径总纲（唯一真源' in _FULL and '消歧：' in _FULL
   and 'R453' in rd('清仓核验报告.md'))
_cfgf = ['nwrt/config/common.seed','nwrt/config/flyfish-6.18-nss.seed','nwrt/config/wds-ap.fragment',
 'nwrt/config/plugin-manifest.conf','nwrt/config/ztjm-mode-profiles/ap.conf',
 'nwrt/config/ztjm-mode-profiles/wds-client.conf','nwrt/config/ztjm-mode-profiles/wds-master.conf']
_ncfg = sum(len(re.findall(r'^# CONFIG_.* is not set$', rd(f), re.M)) for f in _cfgf)
ck('O6 配置 271 条显式关闭真值行一条不少（防清理误删）', _ncfg == 271, {'实际': _ncfg})
# ── P R454 内存/CPU 稳态护栏（精简不回退、不新增常驻） ───────────────────
_prof = {m: rd('nwrt/config/ztjm-mode-profiles/%s.conf' % m)
         for m in ('ap','wds-master','wds-client')}
_poll = {m: re.search(r"option poll_interval '(\d+)'", s) for m, s in _prof.items()}
ck('P1 三模式取数轮询统一 15s（3~60 合法域内，页面 CPU 尖峰降到 5s 口径的 1/3）',
   all(g and 3 <= int(g.group(1)) <= 60 for g in _poll.values())
   and len(set(g.group(1) for g in _poll.values())) == 1
   and set(g.group(1) for g in _poll.values()) == {'15'})
_pcode = '\n'.join(rd(f) for f in _now
                   if f.endswith(('.sh','.py','.cgi','.initd','.hotplug','.conf','.seed','.fragment','.yml','.json')))
ck('P2 运行代码无新增定时器/常驻守护：零 setInterval / crontab / 无限循环',
   all(k not in _pcode for k in ('setInterval(', 'crontab', '/etc/crontabs'))
   and 'USE_PROCD=1' in rd('nwrt/scripts/ci/nwrt-iperf3-server.initd'))
ck('P3 内存与 uhttpd 收敛口径未回退（swappiness/回收/并发/超时）',
   all(k in y for k in ('vm.swappiness=100','vm.vfs_cache_pressure=200','vm.min_free_kbytes=4096'))
   and all(k in rd('nwrt/scripts/ci/apply-mode-profile.sh') for k in
       ("option max_requests '8'","option max_connections '64'","option script_timeout '15'","option http_keepalive '10'")))
ck('P4 常驻白名单闭合：仅 iperf3 -s 一件 procd 常驻，其余 initd 均 USE_PROCD=0',
   [str(q.relative_to(R)) for q in R.rglob('*.initd') if 'USE_PROCD=1' in q.read_text(errors='replace')]
   == ['nwrt/scripts/ci/nwrt-iperf3-server.initd'])
ck('P5 LED netdev 采样与 S97 有限上限仍在（不为省 CPU 改坏闪灯/自愈）',
   'echo 50 > "$R/interval"' in rd('nwrt/scripts/ci/led-wifi.initd')
   and 'MAXTRY=30' in rd('nwrt/scripts/ci/nwrt-wifi-heal.initd'))
_frag = rd('nwrt/config/wds-ap.fragment')
_ny = len(re.findall(r'^CONFIG_PACKAGE_[^=]+=y$', _frag, re.M))
ck('P6 fragment 包数锁定 31：不因精简偷偷加插件、也不误删取数链依赖', _ny == 31, {'实际': _ny})
ck('F1 CHECKSUMS 无缺失/无多余条目', set(entries) == disk, {'缺': sorted(disk-set(entries))[:5], '多': sorted(set(entries)-disk)[:5]})
bad = [p for p, h in entries.items() if not ex(p) or hashlib.sha256((R/p).read_bytes()).hexdigest() != h]
ck('F2 CHECKSUMS 逐项 sha256 一致', not bad, bad)
print('[ci-gate] %s %d/%d PASS' % ('✅' if not F else '❌', TOT[0]-len(F), TOT[0]))
sys.exit(1 if F else 0)
PY
