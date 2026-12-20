#!/bin/sh
# VS010-6.18 R169 编译前门禁：只查会让 CI 拒跑/白屏/配置丢失/实时数据失效的硬条件
set -eu
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
ROOT=$(pwd); REPO=$(cd "$ROOT/.." && pwd)
python3 - <<'PY'
import pathlib,hashlib,yaml,re,subprocess,sys,os
ROOT=pathlib.Path.cwd(); REPO=ROOT.parent
F=[]; TOT=[0]
def ck(name,cond,detail=''):
    TOT[0]+=1
    if cond: print('  PASS ',name)
    else: print('  FAIL ',name,'|',str(detail)[:220]); F.append(name)
def rd(p,enc='utf-8'):
    try: return (REPO/p if not (ROOT/p).is_file() else ROOT/p).read_text(encoding=enc)
    except Exception as e: return ''
def ex(p): return (REPO/p).is_file() or (ROOT/p).is_file()
# ① YAML / 两份一致 / 无冲突标记
try:
    y=(REPO/'.github/workflows/build.yml').read_text(encoding='utf-8'); d=yaml.safe_load(y)
    ck('① build.yml YAML 可解析',bool(d))
except Exception as e: print('[ci-gate] ❌ YAML 解析失败',e); sys.exit(1)
ck('① 两份 workflow 逐字节一致',(REPO/'.github/workflows/build.yml').read_bytes()==(ROOT/'.github/workflows/build.yml').read_bytes())
ck('① 无 git 冲突标记',not any(k in y for k in ('<<<<<<<','=======','>>>>>>>')))
# ② 所有 run 块 bash -n 且表达式不超红线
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
# ③ 关键脚本 / 门禁自身
for p in ['nwrt/scripts/ci/inject-rootfs.sh','nwrt/scripts/ci/inject-bdf.sh','nwrt/scripts/ci/inject-dts.sh','nwrt/scripts/ci/assemble-config.sh','nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh','nwrt/scripts/ci/keep-five.sh','nwrt/scripts/ci/verify-runtime-contract.sh','nwrt/scripts/ci/verify-rootfs.py','nwrt/config/gen-config.sh']:
    ck('③ 脚本存在 '+p,ex(p))
for p in ['nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh','nwrt/scripts/ci/keep-five.sh','nwrt/scripts/ci/verify-runtime-contract.sh','nwrt/scripts/ci/inject-rootfs.sh','nwrt/scripts/ci/inject-bdf.sh']:
    q=ROOT/p if (ROOT/p).is_file() else REPO/p
    ck('③ sh -n '+p,subprocess.run(['sh','-n',str(q)],capture_output=True).returncode==0)
# ④ 配置文件还在
CONF=['nwrt/config/wds-ap.fragment','nwrt/config/gen-config.sh','nwrt/config/common.seed','nwrt/config/flyfish-6.18-nss.seed','nwrt/config/plugin-manifest.conf','nwrt/config/small-assets.manifest','nwrt/config/ztjm.feed.snippet','nwrt/feeds.conf.default','nwrt/baseline.env','nwrt/files.manifest','nwrt/files/etc/config/network','nwrt/files/etc/config/system','nwrt/files/etc/config/luci','nwrt/files/etc/config/wireless','nwrt/files.ap/etc/config/network','nwrt/files.wds/etc/config/wireless','theme-ztjm.fragment','verify-rootfs.py','主题仓对接约定-R190.md','切勿删除-保留清单.md']
ck('④ 配置文件/清单全在',all(ex(p) for p in CONF),[p for p in CONF if not ex(p)])
# ⑤ IP / 时区 / NTP / 默认主题
net=(REPO/'nwrt/files/etc/config/network').read_text(); sysc=(REPO/'nwrt/files/etc/config/system').read_text(); luc=(REPO/'nwrt/files/etc/config/luci').read_text()
ck('⑤ 首次默认IP 172.10.10.241','172.10.10.241' in net)
ck('⑤ 时区 Asia/Shanghai','Asia/Shanghai' in sysc)
ck('⑤ NTP客户端 172.10.10.254','172.10.10.254' in sysc)
ck('⑤ 默认主题 /luci-static/ztjm','/luci-static/ztjm' in luc)
# ⑥ 主题自带包 / 实时数据
Z=REPO/'nwrt/vendor/ztjm-theme'
ck('⑥ 6.18 主题资源齐',all((Z/'resources-6.18'/f).is_file() for f in ['cascade.css','ztjm.js','admin.ut','ap.ut','wds.ut']))
ck('⑥ 5.4 主题资源齐',all((Z/'resources-5.4'/f).is_file() for f in ['cascade.css','ztjm.js','admin.htm','ap.htm','wds.htm']))
mf=(REPO/'nwrt/files.manifest').read_text()
ck('⑥ 实时数据 CGI 已登记 manifest','www/cgi-bin/ztjm-data' in mf and 'etc/uci-defaults/30_ztjm-rpcd' in mf)
ck('⑥ 实时数据 CGI 与 uci-defaults 在',(REPO/'nwrt/files/www/cgi-bin/ztjm-data').is_file() and (REPO/'nwrt/files/etc/uci-defaults/30_ztjm-rpcd').is_file())
ck('⑥ jsonfilter 已勾选','CONFIG_PACKAGE_jsonfilter=y' in (REPO/'nwrt/config/wds-ap.fragment').read_text())
# ⑦ files.manifest 零缺件 / 零孤儿
files={q.relative_to(REPO/'nwrt/files').as_posix() for q in (REPO/'nwrt/files').rglob('*') if q.is_file()}
man={l.strip() for l in mf.splitlines() if l.strip() and not l.startswith('#')}
ck('⑦ nwrt/files 零孤儿',not(files-man),sorted(files-man)[:3])
ck('⑦ files.manifest 零缺件',not(man-files),sorted(man-files)[:3])
# ⑧ 编译链 / 保留5
names=' '.join(str(st.get('name','')) for st in d['jobs']['build']['steps'])
for n in ['合并 rootfs','拉取主题仓界面','核验主题/界面/实时数据/配置','固件内容回读','Download sources','Assemble .config','编译','定位产物并改名','上传本套']:
    ck('⑧ 编译链含 '+n,n in names)
ck('⑧ keep-five job 在且仅编译成功后跑','keep-five' in d['jobs'] and "needs.build.result == 'success'" in str(d['jobs']['keep-five'].get('if','')))
ck('⑧ 编译时只留5条编译条目','编译时只留5条编译条目' in str(d['jobs']['meta']['steps']))
ck('⑧ 产物定位 head -5','head -5' in y)
ck('⑧ inject-rootfs 在 inject-bdf 前',y.find('inject-rootfs.sh')<y.find('inject-bdf.sh'))
# ⑨ 根 CHECKSUMS 自洽 + 无未登记文件
cs=(REPO/'CHECKSUMS.sha256').read_text().splitlines(); listed=set(); bad=[]
for l in cs:
    try: h,rel=l.split(None,1)
    except: continue
    rel=rel.strip(); listed.add(rel); q=REPO/rel
    if not q.is_file() or hashlib.sha256(q.read_bytes()).hexdigest()!=h: bad.append(rel)
ck('⑨ 根 CHECKSUMS 全自洽',not bad,bad[:3])
orph=sorted({q.relative_to(REPO).as_posix() for q in REPO.rglob('*') if q.is_file() and q!=(REPO/'CHECKSUMS.sha256') and '.git' not in q.relative_to(REPO).parts}-listed)
ck('⑨ 仓内无未登记文件',not orph,orph[:3])
# ⑩ 大小标识 / 离线包 / UBOOT / BDF
ck('⑩ 包大小标识写在唯一主日志里','包大小标识' in rd('nwrt/docs/修复日志-全量合并-R1-R179.md'))
ck('⑩ 86MB离线包在',(REPO/'nwrt/vendor/dl/ath11k-legacy-firmware-2024-03-14~795809c7.tar.zst').is_file())
ck('⑩ 三机型UBOOT在',len(list((REPO/'最新UBOOT-RAX3000Q-VS010X64').rglob('*.mbn')))>=3)
ck('⑩ 三机型BDF在',len(list((REPO/'nwrt/board').rglob('board-*')))>=6)
# ⑪ R170 · 输入 IP 直达最新主题界面 / apk 拉取链 / 与原主题零冲突
ck('⑪ R170 拉取脚本在',ex('nwrt/scripts/ci/ztjm-fetch-apk.sh') and ex('nwrt/scripts/ci/ztjm-entry.sh'))
for p11 in ['nwrt/scripts/ci/ztjm-fetch-apk.sh','nwrt/scripts/ci/ztjm-entry.sh']:
    q=ROOT/p11 if (ROOT/p11).is_file() else REPO/p11
    ck('⑪ sh -n '+p11,subprocess.run(['sh','-n',str(q)],capture_output=True).returncode==0)
ck('⑪ 跳转页在且已登记 manifest',(REPO/'nwrt/files/www/ztjm.html').is_file() and 'www/ztjm.html' in mf)
ck('⑪ 跳转页含占位符(编译期才烤死)','__ZTJM_PROFILE__' in (REPO/'nwrt/files/www/ztjm.html').read_text())
u=(REPO/'nwrt/files/etc/config/uhttpd').read_text()
lf=(REPO/'nwrt/files/etc/init.d/luci-fix').read_text()
ir=(REPO/'nwrt/scripts/ci/inject-rootfs.sh').read_text()
vr=(REPO/'nwrt/scripts/ci/verify-rootfs.py').read_text()
ck('⑪ 四处入口值一致=ztjm.html',all("'ztjm.html'" in t for t in (u,lf,ir,vr)))
ck('⑪ luci-fix 不再写回 index.html',"index_page='index.html'" not in lf)
ck('⑪ 主题下拉注册 ZTJM','luci.themes.ZTJM' in lf and 'grep -q "luci.themes.ZTJM"' in ir)
ck('⑪ 原自研主界面保留（/index.html 作兼容入口）',(REPO/'nwrt/files/www/index.html').is_file())
ck('⑪ 高级后台兼容皮硬断言仍在',all(k in ir for k in ('R148 左栏品牌','R149 图标皮段','R150 默认界面缺 in-flight','R141 缺默认界面')) and 'R103-UBNT' in vr)
ck('⑪ build.yml 三个 R170 step',all(k in y for k in ('拉取主题仓安装包并落地（R170','生成 ZTJM 根入口（R170）','核验主题/界面/实时数据/配置（R170')))
ck('⑪ apk 脚本按单包 ztjm-suite 取最新Release',all(k in rd('nwrt/scripts/ci/ztjm-fetch-apk.sh') for k in ('ztjm-suite','latest-release.json','releases')))
ck('⑪ apk 脚本不写 mediaurlbase/不装standalone','不装 30_luci-theme-ap-wds-ztjm' in (REPO/'nwrt/scripts/ci/ztjm-fetch-apk.sh').read_text())
ck('⑪ 契约脚本查入口链','index_page=' in rd('nwrt/scripts/ci/verify-runtime-contract.sh'))
# ⑫ R172 · 参考 5.4 仓运行方式（静态矩阵 / printf 单行 / gh api 保留5）+ 防白屏补齐
import re as _re
_bs=d['jobs']['build']['steps']; _bj=d['jobs']['build']
_m=d['jobs']['build']['strategy']['matrix']
ck('⑫ R175 静态矩阵 3×2（image 不进矩阵）',_m.get('device')==['vs010','rax3000q','mr3000d-ci'] and _m.get('profile')==['wds','ap'] and 'image' not in _m)
ck('⑫ R172 无 fromJSON 动态矩阵','include: ${{ fromJSON' not in y and 'fromJSON(needs' not in y)
ck('⑫ R172 无生成矩阵 step',not any(x.get('name')=='生成矩阵' for x in _bs))
ck('⑫ R172 Gate step 在且用 printf 单行',any(x.get('id')=='gate' for x in _bs) and "printf 'go=%s" in str([x for x in _bs if x.get('id')=='gate'][0].get('run','')))
_noif=[x.get('name') or x.get('uses') for x in _bs if x.get('id')!='gate' and 'steps.gate.outputs.go' not in str(x.get('if',''))]
ck('⑫ R172 全部 build step 带 Gate if',not _noif,_noif[:3])
ck('⑫ R172 meta 清理用 gh api + continue-on-error','gh api' in str(d['jobs']['meta']['steps']) and d['jobs']['meta']['steps'][0].get('continue-on-error') is True)
ck('⑫ R172 meta 在 build 之前','meta' in str(_bj.get('needs')))
ck('⑫ R172 quoted heredoc 内无 shell 变量',not [v for st in [x for j in d['jobs'].values() for x in j.get('steps',[])] if isinstance(st.get('run'),str) for mm in _re.finditer(r"<<'(PY)'",st['run']) for v in _re.findall(r'\$[A-Za-z_][A-Za-z0-9_]*',st['run'][mm.end():].split('\nPY')[0]) if v.startswith('$GITHUB')])
_ctr=[x for x in _bs if '核验主题/界面/实时数据/配置' in str(x.get('name'))]
ck('⑫ R171 契约 step 带 NWRT_PROFILE',bool(_ctr) and 'NWRT_PROFILE' in str(_ctr[0].get('env',{})))
ck('⑫ R175 产物命名对齐','VS010-6.18-R175-' in y)
ck('⑫ 保留5·编译时清理 step 在','编译时只留5条编译条目' in str(d['jobs']['meta']['steps']))
ck('⑫ 保留5·keep-five job 在','keep-five' in d['jobs'] and "needs.build.result == 'success'" in str(d['jobs']['keep-five'].get('if','')))
ck('⑫ 保留5·keep-five.sh 在且可跑',ex('nwrt/scripts/ci/keep-five.sh') and subprocess.run(['sh','-n',str(REPO/'nwrt/scripts/ci/keep-five.sh')],capture_output=True).returncode==0)
ck('⑫ 保留5·产物 head -5','head -5' in y)
ck('⑫ R171 verify-rootfs 主题断言对齐 ztjm',"t('etc/config/luci', '/luci-static/ztjm'" in rd('nwrt/scripts/ci/verify-rootfs.py'))
ck('⑫ R171 verify-rootfs 不再硬要 ubnt',"t('etc/config/luci', '/luci-static/ubnt')" not in rd('nwrt/scripts/ci/verify-rootfs.py'))
# ⑬ R172 · 参考 5.4 仓 R193/R196 的真 bug 修复
ck('⑬ R172 三路兜底补齐 step 在',any('三路兜底补齐' in str(x.get('name')) for x in _bs))
ck('⑬ R172 补齐脚本在且可跑',ex('nwrt/scripts/ci/ztjm-fill-vendor.sh') and subprocess.run(['sh','-n',str(REPO/'nwrt/scripts/ci/ztjm-fill-vendor.sh')],capture_output=True).returncode==0)
ck('⑬ R172 取数转发层在',ex('nwrt/files/www/www/cgi-bin/ztjm-data'))
ck('⑬ R172 转发层登记 manifest','www/www/cgi-bin/ztjm-data' in rd('nwrt/files.manifest'))
ck('⑬ R172 契约查转发层','www/www/cgi-bin/ztjm-data' in rd('nwrt/scripts/ci/verify-runtime-contract.sh'))
ck('⑬ R172 转发层转真实 CGI','exec /www/cgi-bin/ztjm-data' in rd('nwrt/files/www/www/cgi-bin/ztjm-data'))
ck('⑬ R172 补齐脚本只补缺不覆盖','[ -s "$d" ] && return 0' in rd('nwrt/scripts/ci/ztjm-fill-vendor.sh'))
ck('⑬ R172 补齐脚本含防白屏断言','ZTJM_REQUIRED' in rd('nwrt/scripts/ci/ztjm-fill-vendor.sh'))
ck('⑬ R172 两份 build.yml 一致',open(str(REPO/'.github/workflows/build.yml'),'rb').read()==open(str(REPO/'nwrt/.github/workflows/build.yml'),'rb').read())
# ⑭ R174 · 旧 UBNT 主题「抢回链」清零（主题真值源唯一 = ZTJM）
eg=(REPO/'nwrt/files/etc/init.d/nwrt-entry-guard').read_text()
uc=(REPO/'nwrt/files/etc/nwrt/user.cfg').read_text()
ac=(REPO/'nwrt/files/usr/sbin/nwrt-apply-config').read_text()
ck('⑭ S99 入口守卫不抢回 index.html',"uci -q set uhttpd.main.index_page='ztjm.html'" in eg and "uci -q set uhttpd.main.index_page='index.html'" not in eg)
ck('⑭ user.cfg 出厂主题=ztjm','theme=ztjm' in uc and 'theme=ubnt' not in uc)
ck('⑭ apply-config THEME 白名单 ZTJM 唯一','case "$THEME" in ztjm)' in ac and 'ubnt|bootstrap' not in ac)
ck('⑭ luci-fix 不再以 ubnt 为初值/不再按 ubnt 覆盖层设回','  theme=ztjm' in lf and '  theme=ubnt' not in lf and '按 ubnt 覆盖层设回' not in lf)
ck('⑭ 运行期自检期望 ztjm.html','应 ztjm.html' in rd('nwrt/files/usr/sbin/nwrt-entry-check'))
ck('⑭ 历史自检不再硬要 ubnt',"'/luci-static/ubnt'" not in rd('nwrt/scripts/offline-check.sh') and "mediaurlbase '/luci-static/ztjm'" in rd('nwrt/scripts/verify-rootfs-map.sh'))
ck('⑭ 两份 ci-gate 一致',open(str(REPO/'ci-gate.sh'),'rb').read()==open(str(REPO/'nwrt/scripts/ci-gate.sh'),'rb').read())
# ⑮ R175 · 参考 5.4 仓 r29.31：6 套编译，每套一次 make 自动出 UBOOT 刷机包 + SYS 升级包
_art=[x for x in _bs if '定位产物并改名' in str(x.get('name'))]
_up=[x for x in _bs if x.get('uses')=='actions/upload-artifact@v4']
_gate=[x for x in _bs if x.get('id')=='gate'][0]
ck('⑮ 组合数 = 6（3×2）',len(_m.get('device',[]))*len(_m.get('profile',[]))==6)
ck('⑮ build.yml 无 matrix.image / inputs.image','matrix.image' not in y and 'inputs.image' not in y)
ck('⑮ Gate 无 IMG_IN','IMG_IN' not in str(_gate.get('env',{})) and 'IMG_IN' not in str(_gate.get('run','')))
ck('⑮ Assemble 不再传 --image','--image "${{ matrix.image }}"' not in y)
ck('⑮ 定位产物一次收两类',bool(_art) and all(k in str(_art[0].get('run','')) for k in ("*-factory.bin","*-sysupgrade.bin","head -5")))
ck('⑮ 无原生 sysupgrade 时复制兜底（照 5.4 如实写明）',bool(_art) and '内容逐字节相同' in str(_art[0].get('run','')))
ck('⑮ 上传名不含 image',bool(_up) and 'matrix.image' not in str(_up[0].get('with',{})) and 'VS010-6.18-R175-' in str(_up[0].get('with',{})))
ck('⑮ 编译 step 仍只一次主 make（R181 失败降级重试不算拆分）',(lambda c: 1<=c<=3)(sum(str(x.get('run','')).count('make -j') for x in _bs)))
ck('⑮ 汇总写 6 套 / 12 份','6 套编译 / 每套自动出 2 份 = 12 份固件' in y)
# ⑯ R177 · 日志治理（大原则第 7 条：docs 日志类只 1 份，逐轮追加不新建）
_logs=sorted((REPO/'nwrt/docs').glob('修复日志-全量合并-*.md'))
_main=rd('nwrt/docs/修复日志-全量合并-R1-R179.md')
_cur=rd('VS010-6.18-配置清单-R179.md')
import re as _re16
_frag=[p.name for p in list(REPO.glob('*'))+list((REPO/'nwrt/docs').glob('*'))
       if p.is_file() and _re16.search(r'^(核验日志-|清单-R\d|逐行检查报告-|包大小标识-核验|配置与保留5-核验清单|本次改了什么-)|上传逐字核验报告|主题集成修复说明',p.name)]
ck('⑯ docs 日志类恰好 1 份',len(_logs)==1,[p.name for p in _logs])
ck('⑯ 主日志文件名到 R179',bool(_logs) and _logs[0].name=='修复日志-全量合并-R1-R179.md')
ck('⑯ 主日志标题到最新轮','R1 → R179' in _main)
ck('⑯ 主日志逐轮追加 R153–R179 章节',all(f'## R{n}' in _main for n in (153,158,159,160,161,162,163,164,165,166,167,168,169,170,171,172,173,174,175,176,177,178,179)))
ck('⑯ 主日志含大小标识溯源','包大小标识' in _main or 'sha256' in _main)
ck('⑯ 仓根零日志/核验碎片',not _frag,_frag[:5])
ck('⑯ 唯一现行配置清单在且含现行真值',all(k in _cur for k in ('6.18.64','12.2-156 LOW','172.10.10.241','6 套','12 份','/luci-static/ztjm','日志合并精简')))
ck('⑯ 两份 ci-gate 一致',open(str(REPO/'ci-gate.sh'),'rb').read()==open(str(REPO/'nwrt/scripts/ci-gate.sh'),'rb').read())
# ⑰ R177 · 编译前主题包核验 / 版本可查 / 日志清理（用户：版本变了也要拉得到、装得对、能长用）
_pf=rd('nwrt/scripts/ci/ztjm-preflight.sh')
_fa=rd('nwrt/scripts/ci/ztjm-fetch-apk.sh')
_fv=rd('nwrt/scripts/ci/ztjm-fill-vendor.sh')
_vc=rd('nwrt/scripts/ci/verify-runtime-contract.sh')
_cl=rd('nwrt/scripts/clean-logs.sh')
ck('⑰ 编译前核验脚本在',ex('nwrt/scripts/ci/ztjm-preflight.sh'))
ck('⑰ build.yml 有 preflight step 且两份一致',
   'ztjm-preflight.sh' in y and '编译前核验主题仓最新包' in y
   and open(str(REPO/'.github/workflows/build.yml'),'rb').read()==open(str(ROOT/'.github/workflows/build.yml'),'rb').read())
ck('⑰ preflight 三路取最新不硬锁',all(k in _pf for k in ('/releases/latest','/releases?per_page=20','/tags','ZTJM_REQUIRE_LATEST')))
ck('⑰ preflight 双路径/缓存/内容契约+零常驻',all(k in _pf for k in ('/releases/latest','raw.githubusercontent.com','.ztjm-preflight-cache','.ready','USE_PROCD=1','ZTJM_PKG_SRC_MODE','css/cascade.css')))
ck('⑰ fetch-apk 锁 tag/吃缓存/异常不红 step',all(k in _fa for k in ("ZTJM_PKG_TAG",".ztjm-preflight-cache","USE_CACHE","require(","except Exception","sys.exit(1 if STRICT else 0)","ZTJM_THEME_VER")))
ck('⑰ fill-vendor/契约双查 tag 与长稳',all(k in _fv+_vc for k in ('ZTJM_LATEST_OK','ZTJM_PKG_SRC','raw-tag','ZTJM_THEME_VER','ZTJM_KERNEL=6.18','USE_PROCD=1')))
ck('⑰ 清理日志脚本在且默认 dry-run',ex('nwrt/scripts/clean-logs.sh') and 'DRY-RUN' in _cl and '--apply' in _cl and 'KEEP_PREFIX' in _cl)
ck('⑰ 主日志 R177 + 现行清单 R177',
   bool(_logs) and _logs[0].name=='修复日志-全量合并-R1-R179.md' and 'R1 → R179' in _main and '## R179' in _main
   and all(k in _cur for k in ('编译前主题包核验','ztjm-preflight','clean-logs')))

ck('⑰ 两脚本逐 gzip member 解包（包能装进固件）','zlib.decompressobj' in _pf and 'zlib.decompressobj' in _fa and 'os.path.normpath' in _fa)
ck('⑰ preflight 缓存复制不依赖 copystat','shutil.copyfile(sp,dp)' in _pf and 'shutil.copytree(TMP,CACHE)' not in _pf)
ck('⑰ Lua 判据只拦 5.4 主题头（单包集合 S）','混入 5.4 Lua 主题头模板' in _pf and "'themes/' in p" in _pf)
# ⑱ R178 · 安装包能编进固件 / 能装好 / 能正常使用（用户：装不上不就白弄了）
_pk=rd('nwrt/scripts/ci/ztjm-fetch-apk.sh'); _co=rd('nwrt/scripts/ci/verify-runtime-contract.sh')
_fv2=rd('nwrt/scripts/ci/ztjm-fill-vendor.sh'); _mn=rd('nwrt/files.manifest')
ck('⑱ suite 单包全量通用落地（不再硬编码清单）',"os.walk(SUITE)" in _pk and '单包按原路径全量落地' in _pk and 'SKIP=' in _pk)
ck('⑱ preflight suite必件/抢主题/sha256/raw全量',all(k in _pf for k in ('SUITE_MUST','会抢主题/入口','sha256','raw ←','Primary policy','SUITEC')))
ck('⑱ 预置层 13 个真实必件在',all((REPO/'nwrt/files'/x).is_file() for x in
   ['usr/sbin/ztjm-role','usr/sbin/ztjm-update','usr/libexec/rpcd/ztjm','usr/lib/ztjm/ztjm-role.js',
    'www/cgi-bin/ztjm-role','etc/init.d/ztjm-role','etc/uci-defaults/31_ztjm-plugin-policy',
    'etc/ztjm/plugin-policy-6.18.conf','usr/lib/ztjm/policy/plugin-policy-6.18.conf']))
ck('⑱ manifest 登记 role 全量必件',all(x in _mn for x in ('usr/sbin/ztjm-update','usr/lib/ztjm/policy/plugin-policy-6.18.conf','etc/uci-defaults/31_ztjm-plugin-policy')))
ck('⑱ fill-vendor 补 13 项必件','③之二 R178' in _fv2 and '$PRE/$qe' in _fv2)
ck('⑱ 契约 12 项必件/不瞎编/转发层/不抢主题',all(k in _co for k in ('[R178] ✅ 安装包 12 项必件齐',"var NA = '--'",'exec /www/cgi-bin/ztjm-data','uci-defaults 抢主题')))
ck('⑱ 主题仓发版契约在且含"不需手填版本号"',ex('nwrt/docs/主题仓发版契约-R179.md') and '不需要固件仓（或用户）手动提供版本号' in rd('nwrt/docs/主题仓发版契约-R179.md'))
ck('⑱ 主日志 R178 章节 + 配置清单 R178 现行口径','## R178 ' in _main and '## R178 ' in _cur or ('## R179' in _main and '十二、安装包能装好' in _cur))
# ⑱之二 R178 · 未签名 apk / 3 个包一起拉（用户："apk 未签名安装需 --allow-untrusted"、"是一并拉取还是拉一个"）
ck('⑱ 编译期不 apk add（未签名不该拦编固件）',
   '#  · 不在编译期 apk add / opkg install' in _pk and "不 apk add" in _pf
   and "不在编译期 `apk add`" in _cur)
ck('⑱ 运行期更新器已带 --allow-untrusted',
   'apk add --allow-untrusted $FILES' in rd('nwrt/files/usr/sbin/ztjm-update'))
ck('⑱ 单包 ztjm-suite 一并核验/落地（R179 取代三包口径）',
   "WANT=['ztjm-suite']" in _pf and 'x-ztjm-suite' in _pk and 'ztjm-suite 单包按原路径全量落地' in _pk)
ck('⑱ 发版契约含未签名/单包口径',
   all(k in rd('nwrt/docs/主题仓发版契约-R179.md') for k in ('--allow-untrusted','单包','未签名')))
ck('⑱ 业务页同源补/异常也写版本标识','PRE=os.path.join(WS,\'nwrt\',\'files\')' in _pk and 'write_marks()' in _pk and 'return sz' in _pk)
ck('⑱ 仓内固化 tag 锚点 ZTJM_TAG 在',ex('nwrt/vendor/ztjm-theme/resources-6.18/ZTJM_TAG') and rd('nwrt/vendor/ztjm-theme/resources-6.18/ZTJM_TAG').strip().startswith('v'))
ck('⑱ 最坏网络 CGI 兜底在两处','异常回退：rpcd CGI' in _pk and 'fill "$PRE/www/cgi-bin/ztjm-data"' in _fv2)
# ⑲ R179 · 单包 ztjm-suite / 6.18 内核·系统版本匹配性（用户：只要拉一个包 + 别刷机后用不了）
_pk2=rd('nwrt/scripts/ci/ztjm-fetch-apk.sh'); _pf2=rd('nwrt/scripts/ci/ztjm-preflight.sh')
_co2=rd('nwrt/scripts/ci/verify-runtime-contract.sh'); _fv3=rd('nwrt/scripts/ci/ztjm-fill-vendor.sh')
ck('⑲ 固定资产清单 schema5 优先',"latest-release.json" in _pf2 and 'schema' in _pf2 and 'fetch_json' in _pf2 and 'single_package' in _pf2)
ck('⑲ 只认 apk 排除 5.4/ipk',"'5.4' in n" in _pf2 and "n.endswith('.apk')" in _pf2 and "n.startswith('ztjm-suite')" in _pk2)
ck('⑲ 编译期不 apk add / 签名不拦编','不在编译期 apk add' in _pk2 and 'DEPENDS' not in _pk2)
ck('⑲ 单包全量落地按原路径（跳过 standalone）',"os.walk(SUITE)" in _pk2 and '30_luci-theme-ap-wds-ztjm' in _pk2 and 'SKIP=' in _pk2)
ck('⑲ 在线新版覆盖根级 css/js 与静态页（不残留旧皮）','在线新版优先' in _pk2 and "TC+p+'.ut'" in _pk2)
ck('⑲ 版本标识单包口径 + 异常内联兜底',all(k in _pk2 for k in ('ZTJM_PKG_NAME=ztjm-suite','ZTJM_SINGLE_PACKAGE=1','ZTJM_PKG_APK_COUNT=1','内联最小标识兜底')))
ck('⑲ 内容契约拦 5.4 Lua 主题头/抢主题/常驻',all(k in _pf2 for k in ("'themes/' in p",'抢主题/入口','USE_PROCD=1')))
ck('⑲ 版本适配矩阵/中文/keep.d 预置层齐',all(ex('nwrt/files/'+x) for x in
   ['etc/uci-defaults/32_ztjm-version-adapt','etc/ztjm/version-adapt-matrix.conf','lib/upgrade/keep.d/ztjm',
    'etc/ztjm/i18n/zh-cn.json','usr/share/luci/menu.d/ztjm-zh-cn.json']))
ck('⑲ 固件运行期能力已勾（uhttpd/iwinfo/jsonfilter/luci-base/luci-compat）',
   all(k in rd('nwrt/config/common.seed')+rd('nwrt/config/wds-ap.fragment') for k in
       ('CONFIG_PACKAGE_uhttpd=y','CONFIG_PACKAGE_iwinfo=y','CONFIG_PACKAGE_jsonfilter=y',
        'CONFIG_PACKAGE_luci-base=y','CONFIG_PACKAGE_luci-compat=y')))
ck('⑲ 6.18 ucode 模板口径 / 零模板引擎入口',
   rd('nwrt/vendor/ztjm-theme/resources-6.18/MANIFEST.json').find('"template":"ucode"')>=0
   and '零模板引擎' in rd('nwrt/docs/修复日志-全量合并-R1-R179.md')
   and 'www/ztjm/' in _pk2)
ck('⑲ ZTJM_TAG 锚点升 v1.0.27',rd('nwrt/vendor/ztjm-theme/resources-6.18/ZTJM_TAG').strip()=='v1.0.27')
ck('⑲ 契约含 R179 单包口径断言','[R179] ✅ 单包 ztjm-suite 口径' in _co2)
ck('⑲ fill-vendor 补 suite 新增必件','32_ztjm-version-adapt' in _fv3 and 'ztjm-zh-cn.json' in _fv3)
ck('⑲ 主日志 R179 章节 + 现行清单 R179 + 发版契约 R179','## R179 ' in _main and '十五、只拉一个安装包' in _cur and ex('nwrt/docs/主题仓发版契约-R179.md'))
# ⑳ R180 · 仓库精简防回归（用户：文件太多、核验修复慢；删无用但资产与长稳口径不变）
_stale=rd('nwrt/scripts/clean-logs.sh')
_allfiles=set(p.relative_to(REPO).as_posix() for p in REPO.rglob('*') if p.is_file() and '.git' not in p.parts)
ck('⑳ 旧版主题仓源码快照已清空',not any(x.startswith('主题仓快照/') for x in _allfiles))
ck('⑳ 包内产物补丁文件清单.txt 已删','补丁文件清单.txt' not in _allfiles)
ck('⑳ 7 份零引用历史专题已删',not any(x in _allfiles for x in
   ['nwrt/docs/ART与无线校准.md','nwrt/docs/DHCP与SSH防护.md','nwrt/docs/上游同步.md',
    'nwrt/docs/命名口径.md','nwrt/docs/板级真值.md','nwrt/docs/界面预览说明.md','nwrt/docs/精简口径.md']))
ck('⑳ 防再堆：clean-logs 含 STALE_EXACT 且已去快照白名单',
   'STALE_EXACT' in _stale and "'主题仓快照/'" not in _stale and '全仓扫 STALE_EXACT' in _stale)
# 硬保留：编译/刷机/救砖/长稳资产一个不能少
_keep=['最新UBOOT-RAX3000Q-VS010X64/VS010/ipq5018_cucc_vs010.mbn',
 '最新UBOOT-RAX3000Q-VS010X64/RAX3000Q/ipq5018_cmcc_rax3000q.mbn',
 '最新UBOOT-RAX3000Q-VS010X64/3000D-CI/ipq5018_cmcc_mr3000d_ci.mbn',
 'nwrt/vendor/dl/ath11k-legacy-firmware-2024-03-14~795809c7.tar.zst',
 'nwrt/board/cucc_vs010/bdf/board-cucc_vs010.ipq5018',
 'nwrt/board/cmcc_rax3000q/bdf/board-cmcc_rax3000q.qcn6122',
 'nwrt/board/cmcc_mr3000d-ci/bdf/board-cmcc_mr3000d-ci.ipq5018',
 'nwrt/config/gen-config.sh','nwrt/config/wds-ap.fragment','nwrt/config/common.seed',
 'nwrt/files.manifest','nwrt/files/www/index.html','nwrt/files/etc/init.d/nwrt-longrun',
 'nwrt/files/etc/init.d/nwrt-entry-guard','nwrt/files/etc/init.d/luci-fix',
 'nwrt/files/www/cgi-bin/ztjm-data','nwrt/files/www/www/cgi-bin/ztjm-data',
 'nwrt/files/usr/sbin/ztjm-role','nwrt/files/usr/sbin/ztjm-update',
 'nwrt/scripts/ci/assemble-config.sh','nwrt/scripts/ci/inject-rootfs.sh',
 'nwrt/scripts/ci/ztjm-preflight.sh','nwrt/scripts/ci/ztjm-fetch-apk.sh',
 'nwrt/scripts/check-principles.py','nwrt/scripts/consolidate-logs.py',
 '.github/workflows/build.yml','6.18系统备份文件']
ck('⑳ 硬保留资产逐项在（UBOOT/BDF/离线包/config/files/ci/备份）',
   all(x in _allfiles or (REPO/x).exists() for x in _keep),str([x for x in _keep if x not in _allfiles and not (REPO/x).exists()][:3]))
ck('⑳ 文件数已收敛到精简口径（<=380）',len(_allfiles)<=380,str(len(_allfiles)))
ck('⑳ 主日志 R180 章节 + 配置清单 R180 精简口径','## R180' in _main and '十七、仓库精简口径（R180' in _cur)
# ㉑ R181 · #37 编译失败修复防回归（gen-config 失败被吞 / dl 缺包 / 错误被截断）
_as=rd('nwrt/scripts/ci/assemble-config.sh'); _dl=[x for x in _bs if x.get('name')=='Download sources']
_comp=[x for x in _bs if x.get('name')=='编译']; _artl=[x for x in _bs if 'compile log on failure' in str(x.get('name'))]
ck('㉑ assemble 修 RC 吞噬 bug（PIPESTATUS 真实 rc）',
   'if bash "$GEN"' in _as and 'PIPESTATUS[0]' in _as and 'if ! bash "$GEN"' not in _as)
ck('㉑ gen-config 失败即停编 + 失败摘要',
   'gen-config.sh 失败（真实 rc' in _as and 'gen-config 失败摘要' in _as and 'exit 1' in _as
   and 'strict=0）' not in _as)
ck('㉑ .config 最小契约（目标/单机型/NSS 12.2+LOW）',
   all(k in _as for k in ('R181 .config 契约 PASS','CONFIG_TARGET_qualcommax_ipq50xx=y','CONFIG_NSS_FIRMWARE_VERSION_12_2=y','CONFIG_NSS_MEM_PROFILE_LOW=y','机型数应为 1')))
ck('㉑ Download sources 调 stage-vendor-dl + 留全日志',
   bool(_dl) and all(k in str(_dl[0].get('run','')) for k in ('stage-vendor-dl.sh','tee /tmp/nwrt-download.log','错误行如下')))
ck('㉑ 编译 step 5.4 式（首轮无 V=s / tee 全日志 / -j1 降级 / 错误摘要）',
   bool(_comp) and all(k in str(_comp[0].get('run','')) for k in
   ('if make -j$(nproc) 2>&1 | tee "$LOG"','make -j1 2>&1 | tee -a "$LOG"','make -j1 V=s',
    'compile 失败摘要','tail -n 120','::error::编译失败')))
ck('㉑ 失败日志 artifact 在（页面截断也能定位）',
   bool(_artl) and all(k in str(_artl[0]) for k in ('failure()','vs010-6.18-build.log','nwrt-download.log','nwrt-gen-config.log','retention-days')))
ck('㉑ Assemble step 留完整日志（不再 tail 丢错误）','tee /tmp/nwrt-assemble.log | tail -120' in y)
ck('㉑ 主日志 R181 章节 + 配置清单十八节','## R181' in _main and '十八、' in _cur)
ck('㉑ 保留5/6套12份/主题链/两份 workflow 一致未被改动',
   '编译时只留5条编译条目' in y and 'keep-five' in y and 'ztjm-preflight.sh' in y
   and rd('.github/workflows/build.yml')==rd('nwrt/.github/workflows/build.yml'))
# ㉒ R182 · 首页介绍找回 + 固定文件口径（用户：之前那个介绍挺好，找回并固定配置清单等）
_as=rd('nwrt/scripts/clean-logs.sh'); _co=rd('nwrt/scripts/consolidate-logs.py')
_rds=[q.read_text(encoding='utf-8',errors='replace') for q in (ROOT/'README.md',REPO/'README.md') if q.is_file()]
_readme=max(_rds,key=len) if _rds else ''
_FIXED=['README.md','README.wds-ap.md','UPSTREAM-SYNC.md','VS010-6.18-配置清单-R179.md',
 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-配置优化清单.md',
 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R152-配置清单.md',
 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt','CHECKSUMS.sha256',
 'nwrt/docs/修复日志-全量合并-R1-R179.md','nwrt/docs/主题仓发版契约-R179.md',
 'nwrt/docs/VS010-6.18-修改大原则.md','主题仓对接约定-R190.md','切勿删除-保留清单.md']
ck('㉒ 首页介绍已找回（R135 原文 150 行锚点齐）',
   all(k in _readme for k in ('# VS010-6.18 · 三机型 WDS / AP 分固件','## 这个仓库是什么',
   '## 🔴 实机验证情况说明（R135 · 刷前必读）','## 🔴 刷机前必读','## 每次修改的大原则','## 目录速查'))
   and '# VS010-6.18 ZTJM 主题「自带包」R164' not in _readme)
ck('㉒ README 追加现行口径小节（不改原文一字）',
   '## 现行口径（R182 · 以配置清单为准）' in _readme and '6 套编译' in _readme and 'ztjm-suite' in _readme)
ck('㉒ 配置清单十九节把固定文件锁死',
   '十九、首页介绍与固定文件口径' in _cur and '固定文件' in _cur and 'FIXED_EXACT' in _cur)
ck('㉒ 14 个固定文件逐项在',all(ex(x) for x in _FIXED),[x for x in _FIXED if not ex(x)])
ck('㉒ clean-logs 有 FIXED_EXACT 且引用同步跳过固定文件',
   'FIXED_EXACT' in _as and 'rel in FIXED_EXACT' in _as and 'rel in FIXED_EXACT: continue' in _as
   and 'python3 - "$@"' in _as and "sys.argv[1:]" in _as)
ck('㉒ consolidate-logs 有 FROZEN 白名单','FROZEN' in _co and 'in FROZEN' in _co)
ck('㉒ 主日志 R182 章节 + 配置清单/大原则/发版契约仍在',
   '## R182' in _main and ex('nwrt/docs/主题仓发版契约-R179.md') and ex('nwrt/docs/VS010-6.18-修改大原则.md'))
ck('㉒ 固定文件未命中碎片模式（不会被日志合并删）',
   not any(x.startswith(('核验日志-','清单-R','逐行检查报告-','包大小标识-核验','本次改了什么-')) for x in _FIXED))
ck('㉒ R181 编译修复与主题链未被改动',
   'PIPESTATUS[0]' in rd('nwrt/scripts/ci/assemble-config.sh') and 'stage-vendor-dl.sh' in y
   and 'compile log on failure' in y and 'ztjm-preflight.sh' in y)
print('[ci-gate] %s %d/%d PASS'%('✅' if not F else '❌',TOT[0]-len(F),TOT[0]))
sys.exit(1 if F else 0)
PY
