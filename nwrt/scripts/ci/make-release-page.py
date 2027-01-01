#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""R446 · 固件下载页生成器（日志显示收敛版）

3 机型 × 3 模式 = 9 套 / 18 份固件；产出（全部进 --release-dir）：
  固件下载页.html / default.html  卡片页，每份一个 ⬇ 下载 直链
  release-body.md                Release 介绍页正文
  step-summary.md                Actions 汇总页
  sha256sums-all.txt             逐字节校验和
  download-summary.json          机器可读汇总（含 changelog 两条）

🔴 R446 日志口径：四处页面只读仓根 `更新日志.md` 的【最近两条】
   （本次 / 上次，每条只写「更新」「修复」），不再堆 R4xx 长篇口径与折叠历史块；
   完整历史、逐项真值、实机诊断单独在 `更新日志-完整.md`，每次更新追加、随包更新。
铁律：只给【真实存在】的固件出直链；缺的如实标「本次未产出，不提供假链接」。
"""
import argparse, pathlib, html, hashlib, json, datetime, re, sys
from urllib.parse import quote

ROOT = pathlib.Path(__file__).resolve().parents[3]      # nwrt/scripts/ci/ → 仓根
CHANGELOG = ROOT / '更新日志.md'
FULLLOG = ROOT / '更新日志-完整.md'

DEVICES = {
    'vs010':       ('中国联通 VS010',        'ipq5018 / 256M · MP02.1 板 · 机型专属 BDF'),
    'rax3000q':    ('中国移动 RAX3000Q / QY', 'ipq5018 / 256M · MP02.1 板 · 机型专属 BDF'),
    'mr3000d-ci':  ('中国移动 MR3000D-CI',   'ipq5018 / 256M · MP03.3-M1 板 · 上游自带 BDF（无实机验证）'),
}
ORDER = ['vs010', 'rax3000q', 'mr3000d-ci']
MODES = [
    ('ap',          'AP 模式',        'ap',      '172.10.10.241/22', 'ap.htm',
     'AP 双频全开 / AP_WIFI / 无 WDS / 输 IP 直接 AP 界面'),
    ('wds-master',  'WDS 主模式',     'master',  '172.10.10.241/22', 'wds.htm',
     '仅 5G / WDS-Z / ap+wds 1 / 输 IP 直接 WDS 主界面'),
    ('wds-client',  'WDS 客户端模式', 'client',  '172.10.10.242/22', 'wds.htm',
     '仅 5G / 连 WDS-Z / sta+wds 1 / 输 IP 直接 WDS 客户端界面'),
]
MODE_ORDER = [m[0] for m in MODES]
MODE_BY = {m[0]: m for m in MODES}
KINDS = [
    ('factory',    'UBOOT 首次刷机（UBI 卷 .ubi）', 't-factory', 'green',
     'U-Boot 救援页写进不用的系统槽；UBI 卷镜像，别改扩展名、别整片写 mtd；首次刷别勾「保留配置」'),
    ('sysupgrade', 'SYS 系统内升级（.bin）',      't-sys',     '',
     '已进系统后 LuCI / sysupgrade 升级用，可保留配置；别拿它去原厂 Web 或 U-Boot 救援页刷'),
]
REPO_URL_TPL = 'https://github.com/{repo}/releases/download/{tag}/'
TREE_URL_TPL = 'https://github.com/{repo}/tree/h3c-magic/'
DOC_URL_TPL = 'https://github.com/{repo}/blob/h3c-magic/'

CRITICAL = """<div class="critical"><span class="big">🔴 刷机前必读：64 位 U-Boot / 1.8V TTL / UBI 卷语义</span>
<b>本固件是 64 位（aarch64），必须先刷 64 位 U-Boot</b>：到本仓库
<code>最新UBOOT-RAX3000Q-VS010X64/</code> 目录取对应机型的 U-Boot 先刷入；
32 位原厂 U-Boot 引导不了 64 位内核（卡 <code>Starting kernel ...</code> / 亮红灯）。<br>
🔴 <b>MR3000D-CI 是 config@mp03.3-m1</b>，与 VS010 / RAX3000Q 的 mp02.1 U-Boot 不能混用；该机上游标注「无实机测试」。<br>
🔴 <b>factory.ubi 是 UBI 卷镜像</b>（头 4 字节 <code>UBI#</code>）：U-Boot 救援页写进<b>不用的那个系统槽</b>，
别改扩展名、别整片写 mtd、首次刷别勾「保留配置」；另一个槽留退路。<br>
VS010 串口 <b>1.8V 电平</b>、<code>ttyMSM0 115200n8</code>；3.3V USB-TTL 必须加电平转换、禁止直连 TX/RX。<br>
<a href="__UBOOT_URL__">→ 打开仓库里的 64 位 U-Boot 目录</a></div>"""

CSS = """
:root{--bg:#0e1116;--card:#171c24;--card2:#1d2430;--line:#2b3646;--txt:#e6edf5;--dim:#93a4b8;--blue:#3d9bff;--green:#3ecf8e;--amber:#ffc35a}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--txt);font:15px/1.65 -apple-system,BlinkMacSystemFont,"Segoe UI","WenQuanYi Micro Hei","Microsoft YaHei",sans-serif}
.wrap{max-width:1080px;margin:0 auto;padding:28px 20px 60px}h1{font-size:26px;margin:0 0 6px}h2{font-size:19px;margin:34px 0 12px;border-left:3px solid var(--blue);padding-left:10px}
.sub{color:var(--dim);font-size:13px;margin-bottom:22px}.kv{display:flex;flex-wrap:wrap;gap:8px;margin:10px 0 20px}
.kv span{background:var(--card2);border:1px solid var(--line);border-radius:6px;padding:4px 10px;font-size:12.5px;color:var(--dim)}.kv b{color:var(--txt);font-weight:600}
.notice{background:#14243a;border:1px solid #26507d;border-radius:10px;padding:14px 18px;margin:16px 0}.notice b{color:var(--blue)}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(320px,1fr));gap:16px}
.card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:18px}.card h3{margin:0 0 4px;font-size:18px}.card .desc{color:var(--dim);font-size:12.5px;margin-bottom:14px}
.row{border-top:1px solid var(--line);padding:13px 0 3px}.row:first-of-type{border-top:0}
.tag{display:inline-block;font-size:11px;border-radius:4px;padding:2px 7px;margin-right:6px;vertical-align:middle}
.t-factory{background:#243d63;color:#9ec5ff}.t-sys{background:#1c4436;color:#8ee7bd}
a.btn{display:inline-block;background:var(--blue);color:#06101d;text-decoration:none;font-weight:700;border-radius:7px;padding:8px 14px;margin:8px 0 6px;font-size:13.5px}
a.btn.green{background:var(--green)}a.btn:hover{filter:brightness(1.12)}
.fn{font-family:ui-monospace,SFMono-Regular,Consolas,monospace;font-size:11.5px;color:var(--dim);word-break:break-all}
.sha{font-family:ui-monospace,Consolas,monospace;font-size:10.5px;color:#7f93aa;word-break:break-all;margin:2px 0 0}
.miss{color:var(--amber);font-size:13px;padding:10px 0}
table{width:100%;border-collapse:collapse;font-size:13.5px}th,td{border:1px solid var(--line);padding:9px 11px;text-align:left;vertical-align:top}
th{background:var(--card2);color:var(--dim);font-weight:600}td code{color:#9ec5ff}
.critical{background:#3a0d10;border:2px solid #ff4d4f;border-left:10px solid #ff4d4f;border-radius:10px;padding:16px 20px;margin:0 0 20px;color:#ffe3e3;font-size:14px;line-height:1.85}
.critical .big{display:block;font-size:20px;font-weight:900;color:#fff;margin-bottom:8px}.critical b{color:#fff}
.critical code{background:#5a171b;color:#ffd7d7;padding:1px 5px;border-radius:4px}.critical a{color:#ffb3b3;font-weight:700}
.foot{color:var(--dim);font-size:12px;margin-top:34px;border-top:1px solid var(--line);padding-top:16px}
.chg{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:14px 18px;margin:10px 0}
.chg h3{margin:0 0 6px;font-size:15px;color:var(--blue)}.chg ul{margin:6px 0 0 18px;padding:0}.chg li{margin:4px 0}
@media(max-width:600px){.critical{font-size:13.5px;padding:13px 14px}.critical .big{font-size:17px}}
"""

DISCLAIMER = '本文件都来源于网络，编译固件为了自用和娱乐，没有用于商业行为，没有侵权的意思表示。'


def human(n):
    return '%.1f MB' % (n / 1048576.0) if n >= 1048576 else '%.1f KB' % (n / 1024.0)


def sha(b):
    return hashlib.sha256(b).hexdigest()


# 🔴 R406 六段式命名：<机型>-<6.18>-<AP|W-Z|W-K>-<版本号>-<YYYYMMDDHHmm>-<UBOOT|SYS>.<ext>
MSLUG = {'ap': 'AP', 'wds-master': 'W-Z', 'wds-client': 'W-K'}
SLUGMODE = {v: k for k, v in MSLUG.items()}
R406 = re.compile(r'^(?P<dev>vs010|rax3000q|mr3000d-ci)-(?P<series>5\.4|6\.18)-(?P<slug>AP|W-Z|W-K)-'
                  r'(?P<ver>[0-9][0-9.]+)-(?P<stamp>\d{12})-(?P<use>UBOOT|SYS)(?:-\d+)?\.(?P<ext>ubi|bin)$')
def parse(p, tag=None):
    m = R406.match(p.name)
    if not m: return None, None, None
    d, slug, use, ext = m.group('dev'), m.group('slug'), m.group('use'), m.group('ext')
    if d not in ORDER or slug not in SLUGMODE: return None, None, None
    if use == 'UBOOT' and ext == 'ubi': kind = 'factory'
    elif use == 'SYS' and ext == 'bin': kind = 'sysupgrade'
    else: return None, None, None
    return d, SLUGMODE[slug], kind


def load_changes():
    """🔴 R446：显示层唯一日志真值源。只取 `更新日志.md` 里最近两条（本次 / 上次）。
    每次更新：把「上次」改成上一版、写新「本次」，详细记录追加进 `更新日志-完整.md`。"""
    if not CHANGELOG.is_file() or not FULLLOG.is_file():
        print('::error::R446 缺 更新日志.md 或 更新日志-完整.md（每次更新必须同步两者）'); sys.exit(1)
    out = []
    cur = None
    for line in CHANGELOG.read_text(encoding='utf-8').splitlines():
        if line.startswith('## 本次更新') or line.startswith('## 上次更新'):
            cur = {'label': '本次' if line.startswith('## 本次') else '上次',
                   'title': line.lstrip('# ').strip(), 'items': []}
            out.append(cur)
        elif cur is not None and line.startswith('- '):
            cur['items'].append(line[2:].strip())
        if len(out) > 2: break
    if len(out) != 2 or any(len(c['items']) < 2 for c in out):
        print('::error::R446 更新日志.md 必须恰好两条（本次/上次），每条至少「更新」「修复」两行'); sys.exit(1)
    return out[:2]


def changes_html(entries, full_url):
    h = ['<h2>📌 最近两次更新（本次 / 上次）</h2>',
         '<div class="sub">只显示更新了什么、修复了什么；完整历史与逐项口径见 '
         '<a style="color:var(--blue)" href="%s">更新日志-完整.md</a>。</div>' % html.escape(full_url)]
    for c in entries:
        h.append('<div class="chg"><h3>%s · %s</h3><ul>%s</ul></div>'
                 % (html.escape(c['label']), html.escape(c['title']),
                    ''.join('<li>%s</li>' % html.escape(x) for x in c['items'])))
    return '\n'.join(h)


def changes_md(entries, full_url):
    m = ['### 📌 最近两次更新（本次 / 上次）', '']
    for c in entries:
        m.append('**%s · %s**' % (c['label'], c['title']))
        for x in c['items']: m.append('- %s' % x)
        m.append('')
    m.append('完整历史与逐项口径见 [更新日志-完整.md](%s)。' % full_url)
    m.append('')
    return '\n'.join(m)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out-dir', required=True)
    ap.add_argument('--release-dir', required=True)
    ap.add_argument('--repo', required=True)
    ap.add_argument('--run-id', required=True)
    ap.add_argument('--tag', required=True)
    ap.add_argument('--build-time', default='')
    ap.add_argument('--ztjm-version', default='')
    a = ap.parse_args()

    out = pathlib.Path(a.out_dir); rel = pathlib.Path(a.release_dir)
    rel.mkdir(parents=True, exist_ok=True)
    base = REPO_URL_TPL.format(repo=a.repo, tag=a.tag)
    now = datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S')
    tree = TREE_URL_TPL.format(repo=a.repo)
    docs = DOC_URL_TPL.format(repo=a.repo)
    full_url = docs + quote('更新日志-完整.md')
    entries = load_changes()

    fw = []
    if out.is_dir():
        for p in sorted(out.rglob('*')):
            if not p.is_file(): continue
            d, m, k = parse(p)
            if not d or not m or not k: continue
            b = p.read_bytes()
            fw.append({'dev': d, 'mode': m, 'kind': k, 'name': p.name, 'size': len(b),
                       'sha256': sha(b), 'url': base + quote(p.name)})
    devs = [d for d in ORDER if any(f['dev'] == d for f in fw)]
    modes = [m for m in MODE_ORDER if any(f['mode'] == m for f in fw)]
    sets = [(d, m) for d in ORDER for m in MODE_ORDER if any(f['dev'] == d and f['mode'] == m for f in fw)]
    fw_count = len(fw)

    # ① 逐字节校验和
    (rel / 'sha256sums-all.txt').write_text(
        '\n'.join('%s  %s' % (f['sha256'], f['name']) for f in fw) + '\n', encoding='utf-8')
    crit = CRITICAL.replace('__UBOOT_URL__', html.escape(tree + quote('最新UBOOT-RAX3000Q-VS010X64')))

    # ② HTML 卡片页（唯一入口，⬇ 下载按钮 = releases/download 直链）
    H = ['<!DOCTYPE html><html lang="zh-CN"><head><meta charset="utf-8">',
         '<meta name="viewport" content="width=device-width,initial-scale=1">',
         '<title>VS010-6.18 · 固件下载页 · %s</title>' % html.escape(a.tag),
         '<style>%s</style></head><body><div class="wrap">' % CSS,
         '<h1>VS010-6.18 · 固件下载页</h1>',
         '<div class="sub">3 机型 × 3 模式 = 9 套 / 18 份 · 仓库 <code>%s</code> · Run <code>%s</code> · %s</div>'
         % (html.escape(a.repo), html.escape(a.run_id), html.escape(a.build_time)), crit,
         '<div class="kv"><span>系统 <b>OpenWrt 25.12</b></span><span>内核 <b>6.18.64</b></span>'
         '<span>NSS <b>12.2 + LOW</b></span><span>固件直链 <b>%d 个</b></span>'
         '<span>Release <b>%s</b></span><span>主题包 <b>%s</b></span></div>'
         % (fw_count, html.escape(a.tag), html.escape(a.ztjm_version or '以固件内 /etc/ztjm-release 为准')),
         '<h2>⬇ 按机型 × 模式下载（刷哪个包就是哪个模式）</h2>', '<div class="grid">']
    if not fw:
        H.append('<div class="card"><div class="miss">⚠ 没有发现任何固件产物（如实提示，不提供假链接）</div></div>')
    for d in ORDER:
        title, desc = DEVICES[d]
        for mkey in MODE_ORDER:
            _, mlabel, role, mip, mpage, mdesc = MODE_BY[mkey]
            badge = '' if (d, mkey) in sets else '<div class="miss">⚠ 本次 Run 未产出该套</div>'
            H.append('<div class="card"><h3>%s · %s</h3><div class="desc">%s | %s | %s | %s</div>%s'
                     % (html.escape(title), html.escape(mlabel), html.escape(desc),
                        html.escape('管理 ' + mip), html.escape(mpage), html.escape(mdesc), badge))
            for kind, label, tcls, btncls, hint in KINDS:
                one = [f for f in fw if f['dev'] == d and f['mode'] == mkey and f['kind'] == kind]
                if not one:
                    H.append('<div class="row"><span class="tag %s">%s</span>'
                             '<div class="miss">⚠ 本次未产出该格式，不提供假链接</div></div>'
                             % (tcls, html.escape(label)))
                    continue
                f = one[0]
                H.append('<div class="row"><span class="tag %s">%s</span>'
                         '<div class="fn">%s</div>'
                         '<div class="sub" style="margin:3px 0 0">%s · SHA256 <span class="sha">%s</span></div>'
                         '<div style="color:var(--dim);font-size:12px;margin-top:4px">%s</div>'
                         '<a class="btn %s" href="%s">⬇ 下载 %s</a></div>'
                         % (tcls, html.escape(label), html.escape(f['name']), human(f['size']),
                            f['sha256'], html.escape(hint), btncls,
                            html.escape(f['url']), html.escape(label)))
            H.append('</div>')
    H += ['</div>', changes_html(entries, full_url),
          '<h2>校验与说明</h2>',
          '<div class="notice">每份固件的<b>完整 SHA256</b> 见 <a style="color:var(--blue)" href="%s">sha256sums-all.txt</a>；'
          '下载后 <code>sha256sum -c sha256sums-all.txt</code> 核对。本页按钮只指向本 Release 里真实存在的资产，'
          '缺产物如实标「本次未产出」。本机不发 DHCP，电脑手动设 <code>172.10.10.x/22</code>。</div>'
          % html.escape(base + quote('sha256sums-all.txt')),
          '<div class="notice"><b>命名</b>：<code>&lt;机型&gt;-6.18-&lt;AP|W-Z|W-K&gt;-6.18.64-&lt;YYYYMMDDHHmm&gt;-&lt;UBOOT.ubi|SYS.bin&gt;</code>；'
          'UBOOT=U-Boot 救援页首次刷，SYS=系统内升级。逐项真值与历史口径见 '
          '<a style="color:var(--blue)" href="%s">更新日志-完整.md</a>。</div>' % html.escape(full_url),
          '<div class="foot">本页由 <code>nwrt/scripts/ci/make-release-page.py</code> 生成；日志只读 <code>更新日志.md</code> 最近两条。%s</div>'
          % html.escape(DISCLAIMER),
          '</div></body></html>']
    HTML = '\n'.join(H) + '\n'
    (rel / '固件下载页.html').write_text(HTML, encoding='utf-8')
    (rel / 'default.html').write_text(HTML, encoding='utf-8')

    # ③ Release 介绍页正文
    M = ['## VS010-6.18 · 3 机型 × 3 模式 · 本次产出 %d 份固件' % fw_count, '',
         'OpenWrt 25.12 / Linux 6.18.64 / NSS 12.2 + LOW；刷哪个包就是哪个模式，配置由本仓编译期固化。', '',
         '> 🔴 刷前：先刷本仓 `最新UBOOT-RAX3000Q-VS010X64/` 的 64 位 U-Boot；'
         '`-UBOOT.ubi` 是 UBI 卷镜像，写进不用的系统槽、首次别勾保留配置；VS010 串口 1.8V。', '',
         '### ⬇ 按机型 × 模式下载', '',
         '| 机型 | 模式包 | 管理 IP / 界面 | UBOOT 刷机包 | SYS 升级包 | 大小 | SHA256 |',
         '|---|---|---|---|---|---|---|']
    for d, mkey in ((d, m) for d in (devs or ORDER) for m in (modes or MODE_ORDER)):
        ub = [f for f in fw if f['dev'] == d and f['mode'] == mkey and f['kind'] == 'factory']
        sy = [f for f in fw if f['dev'] == d and f['mode'] == mkey and f['kind'] == 'sysupgrade']
        mm = MODE_BY[mkey]
        M.append('| %s | `%s` %s | %s / %s | %s | %s | %s | %s |' % (
            DEVICES[d][0], mkey, mm[1], mm[3], mm[4],
            '[⬇ 下载](%s)' % ub[0]['url'] if ub else '⚠ 本次未产出',
            '[⬇ 下载](%s)' % sy[0]['url'] if sy else '⚠ 本次未产出',
            human(ub[0]['size']) if ub else '—',
            '`%s…`' % ub[0]['sha256'][:16] if ub else '—'))
    M += ['', '每份文件名、大小、完整 SHA256 见 [`default.html`](%s) 与 [`sha256sums-all.txt`](%s)。'
          % (base + quote('default.html'), base + quote('sha256sums-all.txt')), '',
          changes_md(entries, full_url),
          '> 主题包版本戳见固件内 `/etc/ztjm-release`；本机不发 DHCP，电脑手动设 `172.10.10.x/22`。', '',
          '> %s' % DISCLAIMER]
    (rel / 'release-body.md').write_text('\n'.join(M) + '\n', encoding='utf-8')

    # ④ Actions 汇总页
    S = ['## ✅ 固件下载页已生成（%d 机型 × %d 模式 = %d 套 / %d 个直链）'
         % (len(devs), len(modes), len(sets), fw_count), '',
         '- Release tag：`%s` · [下载页](%s) · [全量校验和](%s)'
         % (a.tag, base + quote('default.html'), base + quote('sha256sums-all.txt')), '',
         changes_md(entries, full_url),
         '| 机型 | 模式包 | 管理 IP | UBOOT 首次刷 | SYS 系统内升级 |', '|---|---|---|---|---|']
    for d, mkey in ((d, m) for d in (devs or ORDER) for m in (modes or MODE_ORDER)):
        def cell(k):
            fs = [f for f in fw if f['dev'] == d and f['mode'] == mkey and f['kind'] == k]
            return '[⬇ 下载](%s)' % fs[0]['url'] if fs else '⚠ 未产出'
        S.append('| %s | `%s` | %s | %s | %s |'
                 % (DEVICES[d][0], mkey, MODE_BY[mkey][3], cell('factory'), cell('sysupgrade')))
    S += ['', '🔴 刷前必看：64 位 U-Boot 必须先刷；`-UBOOT.ubi` 写进不用的系统槽、别勾保留配置；VS010 串口 1.8V。', '']
    (rel / 'step-summary.md').write_text('\n'.join(S) + '\n', encoding='utf-8')

    # ⑤ 机器可读汇总
    (rel / 'download-summary.json').write_text(json.dumps({
        'repo': a.repo, 'run_id': a.run_id, 'tag': a.tag,
        'sys_version': 'OpenWrt 25.12', 'kernel_version': 'Linux 6.18.64', 'nss': '12.2-156 + LOW',
        'generated_at': now, 'build_time': a.build_time,
        'ztjm_version': a.ztjm_version, 'devices': devs, 'modes': modes,
        'device_count': len(devs), 'mode_count': len(modes), 'set_count': len(sets),
        'firmware_count': fw_count,
        'changelog': entries, 'changelog_full': full_url,
        'name_scheme': '<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-<UBOOT|SYS>.<ubi|bin>',
        'firmware': [{'device': f['dev'], 'mode': f['mode'], 'kind': f['kind'], 'name': f['name'],
                      'size': f['size'], 'sha256': f['sha256'], 'url': f['url']} for f in fw],
    }, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print('[page] ✅ %d 机型 × %d 模式 = %d 套 / %d 直链 / 5 份页面产物 / 日志 2 条 → %s'
          % (len(devs), len(modes), len(sets), fw_count, rel))
    print('[page] 直链样例: %s' % (fw[0]['url'] if fw else '(无产物, 不造假链接)'))


if __name__ == '__main__':
    main()
