#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""R218 · 固件下载页生成器（对齐 5.4 仓 tools/make-download-page.py 的「介绍页可点直链」体验）

本仓形态：3 机型 × 1 套 = 每机型 2 份（factory.ubi 首次刷 / sysupgrade.bin 系统内升级）= 6 份固件。
产出（全部进 --release-dir）：
  固件下载页.html       卡片页：每机型一张卡，每行一个 ⬇ 下载 按钮（releases/download 直链）
  release-body.md       GitHub Release 介绍页正文：表格里 [⬇ 下载](直链) 可点 + 完整刷机/配置口径
  step-summary.md       Actions 汇总页：表格里 [⬇ 下载](直链) 可点
  sha256sums-all.txt    6 份固件逐字节校验和
  download-summary.json 机器可读汇总

铁律：只给【真实存在】的固件出直链；缺的如实标「本次未产出，不提供假链接」。
      固件仓只出精简固件，配置 100% 由主题仓 ztjm-suite 单包决定；页面写清这一点。
"""
import argparse, pathlib, html, hashlib, json, datetime
from urllib.parse import quote

DEVICES = {
    'vs010':       ('中国联通 VS010',        'ipq5018 / 256M · MP02.1 板 · 机型专属 BDF'),
    'rax3000q':    ('中国移动 RAX3000Q / QY', 'ipq5018 / 256M · MP02.1 板 · 机型专属 BDF'),
    'mr3000d-ci':  ('中国移动 MR3000D-CI',   'ipq5018 / 256M · MP03.3-M1 板 · 上游自带 BDF（无实机验证）'),
}
ORDER = ['vs010', 'rax3000q', 'mr3000d-ci']
KINDS = [
    ('factory',    'UBOOT 首次刷机（UBI 卷）', 't-factory', 'green',
     'U-Boot 救援页 → 固件更新 → 写进不用的系统槽；UBI 卷镜像，不是 raw .bin，别改扩展名、别整片写 mtd；首次刷别勾「保留配置」'),
    ('sysupgrade', 'SYS 系统内升级',          't-sys',     '',
     '已进系统后 LuCI / sysupgrade 升级用，可保留配置；别拿它去原厂 Web 或 U-Boot 救援页刷'),
]
REPO_URL_TPL = 'https://github.com/{repo}/releases/download/{tag}/'
TREE_URL_TPL = 'https://github.com/{repo}/tree/h3c-magic/'
DOC_URL_TPL = 'https://github.com/{repo}/blob/h3c-magic/nwrt/docs/'

CRITICAL = '''<div class="critical"><span class="big">🔴 刷机前必读：64 位 U-Boot / 1.8V TTL / UBI 卷语义</span>
<b>本固件是 64 位（aarch64 / ARM64），必须先刷 64 位 U-Boot</b>：到本仓库
<code>最新UBOOT-RAX3000Q-VS010X64/</code> 目录取对应机型的 <code>IPQ50XX-Uboot</code> 先刷入；
刷法见目录内 <code>刷UBOOT教程.doc</code> 与 <code>中国移动 RAX3000Q - IPQ50XX-Uboot.pdf</code>。
<b>32 位原厂 U-Boot 引导不了 64 位内核</b>（卡 <code>Starting kernel ...</code> / 亮红灯 / 反复回 U-Boot），不是固件坏了。<br>
🔴 <b>MR3000D-CI 是 config@mp03.3-m1</b>，与 VS010 / RAX3000Q 的 mp02.1 U-Boot <b>不能混用</b>；该机暂无专用 BDF 实体文件、上游标注「无实机测试」，射频能否起来未验证。<br>
🔴 <b>factory.ubi 是上游 Device/UbiFit 的 UBI 卷镜像</b>（头 4 字节 <code>UBI#</code>）：U-Boot 救援页写进<b>不用的那个系统槽</b>，
别改扩展名、别按 raw .bin 整片写 mtd、首次刷别勾「保留配置」；另一个槽留退路。<br>
VS010 串口 <b>1.8V 电平</b>、<code>ttyMSM0 115200n8</code>；3.3V USB-TTL 必须加电平转换、<b>禁止直连 TX/RX</b>。<br>
<a href="__UBOOT_URL__">→ 打开仓库里的 64 位 U-Boot 目录</a> ·
<a href="__DOC_URL__">→ 64 位 U-Boot 必读（完整说明）</a></div>'''

CSS = '''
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
ul{margin:8px 0 0 18px;padding:0}li{margin:5px 0}
@media(max-width:600px){.critical{font-size:13.5px;padding:13px 14px}.critical .big{font-size:17px}}
'''

MODE_TABLE = '''| 模式 | 管理 IP | 5G SSID / 密码 / 加密 / 形态 | 2.4G | 主机名 | 本机 DHCP 服务端 | STP |
|---|---|---|---|---|---|---|
| WDS 主 `master` | `172.10.10.241/22` | `WDS-Z` / `WDS123456` / `psk2+ccmp` / `ap`+`wds 1` 4addr (HE160) | 整段关 | `WDS-Z` | 关 | 开（R370 双路径防环） |
| WDS 客 `client` | `172.10.10.242/22` | 连 `WDS-Z` / `WDS123456` / `psk2+ccmp` / `sta`+`wds 1`（可锁 bssid/信道） | 整段关 | `WDS-K` | 关 | 开（R370） |
| AP `ap`（默认） | `172.10.10.241/22` | `AP_WIFI` / `12345678` / `psk2+ccmp` / 纯 `ap` (HE160) | `AP_WIFI` / `12345678`，HE40 | `AP` | 关 | **关**（R370 角色自适应，AP 单上行） |
'''

MODE_TABLE_HTML = '''<h2>🔴 选模式后哪些配置会变</h2>
<p class="sub">模式由主题包系统后台切换，<b>不是两套固件</b>；三模式 DHCP 服务端恒定关闭。
R384 现行：<b>输 IP 默认就是 AP 模式及界面</b>（按 <code>/etc/ztjm/role</code> 真值分流），去系统后台自行切 AP / WDS 主 / WDS 客，主客切换 IP 随之切换；首刷即 <code>role=ap</code> + <code>apply ap force=1</code> 一次落齐双频无线，不停在上游 <code>OpenWrt</code> 默认。
逐项真值见仓库 <code>VS010-6.18-配置清单-R179.md</code> §3.23。</p>
<table><tr><th>模式</th><th>管理 IP</th><th>5G SSID / 密码 / 形态</th><th>2.4G</th><th>主机名</th><th>本机 DHCP 服务端</th><th>STP</th></tr>
<tr><td>WDS 主</td><td><code>172.10.10.241/22</code></td><td><code>WDS-Z</code> / <code>WDS123456</code> / AP+WDS 4addr (HE160)</td><td>整段关</td><td><code>WDS-Z</code></td><td>关</td><td>开（R370）</td></tr>
<tr><td>WDS 客</td><td><code>172.10.10.242/22</code></td><td>连 <code>WDS-Z</code> / <code>WDS123456</code> / STA+WDS</td><td>整段关</td><td><code>WDS-K</code></td><td>关</td><td>开（R370）</td></tr>
<tr><td>AP（默认）</td><td><code>172.10.10.241/22</code></td><td><code>AP_WIFI</code> / <code>12345678</code> / 纯 AP (HE160)</td><td><code>AP_WIFI</code> / HE40</td><td><code>AP</code></td><td>关</td><td><b>STP 关</b>（R370 角色自适应，AP 单上行）</td></tr></table>
<p class="sub">三模式共同（R384 备份真值）：加密 <code>psk2+ccmp</code>（WPA2-PSK 强制 AES）、<code>network.lan.proto=static</code>、28dBm / 自动信道 / 只 AX、NTP 客户端服务端 <code>172.10.10.254</code> / 24h；5G <code>HE160</code>、2.4G <code>HE40</code> 按驱动族归一，radio 能力上限按 R353 如实降级。</p>'''

IP_HTML = '''<h2>🔴 刷机后实际 IP 与配置（R221-K / 主题仓 R384 现行口径）</h2>
<div class="notice"><b>固件仓不写</b> <code>/etc/config/network</code> / <code>/etc/config/system</code>；
管理 IP / 掩码 / NTP / SSID / 密码 / DHCP / 模式配置 <b>100% 由主题仓 <code>ztjm-suite</code> 单包</b>
<code>/etc/config/ztjm</code> 决定，开机由 uci-defaults 直调 <code>ztjm-role boot</code> + hotplug 第二触发点 +
<code>lan_baseline_selfcheck()</code> 兜底收敛。<br>
<b>首刷直接落 static <code>172.10.10.241/22</code></b>（WDS 客 <code>.242</code>、掩码 <code>255.255.252.0</code>）：
R384 出厂 <code>lan_proto='static'</code> 三态全静态，<code>role=ap</code> + <code>apply ap force=1</code> 一次落齐；
旧 <code>dhcp_fallback</code> 已作废，仅用户显式改回并走 <code>apply()</code> 时生效。<br>
NTP <b>服务端 <code>172.10.10.254</code>、客户端模式、24h</b>（用户定调）；附加管理别名 <code>.254</code>；
<b>本机不发 DHCP 服务端</b>，电脑手动设同段 <code>172.10.10.x / 255.255.252.0</code> 才 ping 得通。<br>
<b>输 IP 默认就是 AP 模式及界面</b>（裸根 IP 按 <code>/etc/ztjm/role</code> 分流，不登录不选模式）；
点「系统后台」登录 → <code>admin.htm</code> 选 AP / WDS 主 / WDS 客，切到 WDS 客管理 IP 变 <code>.242/22</code>；
<code>http://192.168.1.1</code> 出现「网上营业厅 / 10010 / SK-D740-C」不是本固件页面，是同网段其它设备或浏览器缓存。</div>'''

ABILITY_HTML = '''<h2>性能底线与随固件能力</h2>
<ul>
<li><b>无线满格</b>：机型专属 2 份 BDF 逐字节强制注入（三机型共 6 份，魔数 <code>QCA-ATH11K-BOARD</code>）；<b>开机绿灯</b>由本仓 DTS/LED 三件套全权执行（主题仓不再管、本仓不依赖主题包声明键）。</li>
<li><b>无线 / 有线满速</b>：NSS 12.2-156 + LOW（256MB 不死机红线）、<code>nss-tools-dwmac</code> / <code>nss-firmware</code> / ath11k 双固件 / 无线 offload；编译期 12 项 A 级硬校验 + 双回读，掉档即停编。</li>
<li><b>桥接链路测速（R221-U 开箱可用）</b>：编译期 <code>CONFIG_PACKAGE_iperf3=y</code> + <code>S99nwrt-iperf3-server</code>（procd 托管 <code>iperf3 -s</code>，单进程 idle 0% CPU）；<b>两端刷同款固件，WDS 主或客后台点「⇅ 测速」即出实际无线桥接吞吐，无需任何设置、无需手动在对端跑 <code>iperf3 -s</code></b>；测的是桥接吞吐不是外网宽带；别在刷机后 <code>apk add iperf3</code>（离线无索引）。</li>
<li><b>TTYD 网页终端</b>：<code>:7681</code>（LuCI → 服务 → 终端），<code>/bin/login</code> 官方认证、不绑 interface；出厂 <code>/etc/shadow</code> 固化 <code>admin</code> hash，紫色框提示改密。</li>
<li>三模式共同：仅 802.11ax / 28dBm / 自动信道 / IPv6 关 / NTP 客户端 / 24h / <code>dhcp_snooping=1</code> / 失联回滚 30s。</li>
</ul>'''

DISCLAIMER = '本文件都来源于网络，编译固件为了自用和娱乐，没有用于商业行为，没有侵权的意思表示。'


def human(n):
    return '%.1f MB' % (n / 1048576.0) if n >= 1048576 else '%.1f KB' % (n / 1024.0)


def sha(b):
    return hashlib.sha256(b).hexdigest()


def parse(p, tag):
    """<dev>-<tag>-factory.ubi / <dev>-<tag>-sysupgrade.bin → (dev, kind)"""
    n = p.name
    # 文件名形如 vs010-25.12-6.18.64-<批次>-factory.ubi
    for d in ORDER:
        if not n.startswith(d + '-'): continue
        tail = n[len(d) + 1:]
        if tail == tag + '-factory.ubi': return d, 'factory'
        if tail == tag + '-sysupgrade.bin': return d, 'sysupgrade'
    return None, None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out-dir', required=True)        # dist/（含 3 个 <dev>-<tag>/ 子目录）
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

    fw = []
    if out.is_dir():
        for p in sorted(out.rglob('*')):
            if not p.is_file(): continue
            d, k = parse(p, a.tag)
            if not d or not k: continue
            b = p.read_bytes()
            fw.append({'dev': d, 'kind': k, 'name': p.name, 'size': len(b),
                       'sha256': sha(b), 'url': base + quote(p.name)})
    devs = [d for d in ORDER if any(f['dev'] == d for f in fw)]
    fw_count = len(fw)

    # ① 逐字节校验和
    (rel / 'sha256sums-all.txt').write_text(
        '\n'.join('%s  %s' % (f['sha256'], f['name']) for f in fw) + '\n', encoding='utf-8')

    crit = (CRITICAL.replace('__UBOOT_URL__', html.escape(tree + quote('最新UBOOT-RAX3000Q-VS010X64')))
                    .replace('__DOC_URL__', html.escape(docs + quote('64位U-Boot必读.md'))))

    # ② HTML 卡片页（唯一入口，⬇ 下载按钮 = releases/download 直链）
    H = ['<!DOCTYPE html><html lang="zh-CN"><head><meta charset="utf-8">',
         '<meta name="viewport" content="width=device-width,initial-scale=1">',
         '<title>VS010-6.18 · 固件下载页 · %s</title>' % html.escape(a.tag),
         '<style>%s</style></head><body><div class="wrap">' % CSS,
         '<h1>VS010-6.18 · 固件下载页</h1>',
         '<div class="sub">一次编译、三台机器、<b>一个 Release 全找齐</b> · 仓库 <code>%s</code> · '
         'Run <code>%s</code> · %s · 页面生成 %s</div>'
         % (html.escape(a.repo), html.escape(a.run_id), html.escape(a.build_time), now), crit,
         '<div class="kv"><span>系统版本 <b>OpenWrt 25.12</b>（主线 SNAPSHOT）</span>'
         '<span>内核 <b>Linux 6.18.64</b></span><span>NSS <b>12.2-156 + LOW</b></span>'
         '<span>机型 <b>%d</b></span><span>固件直链 <b>%d 个</b></span>'
         '<span>Release <b>%s</b></span><span>主题包 <b>%s</b></span>'
         '<span>主题仓口径 <b>R370</b></span></div>'
         % (len(devs), fw_count, html.escape(a.tag), html.escape(a.ztjm_version or '以固件内 /etc/ztjm-release 为准')),
         '<h2>⬇ 按机型下载（每机型 factory.ubi + sysupgrade.bin 两份）</h2>', '<div class="grid">']
    if not fw:
        H.append('<div class="card"><div class="miss">⚠ 没有发现任何固件产物（如实提示，不提供假链接）</div></div>')
    for d in ORDER:                       # 三张卡恒在，缺的机型/格式如实标注，不造假链接
        title, desc = DEVICES[d]
        badge = '' if d in devs else '<div class="miss">⚠ 本次 Run 未产出该机型</div>'
        H.append('<div class="card"><h3>%s</h3><div class="desc">%s</div>%s' % (html.escape(title), html.escape(desc), badge))
        for kind, label, tcls, btncls, hint in KINDS:
            one = [f for f in fw if f['dev'] == d and f['kind'] == kind]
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
    H += ['</div>', IP_HTML, MODE_TABLE_HTML, ABILITY_HTML,
          '<h2>校验与说明</h2>',
          '<div class="notice">每份固件的<b>完整 SHA256</b> 见 <a style="color:var(--blue)" href="%s">sha256sums-all.txt</a>；'
          '下载后 <code>sha256sum -c sha256sums-all.txt</code> 逐字节核对。<br>'
          '本页与 Release 正文里的按钮/链接都指向 <b>本 Release（<code>%s</code>）里真实存在的资产</b>，'
          '缺产物如实标「本次未产出，不提供假链接」；Actions 页 Artifacts 是 30 天过期的编译中间产物，'
          '<b>Releases 才是长期下载页</b>。</div>' % (html.escape(base + quote('sha256sums-all.txt')), html.escape(a.tag)),
          '<div class="foot">本页由 <code>nwrt/scripts/ci/make-release-page.py</code> 在 CI publish job 生成；'
          '逐项真值见仓库 <a style="color:var(--blue)" href="%s">VS010-6.18-配置清单-R179.md</a>；'
          '主题包口径见 <code>AP-WDS-ZTJM</code>。%s</div>'
          % (html.escape('https://github.com/%s/blob/h3c-magic/VS010-6.18-配置清单-R179.md' % a.repo),
             html.escape(DISCLAIMER)),
          '</div></body></html>']
    HTML = '\n'.join(H) + '\n'
    (rel / '固件下载页.html').write_text(HTML, encoding='utf-8')
    # 🔴 R221-P：GitHub Release 资产实际名为 default.html（ASCII 稳定可达），
    #   正文/汇总/卡片页一律链 default.html；两份同内容，避免中文名规范化造成 404。
    (rel / 'default.html').write_text(HTML, encoding='utf-8')

    # ③ Release 介绍页正文（表格里 [⬇ 下载](直链) 可点）
    M = ['## VS010-6.18 · 3 机型各 factory + sysupgrade 两份 · 本次产出 %d 份固件' % fw_count, '',
         '**系统 OpenWrt 25.12（主线 SNAPSHOT）/ 内核 Linux 6.18.64 / NSS 12.2-156 + LOW**；'
         '3 套编译一次 make 同时出 6 份固件，不分 WDS/AP 模式维度（模式由主题包运行期切换）。', '',
         '> 🔴 **刷前必看：本固件是 64 位（aarch64）**，必须先刷本仓 `最新UBOOT-RAX3000Q-VS010X64/` 里对应机型的'
         ' **64 位 U-Boot**；32 位原厂 U-Boot 引导不了（卡 `Starting kernel` / 亮红灯）。'
         'MR3000D-CI 是 mp03.3-m1，U-Boot 不能与 mp02.1 机型混用；该机暂无专用 BDF 实体、上游标注无实机测试。'
         'VS010 串口 **1.8V**、`ttyMSM0 115200n8`，3.3V 模块必须加电平转换、禁止直连。详见'
         ' [`64位U-Boot必读.md`](%s)。' % (docs + quote('64位U-Boot必读.md')), '',
         '> 🔴 **factory.ubi 是上游 Device/UbiFit 的 UBI 卷镜像**（头 4 字节 `UBI#`）：U-Boot 救援页 → 固件更新 →'
         ' **写进不用的系统槽（UBI 卷，不是 raw .bin）**，别改扩展名、别整片写 mtd、首次刷别勾「保留配置」；'
         '另一个槽留退路。`sysupgrade.bin` 只用于系统内升级。', '',
         '### ⬇ 按机型下载', '',
         '| 机型 | UBOOT 首次刷（factory.ubi） | SYS 系统内升级（sysupgrade.bin） | 大小 | SHA256 |',
         '|---|---|---|---|---|']
    for d in (devs or ORDER):
        ub = [f for f in fw if f['dev'] == d and f['kind'] == 'factory']
        sy = [f for f in fw if f['dev'] == d and f['kind'] == 'sysupgrade']
        M.append('| %s | %s | %s | %s | %s |' % (
            DEVICES[d][0],
            '[⬇ 下载](%s)' % ub[0]['url'] if ub else '⚠ 本次未产出',
            '[⬇ 下载](%s)' % sy[0]['url'] if sy else '⚠ 本次未产出',
            human(ub[0]['size']) if ub else '—',
            '`%s…`' % ub[0]['sha256'][:16] if ub else '—'))
    M += ['', '每份文件名、大小、完整 SHA256 见 [`默认下载页 default.html`](%s)（卡片页，页内按钮可直接下载）'
          ' 与 [`sha256sums-all.txt`](%s)；下载后 `sha256sum -c sha256sums-all.txt` 逐字节核对。'
          % (base + quote('default.html'), base + quote('sha256sums-all.txt')), '',
          '### 🔴 刷机后实际 IP 与配置（主题仓 R384 现行口径）', '',
          '固件仓**只出精简固件**，不写 `/etc/config/network` / `/etc/config/system`；'
          '管理 IP / 掩码 / NTP / SSID / DHCP / 模式配置 **100% 由主题仓 `ztjm-suite` 单包 `/etc/config/ztjm` 决定**。'
          'R370 起开机收敛为 uci-defaults 直调 `ztjm-role boot` + hotplug 第二触发点 + `lan_baseline_selfcheck()` 兜底；'
          '首刷 `set_ip_static_baseline()` **直接落 static `172.10.10.241/22`**（WDS 客 `.242`、掩码 `255.255.252.0`），'
          'R384 出厂 `lan_proto=static` 三态全静态；旧 `dhcp_fallback` 已作废，仅用户显式改回并走 `apply()` 时生效。',
          'NTP **服务端 `172.10.10.254`、客户端模式、24h**（用户定调）；附加管理别名 `.254`；'
          '**本机不发 DHCP 服务端**，电脑手动设同段 `172.10.10.x/22` 才 ping 得通。'
          '**输 IP 默认就是 AP 模式及界面**（裸根按 `/etc/ztjm/role` 分流）；点「系统后台」登录 → `admin.htm` 切 AP/WDS 主/WDS 客，主客切换 IP 随之切换（客 `.242/22`）；'
          '`http://192.168.1.1` 出现「网上营业厅 / 10010 / SK-D740-C」不是本固件页面。', '',
          '### 🔴 选模式后哪些配置会变', '',
          '**SSID、2.4G 开关、WDS、主机名、IP（仅 WDS 客）、STP 随模式变；本机 DHCP 服务端三模式恒关。**'
          'R384 现行真值：AP 双频 `AP_WIFI`/`12345678`，WDS 组 `WDS-Z`/`WDS123456`，加密 `psk2+ccmp`，'
          '主机名 `AP`/`WDS-Z`/`WDS-K`；主题仓 R370 `stp_eff()` 角色自适应：**AP/首刷关 STP**，WDS 主/客双路径开。', '', MODE_TABLE,
          '三模式共同（R384 主题包出厂配置）：`network.lan.proto=static` / `psk2+ccmp` / 仅 802.11ax / 28dBm / 自动信道 / IPv6 关 / NTP 客户端服务端 `172.10.10.254` / 24h /', '',
          '**PPP / VPN / 隧道类根本不拉取**：51 条 `is not set`，`=y`/`=m` 都停编；文件传输用 `luci-app-filebrowser`（纯 ucode 页面、上传、零常驻）；'
          '除点名插件只留系统必要件；满速/满格/长稳/丝滑/桥接长稳需实机验收（编译期只锁 NSS 12.2+LOW 等护栏）。', '',
          '**所有网口都是 LAN 口**：4 个 RJ45 全在 `br-lan`（`lan1~lan4`），无独立 `wan` 逻辑接口；'
          '**防火墙 / DNS 已卸载**（编译期 `firewall4`/`firewall`/`odhcpd`/`dnsmasq` 全 `is not set`），'
          '**DHCP 已关闭**（`dhcpd=0` + `dhcp.lan.ignore=1`）；`nftables-nojson`/`kmod-nft-bridge` 是 DHCP Snooping 通道，不是防火墙。', '',
          '**LED 绿灯全部由固件仓自己解决（DTS 绿灯 + R186 三件套 + 内核 netdev trigger），主题仓不再管** /'
          ' `dhcp_snooping=1` / 失联回滚 30s。逐项真值与「哪个键管哪一项」见仓库'
          ' [`VS010-6.18-配置清单-R179.md`](https://github.com/%s/blob/h3c-magic/VS010-6.18-配置清单-R179.md) 第三节。' % a.repo, '',
          '### 性能底线与随固件能力', '',
          '- 无线**满格**：机型专属 2 份 BDF 逐字节强制注入；无线/有线**满速**：NSS 12.2 + LOW / `nss-tools-dwmac` / ath11k 双固件 / 无线 offload；编译期 12 项 A 级硬校验，掉档即停编。',
          '- 桥接链路测速（R221-U）：编译期 `CONFIG_PACKAGE_iperf3=y` + S99 `iperf3 -s` 服务端，两端刷同款、主或客点「⇅ 测速」即出无线桥接吞吐，无需手动起服务端；别在刷机后 `apk add iperf3`（离线无索引）。',
          '- TTYD 网页终端 `:7681`（`/bin/login` 官方认证、不绑 interface），出厂 `/etc/shadow` 固化 `admin` hash，TTL 紫色框提示改密。', '',
          '> 主题包版本戳见固件内 `/etc/ztjm-release`；编译期读主题仓 `/releases/latest/download/latest-release.json` 权威清单 + API 精确资产（**本轮锁定 %s**，来源非权威清单直接拒编）；刷机后 `grep ZTJM_PKG /etc/ztjm-release` 可逐字核对，别按本页旧字符串判断新旧。' % html.escape(a.ztjm_version or '以固件内版本戳为准'),
          '',
          '### 🔴 刷完看不到界面 / 文件传输？先核这四处（R221-P 实机验收）',
          '',
          '| 现象 | 先核 | 说明 |',
          '|---|---|---|',
          '| 输 IP 不是主题界面 | `ls -l /www/index.html /www/luci-static/ztjm/`、`uci get uhttpd.main.index_page`、`cat /etc/ztjm-release` | 根入口由主题包 `34_ztjm-entry-guard` 单写；**首次刷别勾「保留配置」**，旧 overlay 会覆盖新 rootfs 的 `/www/index.html` 与 `/etc/config/uhttpd` |',
          '| 刷完像没变 / 还是老界面 | U-Boot 救援页确认写进**不用的系统槽**、且已从该槽启动 | 双槽机型另一个槽留退路；没切槽启动等于还在跑旧系统 |',
          '| 没有文件传输 | `http://<管理IP>/cgi-bin/luci/admin/system/filebrowser` | `luci-app-filebrowser` 是 **LuCI 页面**，ZTJM 独立界面不显示 LuCI 菜单；包已编译进镜像，入口不在 ZTJM 首页 |',
          '| 主题包没落地 | TTL 跑 `ztjm-role boot; uci show ztjm; wifi status` | 编译期 34 项映射 + S96 开机链已由 CI 回读实证，若仍异常先查保留配置与启动槽 |',
          '| 入口被旧 overlay 盖回 | `logread \\| grep entry-heal`、`uci get uhttpd.main.index_page` | **R221-Q 已一次性修好**：本仓 `S02nwrt-entry-heal` 每次 boot 从主题包模板恢复 `/www/index.html` 并幂等回正 `index_page`；编译期还会对产物 rootfs 验 8 件 + ztjm-entry 才发版 |',
          '| 无线没起 / 后台密码错 | `wifi status`、`command -v openssl`、`logread \\| grep wifi-heal` | **R221-R**：本仓 `S97nwrt-wifi-heal` 补 radio 探测段 + VAP 兜底，并编入 `openssl-util`（主题包 `check_syspass` 依赖）；业务配置仍 100% 由主题包决定 |',
          '| 主/客点测速就出值 | `logread \| grep iperf3-server`、`/etc/init.d/nwrt-iperf3-server status` | **R221-U**：本仓固化 S99 `iperf3 -s` 服务端，两端刷同款即互为客户/服务端，无需界面设置；`iperf3` 是 CLI 不是插件图标，测速入口在主题包后台「⇅ 测速」；文件传输入口 `cgi-bin/luci/admin/system/filebrowser` |',
          '',
          '🔴 **首次刷机顺序**：先刷 64 位 U-Boot → U-Boot 救援页把 `factory.ubi` **写进不用的系统槽（UBI 卷，不是 raw .bin）** → 不勾保留配置 → 从该槽启动 → 电脑手动设 `172.10.10.x/22` → 输 `http://172.10.10.241` 进主题界面。'
          '构建批次 %s · Run `%s` · Release `%s`。' % (a.build_time or '—', a.run_id, a.tag), '',
          '> %s' % DISCLAIMER]
    (rel / 'release-body.md').write_text('\n'.join(M) + '\n', encoding='utf-8')

    # ④ Actions 汇总页（表格里 [⬇ 下载](直链) 可点）
    S = ['## ✅ 固件下载页已生成（一个 Release · %d 个机型 / %d 个直链）' % (len(devs), fw_count), '',
         '- Release tag：`%s` · [下载页 HTML](%s) · [全量校验和](%s)'
         % (a.tag, base + quote('default.html'), base + quote('sha256sums-all.txt')),
         '- 主题包：编译期拉 `latest-release.json` 权威清单（R221 强制最新不回退） · %s' % (a.build_time or ''), '',
          '- **系统时间**：开机墙钟由本仓 `S01nwrt-buildtime` 设为本轮编译当天北京时间（精确到分，与上同钟）；主题包 NTP 客户端若可达自行校时。', '',
         '| 机型 | UBOOT 首次刷 | SYS 系统内升级 |', '|---|---|---|']
    for d in (devs or ORDER):
        def cell(k):
            fs = [f for f in fw if f['dev'] == d and f['kind'] == k]
            return '[⬇ 下载](%s)' % fs[0]['url'] if fs else '⚠ 未产出'
        S.append('| %s | %s | %s |' % (DEVICES[d][0], cell('factory'), cell('sysupgrade')))
    S += ['', '🔴 **刷前必看**：64 位 U-Boot 必须先刷（见仓库 `最新UBOOT-RAX3000Q-VS010X64/`）；'
          '`factory.ubi` 是 UBI 卷镜像、写进不用的系统槽，别改扩展名、别勾保留配置；VS010 串口 1.8V。',
          '🔴 **首刷实际管理地址 `172.10.10.241/22`**（R370 直落 static，NTP 服务端 `172.10.10.254`）；'
          '本机不发 DHCP，电脑手动设同段 `172.10.10.x/22`；首次输 IP → 登录页 → 后台 → 选模式 → 重启 → 模式页。',
          '选模式后 SSID / 2.4G / WDS / IP（仅 WDS 客）会变，**本机 DHCP 服务端三模式恒关**，AP 下 STP 关（R370）。'
          '逐项见仓库 `VS010-6.18-配置清单-R179.md`。']
    (rel / 'step-summary.md').write_text('\n'.join(S) + '\n', encoding='utf-8')

    # ⑤ 机器可读汇总
    (rel / 'download-summary.json').write_text(json.dumps({
        'repo': a.repo, 'run_id': a.run_id, 'tag': a.tag,
        'sys_version': 'OpenWrt 25.12', 'kernel_version': 'Linux 6.18.64', 'nss': '12.2-156 + LOW',
        'generated_at': now, 'build_time': a.build_time,
        'ztjm_version': a.ztjm_version, 'devices': devs,
        'device_count': len(devs), 'firmware_count': fw_count,
        'firmware': [{'device': f['dev'], 'kind': f['kind'], 'name': f['name'],
                      'size': f['size'], 'sha256': f['sha256'], 'url': f['url']} for f in fw],
    }, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print('[page] ✅ %d 机型 / %d 直链 / 5 份页面产物 → %s' % (len(devs), fw_count, rel))
    print('[page] 直链样例: %s' % (fw[0]['url'] if fw else '(无产物, 不造假链接)'))


if __name__ == '__main__':
    main()
