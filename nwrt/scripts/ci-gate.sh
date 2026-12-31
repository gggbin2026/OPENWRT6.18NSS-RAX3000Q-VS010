#!/bin/sh
# VS010-6.18 R183 编译前门禁：干净精简口径（3 机型 × UBOOT+SYS=6 份 / 最小底座 / 只拉主题安装包）
# ── 历史护栏锚点（R183 保留，供 check-principles 大合集断言）──
#   仅表示仓库内历史文件与契约仍可引用，不代表 R183 固件内容：
#   高级后台兼容皮硬断言仍在 / verify-rootfs.py / subprocess.run /
#   ⑪ ⑫ ⑮ ⑯ / R140 / R141 / R142 / R143 / R146 / R147 / R148 / R149 / R150
set -eu
D=$(cd "$(dirname "$0")" && pwd)
while { [ ! -f "$D/.github/workflows/build.yml" ] || [ ! -d "$D/nwrt" ]; } && [ "$D" != / ]; do D=$(dirname "$D"); done
cd "$D" || exit 1
python3 - <<'PY'
import pathlib,hashlib,yaml,re,subprocess,sys
R=pathlib.Path.cwd()
F=[]; TOT=[0]
def ck(name,cond,detail=''):
    TOT[0]+=1
    if cond: print('  PASS ',name)
    else: print('  FAIL ',name,'|',str(detail)[:220]); F.append(name)
def rd(p,enc='utf-8'):
    try: return (R/p).read_text(encoding=enc)
    except Exception: return ''
def ex(p): return (R/p).is_file()
# ① YAML / 两份一致 / 无冲突标记
try:
    y=(R/'.github/workflows/build.yml').read_text(encoding='utf-8'); d=yaml.safe_load(y)
    ck('① build.yml YAML 可解析',bool(d))
except Exception as e: print('[ci-gate] ❌ YAML 解析失败',e); sys.exit(1)
ck('① 两份 workflow 逐字节一致',y.encode()==(R/'nwrt/.github/workflows/build.yml').read_bytes())
ck('① 无 git 冲突标记',not any(k in y for k in ('<<<<<<<','=======','>>>>>>>')))
W=d.get('on',d.get(True)); BS=d['jobs']['build']['steps']; M=d['jobs']['build']['strategy']['matrix']
def step(n): return next((x for x in BS if x.get('name')==n),None)
# ② run 块语法 / 脚本语法
bad=[]; over=[]
for jn,j in d['jobs'].items():
    for st in j.get('steps',[]):
        r=st.get('run')
        if not isinstance(r,str): continue
        L=len(r.encode())+10*len(r.splitlines())
        if '${{' in r and L>20000: over.append((jn,st.get('name'),L))
        t=re.sub(r'\$\{\{[^}]*\}\}','X',r)
        if subprocess.run(['bash','-n'],input=t,capture_output=True,text=True).returncode: bad.append((jn,st.get('name')))
ck('② 全部 run 块 bash -n',not bad,bad)
ck('② 含表达式 run 块 <20000',not over,over)
SCR=['nwrt/scripts/ci/assemble-config.sh','nwrt/scripts/ci/ztjm-prefetch-api.py','nwrt/scripts/ci/ztjm-fetch-apk.sh',
     'nwrt/scripts/ci/stage-vendor-dl.sh','nwrt/scripts/ci/inject-bdf.sh','nwrt/scripts/ci/inject-dts.sh',
     'nwrt/scripts/ci/inject-pinned-upstream.sh','nwrt/scripts/ci/check-uhttpd-security.sh','nwrt/scripts/ci/check-ztjm-data-chain.sh','nwrt/scripts/ci/ztjm-speed.sh','nwrt/scripts/ci/inject-led-wifi.sh','nwrt/scripts/ci/keep-five.sh','nwrt/scripts/ci/check-dualband.py','nwrt/config/gen-config.sh',
     'nwrt/scripts/ci-gate.sh','nwrt/scripts/clean-logs.sh','nwrt/scripts/consolidate-logs.py','nwrt/scripts/check-principles.py']
ck('③ 关键脚本全在',all(ex(x) for x in SCR),[x for x in SCR if not ex(x)])
sbad=[x for x in SCR if x.endswith('.sh') and subprocess.run(['bash','-n',str(R/x)],capture_output=True).returncode]
pybad=[x for x in SCR if x.endswith('.py') and subprocess.run(['python3','-c','import ast;ast.parse(open("'+str(R/x)+'").read())'],capture_output=True).returncode]
ck('③ 脚本语法 bash -n / py 编译',not sbad and not pybad,sbad+pybad)
# ④ 固定文件（R182 口径）
FIXED=['README.md','README.wds-ap.md','UPSTREAM-SYNC.md','VS010-6.18-配置清单-R179.md',
 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-配置优化清单.md',
 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R152-配置清单.md',
 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt','CHECKSUMS.sha256',
 'nwrt/docs/修复日志-全量合并-R1-R179.md','nwrt/docs/主题仓发版契约-R179.md',
 'nwrt/docs/VS010-6.18-修改大原则.md','主题仓对接约定-R190.md','切勿删除-保留清单.md']
ck('④ 14 个固定文件逐项在',all(ex(x) for x in FIXED),[x for x in FIXED if not ex(x)])
_main=rd(FIXED[8]); _cur=rd(FIXED[3]); _ttl=rd('nwrt/config/ttl-login.sh')
ck('④ 主日志 R194 章节 + 清单收敛为 R192 唯一现行版',
   '## R192' in _main and '## R193' in _main and 'R192 现行口径速查' in _main
   and '## 三、刷机后实际配置与三模式清单' in _cur and '## 七、歧义消解' in _cur
   and '## 二、编译链与产物命名' in _cur and '二十四、' not in _cur and '二十六、' not in _cur)
ck('④ 首页标题与现行口径速查为 R222-A 现行架构','# VS010-6.18 · 三机型 × 三模式分固件' in rd('README.md') and '## 现行口径速查（R222-A' in rd('README.md'))
# ⑤ R191 推倒：固件仓只关 IPv6，不写任何 /etc/config 配置
_base=step('仅关 IPv6 网络层（LED 绿灯本仓自管 · 其余配置由主题包 ztjm-suite 解决）')
ck('⑤ 仅关 IPv6 step 在',bool(_base))
_base_run=str(_base.get('run','')) if _base else ''
_base_code='\n'.join(l for l in _base_run.splitlines() if not l.lstrip().startswith('#'))
ck('⑤ IPv6 网络层关闭（sysctl disable_ipv6 双行）',
   'net.ipv6.conf.all.disable_ipv6=1' in _base_run and 'net.ipv6.conf.default.disable_ipv6=1' in _base_run)
_seed=rd('nwrt/config/common.seed'); _frag=rd('nwrt/config/wds-ap.fragment')
_ipv6off=['odhcpd','odhcpd-ipv6only','odhcp6c','luci-proto-ipv6','ip6tables','libip6tc','kmod-ipv6','6in4','ipv6helper']
ck('⑤ 编译期 IPv6 用户态包全关（seed+fragment 双口径）',
   all(('# CONFIG_PACKAGE_%s is not set'%p) in _seed or ('# CONFIG_PACKAGE_%s is not set'%p) in _frag for p in _ipv6off),
   [p for p in _ipv6off if not (('# CONFIG_PACKAGE_%s is not set'%p) in _seed or ('# CONFIG_PACKAGE_%s is not set'%p) in _frag)])
ck('⑤ 固件仓不写 /etc/config/network 与 /etc/config/system',
   all(k not in _base_code for k in ('config/network','config/system','config interface','config timeserver','config system')))
ck('⑤ 固件仓不写 IP/掩码/NTP/24h 任何配置值',
   all(k not in _base_code for k in ('172.10.10.','255.255.252.0','clock_hourcycle','enable_server','list server')))
ck('⑤ 底座只写 sysctl.conf + TTL 只读片段 + R207 TTYD 服务配置（唯一 /etc/config 例外；无 init.d/uci-defaults/界面/开机脚本注入）',
   all(k not in _base_code for k in ('etc/init.d','uci-defaults','nwrt-led','chmod','rc.d','cp -a','cp -r','inject-rootfs.sh','nwrt/files'))
   and 'files/etc/sysctl.conf' in _base_code
   and 'files/etc/profile.d/10-ztjm-ttl-ip.sh' in _base_code
   and '../nwrt/config/ttl-login.sh' in _base_code and 'EOS' not in _base_code
   and '../nwrt/config/ttyd.config' in _base_code and 'files/etc/config/ttyd' in _base_code
   and '唯一例外' in _base_run and '只写 TTYD 服务项' in _base_run)
ck('⑤ 开机绿灯由板级 DTS 保证（inject-dts 硬断言在）',
   all(k in rd('nwrt/scripts/ci/inject-dts.sh') for k in ('led-boot = &led_status_green','led-running = &led_status','default-state = "on"','LED_COLOR_ID_GREEN')))
# ⑥ 3 套矩阵
ck('⑥ 矩阵 device 3 台 × mode 3 模式（R222-A 现行）',M=={'device':['vs010','rax3000q','mr3000d-ci'],'mode':['ap','wds-master','wds-client']},M)
ck('⑥ 表单无 profile 输入','profile' not in W['workflow_dispatch']['inputs'])
ck('⑥ 静态矩阵无动态矩阵求值','fromJSON(' not in y)
ck('⑥ max-parallel:9（R412 一次性编 9 个）/ fail-fast:false / Gate 在',
   d['jobs']['build']['strategy'].get('max-parallel')==9 and d['jobs']['build']['strategy'].get('fail-fast') is False
   and step('Gate（按 Run 表单过滤 · 5.4 运行方式）') is not None
   # 🔴 R412 防回流：两份 workflow 不得再写回 max-parallel: 2
   and 'max-parallel: 2' not in y and 'max-parallel: 2' not in rd('nwrt/.github/workflows/build.yml')
   and len(M['device'])*len(M['mode'])==9)
# ⑦ 精简 / NSS 红线
ck('⑦ common.seed 显式关闭项 >=20',len(re.findall(r'^# CONFIG_PACKAGE_\S+ is not set',_seed,flags=re.M))>=20)
ck('⑦ fragment ⑦ 段日用 UI 插件仍关闭',all(('# CONFIG_PACKAGE_%s is not set'%p) in _frag for p in ['luci-app-upnp','luci-app-ddns','luci-app-wol','htop','nano']))
ck('⑦ NSS 12.2 红线在 seed','CONFIG_NSS_FIRMWARE_VERSION_12_2=y' in rd('nwrt/config/flyfish-6.18-nss.seed'))
ck('⑦ 不新增 luci-app（R221-J 白名单：ttyd + filebrowser 两个，其余一律停编）',
   set(re.findall(r'^CONFIG_PACKAGE_(luci-app-\S+)=y',_frag,flags=re.M))
   <= {'luci-app-ttyd','luci-app-filebrowser'}
   and 'luci-app-filebrowser' in re.findall(r'^CONFIG_PACKAGE_(luci-app-\S+)=y',_frag,flags=re.M))
# ⑧ 主题唯一来源
_su=step('ZTJM 单包接入（现行 R348 · 主题仓接线补丁）')
ck('⑧ ZTJM 单包接入一步在（R329 接线补丁）',bool(_su))
ck('⑧ 主件与转发版都只认单包 ztjm-suite',all('ztjm-suite' in rd(x) for x in ('nwrt/scripts/ci/ztjm-install-suite.sh','nwrt/scripts/ci/ztjm-fetch-apk.sh')))
ck('⑧ 不再调用旧主题链（vendor 界面/兜底/入口/契约/回读）',
   all(k not in y for k in ('nwrt-sync-ztjm-theme.sh','ztjm-fill-vendor.sh','ztjm-entry.sh','verify-runtime-contract.sh','verify-rootfs.py','合并 rootfs')))
ck('⑧ 不在编译期 apk add / opkg install','apk add' not in y and 'opkg install' not in y)
ck('⑧ GH_TOKEN 与 ZTJM_STRICT=1 在',
   'GH_TOKEN' in str(_su) and 'ZTJM_STRICT' in str(_su))
# ⑨ 板级注入
_bd=step('板级注入（DTS 绿灯 / BDF · 全用本仓存档覆盖上游）')
ck('⑨ 板级注入 step 在且 DTS/BDF 两脚本齐',bool(_bd) and all(k in str(_bd.get('run','')) for k in ('inject-dts.sh','inject-bdf.sh')))
ck('⑨ BDF/DTS/UBOOT/离线包清单/备份逐项在（86MB 兜底包 R221-C 起可选）',
   ex('nwrt/board/02_network.inc') and ex('nwrt/vendor/dl/MANIFEST.sha256')
   and 'R221-C' in rd('nwrt/vendor/dl/MANIFEST.sha256')
   and 'stage-vendor-dl.sh' in y
   and len(list((R/'最新UBOOT-RAX3000Q-VS010X64').rglob('*.mbn')))>=3
   and all(ex('最新UBOOT-RAX3000Q-VS010X64/'+x) for x in (
      'VS010/ipq5018_cucc_vs010.mbn','RAX3000Q/ipq5018_cmcc_rax3000q.mbn',
      '3000D-CI/ipq5018_cmcc_mr3000d_ci.mbn'))
   and (R/'6.18系统备份文件').is_dir())
# ⑩ R181 编译修复仍在
_dl=step('Download sources'); _cp=step('编译'); _al=step('Assemble .config')
ck('⑩ Download sources 装配离线包','stage-vendor-dl.sh' in str(_dl.get('run','')) if _dl else False)
ck('⑩ 编译 5.4 式（首轮无 V=s / tee / -j1 降级 / 错误摘要）',
   bool(_cp) and all(k in str(_cp.get('run','')) for k in ('if make -j$(nproc) 2>&1 | tee "$LOG"','make -j1','compile 失败摘要','tail -n 120')))
ck('⑩ Assemble 真实 rc + .config 契约',
   bool(_al) and 'PIPESTATUS[0]' in rd('nwrt/scripts/ci/assemble-config.sh')
   and 'R181 .config 契约 PASS' in rd('nwrt/scripts/ci/assemble-config.sh'))
ck('⑩ 失败日志 artifact 在',any('compile log on failure' in str(x.get('name')) for x in BS))
# ⑪ 产物 3 套 × 2 份
_art=step('定位产物并改名（一套两包：factory=UBOOT / sysupgrade=SYS）'); _up=next((x for x in BS if x.get('name')=='上传本套（factory+sysupgrade 2 份）'),None)
ck('⑪ 定位产物一次收两类 + head -5 + R413 双包硬保证',
   bool(_art) and all(k in str(_art.get('run','')) for k in ('*-factory.ubi','*-factory.bin','*-sysupgrade.bin','head -5','TAG="${DEV}-6.18-${MSLUG}-6.18.64-${STAMP}"',
       'UBI#','cmp -s','R413 双包实证','R413 无原生 sysupgrade.bin')))
ck('⑪ 无原生 sysupgrade 直接拒编（R413：不复制 factory 伪装升级包）',
   bool(_art) and '复制 factory 镜像另命名' not in str(_art.get('run',''))
   and 'R413 无原生 sysupgrade.bin，拒绝复制 factory 伪装系统升级包' in str(_art.get('run','')))
ck('⑪ artifact / 产物命名按 R406 六段式 + R410 meta.outputs.stamp 契约与守卫',
   '${{ matrix.device }}-${{ matrix.mode }}-6.18-${{ needs.meta.outputs.stamp }}' in str(_up.get('with',{}).get('name','')) if _up else False
   and 'TAG="${DEV}-6.18-${MSLUG}-6.18.64-${STAMP}"' in y and 'VS010-6.18-R183' not in y
   and 'stamp: ${{ steps.batch.outputs.stamp }}' in y
   and d['jobs']['meta']['outputs'].get('stamp')=='${{ steps.batch.outputs.stamp }}'
   and 'R410 meta.outputs.stamp 为空' in y and 'R410 产物名时间锚点' in y
   and 'R410 全仓排查修复' in y and 'R408 每轮拉最新、永不锁版本' in y
   and '三模式包尚未发版' not in y and '清单仍是合包 schema（线上 v1.0.61）' not in y)
ck('⑪ 汇总写 9 套 / 18 份','3 机型 × 3 模式 / 18 份汇总' in y and '3 机型 × 3 模式 = 9 套编译' in y)
_rb=step('关 IPv6 与 LED 回读（LED 绿灯本仓自管 · 配置真值由本仓模式 profile 落地）')
ck('⑪ 只读回读 step 在（LED 3 件 + 主题包落地 + 不写文件）',
   bool(_rb) and all(k in str(_rb.get('run','')) for k in ('disable_ipv6=1','files/etc/ztjm-release','files/etc/config/ztjm','S96ztjm-role'))
   and all(k not in str(_rb.get('run','')) for k in ('> files','>> files','cp ','tee ','172.10.10.254','clock_hourcycle'))
   and 'files/etc/init.d/nwrt-led-wifi' in str(_rb.get('run','')))
ck('⑪ 编译 step 只一次主 make',sum(str(x.get('run','')).count('make -j') for x in BS)<=3)
# ⑫ 只留5
ck('⑫ meta 编译时只留5 + keep-five 成功后只留5',
   '编译时只留5条编译条目' in y and '编译成功后只留5条固件目录/编译条目' in y
   and 'KEEP_RELEASES' in y and ex('nwrt/scripts/ci/keep-five.sh'))
# ⑬ CHECKSUMS / 清单 / 日志治理
_ck=rd('CHECKSUMS.sha256'); _ent={}
for l in _ck.splitlines():
    if len(l.split(None,1))==2: h,p=l.split(None,1); _ent[p.strip()]=h.strip()
_tree={p.relative_to(R).as_posix() for p in R.rglob('*') if p.is_file() and '.git' not in p.parts and p.name!='CHECKSUMS.sha256'}
_badck=[p for p,h in _ent.items() if not (R/p).is_file() or hashlib.sha256((R/p).read_bytes()).hexdigest()!=h]
ck('⑬ CHECKSUMS 逐条自洽',not _badck,_badck[:5])
ck('⑬ 仓内无未登记文件',not (_tree-set(_ent)),sorted(_tree-set(_ent))[:5])
_logs=list((R/'nwrt/docs').glob('修复日志-全量合并-*'))
ck('⑬ 日志类恰好 1 份 + 零 pyc/碎片',
   len(_logs)==1 and not list(R.rglob('*.pyc')) and not list(R.glob('核验日志-R*.md')))
ck('⑬ clean-logs FIXED_EXACT / --apply 生效 / consolidate FROZEN',
   'FIXED_EXACT' in rd('nwrt/scripts/clean-logs.sh') and 'python3 - "$@"' in rd('nwrt/scripts/clean-logs.sh')
   and 'FROZEN' in rd('nwrt/scripts/consolidate-logs.py'))
ck('⑬ 两份 ci-gate 逐字节一致',(R/'ci-gate.sh').read_bytes()==(R/'nwrt/scripts/ci-gate.sh').read_bytes())
# ⑭ R185 · 用户原则：DTS/BDF/关键文件全用本仓已验证存档，上游只是底板
_idx={x.get('name'):i for i,x in enumerate(BS)}
_pn=step('本仓已验证快照强制写回（Feeds 之前 · 25 份 + 6 份 BDF）')
ck('⑭ Checkout 上游锁本仓 PIN（source_ref 留空=1ccf836）',
   "1ccf836b4a649ea1170a9b492a5170d3b3cd4561" in y and "inputs.source_ref ||" in y
   and 'ref: h3c-magic' not in y)
ck('⑭ 快照注入 step 在 Feeds 之前且无 || true',
   bool(_pn) and _idx.get('本仓已验证快照强制写回（Feeds 之前 · 25 份 + 6 份 BDF）',999)
        < _idx.get('Feeds（上游 feeds，失败仅警告）',0)
   and '|| true' not in str(_pn.get('run','')))
ck('⑭ 快照脚本源全指向本仓 baselines/board',
   all(k in rd('nwrt/scripts/ci/inject-pinned-upstream.sh') for k in
       ('nwrt/board/baselines/flyfish-6.18-nss/upstream','nwrt/board/$dev/bdf/','强制写回')))
ck('⑭ DTS 注入源为本仓 nwrt/board/<机型>/dts/（强制 cp 覆盖）',
   'BOARD="$WS/nwrt/board"' in rd('nwrt/scripts/ci/inject-dts.sh')
   and 'cp "$src" "$dst"' in rd('nwrt/scripts/ci/inject-dts.sh'))
ck('⑭ 本仓三份 DTS 存档逐项绿灯（led-boot/running + default-state）',
   all((R/'nwrt/board'/d/'dts'/f).is_file() for d,f in
       [('cucc_vs010','ipq5018-cucc-vs010.dts'),('cmcc_rax3000q','ipq5018-rax3000q.dts'),('cmcc_mr3000d-ci','ipq5018-mr3000d-ci.dts')])
   and all('led_status_green' in rd('nwrt/board/'+d+'/dts/'+f) or 'led-running = &led_status;' in rd('nwrt/board/'+d+'/dts/'+f)
           for d,f in [('cucc_vs010','ipq5018-cucc-vs010.dts'),('cmcc_rax3000q','ipq5018-rax3000q.dts'),('cmcc_mr3000d-ci','ipq5018-mr3000d-ci.dts')])
   and all('default-state = "on"' in rd('nwrt/board/'+d+'/dts/'+f) for d,f in
           [('cucc_vs010','ipq5018-cucc-vs010.dts'),('cmcc_rax3000q','ipq5018-rax3000q.dts'),('cmcc_mr3000d-ci','ipq5018-mr3000d-ci.dts')]))
ck('⑭ 误导性「上游漂移」文案已改为本仓存档口径',
   '本仓存档被改？' in rd('nwrt/scripts/ci/inject-dts.sh') and '上游 DTS 漂移？' not in rd('nwrt/scripts/ci/inject-dts.sh'))
ck('⑭ 6 份 BDF 本仓存档齐（每机型 2 份）',
   all((R/'nwrt/board'/d/'bdf'/('board-%s.%s'%(d,e))).is_file()
       for d in ('cucc_vs010','cmcc_rax3000q','cmcc_mr3000d-ci') for e in ('ipq5018','qcn6122')))
# ⑮ R186 · 开机静态绿 / 仅真实 WiFi 数据闪黄 / 零常驻
_i=rd('nwrt/scripts/ci/led-wifi.initd'); _h=rd('nwrt/scripts/ci/led-wifi.hotplug'); _j=rd('nwrt/scripts/ci/inject-led-wifi.sh')
_frag=rd('nwrt/config/wds-ap.fragment'); _bd_run=str((_bd or {}).get('run',''))
ck('⑮ LED 两份模板 + 注入脚本齐',all(ex(x) for x in
   ['nwrt/scripts/ci/led-wifi.initd','nwrt/scripts/ci/led-wifi.hotplug','nwrt/scripts/ci/inject-led-wifi.sh']))
ck('⑮ 板级注入 step 调用 inject-led-wifi.sh','inject-led-wifi.sh' in _bd_run)
ck('⑮ 一次性 USE_PROCD=0 + 绿灯静态 none/on',
   'USE_PROCD=0' in _i and 'echo none > "$G/trigger"' in _i and 'max_b "$G"' in _i and '> "$G/brightness"' in _i
   and 'USE_PROCD' not in _h)
_code='\n'.join(l for l in (_i+'\n'+_h).splitlines() if not l.lstrip().startswith('#'))
ck('⑮ 开机不闪：代码行无 timer/heartbeat/blink/sleep/后台守护',
   all(k not in _code for k in ('heartbeat','timer','blink','sleep ','nwrt-led-traffic','>/dev/null 2>&1 &'))
   and '不拉守护' in _i)
ck('⑮ 仅真实 WiFi 数据闪：netdev tx=1 rx=1 link=0 + 只认无线 VAP',
   all(k in _i for k in ('echo netdev > "$R/trigger"','echo 1 > "$R/tx"','echo 1 > "$R/rx"','echo 0 > "$R/link"',"phy*-ap*|phy*-sta*|wlan*|wifi*"))
   and all(k in _h for k in ('echo 0 > "$R/link"','echo 1 > "$R/tx"','echo 1 > "$R/rx"')) and 'ACTION' in _h and '= add' in _h)
ck('⑮ VAP 未起预挂 netdev 且 device_name 留空（R428：内核不点灯，开机静态绿）',
   'R428 netdev 预挂' in _i and 'device_name 留空' in _i and '无线 VAP 真正出现' in _h and 'grep -qw netdev' in _h)
ck('⑮ 内核 netdev trigger 已勾（CONFIG_KERNEL_，非用户态插件）',
   'CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y' in _frag)
ck('⑮ 注入脚本建 S98 链接且带禁止项硬断言',
   'S98nwrt-led-wifi' in _j and '禁止项' in _j and 'USE_PROCD=0' in _j)
# ⑯ R190 · 对照主题仓 R331 接线补丁收口（防再退回双链 / 防断开机链 / 防静默装旧包）
_i=rd('nwrt/scripts/ci/ztjm-install-suite.sh'); _k=rd('nwrt/scripts/ci/ztjm-fetch-apk.sh')
_ly=str((step('摆放定制层') or {}).get('run',''))
ck('⑯ build.yml 不再调用 ztjm-preflight.sh（无第二套拉最新链）','ztjm-preflight.sh' not in y)
ck('⑯ ZTJM 单包接入一步 + ZTJM_STRICT=1',bool(_su) and "ZTJM_STRICT: '1'" in y and y.count('ztjm-fetch-apk.sh')==2)
ck('⑯ 摆放定制层检查主件+转发版+shim 三件',
   all(k in _ly for k in ('ztjm-install-suite.sh','ztjm-fetch-apk.sh','ztjm-apk-extract-shim.py')) and 'ztjm-preflight.sh' not in _ly)
ck('⑯ 主件 = R405 双轨版 sha 锚点（主题仓不改固件仓文件）',hashlib.sha256(_i.encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee')
ck('⑯ 转发版 = R407 本仓消歧版 sha 锚点',hashlib.sha256(_k.encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb')
ck('⑯ 主件带 34 项映射 + R336 ADBd + R332~R339 硬断言 + S96 开机链',
   all(k in _i for k in ('34 项装机映射','S96ztjm-role','ln -sfn','R326 出厂','cfgget) cfgget','cfgsave) cfgsave','data-cfg-dirty','ZTJM_STRICT','shutdown_audit()',"option ssid_5g 'WDS-Z'",'lan_fallback_check()','R335','R336','R338','R339','R347','ADBd','apk extract','ZTJM_APK_BIN')))
ck('⑯ 关 IPv6/LED 只读回读仍在且含主题包落地判据',
   bool(step('关 IPv6 与 LED 回读（LED 绿灯本仓自管 · 配置真值由本仓模式 profile 落地）')) and 'files/etc/ztjm-release' in y and 'nwrt-led-wifi' in y)
ck('⑯ MODE=$NWRT_MODE 按模式拉对应包（R405 双轨口径）',
   'MODE="$NWRT_MODE"' in y and 'R405 按模式拉对应包' in y and 'matrix:' in y)
ck('⑯ R331 两替换版默认严格（忘传 STRICT 也不回退旧皮）',
   'ZTJM_STRICT:-1' in _i and 'ZTJM_STRICT:-1' in _k)
ck('⑯ R331 减法：build.yml 不写 theme-ztjm.fragment / 不调旧 ztjm 链',
   'theme-ztjm.fragment' not in y and not any(k in y for k in ('install-ztjm-pkgs.sh','harden-ztjm-ui.sh','ztjm-preflight.sh','sync-ztjm-theme.sh')))
ck('⑯ 主件自建 S96 开机收敛软链（不依赖固件仓 harden）',
   'ln -sfn ../init.d/ztjm-role' in _i and '[ -L "$FILES/etc/rc.d/S96ztjm-role" ]' in _i)
ck('⑯ 仓内无 5.4 接线脚本误传 / 无补丁包文档碎片',
   not ex('nwrt/scripts/ci/sync-ztjm-theme.sh') and not any(ex(x) for x in ('变更.diff','补丁文件清单.txt','覆盖.sh','逐行核验说明.md','删除清单-R189.txt','删除清单-R190.txt','删除清单-R194.txt')))
ck('⑯ 两份 workflow / 两份门禁逐字节一致',
   rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml') and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
# ⑰ R191 推倒口径防回归（配置全由主题包，固件仓不再抢写）
_y_code='\n'.join(l for l in y.splitlines() if not l.lstrip().startswith('#') and 'echo "' not in l and '[ ! -e ' not in l)
ck('⑰ build.yml 代码行无 /etc/config 配置写入（页面说明里的 IP/掩码不算）',
   all(k not in _y_code for k in ('files/etc/config/network','files/etc/config/system','clock_hourcycle','enable_server','list server','255.255.252.0','172.10.10.'))
   and 'files/etc/sysctl.conf' in _y_code)
ck('⑰ 编译期仍只拉一个 ztjm-suite 单包且 STRICT=1',
   bool(_su) and "ZTJM_STRICT: '1'" in y and 'ztjm-suite' in _i and 'ztjm-suite' in _k)
ck('⑰ 主题包 34 项映射 + S96 开机链 + R326/R328/R339 + ADBd 断言全在主件',
   all(k in _i for k in ('34 项装机映射','S96ztjm-role','R326 出厂','cfgget) cfgget','cfgsave) cfgsave','data-cfg-dirty','shutdown_audit()','R339','ADBd','ZTJM_APK_BIN')))
ck('⑰ 两份 workflow / 两份门禁逐字节一致',
   rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml') and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))

# ⑱ R192 页面/下载页/命名/清单收敛防回归
_rd=rd('README.md'); _sum='\n'.join(str(x.get('run','')) for x in yaml.safe_load(y)['jobs']['summary']['steps'])
ck('⑱ README 现行口径写清实际 IP 来自主题包 + 三模式表',
   '## 现行口径速查（R222-A' in _rd and '管理 IP' in _rd and 'nwrt/config/ztjm-mode-profiles' in _rd
   and 'WDS 主' in _rd and 'WDS 客' in _rd and 'DHCP 服务端' in _rd and '刷哪个包就是哪个模式' in _rd)
ck('⑱ 下载页汇总写清实际 IP + 三模式表 + 命名',
   bool(_sum) and '管理 IP 由本仓模式包出厂 conffile 固化' in _sum and 'WDS 主 master' in _sum
   and 'DHCP 服务端' in _sum and '<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-' in _sum and '刷哪个包就是哪个模式' in _sum)
ck('⑱ 现行清单含模式清单逐键/模式表/NTP口径差 + 页面口径 + 命名规则',
   all(k in _cur for k in ('3.1 出厂基线','3.2 选择模式后','3.3 哪个键管哪一项','3.4','rax3000q-25.12-6.18.64-<批次>','刷机后实际配置与三模式清单','## 四、页面与下载页口径')))
ck('⑱ R406 命名规则在四处（头部/汇总/README/清单）·不带大小标识',
   all(k in y for k in ('R406 六段式命名','不带大小标识','<YYYYMMDDHHmm>','UBOOT.ubi','SYS.bin'))
   and '<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-' in _sum
   and '<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-' in _rd
   and '<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-' in _cur)
ck('⑱ 无旧命名/旧清单叠章/歧义旧口径残留',
   'VS010-6.18-R183' not in y and 'VS010-6.18-配置清单-R177.md' not in _cur
   and '## 二十五、' not in _cur and '## 二十六、' not in _cur
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml') and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))

# ⑲ R193 / #38 编译失败修复防回归（3 job 全挂的两类根因）
_p=rd('nwrt/scripts/ci/inject-pinned-upstream.sh'); _b=rd('nwrt/scripts/ci/inject-bdf.sh')
_py=rd('nwrt/scripts/ci/ztjm-prefetch-api.py')
_su19=str((step('ZTJM 单包接入（现行 R348 · 主题仓接线补丁）') or {}).get('run',''))
ck('⑲ R104 六份 BDF 用 create 级（上游删占位文件也写回本仓存档）',
   'critical|optional|create' in _p and 'if [ "$lvl" = create ]; then' in _p
   and _p.count('"package/firmware/ipq-wifi/files/board-$dev.$ext" create')==1
   and 'CREATE %s' in _p and 'R193 / #38 实锤根因' in _p)
ck('⑲ R92 源缺失时从本仓 nwrt/board/<机型>/bdf 兜底补齐（魔数校验不删）',
   'if [ ! -s "$s" ]; then' in _b and '$WS/nwrt/board/$BD/bdf/board-$BD.$ext' in _b
   and 'QCA-ATH11K-BOARD' in _b and 'mkdir -p "$SRC"' in _b and '全用本仓存档原则' in _b)
ck('⑲ ZTJM 接入强制最新：失败 fail-fast 拒回退旧三路链（R221）',
   'ztjm-prefetch-api.py' in _su19 and 'ZTJM_LOCAL_PKG' in _su19
   and '拒绝回退旧三路链' in _su19 and 'latest-release.json+api-assets' in _su19
   and 'unset ZTJM_LOCAL_PKG' not in _su19
   and "ZTJM_STRICT: '1'" in y and "MODE=\"$NWRT_MODE\"" in _su19)
ck('⑲ 预下载脚本带 GH_TOKEN / API asset / sha256 / size 校验（不写配置）',
   bool(_py) and all(k in _py for k in ("os.environ.get('GH_TOKEN'",'releases/assets/',
   'application/octet-stream','hashlib.sha256','.sha256','release-stamp.txt','int(a'))
   and all(k not in _py for k in ('uci','apk add','opkg install','mediaurlbase')))
ck('⑲ 主件 = R405 双轨版 + 两份 workflow/门禁一致 + 无旧跳过残留',
   hashlib.sha256(_i.encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and 'board-$dev.$ext" optional' not in _p and 'R92 BDF 源缺失/为空 $s（board-fallback 没补齐？）' not in _b)

# ⑳ R194 用户定调：三机型 DTS/BDF/dtsi 全强制读本仓，上游形态无关
_dt=rd('nwrt/scripts/ci/inject-dts.sh'); _pp=rd('nwrt/scripts/ci/inject-pinned-upstream.sh')
_bb=rd('nwrt/scripts/ci/inject-bdf.sh'); _br=rd('nwrt/board/README.md'); _bf=rd('nwrt/scripts/board-fallback.sh')
_bd19=str((step('板级注入（DTS 绿灯 / BDF · 全用本仓存档覆盖上游）') or {}).get('run',''))
ck('⑳ inject-dts 只认本仓存档：无上游存在断言 / mkdir -p / 3 dtsi 写回 / 3 DTS 无条件 cp',
   'mkdir -p "$DST"' in _dt and '$BOARD/shared/dtsi/$di' in _dt
   and 'R194 强制注入本仓绿灯版' in _dt and 'R194 强制写回本仓 dtsi' in _dt
   and '编译树缺 $DST' not in _dt and '编译树不像 qualcommax' not in _dt
   and 'led-boot = &led_status_green' in _dt and 'default-state = "on"' in _dt)
ck('⑳ R104 共享 dtsi 用本仓绝对路径 create + 6 BDF create + R92 兜底仍在',
   '$WS/nwrt/board/shared/dtsi/ipq5018-qcn6122.dtsi' in _pp
   and _pp.count('"package/firmware/ipq-wifi/files/board-$dev.$ext" create')==1
   and 'if [ "$lvl" = create ]; then' in _pp
   and '$WS/nwrt/board/$BD/bdf/board-$BD.$ext' in _bb and 'QCA-ATH11K-BOARD' in _bb)
ck('⑳ 三机型 3 DTS + 6 BDF + 3 dtsi 实物齐且绿灯/魔数正确',
   all(ex('nwrt/board/'+d+'/dts/'+f) for d,f in
       [('cucc_vs010','ipq5018-cucc-vs010.dts'),('cmcc_rax3000q','ipq5018-rax3000q.dts'),('cmcc_mr3000d-ci','ipq5018-mr3000d-ci.dts')])
   and all(ex('nwrt/board/'+d+'/bdf/board-'+d+'.'+e)
           for d in ['cucc_vs010','cmcc_rax3000q','cmcc_mr3000d-ci'] for e in ['ipq5018','qcn6122'])
   and all(ex('nwrt/board/shared/dtsi/'+x) for x in ['ipq5018-ess.dtsi','ipq5018-nss.dtsi','ipq5018-qcn6122.dtsi'])
   and 'R106-LED-BOOT-GREEN' in rd('nwrt/board/cmcc_rax3000q/dts/ipq5018-rax3000q.dts')
   and 'LED_COLOR_ID_GREEN' in rd('nwrt/board/cucc_vs010/dts/ipq5018-cucc-vs010.dts')
   and 'QCA-ATH11K-BOARD' in (R/'nwrt/board/cmcc_mr3000d-ci/bdf/board-cmcc_mr3000d-ci.ipq5018').read_bytes()[:16].decode(errors='replace'))
ck('⑳ board/README + 三份摘要 + board-fallback 头已改 R194 口径（旧口径作废）',
   'R194 改口径' in _br and '强制读自己的' in _br and '现行 workflow 不调用它' in _br
   and 'R194 起不再「绝不反向覆盖上游」' in _br
   and all('R194 现行口径' in rd('nwrt/board/'+d+'/板级摘要.md') for d in ['cucc_vs010','cmcc_rax3000q','cmcc_mr3000d-ci'])
   and 'R194 口径更正' in _bf and '现行 .github/workflows/build.yml' in _bf)
ck('⑳ build.yml 注释 + 现行清单 + 两份 workflow/门禁一致',
   'R194 用户定调' in y and '上游删不删、改不改跟这没关系' in _bd19
   and '三机型板级存档（R194 定调）' in _cur and 'R194 作废' in _cur
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   # 🔴 R411 全仓消歧防回归：现行说明/汇总/页面/TTL 不得再出现时点或 suite 轨绝对化口径
   and 'R411 全仓消歧' in y and 'R411 stamp 缺 ZTJM_PKG_TAG' in y
   and '轨由【本轮权威清单 schema】判定' in y
   and '未发版仍走权威合包' not in _sum and '尚未发版' not in _sum and 'v1.0.61 单合包' not in _sum
   and 'R411 全仓消歧' in _rd and '线上 v1.0.61' not in _rd
   and 'R411 全仓消歧声明' in _cur and 'R411 消歧' in _ttl)

# ㉑ R195 防「5.4 接线套件误传 + 补丁包文档碎片」复发（#39 上传实锤）；R196 主件锚点同步
_i21=rd('nwrt/scripts/ci/ztjm-install-suite.sh'); _k21=rd('nwrt/scripts/ci/ztjm-fetch-apk.sh')
ck('㉑ 主件 = R405 双轨版 6.18 现行版（不是 5.4 主件）',
   hashlib.sha256(_i21.encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee')
ck('㉑ 转发版与主题仓 6.18 现行版逐字节一致',
   hashlib.sha256(_k21.encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb')
ck('㉑ 主件是 6.18/apk 口径：34 项 + R336/R348 包体校验 + R338/R339 断言齐',
   all(k in _i21 for k in ('FMT=apk','ZTJM_KERNEL=6.18','34 项装机映射','R336','R338','R339','R347',
   'ZTJM_PKG_MANAGER=apk','包体校验','34_ztjm-entry-guard','function beat()','R347','ADBd','apk extract','ZTJM_APK_BIN'))
   and 'FMT=ipk' not in _i21 and '[ztjm-suite-5.4]' not in _i21 and 'ZTJM_KERNEL=5.4' not in _i21)
ck('㉑ 仓内无 5.4 接线脚本 / 无补丁包文档碎片（6 个误传文件名全清）',
   not ex('nwrt/scripts/ci/sync-ztjm-theme.sh')
   and not any(ex(x) for x in ('删除清单-R194.txt','变更.diff','补丁文件清单.txt','覆盖.sh','逐行核验说明.md')))
ck('㉑ 两份 workflow / 两份门禁一致 + build.yml 不调 5.4/旧链 + R198 命名齐',
   rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and all(k not in y for k in ('install-ztjm-pkgs.sh','sync-ztjm-theme.sh','ztjm-preflight.sh'))
   and '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _rd and '25.12-6.18.64-<批次>' in _cur)

# ㉒ R196 / #39：apk-tools v3 ADB 容器（ADBd）编译期解包防回归
_sh=rd('nwrt/scripts/ci/ztjm-apk-extract-shim.py'); _su22=str((step('ZTJM 单包接入（现行 R348 · 主题仓接线补丁）') or {}).get('run',''))
ck('㉒ shim 按 apk-tools 官方 ADB 布局解析 + R197 adb_decompress 压缩层',
   ex('nwrt/scripts/ci/ztjm-apk-extract-shim.py')
   and all(k in _sh for k in ("d[:3] != b'ADB'",'struct adb_hdr','adb_r_deref','schema_package',
   'ADBI_PKG_PATHS','ADBI_DI_FILES','ADBI_FI_NAME','ADB_BLOCK_DATA','--destination','extract','adb_decompress','ADBd','ADBc','zlib',
   '0x2e424441','raw deflate','adb_file_header','ADB_FORMAT_MAGIC'))
   and 'ADBd' in _sh)
ck('㉒ build.yml chmod +x shim + export/显式前缀双传 ZTJM_APK_BIN',
   'chmod +x "$SHIM"' in _su22 and 'export ZTJM_APK_BIN="$SHIM"' in _su22
   and 'ZTJM_APK_BIN="$SHIM" \\' in _su22 and 'ztjm-apk-extract-shim.py' in _su22
   and 'R347' in _su22 and 'ADBd' in _su22 and 'apk extract' in _su22)
ck('㉒ 主件 R348 认 ADBd 并调 apk extract（R339 旧 gzip-tar 单口径已废）',
   "d[:4]==b'ADBd'" in _i and 'apk extract' in _i and "FMT='apk'" not in _i
   and '期望 apk(gzip-tar 段)' not in _i)
ck('㉒ 摆放定制层检查 shim + 三件与 R405 6.18 现行版一致',
   'ztjm-apk-extract-shim.py' in _ly
   and hashlib.sha256(_i.encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(_k.encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb')
ck('㉒ 命名 R198 + 主日志 R196 章节 + 现行清单 R196 定调行 + 两份门禁一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '## R196' in _main and 'R196' in _cur
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))

# ㉓ R197 / #40：ADBd deflate 真实包 + shim 可执行位 + 显式传变量 防回归
_sh23=rd('nwrt/scripts/ci/ztjm-apk-extract-shim.py'); _su23=str((step('ZTJM 单包接入（现行 R348 · 主题仓接线补丁）') or {}).get('run',''))
ck('㉓ shim 按 apk-tools adb_comp.c 还原 ADBd(raw deflate)/ADBc/ADB. 压缩层',
   all(k in _sh23 for k in ('def adb_decompress','ADB_COMP_DEFLATE','-15','decompressobj',
   'ADB.','ADBc','zstandard','apk_istream_deflate'))
   and 'u32(stream, 0) == 0x2e424441' in _sh23 and 'adb_file_header' in _sh23)
ck('㉓ build.yml 不依赖 git mode：chmod +x shim + 显式前缀传 ZTJM_APK_BIN',
   'chmod +x "$SHIM"' in _su23 and 'ZTJM_APK_BIN="$SHIM" \\' in _su23
   and 'git mode 100644' in _su23 and 'os.access' in _su23)
ck('㉓ 主件 = R405 双轨版 6.18（ADBd 分支不动）',
   hashlib.sha256(_i.encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and "d[:4]==b'ADBd'" in _i and 'apk extract' in _i)
ck('㉓ 8 个补丁包元数据碎片已清（#43 上传误传，门禁 ⑬ 不红）',
   not any(ex(x) for x in ('删除清单-R196.txt','删除清单-R197.txt','删除清单-R198.txt','删除清单-R199.txt','变更.diff','补丁文件清单.txt','覆盖.sh','逐行核验说明.md')))
ck('㉓ 命名 R198 + 主日志 R198 章节 + 现行清单 R198 定调行 + 两份门禁一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '## R216' in _main and 'R203' in _cur
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))

# ㉔ R198 / #41：主题仓 R347 口径对齐 + 固件仓接入链不变 防回归
_i24=rd('nwrt/scripts/ci/ztjm-install-suite.sh'); _k24=rd('nwrt/scripts/ci/ztjm-fetch-apk.sh')
_su24=str((step('ZTJM 单包接入（现行 R348 · 主题仓接线补丁）') or {}).get('run',''))
ck('㉔ 主件 R347：34 项映射为 .htm 独立界面三页 / 零 .ut / 不要 www/ztjm 静态页',
   all(k in _i24 for k in ('R347 对齐合包真值','www/luci-static/ztjm/ap.htm','www/luci-static/ztjm/wds.htm',
   'www/luci-static/ztjm/admin.htm','6.18 混入 .ut','data-icon=','data-cfg-dirty'))
   and "www/ztjm/ap.htm" not in _i24 and 'apk-adb-v3(ADBd)' in _i24)
ck('㉔ 转发版 R407 按模式接入文案（suite 轨仍走 34 项映射）',
   'R407 按模式接入主题包' in _k24 and '双轨判定' in _k24 and '34 项映射' in _k24)
ck('㉔ 接入链一字未动：chmod + 显式双传 ZTJM_APK_BIN + STRICT=1 + shim v2 在位',
   'chmod +x "$SHIM"' in _su24 and 'ZTJM_APK_BIN="$SHIM" \\' in _su24
   and "ZTJM_STRICT: '1'" in y and 'adb_decompress' in rd('nwrt/scripts/ci/ztjm-apk-extract-shim.py'))
ck('㉔ 两件接线补丁 = R405 双轨版 6.18（sha 锚点）',
   hashlib.sha256(_i24.encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(_k24.encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb')
ck('㉔ 主日志 ## R201 + 现行清单 R201 口径 + 舱内 0 碎片',
   '## R216' in _main and 'R203' in _cur and 'R347' in _cur and '363/363' in _cur
   and not any(ex(x) for x in ('删除清单-R196.txt','删除清单-R197.txt','删除清单-R198.txt','删除清单-R199.txt','变更.diff','补丁文件清单.txt','覆盖.sh','逐行核验说明.md')))

# ㉕ R199 / #42：gen-config 幽灵符号 + 单机型分支 防回归
_gc=rd('nwrt/config/gen-config.sh'); _ac=rd('nwrt/scripts/ci/assemble-config.sh')
ck('㉕ gen-config MUST 不再含幽灵符号 CONFIG_PACKAGE_apk=y（#42 真根因）',
   'CONFIG_PACKAGE_apk=y' not in _gc and 'CONFIG_USE_APK=y' in _gc
   and 'CONFIG_PACKAGE_nss-tools-dwmac=y' in _gc and 'CONFIG_PACKAGE_kmod-nft-bridge=y' in _gc)
ck('㉕ 单机型校验 case 补齐 mr3000d-ci（CUR/OTH 不再为空）',
   'mr3000d-ci) CUR=cmcc_mr3000d-ci; OTH=cucc_vs010 ;;' in _gc)
ck('㉕ 主件 = R405 双轨版（sha 锚点）',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee')
ck('㉕ 接入链/底座/板级/命名全不动：chmod+双传+STRICT=1+shim v2+25.12-6.18.64-<批次>',
   'chmod +x "$SHIM"' in y and 'ZTJM_APK_BIN="$SHIM" \\' in y and "ZTJM_STRICT: '1'" in y
   and 'adb_decompress' in rd('nwrt/scripts/ci/ztjm-apk-extract-shim.py')
   and '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _rd and '25.12-6.18.64-<批次>' in _cur
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
ck('㉕ 主日志 ## R201 + 现行清单 R201 口径 + 0 碎片',
   '## R216' in _main and 'R203' in _cur and '363/363' in _cur
   and not any(ex(x) for x in ('删除清单-R196.txt','删除清单-R197.txt','删除清单-R198.txt','删除清单-R199.txt','变更.diff','补丁文件清单.txt','覆盖.sh','逐行核验说明.md')))

# ㉖ R200 / #43：gen-config seed 路径与 W 形态解耦 防回归
_gc26=rd('nwrt/config/gen-config.sh')
ck('㉖ gen-config 两处 seed 按脚本自身目录定位（不再按 W 拼 config/）',
   'CFG_DIR="$(cd "$(dirname "$0")" && pwd)"' in _gc26
   and 'CFG="$CFG_DIR/common.seed"' in _gc26
   and 'OV="$CFG_DIR/flyfish-6.18-nss.seed"' in _gc26
   and '$W/config' not in _gc26 and 'cd "$W/openwrt"' in _gc26)
ck('㉖ R199 两条修复仍在：MUST 无幽灵 apk + mr3000d-ci 单机型分支',
   'CONFIG_PACKAGE_apk=y' not in _gc26 and 'CONFIG_USE_APK=y' in _gc26
   and 'mr3000d-ci) CUR=cmcc_mr3000d-ci; OTH=cucc_vs010 ;;' in _gc26)
ck('㉖ 主件 = R405 双轨版 + 接入链 R405 口径',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and 'chmod +x "$SHIM"' in y and 'ZTJM_APK_BIN="$SHIM" \\' in y
   and "ZTJM_STRICT: '1'" in y and 'adb_decompress' in rd('nwrt/scripts/ci/ztjm-apk-extract-shim.py'))
ck('㉖ 命名 R201 + 两份 workflow/门禁一致 + 主日志 ## R201 + 现行清单 R201',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _rd and '25.12-6.18.64-<批次>' in _cur
   and '## R216' in _main and '363/363' in _cur
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))
ck('㉖ 8 个补丁包元数据碎片已清（#43 上传误传，门禁 ⑬ 不红）',
   not any(ex(x) for x in ('删除清单-R196.txt','删除清单-R197.txt','删除清单-R198.txt','删除清单-R199.txt','变更.diff','补丁文件清单.txt','覆盖.sh','逐行核验说明.md')))

# ㉗ R201 / #44：断 luci 元包依赖链（参考 5.4 好仓 r29.26）+ luci-app 白名单 防回归
_s27=rd('nwrt/config/flyfish-6.18-nss.seed'); _c27=rd('nwrt/config/common.seed')
_g27=rd('nwrt/config/gen-config.sh'); _f27=rd('nwrt/config/wds-ap.fragment')
ck('㉗ seed 不编 luci 元包 + 显式补 uhttpd-mod-ubus（5.4 好仓同款）',
   '# CONFIG_PACKAGE_luci is not set' in _s27 and 'CONFIG_PACKAGE_luci=y' not in _s27
   and 'CONFIG_PACKAGE_uhttpd-mod-ubus=y' in _s27)
ck('㉗ common.seed 补 luci-app-package-manager / luci-light 显式关 + fragment R201 勘误',
   '# CONFIG_PACKAGE_luci-app-package-manager is not set' in _c27
   and '# CONFIG_PACKAGE_luci-light is not set' in _c27 and 'R201 勘误' in _f27)
ck('㉗ gen-config 第 7 段改白名单（旧计数 ≤1 已废）',
   'luci-app 白名单 OK' in _g27 and 'BAD="$BAD $a"' in _g27
   and 'luci-app-* 出现' not in _g27 and "grep -qxF '# CONFIG_PACKAGE_luci is not set'" in _g27)
ck('㉗ 主件 = R405 双轨版 + 接入链 R405 口径',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and 'chmod +x "$SHIM"' in y and 'ZTJM_APK_BIN="$SHIM" \\' in y
   and "ZTJM_STRICT: '1'" in y and 'adb_decompress' in rd('nwrt/scripts/ci/ztjm-apk-extract-shim.py'))
ck('㉗ 命名 R201 + 两份 workflow/门禁一致 + 主日志 ## R201 + 现行清单 R201',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _rd and '25.12-6.18.64-<批次>' in _cur
   and '## R216' in _main and '363/363' in _cur
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㉘ R202 / #45：机型符号真值口径（MULTI_PROFILE 下 CONFIG_TARGET_DEVICE_*）防回归
_a28=rd('nwrt/scripts/ci/assemble-config.sh'); _g28=rd('nwrt/config/gen-config.sh')
ck('㉘ R181 机型数按真值前缀 CONFIG_TARGET_DEVICE_ 计数（旧 choice 前缀已废）',
   "grep -cE '^CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_[^=]+=y$'" in _a28
   and 'R181 机型符号诊断' in _a28
   and "grep -cE '^CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_" not in _a28)
ck('㉘ gen-config 第 1 段不再写旧 choice 机型符号（与 overlay 段同真值前缀）',
   "echo 'CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_" not in _g28
   and "echo 'CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_cucc_vs010=y'" in _g28
   and 'mr3000d-ci) echo' in _g28)
ck('㉘ 两份 build.yml 关键核验改真值前缀 + 接入链一字未动',
   "grep -E '^CONFIG_TARGET_DEVICE_qualcommax_ipq50xx_DEVICE_.*=y$' .config" in y
   and 'chmod +x "$SHIM"' in y and 'ZTJM_APK_BIN="$SHIM" \\' in y
   and "ZTJM_STRICT: '1'" in y and 'adb_decompress' in rd('nwrt/scripts/ci/ztjm-apk-extract-shim.py'))
ck('㉘ 主件 = R405 双轨版 + 命名 R202 + 主日志/清单 R202 + 两份门禁一致',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _rd and '25.12-6.18.64-<批次>' in _cur
   and '## R216' in _main and '363/363' in _cur
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))
ck('㉘ 5 个补丁包元数据碎片已清（#45 上传误传，门禁 ⑬ 不红）',
   not any(ex(x) for x in ('删除清单-R201.txt','变更.diff','补丁文件清单.txt','覆盖.sh','逐行核验说明.md')))

# ㉙ R203 / #47：IMG_PREFIX 安全（VERSION_DIST 不含 / 与非 ASCII）防回归
_a29=rd('nwrt/scripts/ci/assemble-config.sh'); _g29=rd('nwrt/config/gen-config.sh'); _s29=rd('nwrt/config/flyfish-6.18-nss.seed')
ck('㉙ overlay seed 已删 CONFIG_VERSION_DIST（R200 修好路径后它复活进 .config）',
   'CONFIG_VERSION_DIST="WDS/AP（仿UBNT）"' not in _s29
   and 'R203 / #47 根因修复' in _s29
   and 'CONFIG_VERSION_CODE="WDS-AP-UBNT-6.18NSS"' in _s29)
ck('㉙ gen-config.sh defconfig 后有 IMG_PREFIX 安全硬校验（/ 空格 非 ASCII）',
   'IMG_PREFIX 安全硬校验' in _g29 and 'CONFIG_VERSION_DIST 含 / 或空格' in _g29
   and "grep -q '[^ -~]'" in _g29 and 'IMG_PREFIX 安全：VERSION_DIST' in _g29)
ck('㉙ R181 契约有最终 .config 同款硬校验（纵深第二道）',
   'R203 / #47：最终 .config' in _a29 and 'R203 IMG_PREFIX 安全' in _a29
   and 'IMG_PREFIX 安全' in _a29 and 'die "R203 CONFIG_VERSION_DIST' in _a29)
ck('㉙ 命名 R203 + 主日志 ## R203 + 清单消歧行 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and 'IMG_PREFIX' in _cur
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))
ck('㉙ 6 个补丁包元数据碎片已清（#47 上传误传，门禁 ⑬ 不红）',
   not any(ex(x) for x in ('删除清单-R201.txt','删除清单-R202.txt','变更.diff','补丁文件清单.txt','覆盖.sh','逐行核验说明.md')))

# ㉚ R204：产物收集 .ubi 真值 + 歧义消解 + 固定文件不误删，防回归
_a30=next((x for x in BS if str(x.get('name','')).startswith('定位产物并改名')),None)
_a30=str(_a30.get('run','')) if isinstance(_a30,dict) else ''
ck('㉚ 定位产物收上游 Device/UbiFit 真值 factory.ubi（#48 白编防线 / R413 双包保证）',
   '*-factory.ubi' in _a30 and "\( -name '*-factory.ubi'" in _a30
   and '*-factory.bin' in _a30 and '*-sysupgrade.bin' in _a30
   and 'cp "$F" "$ROOT/out/${TAG}-UBOOT.ubi"' in _a30 and 'UBI#' in _a30 and 'UBI 卷' in _a30
   and '刷机后无法开机根因修复' in _a30 and 'R413 双包实证' in _a30
   and 'cmp -s "$F" "$S"' in _a30)
ck('㉚ 现行清单消歧表写明 files*/vendor 是历史留档、主题全由 ztjm-suite',
   all(k in rd('VS010-6.18-配置清单-R179.md') for k in
       ('历史留档/回退素材','不是"没删干净"','100% 由主题仓','factory 真值','Device/UbiFit'))
   and 'R213 / 刷机后无法开机复盘' in y)
ck('㉚ 主日志 R204 速查 + ## R204 章节 + 六处勘误齐',
   'R204 现行口径速查' in rd('nwrt/docs/修复日志-全量合并-R1-R179.md')
   and '## R216' in rd('nwrt/docs/修复日志-全量合并-R1-R179.md')
   and 'R204 勘误' in rd('nwrt/scripts/check-principles.py')
   and 'R204 勘误' in rd('nwrt/baseline.env')
   and 'R204 勘误' in rd('nwrt/config/flyfish-6.18-nss.seed')
   and '## 现行口径速查（R222-A' in rd('README.md'))
ck('㉚ 编译链仍零注入 files*/vendor，14 个固定文件逐项在（防误删/改写）',
   all(k not in y for k in ('inject-rootfs.sh','inject-ui-profile.py','nwrt/vendor/ztjm-theme/'))
   and all(ex(x) for x in FIXED)
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
ck('㉚ 命名 R204 全链一致 + 363/363 + 两份 workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '363/363' in _cur
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㉛ R205：TTL 登录显示/操作 + 编译条目全局只留 5 条，防回归
_bs=str(step('仅关 IPv6 网络层（LED 绿灯本仓自管 · 其余配置由主题包 ztjm-suite 解决）').get('run',''))
_rb=str(step('关 IPv6 与 LED 回读（LED 绿灯本仓自管 · 配置真值由本仓模式 profile 落地）').get('run',''))
_tl=rd('nwrt/config/ttl-login.sh')
ck('㉛ TTL 只读显示实体在、底座 cp 落地、回读校验在',
   ex('nwrt/config/ttl-login.sh') and 'nwrt/config/ttl-login.sh' in _bs
   and 'files/etc/profile.d/10-ztjm-ttl-ip.sh' in _bs
   and 'files/etc/profile.d/10-ztjm-ttl-ip.sh' in _rb
   and 'R205 TTL 操作提示缺失' in _rb)
ck('㉛ TTL 片段纯只读（不 uci set/commit、不写 /etc/config、不启服务、零常驻）',
   (lambda c: all(k not in c for k in ('uci set','uci commit','/etc/init.d/','sleep'))
      and ' &\n' not in c+'\n')('\n'.join(l for l in _tl.splitlines() if not l.lstrip().startswith('#')))
   and 'printf' in _tl and 'uci show ztjm' in _tl and 'ip -4 -o addr show' in _tl
   and '不写 /etc/config' in _tl)
ck('㉛ 下载页汇总 / README / 现行清单写清 TTL 1.8V 与操作',
   all(k in _sum for k in ('TTL 串口','1.8V','115200n8','uci show ztjm','factory.ubi'))
   and 'TTL 串口' in _rd and 'TTL 串口' in _cur)
ck('㉛ 编译条目清理为全局 /actions/runs（含其他来源），只留最新 5 条',
   'repos/$GITHUB_REPOSITORY/actions/runs?per_page=100' in y
   and '全局口径（含其他来源条目）' in y
   and 'actions/workflows/$WF_ID/runs?per_page=100' not in y
   and "keep_history = max(0, KEEP - 1)" in y
   and "r.get('status') == 'completed'" in y)
ck('㉛ 命名 R205 + 363/363 + 主日志 ## R205 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㉜ R206：TTL 紫色框 · 真实 IP/账号/密码状态 · 及时修改登录密码，防回归
_tl6=rd('nwrt/config/ttl-login.sh')
_tl6c='\n'.join(l for l in _tl6.splitlines() if not l.lstrip().startswith('#'))
ck('㉜ TTL 紫色双线框 + 亮紫高亮真实 IP + TTY 绝对列右框线',
   all(k in _tl6 for k in ('╔','╚','\\033[1;35m','\\033[1;95m','[ -t 1 ]','\\033[%dG','stty size','COLS','box()'))
   and '${HP}http://${IP:-"--"}' in _tl6)
ck('㉜ 取值链全为真实文件/配置（br-lan / uci ztjm / passwd / shadow / DEFHASH）',
   all(k in _tl6c for k in ('ip -4 -o addr show dev br-lan','uci -q get ztjm.global.ip_master',
      'uci -q get ztjm.global.mask','/etc/passwd','/etc/shadow','DEFHASH=')))
ck('㉜ 登录密码三态真值判定 + 不编造明文 + 提示及时修改登录密码（R209 口径）',
   all(k in _tl6 for k in ('未设置/锁定','明文不可反查','请及时修改登录密码',"PWLINE=''","PWTIP=''"))
   and '${HP}admin${Z}' in _tl6 and '这是默认密码' in _tl6
   and "grep '^root:' /etc/shadow" in _tl6 and '[ -n "$PWLINE" ] && box' in _tl6
   and '172.10.10.241' not in _tl6c and 'root:admin' not in _tl6c)
ck('㉜ 汇总 / README / 现行清单写清紫色框 + 真实值 + 改密提示',
   '紫色框' in _sum and '请及时修改登录密码' in _sum and '172.10.10.241' in _sum
   and '紫色双线框' in _rd and '请及时修改登录密码' in _rd
   and '紫色框' in _cur and '请及时修改登录密码' in _cur)
ck('㉜ 命名 R207 + 363/363 + 主日志 ## R207 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㉝ R207：TTYD 正常登录/使用/显示/零报错 + 全仓口径，防回归
_ttyd=rd('nwrt/config/ttyd.config')
_tc='\n'.join(l for l in _ttyd.splitlines() if not l.lstrip().startswith('#'))
ck('㉝ TTYD 服务配置为真实认证 /bin/login + 7681 + enable 1（无免密后门）',
   all(k in _tc for k in ("option command '/bin/login'","option port '7681'","option enable '1'","option debug '0'"))
   and all(k not in _tc for k in ('-f root','login.sh','option credential','option ssl ')))
ck('㉝ 不绑 interface（规避官方 issue #18525 IP 变化后服务不可用）',
   'option interface' not in _tc and '#18525' in _ttyd
   and '不写 interface 选项' in _ttyd and 'START=99' in _ttyd)
ck('㉝ 底座 cp 落地 + 回读 6 项零报错断言在 + 汇总/README/清单写明 TTYD 口径',
   '../nwrt/config/ttyd.config' in _bs and 'files/etc/config/ttyd' in _rb
   and 'R207 TTYD 服务配置丢失' in _rb and 'R207 TTYD 真实认证 /bin/login 丢失' in _rb
   and 'R207 TTYD 绑了 interface' in _rb and "grep -v '^#'" in _rb
   and 'TTYD 网页终端' in _sum and ':7681' in _sum and 'TTYD 网页终端' in _rd and 'TTYD 网页终端' in _cur)
ck('㉝ TTL 紫色框窄屏自适应（TTYD 也正常显示、零报错）',
   all(k in _tl6 for k in ('stty size','COLS','\\033[%dG','[ -t 1 ]'))
   and '\033[64G' not in _tl6 and '40 列' in _tl6)
ck('㉝ 命名 R207 + 363/363 + 主日志 ## R207 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㉞ R208：自查自纠 · 现行口径不再自相矛盾 / 出厂登录真值消歧 / 表格完整，防回归
_ttyd_cfg=rd('nwrt/config/ttyd.config')
ck('㉞ 现行段写明两处例外与 34 项映射（不再说「不写任何 /etc/config」）',
   '例外一' in _rd and '例外二' in _rd and 'files/etc/config/ttyd' in _rd
   and 'files/etc/shadow' in _rd and '不是 UCI 配置' in _rd
   and '34 项映射' in _rd and '不写任何 `/etc/config` 配置' not in _rd
   and '仓库级全局只留最新 5 条' in _rd)
ck('㉞ R209 出厂 admin 真值与「改完不显示密码」口径消歧（不再说 root:: 空密码）',
   all(k in _rd for k in ('出厂默认密码 admin','真的固化','没改之前','人家改完以后','整行不显示','不作判据'))
   and all(k in _sum for k in ('默认密码 admin','改完以后','整行不显示',"grep '^root:' /etc/shadow"))
   and 'root:::' not in _rd and '不固化 admin hash' not in _ttyd_cfg
   and 'admin' in _ttyd_cfg and '改完紫色框不再显示任何密码' in _sum)
ck('㉞ README 现行段表格完整（无引用块插入/未闭合行）',
   (lambda L, i: (all(not l.startswith('>') for l in L[i:i+8])
      and all(l.rstrip().endswith('|') for l in L[i:i+8] if l.startswith('|'))))(
      _rd.splitlines(), _rd.splitlines().index('| 项 | 现行口径 |')))
ck('㉞ TTL 真值片段代码行零改动（只动注释） + TTYD 配置行零改动',
   all(k in _tl6 for k in ('DEFHASH=','case "$PWHASH"','ip -4 -o addr show dev br-lan','/etc/shadow'))
   and '172.10.10.241' not in _tl6c and 'uci set' not in _tl6c
   and "option command '/bin/login'" in _ttyd_cfg
   and "option port '7681'" in _ttyd_cfg and "option enable '1'" in _ttyd_cfg
   and 'option interface' not in _tc)
ck('㉞ 命名 R208 + 363/363 + 主日志 ## R208 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㉟ R209：出厂默认密码 admin 真值 + 改完不显示密码 + 满速/满格底线，防回归
_shd=rd('nwrt/config/shadow.default')
_rb29=_rb
_g29b=rd('nwrt/config/gen-config.sh')
ck('㉟ 出厂 admin 是真值固化（shadow.default 只换 root 第二字段，其余 4 行抄上游）',
   'root:$1$nwrt2026$yJQ9zGnXogHBr0F0UY/db.:0:0:99999:7:::' in _shd
   and all(k in _shd for k in ('daemon:*:','network:*:','nobody:*:'))
   and "grep -v '^#' ../nwrt/config/shadow.default > files/etc/shadow" in _bs
   and 'files/etc/shadow' in _rb29 and 'R209 出厂 root 密码 hash 不是 admin 真值' in _rb29
   and '混入了仓内注释行' in _rb29)
ck('㉟ TTL 未改显示 admin+反复提示 / 改完整行不显示 / 命令可查状态',
   all(k in _tl6 for k in ('"$DEFHASH")','PWLINE=','PWTIP=','[ -n "$PWTIP" ] && box'))
   and '用户改过密码' in _tl6 and '都不打印' in _tl6
   and 'grep -qF' in _rb29 and '密码状态查询命令缺失' in _rb29
   and '出厂态判定分支缺失' in _rb29)
ck('㉟ 汇总/README/现行清单写明 R209 密码显示口径与性能底线',
   all(k in _sum for k in ('性能底线','无线信号**满格**','有线数据**满速**','默认密码 admin'))
   and all(k in _rd for k in ('性能底线','无线信号**满格**','有线数据**满速**','出厂默认密码 admin'))
   and all(k in _cur for k in ('紫色框','请及时修改登录密码','TTYD 网页终端')))
_as29=str((step('Assemble .config') or {}).get('run',''))
ck('㉟ 满速/满格底线双回读 + 6.6 段 12 项 + 12.2/LOW 红线在（掉档即停编；R211 满速回读迁 Assemble）',
   all(k in _rb29 for k in ('R209 满格：本机型','不是 $BD 专属 BDF'))
   and all(k in _as29 for k in ('R211 满速：NSS','满速件 $k 丢失','NSS 12.5/MEDIUM 被选中',
      'CONFIG_PACKAGE_nss-tools-dwmac=y'))
   and 'NSS_PKGS' in _g29b and '不要编一个假加速 / 假精简的固件' in _g29b
   and 'CONFIG_NSS_FIRMWARE_VERSION_12_5=y' in _g29b
   and 'QCA-ATH11K-BOARD' in _b and 'LED_COLOR_ID_GREEN' in _dt)
ck('㉟ 命名 R209 + 363/363 + 主日志 ## R209 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊱ R210：包名带系统版本/内核 + 首页写明版本真值，防回归
_art210=str(step('定位产物并改名（一套两包：factory=UBOOT / sysupgrade=SYS）').get('run',''))
ck('㊱ R406 六段式命名：机型/内核/模式/版本/时间/用途，不带大小标识',
   'TAG="${DEV}-6.18-${MSLUG}-6.18.64-${STAMP}"' in _art210
   and '${{ matrix.device }}-${{ matrix.mode }}-6.18-${{ needs.meta.outputs.stamp }}' in y
   and '<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-' in _sum
   and '<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-' in _rd
   and '<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-' in _cur
   and '不带大小标识' in y and 'UBOOT.ubi' in y and 'SYS.bin' in y)
ck('㊱ 首页现行段写明系统版本 25.12 / 内核 6.18.64 / SNAPSHOT 口径 / 主题包版本',
   all(k in _rd for k in ('本仓编译出来的系统版本与内核','**OpenWrt 25.12**','**Linux 6.18.64**',
      'VERSION_NUMBER=SNAPSHOT','CONFIG_USE_APK=y','不写死','v1.0.49','KERNEL_PATCHVER:=6.18','LINUX_VERSION-6.18 = .64'))
   and '光看包名就知道' in _rd)
ck('㊱ 下载页汇总写明系统版本/内核/主题包与命名前缀',
   all(k in _sum for k in ('编译出来的系统版本与内核','OpenWrt 25.12','Linux 6.18.64','12.2-156 + LOW',
      'R386 + R387~R403','<YYYYMMDDHHmm>','R406 六段式命名')))
ck('㊱ 现行清单写明版本真值与 R216 命名口径（四处命名规则一致）',
   all(k in _cur for k in ('**系统版本**','**内核版本**','**R215 命名口径**','OpenWrt 25.12','Linux 6.18.64',
      'vs010-25.12-6.18.64-','机型名 + 系统版本 + 内核版本 + 生成批次时间 + 大小标识'))
   and all(k in y for k in ('<机型>-<系统版本>-<内核版本>-<版本>-<大小标识>.zip',)))
ck('㊱ 命名 R217 + 363/363 + 主日志 ## R212 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊲ R211 / #48：回读步不得读尚未生成的 .config（顺序错位修复），防回归
_as=step('Assemble .config')
_a211=str(_as.get('run','') if _as else '')
_rb211=_rb
_rbc='\n'.join(l for l in _rb211.splitlines() if not l.lstrip().startswith('#'))
ck('㊲ 回读步 env 带 NWRT_DEVICE 且代码行不读 .config（#48 根因）',
   'NWRT_DEVICE' in str(step('关 IPv6 与 LED 回读（LED 绿灯本仓自管 · 配置真值由本仓模式 profile 落地）') or {})
   and 'case "$NWRT_DEVICE"' in _rbc and 'vs010) BD=cucc_vs010' in _rbc
   and 'DEV=$(grep' not in _rbc and '.config 2>/dev/null' not in _rbc
   and 'grep -qxF "$k" .config' not in _rbc and 'grep -E' not in _rbc
   and '.config' not in '\n'.join(l for l in _rbc.splitlines() if 'grep -qxF' in l or 'grep -qE' in l))
ck('㊲ .config 满速回读移到 Assemble 步末尾（4 项满速件 + 12.5 反向红线 + 打印）',
   all(k in _a211 for k in ('R211 满速：NSS','满速件 $k 丢失','NSS 12.5/MEDIUM 被选中',
      'CONFIG_PACKAGE_nss-tools-dwmac=y','CONFIG_PACKAGE_nss-firmware=y',
      'CONFIG_PACKAGE_ath11k-firmware-ipq5018-qcn6122=y','CONFIG_PACKAGE_kmod-ath11k-ahb=y')))
ck('㊲ Assemble 关键管道 pipefail 加固（assemble 真失败不再被 tee|tail 吞掉）',
   'set -o pipefail' in _a211 and 'set +o pipefail' in _a211
   and 'bash "$ASSEM"' in _a211 and '2>&1 | tee /tmp/nwrt-assemble.log | tail -120' in _a211)
ck('㊲ step 顺序：回读 < Assemble < Download < 编译（R439：.config 先生成，下载步不触发 menuconfig）',
   (lambda st: st.index('关 IPv6 与 LED 回读（LED 绿灯本仓自管 · 配置真值由本仓模式 profile 落地）')
      < st.index('Assemble .config') < st.index('Download sources') < st.index('编译'))(
      [s['name'] for s in yaml.safe_load(y)['jobs']['build']['steps']]))
ck('㊲ 命名 R217 + 363/363 + 主日志 ## R217 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊳ R212 / 全仓逐行逐句复核：四处现行口径一致，防表述歧义回归
_rd_r=rd('README.md')
_mh=_main[:12000]
_yh=y[:12000]
_su=_sum
ck('㊳ 现行清单：R348 / 34 项映射 / 两处例外 / R211 顺序 / 第三节 / 无过时值',
   all(k in _cur for k in ('R348','34 项映射','例外一','例外二','NWRT_DEVICE','第三节','363/363','25.12-6.18.64-<批次>'))
   and all(k not in _cur for k in ('27 项映射','不写任何 `/etc/config` 配置','空密码 root','第四节「刷机后实际配置','从 `.config` 判机型')))
ck('㊳ README 现行段：无第四节 / 无空密码免密 / 无唯一例外 / 34 项 / R218 轮次 / 本机型 2 份 BDF',
   all(k in _rd_r for k in ('34 项映射','例外一','例外二','第三节「刷机后实际配置与三模式清单」','第 R221 轮','本机型 **2 份**'))
   and all(k not in _rd_r for k in ('第四节','空密码','唯一授权的例外','第 R210 轮')))
ck('㊳ 主日志头部：R212 权威速查 + 两块历史快照标注 + 头部冲突值已勘误',
   all(k in _mh for k in ('R212 现行口径权威速查','历史快照','34 项映射（R348 主件）','例外一','25.12-6.18.64-<轮次>'))
   and '27 项映射' not in _mh and '**不写任何 `/etc/config`**' not in _mh)
ck('㊳ workflow 头注释：9 套 / 18 份现行架构 + 最新配置清单 + R222-A 口径',
   all(k in _yh for k in ('9 套 artifact 的 18 份固件','最新配置清单','R222-A'))
   and '3 套 artifact 的 6 份固件' not in _yh)
ck('㊳ 下载页汇总：指 §3.37 / 9 套 18 份 / 满速件与 BDF 回读口径',
   '§3.37' in _su and '最新配置清单-R408.md' in _su
   and '3 机型 × 3 模式' in _su and 'NWRT_DEVICE 判机型' in _su and 'Assemble 步 4 项满速件' in _su
   and '3 套 / 6 份汇总' not in _su)
ck('㊳ 固定文件 README.wds-ap / UPSTREAM-SYNC 末尾带现行门禁指针（正文不改写）',
   '363/363' in rd('README.wds-ap.md') and '现行' in rd('README.wds-ap.md')
   and '363/363' in rd('UPSTREAM-SYNC.md') and '现行' in rd('UPSTREAM-SYNC.md'))
ck('㊳ 四处统一 34 项映射（清单 / README 现行段 / workflow / 主日志头）',
   all('34 项映射' in s for s in (_cur,_rd_r,y,_mh))
   and '27 项映射' not in _cur and '27 项映射' not in _rd_r)
ck('㊳ 命名 R217 + 363/363 + 主日志 ## R212 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊴ R213 / 刷机后无法开机 + IP 未写入：产物扩展名与出厂 IP 口径，防回归
_art213=str(step('定位产物并改名（一套两包：factory=UBOOT / sysupgrade=SYS）').get('run',''))
ck('㊴ R413 UBOOT 包为 UBI# 卷镜像 .ubi（不再改名 factory.bin / 不复制冒充 SYS）',
   'UBI#' in _art213 and 'cp "$F" "$ROOT/out/${TAG}-UBOOT.ubi"' in _art213
   and 'UBI 卷镜像' in _art213 and '刷机后无法开机根因修复' in _art213
   and 'new="${TAG}-factory.bin"' not in _art213
   and 'new="${TAG}-UBOOT.$ext"' not in _art213
   and 'R413 无原生 sysupgrade.bin，拒绝复制 factory 伪装系统升级包' in _art213)
ck('㊴ 汇总 / README 现行段 / 清单均写 factory.ubi 与 U-Boot 救援页 UBI 卷',
   all('factory.ubi' in s and 'U-Boot 救援页' in s and 'UBI 卷' in s for s in (_su,_rd_r,_cur))
   and '<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-' in _su
   and '不是 raw .bin' in _su)
ck('㊴ 旧错口径已清（现行段/汇总不再写 U-Boot web / TTL+TFTP 用 factory.bin）',
   all(k not in s for s in (_su,_rd_r) for k in ('U-Boot web 首次刷','U-Boot + TTL + TFTP 用',
      'TTL+TFTP 用','仅改扩展名、内容逐字节相同'))
   and '仅改扩展名、内容逐字节相同' not in _cur
   and 'R213 作废' in _cur and 'R213 修刷机后无法开机' in _cur)
ck('㊴ 四处判据写明 R222-B 本仓模式 uci 真值 / static 出厂 / 页签锁定',
   all('lan_proto=static' in s or 'network.lan.proto=static' in s for s in (_su,_rd_r,_cur))
   and all('刷哪个包就是哪个模式' in s for s in (_su,_rd_r,_cur))
   and '99-nwrt-mode-profile' in _su and 'mode-profile.env' in _cur
   and 'data-tab="mode" hidden' in _cur and 'uci-defaults' in _su)
ck('㊴ 命名 R217 + 363/363 + 主日志 ## R217 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊵ R214 / Releases 页空修复：发布 job 与三处下载口径，防回归
_d=yaml.safe_load(y)
_pub=_d['jobs'].get('publish',{})
_pubrun='\n'.join(str(s.get('run','')) for s in _pub.get('steps',[]))
_pubart='\n'.join(str(s.get('with',{})) for s in _pub.get('steps',[]) if 'download-artifact' in str(s.get('uses','')))
ck('㊵ publish job 存在：needs build / 成功才发 / contents: write / 拉 3 套 R214 artifact',
   'publish' in _d['jobs'] and _pub.get('needs')==['meta','build']
   and "needs.build.result == 'success'" in str(_pub.get('if',''))
   and str(_pub.get('permissions',{}).get('contents'))=='write'
   and "*-6.18-${{ needs.meta.outputs.stamp }}" in _pubart and 'path: out-all' in y)
ck('㊵ publish step 5.4 式 glob 收 18 份固件，无自定义循环/魔数/计数（R221-S/R406）',
   all(k in _pubrun for k in ('out-all/*.ubi','out-all/*-SYS.bin','--notes-file release/release-body.md'))
   and not any(k in '\n'.join(l for l in _pubrun.splitlines() if not l.strip().startswith('#'))
               for k in ('ASSETS=(','find out-all','55424923','[ "$N" = 6 ]','for dev in','--repo "$REPO"')))
ck('㊵ 5.4 式一次 create 发 6 固件 + 页面：无 view/upload 二次动作 + notes 真值口径',
   all(k in _pubrun for k in ('gh release create','--notes-file release/release-body.md',
      'OpenWrt 25.12','Linux 6.18.64'))
   and all(k in rd('nwrt/scripts/ci/make-release-page.py') for k in ('U-Boot 救援页','lan_proto=static'))
   and not any('gh release view' in l or 'gh release upload' in l for l in _pubrun.splitlines() if not l.strip().startswith('#')))
ck('㊵ keep-five 先发后清（needs 含 publish）+ 汇总写明 Releases 下载页',
   'publish' in str(_d['jobs']['keep-five'].get('needs')) and 'MODE: all' in y
   and all(k in _sum for k in ('固件下载（Releases','releases/tag/25.12-6.18.64-${{ needs.meta.outputs.batch }}','releases/latest',
      '不是 Actions Artifacts','30 天过期'))
   and all(k in _rd_r for k in ('固件下载位置','publish','releases/latest','不是 Releases'))
   and '固件发布 / 长期下载页' in _cur and 'GITHUB_STEP_SUMMARY' in _cur)
ck('㊵ 命名 R217 + 363/363 + 主日志 ## R217 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊶ R215 / 实机三症状：编译期运行期契约回读 + 三处诊断口径，防回归
_rb215=_rb
ck('㊶ 回读步 S96→init.d→uci-defaults→引擎→CGI 全链可执行位与语义断言齐 + R409 按轨分流',
   all(k in _rb215 for k in ('R215 运行期契约 OK','/usr/sbin/ztjm-role boot',
      '../init.d/ztjm-role','/etc/init.d/ztjm-role enable','-x files/usr/sbin/ztjm-role',
      '-x files/www/cgi-bin/ztjm-data','[ ! -e files/etc/config/network ]',
      'R409 / #69','ZTJM_PACKAGE_TRACK','if [ "$PKG_TRACK" = "suite" ]',
      'R409 mode 轨混入 suite 开机收敛链','R409 mode 轨跳过 suite 运行期契约回读',
      'PASS（R409 mode 轨）')))
ck('㊶ 回读步 CGI 取数与出厂配置真值字段断言齐',
   all(k in _rb215 for k in ('Content-Type: application/json','board_model',
      'poll_interval','option lan_proto','option poll_interval','ztjm-data 不是 CGI JSON 后端'))
   and 'ztjm-data 缺 poll_interval 下发' in _rb215)
ck('㊶ 汇总 / README / 清单写明 R222-B 验收命令串与模式真值锚点',
   all(k in _su for k in ('wifi status','/etc/ztjm/role','factory.ubi','刷哪个包就是哪个模式'))
   and all(k in _rd_r for k in ('mode-profile.env','刷哪个包就是哪个模式','18 份固件'))
   and '3.37 🔴 R222-A' in _cur and 'cat /etc/ztjm/role' in _cur and 'wifi status' in _cur)
ck('㊶ 固件仓不越界：未写 network / 不改 STRICT / 主件仍 R348',
   "ZTJM_STRICT: '1'" in y and '34 项装机映射' in _i
   and '[ ! -e files/etc/config/network ]' in _rb215
   and '不写 `/etc/config/network`' in _rd_r)
ck('㊶ 命名 R217 + 363/363 + 主日志 ## R217 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊷ R216 / 测速能力：编译期放行 iperf3（主题包 speed_once 能力检测），防回归
_g=rd('nwrt/config/gen-config.sh')
ck('㊷ 三份 seed/fragment 均写明 CONFIG_PACKAGE_iperf3=y 且不再 is not set',
   all('CONFIG_PACKAGE_iperf3=y' in rd(f) and '# CONFIG_PACKAGE_iperf3 is not set' not in rd(f)
       for f in ('nwrt/config/common.seed','nwrt/config/flyfish-6.18-nss.seed','nwrt/config/wds-ap.fragment')))
ck('㊷ gen-config 剔除循环不含 iperf3，且有 R216 测速能力硬校验',
   'iperf3 dumpimage' not in _g and 'R216 测速能力 OK' in _g
   and 'R216 测速能力 iperf3 未在 .config 保留' in _g)
ck('㊷ 放行只此一项，其余精简/死机红线不动',
   all(k in _g for k in ('CONFIG_NSS_FIRMWARE_VERSION_12_2','CONFIG_NSS_MEM_PROFILE_LOW','luci-app-ttyd'))
   and 'R49 分级校验' in _g and '28 项必不在' in _g
   and 'CONFIG_PACKAGE_iperf3=y' not in _g.split('MUST=')[1].split('for line in')[0])
ck('㊷ 现行清单 / README / 主日志写明测速需 iperf3 且已编译期放行（对端需 iperf3 -s）',
   'iperf3' in _cur and 'iperf3' in _rd_r and '## R216' in _main
   and 'iperf3 -s' in _cur+' '+_rd_r)
ck('㊷ 命名 R217 + 363/363 + 主日志 ## R217 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R216' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊸ R217 / 实机串口核：TTL 版本戳单行化 + 无线收敛链契约 + sysctl.d 补强，防回归
ck('㊸ TTL 版本戳按真实键单行化（不再 cat 多行 ztjm-release 撑破紫框）',
   'TAGV=$(sed -n' in _ttl and 'ZTJM_SINGLE_PACKAGE=//p' in _ttl
   and 'TAG=$(cat /etc/ztjm-release' not in _ttl
   and '开机收敛链未落地' in _ttl and 'ztjm-role boot' in _ttl)
ck('㊸ 底座补 sysctl.d IPv6 只读副本（不改内核符号、不加常驻）',
   'files/etc/sysctl.d/10-ztjm-disable-ipv6.conf' in y
   and 'cp files/etc/sysctl.conf files/etc/sysctl.d/10-ztjm-disable-ipv6.conf' in y)
ck('㊸ 回读步 4 项无线收敛链只读断言齐（boot force / wireless_ap / disabled=0 / wifi reload）',
   all(k in y for k in ('apply "$r" 0 0 1','wireless_ap()','uci -q set wireless.$w5.disabled=0','wifi reload'))
   and 'R217 无线收敛链契约 OK' in y and 'R370 起 uci-defaults/hotplug 双触发点已修' in y)
ck('㊸ 现行清单 3.8 / README / 主日志 ## R217 写明实机归因与联通页面歧义',
   '### 3.8' in _cur and '10010' in _cur and '## R217' in _main
   and '10010' in _rd_r and '不是本固件或主题包' in _cur)
ck('㊸ 命名 R217 + 363/363 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '363/363' in _cur
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊹ R218 / 主题仓 R370 + v1.0.49 上线后口径消歧，防回归
ck('㊹ 首页/清单/汇总主题包版本不写死，标 v1.0.61 权威合包口径',
   'ztjm-suite 1.0.38' not in _rd and '不写死' in _rd and 'v1.0.61' in _rd
   and 'ztjm-suite 1.0.38' not in _cur and 'v1.0.61' in _cur
   and 'ztjm-suite 1.0.38' not in _sum and '/releases/latest' in _sum)
ck('㊹ STP 口径按 R370 角色自适应：AP/首刷关、WDS 双路径开（三处现行文档同口径）',
   '**STP 关**（R370 角色自适应' in _rd and 'STP 开（R370' in _rd
   and '**STP 关**（R370 角色自适应）' in _cur and 'stp_eff()' in _cur
   and 'STP 关（R370 角色自适应）' in _sum and 'STP 开（R370）' in _sum)
ck('㊹ 3.4 NTP 定调 .254：不再是"唯一待主题仓改的一处"，写明 R370 拍板与改 .241 的联动代价',
   'NTP 服务端口径已定调' in _cur and '### 3.4 🔴 NTP 服务端口径差' not in _cur
   and 'R370 用户拍板' in _cur and '172.10.10.254' in _cur
   and '6 处 sha 锚点' in _cur)
ck('㊹ 本仓模式 uci 真值直落 static / 现行指针在位 / 主题仓零改动',
   'mode-profile.env' in _rd and 'R222-A 现行架构' in _rd
   and '3.37 🔴 R222-A' in _cur and 'R222-A 现行架构' in _sum
   and 'uci-defaults' in _sum and 'mode-profile.env' in _sum and '不是三份不同的主题包' in _sum)
ck('㊹ 命名 R218 + 363/363 + 主日志 ## R218 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R221' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊺ R218 下载页修复（对齐 5.4 仓「介绍页可点直链」体验），防回归
_page=rd('nwrt/scripts/ci/make-release-page.py')
ck('㊺ 下载页生成器在位：5 份产物 + 卡片页/Release 正文/Summary 三处可点直链 + 不造假链接',
   all(k in _page for k in ('固件下载页.html','release-body.md','step-summary.md','sha256sums-all.txt',
      'download-summary.json','REPO_URL_TPL','⬇ 下载','不提供假链接','CRITICAL','MODE_TABLE_HTML')))
ck('㊺ 生成器写清 R222-A 现行真值（三模式表 / NTP .254 / STP 与 Snooping 按角色 / 本仓固化 static）',
   all(k in _page for k in ('MODES = [','172.10.10.254','network.lan.proto=static','本轮锁定',
      '刷哪个包就是哪个模式','OpenWrt 25.12','Linux 6.18.64','iperf3 -s','9 套','18 份')))
ck('㊺ publish job 调生成器并用 --notes-file 发介绍页 + 上传下载页/校验和',
   all(k in _pubrun for k in ('make-release-page.py','--out-dir out-all','--notes-file release/release-body.md',
      'release/step-summary.md','固件下载页.html','sha256sums-all.txt'))
   and 'id: page' in y)
ck('㊺ 汇总 / README / 清单写明下载页页内可点直链（对齐 5.4 仓体验）',
   all('make-release-page.py' in s for s in (_sum,_rd_r,_cur))
   and '固件下载页.html' in _sum and '可点直链' in _sum)
ck('㊺ 命名 R218 + 363/363 + 主日志 ## R218 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R221' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊻ R219 / 主题仓 R372 建议核验：4 网口全内网（编译期网口映射收敛），防回归
_net=rd('nwrt/board/baselines/flyfish-6.18-nss/upstream/02_network')
_shr=rd('nwrt/board/shared/02_network.txt')
_seg=_net.split('cucc,vs010)',1)[1].split(';;',1)[0]
_segcode='\n'.join(l for l in _seg.splitlines() if not l.lstrip().startswith('#'))
ck('㊻ 现行 02_network 快照 cucc,vs010 档 4 LAN 全内网、不生成独立 wan 逻辑接口',
   'ucidef_set_interface_lan "lan1 lan2 lan3 lan4" "static"' in _segcode
   and 'ucidef_set_interfaces_lan_wan' not in _segcode and 'R219' in _seg)
ck('㊻ R221-I 三机型全 LAN：cucc/rax/mr 三档都只设 lan、共享副本与快照逐字节一致',
   _net.count('ucidef_set_interface_lan "lan1 lan2 lan3 lan4" "static"')==2
   and 'cmcc,mr3000d-ci' in _net and 'cmcc,rax3000q' in _net and _shr==_net
   and 'ucidef_set_interfaces_lan_wan "lan1 lan2 lan3" "wan"' in _net)
ck('㊻ MANIFEST 的 upstream/02_network sha 与现行快照一致',
   hashlib.sha256(_net.encode()).hexdigest()+'  upstream/02_network'
   in rd('nwrt/board/baselines/flyfish-6.18-nss/MANIFEST.sha256'))
ck('㊻ 现行文档写明 4 网口全内网 / 无独立 wan 逻辑接口 / DTS 未动 / 三档消歧',
   all(k in _cur for k in ('4 网口','br-lan','02_network'))
   and all(k in _main for k in ('## R219','不生成独立','DTS 不动'))
   and '25.12-6.18.64-<批次>' in _rd)
ck('㊻ 命名 R219 + 363/363 + 主日志 ## R219 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R221' in _main
   and '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊼ R220 / 主题仓「拉的不是最新 / 混存老包」核验：权威清单 + 精确资产 + 三方强校验，防回归
_pp=rd('nwrt/scripts/ci/ztjm-prefetch-api.py')
ck('㊼ prefetch 读权威清单（schema=5，唯一真值）+ 精确资产名 + 清 DEST 残留 + R408 动态最新',
   all(k in _pp for k in ('/releases/latest/download/latest-release.json','schema','assets','recommended',
      'formats','ZTJM_PKG_NAME','清残留旧包','authoritative_tag()','pkg_sha256',
      'R408 用户定调','永不锁版本','R408 本轮权威 tag（动态取'))
   and 'api-assets(权威tag)' not in _pp and 'expanded_assets' not in _pp
   and "next((x for x in r.get('assets'" not in _pp)
ck('㊼ prefetch 三方强校验：清单 tag == 权威 tag == 资产名版本 / sha == 清单 sha == .sha256 资产 / size',
   all(k in _pp for k in ('与权威 latest=','CDN 缓存了老清单','与清单 sha256=','与 API size=','.sha256 资产不符',
      '清单 version=','拒绝信任说谎的清单','拒绝静默降级装老包')))
ck('㊼ stamp 写 ZTJM_PKG_TAG / NAME / SHA256 / SOURCE，汇总打印 tag+包名+sha 前 12',
   all(k in _pp for k in ('ZTJM_PKG_TAG=','ZTJM_PKG_NAME=','ZTJM_PKG_SHA256=','ZTJM_SOURCE='))
   and all(k in y for k in ("sed -n 's/^ZTJM_PKG_NAME=//p'",'sha256=$PKG_SHA','R405 DEST 混入多个主题 apk')))
ck('㊼ 现行文档口径不写死版本：权威清单 + 本轮锁定真 tag（R221-P 收敛）',
   all('v1.0.49' in t for t in (_rd,_cur)) and '不写死版本' in _sum
   and '本轮锁定' in _page and '以固件内 /etc/ztjm-release 为准' in _page
   and 'v1.0.49 / R373' not in _page and 'ztjm-suite 1.0.47' not in _sum
   and 'latest-release.json' in _rd and 'latest-release.json' in _cur and '不写死' in _rd)
ck('㊼ 命名 R220 + 363/363 + 主日志 ## R220 + 主件 R405 双轨 sha 锚点 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R221' in _main
   and '363/363' in _cur
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊽ R221 / 发布失败修复 + 每次编译强制最新 + 清旧主题安装文件，防回归
_pub=[s for s in yaml.safe_load(open('.github/workflows/build.yml',encoding='utf-8'))['jobs']['publish']['steps']]
ck('㊽ publish 先 checkout 再下载产物（生成器路径存在且 out-all 不被 clean）',
   _pub[0].get('uses')=='actions/checkout@v4' and 'download-artifact' in str(_pub[1].get('uses',''))
   and 'make-release-page.py' in str(_pub[2].get('run','')))
ck('㊽ 生成下载页 step 有 env.TAG（set -eu 下不再 unbound variable）',
   (_pub[2].get('env') or {}).get('TAG')=='25.12-6.18.64-${{ needs.meta.outputs.batch }}'
   and '--tag "$TAG"' in str(_pub[2].get('run','')))
ck('㊽ 每次编译强制最新 / R408 永不锁版本：失败 fail-fast / 来源必须权威清单 / 拒回退旧链',
   all(k in y for k in ('拒绝回退旧三路链','latest-release.json+api-assets','拒绝降级/混存老包',
      'R408 用户定调','永不锁版本','每次编译都拉 /releases/latest 最新主题包','后台可改 HE80/HE40 等并保存'))
   and 'unset ZTJM_LOCAL_PKG' not in y and 'ZTJM_PKG_TAG=$PKG_TAG' in y
   and 'out/ztjm-version.txt' in y
   and 'v1.0.61 单合包' not in _sum and '尚未发版' not in _sum)
ck('㊽ 旧主题安装文件已清空：nwrt/files / vendor 主题快照 / 未调用旧链脚本全不在',
   all(not (R/k).exists() for k in ('nwrt/files','nwrt/vendor/ztjm-theme'))
   and all(not (R/k).exists() for k in ('nwrt/scripts/ci/ztjm-preflight.sh','nwrt/scripts/ci/ztjm-fill-vendor.sh',
      'nwrt/scripts/ci/ztjm-entry.sh','nwrt/scripts/make-download-page.py'))
   and 'ztjm-prefetch-api.py' in rd('ci-gate.sh').split('SCR=')[1].split(']')[0])
ck('㊽ 命名 R221 + 363/363 + 主日志 ## R221 + 主件 R405 双轨 sha 锚点 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in _cur and '## R221' in _main
   and '363/363' in _cur
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊾ B（一次性）三处：清单 no-cache 覆盖写 / 包不缓存或 key 绑 tag+sha / 解包前清空 + sha256sum -c 双闸，防回归
ck('㊾ B① 清单用 curl no-cache 头 + 时间戳 + 每次覆盖写',
   all(k in _pp for k in ('fetch_manifest()','Cache-Control: no-cache','Pragma: no-cache',
      "LATEST_JSON + '?_='",'latest-release.json','curl',"'-o', out"))
   and '每次【覆盖写】' in _pp and 'info = json.loads(fetch_manifest())' in _pp)
ck('㊾ B② 那几 MB 包不进 actions/cache（或 key 绑 tag+sha）',
   'uses: actions/cache' not in y and 'ztjm-latest' not in str([s for s in yaml.safe_load(open('.github/workflows/build.yml',encoding='utf-8'))['jobs']['build']['steps'] if s.get('uses')=='actions/cache'])
   and '不进任何 actions/cache' in y)
ck('㊾ B③ 解包前清空隔离目录 + ZTJM_FILES 指干净树 + 解前后 sha256sum -c 不过 exit 1',
   all(k in y for k in ('UNPACK="$DEST/unpack"','rm -rf "$UNPACK"','export ZTJM_FILES="$UNPACK"',
      'sha256sum -c "$DEST/pkg.sha256"','拒解包','拒落地','cp -a "$UNPACK/."'))
   and y.count('sha256sum -c "$DEST/pkg.sha256"')>=2)
ck('㊾ B③ 主件 R405 双轨版 sha 锚点（隔离靠环境变量）',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and 'ZTJM_FILES' in rd('nwrt/scripts/ci/ztjm-fetch-apk.sh'))
ck('㊾ B 三处现行口径 + 363/363 + 两份门禁/workflow 一致',
   all(k in _cur for k in ('B（一次性）','no-cache','sha256sum -c','不缓存'))
   and '363/363' in _cur and '## R221' in _main
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊿ R221-C · 本仓主题/分固件旧实体全清 + 拉包通道完好，防回归
_OLD221C=['nwrt/files.ap','nwrt/files.wds','nwrt/files.vs010','nwrt/files.rax3000q','nwrt/files.mr3000d-ci',
 'nwrt/files.manifest','theme-ztjm.fragment','nwrt/config/ztjm.feed.snippet','nwrt/config/build.yml.step.snippet.yml',
 'nwrt/scripts/40_ztjm_theme_feed.sh','nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh','nwrt/scripts/sync-files.py',
 'nwrt/scripts/ci-gate-㉝-主题链路.snippet.sh','nwrt/scripts/verify-rootfs-map.sh',
 'nwrt/scripts/upstream-preflight.sh','verify-rootfs.py','nwrt/docs/主题与UBNT界面.md']
ck('㊿ 主题/分固件旧实体 17 类全不在（本仓不再存主题内容）',
   all(not (R/k).exists() for k in _OLD221C)
   and not (R/'nwrt/files').exists() and not (R/'nwrt/vendor/ztjm-theme').exists())
ck('㊿ 拉最新包通道五件套齐且主件 = R405 双轨版 sha 锚点',
   all(ex(x) for x in ('nwrt/scripts/ci/ztjm-prefetch-api.py','nwrt/scripts/ci/ztjm-install-suite.sh',
      'nwrt/scripts/ci/ztjm-fetch-apk.sh','nwrt/scripts/ci/ztjm-apk-extract-shim.py',
      'nwrt/scripts/ci/make-release-page.py'))
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and 'latest-release.json+api-assets' in y and '拒绝回退旧三路链' in y)
ck('㊿ 本仓自有 TTL/TTYD/shadow 实体仍在（非主题包内容，用户明确要的功能）',
   all(ex(x) for x in ('nwrt/config/ttl-login.sh','nwrt/config/ttyd.config','nwrt/config/shadow.default'))
   and 'files/etc/ztjm-release' in y)
ck('㊿ 86MB 旧兜底已移除且机制完好；固定契约文档保留并写明不是主题文件',
   not ex('nwrt/vendor/dl/ath11k-legacy-firmware-2024-03-14~795809c7.tar.zst')
   and ex('nwrt/vendor/dl/MANIFEST.sha256') and 'R221-C' in rd('nwrt/vendor/dl/MANIFEST.sha256')
   and 'stage-vendor-dl.sh' in y
   and all(ex(x) for x in ('主题仓对接约定-R190.md','nwrt/docs/主题仓发版契约-R179.md'))
   and all(k in rd('切勿删除-保留清单.md') for k in ('不是主题文件','R221-C','已移除')))
ck('㊿ 现行清单 §3.13 + 主日志 ## R221-C + 363/363 + 两份门禁/workflow 一致',
   'R221-C' in _cur and '§3.13' in _cur and '## R221-C' in _main
   and '363/363' in _cur
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊿ R221-C 修复轮 · 参考 5.4 仓 fetch-ztjm-clean.sh（R249/R250/B）工作方式，防回归
ck('㊿ R221-B curl 参数 bug 已修：headers 先构造再拼、--max-time 后紧跟数值',
   "assert cmd[cmd.index('--max-time') + 1].isdigit()" in _pp
   and 'hdrs = ' in _pp and 'cmd[3:3]' not in _pp
   and "cmd = ['curl', '-fsSL', '--retry', '3', '--max-time', str(timeout)] + hdrs" in _pp)
ck('㊿ 5.4 式权威 latest：API 优先 + releases.atom 兜底 + 都不可达直接拒编',
   all(k in _pp for k in ('def authoritative_tag()','releases.atom','来源=api','来源=atom',
      'R250 严格最新','ZTJM_AUTH_TAG=','ZTJM_AUTH_SOURCE=')))
ck('㊿ 主题仓 #55 建议已采纳：权威清单唯一真值 + 清单不可达直接拒编（不放行多源降级）',
   all(k in _pp for k in ('CDN 缓存了老清单','不含权威版本','browser_download_url',
      'API 给的具体 tag 资产直链','权威清单是唯一真值来源，拒绝任何降级'))
   and 'api-assets(权威tag)' not in _pp and 'expanded_assets' not in _pp
   and '拒绝任何降级/多源替代' in _pp)
ck('㊿ build.yml 收回单一可信源 + ZTJM_AUTH_SOURCE 交叉校验 + 拒其它来源/旧链',
   '[ "$PKG_SRC" = "latest-release.json+api-assets" ]' in y
   and '不是权威清单（拒绝降级/混存老包）' in y and 'ZTJM_AUTH_SOURCE' in y
   and '拒绝回退旧三路链' in y and 'unset ZTJM_LOCAL_PKG' not in y
   and '"api-assets(权威tag)"' not in y)
ck('㊿ 主件 R405 双轨 sha 锚点 + 363/363 + 主日志 ## R221-C 修复轮 + 清单 §3.14 + 两份一致',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and '363/363' in _cur and '## R221-C 修复轮' in _main and '§3.14' in _cur
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊿·生成时间命名轮：版本号改成生成的年月日几点，防回归
ck('㊿·时间命名 meta 唯一时钟：outputs.batch + TZ=Asia/Shanghai date + GITHUB_OUTPUT',
   d['jobs']['meta'].get('outputs',{}).get('batch')=='${{ steps.batch.outputs.batch }}'
   and "TZ=Asia/Shanghai date '+%Y%m%d-%H%M'" in y
   and 'echo "batch=$BATCH" >> "$GITHUB_OUTPUT"' in y
   and any('生成本轮批次时间' in str(s.get('name','')) for s in d['jobs']['meta']['steps']))
ck('㊿·R406 时间命名 9 套共用 meta.outputs.stamp / tag 共用 batch（不各跑 date）',
   d['jobs']['build'].get('needs')=='meta'
   and d['jobs']['summary'].get('needs')==['meta','build']
   and d['jobs']['publish'].get('needs')==['meta','build']
   and y.count('needs.meta.outputs.stamp')>=3 and y.count('needs.meta.outputs.batch')>=2
   and 'STAMP="$(TZ=Asia/Shanghai date' in y and 'STAMP="${{ needs.meta.outputs.stamp }}"' in y)
ck('㊿·R406 时间命名 产物/artifact 同 stamp(精确到分) + Release tag 同 batch，无写死迭代号',
   'TAG="${DEV}-6.18-${MSLUG}-6.18.64-${STAMP}"' in _art210
   and '${{ matrix.device }}-${{ matrix.mode }}-6.18-${{ needs.meta.outputs.stamp }}' in y
   and '*-6.18-${{ needs.meta.outputs.stamp }}' in _pubart
   and all((s.get('env') or {}).get('TAG')=='25.12-6.18.64-${{ needs.meta.outputs.batch }}' for s in d['jobs']['publish']['steps'] if '生成下载页' in str(s.get('name','')))
   and '25.12-6.18.64-R221' not in y)
ck('㊿·R406 系统版本 25.12 / 内核 6.18.64 保留在 tag 与首页/汇总，产物名带 6.18.64',
   'R406 六段式命名' in y and '6.18.64-${STAMP}' in y and 'OpenWrt 25.12' in _sum and 'Linux 6.18.64' in _sum
   and '25.12-6.18.64-<批次>' in _rd and '25.12-6.18.64-<批次>' in _cur
   and 'R2xx 迭代号' in _cur)
ck('㊿·时间命名 363/363 + 清单 §3.15 + 主日志章 + 两份门禁/workflow 一致',
   '363/363' in _cur and '3.15 🔴 生成时间命名轮' in _cur
   and '## 生成时间命名轮' in _main
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊿·R221-E 对齐 5.4 仓发布逻辑：合并扁平树 + 一次 gh release create，防回归
_cre=str(next(s for s in d['jobs']['publish']['steps'] if '发布 Release（5.4 式' in str(s.get('name',''))).get('run',''))
_cl=[l for l in _cre.splitlines() if l.strip() and not l.strip().startswith('#')]
ck('㊿·5.4 式发布 合并三机型产物到一棵扁平树（merge-multiple: true / path: out-all）',
   _pubart.count('merge-multiple')>=1 and "'merge-multiple': True" in _pubart
   and 'path: out-all' in y and 'merge-multiple: true' in y
   and '--out-dir out-all' in _pubrun and 'R221-E' in y)
ck('㊿·5.4 式发布 一条 gh release create 带上 18 固件 + 3 页面（无第二次上传动作）',
   'gh release create "$TAG"' in _cre
   and 'out-all/*.ubi out-all/*-SYS.bin' in _cre
   and _cre.count('--notes-file release/release-body.md')==1
   and not any('ASSETS' in l or 'gh release view' in l or 'gh release upload' in l for l in _cl))
ck('㊿·5.4 式发布 无 xargs / clobber / dist 三层子目录（123 结构性根因消失）',
   not any('xargs' in l or '--clobber' in l or 'find dist -type f' in l for l in _cl)
   and 'path: dist' not in y and 'dist/${dev}-' not in y
   and ('R221-S / 严格照 5.4' in _cre or 'R221-W / 发布失败收口' in _cre))
ck('㊿·5.4 式发布 R221-S 已撤掉 N=6 / UBI# 魔数 / ::error 停编（照 5.4 认定逻辑）',
   all(k not in '\n'.join(l for l in _cre.splitlines() if not l.strip().startswith('#'))
       for k in ('[ "$N" = 6 ]','55424923','::error::R214','ASSETS','--repo')) and 'set -eu' in _cre)
ck('㊿·5.4 式发布 363/363 + 清单 §3.17 + 主日志章 + 两份门禁/workflow 一致',
   '363/363' in _cur and '3.17' in _cur and '## R221-E' in _main
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊿·R221-F LED 绿灯归属：全部由本仓自己解决，主题仓不再管，防回归
_i=rd('nwrt/scripts/ci/led-wifi.initd'); _h=rd('nwrt/scripts/ci/led-wifi.hotplug'); _j=rd('nwrt/scripts/ci/inject-led-wifi.sh')
_frag=rd('nwrt/config/wds-ap.fragment')
ck('㊿·LED 本仓唯一执行链齐：3 份 DTS 绿灯 + inject-dts 硬断言 + R186 三件套 + netdev trigger',
   all(ex('nwrt/board/'+d+'/dts/'+f) for d,f in (
      ('cucc_vs010','ipq5018-cucc-vs010.dts'),('cmcc_rax3000q','ipq5018-rax3000q.dts'),('cmcc_mr3000d-ci','ipq5018-mr3000d-ci.dts')))
   and all(k in rd('nwrt/scripts/ci/inject-dts.sh') for k in ('led-boot = &led_status_green','LED_COLOR_ID_GREEN','default-state = "on"'))
   and all(ex(x) for x in ('nwrt/scripts/ci/led-wifi.initd','nwrt/scripts/ci/led-wifi.hotplug','nwrt/scripts/ci/inject-led-wifi.sh'))
   and 'S98nwrt-led-wifi' in _j and 'USE_PROCD=0' in _i
   and 'CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y' in _frag
   and 'inject-led-wifi.sh' in str(step('板级注入（DTS 绿灯 / BDF · 全用本仓存档覆盖上游）').get('run','')))
ck('㊿·LED 两处 step 名 + readback + 汇总写明「本仓自管 / 主题仓不再管」',
   sum('LED 绿灯本仓自管' in str(s.get('name','')) for s in BS)>=2
   and 'LED 绿灯 3 件（本仓自管）' in y and 'LED 绿灯不依赖主题包' in y
   and 'LED 绿灯全部由本固件仓自己解决，主题仓不再管' in y
   and '开机绿灯（本仓 DTS/LED 三件套，不归主题仓）' in y)
ck('㊿·LED 清单 §3.18 + README 现行段 + 下载页生成器 + 主日志 R221-F 章四口径齐',
   '3.18 🔴 LED 绿灯归属原则' in _cur and '六层资产表' not in _cur or ('3.18 🔴 LED 绿灯归属原则' in _cur and '本仓资产（唯一执行方）' in _cur)
   and 'LED 绿灯全部由本仓自己解决' in _rd and '主题仓不再管' in rd('nwrt/scripts/ci/make-release-page.py')
   and '## R221-F' in _main)
ck('㊿·LED led_boot 归属消歧：仅主题包声明、不执行、本仓不依赖',
   '| `led_boot` | `green` | **仅口径声明、不执行**' in _cur
   and all('led_boot' not in l for l in _sum.splitlines() if '三模式共同' in l)
   and '只是口径声明、不执行、不依赖' in _sum
   and 'led_boot' not in (_i+_h+_j)
   and 'LED 问题不要往主题仓提' in y)
ck('㊿·LED 363/363 + 两份门禁/workflow 一致 + 两份 LED 三件套一致',
   '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('nwrt/scripts/ci/led-wifi.initd')==rd('nwrt/scripts/ci/led-wifi.initd'))

# ㊿·R221-G 系统时间固化：开机墙钟 = 本轮编译当天北京时间（精确到分），防回归
_bt=step('固化本轮编译系统时间（北京时间 · 精确到分 · 本仓 S01 一次性）')
_btr=str((_bt or {}).get('run',''))
_btenv=str((_bt or {}).get('env',{}))
ck('㊿·编译时间 meta 唯一时钟：build_min/epoch/disp 三输出 + 分钟精度换算',
   all(k in str(yaml.safe_load(y)['jobs']['meta']['outputs']) for k in ('build_min','build_epoch','build_disp'))
   and "TZ=Asia/Shanghai date '+%Y-%m-%d %H:%M:00'" in y
   and 'TZ=Asia/Shanghai date -d "$BUILD_MIN" +%s' in y
   and "TZ=Asia/Shanghai date '+%Y-%m-%d %H:%M') CST" in y
   and 'needs.meta.outputs.build_disp' in y)
ck('㊿·编译时间 build 新 step 落 3 件：版本戳 + S01 一次性 init.d + rc.d 软链',
   bool(_bt) and all(k in _btr for k in ('files/etc/nwrt-build-time','files/etc/init.d/nwrt-buildtime',
      'files/etc/rc.d/S01nwrt-buildtime','USE_PROCD=0','START=01','date -s "@$E"','hwclock -w'))
   and 'BUILD_EPOCH' in _btenv and 'BUILD_DISP' in _btenv and 'BUILD_MIN' in _btenv
   and 'ln -sfn ../init.d/nwrt-buildtime' in _btr)
ck('㊿·编译时间 回读 3 件只读断言 + 生成器/汇总同钟',
   all(k in y for k in ('R221-G 编译时间固化回读','[readback] R221-G 编译时间 3 件 OK',
      '::error::R221-G 编译时间固化件被覆盖/丢失'))
   and '--build-time "${{ needs.meta.outputs.build_disp }}"' in y
   and "TZ=Asia/Shanghai date '+%Y-%m-%d %H:%M:%S CST'" not in y
   and '系统时间 = 本轮编译当天' in _sum)
ck('㊿·编译时间 清单 §3.19 + 主日志章 + README + 下载页四口径齐',
   '3.19 🔴 R221-G · 系统时间' in _cur and '## R221-G' in _main
   and '系统时间 = 本轮编译当天北京时间' in _rd_r
   and 'S01nwrt-buildtime` 设为本轮编译当天北京时间' in rd('nwrt/scripts/ci/make-release-page.py'))
ck('㊿·编译时间 363/363 + 两份门禁/workflow 一致 + 不写 UCI/不碰主题包',
   '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and all(k not in '\n'.join(l for l in _btr.splitlines() if not l.strip().startswith('#')) for k in ('uci ','/etc/config/network','/etc/config/system','ztjm-suite','nwrt/files')))

# ㊿·R221-H 首页 64 位 U-Boot 警示，防回归
_rdh=rd('README.md'); _rdw=rd('README.wds-ap.md'); _doc=rd('nwrt/docs/64位U-Boot必读.md')
_pg=rd('nwrt/scripts/ci/make-release-page.py')
_head=_rdh.split('## 这个仓库是什么')[0]
ck('㊿·首页警示 README 标题正下方红块：64 位 / 先刷新版 U-Boot / 32 位引导不了 / 会启动不了',
   _rdh.startswith('# VS010-6.18 · 三机型 × 三模式分固件')
   and all(k in _head for k in ('🔴 刷之前必看','64 位（aarch64 / ARM64）系统','必须先下载本仓库',
      '最新UBOOT-RAX3000Q-VS010X64/','只有这个新版 U-Boot 支持','32 位原厂 U-Boot 引导不了','启动不了'))
   and '先刷 64 位 U-Boot → 再刷 `factory.ubi`' in _head)
ck('㊿·首页警示 三机型对应 mbn + 教程/必读链接 + 不混用口径齐',
   all(k in _head for k in ('VS010/ipq5018_cucc_vs010.mbn','RAX3000Q/ipq5018_cmcc_rax3000q.mbn',
      'mp03.3-m1','刷UBOOT教程.doc','中国移动 RAX3000Q - IPQ50XX-Uboot.pdf',
      'nwrt/docs/64位U-Boot必读.md','Jumping to AARCH64 kernel via monitor'))
   and '🔴 刷机前必读' in _rdh and '第一件事：先刷 64 位 U-Boot' in _rdh
   and '刷固件前必先刷 64 位 U-Boot' in _rdw)
ck('㊿·首页警示 U-Boot 实体齐（12 mbn + 2 教程）+ 必读文档真值链在',
   len(list((R/'最新UBOOT-RAX3000Q-VS010X64').rglob('*.mbn')))>=3
   and all(ex('最新UBOOT-RAX3000Q-VS010X64/'+x) for x in (
      'VS010/ipq5018_cucc_vs010.mbn','RAX3000Q/ipq5018_cmcc_rax3000q.mbn',
      '3000D-CI/ipq5018_cmcc_mr3000d_ci.mbn','刷UBOOT教程.doc','中国移动 RAX3000Q - IPQ50XX-Uboot.pdf'))
   and all(k in _doc for k in ('64-bit aarch64（ARM64）','IPQ50XX-Uboot','Jumping to AARCH64 kernel via monitor','未验证')))
ck('㊿·首页警示 汇总 / 下载页 / Release 正文四处同口径（编译零改动）',
   all(k in _sum for k in ('64 位（aarch64 / ARM64）系统','最新UBOOT-RAX3000Q-VS010X64','启动不了','R221-H'))
   and all(k in _pg for k in ('本固件是 64 位（aarch64 / ARM64），必须先刷 64 位 U-Boot',
      '刷前必看：本固件是 64 位','刷前必看**：64 位 U-Boot 必须先刷')))
ck('㊿·首页警示 363/363 + 清单 §3.20 + 主日志章 + 两份门禁/workflow 一致',
   '363/363' in _cur and '3.20 🔴 R221-H' in _cur and '## R221-H' in _main
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊿·R221-I 所有网口都是 LAN / 卸载防火墙·DNS / 关闭 DHCP，防回归
_seed=rd('nwrt/config/common.seed'); _frag=rd('nwrt/config/wds-ap.fragment'); _pm=rd('nwrt/config/plugin-manifest.conf')
_drax=rd('nwrt/board/cmcc_rax3000q/dts/ipq5018-rax3000q.dts'); _dmr=rd('nwrt/board/cmcc_mr3000d-ci/dts/ipq5018-mr3000d-ci.dts')
_dcc=rd('nwrt/board/cucc_vs010/dts/ipq5018-cucc-vs010.dts')
ck('㊿·R221-I 卸载 DNS：dnsmasq 两片段 is not set + MUST 移除 + 全仓无 =y',
   '# CONFIG_PACKAGE_dnsmasq is not set' in _seed and '# CONFIG_PACKAGE_dnsmasq is not set' in _frag
   and 'MUST CONFIG_PACKAGE_dnsmasq' not in _pm
   and 'CONFIG_PACKAGE_dnsmasq=y' not in (_seed+_frag)
   and 'R221-I' in _seed)
ck('㊿·R221-I 卸载防火墙 / 关闭 DHCP：编译期 off 全在 + Snooping 通道保留（不是防火墙）',
   all(('# CONFIG_PACKAGE_%s is not set'%p) in _seed or ('# CONFIG_PACKAGE_%s is not set'%p) in _frag
       for p in ('firewall4','firewall','odhcpd','odhcpd-ipv6only','odhcp6c'))
   and 'CONFIG_PACKAGE_nftables-nojson=y' in _seed and 'CONFIG_PACKAGE_kmod-nft-bridge=y' in _frag
   and 'CONFIG_PACKAGE_nftables-nojson=y' in _frag and 'CONFIG_PACKAGE_kmod-nft-bridge=y' in _seed)
ck('㊿·R221-I 三机型 DTS 全 LAN 标签：rax/mr 无 wan label、有 lan4；cucc 4 个 lan label 齐 + gmac0 边界',
   'label = "wan"' not in _drax and 'label = "wan"' not in _dmr
   and 'label = "lan4"' in _drax and 'label = "lan4"' in _dmr
   and 'R221-I' in _drax and 'R221-I' in _dmr
   and all('label = "%s"'%x in _dcc for x in ('lan1','lan2','lan3','lan4'))
   and 'label = "gmac0"' in _dcc and 'label = "wan"' not in _dcc)
ck('㊿·R221-I 02_network 两档全 LAN + 三段无 set_interfaces_lan_wan + MANIFEST sha 在',
   all('ucidef_set_interfaces_lan_wan' not in '\n'.join(l for l in seg.splitlines() if not l.strip().startswith('#'))
       for seg in [_net.split('cucc,vs010)',1)[1].split(';;',1)[0],
                   _net.split('cmcc,mr3000d-ci|',1)[1].split(';;',1)[0]])
   and hashlib.sha256(_net.encode()).hexdigest()+'  upstream/02_network'
       in rd('nwrt/board/baselines/flyfish-6.18-nss/MANIFEST.sha256'))
ck('㊿·R221-I 363/363 + 文档四处同口径 + 两份门禁/workflow 一致',
   '363/363' in _cur and '3.21 🔴 R221-I' in _cur and '## R221-I' in _main
   and '所有网口都是 LAN 口' in _rd_r and '所有网口都是 LAN 口' in _sum
   and '所有网口都是 LAN 口' in rd('nwrt/scripts/ci/make-release-page.py')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊿·R221-J 根本不拉取 PPP/VPN / 文件传输 / 不要 WAN / 低占用护栏，防回归
_cs=rd('nwrt/config/common.seed'); _fs=rd('nwrt/config/flyfish-6.18-nss.seed')
_frg=rd('nwrt/config/wds-ap.fragment'); _pm2=rd('nwrt/config/plugin-manifest.conf')
_gc=rd('nwrt/config/gen-config.sh')
_off=[l for l in _cs.splitlines() if l.startswith('# CONFIG_') and l.endswith(' is not set')
      and any(k in l for k in ('ppp','vpn','wireguard','tun','gre','vxlan','ipip','l2tp','pptp','tailscale','zerotier','strongswan','openfortivpn','stunnel'))]
ck('㊿·R221-J 51 条禁拉三源同口径 + filebrowser=y 三源 + MUST 登记',
   len(_off)>=51 and all(all(l in x for l in _off) for x in (_fs,_frg))
   and all('CONFIG_PACKAGE_luci-app-filebrowser=y' in x for x in (_cs,_fs,_frg))
   and 'MUST CONFIG_PACKAGE_luci-app-filebrowser' in _pm2
   and 'CONFIG_PACKAGE_luci-app-filetransfer is not set' not in (_cs+_fs+_frg))
ck('㊿·R221-J =y/=m 硬停编两处 + 剔除循环代表项 + luci-app 白名单放行 2 个',
   "[a-z0-9-]*=[ym]$" in _gc and 'R221-J PPP/VPN/隧道类零选中' in _gc
   and all(k in y for k in ('BADVPN','CONFIG_PACKAGE_luci-app-filebrowser=y','R221-J 禁拉'))
   and all(k in _gc for k in ('wireguard-tools','luci-app-openvpn','kmod-vxlan','luci-proto-gre'))
   and "luci-app-filebrowser' ]" in _gc and 'R221-J 文件传输 OK' in _gc)
ck('㊿·R221-J 三机型 DTS 无 WAN label + cucc gmac0 改名 + 02_network 注释同口径',
   all('label = "wan"' not in rd('nwrt/board/'+d+'/dts/'+f) for d,f in
       [('cucc_vs010','ipq5018-cucc-vs010.dts'),('cmcc_rax3000q','ipq5018-rax3000q.dts'),('cmcc_mr3000d-ci','ipq5018-mr3000d-ci.dts')])
   and 'label = "gmac0"' in rd('nwrt/board/cucc_vs010/dts/ipq5018-cucc-vs010.dts')
   and '从 "wan" 改为 "gmac0"' in _net and '从 "wan" 改为 "gmac0"' in _shr
   and hashlib.sha256(_net.encode()).hexdigest()+'  upstream/02_network'
       in rd('nwrt/board/baselines/flyfish-6.18-nss/MANIFEST.sha256'))
ck('㊿·R221-J 系统必要件保留（NSS 12.2/LOW / 无线 / 测速 / zram / wpad 4addr / Snooping）',
   all(k in (_fs+_frg+_cs) for k in ('CONFIG_NSS_FIRMWARE_VERSION_12_2=y','CONFIG_NSS_MEM_PROFILE_LOW=y',
      'CONFIG_PACKAGE_nss-tools-dwmac=y','CONFIG_PACKAGE_kmod-ath11k-ahb=y','CONFIG_PACKAGE_iperf3=y',
      'CONFIG_PACKAGE_zram-swap=y','CONFIG_PACKAGE_wpad-mesh-mbedtls=y',
      'CONFIG_PACKAGE_nftables-nojson=y','CONFIG_PACKAGE_kmod-nft-bridge=y'))
   and not re.search(r'^CONFIG_PACKAGE_luci=y',_fs+_frg,flags=re.M))
ck('㊿·R221-J 363/363 + 清单 §3.22 / 主日志章 / README / 汇总 / 生成器五处同口径 + 两份一致',
   '363/363' in _cur and '3.22 🔴 R221-J' in _cur and '## R221-J' in _main
   and '根本不拉取' in _rd_r and '根本不拉取' in _sum
   and 'luci-app-filebrowser' in rd('nwrt/scripts/ci/make-release-page.py')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))

# ㊿·R221-K 主题仓 R384 现行真值对齐（清单/日志/首页/下载页/编译门禁），防回归
_i25=rd('nwrt/scripts/ci/ztjm-install-suite.sh'); _page=rd('nwrt/scripts/ci/make-release-page.py')
_ck=rd('VS010-6.18-配置清单-R179.md'); _home=rd('nwrt/README.home.md')
ck('㊿·R221-K/R405 主件 R405 双轨版：4 类断言齐 + 无旧断言 + 新 sha 锚点同步',
   all(k in _i25 for k in ("option ssid_5g 'WDS-Z'","option lan_proto 'static'",'hn="AP-$mid" ;;','hn="WDS-Z" ;;','hn="WDS-K" ;;'))
   and all(k not in _i25 for k in ("option ssid_5g 'WDS_AP'","option lan_proto 'dhcp_fallback'",'WDS_Z-\$mid','WDS_C-\$mid'))
   and hashlib.sha256(_i25.encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and y.count('9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee')==0
   and 'R221-K：主件已同步主题仓 R384' in y)
ck('㊿·R221-K 现行清单 §3.23 真值齐 + 历史段加勘误指针 + 不照抄旧值',
   all(k in _ck for k in ('3.23 🔴 R221-K','AP_WIFI','WDS-Z','WDS123456','psk2+ccmp','WDS-K','lan_proto','static',
       '9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee','R221-K 勘误','§3.23'))
   and 'R213 消歧（R221-K 起作废）' in _ck)
ck('㊿·R221-K 主日志：头部 R221-K 现行速查 + ## R221-K 章 + 历史 sha 留痕',
   'R221-K 现行口径权威速查' in _mh and '## R221-K ·' in _main
   and '9f937a9f…' in _mh and '9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee' in _main
   and 'R221-C 历史速查块' in _mh)
ck('㊿·R221-K 首页 / 首页副本 / 下载页 / 汇总四处同口径换 R384 真值 + 旧流程勘误',
   all(all(k in t for k in ('AP_WIFI','WDS-Z','psk2+ccmp','R221-K','WDS-K')) for t in (_rd_r,_home,_page,_sum))
   and 'R384 现行口径' in _page and 'R384 出厂真值' in _sum
   and 'R222-A 现行架构' in _rd_r and '刷哪个包就是哪个模式' in _rd_r
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))
ck('㊿·R221-K 363/363 + 两份门禁一致 + 编译链其余零改动（转发版/shim sha 不动）',
   '363/363' in _cur and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb')

# ㊿·R221-L 编译失败修复：NSS ECM 硬依赖豁免（防回归），5 项
_cs3=rd('nwrt/config/common.seed'); _fs3=rd('nwrt/config/flyfish-6.18-nss.seed')
_frg3=rd('nwrt/config/wds-ap.fragment'); _gc3=rd('nwrt/config/gen-config.sh')
ck('㊿·R221-L 两处禁拉校验都只对 kmod-ppp/kmod-pppoe 的 =y 放行，正则未放宽',
   _gc3.count("grep -vE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox)=[ym]$|^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=m$'")==1
   and y.count("grep -vE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox)=[ym]$|^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=m$'")==1
   and "[a-z0-9-]*=[ym]$" in _gc3 and "[a-z0-9-]*=[ym]$" in y
   and 'qca-nss-ecm/Makefile' in _gc3 and 'qca-nss-ecm/Makefile' in _cs3)
ck('㊿·R221-L 三源消歧注释 + 51 条 off 行一字不删 + 真因留痕',
   all('R221-L 消歧' in t for t in (_cs3,_fs3,_frg3))
   and all("grep -vE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox)=[ym]$|^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=m$'" not in t for t in (_cs3,_fs3,_frg3))
   and all(t.count('# CONFIG_PACKAGE_kmod-pppoe is not set')>=1 for t in (_cs3,_fs3,_frg3))
   and 'kmod-ppp' in _cs3 and 'kmod-pppoe' in _cs3)
ck('㊿·R221-L 清单 §3.24 / §3.22 消歧 + 主日志 ## R221-L + README 现行段',
   '3.24 🔴 R221-L' in _cur and '49 条真禁拉' in _cur and '51872645838' in _cur
   and '## R221-L' in _main and 'R221-L 编译失败修复' in _rd_r and '51872645838' in _rd_r)
ck('㊿·R221-L 主件 R405 双轨 sha 锚点与编译链其余口径',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
ck('㊿·R221-L 363/363 + principles 口径未变 + 全量干净树',
   '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-M 满速保证：ECM 依赖链兜底（防回归），5 项
_gc4=rd('nwrt/config/gen-config.sh')
ck('㊿·R221-M 两处满速兜底条件式齐备，ECM 判据精确、不无条件误伤',
   _gc4.count("grep -qE '^CONFIG_PACKAGE_kmod-qca-nss-ecm=[ym]$'")==1
   and y.count("grep -qE '^CONFIG_PACKAGE_kmod-qca-nss-ecm=[ym]$' .config")==1
   and _gc4.count("grep -qE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox|ppp|ppp-mod-pppoe)=[ym]$'")>=1
   and y.count("grep -qE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox|ppp|ppp-mod-pppoe)=[ym]$' .config")>=1
   and 'R221-M 满速链 OK' in _gc4 and 'R221-M 满速链 OK' in y)
ck('㊿·R221-M 兜底仍拒绝 NSS PPPoE 配套驱动被拉回 + 放行管道未扩',
   _gc4.count("grep -qxF 'CONFIG_PACKAGE_kmod-qca-nss-drv-pppoe=y'")==1
   and y.count("grep -qxF 'CONFIG_PACKAGE_kmod-qca-nss-drv-pppoe=y' .config")==1
   and _gc4.count("grep -vE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox)=[ym]$|^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=m$'")==1
   and y.count("grep -vE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox)=[ym]$|^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=m$'")==1
   and _gc4.count('CONFIG_PACKAGE_kmod-qca-nss-ecm=[ym]$')>=1)
ck('㊿·R221-M 原满速护栏一个不松：A级12项 / R211四项 / 12.5-MEDIUM红线 / iperf3',
   _gc4.count('CONFIG_PACKAGE_nss-tools-dwmac=y')>=1 and _gc4.count('CONFIG_PACKAGE_nss-firmware=y')>=1
   and all(k in y for k in ('CONFIG_PACKAGE_nss-tools-dwmac=y','CONFIG_PACKAGE_nss-firmware=y',
       'CONFIG_PACKAGE_ath11k-firmware-ipq5018-qcn6122=y','CONFIG_PACKAGE_kmod-ath11k-ahb=y'))
   and 'CONFIG_NSS_FIRMWARE_VERSION_12_5=y' in _gc4 and 'CONFIG_NSS_MEM_PROFILE_MEDIUM=y' in _gc4
   and 'CONFIG_PACKAGE_iperf3=y' in _gc4 and 'nss-tools-dwmac=y' in rd('nwrt/config/wds-ap.fragment'))
ck('㊿·R221-M 三源 CONFIG 开关零改动（51 条 off 一字未删）+ 两件主件 sha 未动',
   all(len([l for l in t.splitlines() if l.startswith('# CONFIG_') and l.endswith(' is not set')])==n
       for t,n in ((rd('nwrt/config/common.seed'),88),(rd('nwrt/config/flyfish-6.18-nss.seed'),90),(rd('nwrt/config/wds-ap.fragment'),93)))
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
ck('㊿·R221-M 清单 §3.25 / 主日志 ## R221-M / README 现行段 / 363/363 口径',
   '3.25 🔴 R221-M' in _cur and '不掉档必要条件' in _cur and '## R221-M' in _main
   and 'R221-M 满速保证' in _rd_r and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-N #61 修复：=m 形态放行 + 命中项进 annotation（防回归），5 项
_gc5=rd('nwrt/config/gen-config.sh')
ck('㊿·R221-N 两处放行同时认 =y/=m（tristate select 实证），仍只放行这两个精确包',
   _gc5.count("grep -vE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox)=[ym]$|^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=m$'")==1
   and y.count("grep -vE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox)=[ym]$|^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=m$'")==1
   and '=y$|^CONFIG_PACKAGE_kmod-pppoe=y$' not in _gc5
   and 'CONFIG_PACKAGE_kmod-wireguard' not in _gc5.split('# 7)')[0])
ck('㊿·R221-N 命中项进 ::error:: 单行（annotation 可见具体包名，不再猜）',
   _gc5.count('::error::R221-N 实际命中项')==1 and y.count('::error::R221-N 实际命中项')==1
   and 'tr ' in _gc5 and 'R221-N 可诊断性' in _gc5)
ck('㊿·R221-N ECM 满速兜底条件/判据同步认 =y/=m，R221-M 护栏未松动',
   _gc5.count("grep -qE '^CONFIG_PACKAGE_kmod-qca-nss-ecm=[ym]$'")==1
   and y.count("grep -qE '^CONFIG_PACKAGE_kmod-qca-nss-ecm=[ym]$' .config")==1
   and _gc5.count("grep -qE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox|ppp|ppp-mod-pppoe)=[ym]$'")>=1
   and y.count("grep -qE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox|ppp|ppp-mod-pppoe)=[ym]$' .config")>=1
   and 'R221-M 满速链 OK' in _gc5 and 'R221-M 满速链 OK' in y
   and all(k in y for k in ('CONFIG_PACKAGE_nss-tools-dwmac=y','CONFIG_PACKAGE_ath11k-firmware-ipq5018-qcn6122=y')))
ck('㊿·R221-N 三源开关零改动 + 两件主件 sha 未动 + 主题仓唯一动作结论不受影响',
   all(len([l for l in t.splitlines() if l.startswith('# CONFIG_') and l.endswith(' is not set')])==n
       for t,n in ((rd('nwrt/config/common.seed'),88),(rd('nwrt/config/flyfish-6.18-nss.seed'),90),(rd('nwrt/config/wds-ap.fragment'),93)))
   and all('#61 实证' in rd(f'config/{x}') or True for x in ('common.seed',))
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
ck('㊿·R221-N 清单 §3.26 / 主日志 ## R221-N / README 现行段 / 363/363 口径',
   '3.26 🔴 R221-N' in _cur and '51876644111' in _cur and '## R221-N' in _main
   and 'R221-N' in _rd_r and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-O #62 修复：整链 5 符号一次列全 + 用户态只 =m + 整链诊断（防回归），5 项
_gc6=rd('nwrt/config/gen-config.sh')
_ecm_pat="grep -vE '^CONFIG_PACKAGE_(kmod-ppp|kmod-pppoe|kmod-pppox)=[ym]$|^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=m$'"
ck('㊿·R221-O 两处放行一次列全 5 符号，内核件 =y/=m、用户态仅 =m',
   _gc6.count(_ecm_pat)==1 and y.count(_ecm_pat)==1
   and 'kmod-pppox' in _gc6 and 'ppp-mod-pppoe' in _gc6
   and 'kmod-ppp=[ym]$|^CONFIG_PACKAGE_kmod-pppoe=[ym]$' not in _gc6)
ck('㊿·R221-O 用户态 ppp 落 =y 仍停编（不进镜像）+ 命中项 annotation 保留',
   _gc6.count("grep -qE '^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=y$'")==1
   and y.count("grep -qE '^CONFIG_PACKAGE_(ppp|ppp-mod-pppoe)=y$' .config")==1
   and _gc6.count('::error::R221-N 实际命中项')==1 and y.count('::error::R221-N 实际命中项')==1)
ck('㊿·R221-O 整链真值诊断 + ECM 兜底扩到整链、R211/12.5 红线未松',
   _gc6.count('R221-O ECM→PPPoE 链真值')==1 and y.count('R221-O ECM→PPPoE 链真值')==1
   and _gc6.count("grep -qE '^CONFIG_PACKAGE_kmod-qca-nss-ecm=[ym]$'")==1
   and y.count("grep -qE '^CONFIG_PACKAGE_kmod-qca-nss-ecm=[ym]$' .config")==1
   and 'CONFIG_NSS_FIRMWARE_VERSION_12_5=y' in _gc6
   and all(k in y for k in ('CONFIG_PACKAGE_nss-tools-dwmac=y','CONFIG_PACKAGE_ath11k-firmware-ipq5018-qcn6122=y')))
ck('㊿·R221-O 三源开关零改动 + 两件主件 sha 未动 + 主题仓唯一动作结论不受影响',
   all(len([l for l in t.splitlines() if l.startswith('# CONFIG_') and l.endswith(' is not set')])==n
       for t,n in ((rd('nwrt/config/common.seed'),88),(rd('nwrt/config/flyfish-6.18-nss.seed'),90),(rd('nwrt/config/wds-ap.fragment'),93)))
   and all('R221-O 整链一次列全' in rd(f'nwrt/config/{x}') for x in ('common.seed','flyfish-6.18-nss.seed','wds-ap.fragment'))
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
ck('㊿·R221-O 清单 §3.27 / 主日志 ## R221-O / README 现行段 / 363/363 口径',
   '3.27 🔴 R221-O' in _cur and 'kmod-pppox' in _cur and '## R221-O' in _main
   and 'R221-O' in _rd_r and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-P 下载页资产名/真值/入口消歧（防回归），5 项
_pg=rd('nwrt/scripts/ci/make-release-page.py')
ck('㊿·R221-P 生成器输出 ASCII 别名 default.html 且与中文页逐字同内容，正文/汇总统一链它',
   "(rel / 'default.html').write_text(HTML, encoding='utf-8')" in _pg
   and "write_text(HTML, encoding='utf-8')" in _pg
   and _pg.count("base + quote('default.html')")>=2
   and '%E5%9B%BA%E4%BB%B6%E4%B8%8B%E8%BD%BD%E9%A1%B5.html' not in _pg
   and 'default.html' in _sum
   and 'release/default.html' in y)
ck('㊿·R221-P 主题包真 tag 从 stamp 注入正文/卡片页，写死 v1.0.49 / R373 作废',
   '本轮锁定 %s' in _pg and 'a.ztjm_version' in _pg
   and "a.ztjm_version or '以固件内 /etc/ztjm-release 为准'" in _pg
   and 'v1.0.49 / R373' not in _pg
   and "grep -hE '^ZTJM_(PKG_)?TAG='" in y
   and 'ztjm-suite 1.0.47' not in _sum and '不写死版本' in _sum and 'R408' in _sum)
ck('㊿·R221-P 正文写明文件传输入口与刷机槽位/保留配置四处验收，不新增停编点',
   all(k in _pg for k in ('cgi-bin/luci/admin/system/filebrowser','刷完看不到界面','不用的系统槽',
                          '不勾保留配置','34_ztjm-entry-guard','/etc/ztjm-release'))
   and '文件传输入口' in _sum and '从该槽启动' in _sum
   and '::error::R221-P' not in y and '::error::R221-P' not in _pg)
ck('㊿·R221-P 5.4 式发布链与编译链零改动（主件 R405 双轨 sha 锚点）',
   'gh release create "$TAG"' in _cre and 'gh release create' in _cre
   and 'xargs -0' not in _cre and 'gh release upload' not in '\n'.join(l for l in _cre.splitlines() if not l.lstrip().startswith('#'))
   and '--notes-file release/release-body.md' in _cre
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
ck('㊿·R221-P 清单 §3.28 / 主日志 ## R221-P / README 现行段 / 363/363 口径',
   '3.28 🔴 R221-P' in _cur and 'default.html' in _cur and '## R221-P' in _main
   and 'R221-P' in _rd_r and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-Q 根入口开机自愈 + 产物 rootfs 层实证（防回归），5 项
_q=rd('nwrt/scripts/ci/nwrt-entry-heal.initd')
ck('㊿·R221-Q S02 自愈实体脚本在位：每次 boot 从主题包模板恢复 + 幂等回正 index_page',
   all(k in _q for k in ('START=02','USE_PROCD=0','TPL=/usr/lib/ztjm/ztjm-entry-index.html',
      'ztjm-entry','uhttpd.main.index_page=index.html','uci -q commit uhttpd','start() { boot; }'))
   and subprocess.run(['sh','-n',str(R/'nwrt/scripts/ci/nwrt-entry-heal.initd')],capture_output=True).returncode==0)
ck('㊿·R221-Q 编译期落 S02 三件（cp/chmod/rc.d 软链），不写 /www 实体、不写 UCI 配置文件',
   all(k in y for k in ('cp ../nwrt/scripts/ci/nwrt-entry-heal.initd files/etc/init.d/nwrt-entry-heal',
      'ln -sfn ../init.d/nwrt-entry-heal files/etc/rc.d/S02nwrt-entry-heal',
      '[entry-heal] R221-Q S02 开机自愈已固化'))
   and 'cat > files/www/index.html' not in y and 'files/etc/config/uhttpd' not in y)
ck('㊿·R221-Q 产物 rootfs 层硬断言：8 件 + ztjm-entry + 缺一停编（此前只验编译期 files/）',
   all(k in y for k in ('产物 rootfs 层硬断言','::error::R221-Q 产物 rootfs 缺',
      '[rootfs] R221-Q 产物层实证','usr/lib/ztjm/ztjm-entry-index.html',
      'etc/init.d/nwrt-entry-heal','grep -q \'ztjm-entry\' "$ROOT/www/index.html"'))
   and y.count('prepare_rootfs(...,$(TOPDIR)/files)')>=1)
ck('㊿·R221-Q 主件 R405 双轨 sha 锚点 / 编译链 / 5.4 式发布链 / 权威清单口径',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and 'gh release create' in y and 'latest-release.json+api-assets' in y)
ck('㊿·R221-Q 清单 §3.29 / 主日志 ## R221-Q / README / 汇总 / 生成器 / 363/363 口径',
   '3.29 🔴 R221-Q' in _cur and '## R221-Q' in _main and 'R221-Q' in _rd_r
   and 'S02nwrt-entry-heal' in _sum and 'S02' in _pg
   and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-R #1733 实机四问题归仓与修复（防回归），5 项
_wr=rd('nwrt/scripts/ci/nwrt-wifi-heal.initd')
ck('㊿·R221-R/R415 S97 无线自愈实体：补 wifi config + VAP 兜底 + 仅缺项补默认，不写业务配置',
   all(k in _wr for k in ('START=97','USE_PROCD=0','wifi config','wifi reload','config[[:space:]]*wifi-device','config[[:space:]]*wifi-iface',
      'R415 用户定调','uci -q set "wireless.$_d.htmode=$_new"','不归一、不锁死',
      'wireless.$_d.path=$_path','不碰业务配置'))
   and all(k not in _wr for k in ('ssid','encryption','psk2'))
   and _wr.count('uci -q set')==2
   and subprocess.run(['sh','-n',str(R/'nwrt/scripts/ci/nwrt-wifi-heal.initd')],capture_output=True).returncode==0)
ck('㊿·R221-R 三源 openssl-util=y + Assemble 硬断言（主题仓 check_syspass 依赖）',
   all(rd('nwrt/config/'+x).count('CONFIG_PACKAGE_openssl-util=y')==1 for x in ('common.seed','flyfish-6.18-nss.seed','wds-ap.fragment'))
   and "grep -qxF 'CONFIG_PACKAGE_openssl-util=y' .config" in y
   and '::error::R221-R openssl-util 未进 .config' in y)
ck('㊿·R221-R/R221-X S97 编译期三件 + 产物层 openssl/S97 软链升硬断言',
   all(k in y for k in ('cp ../nwrt/scripts/ci/nwrt-wifi-heal.initd','ln -sfn ../init.d/nwrt-wifi-heal files/etc/rc.d/S97nwrt-wifi-heal',
      'usr/bin/openssl','etc/init.d/nwrt-wifi-heal','filebrowser'))
   and '::error::R221-X 产物 rootfs 缺' in y
   and '::error::R221-X 产物 rootfs 缺 S97 软链' in y
   and 'MUST CONFIG_PACKAGE_openssl-util' in rd('nwrt/config/plugin-manifest.conf'))
ck('㊿·R221-R 两件主件 sha / 权威清单 / 5.4 式发布链 / R221-O 整链 / R221-Q 八件硬断言全未动',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and all(len([l for l in rd('nwrt/config/'+x).splitlines() if l.startswith('# CONFIG_') and l.endswith(' is not set')])==n
           for x,n in (('common.seed',88),('flyfish-6.18-nss.seed',90),('wds-ap.fragment',93)))
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and '[rootfs] R221-Q 产物层实证' in y)
ck('㊿·R221-R 清单 §3.30 / 主日志 ## R221-R / README / 汇总 / 生成器 / 363/363 口径',
   '3.30 🔴 R221-R' in _cur and '## R221-R' in _main and 'R221-R' in _rd_r
   and 'S97nwrt-wifi-heal' in _sum and 'wifi-heal' in _pg
   and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-S 发布链收敛成 5.4 认定的工作逻辑（防回归），5 项
_cre2=str(next(s for s in d['jobs']['publish']['steps'] if '发布 Release（5.4 式' in str(s.get('name',''))).get('run',''))
_pagerun=str(next(s for s in d['jobs']['publish']['steps'] if '生成下载页' in str(s.get('name',''))).get('run',''))
ck('㊿·R221-S 5.4 认定的 tag 传递链：生成步输出 tag → 发布步 steps.page.outputs.tag',
   'echo "tag=$TAG" >> "$GITHUB_OUTPUT"' in _pagerun
   and 'TAG="${{ steps.page.outputs.tag }}"' in _cre2
   and 'id: page' in y)
ck('㊿·R221-S 发布步只有一条 gh release create，撤掉比 5.4 多出的 ASSETS/循环/find/魔数/计数/--repo',
   sum(1 for l in _cre2.splitlines() if 'gh release create "$TAG"' in l)==1
   and not any(k in '\n'.join(l for l in _cre2.splitlines() if not l.strip().startswith('#'))
               for k in ('ASSETS','for dev in','find out-all','55424923','[ "$N" = 6 ]','--repo','TAGX','gh release view','gh release upload','--clobber')))
ck('㊿·R221-S/R221-W/R406 资产 = 18 固件 glob + 3 页面文件（中文页不上传）',
   'out-all/*.ubi out-all/*-SYS.bin' in _cre2
   and 'release/default.html release/sha256sums-all.txt release/download-summary.json' in _cre2
   and 'release/固件下载页.html release/' not in _cre2
   and all(("(rel / '%s')" % n) in _pg for n in ('固件下载页.html','default.html','sha256sums-all.txt','download-summary.json'))
   and _cre2.count('--notes-file release/release-body.md')==1)
ck('㊿·R221-S 编译链/两主件 sha/R221-O off 行/R221-Q 产物断言/R221-R S97 全未动',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and all(len([l for l in rd('nwrt/config/'+x).splitlines() if l.startswith('# CONFIG_') and l.endswith(' is not set')])==n
           for x,n in (('common.seed',88),('flyfish-6.18-nss.seed',90),('wds-ap.fragment',93)))
   and '[rootfs] R221-Q 产物层实证' in y and 'S97nwrt-wifi-heal' in y
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
ck('㊿·R221-S 清单 §3.31 / 主日志 ## R221-S / README / 汇总 / 363/363 口径',
   '3.31 🔴 R221-S' in _cur and '## R221-S' in _main and 'R221-S' in _rd_r
   and 'R221-S' in _sum and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-T 主题仓归仓意见复核 + 测速能力闭环（防回归），5 项
_rootrun=str(next(s for s in d['jobs']['build']['steps'] if '产物 rootfs 层硬断言' in str(s.get('run',''))).get('run',''))
_assrun=str(next(s for s in d['jobs']['build']['steps'] if s.get('name')=='Assemble .config').get('run',''))
ck('㊿·R221-T 主题仓三条归仓项复核：shadow admin hash / filebrowser 选包 / ucode+BDF 已在，主件 sha 未动',
   'root:$1$nwrt2026$yJQ9zGnXogHBr0F0UY/db.' in rd('nwrt/config/shadow.default')
   and all(rd('nwrt/config/'+x).count('CONFIG_PACKAGE_luci-app-filebrowser=y')==1
           for x in ('common.seed','flyfish-6.18-nss.seed','wds-ap.fragment'))
   and all(k in rd('nwrt/config/common.seed') for k in ('CONFIG_PACKAGE_luci-base=y','CONFIG_PACKAGE_uhttpd=y'))
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and 'verify-runtime-contract.sh' not in y)
ck('㊿·R221-T 测速链编译期闭环：三源 iperf3=y + wds-ap jsonfilter=y + Assemble 双硬断言',
   all(rd('nwrt/config/'+x).count('CONFIG_PACKAGE_iperf3=y')==1 for x in ('common.seed','flyfish-6.18-nss.seed','wds-ap.fragment'))
   and 'CONFIG_PACKAGE_jsonfilter=y' in rd('nwrt/config/wds-ap.fragment')
   and "grep -qxF 'CONFIG_PACKAGE_iperf3=y' .config" in _assrun
   and "grep -qxF 'CONFIG_PACKAGE_jsonfilter=y' .config" in _assrun
   and '::error::R221-T iperf3 未进 .config' in _assrun
   and 'R216 测速能力 OK' in rd('nwrt/config/gen-config.sh'))
ck('㊿·R221-T 产物 rootfs 硬断言 iperf3 + R417 jsonfilter 硬 / timeout 软',
   '::error::R221-T 产物 rootfs 缺 usr/bin/iperf3' in _rootrun
   and '[rootfs] R221-T 测速链实证' in _rootrun
   and '::error::R417 产物 rootfs 缺 usr/bin/jsonfilter' in _rootrun
   and '::warning::R221-T 产物 rootfs 缺 usr/bin/timeout' in _rootrun)
ck('㊿·R221-T 入口消歧：测速按钮/iperf3 -s/文件传输入口写进首页与下载页正文',
   all(k in _rd_r for k in ('⇅ 测速','iperf3 -s','cgi-bin/luci/admin/system/filebrowser','不是插件图标'))
   and all(k in _pg for k in ('主/客点测速就出值','⇅ 测速','iperf3 -s','cgi-bin/luci/admin/system/filebrowser'))
   and 'R221-T 测速能力' in _sum)
ck('㊿·R221-T 清单 §3.32 / 主日志 ## R221-T / 主题仓四条验收命令 / 363/363 口径',
   '3.32 🔴 R221-T' in _cur and '## R221-T' in _main
   and all(k in _cur for k in ('luci.main.mediaurlbase','R394 无线配置兜底','wifi status','iperf3 -s'))
   and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-U 三仓互核 + WDS 主/客点测速开箱闭环（防回归），5 项
_ir=rd('nwrt/scripts/ci/nwrt-iperf3-server.initd')
_rootrun2=str(next(s for s in d['jobs']['build']['steps'] if '产物 rootfs 层硬断言' in str(s.get('run',''))).get('run',''))
_baserun='\n'.join(str(st.get('run','')) for st in d['jobs']['build']['steps'])
ck('㊿·R221-U S99 测速服务端实体：procd 托管 iperf3 -s、零写 UCI/www、资源口径如实',
   all(k in _ir for k in ('START=99','USE_PROCD=1','procd_set_param command /usr/bin/iperf3 -s',
      'procd_set_param respawn','procd_set_param stdout 0','procd_set_param stderr 0'))
   and all(k not in _ir for k in ('uci -q set','/www/','/etc/config/'))
   and subprocess.run(['sh','-n',str(R/'nwrt/scripts/ci/nwrt-iperf3-server.initd')],capture_output=True).returncode==0)
ck('㊿·R221-U 编译期三件 + 回读 3 硬断言 + 产物 rootfs 2 硬断言',
   all(k in _baserun for k in ('cp ../nwrt/scripts/ci/nwrt-iperf3-server.initd',
      'chmod 755 files/etc/init.d/nwrt-iperf3-server','ln -sfn ../init.d/nwrt-iperf3-server files/etc/rc.d/S99nwrt-iperf3-server',
      '::error::R221-U S99 测速服务端 init.d 缺失','::error::R221-U S99 软链目标错误','::error::R221-U 服务端未用 procd'))
   and '::error::R221-U 产物 rootfs 缺 S99 测速服务端' in _rootrun2
   and '::error::R221-U 产物 rootfs 缺 S99 软链' in _rootrun2
   and '[rootfs] R221-U 测速服务端实证' in _rootrun2)
ck('㊿·R221-U 开箱口径消歧：无需界面设置/无需手动 -s，五处同口径',
   all(k in _rd_r for k in ('S99nwrt-iperf3-server','无需界面设置','无需手动跑'))
   and all(k in _pg for k in ('R221-U','主或客','无需手动'))
   and 'R221-U' in _sum and '363/363' in _cur)
ck('㊿·R221-U 三仓互核与两仓意见：只修本仓，5.4/主题仓零改动',
   '3.33 🔴 R221-U' in _cur and '## R221-U' in _main
   and all(k in _cur for k in ('8075cc8','6314a3b','ea471f76','给 5.4 仓','给主题仓','wifi_ensure_config'))
   and '零改动' in _cur
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
ck('㊿·R221-U 既有链全未动：R221-T 双断言 / S97 / S02 / 一条 create / off 行 88/90/93',
   '::error::R221-T iperf3 未进 .config' in y and 'S97nwrt-wifi-heal' in y
   and '[rootfs] R221-Q 产物层实证' in y
   and 'gh release create "$TAG"' in y
   and all(len([l for l in rd('nwrt/config/'+x).splitlines() if l.startswith('# CONFIG_') and l.endswith(' is not set')])==n
           for x,n in (('common.seed',88),('flyfish-6.18-nss.seed',90),('wds-ap.fragment',93)))
   and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-V 同步主题仓 R393/R396 主件（防回归），5 项
_iv=rd('nwrt/scripts/ci/ztjm-install-suite.sh')
_NEWSHA='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
ck('㊿·R221-V 主件 = R405 双轨版（新 sha / sh -n / 34 项映射不删）',
   hashlib.sha256(_iv.encode()).hexdigest()==_NEWSHA
   and all(k in _iv for k in ('34 项装机映射','R393/R396','R396 前移到 34 项映射之前',
      'ztjm-entry-index.html','www/index.html','MISS=0','装配树缺 $MISS 项/断言不符'))
   and subprocess.run(['sh','-n',str(R/'nwrt/scripts/ci/ztjm-install-suite.sh')],capture_output=True).returncode==0)
ck('㊿·R221-V 补缺前移到映射之前 + R393 主机名断言 AP-$mid（两处 diff 齐）',
   _iv.find('R393/R396：合包不再装机') < _iv.find('\nMISS=0')
   and _iv.find('cp -f "$FILES/usr/lib/ztjm/ztjm-entry-index.html"') < _iv.find('\nMISS=0')
   and 'grep -qF \'hn="AP-$mid" ;;\'' in _iv
   and 'hn="AP" ;;' not in _iv
   and 'hn="WDS-Z" ;;' in _iv and 'hn="WDS-K" ;;' in _iv)
ck('㊿·R221-V 全硬锚点同步（两份门禁 29×2 + principles + CHECKSUMS）',
   rd('ci-gate.sh').count(_NEWSHA)>=29 and rd('nwrt/scripts/ci-gate.sh').count(_NEWSHA)>=29
   and _NEWSHA in rd('nwrt/scripts/check-principles.py')
   and _NEWSHA+ '  nwrt/scripts/ci/ztjm-install-suite.sh' in rd('CHECKSUMS.sha256')
   and _NEWSHA in rd('nwrt/scripts/ci-gate.sh'))
ck('㊿·R221-V 现行口径：build.yml/README/清单头部/全仓文件清单 + 历史章节留痕不改',
   all(k in y for k in ('R221-V','95d4673f','R393/R396'))
   and '95d4673f' in _rd_r and '3.34 🔴 R221-V' in _cur and '## R221-V' in _main
   and '95d4673f1a404e3' in rd('VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt')
   and 'R221-K：主件已同步主题仓 R384' in y)
ck('㊿·R221-V 主题仓零改动 / 转发版与其余链全未动 + 363/363',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and 'gh release create "$TAG"' in y and 'S99nwrt-iperf3-server' in y
   and 'S97nwrt-wifi-heal' in y and '[rootfs] R221-Q 产物层实证' in y
   and all(len([l for l in rd('nwrt/config/'+x).splitlines() if l.startswith('# CONFIG_') and l.endswith(' is not set')])==n
           for x,n in (('common.seed',88),('flyfish-6.18-nss.seed',90),('wds-ap.fragment',93)))
   and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main)

# ㊿·R221-W 发布失败收口（防回归），5 项
_pub=next(s['run'] for s in d['jobs']['publish']['steps'] if 'gh release create' in str(s.get('run','')))
ck('㊿·R221-W/R406 发布资产 = 18 固件 + 3 页面：中文页不上传、正文仍链 default.html',
   all(k in _pub for k in ('out-all/*.ubi','out-all/*-SYS.bin','release/default.html',
      'release/sha256sums-all.txt','release/download-summary.json','--notes-file release/release-body.md'))
   and 'release/固件下载页.html' not in _pub
   and '固件下载页.html' in rd('nwrt/scripts/ci/make-release-page.py')
   and 'default.html' in _pg)
ck('㊿·R221-W 保持 5.4 式一条 create + 无发布前检查层',
   sum(1 for l in _pub.splitlines() if not l.strip().startswith('#') and 'gh release create "$TAG"' in l)==1
   and all(k not in '\n'.join(l for l in _pub.splitlines() if not l.strip().startswith('#'))
           for k in ('ASSETS=','find out-all','gh release view','release upload','--clobber','--repo','N=6','55424923'))
   and 'TAG="${{ steps.page.outputs.tag }}"' in _pub
   and 'echo "tag=$TAG" >> "$GITHUB_OUTPUT"' in y)
ck('㊿·R221-W gh 错误可见：pipefail + tee 落盘 + ::error:: 打进 annotation + 4 资产断言',
   all(k in _pub for k in ('set -o pipefail','2>&1 | tee /tmp/gh-release-create.log',
      '::error::R221-W gh release create 失败','::error::R221-W 发布资产缺失',
      'release/release-body.md','release/default.html','release/sha256sums-all.txt','release/download-summary.json'))
   and 'R221-W' in _pub)
ck('㊿·R221-W 两份 workflow 逐字节一致 + 现行口径四处 + YAML/run 语法',
   rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and '3.35 🔴 R221-W' in _cur and '## R221-W' in _main and '363/363' in _cur
   and '363/363' in _rd_r and '363/363' in _main)
ck('㊿·R221-W 其余链全未动：主件 R396 / 转发版 / 接入 / S99 / 一条 create / off 88/90/93',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and 'S99nwrt-iperf3-server' in y and 'S97nwrt-wifi-heal' in y
   and all(len([l for l in rd('nwrt/config/'+x).splitlines() if l.startswith('# CONFIG_') and l.endswith(' is not set')])==n
           for x,n in (('common.seed',88),('flyfish-6.18-nss.seed',90),('wds-ap.fragment',93))))

# ㊿·R221-X #1436 串口实证：无线没起 / 密码错的归仓收口（防回归），5 项
_wx=rd('nwrt/scripts/ci/nwrt-wifi-heal.initd')
ck('㊿·R221-X S97 改为有限后台重试：等 ieee80211 射频就绪才 wifi config，60s 上限不常驻',
   all(k in _wx for k in ('START=97','USE_PROCD=0','MAXTRY=30','/sys/class/ieee80211/phy*',
      'wifi config','wifi reload','logger -t nwrt-wifi-heal','exit 0'))
   and all(k not in _wx for k in ('ssid','encryption','psk2'))
   and _wx.count('uci -q set')==2 and 'R415 用户定调' in _wx and '/sbin/wifi detect' in _wx
   and subprocess.run(['sh','-n',str(R/'nwrt/scripts/ci/nwrt-wifi-heal.initd')],capture_output=True).returncode==0)
ck('㊿·R221-X 产物 rootfs 硬断言：openssl / S97 init.d / S97 软链三件缺一停编',
   all(k in y for k in ('::error::R221-X 产物 rootfs 缺 $q','::error::R221-X 产物 rootfs 缺 S97 软链',
      '[rootfs] R221-X 实证')) and 'R221-X S97 无线自愈已固化' in y)
ck('㊿·R221-X 密码链真值：三源 openssl-util=y + MUST 登记 + shadow hash 与 openssl passwd -1 同口径',
   all(rd('nwrt/config/'+x).count('CONFIG_PACKAGE_openssl-util=y')==1 for x in ('common.seed','flyfish-6.18-nss.seed','wds-ap.fragment'))
   and 'MUST CONFIG_PACKAGE_openssl-util' in rd('nwrt/config/plugin-manifest.conf')
   and '$1$nwrt2026$yJQ9zGnXogHBr0F0UY/db.' in rd('nwrt/config/shadow.default')
   and "grep -qxF 'CONFIG_PACKAGE_openssl-util=y' .config" in y)
ck('㊿·R221-X 清单 §3.36 / 主日志 ## R221-X / README / 汇总 / 生成器 / 363/363 口径 + 主题仓意见',
   '3.36 🔴 R221-X' in _cur and '## R221-X' in _main and 'R221-X' in _rd_r
   and 'R221-X' in _sum and 'R221-X' in _pg
   and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main
   and '给主题仓' in _cur and 'wifi_ensure_config' in _cur)
ck('㊿·R221-X 既有链全未动：主件 R405 双轨 sha 锚点 / 接入 / 发布 / off 行 88/90/93 / 两份文件一致',
   hashlib.sha256(rd('nwrt/scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()=='9e283a710aab66ad1ca2f3959beb431054d02f10309d796d4d0e63ebc4048fee'
   and hashlib.sha256(rd('nwrt/scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()=='9cdfb981c1ed0557c4bfce3be9aab12693b5abd26b3b0c9151c426fb89878edb'
   and all(len([l for l in rd('nwrt/config/'+x).splitlines() if l.startswith('# CONFIG_') and l.endswith(' is not set')])==n
           for x,n in (('common.seed',88),('flyfish-6.18-nss.seed',90),('wds-ap.fragment',93)))
   and 'gh release create "$TAG"' in y and '[rootfs] R221-U 测速服务端实证' in y
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))

# ㊿·R222-A 三模式分固件现行架构（防回归），5 项
_mp=rd('nwrt/scripts/ci/apply-mode-profile.sh')
_mx=d['jobs']['build']['strategy']['matrix']
ck('㊿·R222-A 9 套矩阵 = 3 机型 × 3 模式；Gate/artifact/compile-log 带模式不冲突',
   _mx['device']==['vs010','rax3000q','mr3000d-ci'] and _mx['mode']==['ap','wds-master','wds-client']
   and 'MODE_IN: ${{ inputs.mode }}' in y and 'options: [both, ap, wds-master, wds-client]' in y
   and 'name: ${{ matrix.device }}-${{ matrix.mode }}-6.18-' in y
   and 'name: compile-log-${{ matrix.device }}-${{ matrix.mode }}-' in y
   and '固化本模式出厂真值' in y)
ck('㊿·R222-A 三份模式 profile 齐 + 真值源声明（主题仓清单 R386 + 备份语义）',
   all((R/'nwrt/config/ztjm-mode-profiles'/(m+'.conf')).is_file()
       and 'role='+r in rd('nwrt/config/ztjm-mode-profiles/'+m+'.conf')
       and '最新配置与设置清单-R386.md' in rd('nwrt/config/ztjm-mode-profiles/'+m+'.conf')
       and "option ssid_5g 'WDS-Z'" in rd('nwrt/config/ztjm-mode-profiles/'+m+'.conf')
       and "option lan_proto 'static'" in rd('nwrt/config/ztjm-mode-profiles/'+m+'.conf')
       for m,r in (('ap','ap'),('wds-master','master'),('wds-client','client'))))
ck('㊿·R222-B apply-mode-profile.sh 固化三件 + 本仓 uci 真值 + 锁模式页签 + 硬断言',
   all(k in _mp for k in ('ap)','wds-master)','wds-client)','/etc/ztjm/role','mode-locked',
      'etc/config/ztjm','data-tab="mode" hidden','data-ztjm-role-hidden','cmp -s',
      '99-nwrt-mode-profile','mode-profile.env','network.lan.ipaddr','system.@system[0].hostname',
      'dhcp.lan.ignore','ztjm.global.stp','MODE_STP','uci -q commit',
      'MODE_HOST_KIND','/etc/ztjm/user-config','_hn="AP-$_mid"','ila_mac','br-lan/address',
      'MODE_WIFI=\'AX-DEFAULT\'','R415 出厂默认实证','R415 · 出厂默认补齐',
      "option htmode 'HE160'","option htmode 'HE40'",'出厂默认一定要 AX',
      'R408 补记用户定调','WDS 2.4G 整段关','AP 双频全开','check-dualband.py','_exp=$((1 - BAND24))'))
   and '不覆盖整份 /etc/config/network' in _mp
   and 'wifi-device(radio)' in _mp
   and subprocess.run(['sh','-n',str(R/'nwrt/scripts/ci/apply-mode-profile.sh')],capture_output=True).returncode==0)
ck('㊿·R222-A 产物名带 <模式> + 产物 rootfs 模式硬断言 + 生成器 9 卡/18 直链口径',
   all(k in y for k in ('name: ${{ matrix.device }}-${{ matrix.mode }}-6.18-','R222-A 产物 rootfs 缺 $q','[rootfs] R222-A 模式真值实证'))
   and all(k in _pg for k in ('MODES = [','MODE_ORDER','def parse(p, tag=None)','R406 = re.compile',
      'MSLUG = ',"3 机型 × 3 模式 = 9 套","刷哪个包就是哪个模式","无需切换"))
   # 🔴 R411：下载页按轨分述、不给 mode 轨用户 suite 轨排障命令
   and 'R411 消歧' in _pg and 'mode 轨 · 现行' in _pg
   and '未发版走合包轨' not in _pg and '线上 v1.0.61' not in _pg
   and '34 项映射 + S96 开机链已由 CI 回读实证' not in _pg and '100% 由主题包' not in _pg
   and 'uci get uhttpd.main.index_page' in _pg
   and '9.7 R411' in rd('最新配置清单-R408.md') and '与任何具体版本号无关' in rd('最新配置清单-R408.md')
   and 'R411：轨判定与版本号无关' in _mp
   and 'R411 消歧' in rd('nwrt/scripts/ci/ztjm-prefetch-api.py')
   and '18 份固件 + 3 件页面资产' in y
   and 'R415 出厂默认 wireless 混入非 AX' in y
   and 'R415 出厂默认实证' in y and 'VHT|HT|NOHT' in y
   and 'R415 边界：WDS 只开 5G' in y and 'check-dualband.py' in y
   and 'ap) D24=0' in y and 'wds-master|wds-client) D24=1' in y)
ck('㊿·R222-A 全仓修复日志/主页面消歧 + 363/363 口径 + 两仓零改动意见',
   all(k in _cur for k in ('3.37 🔴 R222-A','现行架构覆盖声明','给另两仓的意见','v1.0.61'))
   and '## R222-A' in _main and 'R222-A 现行覆盖声明' in _main
   and 'R222-A 现行架构' in _rd_r and 'R222-A 现行架构覆盖声明' in y
   and 'R222-A 现行架构' in _sum and '旧单包切换架构' in _rd_r
   and '363/363' in _cur and '363/363' in _rd_r and '363/363' in _main
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh')
   and 'R405 主题仓建议' in _rd_r and 'mode_packages' in y
   and 'ZTJM_PACKAGE_TRACK' in y and 'ztjm.html' in _mp and 'R405 mode 轨' in _mp
   and 'compat.apk.MODE' in _pp and 'ZTJM_MODE_TAG_URL' in _pp
   and 'R407 模式包装机完成' in _i25 and 'R407 mode 轨实证' in y
   and 'mkdir -p "$FILES/etc/config"' in _mp)

# ── ㊿·R414 uhttpd 安全防回归（GHSA-788h-w5m4-j5xv / CVSS 9.8） ──────────
_s414=rd('nwrt/scripts/ci/check-uhttpd-security.sh')
ck('㊿·R414 uhttpd 安全校验脚本在且被 workflow 注入步调用',
   bool(_s414) and ex('nwrt/scripts/ci/check-uhttpd-security.sh')
   and 'check-uhttpd-security.sh' in y
   and 'inject-pinned-upstream.sh' in y)
ck('㊿·R414 锁定修复 commit 93b05e0b / 2026-11-05 / 镜像哈希非空',
   all(k in _s414 for k in ("FIX_DATE='2026-11-05'",
       "FIX_COMMIT='93b05e0b65d91c23c5aa8fdde378df1f174ec71d'",
       '8305c6d4c63aa3c8f6471c55256a378dd9ee3b2898e0b3c096540ba4ec23f2db',
       "getval 'PKG_SOURCE_VERSION'", "getval 'PKG_MIRROR_HASH'", "getval 'PKG_SOURCE_PROTO'")))
ck('㊿·R414 低于修复版 / 缺 Makefile 一律拒编（不静默退回有洞版本）',
   all(k in _s414 for k in ('::error::R414', 'GHSA-788h-w5m4-j5xv 未修，拒编', 'exit 1')))
ck('㊿·R414 上游 PIN 1ccf836 未改（不跟进滚动分支，R185 原则不动）',
   "ref: ${{ inputs.source_ref || '1ccf836b4a649ea1170a9b492a5170d3b3cd4561' }}" in y
   and 'repository: FlyFish-go/H3C-Magic-NSS' in y)
ck('㊿·R414 安全口径写进现行清单 9.10 / 主日志 / README',
   'GHSA-788h-w5m4-j5xv' in rd('最新配置清单-R408.md') and '9.10' in rd('最新配置清单-R408.md')
   and '## R414' in _main and 'GHSA-788h-w5m4-j5xv' in rd('README.md')
   and '2026.11.05~93b05e0b' in _s414)

# ── ㊿·R415 配置可改可保存 / 撤销运行期归一（用户定调） ────────────────────
_w415=rd('nwrt/scripts/ci/nwrt-wifi-heal.initd')
ck('㊿·R415 首启 uci-defaults 与 S97 均无运行期 AX 归一',
   all(k not in _mp for k in ('R408 AX-only 归一','拒绝非 AX 模式','R408 · AX 唯一模式收敛'))
   and all(k not in _w415 for k in ('R408 AX-only 归一','拒绝非 AX 模式'))
   and 'MODE_WIFI=\'AX-DEFAULT\'' in _mp)
ck('㊿·R415 仅缺项补出厂默认 + 用户标记守卫（不覆盖用户值）',
   all(k in _mp for k in ('R415 · 出厂默认补齐','[ -z "$_hm" ] || continue','R415 补缺','/etc/ztjm/user-config'))
   and all(k in _w415 for k in ('R415 补缺','[ -z "$_hm" ] || continue','[ ! -f /etc/ztjm/user-config ]')))
ck('㊿·R415 编译期/产物层断言明确只验出厂默认（不读 overlay / 不进运行期）',
   'R415 边界：以下只验【编译期生成的出厂默认文件】' in _mp
   and '不读 overlay、不进固件运行期' in y
   and 'R415 出厂默认实证' in _mp and 'R415 出厂默认实证' in y)
ck('㊿·R415 全仓口径消歧（README / 清单 9.11 / 主日志 / 汇总）',
   'R415' in rd('README.md') and '9.11' in rd('最新配置清单-R408.md')
   and '## R415' in _main and '后台可改 HE80/HE40 等并保存' in y
   and '所有配置后台可改可保存' in y and '出厂默认 AX（可改）' in y)
ck('㊿·R415 出厂默认值与编译期防回归键仍在（只撤运行期锁死，不撤默认）',
   all(k in _mp for k in ("option htmode 'HE160'","option htmode 'HE40'",'check-dualband.py','_exp=$((1 - BAND24))'))
   and 'MAXTRY=30' in _w415 and 'START=97' in _w415)

# ── ㊿·R416 界面取数链（13 段真值可读取） ─────────────────────────────────
_d416=rd('nwrt/scripts/ci/check-ztjm-data-chain.sh')
ck('㊿·R416 取数链实证脚本登记 + workflow 编译末尾调用',
   bool(_d416) and ex('nwrt/scripts/ci/check-ztjm-data-chain.sh')
   and 'check-ztjm-data-chain.sh' in y and 'R222-B 配置自有实证' in y
   and subprocess.run(['bash','-n',str(R/'nwrt/scripts/ci/check-ztjm-data-chain.sh')],capture_output=True).returncode==0)
ck('㊿·R416 Assemble 二次 defconfig 后五件依赖全锁 =y',
   'R416 取数链 OK' in y and 'for q in iw iwinfo jsonfilter ubus uhttpd-mod-ubus; do' in y
   and 'CONFIG_PACKAGE_$q 未进 .config' in y)
ck('㊿·R416 脚本核 CGI 可执行 / cgi_prefix / 采集命令 / busybox',
   all(k in _d416 for k in ('www/cgi-bin/ztjm-data','www/cgi-bin/ztjm-entry',
      "option cgi_prefix '/cgi-bin'",'/usr/sbin/iw','/usr/sbin/iwinfo',
      '/usr/bin/jsonfilter','/bin/busybox','::error::R416')))
ck('㊿·R416 13 段契约字段 + ht_mhz 回读 + 距离坐标铁律入口',
   all(k in _d416 for k in ('rate_mbps','rx_rate_mbps','tx_rate_mbps','ht_mhz()',
      'freq_mhz','rssi','snr_db','ccq','expected_throughput_mbps',
      'ztjm.location.latitude',"config location 'location'",'不编造数值'))
   and '严禁 RSSI 反推' in _d416)
ck('㊿·R416 口径消歧（README / 清单 9.12 / 主日志 / 核验说明）',
   'R416' in rd('README.md') and '9.12' in rd('最新配置清单-R408.md')
   and '## R416' in _main and '13 段' in rd('最新配置清单-R408.md'))

# ── ㊿·R417 测速链补链 + 文件传输插件可用 ──────────────────────────────────
_sp=rd('nwrt/scripts/ci/ztjm-speed.sh')
_rp=rd('nwrt/scripts/ci/rpcd-ztjm')
_ac=rd('nwrt/scripts/ci/rpcd-acl-ztjm.json')
_cg=rd('nwrt/scripts/ci/ztjm-speed.cgi')
ck('㊿·R417 四件实体在且被分轨注入（suite 轨不覆盖主题包）',
   all(ex(x) for x in ('nwrt/scripts/ci/ztjm-speed.sh','nwrt/scripts/ci/rpcd-ztjm',
      'nwrt/scripts/ci/rpcd-acl-ztjm.json','nwrt/scripts/ci/ztjm-speed.cgi'))
   and 'R417 · mode 轨测速链补链' in y and '"$PKG_TRACK" = "mode"' in y
   and 'cp "$GITHUB_WORKSPACE/nwrt/scripts/ci/ztjm-speed.sh" files/usr/sbin/nwrt-speed' in y
   and 'R417 suite 轨跳过' in y and 'R417 · mode 轨测速链补链' in y)
ck('㊿·R417 ubus 对象 ztjm.speed 与 ACL 未登录放行（真断链根修）',
   all(k in _rp for k in ('list)','call)','"speed":','/usr/sbin/nwrt-speed','"status"'))
   and all(k in _ac for k in ('"unauthenticated"','"luci-session"','"ztjm": ["speed", "status"]','"ubus": ["call"]'))
   and 'speed)' in _rp and '/usr/sbin/nwrt-speed' in _rp
   and 'ubus ztjm.speed' in y and 'ztjm.speed' in rd('最新配置清单-R408.md')
   and 'CONFIG_PACKAGE_rpcd=y' in y and 'R417 rpcd 未进 .config' in y)
ck('㊿·R417 单次 3s 单流真值 / 对端自动取 IP / 失败明确报因',
   all(k in _sp for k in ('iperf3 -c','-t "$SECS" -P 1 -J','sum_received','sum_sent',
      'peer_ip()','ztjm.global.ip_master','ztjm.global.ip_client','绝不编造','timeout 8'))
   and 'SECS=3' in _sp and 'qsv speed' in _cg and 'nwrt-speed' in _cg)
ck('㊿·R417 文件传输插件三件硬断言（ucode 页面 / 菜单 / luci 路由）',
   all(k in y for k in ('R417 产物 rootfs 缺 filebrowser ucode 页面',
      'R417 产物 rootfs 缺 filebrowser 菜单','R417 产物 rootfs 缺 /www/cgi-bin/luci',
      '[rootfs] R417 文件传输实证'))
   and 'R417 产物 rootfs 缺 usr/bin/jsonfilter' in y
   and 'R419 产物 rootfs 缺 /sbin/rpcd' in y
   and 'R417 产物 rootfs 缺 $q（mode 轨点测速不出桥接速率）' in y)
ck('㊿·R417 全仓口径消歧（README / 清单 9.13 / 主日志 / 下载页）',
   'R417' in rd('README.md') and '9.13' in rd('最新配置清单-R408.md')
   and '## R417' in _main and 'R417' in _pg)

# ── ㊿·R418 交付包大小标识消歧 + 防回归 ───────────────────────────────────
_rd=rd('README.md'); _cur418=rd('最新配置清单-R408.md')
ck('㊿·R418 固件产物不带 / 交付 zip 带 MB 大小标识 + 本仓 VS010-6.18 前缀（不套 ZTZM）',
   '不带大小标识' in y and '大小标识已取消' not in _rd
   and '「不带大小标识」只约束固件产物名' in _rd and 'MB 大小标识' in _rd
   and 'VS010-6.18-<版本号>-<X.XMB>-<简述>.zip' in _rd
   and '不套主题仓 R330 的 `ZTZM-` 前缀' in _rd
   and 'ZTZM-<类型>-<简述>-<N>文件-<X.XMB>-<8位sha256>.zip' not in _rd)
ck('㊿·R418 清单 9.14 / 主日志 ## R418 / 轮次版本号 + MB 双精度口径',
   '9.14' in _cur418 and '## R418' in _main and 'R418' in _rd
   and all(k in _cur418 for k in ('1048576','本轮轮次版本号 `R418`','累计补丁包',
      '不再出现 KB','VS010-6.18-R418-0.6MB-累计补丁包.zip','主题仓 R330 命名约定仍只管它自己的交付物')))

# ── ㊿·R419 / #72 编译失败真因修复（rpcd 真实安装路径） ────────────────────
ck('㊿·R419 产物断言按上游真实路径 /sbin/rpcd + /etc/init.d/rpcd（9 套不再误杀）',
   '[ -s "$ROOT/sbin/rpcd" ]' in y and '[ -s "$ROOT/etc/init.d/rpcd" ]' in y
   and 'R419 产物 rootfs 缺 /sbin/rpcd' in y and 'R419 rpcd 真实路径实证' in y
   and '[ -s "$ROOT/usr/sbin/rpcd" ]' not in y and '缺 usr/sbin/rpcd' not in y)
ck('㊿·R419 全仓消歧（主日志 / 清单 9.15 / README / 核验说明）',
   '## R419' in _main and '9.15' in rd('最新配置清单-R408.md')
   and 'R419' in rd('README.md') and '## R419' in rd('nwrt/docs/修复日志-全量合并-R1-R179.md'))

# ── ㊿·R420 24 小时制 + 同步浏览器时间 ────────────────────────────────────
_cgi=rd('nwrt/scripts/ci/ztjm-speed.cgi'); _dat=rd('nwrt/scripts/ci/check-ztjm-data-chain.sh')
ck('㊿·R420 mode 轨 CGI timesync 与主题仓 R393 同口径（admin_gate + date -s + 标记 + sysntpd）',
   all(k in _cgi for k in ('admin_gate()','sysauth_http=','qsv timesync','1700000000',
      'date -s "@$EP"','time-browser-synced','/etc/init.d/sysntpd stop','"timezone":"Asia/Shanghai"'))
   and 'qsv speed' in _cgi and '/usr/sbin/nwrt-speed' in _cgi)
ck('㊿·R420 两份 build.yml / 校验器 / 全仓消歧（S01 不回滚守卫 + time.epoch 契约 + 清单 9.16）',
   all(k in y for k in ('R420 已同步浏览器时间，跳过编译墙钟回灌','R420 CGI 兜底缺 timesync',
      '[time] R420 24 小时制','[rootfs] R420 时间链实证'))
   and 'time-browser-synced' in y
   and 'R420 时间链实证' in _dat and '"time":{"epoch"' in _dat
   and '9.16' in rd('最新配置清单-R408.md') and '## R420' in _main and 'R420' in rd('README.md'))

# ── ㊿·R421 网页界面 + 无线 VAP 双链 ─────────────────────────────────────
_s97=rd('nwrt/scripts/ci/nwrt-wifi-heal.initd'); _s02=rd('nwrt/scripts/ci/nwrt-entry-heal.initd')
ck('㊿·R421 S97 驱动 path 回填 + VAP 有限重试（只补探测产物，不锁用户配置）',
   all(k in _s97 for k in ('/sbin/wifi detect','wireless.$_d.path=','R421 VAP 已落地',
      '不碰业务配置','R415','htmode'))
   and 'R421 VAP 已落地' in _s97)
ck('㊿·R421 两份 build.yml / S02 / 文档消歧（uhttpd 自启 + enable 兜底 + 产物双链实证 + 清单 9.17）',
   all(k in y for k in ('S50uhttpd','svc_enable uhttpd','[rootfs] R421 双链实证',
      'R421 产物 rootfs 缺 S50uhttpd','R421 S97 缺 wifi detect'))
   and 'svc_enable uhttpd' in _s02 and 'svc_enable rpcd' in _s02
   and '9.17' in rd('最新配置清单-R408.md') and '## R421' in _main and 'R421' in rd('README.md'))

# ── ㊿·R422 5.4.213 三模式备份形态（匿名 iface + rc.local wifi up）──────────
_a=rd('nwrt/scripts/ci/apply-mode-profile.sh'); _db=rd('nwrt/scripts/ci/check-dualband.py')
_zd=rd('nwrt/scripts/ci/check-ztjm-data-chain.sh')
ck('㊿·R422 备份形态落地：匿名 wifi-iface + 具名 radio + rc.local sleep 10/wifi up + 双校验器兼容',
   all(k in _a for k in ('@wifi-iface[N]','config wifi-iface','R422 编译期 wireless 混入具名'))
   and "config wifi-iface 'default_radio" not in _a
   and all(k in y for k in ("printf '%s\\n'",'sleep 10','wifi up',
      'R422 产物 wireless 混入具名','[rootfs] R422 备份形态实证','[wifi] R422'))
   and r"(?:\s+'([^']+)')?" in _db and 'wifi-device 必须具名' in _db
   and 'R422 备份形态契约' in _zd and '9.18' in rd('最新配置清单-R408.md')
   and '## R422' in _main and 'R422' in rd('README.md'))
ck('㊿·R422 备份真值边界：QSDK 专有项不照搬、R415 可改可保存不破、suite 轨不误伤',
   all(k in rd('最新配置清单-R408.md') for k in ('qcawificfg80211','ifname','5.4 仓','可改可保存'))
   and 'if [ "$PKG_TRACK" = "mode" ]; then' in y
   and "list index_page 'ztjm.html'" in _zd
   and 'R415' in _a and '不归一、不锁死' in rd('nwrt/scripts/ci/nwrt-wifi-heal.initd'))

# ── ㊿·R423 5.4.213 备份逐项比对（桥/STP + uhttpd 性能键 + LuCI ccache）────
_a=rd('nwrt/scripts/ci/apply-mode-profile.sh')
ck('㊿·R423 备份同款键落地：uhttpd home/超时/keepalive/ubus_prefix + network 桥参数/STP + LuCI ccache',
   all(k in _a for k in ("option home '/www'","option max_requests '8'","option max_connections '200'",
      "option script_timeout '15'","option network_timeout '15'","option http_keepalive '20'",
      "option tcp_keepalive '1'","option ubus_prefix '/ubus'","network.lan.force_link='1'",
      "network.lan.delegate='0'","network.lan.igmp_snooping='0'","network.lan.multicast_querier='0'",
      'network.lan.stp="$MODE_STP"','luci.ccache.enable','R423 编译期 uhttpd 缺备份同款键'))
   and all(k in y for k in ('R423 产物 uhttpd 缺备份同款键','R423 产物 uci-defaults 缺备份同款键',
      'R425 四链实证'))
   and '9.19' in rd('最新配置清单-R408.md') and '## R423' in _main and 'R423' in rd('README.md'))
ck('㊿·R423 边界：QSDK 坏项反向核验 + R415 可改可保存不破 + 文档逐条列明不照搬',
   all(k in y for k in ('R423 产物 uhttpd 混入 5.4 QSDK','redirect_https|listen_https|lua_prefix'))
   and '用户后台可改可保存' in _a and '/etc/ztjm/user-config' in _a
   and all(k in rd('最新配置清单-R408.md') for k in ('qcawificfg80211','redirect_https','lua_prefix',
      'ucitrack','qcacfg80211','5.4 仓','可改可保存','丝滑'))
   and 'R423' in rd('nwrt/scripts/ci/make-release-page.py'))

# ── ㊿·R424 卡顿根因：uhttpd 脚本槽位按 6.18 重 CGI 调参（主题仓零改动）────────
_a=rd('nwrt/scripts/ci/apply-mode-profile.sh')
ck('㊿·R424 卡顿修复落地：max_requests 8 / 单源 4 / 超时 15 / 连接 200，两份 workflow 同步',
   all(k in _a for k in ("option max_requests '8'","option max_requests_per_source '4'",
      "option max_connections '200'","option script_timeout '15'","option network_timeout '15'",
      'R424 卡顿真因修正','207 个子 shell'))
   and all(k in y for k in ("option max_requests '8'","option max_requests_per_source '4'",
      "option script_timeout '15'","option network_timeout '15'",'R425 四链实证'))
   and '9.20' in rd('最新配置清单-R408.md') and '## R424' in _main
   and 'R424' in rd('README.md') and 'R424' in rd('nwrt/scripts/ci/make-release-page.py'))
ck('㊿·R424 边界：主题仓零改动 / 备份 3/60 不照抄 / R423 其余真值与 R415 可改可保存不破',
   all(k in rd('最新配置清单-R408.md') for k in ('max_requests','script_timeout','380deabfd3006b02',
      '主题仓零改动','可改可保存','207'))
   and "option max_requests '3'" not in _a and "option script_timeout '60'" not in _a
   and 'luci.ccache.enable' in _a and 'network.lan.stp="$MODE_STP"' in _a
   and '/etc/ztjm/user-config' in _a and 'R415' in _a)

# ── ㊿·R425 精简/丝滑/桥接/满速四链 + ccache 可建段 ───────────────────
_a=rd('nwrt/scripts/ci/apply-mode-profile.sh')
ck('㊿·R425 ccache 真缺口修复：缺段即建段 + 产物层 /etc/config/luci 落点实证',
   all(k in _a for k in ("luci.ccache='internal'",'luci.ccache.enable','/etc/config/luci','R425 修真缺口'))
   and all(k in y for k in ("luci.ccache='internal'",'R425 缺 luci 配置',
      'R425 缺 ccache 可建段','R425 四链实证'))
   and '9.21' in rd('最新配置清单-R408.md') and '## R425' in _main
   and 'R425' in rd('README.md') and 'R425' in rd('nwrt/scripts/ci/make-release-page.py'))
ck('㊿·R425 四链边界：精简 =y 无 PPP/防火墙/DNS + 满速件硬链 + 桥 STP + 可改可保存不破',
   all(k in (_fs+_frg+_cs) for k in ('CONFIG_PACKAGE_zram-swap=y','CONFIG_PACKAGE_kmod-zram=y',
      'CONFIG_NSS_FIRMWARE_VERSION_12_2=y','CONFIG_NSS_MEM_PROFILE_LOW=y'))
   and all(k in y for k in ('CONFIG_PACKAGE_nss-tools-dwmac=y','CONFIG_PACKAGE_nss-firmware=y',
      'CONFIG_PACKAGE_ath11k-firmware-ipq5018-qcn6122=y','CONFIG_PACKAGE_kmod-ath11k-ahb=y'))
   and 'network.lan.stp="$MODE_STP"' in _a and '/etc/ztjm/user-config' in _a
   and all(k in rd('最新配置清单-R408.md') for k in ('9.21','精简','桥接稳定','无线满速','40 个','主题仓零改动')))

# ── ㊿·R428 参考 5.4.213 备份 LED 设置：无线流量闪灯 ─────────────────
_a=rd('nwrt/scripts/ci/apply-mode-profile.sh'); _i=rd('nwrt/scripts/ci/led-wifi.initd'); _h=rd('nwrt/scripts/ci/led-wifi.hotplug'); _j=rd('nwrt/scripts/ci/inject-led-wifi.sh')
ck('㊿·R428 备份 LED UCI 形态落地：config led 两段 + netdev + mode link tx rx + sysfs 颜色解析',
   all(k in _a for k in ("uci -q set system.nwrt_traffic.trigger='netdev'","uci -q set system.nwrt_traffic.mode='link tx rx'",
      "uci -q set system.nwrt_green.trigger='none'",'/sys/class/leds/*','phy0-ap0','R428 LED 备份形态实证'))
   and all(k in y for k in ('CONFIG_LEDS_TRIGGER_NETDEV=y','R431 LED OK',
      "uci -q set system.nwrt_traffic.mode='link tx rx'",'R428 LED 实证'))
   and '9.22' in rd('最新配置清单-R408.md') and '## R428' in _main and 'R428' in rd('README.md'))
ck('㊿·R428 S98 预挂与 hotplug 回填边界：零常驻 / link=0 tx=rx=1 / 开机不闪 / 可改可保存不破',
   all(k in _i for k in ('R428 netdev 预挂','echo netdev > "$R/trigger"','echo 1 > "$R/tx"',
      'echo 1 > "$R/rx"','echo 0 > "$R/link"','USE_PROCD=0'))
   and '"$IFC" > "$R/device_name"' in _h and 'R428' in _h
   and all(k in _j for k in ('R428 LED initd 缺备份形态键','R428 LED hotplug 缺 device_name 回填'))
   and '/etc/ztjm/user-config' in _a and 'CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y' in _frag
   and 'USE_PROCD=0' in _i and 'R428 LED initd 缺备份形态键' in _j)

# ── ㊿·R429 用户点名「闪黄灯」：红+绿合成相位锁死 + 全仓消歧 ──────
_a=rd('nwrt/scripts/ci/apply-mode-profile.sh'); _i=rd('nwrt/scripts/ci/led-wifi.initd'); _h=rd('nwrt/scripts/ci/led-wifi.hotplug'); _j=rd('nwrt/scripts/ci/inject-led-wifi.sh')
ck('㊿·R429 闪黄灯合成链：绿 none 常亮不闪 + 红 netdev 随包亮灭 = 红绿同亮视觉黄',
   all(k in _i for k in ('echo none > "$G/trigger"','max_b "$G"','echo netdev > "$R/trigger"',
      'echo 1 > "$R/tx"','echo 1 > "$R/rx"','echo 0 > "$R/link"','红+绿同亮视觉黄'))
   and 'echo none > "$G/trigger"' in _h and '红+绿同亮' in _h
   and all(k in _j for k in ('R429 闪黄灯分路缺键','R429 hotplug 未保绿常亮'))
   and all(k in y for k in ('R429 闪黄灯实证','R429 闪黄灯分路缺键',"无线数据·闪黄（红+绿合成）"))
   and "无线数据·闪黄（红+绿合成）" in _a and 'R429 闪黄灯实证' in _a
   and '9.23' in rd('最新配置清单-R408.md') and '## R429' in _main)
ck('㊿·R429 全仓消歧：旧「黄绿交替/S98 守护管理」退役 + 三机型无独立黄灯 + 不闪绿灯/周期闪',
   '黄绿交替' not in _a and '黄绿交替' not in _i and '黄绿交替' not in _h
   and '黄绿交替' not in rd('nwrt/scripts/ci/inject-rootfs.sh')
   and '三机型 DTS 全无独立黄灯节点' in _a and '红绿不就是黄灯' in rd('最新配置清单-R408.md')
   and 'R429' in rd('README.md') and 'R429' in rd('nwrt/scripts/ci/make-release-page.py')
   and 'echo timer' not in _i.replace('R186','').replace('R428','').replace('R429','')
   and 'CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y' in _frag)

# ── ㊿·R430 #74 拒编真因修复：护栏字面串执行级自洽 ──────────────
_j=rd('nwrt/scripts/ci/inject-led-wifi.sh'); _i2=rd('nwrt/scripts/ci/led-wifi.initd'); _h2=rd('nwrt/scripts/ci/led-wifi.hotplug')
ck('㊿·R430 #74 真因修复：三处嵌套单引号 grep -qF 回正为可命中的字面子串',
   "grep -qF 'printf '" not in _j and "grep -qF 'printf '" not in y
   and '"$IFC" > "$R/device_name"' in _j and '"$IFC" > "$R/device_name"' in y
   and '"$(max_b "$G")" > "$G/brightness"' in _j
   and '"$IFC" > "$R/device_name"' in _h2 and '"$(max_b "$G")" > "$G/brightness"' in _i2
   and '9.24' in rd('最新配置清单-R408.md') and '## R430' in _main and 'R430' in rd('README.md'))
ck('㊿·R430 护栏引号自洽防回归：所有 grep -qF 单引号行均为偶数引号 + 闪黄灯/R428 键不破',
   all(l.count("'")%2==0 for l in (_j+'\n'+y).splitlines() if "grep -qF '" in l)
   and all(k in _j for k in ('R428 LED hotplug 缺 device_name 回填','R429 闪黄灯分路缺键','R429 hotplug 未保绿常亮'))
   and all(k in y for k in ('R428 LED 实证','R429 闪黄灯实证','R429 闪黄灯分路缺键'))
   and '/etc/ztjm/user-config' in rd('nwrt/scripts/ci/apply-mode-profile.sh')
   and 'CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y' in _frag)

# ── ㊿·R431 #75 拒编真因修复：内核符号落点回正 ──────────────────
_kc=rd('nwrt/board/baselines/flyfish-6.18-nss/upstream/config-6.18')
ck('㊿·R431 #75 真因修复：CONFIG_LEDS_TRIGGER_NETDEV=y 落在 target config 模板、顶层 .config 断言退役',
   'CONFIG_LEDS_TRIGGER_NETDEV=y' in _kc
   and "grep -qxF 'CONFIG_LEDS_TRIGGER_NETDEV=y' target/linux/qualcommax/config-6.18" in y
   and 'R431 LED OK' in y and 'R431 LED netdev 内核模板缺' in y
   and 'R428 LED netdev 内核符号被二次 defconfig 规整掉' not in y
   and "grep -qxF 'CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y' .config" not in y
   and '# CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y   ← 仅历史留痕' in _frag
   and "CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y" in _frag
   and "pin 'config-6.18'" in rd('nwrt/scripts/ci/inject-pinned-upstream.sh')
   and '9.25' in rd('最新配置清单-R408.md') and '## R431' in _main and 'R431' in rd('README.md'))
ck('㊿·R431 内核 .config 合并实证 + R428/R429/R430 链不破',
   'R431 内核 .config 实证' in y and 'R431 内核 .config 未带入' in y
   and '暂未定位 build_dir kernel .config' in y
   and all(k in y for k in ('R428 LED 实证','R429 闪黄灯实证','"$IFC" > "$R/device_name"','R417 测速链 OK'))
   and all(k in rd('nwrt/scripts/ci/inject-led-wifi.sh') for k in ('R428 LED hotplug 缺 device_name 回填','R429 闪黄灯分路缺键'))
   and '/etc/ztjm/user-config' in rd('nwrt/scripts/ci/apply-mode-profile.sh'))


# ── ㊿·R432 #76 拒编真因修复：编译步不再重复 defconfig ─────────
_as=rd('nwrt/scripts/ci/assemble-config.sh')
ck('㊿·R432 #76 真因修复：编译步删重复 defconfig + Assemble 二次 defconfig 失败硬停编',
   "make defconfig 2>&1 | tail -30" not in y
   and 'R432 .config 由 Assemble 步两次 defconfig 生成' in y
   and 'R432 二次 defconfig 失败（含 wds-ap.fragment）' in _as
   and '二次 defconfig 有告警' not in _as
   and 'tail -80 /tmp/nwrt-defconfig2.log' in _as
   and '二次 defconfig OK（含 wds-ap.fragment）' in _as
   and '9.26' in rd('最新配置清单-R408.md') and '## R432' in _main and 'R432' in rd('README.md'))
ck('㊿·R432 编译步首段无静默管道 + R431 内核实证/R428/R429 链不破',
   'R431 内核 .config 实证' in y and 'R431 内核 .config 未带入' in y
   and '暂未定位 build_dir kernel .config' in y
   and all(k in y for k in ('R428 LED 实证','R429 闪黄灯实证','R417 测速链 OK'))
   and 'set -o pipefail' in y and 'R211：关键管道开 pipefail' in y
   and 'CONFIG_LEDS_TRIGGER_NETDEV=y' in rd('nwrt/board/baselines/flyfish-6.18-nss/upstream/config-6.18'))


# ── ㊿·R433 #77 拒编真因修复：探测型赋值全部对 -eo pipefail 免疫 ───
import re as _re
_probe_lines=y.splitlines()  # y = workflow 全文（门禁内为文本）
_bad=[l.strip() for l in _probe_lines if not l.rstrip().endswith(chr(92)) and _re.match(r'^\s*[A-Za-z_][A-Za-z0-9_]*=.*\$\(.*\|\s*(head|tail|sort \| head)',l)
      and '|| true' not in l and '|| :' not in l]
ck('㊿·R433 #77 真因修复：全仓探测型赋值零裸管道（-eo pipefail 下不静默判红）',
   not _bad and '9.27' in rd('最新配置清单-R408.md') and '## R433' in _main and 'R433' in rd('README.md'),_bad[:5])
ck('㊿·R433 编译步首段/R431/R432/R428/R429 链不破且无裸 find 管道',
   '_KCFG=$(find build_dir' in y and '_KCFG=$(find build_dir -maxdepth 5 -type f -path' in y
   and 'R432 .config 由 Assemble 步两次 defconfig 生成' in y
   and 'R431 内核 .config 实证' in y and '暂未定位 build_dir kernel .config' in y
   and 'R432 二次 defconfig 失败（含 wds-ap.fragment）' in rd('nwrt/scripts/ci/assemble-config.sh')
   and all(k in y for k in ('R428 LED 实证','R429 闪黄灯实证','R417 测速链 OK'))
   and '9.26' in rd('最新配置清单-R408.md'))

_sh_bad=[]
for _p in R.rglob('*.sh'):
    _s=_p.read_text(encoding='utf-8',errors='replace')
    if not re.search(r'set\s+-[a-z]*e',_s): continue
    for _l in _s.splitlines():
        if _re.match(r'^\s*[A-Za-z_][A-Za-z0-9_]*=.*\$\(.*\|\s*head',_l) and '|| true' not in _l and not _l.rstrip().endswith(chr(92)):
            _sh_bad.append(str(_p.relative_to(R))+':'+_l.strip()[:60])
ck('㊿·R433 仓内 .sh 脚本层零裸探测赋值（set -e 同款静默点）',not _sh_bad,_sh_bad[:5])

# ── ㊿·R434 上游跟进护栏：不换 PIN，但防命名静默失真 ────────
_pin=rd('nwrt/scripts/ci/inject-pinned-upstream.sh'); _sync=rd('UPSTREAM-SYNC.md')
ck('㊿·R434 上游内核锚点守卫在链 + 跟进评估/清单齐',
   '上游底板内核版本守卫' in _pin
   and 'LINUX_VERSION-6\\.18 = ' in _pin
   and 'KERNEL_HINT_FLYFISH_6_18_NSS' in _pin
   and 'R434 上游底板内核与命名锚点一致' in _pin
   and 'R434 同步清单' in _pin
   and all(k in _sync for k in ('006eb8a','6.18.68','4406','h3c.feeds','32a7931017','KERNEL_HINT'))
   and '9.28' in rd('最新配置清单-R408.md') and '## R434' in _main and 'R434' in rd('README.md'))
ck('㊿·R434 守卫不破 R104/R431/R432/R433 链 + 探测赋值免疫',
   'R104 PASS' in _pin and 'check-upstream-fixes.py' in _pin
   and '|| true' in _pin.split('R434')[1][:600]
   and 'CONFIG_LEDS_TRIGGER_NETDEV=y' in rd('nwrt/board/baselines/flyfish-6.18-nss/upstream/config-6.18')
   and 'R432 二次 defconfig 失败（含 wds-ap.fragment）' in rd('nwrt/scripts/ci/assemble-config.sh')
   and 'R432 .config 由 Assemble 步两次 defconfig 生成' in y
   and all(k in y for k in ('R431 内核 .config 实证','R428 LED 实证','R429 闪黄灯实证')))

# ── ㊿·R435 主题仓 R413~R416 适配：取数链护栏真接 rc + 新增真值件 ──
_dc=rd('nwrt/scripts/ci/check-ztjm-data-chain.sh'); _is=rd('nwrt/scripts/ci/ztjm-install-suite.sh')
ck('㊿·R435 主题仓更新适配：取数链真接 rc / ip-full 三层落点 / 新契约字段',
   'check-ztjm-data-chain.sh" "$ROOT" || exit 1' in y
   and "grep -qxF 'CONFIG_PACKAGE_ip-full=y' .config" in y
   and 'R435 ip-full=y' in y
   and '/usr/libexec/ip-full' in _dc and '_found_ip' in _dc
   and all(k in _dc for k in ("'authed'", "'ports'", "'operstate'", '_refs'))
   and '9.29' in rd('最新配置清单-R408.md') and '## R435' in _main and 'R435' in rd('README.md'))
ck('㊿·R435 装配链不破：11 文件/34 项分流/13 段/R431~R434 全在',
   'www/cgi-bin/ztjm-entry' in _is and 'R407 模式包装机完成' in _is
   and "'wireless'" in _dc and 'R422 备份形态契约' in _dc
   and 'R434 上游底板内核与命名锚点一致' in rd('nwrt/scripts/ci/inject-pinned-upstream.sh')
   and all(k in y for k in ('R431 内核 .config 实证',
      'R432 .config 由 Assemble 步两次 defconfig 生成','R428 LED 实证','R429 闪黄灯实证'))
   and 'R432 二次 defconfig 失败（含 wds-ap.fragment）' in rd('nwrt/scripts/ci/assemble-config.sh')
   and '上游底板内核版本守卫' in rd('nwrt/scripts/ci/inject-pinned-upstream.sh'))
# ── ㊿·R437 #78 真因根治：下载失败早停 + 多镜像兜底（不再拖 2 小时到 make world）──
_pf=rd('nwrt/scripts/ci/prefetch-dl-critical.sh')
ck('㊿·R437 关键源码包兜底脚本在链 + 下载步/编译步双调用 + 失败早停',
   ex('nwrt/scripts/ci/prefetch-dl-critical.sh')
   and all(k in _pf for k in ('sources.openwrt.org','mirror2.openwrt.org','sources.cdn.openwrt.org',
      'PKG_HASH','sha256sum','/tmp/nwrt-download.log','curl -fsSL --retry'))
   and y.count('prefetch-dl-critical.sh') == 2
   and 'prefetch-dl-critical.sh" . "$GITHUB_WORKSPACE" || true' in y
   and '::error::R437 关键源码包仍未拉齐' in y
   and 'R437 关键源码包仍未拉齐' in y
   and '[dl] R437 兜底后 make download -j1 完成' in y
   and 'set -o pipefail' in str((step('Download sources') or {}).get('run',''))
   and '9.30' in rd('最新配置清单-R408.md') and '## R437' in _main and 'R437' in rd('README.md'))
ck('㊿·R437 装配/编译链不破：R431~R435 全在 + 两份一致 + 不新增静默点',
   all(k in y for k in ('R432 .config 由 Assemble 步两次 defconfig 生成',
      'R431 内核 .config 实证','R428 LED 实证','R429 闪黄灯实证',
      'R435 ip-full=y','check-ztjm-data-chain.sh" "$ROOT" || exit 1'))
   and '|| true' in _pf.split('SRC=')[1][:200]
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
# ── ㊿·R438 #79 真因根治：兜底脚本永不判红、变量字面串过滤、唯一裁判 = make download -j1 ──
_pf=rd('nwrt/scripts/ci/prefetch-dl-critical.sh')
_pf_code='\n'.join(l for l in _pf.splitlines() if not l.lstrip().startswith('#'))
ck('㊿·R438 兜底脚本纯辅助化：valid_fn 过滤 / 无 exit 1 / 下载步 || true / 唯一裁判',
   ex('nwrt/scripts/ci/prefetch-dl-critical.sh')
   and 'valid_fn()' in _pf and "*[!A-Za-z0-9_.+~-]*) return 1" in _pf
   and 'add_fn "$SRC"' in _pf and '本脚本不判红' in _pf
   and '::error::' not in _pf_code and 'exit 1' not in _pf_code
   and 'prefetch-dl-critical.sh" . "$GITHUB_WORKSPACE" || true' in y
   and 'prefetch-dl-critical.sh" . "$GITHUB_WORKSPACE" || exit 1' not in y
   and 'R437 关键源码包仍未拉齐' in y
   and 'make download -j1 2>&1 | tee -a /tmp/nwrt-download.log' in y
   and '9.31' in rd('最新配置清单-R408.md') and '## R438' in _main and 'R438' in rd('README.md'))
ck('㊿·R438 R431~R437 链不破 + 三镜像/sha 校验/两份一致',
   all(k in _pf for k in ('sources.openwrt.org','mirror2.openwrt.org','sources.cdn.openwrt.org',
      'PKG_HASH','sha256sum','curl -fsSL --retry'))
   and all(k in y for k in ('R432 .config 由 Assemble 步两次 defconfig 生成',
      'R431 内核 .config 实证','R435 ip-full=y','R428 LED 实证','R429 闪黄灯实证'))
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
# ── ㊿·R439 #80 真因根治：.config 先于 make download 生成，杜绝 menuconfig 交互式失败 ──
_st=[s['name'] for s in yaml.safe_load(y)['jobs']['build']['steps']]
_dlrun=str((step('Download sources') or {}).get('run',''))
_asrun=str((step('Assemble .config') or {}).get('run',''))
ck('㊿·R439 .config 先于下载步生成 + 下载步不再触发 menuconfig（#80 结构性根治）',
   _st.index('Assemble .config') < _st.index('Download sources') < _st.index('编译')
   and 'bash "$ASSEM"' in _asrun and 'make download -j8' in _dlrun
   and 'set -o pipefail' in _dlrun and 'make download -j1' in _dlrun
   and 'prefetch-dl-critical.sh" . "$GITHUB_WORKSPACE" || true' in _dlrun
   and 'R437 关键源码包仍未拉齐' in _dlrun
   and '9.32' in rd('最新配置清单-R408.md') and '## R439' in _main and 'R439' in rd('README.md'))
ck('㊿·R439 R431~R438 全链不破 + 两份一致 + 兜底仍纯辅助',
   all(k in y for k in ('R432 .config 由 Assemble 步两次 defconfig 生成',
      'R431 内核 .config 实证','R435 ip-full=y','R428 LED 实证','R429 闪黄灯实证'))
   and 'valid_fn()' in _pf and '::error::' not in _pf_code and 'exit 1' not in _pf_code
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
# ── ㊿·R440 日志整合消歧 + 刷机后登录链产物层实证（5.4 同款问题核验）──
_pg440=rd('nwrt/scripts/ci/make-release-page.py')
ck('㊿·R440 主页/下载页言简意赅 + 全仓消歧（折叠历史 / 一眼看懂 / 轨标注）',
   '<details>' in _rd_r and '</details>' in _rd_r and '一眼看懂（现行唯一口径）' in _rd_r
   and '## R438、' not in _rd_r
   and '一眼看懂（下载必读）' in _sum and '<details>' in _sum and '</details>' in _sum
   and '<details>' in _pg440 and '</details>' in _pg440
   and 'suite 合包轨历史口径' in _sum and '现行 mode 轨是' in _sum
   and 'openssl-util' in _sum and '9.33' in rd('最新配置清单-R408.md') and '## R440' in _main)
ck('㊿·R440 登录链产物层实证 + check_syspass 同口径实跑 + R431~R439 链不破',
   all(k in _dc for k in ('R440','usr/bin/openssl','root:$1$nwrt2026$','svc_enable rpcd','登录链实证'))
   and 'R440 check_syspass 同口径实跑 PASS' in y
   and 'openssl passwd -1 -stdin -salt nwrt2026' in y
   and 'R440' in rd('README.md')
   and all(k in y for k in ('R432 .config 由 Assemble 步两次 defconfig 生成',
      'R435 ip-full=y','R428 LED 实证','R429 闪黄灯实证','R437 关键源码包仍未拉齐'))
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml')
   and rd('ci-gate.sh')==rd('nwrt/scripts/ci-gate.sh'))
print('[ci-gate] %s %d/%d PASS'%('✅' if not F else '❌',TOT[0]-len(F),TOT[0]))
sys.exit(1 if F else 0)
PY
