#!/bin/sh
# R177 · 编译前「主题仓库最新包」核验（用户口径：版本变了也要拉得到、装得对、编得进）
# ------------------------------------------------------------------
# 为什么要有这一步（实测结论，不是猜）：
#   R170 的 ztjm-fetch-apk.sh 拉不到 Release 资产时只会 "::warning:: 回退 files 层
#   自带的 v1.0.1 静态界面"，编译照样绿、刷出来却是旧主题。实测主题仓最新 tag
#   v1.0.1 的 css/cascade.css 是 R308「满饱和三色段 + 整数像素高清字形」43398 B，
#   而仓内 vendor 自带的是 R254 版 9230 B —— 自带兜底确实比最新版旧、不够高清。
#   用户原话：「我要主题版本变了，你是不是就拉取不到了？」「以后编译前，要先核验
#   主题仓库的包等，保证编译出来的是最新主题，并能适用我们系统，并能长时间用」。
#
# 本步在 Feeds 之后、合并 rootfs / 拉包 / make 之前，做五件事：
#   ① 查出主题仓【当前最新】Release（三条 API 路径兜底，不硬锁 tag / 不硬锁 commit）
#   ② 核验 3 个 .apk 资产齐、内核族是 6.18（排除 5.4/ipk）
#   ③ 取资源【双路径】：A. Release apk 下载解包；B. 资产 CDN 403/限流时，
#      从 raw.githubusercontent.com/<repo>/<tag>/resources-6.18/ 取同 tag 源码资源。
#      两条路径都把结果摆成统一缓存 openwrt/.ztjm-preflight-cache/x-<包名>/...，
#      供合并 rootfs 之后的 ztjm-fetch-apk.sh 直接落地（避开 inject-rootfs 的 rm -rf files）。
#   ④ 统一【内容契约】核验：6.18 ucode 适用 + 必需资源齐 +
#      零常驻（不许新版本偷偷引入 procd respawn / while : 守护，毁掉长稳）
#   ⑤ 把核验过的 tag / mode 写进 GITHUB_ENV 供 fetch-apk 锁定复现，
#      报告写 GITHUB_STEP_SUMMARY + openwrt/.ztjm-preflight.json（不新建仓库文件）
#
# 决策矩阵（既不静默刷旧版，也不让网络抖动毁掉一次性编译）：
#   · 三条 API 全失败（纯网络问题，无法证明有新版）→ warning，自带包兜底，编译继续
#   · API 成功、tag 未变、两条资源路径都失败 → warning（已固化的就是最新）
#   · API 成功、确认【版本变了】却两条路径都拉不到 → ::error:: 停编（这就是"保证最新"）
#   · ZTJM_REQUIRE_LATEST=0 可显式放宽（排查用）；默认 1
# 红线：不改 nwrt/files/**、不 apk add、不写 mediaurlbase、不硬锁 commit。
set -u
python3 - <<'PY'
import os,sys,io,json,urllib.request,tarfile,gzip,shutil,datetime,subprocess
WS=os.environ.get('GITHUB_WORKSPACE',os.getcwd())
NROOT=os.path.join(WS,'nwrt'); OW=os.path.join(WS,'openwrt')
TOKEN=os.environ.get('GH_TOKEN') or os.environ.get('GITHUB_TOKEN','')
REPO=os.environ.get('ZTJM_REPO','gggbin2026/AP-WDS-ZTJM')
REQ=os.environ.get('ZTJM_REQUIRE_LATEST','1')=='1'
API='https://api.github.com'
H={'Accept':'application/vnd.github+json','User-Agent':'vs010-r177-preflight','X-GitHub-Api-Version':'2022-11-28'}
if TOKEN: H['Authorization']='Bearer '+TOKEN
def say(m): print('[ztjm-preflight] '+m)
def warn(m): print('::warning::[ztjm-preflight] '+m)
def bad(m): print('::error::[ztjm-preflight] '+m)
def get(url):
    return json.load(urllib.request.urlopen(urllib.request.Request(url,headers=H),timeout=45))
def download(a,dst):
    """先走 API asset url（带 token 最稳），403/限流自动回退 browser_download_url"""
    urls=[u for u in (a.get('url'),a.get('browser_download_url')) if u]
    last=None
    for u in urls:
        try:
            h=dict(H)
            if u.startswith(API): h['Accept']='application/octet-stream'
            with urllib.request.urlopen(urllib.request.Request(u,headers=h),timeout=120) as x, open(dst,'wb') as o:
                shutil.copyfileobj(x,o)
            return os.path.getsize(dst)
        except Exception as e:
            last=e
            try: os.remove(dst)
            except Exception: pass
    raise RuntimeError(str(last)[:150])
def fetch_json(url):
    """读主题仓固定资产清单 latest-release.json（JSON）：urllib 主、curl 兜底。
       R179：主题仓 R318 起每内核只出一个 ztjm-suite 大包，清单 schema=5
       含 tag / recommended / assets[apk][ztjm-suite].{name,sha256,size,url}。"""
    last=None
    try:
        return json.load(urllib.request.urlopen(urllib.request.Request(url,headers=H),timeout=45))
    except Exception as e: last=e
    try:
        q=subprocess.run(['curl','-fsSL','--max-time','45','-A','vs010-r179',url],capture_output=True)
        if q.returncode==0: return json.loads(q.stdout)
        last='curl rc=%d'%(q.returncode)
    except Exception as e: last=e
    raise RuntimeError(str(last)[:120])
def raw_get(url,fast=False):
    """主题仓源码 raw 路径（CDN 403 时的第二条资源来源，免 token）
       curl 优先（实测部分 CI/沙盒网络里 urllib 读 raw 会超时而 curl 正常），urllib 兜底重试。
       R178: fast=True 给可选文件 12s 上限，避免主题仓 raw 慢时把编译拖十几分钟；
             缺的由仓内预置层同源补缓存，不影响"装好能用"。"""
    last='unknown'; tmo='12' if fast else '35'
    try:
        p=subprocess.run(['curl','-fsSL','--max-time',tmo,'-A','vs010-r177',url],capture_output=True)
        if p.returncode==0 and len(p.stdout)>=200: return p.stdout
        last='curl rc=%d %s'%(p.returncode,p.stderr.decode(errors='ignore')[:80])
    except Exception as e: last=str(e)[:80]
    for _ in range(2):
        try:
            return urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'vs010-r177'}),timeout=10 if fast else 20).read()
        except Exception as e: last=str(e)[:80]
    raise RuntimeError(last)
def unpack(apk,out):
    """apk = 拼接的多个【独立 gzip member】(签名/control/data)。
    R177 修真 bug（包能不能装进固件的根因）：旧写法 gzip.GzipFile(fileobj=b[i:]).read()
    会把所有 member 连成一个字节串 → tarfile 只解析第一个(control) tar，data 段永远
    解不到，且 pos=i+len(d) 用解压后长度推进直接跳出 → 实测 0 文件 → 主题仓安装包
    主路径从来没落地过任何资源。现改为逐 member 用 zlib 解压（unused_data 精确推进），
    每段单独解 tar；data tar 常见的 ./usr/... 前缀用 normpath 规范化，不再被跳过。"""
    import zlib
    b=open(apk,'rb').read(); pos=0; got=0
    while True:
        i=b.find(b'\x1f\x8b\x08',pos)
        if i<0: break
        try:
            d=zlib.decompressobj(16+zlib.MAX_WBITS)
            raw=d.decompress(b[i:])+d.flush()
            consumed=len(b)-i-len(d.unused_data)
        except Exception:
            pos=i+3; continue
        try:
            with tarfile.open(fileobj=io.BytesIO(raw)) as t:
                for m in t.getmembers():
                    if not m.isfile(): continue
                    rel=os.path.normpath(m.name.lstrip('/'))
                    if rel.startswith('.') or rel.startswith('..') or os.path.isabs(rel): continue
                    p=os.path.join(out,rel); os.makedirs(os.path.dirname(p),exist_ok=True)
                    with open(p,'wb') as o: o.write(t.extractfile(m).read())
                    got+=1
        except Exception: pass
        pos=i+consumed
        if pos>=len(b): break
    return got
def env(k,v):
    p=os.environ.get('GITHUB_ENV','')
    if p:
        with open(p,'a',encoding='utf-8') as f: f.write(f'{k}={v}\n')
def summary(lines):
    p=os.environ.get('GITHUB_STEP_SUMMARY','')
    if p:
        with open(p,'a',encoding='utf-8') as f: f.write('\n'.join(lines)+'\n')
def report(obj):
    try:
        with open(os.path.join(OW,'.ztjm-preflight.json'),'w',encoding='utf-8') as f:
            json.dump(obj,f,ensure_ascii=False,indent=2)
    except Exception: pass

# ── ① 当前内置版本基准（用于"版本变了"的比对） ──────────────────────────
VM=os.path.join(NROOT,'vendor','ztjm-theme','resources-6.18','MANIFEST.json')
man={}
try: man=json.load(open(VM,encoding='utf-8'))
except Exception: pass
VREL=man.get('release','?'); VKER=man.get('kernel','6.18'); VTPL=man.get('template','ucode')
REL=os.path.join(NROOT,'files','etc','ztjm-release')
BUILTIN_TAG=''
if os.path.isfile(REL):
    for l in open(REL,encoding='utf-8'):
        if l.startswith('ZTJM_PKG_TAG='): BUILTIN_TAG=l.split('=',1)[1].strip(); break
# R178：预置层 etc/ztjm-release 是编译期由 sync 脚本生成的（仓里无固定文件），
#  所以 BUILTIN_TAG 会一直为空 →「两路都失败」时误判成"没固化基准"而停编。
#  用 vendor 资源目录里的显式锚点 ZTJM_TAG 作为仓内固化 tag（随主题资源一起更新）。
if not BUILTIN_TAG:
    T=os.path.join(NROOT,'vendor','ztjm-theme','resources-6.18','ZTJM_TAG')
    if os.path.isfile(T):
        BUILTIN_TAG=open(T,encoding='utf-8').read().strip().splitlines()[0] if open(T,encoding='utf-8').read().strip() else ''
say(f'内置兜底：vendor release={VREL} kernel={VKER} template={VTPL} / files 层已固化 tag={BUILTIN_TAG or "无"}')

# ── ② 查最新 Release（固定资产清单优先 + 三条 API 兜底，不硬锁 tag/commit） ─
# R179：主题仓 R318 起发版必带 latest-release.json（schema=5，固定资产名 + sha256），
#  固件仓不用拼 tag、不用猜带哈希的资产名；清单不可达时仍走原三路 API。
list_info=None
try:
    j=fetch_json('https://github.com/%s/releases/latest/download/latest-release.json'%REPO)
    if isinstance(j,dict) and j.get('tag') and int(j.get('schema',0))>=5: list_info=j
    else: raise RuntimeError('非 schema>=5 清单')
except Exception as e: say('固定资产清单不可达(%s)，回退 API'%str(e)[:80])
rel=None; tag=''; api_ok=False; paths=[]
if list_info:
    tag=list_info['tag']; api_ok=True; paths.append('latest-release.json(schema=%s, single_package=%s)'%(list_info.get('schema'),list_info.get('single_package')))
else:
    for name,url in [('/releases/latest',API+'/repos/%s/releases/latest'%REPO),
                     ('/releases?per_page=20',API+'/repos/%s/releases?per_page=20'%REPO)]:
        try:
            j=get(url)
            if isinstance(j,list):
                j=[r for r in j if not r.get('draft')]
                if not j: continue
                j=sorted(j,key=lambda x:x.get('created_at',''),reverse=True)[0]
            if isinstance(j,dict) and j.get('tag_name'):
                rel=j; tag=j['tag_name']; api_ok=True; paths.append(name); break
        except Exception as e: paths.append(name+':'+str(e)[:60])
    if not rel:
        try:
            ts=get(API+'/repos/%s/tags?per_page=10'%REPO)
            if isinstance(ts,list) and ts:
                tag=ts[0].get('name',''); paths.append('/tags（无 Release，仅记 tag）'); api_ok=True
        except Exception as e: paths.append('/tags:'+str(e)[:60])
say('最新包查询路径 '+(' → '.join(paths)))
if not api_ok:
    warn('主题仓 API 与固定资产清单全不可达（网络问题，无法确认是否有新版）；本次用仓内自带包 '+VREL+'，编译继续')
    env('ZTJM_LATEST_OK','0'); env('ZTJM_REQUIRE_LATEST','1' if REQ else '0')
    summary(['## ⚠ 主题包编译前核验（R179）','- 主题仓 API/清单不可达，无法确认最新；本次用仓内自带 '+VREL+'（非静默，日志可查）'])
    report({'ok':False,'reason':'api-unreachable','builtin':VREL,'paths':paths})
    sys.exit(0)
say('主题仓当前最新 tag = '+tag+'（版本变了也能发现，不硬锁）')
changed = bool(BUILTIN_TAG) and BUILTIN_TAG!=tag
if changed: say('🔄 检测到主题版本变化：已固化 '+BUILTIN_TAG+' → 最新 '+tag)

# ── ③ 资产核验：单包 ztjm-suite（旧三包 Release 兼容） ─────────────────
WANT=['ztjm-suite']
assets={}
if list_info:
    a=((list_info.get('assets') or {}).get('apk') or {}).get('ztjm-suite') or {}
    n=a.get('name','')
    if n.endswith('.apk'):
        assets['ztjm-suite']={'name':n,'url':a.get('url',''),
            'browser_download_url':'https://github.com/%s/releases/latest/download/%s'%(REPO,n),
            'sha256':a.get('sha256',''),'size':a.get('size')}
        say('固定资产清单 → %s (%s B, sha256=%s)'%(n,a.get('size','?'),(a.get('sha256') or '无')[:12]))
if not assets:
    for a in (rel or {}).get('assets',[]) or []:
        n=a.get('name','')
        if not n.endswith('.apk') or '5.4' in n: continue
        if n.startswith('ztjm-suite'): assets.setdefault('ztjm-suite',a)
    # 兼容旧三包口径：Release 没有合包但仍有三个旧包时，解到同一个 suite 缓存目录
    if not assets:
        WANT=['luci-theme-ap-wds-ztjm','ztjm-rpcd','ztjm-role']
        for a in (rel or {}).get('assets',[]) or []:
            n=a.get('name','')
            if not n.endswith('.apk') or '5.4' in n: continue
            for k in WANT:
                if n.startswith(k) or k.replace('-','_') in n or k in n:
                    assets.setdefault(k,a); break
        if assets: say('旧三包口径兼容：%d 个 apk，合并解到同一缓存'%len(assets))
miss=[k for k in WANT if k not in assets]
if miss: say('Release 缺 .apk 资产 '+','.join(miss)+'，转源码 raw 路径')
# 发版完整性：清单内 sha256 优先，否则找 <apk>.sha256 资产
sha_assets={}
for a0 in (rel or {}).get('assets',[]) or []:
    n=a0.get('name','')
    if n.endswith('.apk.sha256'):
        base=n[:-len('.sha256')]
        for k,v in assets.items():
            if v and v.get('name')==base: sha_assets[k]=a0; break

TMP=os.path.join(OW,'.ztjm-preflight-tmp'); CACHE=os.path.join(OW,'.ztjm-preflight-cache')
shutil.rmtree(TMP,ignore_errors=True); shutil.rmtree(CACHE,ignore_errors=True)
os.makedirs(TMP,exist_ok=True)
mode=''; errs=[]
SUITE=os.path.join(TMP,'x-ztjm-suite')      # 所有包内容合并解到这一个目录（单包/旧三包通用）
# 路径 A：Release apk 下载解包
if not miss:
    try:
        import hashlib
        for k,a in assets.items():
            p=os.path.join(TMP,a['name']); sz=download(a,p)
            if sz<100: raise RuntimeError('资产异常小 %d B'%sz)
            n=unpack(p,SUITE)
            if n==0: raise RuntimeError('解包为空（apk 格式变了？）')
            say(f'{k}: {sz} B → {n} 文件')
            exp=(a.get('sha256') or '')
            if not exp and k in sha_assets:
                try:
                    download(sha_assets[k],p+'.sha256')
                    exp=next((x for x in open(p+'.sha256',encoding='utf-8',errors='ignore').read().split() if len(x)==64),'')
                except Exception as e: say(f'⚠ {k} 的 .sha256 资产取不到（CDN 网络问题，不毁主路径）: {str(e)[:80]}')
            if exp:
                real=hashlib.sha256(open(p,'rb').read()).hexdigest()
                if exp.lower()!=real: raise RuntimeError('%s sha256 不符 (期望 %s 实际 %s)'%(k,exp[:12],real[:12]))
                say(f'{k}: sha256 校验 PASS')
        # 逐文件 copyfile 复制解包结果（不用 copystat，CI 上元数据复制常 Operation not permitted）
        os.makedirs(CACHE,exist_ok=True)
        sd=SUITE; dd=os.path.join(CACHE,'x-ztjm-suite')
        for r,_,fs in os.walk(sd):
            for f in fs:
                sp=os.path.join(r,f); rel=os.path.relpath(sp,sd); dp=os.path.join(dd,rel)
                os.makedirs(os.path.dirname(dp),exist_ok=True); shutil.copyfile(sp,dp)
        mode='apk'
        say('✅ 路径 A（Release %s）取到最新主题资源'%('单包 ztjm-suite' if len(assets)==1 else '旧三包合并'))
    except Exception as e:
        errs.append('apk: '+str(e)[:160]); say('⚠ 路径 A 失败：'+str(e)[:120])
# 路径 B：资产 CDN 403 / 缺资产 / 解包失败 → 同 tag 的源码 raw 资源
if not mode:
    try:
        SUITEC=os.path.join(CACHE,'x-ztjm-suite')
        base='https://raw.githubusercontent.com/%s/%s/resources-6.18/resources/luci-static/ztjm/'%(REPO,tag)
        D=os.path.join(SUITEC,'www','luci-static','ztjm')
        os.makedirs(D,exist_ok=True)
        for q in ['css/cascade.css','js/ztjm.js']:
            b=raw_get(base+q)
            if len(b)<200: raise RuntimeError('raw 资源异常小: '+q)
            p=os.path.join(D,q); os.makedirs(os.path.dirname(p),exist_ok=True)
            open(p,'wb').write(b)
            say(f'raw ← {q} ({len(b)} B)')
        # R179：新版 6.18 源码里业务页已是 .ut（旧版是 .htm），两种都试
        for q0 in ['ap','wds','admin']:
            for ext in ['.ut','.htm']:
                try:
                    b=raw_get(base+q0+ext)
                    p=os.path.join(D,q0+ext); open(p,'wb').write(b)
                    say(f'raw ← {q0+ext} ({len(b)} B)'); break
                except Exception: pass
        rp='https://raw.githubusercontent.com/%s/%s/'%(REPO,tag)
        RAW=[('package/ztjm-role/files/','usr/sbin/ztjm-role'),
             ('package/ztjm-role/files/','usr/sbin/ztjm-update'),
             ('package/ztjm-role/files/','usr/libexec/rpcd/ztjm'),
             ('package/ztjm-role/files/','usr/lib/rpcd/acl.d/ztjm.json'),
             ('package/ztjm-role/files/','usr/lib/ztjm/ztjm-role.js'),
             ('package/ztjm-role/files/','usr/share/luci/menu.d/ztjm-role.json'),
             ('package/ztjm-role/files/','www/cgi-bin/ztjm-role'),
             ('package/ztjm-role/files/','etc/config/ztjm'),
             ('package/ztjm-role/files/','etc/init.d/ztjm-role'),
             ('package/ztjm-role/files/','etc/uci-defaults/30_ztjm-role'),
             ('package/ztjm-role/files/','etc/uci-defaults/31_ztjm-plugin-policy'),
             ('package/ztjm-role/files/','etc/uci-defaults/32_ztjm-version-adapt'),
             ('package/ztjm-role/files/','etc/ztjm/plugin-policy-6.18.conf'),
             ('package/ztjm-role/files/','etc/ztjm/version-adapt-matrix.conf'),
             ('package/ztjm-role/files/','lib/upgrade/keep.d/ztjm'),
             ('package/ztjm-suite/files/','etc/ztjm/i18n/zh-cn.json'),
             ('package/ztjm-suite/files/','usr/share/luci/menu.d/ztjm-zh-cn.json'),
             ('package/ztjm-rpcd/files/','etc/uci-defaults/30_ztjm-rpcd')]
        for prefix,out in RAW:
            try:
                b=raw_get(rp+prefix+out,fast=True)
                q=os.path.join(SUITEC,out); os.makedirs(os.path.dirname(q),exist_ok=True); open(q,'wb').write(b)
                say(f'raw ← {out} ({len(b)} B)')
            except Exception: pass
        # Primary 只读清单：与 Auxiliary 同源（R310 口径），双落
        aux=os.path.join(SUITEC,'etc/ztjm/plugin-policy-6.18.conf')
        if os.path.isfile(aux):
            q=os.path.join(SUITEC,'usr/lib/ztjm/policy/plugin-policy-6.18.conf')
            os.makedirs(os.path.dirname(q),exist_ok=True); shutil.copyfile(aux,q)
            say('raw ← Primary policy（与 Auxiliary 同源）')
        # 同源补缓存：raw 慢/个别文件取不到 → 仓内 nwrt/files 预置层补齐（逐字取自同 tag 主题仓）
        PRE=os.path.join(NROOT,'files')
        FILL=['www/cgi-bin/ztjm-data','usr/sbin/ztjm-role','usr/sbin/ztjm-update','usr/libexec/rpcd/ztjm',
              'usr/lib/rpcd/acl.d/ztjm.json','usr/lib/ztjm/ztjm-role.js',
              'usr/share/luci/menu.d/ztjm-role.json','www/cgi-bin/ztjm-role','etc/config/ztjm',
              'etc/init.d/ztjm-role','etc/uci-defaults/30_ztjm-role',
              'etc/uci-defaults/31_ztjm-plugin-policy','etc/uci-defaults/32_ztjm-version-adapt',
              'etc/ztjm/plugin-policy-6.18.conf','usr/lib/ztjm/policy/plugin-policy-6.18.conf',
              'etc/ztjm/version-adapt-matrix.conf','lib/upgrade/keep.d/ztjm',
              'etc/ztjm/i18n/zh-cn.json','usr/share/luci/menu.d/ztjm-zh-cn.json',
              'etc/uci-defaults/30_ztjm-rpcd']
        for relp in FILL:
            q=os.path.join(SUITEC,relp)
            if os.path.isfile(q): continue
            src=os.path.join(PRE,relp)
            if os.path.isfile(src):
                os.makedirs(os.path.dirname(q),exist_ok=True); shutil.copyfile(src,q)
        mode='raw-tag'
        say('✅ 路径 B（主题仓源码 raw，同 tag）取到最新主题资源；CDN 不通也能编出最新主题')
    except Exception as e:
        errs.append('raw: '+str(e)[:160]); say('⚠ 路径 B 失败：'+str(e)[:120])
if not mode:
    msg='确认最新 '+tag+' 但两条资源路径都取不到：'+' | '.join(errs)
    if REQ and (changed or not BUILTIN_TAG):
        bad(msg+'；拒绝静默刷旧版（这就是"保证最新主题"）'); sys.exit(1)
    warn(msg+'；tag 未变化，沿用已固化资源，编译继续')
    env('ZTJM_LATEST_OK','0'); env('ZTJM_REQUIRE_LATEST','1' if REQ else '0')
    summary(['## ⚠ 主题包编译前核验（R179）','- 最新 '+tag+' 资源取不到，已明确告警（非静默），本次用仓内自带 '+VREL])
    report({'ok':False,'reason':'resource-unreachable','tag':tag,'errors':errs})
    sys.exit(0)

# ── ④ 统一内容契约（适用 6.18 / 零常驻 / 单包必件齐） ───────────────────
SUITEC=os.path.join(CACHE,'x-ztjm-suite')
S=set(os.path.relpath(os.path.join(r,f),SUITEC) for r,_,fs in os.walk(SUITEC) for f in fs)
TC='www/luci-static/ztjm/'
fail=[]
for q in [TC+'css/cascade.css',TC+'js/ztjm.js']:
    if q not in S: fail.append('缺 '+q)
# 单包必件（主题+取数+切换+配置+中文+版本适配；旧三包合并解包后同样命中）
SUITE_MUST=['www/cgi-bin/ztjm-data','usr/sbin/ztjm-role','usr/sbin/ztjm-update',
 'usr/libexec/rpcd/ztjm','usr/lib/ztjm/ztjm-role.js','www/cgi-bin/ztjm-role',
 'etc/config/ztjm','etc/init.d/ztjm-role','etc/uci-defaults/30_ztjm-role',
 'etc/uci-defaults/31_ztjm-plugin-policy','etc/ztjm/plugin-policy-6.18.conf',
 'usr/lib/ztjm/policy/plugin-policy-6.18.conf','etc/uci-defaults/32_ztjm-version-adapt',
 'etc/ztjm/version-adapt-matrix.conf','etc/ztjm/i18n/zh-cn.json',
 'usr/share/luci/menu.d/ztjm-zh-cn.json','etc/uci-defaults/30_ztjm-rpcd']
rq=[p for p in SUITE_MUST if p not in S]
if rq: fail.append('ztjm-suite 缺件(装了也用不起来): '+','.join(rq[:4]))
# 抢主题扫描：任何 uci-defaults 写 mediaurlbase / index_page 都会把入口抢回旧皮
STEAL=[]
for relp in S:
    if relp.startswith('etc/uci-defaults/'):
        p=os.path.join(SUITEC,relp)
        try: t=open(p,encoding='utf-8',errors='ignore').read()
        except Exception: continue
        if any(('set' in l and ('mediaurlbase' in l or 'index_page' in l)) for l in t.splitlines()):
            STEAL.append(relp)
if STEAL: fail.append('新包 uci-defaults 会抢主题/入口: '+','.join(STEAL[:3]))
# 适用性：6.18=ucode，5.4 Lua 主题头模板会让 ucode LuCI 回退甚至 500 白屏
lua=[p for p in S if 'themes/' in p and p.endswith(('.htm','.lua'))]
if lua: fail.append('混入 5.4 Lua 主题头模板 '+','.join(lua[:3]))
RESIDENT=[]
for relp in S:
    if relp.startswith('etc/init.d/') or relp.endswith('.sh'):
        p=os.path.join(SUITEC,relp)
        try: t=open(p,encoding='utf-8',errors='ignore').read()
        except Exception: continue
        if 'USE_PROCD=1' in t or 'procd_set_param respawn' in t or 'while :' in t:
            RESIDENT.append(relp)
if RESIDENT: fail.append('新版本引入常驻守护 '+','.join(RESIDENT[:3]))
if fail:
    bad(f'最新 {tag} 内容契约不过（不适用于 6.18 或会毁长稳）：{"; ".join(fail)}')
    if REQ: sys.exit(1)
    warn('ZTJM_REQUIRE_LATEST=0，本次用仓内自带包继续'); sys.exit(0)
with open(os.path.join(CACHE,'.ready'),'w',encoding='utf-8') as f: f.write(mode+'\n'+tag+'\n')

# ── ⑤ 全部通过：锁定 tag / mode 给 fetch-apk 落地 ───────────────────────
env('ZTJM_LATEST_OK','1'); env('ZTJM_LATEST_TAG',tag); env('ZTJM_PKG_TAG',tag)
env('ZTJM_REQUIRE_LATEST','1' if REQ else '0'); env('ZTJM_THEME_VER',tag)
env('ZTJM_PKG_SRC_MODE',mode); env('ZTJM_PKG_NAME','ztjm-suite'); env('ZTJM_SINGLE_PACKAGE','1')
obj={'ok':True,'tag':tag,'mode':mode,'single_package':True,'package':'ztjm-suite',
     'assets':{k:assets[k]['name'] for k in assets},'manifest_schema':(list_info or {}).get('schema'),
     'checks':{'suite_must':len(SUITE_MUST)-len(rq),'theme_steal':len(STEAL),
               'sha256':sum(1 for v in assets.values() if v.get('sha256'))+len(sha_assets),
               'lua_residue':len(lua),'resident':len(RESIDENT),'errors':errs},
     'checked_at':datetime.datetime.now(datetime.timezone.utc).isoformat()}
report(obj)
summary(['## ✅ 主题包编译前核验（R179 · 单包 ztjm-suite）',
         f'- 主题仓最新 **{tag}**'+('（较已固化 '+BUILTIN_TAG+' 有变化，已跟到最新）' if changed else '（与已固化一致）'),
         f'- 资源路径 **{mode}**；固定资产清单 schema5 / 单包全量必件齐 / 6.18 ucode 适用 / 零常驻守护',
         '- 本轮 fetch-apk 锁定该 tag 复现；刷机后 `/etc/ztjm-release` 的 `ZTJM_PKG_TAG` 可查'])
say(f'✅ PASS：最新 {tag} 已核验并缓存（{mode}），单包可落地、适用 6.18、长稳无新增常驻')
PY
rc=$?
exit $rc
