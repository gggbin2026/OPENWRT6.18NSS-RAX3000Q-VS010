#!/bin/sh
# R179 · 编译期拉主题仓【最新 Release 的 1 个安装包 ztjm-suite】，解包落地进固件
# ------------------------------------------------------------------
# 口径（逐条对齐主题仓 R282 对接约定 / 固件仓 R169 契约）：
#  · 不在编译期 apk add / opkg install（那是运行时命令，且 apk 未签名）
#  · 不装 30_luci-theme-ap-wds-ztjm、不写 mediaurlbase → 由固件 luci-fix 设
#  · 6.18 业务 .htm → 转 .ut 落 /luci-static/ztjm/（防白屏）；静态界面页另放 /www/ztjm/
#  · apk 的 css/js 在 css/ js/ 子目录，ucode header 与 R169 契约要根级 → 双份落地
#  · ztjm-role 切换引擎文件按原路径落地（uci-defaults 只在缺失时写 /etc/config/ztjm，不抢系统配置）
#  · 任一环节失败 → 仅警告、退出 0：主题步的 vendor 自带包已打底，编译照常成功
#    ZTJM_PKG_STRICT=1 才停编（用于排查）
#
# R179 单包化（主题仓 R318 起每内核只出 ztjm-suite 大包）：
#  · 固定资产清单 latest-release.json(schema=5) 优先，只认 ztjm-suite 一个 apk；
#  · 大包物理含主题/界面/取数/切换/配置/中文/版本适配 → 遍历解包目录全量落地；
#  · 旧三包 Release 兼容（preflight 已把它们合并解到同一 x-ztjm-suite 缓存）；
#
# R177 加固（用户「主题版本变了是不是就拉取不到了」）：
#  · TAG 优先取 ztjm-preflight.sh 核验过并写进 GITHUB_ENV 的 ZTJM_PKG_TAG，
#    **锁定本轮编译用哪个 tag**，避免编译中途主题仓又发新版导致前后不一致；
#    没有 preflight（本地单跑）时仍自动取最新 Release，绝不硬锁 commit。
#  · 包名识别放宽：前缀 / 下划线 / 含包名三种都认，发版改分隔符也拉得到。
#  · 解包后做内容契约核验；缺件不再让裸 assert 抛到 step 外把编译弄红，
#    统一走「警告 + 回退自带包 + 退出 0」。
#  · 落地后把 ZTJM_PKG_TAG / ZTJM_THEME_VER 写进 /etc/ztjm-release 与
#    .ztjm-kernel，刷机后可查「这版固件装的是哪个主题版本」，长时间用有据可依。
set -u
python3 - <<'PY'
import os,sys,io,json,urllib.request,tarfile,gzip,shutil,subprocess
WS=os.environ.get('GITHUB_WORKSPACE',os.getcwd())
ROOT=os.path.join(WS,'openwrt'); FILES=os.path.join(ROOT,'files')
TOKEN=os.environ.get('GH_TOKEN') or os.environ.get('GITHUB_TOKEN','')
REPO=os.environ.get('ZTJM_REPO','gggbin2026/AP-WDS-ZTJM')
TAG=os.environ.get('ZTJM_PKG_TAG','')          # preflight 已核验并锁定；空=自动取最新 Release
STRICT=os.environ.get('ZTJM_PKG_STRICT','')=='1'
API='https://api.github.com'
H={'Accept':'application/vnd.github+json','User-Agent':'vs010-r177','X-GitHub-Api-Version':'2022-11-28'}
if TOKEN: H['Authorization']='Bearer '+TOKEN
def warn(m): print('[ztjm-apk] ⚠ '+m)
def die(m):
    print(('::error::' if STRICT else '::warning::')+'[ztjm-apk] '+m)
    sys.exit(1 if STRICT else 0)
def get(url):
    return json.load(urllib.request.urlopen(urllib.request.Request(url,headers=H),timeout=60))
def download(a,dst):
    """R177：先走 API asset url（带 token 时最稳），403/限流自动回退 browser_download_url（免 token）"""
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
    raise RuntimeError('两种下载地址都失败: '+str(last)[:150])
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

TMP=os.path.join(ROOT,'.ztjm-apk-tmp')
try:
    CACHE=os.path.join(ROOT,'.ztjm-preflight-cache')
    USE_CACHE=False; MODE='apk'; tag=TAG
    if os.path.isfile(os.path.join(CACHE,'.ready')):
        _l=open(os.path.join(CACHE,'.ready'),encoding='utf-8').read().splitlines()
        CM=_l[0] if _l else 'apk'; CTAG=_l[1] if len(_l)>1 else ''
        if (not TAG or CTAG==TAG):
            USE_CACHE=True; MODE=CM; tag=CTAG or TAG; TMP=CACHE
            print('[ztjm-apk] ✅ 复用 preflight 已核验缓存（%s / %s），无需再联网'%(MODE,tag))
        else:
            print('[ztjm-apk] ⚠ 缓存 tag 与 preflight 锁定不一致，改走 Release 拉取')
    SUITE=os.path.join(TMP,'x-ztjm-suite')
    if not USE_CACHE:
        shutil.rmtree(TMP,ignore_errors=True); os.makedirs(SUITE,exist_ok=True)
        # R179：固定资产清单优先（schema=5，含精确资产名 + sha256 + size）
        asset=None
        try:
            u='https://github.com/%s/releases/latest/download/latest-release.json'%REPO
            try: j=json.load(urllib.request.urlopen(urllib.request.Request(u,headers=H),timeout=45))
            except Exception:
                q=subprocess.run(['curl','-fsSL','--max-time','45','-A','vs010-r179',u],capture_output=True)
                j=json.loads(q.stdout) if q.returncode==0 else {}
            a=((j.get('assets') or {}).get('apk') or {}).get('ztjm-suite') or {}
            n=a.get('name','')
            if j.get('tag') and n.endswith('.apk'):
                tag=j['tag']
                asset={'name':n,'url':a.get('url',''),
                       'browser_download_url':'https://github.com/%s/releases/latest/download/%s'%(REPO,n),
                       'sha256':a.get('sha256','')}
                print('[ztjm-apk] 固定资产清单: %s (tag=%s)'%(n,tag))
        except Exception as e: print('[ztjm-apk] 清单不可达，回退 API: '+str(e)[:80])
        if not asset:
            rel=get(API+'/repos/%s/releases?per_page=20'%REPO)
            if not isinstance(rel,list) or not rel: die('取不到 releases 列表')
            rel=[r for r in rel if not r.get('draft')]
            if TAG:
                rel=[r for r in rel if r.get('tag_name')==TAG]
                if not rel: die('preflight 锁定的 tag %s 在 releases 里找不到'%TAG)
            r=sorted(rel,key=lambda x:x.get('created_at',''),reverse=True)[0]
            tag=r['tag_name']; print('[ztjm-apk] 本轮锁定 Release: %s'%tag)
            for a in r.get('assets',[]):
                n=a.get('name','')
                if n.endswith('.apk') and n.startswith('ztjm-suite') and '5.4' not in n:
                    asset=a; break
        if not asset: die('Release %s 没有 ztjm-suite 大包（主题仓 R318 单包口径）'%tag)
        p=os.path.join(TMP,asset['name']); sz=download(asset,p)
        print('[ztjm-apk] 下载 %s (%d B)'%(asset['name'],sz))
        if sz<100: die('下载内容异常: '+asset['name'])
        exp=asset.get('sha256') or ''
        if exp:
            import hashlib
            real=hashlib.sha256(open(p,'rb').read()).hexdigest()
            if exp.lower()!=real: die('固定资产清单 sha256 不符：期望 %s 实际 %s'%(exp[:12],real[:12]))
            print('[ztjm-apk] sha256 校验 PASS')
        n=unpack(p,SUITE)
        print('[ztjm-apk] 解包 %s → %d 文件'%(asset['name'],n))
        if n==0: die('解包为空（apk 格式变了？）')
    def put(src,dst,mode=None,root=None):
        s=os.path.join(root or TMP,src)
        if not os.path.isfile(s): return False
        d=os.path.join(FILES,dst); os.makedirs(os.path.dirname(d),exist_ok=True)
        shutil.copyfile(s,d)
        if mode is not None:
            try: os.chmod(d,mode)
            except Exception: pass
        return True
    def require(cond,msg):
        if not cond: raise RuntimeError(msg)
    PRE=os.path.join(WS,'nwrt','files')
    TC='www/luci-static/ztjm/'
    Z=os.path.join(FILES,TC)
    # 内容契约：单包必需资源在落地前先验（缺件统一回退，不把 step 弄红）
    for q in [TC+'css/cascade.css',TC+'js/ztjm.js']:
        require(os.path.isfile(os.path.join(SUITE,q)) or os.path.isfile(os.path.join(FILES,q))
                or os.path.isfile(os.path.join(PRE,q)),'缺 '+q)
    require(any(os.path.isfile(x) for x in [os.path.join(SUITE,'www/cgi-bin/ztjm-data'),
        os.path.join(FILES,'www/cgi-bin/ztjm-data'),os.path.join(PRE,'www/cgi-bin/ztjm-data')]),'rpcd CGI 缺')
    ok=0
    # ① 单包全量落地：按包内原路径逐文件（主题仓以后往大包里加文件也不会漏）
    SKIP={'.PKGINFO','.control','.ready','30_luci-theme-ap-wds-ztjm'}  # standalone 不进固件(R190约定)
    for r,_,fs in os.walk(SUITE):
        for f in fs:
            rel=os.path.relpath(os.path.join(r,f),SUITE)
            if f in SKIP or rel.startswith('.'): continue
            m=0o755 if rel.startswith(('usr/sbin/','usr/bin/','usr/libexec/','etc/init.d/',
                                       'etc/uci-defaults/','www/cgi-bin/','lib/upgrade/')) else None
            if put(rel,rel,m,root=SUITE): ok+=1
    print('[ztjm-apk] ztjm-suite 单包按原路径全量落地 %d 项'%ok)
    # ② R170 入口链：css/js 双份（apk 子目录 + 根级），业务页转 .ut，静态页放 /www/ztjm/
    for f in ['cascade.css','ztjm.js']:
        src=None
        for c in [os.path.join(SUITE,TC,'css/'+f) if f.endswith('.css') else os.path.join(SUITE,TC,'js/'+f),
                  os.path.join(FILES,TC,f),os.path.join(PRE,TC,f)]:
            if os.path.isfile(c): src=c; break
        d=os.path.join(Z,f)
        # R179：在线新版优先，无条件覆盖（不做"只补缺"，否则根级仍是 vendor 旧 CSS/JS，
        #  高清字形与 ztjm.js 逻辑跟大包里的 css/js 子目录版本不一致）
        if src:
            os.makedirs(os.path.dirname(d),exist_ok=True); shutil.copyfile(src,d)
        require(os.path.isfile(d),'根级补份失败 '+f)
    for p in ['ap','wds','admin']:
        cands=[os.path.join(SUITE,TC,p+'.htm'),os.path.join(SUITE,TC,p+'.ut'),
               os.path.join(FILES,TC,p+'.ut'),os.path.join(PRE,'www','ztjm',p+'.htm')]
        src=next((x for x in cands if os.path.isfile(x)),None)
        require(src is not None,'界面缺 '+p)
        for dst in [TC+p+'.ut','www/ztjm/'+p+'.htm']:
            d=os.path.join(FILES,dst)
            os.makedirs(os.path.dirname(d),exist_ok=True); shutil.copyfile(src,d)
    # 防白屏护栏：luci-static/ztjm 根级不许有业务 .htm（login.htm 例外）
    for e in os.listdir(Z):
        if e.endswith('.htm') and e!='login.htm':
            os.remove(os.path.join(Z,e)); print('[ztjm-apk] 删 6.18 业务 htm（防白屏）: '+e)
    if not os.path.isfile(os.path.join(Z,'login.htm')):
        v=os.path.join(WS,'nwrt','vendor','ztjm-theme','resources-6.18','login.htm')
        if os.path.isfile(v): shutil.copyfile(v,os.path.join(Z,'login.htm'))
    # 大小标识 + 版本标识（R179：单包也能查这版固件装的是哪个主题版本）
    def write_marks():
        sz=sum(os.path.getsize(os.path.join(r,f)) for r,_,fs in os.walk(SUITE) for f in fs if not f.startswith('.'))
        add=['ZTJM_PKG_TAG=%s'%tag,'ZTJM_THEME_VER=%s'%tag,'ZTJM_PKG_SRC=%s'%MODE,
             'ZTJM_PKG_NAME=ztjm-suite','ZTJM_SINGLE_PACKAGE=1',
             'ZTJM_PKG_APK_BYTES=%d'%sz,'ZTJM_PKG_APK_COUNT=1','ZTJM_THEME_RES=主题仓Release-%s'%tag]
        for f in ['etc/ztjm-release',TC+'.ztjm-kernel']:
            q=os.path.join(FILES,f)
            os.makedirs(os.path.dirname(q),exist_ok=True)
            s=open(q,encoding='utf-8').read().splitlines() if os.path.isfile(q) else []
            s=[l for l in s if not l.startswith(('ZTJM_PKG_TAG=','ZTJM_THEME_VER=','ZTJM_PKG_SRC=',
                                                  'ZTJM_PKG_APK_','ZTJM_PKG_NAME=','ZTJM_SINGLE_PACKAGE=','ZTJM_THEME_RES='))]
            open(q,'w',encoding='utf-8').write('\n'.join(s+add)+'\n')
        return sz
    SZ=write_marks()
    print('[ztjm-apk] ✅ 最新主题已自动安装进固件树 tag=%s src=%s 单包=ztjm-suite 字节=%d'%(tag,MODE,SZ))
except Exception as e:
    # 任何异常一律「警告 + 回退 files 层自带静态界面 + vendor 主题包」，不拦编译。
    # 缓存已由 preflight 核验过，即使部分落地失败也要把版本标识写进固件。
    try:
        pre=os.path.join(WS,'nwrt','files','www','cgi-bin','ztjm-data')
        d=os.path.join(FILES,'www','cgi-bin','ztjm-data')
        if os.path.isfile(pre) and not os.path.isfile(d):
            os.makedirs(os.path.dirname(d),exist_ok=True); shutil.copyfile(pre,d)
            try: os.chmod(d,0o755)
            except Exception: pass
            print('[ztjm-apk] 异常回退：rpcd CGI 从 nwrt/files 预置层补齐')
    except Exception: pass
    # R179：write_marks() 定义在 try 末尾，异常发生在它之前时 NameError 会被吞掉，
    # 导致 /etc/ztjm-release 缺版本标识（刷机查不到 tag）。这里内联最小标识兜底。
    try:
        add=['ZTJM_PKG_TAG=%s'%tag,'ZTJM_THEME_VER=%s'%tag,'ZTJM_PKG_SRC=%s'%MODE,
             'ZTJM_PKG_NAME=ztjm-suite','ZTJM_SINGLE_PACKAGE=1','ZTJM_PKG_APK_COUNT=1']
        for f in ['etc/ztjm-release','www/luci-static/ztjm/.ztjm-kernel']:
            q=os.path.join(FILES,f); os.makedirs(os.path.dirname(q),exist_ok=True)
            s=open(q,encoding='utf-8').read().splitlines() if os.path.isfile(q) else []
            s=[l for l in s if not l.startswith(('ZTJM_PKG_TAG=','ZTJM_THEME_VER=','ZTJM_PKG_SRC=',
                                                  'ZTJM_PKG_NAME=','ZTJM_SINGLE_PACKAGE=','ZTJM_PKG_APK_COUNT='))]
            open(q,'w',encoding='utf-8').write('\n'.join(s+add)+'\n')
    except Exception: pass
    die('拉取/解包/落地失败（回退自带包，入口链完整，编译继续）: '+str(e)[:220])
PY
rc=$?
exit $rc
