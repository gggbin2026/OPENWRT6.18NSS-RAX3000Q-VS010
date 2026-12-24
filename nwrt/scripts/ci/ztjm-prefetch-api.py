#!/usr/bin/env python3
# R221-B · ZTJM 单包 API 资产预下载：锁死「最新 tag ↔ 精确资产 ↔ sha256」
# B（一次性）① 清单拉取改 curl + no-cache 头 + 时间戳 + 每次覆盖写，杜绝 CDN/代理缓存旧清单
# 只下载 + 校验 + 写版本戳；不解析/不写任何配置，不装包、不改主题运行时。
# ---------------------------------------------------------------------------
# 旧版（R193）三处会被主题仓判「拉的不是最新 / 混存老包」：
#   ① 只走 api.github.com /releases/latest，用 next() 取【第一个】ztjm-suite-*.apk，
#      完全不读主题仓权威固定清单 latest-release.json（schema=5，带 tag/version/
#      assets.apk.ztjm-suite.name+sha256+size+latest_url / recommended / formats）。
#   ② stamp 只写 ZTJM_TAG，不写包名与 sha；主件 ZTJM_LOCAL_PKG 离线桩模式下不校验
#      「装进固件的包属于哪个 tag」——主件 34 项映射 + R326~R339 字面串断言是 R348
#      时代口径，主题仓 R373 源码全都能过，反过来【老包也能全过】，不具备辨新旧能力。
#   ③ 不清 DEST 里残留的 ztjm-suite*.apk，build.yml 用 find | head -1 选包不确定。
# R220 修法（与主题仓 scripts/ztjm-latest-fetch.sh ① 同口径）：
#   · 优先读 /releases/latest/download/latest-release.json 固定清单；
#   · 用清单里的【精确资产名】去 API /releases/latest 找 asset id（绝不 next 第一个）；
#   · 三方强校验：清单 tag == API latest tag == 资产名解析出的版本；
#     文件 sha256 == 清单 sha256 == 同名 .sha256 资产；size 与清单/API 一致；
#   · 清掉 DEST 其它 ztjm-suite*.apk，只留本次精确资产；
#   · stamp 写 ZTJM_PKG_TAG / ZTJM_PKG_NAME / ZTJM_PKG_SHA256 / ZTJM_SOURCE，
#     build.yml 汇总打印 tag+包名+sha 前 12，主题仓一眼可核。
#   · 清单不可达时明确告警并降级为「只 API + 同名 .sha256 资产」模式，stamp 标
#     ZTJM_SOURCE=api-assets-only(r193-fallback)，绝不静默声称「已锁最新清单」。
import os, sys, json, urllib.request, hashlib, re, time, subprocess
dest = sys.argv[1] if len(sys.argv) > 1 else 'ztjm-latest'
repo = 'gggbin2026/AP-WDS-ZTJM'
tok = os.environ.get('GH_TOKEN', '')
h = {'User-Agent': 'nwrt-r220', 'Accept': 'application/vnd.github+json'}
if tok: h['Authorization'] = 'Bearer ' + tok
BASE = 'https://github.com/' + repo
LATEST_JSON = BASE + '/releases/latest/download/latest-release.json'
def api(u, hdr=None, timeout=60):
    hh = dict(h); hh.update(hdr or {})
    return urllib.request.urlopen(urllib.request.Request(u, headers=hh), timeout=timeout)
def warn(m): print('::warning::[ztjm-pre] ' + m)
def fetch_manifest():
    # B①：curl 加 no-cache 头 + 时间戳 query，每次【覆盖写】dest/latest-release.json，
    # 绝不复用上一次编译留下的清单文件（缓存旧清单 = 装旧包）。
    out = os.path.join(dest, 'latest-release.json')
    url = LATEST_JSON + '?_=' + str(int(time.time() * 1000))
    cmd = ['curl', '-fsSL', '--max-time', '60',
           '-H', 'Cache-Control: no-cache', '-H', 'Pragma: no-cache',
           '-H', 'Accept: application/octet-stream',
           '-H', 'User-Agent: nwrt-r221-b', '-o', out, url]
    if tok: cmd[3:3] = ['-H', 'Authorization: Bearer ' + tok]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0: raise RuntimeError('curl 清单失败: ' + (r.stderr or '')[:120])
    raw = open(out, 'rb').read()
    if len(raw) < 20: raise RuntimeError('清单覆盖写后为空/过短 %d B' % len(raw))
    print('[ztjm-pre] B① curl no-cache + 时间戳覆盖写: %s (%d B)' % (out, len(raw)))
    return raw
def die(m):
    # R220：任何失败都清掉 DEST 里的 apk，绝不给主件的回退链（find | head -1）留坏包/旧包。
    for f in os.listdir(dest):
        if (f.startswith('ztjm-suite') and f.endswith('.apk')) or f in ('latest-release.json', 'pkg.sha256'):
            os.remove(os.path.join(dest, f)); print('[ztjm-pre] 失败清理: %s' % f)
    print('::error::[ztjm-pre] ' + m); sys.exit(1)
try:
    os.makedirs(dest, exist_ok=True)
    # ---- ① 权威固定清单（主题仓 release.yml 每次发版生成，永远指向最新 Release）----
    info = None; ctag = ''; cname = ''; csha = ''; csize = 0; src = ''
    try:
        info = json.loads(fetch_manifest())
        ctag = info.get('tag', '')
        grp = (info.get('assets') or {}).get('apk', {}) or {}
        a = grp.get('ztjm-suite') or {}
        cname = a.get('name', '')
        csha = (a.get('sha256') or '').strip().lower()
        csize = int(a.get('size') or 0)
        rec = (info.get('recommended') or {}).get('apk', '')
        if rec and cname and rec != cname: die('清单 recommended.apk=%s 与 assets.apk=%s 不一致' % (rec, cname))
        if not (ctag and cname and cname.endswith('.apk')): die('固定清单缺 tag 或精确 .apk 资产名（schema=%s）' % info.get('schema'))
        v = info.get('version', '') or ctag.lstrip('v')
        if v and ('-' + v + '-') not in cname and ('_' + v + '-') not in cname:
            die('清单 version=%s 与资产名 %s 不匹配（拒绝信任说谎的清单）' % (v, cname))
        src = 'latest-release.json+api-assets'
        print('[ztjm-pre] ① 权威清单: tag=%s schema=%s asset=%s sha=%s size=%d'
              % (ctag, info.get('schema'), cname, csha[:12] or '(无)', csize))
    except SystemExit: raise
    except Exception as e:
        warn('权威清单 latest-release.json 不可达（%s），降级只走 API + .sha256 资产' % str(e)[:120])
        info = None
    # ---- ② API /releases/latest：拿 tag 与精确 asset id ----
    r = json.load(api('https://api.github.com/repos/%s/releases/latest' % repo, timeout=30))
    atag = r.get('tag_name', '')
    if not atag: die('API /releases/latest 缺 tag_name')
    assets = {x['name']: x for x in r.get('assets', [])}
    if info:
        if ctag != atag: die('清单 tag=%s 与 API latest tag=%s 不一致（发版瞬态/清单漂移，拒绝装旧包）' % (ctag, atag))
        name = cname
        if name not in assets: die('精确资产 %s 不在 API latest 的 assets 里' % name)
    else:
        cand = [x['name'] for x in r.get('assets', []) if x['name'].startswith('ztjm-suite-') and x['name'].endswith('.apk')]
        if len(cand) != 1: die('API latest 里 ztjm-suite apk 数应为 1，实为 %d（%s）；拒绝 head -1 猜包' % (len(cand), cand))
        name = cand[0]
        src = 'api-assets-only(r193-fallback)'
        warn('降级模式：无权威清单，仅按 API 唯一 apk 资产 %s 拉包，请主题仓核对 tag=%s' % (name, atag))
    a = assets[name]
    asize = int(a.get('size') or 0)
    if csize and asize and csize != asize: die('清单 size=%d 与 API size=%d 不一致' % (csize, asize))
    # ---- ③ 清 DEST 里残留的其它 apk，杜绝混存 ----
    for f in os.listdir(dest):
        if f.startswith('ztjm-suite') and f.endswith('.apk') and f != name:
            os.remove(os.path.join(dest, f)); print('[ztjm-pre] 清残留旧包: %s' % f)
    # ---- ④ 下载精确资产 ----
    p = os.path.join(dest, name)
    oct_ = {'Accept': 'application/octet-stream'}
    with api('https://api.github.com/repos/%s/releases/assets/%s' % (repo, a['id']), oct_, timeout=180) as f, open(p, 'wb') as o:
        o.write(f.read())
    sz = os.path.getsize(p)
    if sz < 4096 or (asize and int(asize) != sz): die('下载大小不符 %d（API %d）' % (sz, asize))
    sha = hashlib.sha256(open(p, 'rb').read()).hexdigest()
    if csha and csha != sha: die('文件 sha256=%s 与清单 sha256=%s 不符（拒绝装旧/串包）' % (sha[:12], csha[:12]))
    # ---- ⑤ 同名 .sha256 资产三方比对 ----
    sh = assets.get(name + '.sha256')
    if sh:
        want = api('https://api.github.com/repos/%s/releases/assets/%s' % (repo, sh['id']), oct_, timeout=60).read().decode().split()[0].strip().lower()
        if want != sha: die('文件 sha256 与 %s.sha256 资产不符' % name)
    elif not csha:
        warn('清单与 .sha256 资产都缺 sha256，本轮仅按 API 精确资产名 + size 校验')
    print('[ztjm-pre] ✅ %s / %s / %d B / sha256=%s / 来源=%s' % (atag, name, sz, sha[:12], src))
    open(os.path.join(dest, 'release-stamp.txt'), 'w').write('\n'.join([
        'ZTJM_REPO=' + repo, 'ZTJM_TAG=' + atag, 'ZTJM_PKG_TAG=' + atag,
        'ZTJM_PKG_NAME=' + name, 'ZTJM_PKG_SHA256=' + sha,
        'ZTJM_FMT=apk', 'ZTJM_SINGLE_PACKAGE=1', 'ZTJM_SOURCE=' + src,
        'ZTJM_PKG=ztjm-suite|%s|%s' % (name, sha)]) + '\n')
except SystemExit: raise
except Exception as e:
    warn('API 资产预下载失败：%s' % str(e)[:160])
    sys.exit(1)
