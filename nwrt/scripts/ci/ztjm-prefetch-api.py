#!/usr/bin/env python3
# R193 / #38 · ZTJM 单包 API 资产预下载（只换下载通道，不解析/不写任何配置）
# 用 GH_TOKEN 走 api.github.com /releases/latest 拿 asset id，再带
# Accept: application/octet-stream 下载 ztjm-suite apk 与同名 .sha256 校验；
# 成功后主件走离线桩 ZTJM_LOCAL_PKG；失败退出非 0，由 build.yml 回退主题仓三路链。
import os, sys, json, urllib.request, hashlib
dest = sys.argv[1] if len(sys.argv) > 1 else 'ztjm-latest'
repo = 'gggbin2026/AP-WDS-ZTJM'
tok = os.environ.get('GH_TOKEN', '')
h = {'User-Agent': 'nwrt-r193', 'Accept': 'application/vnd.github+json'}
if tok: h['Authorization'] = 'Bearer ' + tok
def api(u, hdr=None, timeout=60):
    hh = dict(h); hh.update(hdr or {})
    return urllib.request.urlopen(urllib.request.Request(u, headers=hh), timeout=timeout)
try:
    r = json.load(api('https://api.github.com/repos/%s/releases/latest' % repo, timeout=30))
    tag = r.get('tag_name', '')
    a = next((x for x in r.get('assets', []) if x['name'].startswith('ztjm-suite-') and x['name'].endswith('.apk')), None)
    if not a: sys.exit('无 ztjm-suite apk 资产')
    os.makedirs(dest, exist_ok=True)
    p = os.path.join(dest, a['name'])
    oct_ = {'Accept': 'application/octet-stream'}
    with api('https://api.github.com/repos/%s/releases/assets/%s' % (repo, a['id']), oct_, timeout=180) as f, open(p, 'wb') as o:
        o.write(f.read())
    sz = os.path.getsize(p)
    if sz < 4096 or (a.get('size') and int(a['size']) != sz): sys.exit('下载大小不符 %d' % sz)
    sha = hashlib.sha256(open(p, 'rb').read()).hexdigest()
    sh = next((x for x in r.get('assets', []) if x['name'] == a['name'] + '.sha256'), None)
    if sh:
        want = api('https://api.github.com/repos/%s/releases/assets/%s' % (repo, sh['id']), oct_, timeout=60).read().decode().split()[0]
        if want != sha: sys.exit('sha256 不符')
    print('[ztjm-pre] %s / %s / %d B / sha256=%s' % (tag, a['name'], sz, sha[:12]))
    open(os.path.join(dest, 'release-stamp.txt'), 'w').write('\n'.join([
        'ZTJM_REPO=' + repo, 'ZTJM_TAG=' + tag, 'ZTJM_FMT=apk', 'ZTJM_SINGLE_PACKAGE=1',
        'ZTJM_SOURCE=api-assets-r193', 'ZTJM_PKG=ztjm-suite|%s|%s' % (a['name'], sha)]) + '\n')
except Exception as e:
    print('::warning::[ztjm-pre] API 资产预下载失败：%s' % str(e)[:160])
    sys.exit(1)
