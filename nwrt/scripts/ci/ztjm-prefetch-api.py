#!/usr/bin/env python3
# R405 对接版 · ZTJM 主题包预下载：优先按编译模式拉【对应模式主题包】，兼容现行权威合包
# 🔴 R408 用户定调：每次编译都拉主题仓 /releases/latest 的最新安装包，**永不锁版本**。
#   v1.0.62 只是 R407 时点实证（历史留痕），不是写死常量：权威 tag 由 authoritative_tag()
#   每轮从 API/atom 动态取，清单 tag / 资产版本串 / 具体 tag 直链都必须等于它。
# 🔴 R407 实证对接（主题仓 R407 时点已发三模式包）：三模式包名由 mode_packages 给出，
#   compat 真值在 compat.apk.MODE（不是 compat.MODE）；assets.apk[包名] 同时给
#   url（具体 tag 直链，优先）/ latest_url（兜底）/ name / sha256 / size。
# 🔴 主题仓 R405 建议（本轮采纳）：每内核出三个模式主题包，固件仓按模式拉对应包，
#   从 latest-release.json 读 mode_packages / assets[apk][<包名>].latest_url /
#   recommended[apk][<包名>] / compat.MODE；不再按 v<VERSION> 拼固定名、不再找 ztjm-suite。
#   🔴 线上实证（2026-12-28）：主题仓 /releases/latest 仍是 v1.0.61 单合包、HEAD 未变，
#      R411 消歧：轨由【本轮清单 schema】判定，与任何具体版本号无关。故本脚本做双轨：
#      清单含 mode_packages → 按模式精确拉三包之一（mode 轨）；
#      清单仍是合包 schema → 逐字沿用 R221-C 权威合包轨并打 ::warning:: 如实标注（不是静默降级）。
#      主题仓一发版，本仓无需改脚本即自动切到 mode 轨；两轨都只走权威清单 + API 资产表，
#      不拼版本名、不回退三路链、不放行无 sha256 的包。
# 工作方式对齐 5.4 仓 tools/fetch-ztjm-clean.sh（R249/R250/B 三处），6.18 侧接 .apk；
# 🔴 R221-C 收敛（采纳主题仓 #55 定位建议）：**权威清单是唯一真值来源，不放行任何降级**。
#   · 权威 latest tag 独立取（API /releases/latest 优先，releases.atom 兜底），
#     仅用于【交叉校验清单 tag】，不把 CDN 清单当唯一真值（CDN 会缓存老清单）；
#   · 清单 tag 必须 == 权威 tag；资产名版本串必须含权威版本号；
#   · 清单不可达 / API 资产表不可达 → 直接拒编并给诊断（curl 已修好，重跑即可），
#     不做多源发现替代（主题仓：「别去关这个门禁，修 curl 就自动走权威路径」）；
#   · API 与 atom 都不可达 → 无法证明最新，直接拒编（R250 严格最新口径）；
#   · 下载优先 API 给的 browser_download_url 具体 tag 直链（不经 latest CDN 缓存重定向），
#     API asset id 通道兜底；包体真值仍由清单 sha256 + 同名 .sha256 资产三方锁定；
#   · B① 清单 curl no-cache 头 + 时间戳 + 每次覆盖写；
#   · B③ 解包前清空 / 解后 sha256sum -c 由 build.yml 接入步负责（本脚本只给真值）。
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
# R220 修法（与主题仓 scripts/ztjm-latest-fetch.sh ① 同口径）：权威清单 + 精确资产 +
#   清单 tag == API latest tag == 资产名版本 + 文件 sha == 清单 sha == .sha256 资产 + 清残留。
# 🔴 R221-B 事故复盘（run 51594517804 / #55）：
#   fetch_manifest() 用列表切片在固定下标插 token 头，把 ['-H','Authorization: ...'] 塞进了
#   '--max-time' 与 '60' 之间 → curl 报「option --max-time: expected a proper numerical
#   parameter」→ 清单不可达 → 降级 api-assets-only(r193-fallback) → 被 fail-fast 拒编。
#   现改为【先构造 headers 列表再拼 cmd】，并加 cmd[--max-time+1].isdigit() 自检。
import os, sys, json, urllib.request, hashlib, re, time, subprocess
dest = sys.argv[1] if len(sys.argv) > 1 else 'ztjm-latest'
repo = 'gggbin2026/AP-WDS-ZTJM'
# R405：本次编译的固件模式由 build.yml 的 matrix.mode 传入（ap / wds-master / wds-client）
MODE = os.environ.get('NWRT_MODE', '').strip()
MODE_SLUG = {'ap': 'ap', 'wds-master': 'wds-master', 'wds-client': 'wds-client'}
tok = os.environ.get('GH_TOKEN', '')
h = {'User-Agent': 'nwrt-r221-c', 'Accept': 'application/vnd.github+json'}
if tok: h['Authorization'] = 'Bearer ' + tok
BASE = 'https://github.com/' + repo
LATEST_JSON = BASE + '/releases/latest/download/latest-release.json'
API_LATEST = 'https://api.github.com/repos/%s/releases/latest' % repo
ATOM = BASE + '/releases.atom'
TMP = '/tmp'

def api(u, hdr=None, timeout=60):
    hh = dict(h); hh.update(hdr or {})
    return urllib.request.urlopen(urllib.request.Request(u, headers=hh), timeout=timeout)
def warn(m): print('::warning::[ztjm-pre] ' + m)
def curl(url, out, timeout=60, extra=None):
    # 🔴 唯一拼命令处：headers 先整段构造，再拼在 '--max-time <数值>' 之后，
    #    绝不在数值后面做切片插入（R221-B 事故就是这么炸的）。
    hdrs = ['-H', 'Cache-Control: no-cache', '-H', 'Pragma: no-cache',
            '-H', 'Accept: application/octet-stream', '-H', 'User-Agent: nwrt-r221-c']
    if tok: hdrs += ['-H', 'Authorization: Bearer ' + tok]
    if extra: hdrs += list(extra)
    cmd = ['curl', '-fsSL', '--retry', '3', '--max-time', str(timeout)] + hdrs + ['-o', out, url]
    assert cmd[cmd.index('--max-time') + 1].isdigit(), 'curl --max-time 后必须紧跟数值（R221-B 防回归）'
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0: raise RuntimeError('curl 失败(%d): %s' % (r.returncode, (r.stderr or '')[:120].strip()))
    return out
def fetch_manifest():
    # B①：curl 加 no-cache 头 + 时间戳 query，每次【覆盖写】dest/latest-release.json，
    # 绝不复用上一次编译留下的清单文件（缓存旧清单 = 装旧包）。
    out = os.path.join(dest, 'latest-release.json')
    if os.path.exists(out): os.remove(out)
    url = LATEST_JSON + '?_=' + str(int(time.time() * 1000))
    curl(url, out, timeout=60)
    raw = open(out, 'rb').read()
    if len(raw) < 20: raise RuntimeError('清单覆盖写后为空/过短 %d B' % len(raw))
    print('[ztjm-pre] B① curl no-cache + 时间戳覆盖写: %s (%d B)' % (out, len(raw)))
    return raw
def authoritative_tag():
    # 5.4 R249/R250：权威 latest tag 独立于 CDN 清单；API 优先、atom 兜底。
    p = os.path.join(TMP, 'ztjm-auth-api.json')
    try:
        curl(API_LATEST, p, timeout=30, extra=['-H', 'Accept: application/vnd.github+json'])
        t = str(json.load(open(p, encoding='utf-8')).get('tag_name', ''))
        if t.startswith('v'):
            print('[ztjm-pre] 权威 latest: %s / 来源=api' % t)
            return t, 'api', p
    except Exception as e:
        warn('API 权威 latest 不可达（%s），转 releases.atom' % str(e)[:100])
    p = os.path.join(TMP, 'ztjm-auth.atom')
    try:
        curl(ATOM, p, timeout=30)
        t = re.search(r'<title>(v[0-9][^<]*)</title>', open(p, encoding='utf-8', errors='replace').read())
        if t:
            print('[ztjm-pre] 权威 latest: %s / 来源=atom' % t.group(1))
            return t.group(1), 'atom', None
    except Exception as e:
        warn('releases.atom 不可达（%s）' % str(e)[:100])
    return '', '', None
def die(m):
    # R220：任何失败都清掉 DEST 里的 apk，绝不给主件的回退链（find | head -1）留坏包/旧包。
    for f in os.listdir(dest):
        if (f.startswith('ztjm-suite') or f.startswith('ztjm-theme-')) and f.endswith('.apk') \
           or f in ('latest-release.json', 'pkg.sha256'):
            os.remove(os.path.join(dest, f)); print('[ztjm-pre] 失败清理: %s' % f)
    print('::error::[ztjm-pre] ' + m); sys.exit(1)
try:
    os.makedirs(dest, exist_ok=True)
    # ---- ⓪ 权威 latest tag（5.4 R250：API 与 atom 都不可达 → 无法证明最新，拒编）----
    auth_tag, auth_src, auth_api_json = authoritative_tag()
    if not auth_tag:
        die('R250 严格最新：API 与 atom 权威 latest 均不可达，无法证明清单是最新 Release（可能仍是 CDN 缓存的老清单）')
    auth_ver = auth_tag.lstrip('v')
    print('[ztjm-pre] ⓪ R408 本轮权威 tag（动态取，永不锁版本）=%s / 来源=%s' % (auth_tag, auth_src))
    # ---- ① 权威固定清单（主题仓 release.yml 每次发版生成，永远指向最新 Release）----
    info = None; ctag = ''; cname = ''; csha = ''; csize = 0; src = ''
    track = 'suite'; pkg_key = 'ztjm-suite'; latest_url = ''
    try:
        info = json.loads(fetch_manifest())
        ctag = info.get('tag', '')
        grp = (info.get('assets') or {}).get('apk', {}) or {}
        mp = info.get('mode_packages')
        compat_apk = (info.get('compat') or {}).get('apk', {}) or {}
        compat_mode = compat_apk.get('MODE') or {}
        # ---- R405 mode 轨：清单给出三模式包名 → 按本次 matrix.mode 精确选一个 ----
        if isinstance(mp, (list, dict)) and mp and MODE in MODE_SLUG:
            if isinstance(mp, dict): keys = list(mp.keys())
            else: keys = [str(x) if isinstance(x, str) else str(x.get('name', '')) for x in mp]
            slug = MODE_SLUG[MODE]
            cand = [k for k in keys if slug in k and not (slug == 'ap' and 'wds' in k)]
            if len(cand) != 1: die('R405 清单 mode_packages 无法唯一定位 %s（候选=%s）' % (slug, cand))
            pkg_key = cand[0]
            # R407：compat.apk.MODE 的键是【包名】不是固件模式名；值 = 该包的 latest_url。
            #   主题仓 R406 处置明确「固件仓 SDK 仍从 compat.MODE 取精确 URL」，这里逐字核验。
            if isinstance(compat_mode, dict) and compat_mode.get(pkg_key):
                if compat_mode[pkg_key] != str((grp.get(pkg_key) or {}).get('latest_url') or ''):
                    die('R407 compat.apk.MODE[%s]=%s 与 assets.apk[%s].latest_url 不一致（拒绝信任自相矛盾的清单）'
                        % (pkg_key, compat_mode[pkg_key], pkg_key))
                print('[ztjm-pre] R407 compat.apk.MODE[%s] 与 latest_url 一致（主题仓口径：唯一拉包依据）' % pkg_key)
            elif compat_mode:
                die('R407 compat.apk.MODE 缺 %s 键（无法按主题仓口径取精确 URL）' % pkg_key)
            a = grp.get(pkg_key) or {}
            cname = a.get('name', '') or a.get('latest_name', '')
            csha = (a.get('sha256') or '').strip().lower()
            csize = int(a.get('size') or 0)
            latest_url = str(a.get('latest_url') or '')
            tag_url = str(a.get('url') or '')
            rec = (info.get('recommended') or {}).get('apk', {})
            recv = rec.get(pkg_key, '') if isinstance(rec, dict) else ''
            if isinstance(recv, dict): recv = recv.get('name', '')
            if recv and cname and recv != cname: die('R405 recommended.apk[%s]=%s 与 assets.apk[%s].name=%s 不一致' % (pkg_key, recv, pkg_key, cname))
            if latest_url and cname and not latest_url.rstrip('/').endswith(cname):
                die('R405 latest_url=%s 与精确资产名 %s 不一致' % (latest_url, cname))
            track = 'mode'
            print('[ztjm-pre] R405 mode 轨：本次模式=%s → 包名=%s / 精确资产=%s / latest_url=%s'
                  % (MODE, pkg_key, cname, latest_url or '(清单未给)'))
        else:
            # ---- 现行合包轨（R221-C 逐字口径）：主题仓 R405 三模式包发版前不破坏可编译性 ----
            if mp: warn('清单含 mode_packages 但 NWRT_MODE=%r 非三模式之一，走现行权威合包轨' % MODE)
            else: warn('R411 本轮清单无 mode_packages → 走权威合包轨 %s；轨判定只认 schema、不认版本号（R408 每轮拉最新、永不锁版本）' % auth_tag)
            a = grp.get('ztjm-suite') or {}
            cname = a.get('name', '')
            csha = (a.get('sha256') or '').strip().lower()
            csize = int(a.get('size') or 0)
            psha = str(info.get('pkg_sha256') or '').strip().lower()
            if psha and csha and psha != csha:
                die('清单 pkg_sha256=%s 与 assets.apk.ztjm-suite.sha256=%s 不一致（拒绝信任自相矛盾的清单）' % (psha[:12], csha[:12]))
            rec = (info.get('recommended') or {}).get('apk', '')
            if rec and cname and rec != cname: die('清单 recommended.apk=%s 与 assets.apk=%s 不一致' % (rec, cname))
        if not (ctag and cname and cname.endswith('.apk')): die('固定清单缺 tag 或精确 .apk 资产名（schema=%s）' % info.get('schema'))
        # 5.4 R249①：清单 tag 必须等于权威 latest tag（防 CDN 缓存老清单）
        if ctag != auth_tag:
            die('清单 tag=%s 与权威 latest=%s 不一致（来源=%s）→ /releases/latest/download CDN 缓存了老清单，禁止用老包编译' % (ctag, auth_tag, auth_src))
        # R405：mode 轨不按 v<VERSION> 拼固定名 / 不校验资产名版本串（包名由清单精确给出）
        if track == 'suite':
            v = info.get('version', '') or auth_ver
            if v and ('-' + v + '-') not in cname and ('_' + v + '-') not in cname:
                die('清单 version=%s 与资产名 %s 不匹配（拒绝信任说谎的清单）' % (v, cname))
        else:
            if not csha: die('R405 mode 轨缺 assets.apk[%s].sha256（拒绝无校验和的模式包）' % pkg_key)
            # R407：mode 轨同样校验资产名版本串 == 权威版本（防 CDN 老清单 / 清单与资产串档）
            if ('-' + auth_ver + '-') not in cname and ('_' + auth_ver + '-') not in cname:
                die('R407 模式包资产名 %s 不含权威版本 %s（清单与资产串档）' % (cname, auth_ver))
            if tag_url and ('/releases/download/v%s/' % auth_ver) not in tag_url:
                die('R407 清单 url=%s 不是具体 tag v%s 直链（拒绝依赖 latest CDN 缓存）' % (tag_url, auth_ver))
        # 5.4 R336 格式契约硬隔离（6.18 侧只接 apk / apk-tools）
        f = (info.get('formats') or {}).get('apk')
        if isinstance(f, dict):
            ks = str(f.get('kernel_series', '')); pm = str(f.get('package_manager', ''))
            print('[ztjm-pre] R336 formats.apk: kernel_series=%s / package_manager=%s' % (ks, pm))
            if ks and '6.18' not in ks: die('formats.apk.kernel_series=%s 不是 6.18（拉到 5.4 口径的发布）' % ks)
            if pm and pm != 'apk': die('formats.apk.package_manager=%s != apk' % pm)
        src = 'latest-release.json+api-assets'
        print('[ztjm-pre] ① 权威清单: tag=%s schema=%s track=%s asset=%s sha=%s size=%d'
              % (ctag, info.get('schema'), track, cname, csha[:12] or '(无)', csize))
    except SystemExit: raise
    except Exception as e:
        # 主题仓 #55 建议：权威清单（tag+包名+包体 sha256）一直在发，curl 修好后必然可达；
        # 不可达就是真网络问题，重跑即可 —— 绝不绕过带 sha256 的权威清单、不放行降级。
        die('权威清单 latest-release.json 不可达（%s）→ curl 命令已修好（--max-time 后为固定数值）；'
            '按主题仓 R373 契约，权威清单是唯一真值来源，拒绝任何降级/多源替代。'
            '请核 runner 出口到 github.com/releases/latest/download/ 的可达性后重编' % str(e)[:120])
    # ---- ② API /releases/latest：拿该 tag 的资产表（与权威 tag 交叉校验）----
    try:
        r = json.load(api(API_LATEST, timeout=30))
    except Exception:
        if auth_api_json and os.path.isfile(auth_api_json): r = json.load(open(auth_api_json, encoding='utf-8'))
        else: r = None
    if not isinstance(r, dict) or not r.get('assets'):
        die('API /releases/latest 资产表不可达，无法核对权威清单的精确资产（拒编；重跑即可）')
    atag = r.get('tag_name', '') or auth_tag
    if atag != auth_tag: die('API tag_name=%s 与权威 latest=%s 不一致' % (atag, auth_tag))
    assets = {x['name']: x for x in r.get('assets', [])}
    # 权威清单必存在（上面不可达已 die），只按清单给出的精确资产名核对 API 资产表
    name = cname
    if name not in assets: die('精确资产 %s 不在权威 tag=%s 的 assets 里' % (name, auth_tag))
    src = 'latest-release.json+api-assets'
    print('[ztjm-pre] ② 精确资产归属核对通过：权威=%s(%s) / 资产=%s' % (auth_tag, auth_src, name))
    # 5.4 R249②：资产名版本串必须含权威版本号（防清单/资产串档）
    if track == 'suite' and ('-' + auth_ver + '-') not in name and ('_' + auth_ver + '-') not in name:
        die('资产名 %s 不含权威版本 %s（清单与资产串档，禁止编固件）' % (name, auth_ver))
    a = assets[name]
    asize = int(a.get('size') or 0)
    if csize and asize and csize != asize: die('清单 size=%d 与 API size=%d 不一致' % (csize, asize))
    # ---- ③ 清 DEST 里残留的其它 apk，杜绝混存 ----
    for f in os.listdir(dest):
        if (f.startswith('ztjm-suite') or f.startswith('ztjm-theme-')) and f.endswith('.apk') and f != name:
            os.remove(os.path.join(dest, f)); print('[ztjm-pre] 清残留旧包: %s' % f)
    # ---- ④ 下载精确资产：优先 API 返回的 browser_download_url（5.4 R249，不经 latest CDN 缓存）----
    # 不是改拉包地址：直链取自 API /releases/latest 的 assets[].browser_download_url，
    # asset id 通道仍兜底；包体真值由清单 sha256 + 同名 .sha256 资产三方锁定。
    p = os.path.join(dest, name)
    bdl = str(a.get('browser_download_url') or '')
    if track == 'mode' and tag_url and tag_url.startswith('https://') and tag_url.endswith(name):
        dl = tag_url   # R407：优先清单给的具体 tag 直链（不经 latest CDN 缓存）
    elif track == 'mode' and latest_url and latest_url.startswith('https://') and latest_url.endswith(name):
        dl = latest_url  # R407：具体 tag 直链缺失时，compat.MODE 的 latest_url 兜底
    else:
        dl = bdl if ('/releases/download/%s/' % auth_tag) in bdl else '%s/releases/download/%s/%s' % (BASE, auth_tag, name)
    try:
        curl(dl, p, timeout=300)
        print('[ztjm-pre] ④ 用 API 给的具体 tag 资产直链（不经 latest 缓存）: %s' % dl)
    except Exception as e:
        warn('具体 tag 直链下载失败（%s），转 API asset id 通道' % str(e)[:100])
        if not a.get('id'): die('具体 tag 直链与 API asset id 通道都不可用')
        oct_ = {'Accept': 'application/octet-stream'}
        with api('https://api.github.com/repos/%s/releases/assets/%s' % (repo, a['id']), oct_, timeout=300) as f, open(p, 'wb') as o:
            o.write(f.read())
    sz = os.path.getsize(p)
    if sz < 4096 or (asize and int(asize) != sz): die('下载大小不符 %d（API %d）' % (sz, asize))
    sha = hashlib.sha256(open(p, 'rb').read()).hexdigest()
    if csha and csha != sha: die('文件 sha256=%s 与清单 sha256=%s 不符（拒绝装旧/串包）' % (sha[:12], csha[:12]))
    # ---- ⑤ 同名 .sha256 资产三方比对（无清单时是唯一包体真值来源，必须有）----
    sh = assets.get(name + '.sha256')
    want = ''
    if sh:
        sp = os.path.join(TMP, 'ztjm-want.sha256')
        su = str(sh.get('browser_download_url') or '') or '%s/releases/download/%s/%s.sha256' % (BASE, auth_tag, name)
        try: curl(su, sp, timeout=60)
        except Exception:
            if not sh.get('id'): die('.sha256 资产直链与 asset id 通道都不可用')
            sp = None; want = api('https://api.github.com/repos/%s/releases/assets/%s' % (repo, sh['id']),
                                  {'Accept': 'application/octet-stream'}, timeout=60).read().decode().split()[0].strip().lower()
        if sp: want = open(sp, encoding='utf-8', errors='replace').read().split()[0].strip().lower()
        if want != sha: die('文件 sha256 与 %s.sha256 资产不符' % name)
    elif not csha:
        die('清单与 .sha256 资产都缺 sha256，无法证明包体真值（拒绝静默降级装老包）')
    else:
        warn('清单给了 sha256 但无同名 .sha256 资产，本轮以清单 sha 为准')
    print('[ztjm-pre] ✅ %s / %s / %d B / sha256=%s / 轨=%s / 模式=%s / 包名=%s / 来源=%s / 权威=%s(%s)'
          % (auth_tag, name, sz, sha[:12], track, MODE or 'unset', pkg_key, src, auth_tag, auth_src))
    open(os.path.join(dest, 'release-stamp.txt'), 'w').write('\n'.join([
        'ZTJM_REPO=' + repo, 'ZTJM_TAG=' + auth_tag, 'ZTJM_PKG_TAG=' + auth_tag,
        'ZTJM_PKG_NAME=' + name, 'ZTJM_PKG_SHA256=' + sha,
        'ZTJM_FMT=apk', 'ZTJM_SINGLE_PACKAGE=1', 'ZTJM_SOURCE=' + src,
        'ZTJM_AUTH_TAG=' + auth_tag, 'ZTJM_AUTH_SOURCE=' + auth_src,
        'ZTJM_MODE=' + MODE, 'ZTJM_PACKAGE_TRACK=' + track,
        'ZTJM_MODE_PACKAGE=' + pkg_key, 'ZTJM_LATEST_URL=' + latest_url,
        'ZTJM_MODE_TAG_URL=' + (tag_url if track == 'mode' else ''),
        'ZTJM_PKG=%s|%s|%s' % (pkg_key, name, sha)]) + '\n')
except SystemExit: raise
except Exception as e:
    warn('API 资产预下载失败：%s' % str(e)[:160])
    sys.exit(1)
