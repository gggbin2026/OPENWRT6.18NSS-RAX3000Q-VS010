#!/bin/sh
# R170 · 编译期拉主题仓【最新 Release 的 3 个安装包】，解包落地进固件
# ------------------------------------------------------------------
# 口径（逐条对齐主题仓 R282 对接约定 / 固件仓 R169 契约）：
#  · 不在编译期 apk add / opkg install（那是运行时命令，且 apk 未签名）
#  · 不装 30_luci-theme-ap-wds-ztjm、不写 mediaurlbase → 由固件 luci-fix 设
#  · 6.18 业务 .htm → 转 .ut 落 /luci-static/ztjm/（防白屏）；静态界面页另放 /www/ztjm/
#  · apk 的 css/js 在 css/ js/ 子目录，ucode header 与 R169 契约要根级 → 双份落地
#  · ztjm-role 切换引擎文件按原路径落地（uci-defaults 只在缺失时写 /etc/config/ztjm，不抢系统配置）
#  · 任一环节失败 → 仅警告、退出 0：主题步的 vendor 自带包已打底，编译照常成功
#    ZTJM_PKG_STRICT=1 才停编（用于排查）
set -u
python3 - <<'PY'
import os,sys,io,json,urllib.request,tarfile,gzip,shutil,hashlib
WS=os.environ.get('GITHUB_WORKSPACE',os.getcwd())
ROOT=os.path.join(WS,'openwrt')
FILES=os.path.join(ROOT,'files')
TOKEN=os.environ.get('GH_TOKEN') or os.environ.get('GITHUB_TOKEN','')
REPO=os.environ.get('ZTJM_REPO','gggbin2026/AP-WDS-ZTJM')
TAG=os.environ.get('ZTJM_PKG_TAG','')          # 空=取最新 Release
STRICT=os.environ.get('ZTJM_PKG_STRICT','')=='1'
API='https://api.github.com'
H={'Accept':'application/vnd.github+json','User-Agent':'vs010-r170','X-GitHub-Api-Version':'2022-11-28'}
if TOKEN: H['Authorization']='Bearer '+TOKEN
def warn(m): print('[ztjm-apk] ⚠ '+m)
def die(m):
    print(('::error::' if STRICT else '::warning::')+'[ztjm-apk] '+m)
    sys.exit(1 if STRICT else 0)
def get(url,hdr=None):
    h=dict(H); h.update(hdr or {})
    return json.load(urllib.request.urlopen(urllib.request.Request(url,headers=h),timeout=60))
def download(url,dst):
    h=dict(H); h['Accept']='application/octet-stream'
    req=urllib.request.Request(url,headers=h)
    with urllib.request.urlopen(req,timeout=120) as x, open(dst,'wb') as o:
        shutil.copyfileobj(x,o)
    return os.path.getsize(dst)
def unpack(apk,out):
    """apk = 拼接的 gzip 段(签名/control/data)，逐段 tar 解出常规文件"""
    b=open(apk,'rb').read(); pos=0; got=0
    while True:
        i=b.find(b'\x1f\x8b\x08',pos)
        if i<0: break
        try:
            d=gzip.GzipFile(fileobj=io.BytesIO(b[i:])).read()
            with tarfile.open(fileobj=io.BytesIO(d)) as t:
                for m in t.getmembers():
                    if not m.isfile(): continue
                    rel=m.name.lstrip('/')
                    if rel.startswith('.') or '/..' in rel or rel.startswith('..'): continue
                    p=os.path.join(out,rel); os.makedirs(os.path.dirname(p),exist_ok=True)
                    with open(p,'wb') as o: o.write(t.extractfile(m).read())
                    got+=1
            pos=i+len(d)
        except Exception: pos=i+3
        if pos>=len(b): break
    return got
def put(src,dst,mode=None,root=None):
    base=root or TMP
    s=os.path.join(base,src)
    if not os.path.isfile(s): return False
    d=os.path.join(FILES,dst); os.makedirs(os.path.dirname(d),exist_ok=True)
    shutil.copyfile(s,d)
    if mode is not None:
        try: os.chmod(d,mode)
        except Exception: pass
    return True
TMP=os.path.join(ROOT,'.ztjm-apk-tmp'); shutil.rmtree(TMP,ignore_errors=True); os.makedirs(TMP,exist_ok=True)
try:
    rel=get(API+'/repos/%s/releases'%REPO+'?per_page=10')
    if not isinstance(rel,list) or not rel: die('取不到 Release 列表')
    rel=[r for r in rel if not r.get('draft')]
    if TAG: rel=[r for r in rel if r.get('tag_name')==TAG]
    r=sorted(rel,key=lambda x:x.get('created_at',''),reverse=True)[0]
    tag=r['tag_name']; print('[ztjm-apk] 最新 Release: %s (%s)'%(tag,r.get('created_at','')))
    want={'luci-theme-ap-wds-ztjm':None,'ztjm-rpcd':None,'ztjm-role':None}
    for a in r.get('assets',[]):
        n=a.get('name','')
        if not n.endswith('.apk'): continue
        for k in want:
            if n.startswith(k+'-') or n.startswith(k+'_'): want[k]=a; break
    miss=[k for k,v in want.items() if not v]
    if miss: die('Release 缺 apk: '+','.join(miss))
    for k,a in want.items():
        p=os.path.join(TMP,a['name'])
        sz=download(a['url'],p)
        print('[ztjm-apk] 下载 %s (%d B)'%(a['name'],sz))
        if sz<100: die('下载内容异常: '+a['name'])
        n=unpack(p,os.path.join(TMP,'x-'+k))
        print('[ztjm-apk] 解包 %s → %d 文件'%(k,n))
        if n==0: die('解包为空: '+a['name'])
except Exception as e:
    die('拉取/解包失败（回退 files 层自带的 v1.0.1 静态界面 + vendor 主题包，入口链完整，编译继续）: '+str(e)[:200])
X=os.path.join(TMP,'x')
# 合并三个解包目录到统一视图（按包分别落地，避免同名覆盖歧义）
def root_of(k): return os.path.join(TMP,'x-'+k)
def from_pkg(k,src,dst,mode=None): return put(src,dst,mode,root=root_of(k))
TC='www/luci-static/ztjm/'
ok=0
# ① 主题包：css/js 双份（apk 原路径 + 根级），业务页转 .ut，静态页放 /www/ztjm/
for f in ['css/cascade.css','js/ztjm.js']:
    assert from_pkg('luci-theme-ap-wds-ztjm',TC+f,TC+f), '主题缺 '+f
    assert from_pkg('luci-theme-ap-wds-ztjm',TC+f,TC+os.path.basename(f)), '根级补份失败 '+f
    ok+=1
for p in ['ap','wds','admin']:
    assert from_pkg('luci-theme-ap-wds-ztjm',TC+p+'.htm',TC+p+'.ut'), '6.18 模板缺 '+p
    assert from_pkg('luci-theme-ap-wds-ztjm',TC+p+'.htm','www/ztjm/'+p+'.htm'), '静态界面缺 '+p
    ok+=1
# LuCI 菜单入口（Lua controller / view，固件已勾 luci-compat）
for f in ['usr/lib/lua/luci/controller/ztjm.lua']+['usr/lib/lua/luci/view/ztjm/%s.htm'%p for p in ['ap','wds','admin']]:
    if from_pkg('luci-theme-ap-wds-ztjm',f,f): ok+=1
# ② rpcd：实时数据 CGI（覆盖 vendor 版为 apk 版）
assert from_pkg('ztjm-rpcd','www/cgi-bin/ztjm-data','www/cgi-bin/ztjm-data',0o755), 'rpcd CGI 缺'
assert from_pkg('ztjm-rpcd','etc/uci-defaults/30_ztjm-rpcd','etc/uci-defaults/30_ztjm-rpcd'), 'rpcd uci-defaults 缺'
ok+=2
# ③ role：切换引擎（不装 theme 的 uci-defaults，不写 mediaurlbase）
for f,m in [('usr/sbin/ztjm-role',0o755),('usr/libexec/rpcd/ztjm',0o755),
            ('usr/lib/rpcd/acl.d/ztjm.json',None),('usr/lib/ztjm/ztjm-role.js',None),
            ('usr/share/luci/menu.d/ztjm-role.json',None),('www/cgi-bin/ztjm-role',0o755),
            ('etc/config/ztjm',None),('etc/init.d/ztjm-role',0o755),
            ('etc/uci-defaults/30_ztjm-role',0o755)]:
    if from_pkg('ztjm-role',f,f,m): ok+=1
print('[ztjm-apk] 落地 %d 项到 openwrt/files/'%ok)
# 防白屏护栏：luci-static/ztjm 根级不许有业务 .htm（login.htm 例外）
Z=os.path.join(FILES,TC)
for e in os.listdir(Z):
    if e.endswith('.htm') and e!='login.htm':
        os.remove(os.path.join(Z,e)); print('[ztjm-apk] 删 6.18 业务 htm（防白屏）: '+e)
# apk 未带 login.htm 时从 vendor 补（R169 契约要 .ut 三页 + css/js + 标识，login 保登录页）
if not os.path.isfile(os.path.join(Z,'login.htm')):
    v=os.path.join(WS,'nwrt','vendor','ztjm-theme','resources-6.18','login.htm')
    if os.path.isfile(v): shutil.copyfile(v,os.path.join(Z,'login.htm'))
# 大小标识：包字节数 + 内核 + tag
sz=sum(os.path.getsize(os.path.join(TMP,a['name'])) for a in want.values())
add=['ZTJM_PKG_TAG=%s'%tag,'ZTJM_PKG_SRC=apk','ZTJM_PKG_APK_BYTES=%d'%sz,
     'ZTJM_PKG_APK_COUNT=3','ZTJM_THEME_RES=主题仓Release-%s'%tag]
for f in ['etc/ztjm-release',TC+'.ztjm-kernel']:
    p=os.path.join(FILES,f)
    if os.path.isfile(p):
        s=open(p,encoding='utf-8').read().splitlines()
        s=[l for l in s if not l.startswith(('ZTJM_PKG_TAG=','ZTJM_PKG_SRC=','ZTJM_PKG_APK_','ZTJM_THEME_RES='))]
        open(p,'w',encoding='utf-8').write('\n'.join(s+add)+'\n')
print('[ztjm-apk] ✅ 安装包落地完成 tag=%s apk总字节=%d'%(tag,sz))
PY
rc=$?
rm -rf "$GITHUB_WORKSPACE/openwrt/.ztjm-apk-tmp" 2>/dev/null || true
exit $rc
