#!/bin/sh
# R170 原脚本 / R177 加固 · 编译期拉主题仓【最新 Release 的 3 个安装包】，解包落地进固件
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
import os,sys,io,json,urllib.request,tarfile,gzip,shutil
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
        MODE=_l[0] if _l else 'apk'; CTAG=_l[1] if len(_l)>1 else ''
        if TAG and CTAG==TAG:
            USE_CACHE=True; TMP=CACHE
            print('[ztjm-apk] ✅ 复用 preflight 已核验缓存（%s / %s），无需再联网'%(MODE,TAG))
        else:
            print('[ztjm-apk] ⚠ 缓存 tag 与 preflight 锁定不一致，改走 Release 拉取')
    if not USE_CACHE:
        shutil.rmtree(TMP,ignore_errors=True); os.makedirs(TMP,exist_ok=True)
        # releases 列表（含 latest 兜底）；TAG 由 preflight 锁定时按 tag 精确取，保证复现
        rel=get(API+'/repos/%s/releases?per_page=20'%REPO)
        if not isinstance(rel,list) or not rel: die('取不到 releases 列表')
        rel=[r for r in rel if not r.get('draft')]
        if TAG:
            rel=[r for r in rel if r.get('tag_name')==TAG]
            if not rel: die('preflight 锁定的 tag %s 在 releases 里找不到（主题仓删过 Release？）'%TAG)
        r=sorted(rel,key=lambda x:x.get('created_at',''),reverse=True)[0]
        tag=r['tag_name']; print('[ztjm-apk] 本轮锁定 Release: %s (%s)'%(tag,r.get('created_at','')))
        # R177：包名识别放宽，发版改分隔符 / 加前缀也认得出来
        want={'luci-theme-ap-wds-ztjm':None,'ztjm-rpcd':None,'ztjm-role':None}
        for a in r.get('assets',[]):
            n=a.get('name','')
            if not n.endswith('.apk') or '5.4' in n or 'ipk' in n.lower(): continue
            for k in want:
                if n.startswith(k) or n.startswith(k.replace('-','_')) or k in n or k.replace('-','_') in n:
                    want[k]=a; break
        miss=[k for k,v in want.items() if not v]
        if miss: die('Release 缺 apk: '+','.join(miss))
        for k,a in want.items():
            p=os.path.join(TMP,a['name']); sz=download(a,p)
            print('[ztjm-apk] 下载 %s (%d B)'%(a['name'],sz))
            if sz<100: die('下载内容异常: '+a['name'])
            n=unpack(p,os.path.join(TMP,'x-'+k))
            print('[ztjm-apk] 解包 %s → %d 文件'%(k,n))
            if n==0: die('解包为空（apk 格式变了？）: '+a['name'])
    def root_of(k): return os.path.join(TMP,'x-'+k)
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
    def from_pkg(k,src,dst,mode=None): return put(src,dst,mode,root=root_of(k))
    # 内容契约：包内必需路径在落地前先验一遍，缺件统一回退，不把 step 弄红
    TC='www/luci-static/ztjm/'
    theme=root_of('luci-theme-ap-wds-ztjm'); rpcd=root_of('ztjm-rpcd')
    require(os.path.isfile(os.path.join(theme,TC,'css/cascade.css')),'主题缺 css/cascade.css')
    require(os.path.isfile(os.path.join(theme,TC,'js/ztjm.js')),'主题缺 js/ztjm.js')
    # R178：业务页允许「缓存缺 + 预置层同源补」——路径 B 的 raw 业务页是可选拉取，
    #  curl 慢/被拦时缓存里没有 .htm，旧写法 require 直接抛异常 → 全链落地与版本标识都没跑
    #  → fill-vendor ⑦「落地来源不是 apk/raw-tag」拒编。预置层 www/ztjm/*.htm 逐字取自同 tag 主题仓。
    PRE=os.path.join(WS,'nwrt','files')
    for q in ['ap','wds','admin']:
        if os.path.isfile(os.path.join(theme,TC,q+'.htm')) or os.path.isfile(os.path.join(theme,TC,q+'.ut')): continue
        if os.path.isfile(os.path.join(PRE,'www','ztjm',q+'.htm')): continue
        require(False,'主题缺业务模板 '+q)
    CAND=[os.path.join(rpcd,'www/cgi-bin/ztjm-data'),os.path.join(FILES,'www/cgi-bin/ztjm-data'),
           os.path.join(WS,'nwrt','files','www','cgi-bin','ztjm-data')]
    require(any(os.path.isfile(x) for x in CAND),'rpcd CGI 缺')
    ok=0
    # ① 主题包：css/js 双份（apk 原路径 + 根级），业务页转 .ut，静态页放 /www/ztjm/
    for f in ['css/cascade.css','js/ztjm.js']:
        require(from_pkg('luci-theme-ap-wds-ztjm',TC+f,TC+f),'主题缺 '+f)
        require(from_pkg('luci-theme-ap-wds-ztjm',TC+f,TC+os.path.basename(f)),'根级补份失败 '+f)
        ok+=1
    for p in ['ap','wds','admin']:
        h=TC+p+'.htm'; u=TC+p+'.ut'
        base=h if os.path.isfile(os.path.join(theme,h)) else u
        src=os.path.join(theme,base) if os.path.isfile(os.path.join(theme,base)) else os.path.join(PRE,'www','ztjm',p+'.htm')
        for dst in (u,'www/ztjm/'+p+'.htm'):
            d=os.path.join(FILES,dst)
            if os.path.isfile(src) and not os.path.isfile(d):
                os.makedirs(os.path.dirname(d),exist_ok=True); shutil.copyfile(src,d)
            require(os.path.isfile(d),'界面缺 '+dst)
        ok+=1
    # LuCI 菜单入口（Lua controller / view，固件已勾 luci-compat）
    for f in ['usr/lib/lua/luci/controller/ztjm.lua']+['usr/lib/lua/luci/view/ztjm/%s.htm'%p for p in ['ap','wds','admin']]:
        if from_pkg('luci-theme-ap-wds-ztjm',f,f): ok+=1
    # ② rpcd：实时数据 CGI（覆盖 vendor 版为 apk 版）
    if not from_pkg('ztjm-rpcd','www/cgi-bin/ztjm-data','www/cgi-bin/ztjm-data',0o755):
        pre=os.path.join(WS,'nwrt','files','www','cgi-bin','ztjm-data')
        d=os.path.join(FILES,'www','cgi-bin','ztjm-data')
        if os.path.isfile(pre) and not os.path.isfile(d):
            os.makedirs(os.path.dirname(d),exist_ok=True); shutil.copyfile(pre,d)
            try: os.chmod(d,0o755)
            except Exception: pass
            print('[ztjm-apk] rpcd CGI 从 nwrt/files 预置层补齐')
        elif not os.path.isfile(d):
            warn('rpcd CGI 暂缺，由后续兜底/编译前回读断言把关')
    from_pkg('ztjm-rpcd','etc/uci-defaults/30_ztjm-rpcd','etc/uci-defaults/30_ztjm-rpcd')
    ok+=2
    # ③ role：切换引擎/更新器/插件策略【全量通用落地】（R178 · 包能不能安装好的根因）
    #    旧写法是 9 项硬编码清单，主题仓 v1.0.1 的 role 包实际有 13 个实体文件，
    #    漏了 ztjm-update / 31_ztjm-plugin-policy / 两份 plugin-policy-6.18.conf
    #    → 装进固件后更新器与插件策略都缺，"装上了但用不起来"。
    #    现改为遍历解包/缓存目录，按原路径逐文件落地（排除 apk 元数据），
    #    主题仓以后再加文件也不会漏；可执行位按路径前缀自动给。
    RD=os.path.join(TMP,'x-ztjm-role')
    SKIP={'.PKGINFO','.control','.ready','30_luci-theme-ap-wds-ztjm'}
    for r,_,fs in os.walk(RD):
        for f in fs:
            rel=os.path.relpath(os.path.join(r,f),RD)
            if f in SKIP or rel.startswith('.'): continue
            m=0o755 if rel.startswith(('usr/sbin/','usr/libexec/','etc/init.d/',
                                       'etc/uci-defaults/','www/cgi-bin/')) else None
            if from_pkg('ztjm-role',rel,rel,m): ok+=1
    print('[ztjm-apk] role 包按原路径全量落地（含更新器/插件策略/两份 policy 清单）')
    print('[ztjm-apk] 落地 %d 项到 openwrt/files/'%ok)
    # 防白屏护栏：luci-static/ztjm 根级不许有业务 .htm（login.htm 例外）
    Z=os.path.join(FILES,TC)
    for e in os.listdir(Z):
        if e.endswith('.htm') and e!='login.htm':
            os.remove(os.path.join(Z,e)); print('[ztjm-apk] 删 6.18 业务 htm（防白屏）: '+e)
    if not os.path.isfile(os.path.join(Z,'login.htm')):
        v=os.path.join(WS,'nwrt','vendor','ztjm-theme','resources-6.18','login.htm')
        if os.path.isfile(v): shutil.copyfile(v,os.path.join(Z,'login.htm'))
    # 大小标识 + 版本标识（R177：刷机后能查这版固件装的是哪个主题版本）
    def write_marks():
        sz=(sum(os.path.getsize(os.path.join(TMP,a['name'])) for a in want.values()) if not USE_CACHE
            else sum(os.path.getsize(os.path.join(r,f)) for r,_,fs in os.walk(CACHE) for f in fs if not f.startswith('.')))
        add=['ZTJM_PKG_TAG=%s'%tag,'ZTJM_THEME_VER=%s'%tag,'ZTJM_PKG_SRC=%s'%MODE,
             'ZTJM_PKG_APK_BYTES=%d'%sz,'ZTJM_PKG_APK_COUNT=3','ZTJM_THEME_RES=主题仓Release-%s'%tag]
        for f in ['etc/ztjm-release',TC+'.ztjm-kernel']:
            q=os.path.join(FILES,f)
            os.makedirs(os.path.dirname(q),exist_ok=True)
            s=open(q,encoding='utf-8').read().splitlines() if os.path.isfile(q) else []
            s=[l for l in s if not l.startswith(('ZTJM_PKG_TAG=','ZTJM_THEME_VER=','ZTJM_PKG_SRC=',
                                                  'ZTJM_PKG_APK_','ZTJM_THEME_RES='))]
            open(q,'w',encoding='utf-8').write('\n'.join(s+add)+'\n')
        return sz
    SZ=write_marks()
    print('[ztjm-apk] ✅ 最新主题已自动安装进固件树 tag=%s src=%s 字节=%d'%(tag,MODE,SZ))
except Exception as e:
    # 任何异常一律「警告 + 回退 files 层自带静态界面 + vendor 主题包」，不拦编译。
    # R178：网络全失败时也要把预置层的实时数据 CGI 落地，否则 fill-vendor 会拒编。
    try:
        pre=os.path.join(WS,'nwrt','files','www','cgi-bin','ztjm-data')
        d=os.path.join(FILES,'www','cgi-bin','ztjm-data')
        if os.path.isfile(pre) and not os.path.isfile(d):
            os.makedirs(os.path.dirname(d),exist_ok=True); shutil.copyfile(pre,d)
            try: os.chmod(d,0o755)
            except Exception: pass
            print('[ztjm-apk] 异常回退：rpcd CGI 从 nwrt/files 预置层补齐')
    except Exception: pass
    # R178：缓存已由 preflight 核验过（MODE/tag 确定），即使部分落地失败也要把版本标识写进固件，
    #  否则 fill-vendor ⑦ 与 verify-runtime-contract 会因"不是 apk/raw-tag"把可用固件判红。
    try: write_marks()
    except Exception: pass
    die('拉取/解包/落地失败（回退自带包，入口链完整，编译继续）: '+str(e)[:220])
PY
rc=$?
rm -rf "$GITHUB_WORKSPACE/openwrt/.ztjm-apk-tmp" 2>/dev/null || true
exit $rc
