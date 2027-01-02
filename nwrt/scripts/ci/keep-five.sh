#!/bin/sh
# R169 · 编译条目 / Release 只保留 5 条（其余删除）
# 用法(在 Actions 里): GH_TOKEN=xxx GITHUB_REPOSITORY=owner/repo MODE=all KEEP=5 sh keep-five.sh
# MODE: runs=只清编译条目, releases=只清Release固件目录, all=两者都清
set -u
KEEP=${KEEP:-${KEEP_RELEASES:-5}}
MODE=${MODE:-all}
REPO=${GITHUB_REPOSITORY:-}
TOKEN=${GH_TOKEN:-${GITHUB_TOKEN:-}}
[ -n "$REPO" ] && [ -n "$TOKEN" ] || { echo "[keep5] 无 GITHUB_REPOSITORY/GH_TOKEN，跳过"; exit 0; }
export KEEP MODE REPO TOKEN
python3 - <<'PY'
import json,os,urllib.request,urllib.error
repo=os.environ['REPO']; token=os.environ['TOKEN']; keep=int(os.environ.get('KEEP','5') or 5)
mode=os.environ.get('MODE','all'); me=str(os.environ.get('GITHUB_RUN_ID',''))
h={'Authorization':'Bearer '+token,'Accept':'application/vnd.github+json','User-Agent':'vs010-keep5','X-GitHub-Api-Version':'2022-11-28'}
def api(url,method='GET'):
    r=urllib.request.Request('https://api.github.com'+url,headers=h,method=method)
    try:
        with urllib.request.urlopen(r,timeout=30) as x:
            return json.loads(x.read().decode() or '{}') if x.status!=204 else {}
    except Exception as e:
        print('[keep5] API',method,url,'跳过:',str(e)[:120]); return None
def get_all(path,key):
    out=[]; page=1
    while page<=10:
        sep='&' if '?' in path else '?'
        d=api(path+sep+'per_page=100&page=%d'%page)
        if not isinstance(d,list) and not isinstance(d,dict): break
        rows=d if isinstance(d,list) else d.get(key,[])
        out+=rows
        if len(rows)<100: break
        page+=1
    return out
def delurl(u): api(u,'DELETE')
if mode in ('runs','all'):
    runs=get_all('/repos/%s/actions/runs'%repo,'workflow_runs')
    runs=[x for x in runs if isinstance(x,dict) and x.get('id')]
    runs.sort(key=lambda x:x.get('created_at',''),reverse=True)
    keep_ids={str(x['id']) for x in runs[:keep]}
    if me and me not in keep_ids:
        keep_ids.add(me)
        if len(keep_ids)>keep:
            for x in reversed(runs[:keep+1]):
                if str(x['id'])!=me and str(x['id']) in keep_ids: keep_ids.discard(str(x['id'])); break
    for x in runs:
        i=str(x['id'])
        if i==me or i in keep_ids: continue
        delurl('/repos/%s/actions/runs/%s'%(repo,i))
    print('[keep5] 编译条目保留 %d 条，删除其余（当前 run %s 不动）'%(keep,me or '-'))
if mode in ('releases','all'):
    rels=get_all('/repos/%s/releases'%repo,'workflow_runs')  # releases 返回 list
    rels=[x for x in rels if isinstance(x,dict) and x.get('id')]
    # 🔴 R441 / R452：源码包所在 Release 永不参与「只留 5 条」清理，否则
    #   下轮 publish 后最老一条被删，9 套又得各自从外网重拉 86MB 大包。
    #   vendor-dl        = 固定离线资产 tag（首选）
    #   25.12-6.18.64-20261227-1436 = 用户实际放 8 个包的固件 Release tag（R452 核验实证）
    PIN_TAGS={'vendor-dl','25.12-6.18.64-20261227-1436'}
    pinned=[x for x in rels if (x.get('tag_name') or '') in PIN_TAGS]
    rels=[x for x in rels if (x.get('tag_name') or '') not in PIN_TAGS]
    rels.sort(key=lambda x:x.get('created_at',''),reverse=True)
    if pinned: print('[keep5] R441/R452 保护离线源码包 Release：%d 个（%s，不参与清理）'%(len(pinned),','.join((x.get('tag_name') or '') for x in pinned)))
    for x in rels[keep:]:
        delurl('/repos/%s/releases/%s'%(repo,x['id']))
        tag=x.get('tag_name') or ''
        if tag: delurl('/repos/%s/git/refs/tags/%s'%(repo,tag))
    print('[keep5] 固件 Release 目录保留 %d 条，删除其余'%keep)
PY
