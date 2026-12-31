#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""R218 · 固件下载页生成器（对齐 5.4 仓 tools/make-download-page.py 的「介绍页可点直链」体验）

本仓形态（R222-A 现行）：3 机型 × 3 模式（ap / wds-master / wds-client）= 9 套，
每套 2 份（R406：`<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-UBOOT.ubi` /
`-SYS.bin`，不标识大小）= 18 份固件；每机型 3 模式 × 2 用途 = 6 包。
产出（全部进 --release-dir）：
  固件下载页.html       卡片页：每机型一张卡，每行一个 ⬇ 下载 按钮（releases/download 直链）
  release-body.md       GitHub Release 介绍页正文：表格里 [⬇ 下载](直链) 可点 + 完整刷机/配置口径
  step-summary.md       Actions 汇总页：表格里 [⬇ 下载](直链) 可点
  sha256sums-all.txt    18 份固件逐字节校验和
  download-summary.json 机器可读汇总

铁律：只给【真实存在】的固件出直链；缺的如实标「本次未产出，不提供假链接」。
      R222-A 现行口径：配置由固件仓编译期按模式自己固化（role / conffile / 界面页签），
      刷完输 IP 就是该模式界面、无需切换；🔴 R405 主题仓建议已采纳：每内核三个模式主题包、
      R411 消歧：轨由本轮权威清单 schema 判定、与版本号无关；每轮拉 /releases/latest 最新包（R408 永不锁版本），
      合包 schema 轨每套仍拉同一权威包（不是三份不同的主题包）。
"""
import argparse, pathlib, html, hashlib, json, datetime, re
from urllib.parse import quote

DEVICES = {
    'vs010':       ('中国联通 VS010',        'ipq5018 / 256M · MP02.1 板 · 机型专属 BDF'),
    'rax3000q':    ('中国移动 RAX3000Q / QY', 'ipq5018 / 256M · MP02.1 板 · 机型专属 BDF'),
    'mr3000d-ci':  ('中国移动 MR3000D-CI',   'ipq5018 / 256M · MP03.3-M1 板 · 上游自带 BDF（无实机验证）'),
}
ORDER = ['vs010', 'rax3000q', 'mr3000d-ci']
# R222-A · 3 个模式包，刷哪个包就是哪个模式，无需运行期切换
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
     'U-Boot 救援页 → 固件更新 → 写进不用的系统槽；UBI 卷镜像，不是 raw .bin，别改扩展名、别整片写 mtd；首次刷别勾「保留配置」'),
    ('sysupgrade', 'SYS 系统内升级（.bin）',      't-sys',     '',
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

MODE_TABLE = """| 模式包（固件名段） | role | 管理 IP | 界面 | 5G SSID / 密码 / 加密 / 形态 | 2.4G | 主机名 |
|---|---|---|---|---|---|---|
| `ap` | `ap` | `172.10.10.241/22` | `ap.htm` | `AP_WIFI` / `12345678` / `psk2+ccmp` / 纯 `ap` (HE160) | `AP_WIFI` / HE40 开 | `AP-<本机 MAC>` |
| `wds-master` | `master` | `172.10.10.241/22` | `wds.htm` | `WDS-Z` / `WDS123456` / `psk2+ccmp` / `ap`+`wds 1` (HE160) | 整段关 | `WDS-Z` |
| `wds-client` | `client` | `172.10.10.242/22` | `wds.htm` | 连 `WDS-Z` / `WDS123456` / `psk2+ccmp` / `sta`+`wds 1` | 整段关 | `WDS-K` |

R384 现行口径 / R221-K 主件锚点 / 本仓 R222-B 出厂 `lan_proto=static`（由 `99-nwrt-mode-profile` 落 uci）；

三模式共同：`network.lan.proto=static`、掩码 `255.255.252.0`、WPA2-PSK 强制 CCMP(AES)、仅 802.11ax、28dBm / 自动信道、NTP 客户端 `172.10.10.254`、本机不发 DHCP、IPv6 关、防火墙关；WDS 主/客开网桥 STP、AP 关；AP 开无线侧 DHCP Snooping。

**R222-C 现行补充**：设备名 AP = `AP-<本机 MAC>`（本仓 uci-defaults 按 `mac_id()` 同取法生成，取不到回退 `000000000000`）、WDS 主 `WDS-Z`、WDS 客 `WDS-K`；后台改管理 IP / 设备名等配置**可以保存**，本仓出厂链见 `/etc/ztjm/user-config` 标记即整体跳过、开机不回滚，所有出厂配置由固件仓编译期自己解决。"""

MODE_TABLE_HTML = """<h2>🔴 三个模式包，刷哪个包就是哪个模式（无需切换）</h2>
<p class="sub">R222-A 现行架构：<b>3 机型 × 3 模式 = 9 套编译、18 份固件</b>。每套的出厂角色由本仓编译期
<code>apply-mode-profile.sh</code> 固化进 <code>/etc/ztjm/role</code> 与 <code>/etc/config/ztjm</code>，
系统后台「切换模式」页签已锁定。<b>刷完输 IP 直接是该模式界面，不需要登录选模式、不需要重启切换</b>；
系统后台仍可改配置/改密码/用高级设置，但不再跨模式切换。真值源：主题仓
<code>firmware-integration/最新配置与设置清单-R386.md</code>（含 R387~R403 补编）+
5.4.213 三份备份语义真值，逐字固化在本仓 <code>nwrt/config/ztjm-mode-profiles/</code>。</p>
<table><tr><th>模式包</th><th>管理 IP</th><th>界面</th><th>5G SSID / 密码 / 形态</th><th>2.4G</th><th>主机名</th></tr>
<tr><td><code>ap</code> AP 模式</td><td><code>172.10.10.241/22</code></td><td><code>ap.htm</code></td><td><code>AP_WIFI</code> / <code>12345678</code> / 纯 AP (HE160)</td><td><code>AP_WIFI</code> / HE40 开</td><td><code>AP-&lt;本机 MAC&gt;</code></td></tr>
<tr><td><code>wds-master</code> WDS 主</td><td><code>172.10.10.241/22</code></td><td><code>wds.htm</code></td><td><code>WDS-Z</code> / <code>WDS123456</code> / AP+WDS 4addr</td><td>整段关</td><td><code>WDS-Z</code></td></tr>
<tr><td><code>wds-client</code> WDS 客</td><td><code>172.10.10.242/22</code></td><td><code>wds.htm</code></td><td>连 <code>WDS-Z</code> / <code>WDS123456</code> / STA+WDS</td><td>整段关</td><td><code>WDS-K</code></td></tr></table>
<p class="sub">三模式共同：加密 <code>psk2+ccmp</code>、<code>proto=static</code> /22、仅 AX / 28dBm / 自动信道、NTP 客户端 <code>172.10.10.254</code>、本机不发 DHCP、IPv6 关；WDS 主客开 STP、AP 关；AP 开无线侧 DHCP Snooping。逐项见仓库 <code>VS010-6.18-配置清单-R179.md</code> §3.37。</p>"""

IP_HTML = """<h2>🔴 刷机后实际 IP 与配置（R222-A 现行口径）</h2>
<div class="notice"><b>配置由固件仓编译期自己解决</b>：每个模式包固化 <code>/etc/ztjm/role</code>（模式真值）、
<code>/etc/ztjm/mode-locked</code> 与本仓 <code>ztjm-mode-profiles/&lt;mode&gt;.conf</code> 出厂 conffile；
每套都从 <code>/releases/latest</code> 权威清单拉本轮最新主题包（R408 永不锁版本）；
清单含 <code>mode_packages</code> 即按 <code>matrix.mode</code> 精确拉对应模式包（<b>mode 轨 · 现行</b>，
主题包只装界面、零配置下发）；清单仍是合包 schema 则走 <b>suite 轨</b> 拉同一权威合包，
<b>不是三份不同的主题包</b>；轨判定只认 schema、不认版本号（R411 消歧）。<br>
<b>刷完输 IP 就是该模式界面</b>：mode 轨由本仓固化 <code>uhttpd.index_page=ztjm.html</code> 与
<code>ztjm-entry</code> 的固化目标（<code>ap.htm</code> / <code>wds.htm</code>），界面与配置全在编译期落地；
仅 suite 合包轨才是裸根 <code>/www/index.html</code> → <code>ztjm-entry</code> 按 role 分流、
引擎 <code>boot</code> 读 role 后 <code>apply</code> 落齐配置（历史轨口径，非现行判据）。
不登录、不选模式、不重启前置，<b>无需切换</b>；系统后台仍可设置配置/密码/高级设置。<br>
AP / WDS 主 <b><code>http://172.10.10.241</code></b>，WDS 客 <b><code>http://172.10.10.242</code></b>，
掩码恒定 <code>255.255.252.0</code>（/22）；NTP 客户端 <code>172.10.10.254</code> / 24h；
<b>本机不发 DHCP 服务端</b>，电脑手动设同段 <code>172.10.10.x/22</code> 才 ping 得通。<br>
<code>http://192.168.1.1</code> 出现「网上营业厅 / 10010 / SK-D740-C」不是本固件页面，是同网段其它设备或浏览器缓存。</div>"""

ABILITY_HTML = '''<h2>性能底线与随固件能力</h2>
<ul>
<li><b>无线满格</b>：机型专属 2 份 BDF 逐字节强制注入（三机型共 6 份，魔数 <code>QCA-ATH11K-BOARD</code>）；<b>开机绿灯</b>由本仓 DTS/LED 三件套全权执行（主题仓不再管、本仓不依赖主题包声明键）。</li>
<li><b>无线 / 有线满速</b>：NSS 12.2-156 + LOW（256MB 不死机红线）、<code>nss-tools-dwmac</code> / <code>nss-firmware</code> / ath11k 双固件 / 无线 offload；编译期 12 项 A 级硬校验 + 双回读，掉档即停编。</li>
<li><b>桥接链路测速（R221-U 开箱可用）</b>：编译期 <code>CONFIG_PACKAGE_iperf3=y</code> + <code>S99nwrt-iperf3-server</code>（procd 托管 <code>iperf3 -s</code>，单进程 idle 0% CPU）；<b>两端刷同批次的 WDS 主 / 客模式包，主或客后台点「⇅ 测速」即出实际无线桥接吞吐，无需任何设置、无需手动在对端跑 <code>iperf3 -s</code></b>；测的是桥接吞吐不是外网宽带；别在刷机后 <code>apk add iperf3</code>（离线无索引）。</li>
<li><b>TTYD 网页终端</b>：<code>:7681</code>（LuCI → 服务 → 终端），<code>/bin/login</code> 官方认证、不绑 interface；出厂 <code>/etc/shadow</code> 固化 <code>admin</code> hash，紫色框提示改密。</li>
<li>三模式共同：仅 802.11ax / 28dBm / 自动信道 / IPv6 关 / NTP 客户端 / 24h / <code>dhcp_snooping=1</code> / 失联回滚 30s。</li>
</ul>'''

DISCLAIMER = '本文件都来源于网络，编译固件为了自用和娱乐，没有用于商业行为，没有侵权的意思表示。'


def human(n):
    return '%.1f MB' % (n / 1048576.0) if n >= 1048576 else '%.1f KB' % (n / 1024.0)


def sha(b):
    return hashlib.sha256(b).hexdigest()


# 🔴 R406 命名（用户定调）：<机型>-<5.4|6.18>-<AP|W-Z|W-K>-<版本号>-<YYYYMMDDHHmm>-<UBOOT|SYS>.<ext>
#   UBOOT = U-Boot 救援页首次刷（.ubi UBI 卷）/ SYS = 系统内升级（.bin）；不带大小标识。
#   tag 仍为 25.12-6.18.64-<batch>（5.4 式发布链），仅用于 Release 直链，不参与产物名解析。
MSLUG = {'ap': 'AP', 'wds-master': 'W-Z', 'wds-client': 'W-K'}
SLUGMODE = {v: k for k, v in MSLUG.items()}
R406 = re.compile(r'^(?P<dev>vs010|rax3000q|mr3000d-ci)-(?P<series>5\.4|6\.18)-(?P<slug>AP|W-Z|W-K)-'
                  r'(?P<ver>[0-9][0-9.]+)-(?P<stamp>\d{12})-(?P<use>UBOOT|SYS)(?:-\d+)?\.(?P<ext>ubi|bin)$')
def parse(p, tag=None):
    """R406 六段式产物名 → (dev, mode, kind)；kind 内部沿用 factory/sysupgrade 键"""
    m = R406.match(p.name)
    if not m: return None, None, None
    d, slug, use, ext = m.group('dev'), m.group('slug'), m.group('use'), m.group('ext')
    if d not in ORDER or slug not in SLUGMODE: return None, None, None
    if use == 'UBOOT' and ext == 'ubi': kind = 'factory'
    elif use == 'SYS' and ext == 'bin': kind = 'sysupgrade'
    else: return None, None, None
    return d, SLUGMODE[slug], kind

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
         '<span>机型 <b>%d</b></span><span>模式 <b>%d</b></span><span>编译套数 <b>%d</b></span><span>固件直链 <b>%d 个</b></span>'
         '<span>Release <b>%s</b></span><span>主题包 <b>%s</b></span>'
         '<span>主题仓口径 <b>R386 + R387~R403</b></span></div>'
         % (len(devs), len(modes), len(sets), fw_count, html.escape(a.tag), html.escape(a.ztjm_version or '以固件内 /etc/ztjm-release 为准')),
         '<h2>⬇ 按机型 × 模式下载（每套 -UBOOT.ubi + -SYS.bin 两份 · 刷哪个包就是哪个模式）</h2>', '<div class="grid">']
    if not fw:
        H.append('<div class="card"><div class="miss">⚠ 没有发现任何固件产物（如实提示，不提供假链接）</div></div>')
    for d in ORDER:                       # 3 机型 × 3 模式 = 9 张卡恒在，缺的如实标注、不造假链接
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
    H += ['</div>', IP_HTML, MODE_TABLE_HTML, ABILITY_HTML,
          '<h2>校验与说明</h2>',
          '<div class="notice">每份固件的<b>完整 SHA256</b> 见 <a style="color:var(--blue)" href="%s">sha256sums-all.txt</a>；'
          '下载后 <code>sha256sum -c sha256sums-all.txt</code> 逐字节核对。<br>'
          '本页与 Release 正文里的按钮/链接都指向 <b>本 Release（<code>%s</code>）里真实存在的资产</b>，'
          '缺产物如实标「本次未产出，不提供假链接」；Actions 页 Artifacts 是 30 天过期的编译中间产物，'
          '<b>Releases 才是长期下载页</b>。</div>' % (html.escape(base + quote('sha256sums-all.txt')), html.escape(a.tag)),
          '<div class="notice">🔴 <b>R406 产物命名</b>：<code>&lt;机型&gt;-&lt;5.4|6.18&gt;-&lt;AP|W-Z|W-K&gt;-&lt;版本号&gt;-&lt;YYYYMMDDHHmm&gt;-&lt;UBOOT|SYS&gt;.&lt;ubi|bin&gt;</code>；'
          '<b>UBOOT</b>=U-Boot 救援页首次刷（.ubi UBI 卷），<b>SYS</b>=系统内升级（.bin），'
          '<b>AP / W-Z / W-K</b>=三种模式，时间精确到分（北京时间），<b>不带大小标识</b>；'
          '每机型 3 模式 × 2 用途 = 6 包。Release tag 仍是 <code>%s</code>，仅作下载直链与版本锚点。</div>' % html.escape(a.tag),
                    '<div class="notice">🔴 <b>R408 用户定调</b>：<b>每次编译都拉主题仓 /releases/latest 的最新主题包，'
          '永不锁版本、不写死版本</b>（本轮真 tag 见固件内 <code>/etc/ztjm-release</code> 与 Release 正文「本轮锁定」行）；'
          '<b>出厂默认 AX</b>：5G <code>HE160</code> / 2.4G <code>HE40</code>（仅 802.11ax HE）；'
          '🔴 <b>R415：所有配置后台都能改和保存、不锁死</b>——5G 频宽可手动改 <code>HE80</code>/<code>HE40</code>，'
          'IP / 设备名 / SSID / 双频开闭同样可改，开机不归一、不回滚；编译期断言只验出厂默认文件、不读 overlay。'
          '<b>WDS 模式 2.4G 出厂默认关闭、只开启 5G；AP 模式 2.4G 与 5G 都开启</b>（默认值，可后台改）。'
          '🔴 <b>R417：WDS 两端点「⇅ 测速」即出本端↔对端无线桥接链路 Mbps</b>（iperf3 单次 3 秒单流，'
          '两端各自带 iperf3 -s 服务端）；文件传输 <code>luci-app-filebrowser</code> 走 '
          '<code>/cgi-bin/luci/admin/system/filebrowser</code> 开箱可用。</div>',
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
    M = ['## VS010-6.18 · 3 机型 × 3 模式 · 每套 -UBOOT.ubi + -SYS.bin 两份（每机型 6 包）· 本次产出 %d 份固件' % fw_count, '',
         '**系统 OpenWrt 25.12（主线 SNAPSHOT）/ 内核 Linux 6.18.64 / NSS 12.2-156 + LOW**；'
         '**9 套编译 = 3 机型 × 3 模式（ap / wds-master / wds-client），共 18 份固件**。'
         '刷哪个包就是哪个模式，配置由本仓编译期固化，**无需运行期切换模式**。', '',
         '> 🔴 **刷前必看：本固件是 64 位（aarch64）**，必须先刷本仓 `最新UBOOT-RAX3000Q-VS010X64/` 里对应机型的'
         ' **64 位 U-Boot**；32 位原厂 U-Boot 引导不了（卡 `Starting kernel` / 亮红灯）。'
         'MR3000D-CI 是 mp03.3-m1，U-Boot 不能与 mp02.1 机型混用；该机暂无专用 BDF 实体、上游标注无实机测试。'
         'VS010 串口 **1.8V**、`ttyMSM0 115200n8`，3.3V 模块必须加电平转换、禁止直连。详见'
         ' [`64位U-Boot必读.md`](%s)。' % (docs + quote('64位U-Boot必读.md')), '',
         '> 🔴 **UBOOT 包（`-UBOOT.ubi`，来源即上游 Device/UbiFit 的 `factory.ubi`）是 UBI 卷镜像**（头 4 字节 `UBI#`）：'
         'U-Boot 救援页 → 固件更新 → **写进不用的系统槽（UBI 卷，不是 raw .bin）**，别整片写 mtd、首次刷别勾「保留配置」；'
         '另一个槽留退路。`-SYS.bin` 只用于系统内升级。', '',
         '### ⬇ 按机型 × 模式下载（刷哪个包就是哪个模式）', '',
         '| 机型 | 模式包 | 管理 IP / 界面 | UBOOT 刷机包（-UBOOT.ubi） | SYS 升级包（-SYS.bin） | 大小 | SHA256 |',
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
    M += ['', '每份文件名、大小、完整 SHA256 见 [`默认下载页 default.html`](%s)（卡片页，页内按钮可直接下载）'
          ' 与 [`sha256sums-all.txt`](%s)；下载后 `sha256sum -c sha256sums-all.txt` 逐字节核对。'
          % (base + quote('default.html'), base + quote('sha256sums-all.txt')), '',
          '### 🔴 R408 · 主题包永远最新 / R415 出厂默认与可改可保存', '',
         '**每次编译都拉主题仓 `/releases/latest` 的最新安装包，永不锁版本**：权威 tag 由 API/atom 每轮动态取，'
         '清单 tag ≠ 权威 latest 即拒编；具体 tag 直链 + 清单 sha256 + `.sha256` 资产三方锁定，'
         '本轮真 tag 见固件内 `/etc/ztjm-release`。**出厂默认 AX**：5G `HE160` / 2.4G `HE40`；'
         '🔴 **R415：所有配置后台都能修改和保存，不锁死**——5G 频宽可手动改 `HE80`/`HE40`，'
         'IP / 设备名 / SSID / 信道 / 功率 / 双频开闭同样可改，`cfgsave` 落 `/etc/ztjm/user-config` 标记后'
         '出厂链整体跳过、开机不归一不回滚；编译期/产物断言只验出厂默认文件，不读 overlay、不进运行期。'
         '**WDS 模式 2.4G 出厂默认关闭、只开启 5G；AP 模式 2.4G 和 5G 都开启**（默认值，可后台改）；'
         '`check-dualband.py` 只验编译期默认文件。', '',
                  '### 🔴 刷机后实际 IP 与配置（R222-A 现行口径）', '',
          '**配置由固件仓编译期自己解决**：本仓按模式固化 `/etc/ztjm/role`、`/etc/ztjm/mode-locked` 与'
          ' `nwrt/config/ztjm-mode-profiles/<mode>.conf` 出厂 conffile，并锁定系统后台「切换模式」页签。'
          '真值源 = 主题仓 `firmware-integration/最新配置与设置清单-R386.md`（含 R387~R403 补编）'
          ' + 5.4.213 三份备份语义真值；主题仓现行只有一个 `ztjm-suite` 合包，9 套各从 `/releases/latest`'
          ' R405 三模式包发版后按 mode_packages 拉对应模式包；合包轨拉同一权威包（**不是三份不同的主题包**）。',
          '**刷完输 IP 就是该模式界面**：裸根 `ztjm-entry` 按 role 分流 `ap.htm` / `wds.htm`，'
          '引擎 `boot` 读 role 后 `apply` 一次落齐；不登录、不选模式、不重启前置，**无需切换**。'
          '系统后台仍可设置配置/改密码/用高级设置。',
          'AP / WDS 主 `http://172.10.10.241`，WDS 客 `http://172.10.10.242`，掩码恒定 `255.255.252.0`（/22）；'
          '`network.lan.proto=static` 三态全静态；NTP 客户端服务端 `172.10.10.254` / 24h；'
          '**本机不发 DHCP 服务端**，电脑手动设同段 `172.10.10.x/22` 才 ping 得通。'
          '`http://192.168.1.1` 出现「网上营业厅 / 10010」不是本固件页面。', '',
          '### 🔴 三个模式包各自锁定的真值', '',
          '**刷 `ap` / `wds-master` / `wds-client` 哪个包，出厂就是哪个模式**；'
          'SSID、2.4G 开关、WDS、主机名、管理 IP（仅 WDS 客）、STP 由该包的 role 决定；'
          '本机 DHCP 服务端三模式恒关。系统后台不再跨模式切换，改配置仍可保存。', '', MODE_TABLE,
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
          '<details><summary>历史口径、实机诊断与逐项真值（点开看细节；上方速览为现行唯一口径）</summary>', '',
          '### 🔴 刷完看不到界面 / 文件传输？先核这四处（R221-P 实机验收）',
          '',
          '| 现象 | 先核 | 说明 |',
          '|---|---|---|',
          '| 输 IP 不是主题界面 | `ls -l /www/index.html /www/luci-static/ztjm/`、`uci get uhttpd.main.index_page`、`cat /etc/ztjm-release` | 根入口由主题包 `34_ztjm-entry-guard` 单写；**首次刷别勾「保留配置」**，旧 overlay 会覆盖新 rootfs 的 `/www/index.html` 与 `/etc/config/uhttpd` |',
          '| 刷完像没变 / 还是老界面 | U-Boot 救援页确认写进**不用的系统槽**、且已从该槽启动 | 双槽机型另一个槽留退路；没切槽启动等于还在跑旧系统 |',
          '| 没有文件传输 | `http://<管理IP>/cgi-bin/luci/admin/system/filebrowser` | `luci-app-filebrowser` 是 **LuCI 页面**，ZTJM 独立界面不显示 LuCI 菜单；包已编译进镜像，入口不在 ZTJM 首页 |',
          '| 主题包没落地 | mode 轨：`uci get uhttpd.main.index_page`、`wifi status`、`cat /etc/ztjm-release`；仅 suite 合包轨才跑 `ztjm-role boot` | R411 消歧：mode 轨界面/入口/配置全由固件仓编译期固化、产物 rootfs 分轨断言已实证；34 项映射 + S96 开机链回读仅属 suite 合包轨 |',
          '| 入口被旧 overlay 盖回 | `logread \\| grep entry-heal`、`uci get uhttpd.main.index_page` | **R221-Q 已一次性修好**：本仓 `S02nwrt-entry-heal` 每次 boot 从主题包模板恢复 `/www/index.html` 并幂等回正 `index_page`；编译期还会对产物 rootfs 验 8 件 + ztjm-entry 才发版 |',
          '| 无线没起 / 后台密码错 | `wifi status`、`command -v openssl`、`logread \\| grep wifi-heal`、`grep ^root: /etc/shadow` | **R221-X**：`procd init`(~11s) 比 `ath11k` 首个 probe(~33s) 早 20s+，本仓 S97 改为等 `ieee80211` 射频就绪的 60s 有限重试后补 radio 段 + `wifi reload`；`usr/bin/openssl` 与 S97 已是产物 rootfs 硬断言。admin 的 `$1$` hash 经 `openssl passwd -1` 实跑逐字吻合，R411 消歧：mode 轨业务配置由本仓编译期固化、suite 合包轨才由主题包下发 |',
          '| 主/客点测速就出值 | `logread \\| grep iperf3-server`、`/etc/init.d/nwrt-iperf3-server status` | **R221-U**：本仓固化 S99 `iperf3 -s` 服务端，两端刷同款即互为客户/服务端，无需界面设置；`iperf3` 是 CLI 不是插件图标，测速入口在主题包后台「⇅ 测速」；文件传输入口 `cgi-bin/luci/admin/system/filebrowser` |',
          '',
          '🔴 **首次刷机顺序**：先刷 64 位 U-Boot → U-Boot 救援页把**所选模式包**的 `-UBOOT.ubi` '
          '**写进不用的系统槽（UBI 卷，不是 raw .bin）** → 不勾保留配置 → 从该槽启动 → '
          '电脑手动设 `172.10.10.x/22` → 输 `http://172.10.10.241`（WDS 客包用 `.242`）'
          ' **直接进该模式界面，无需切换**。'
          '构建批次 %s · Run `%s` · Release `%s`。' % (a.build_time or '—', a.run_id, a.tag), '',
          '</details>', '',
          '> %s' % DISCLAIMER]
    (rel / 'release-body.md').write_text('\n'.join(M) + '\n', encoding='utf-8')

    # ④ Actions 汇总页（表格里 [⬇ 下载](直链) 可点）
    S = ['## ✅ 固件下载页已生成（一个 Release · %d 机型 × %d 模式 = %d 套 / %d 个直链）'
         % (len(devs), len(modes), len(sets), fw_count), '',
         '- Release tag：`%s` · [下载页 HTML](%s) · [全量校验和](%s)'
         % (a.tag, base + quote('default.html'), base + quote('sha256sums-all.txt')),
         '- 主题包：编译期拉 `latest-release.json` 权威清单（R221 强制最新不回退） · %s' % (a.build_time or ''),
         '- 🔴 R406 命名：`<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-{UBOOT.ubi,SYS.bin}`；不标识大小',
         '- 🔴 R408 用户定调：每次编译都拉 `/releases/latest` 最新主题包、永不锁版本；无线**仅 AX**（HE160/HE40，其它模式不要，四处硬断言）', '',
          '- **系统时间**：开机墙钟由本仓 `S01nwrt-buildtime` 设为本轮编译当天北京时间（精确到分，与上同钟）；主题包 NTP 客户端若可达自行校时。', '',
          '- **R429 闪黄灯**：绿常亮不闪 + 红随真实收发包亮灭 = 红+绿同亮视觉黄；三机型无独立黄灯，开机/插线/建链不闪。', '',
          '- **R428 LED 参考 5.4 备份**：出厂 UCI config led 两段（绿静态/流量 netdev）+ S98 预挂 + hotplug 回填 device_name，有无线收发包才闪黄；开机/插线/建链不闪，零常驻。', '',
          '- **R425 四链收口**：精简（40 个 =y 包、常驻仅 iperf3 服务端）、丝滑（uhttpd 并发调参 + LuCI ccache 缺段即建段）、桥接稳定（按模式 STP 落 netifd）、无线满速（NSS 12.2/ECM/机型 BDF）；主题仓零改动。', '',
          '- **R424 点击卡顿修复**：根因在固件仓 uhttpd 脚本槽位（主题仓前端与 CGI 两仓逐字同一套）；并发由 3 提到 8、单源上限 4、超时 60 降到 15，配合 LuCI ccache，心跳/切页/后台/测速 CGI 不再排队。主题仓零改动。', '',
          '- **R423 5.4.213 备份逐项比对**：`network.lan` 桥参数与按模式 STP 落 netifd、uhttpd 性能/超时/keepalive/ubus_prefix 备份同款显式化、LuCI ccache 开启；QSDK 证书/HTTPS 跳转项反向拒编，界面主题加载与轮询响应更稳更快。', '',
          '- **R422 5.4.213 备份形态**：编译期 `wifi-iface` 改匿名段（主题 CGI 的 `@wifi-iface[N]` 可枚举，界面数值不再全 `--`）+ 固化 `rc.local` 的 `sleep 10`/`wifi up` 开机起无线保险；QSDK 专有项一律不照搬。', '',
          '- **R421 双链实证**：编译期固化 `S50uhttpd` 开机自启 + S02 幂等 enable 兜底（apk 无 postinst）；S97 用 `wifi detect` 回填 radio 的 `option path` 并有限重试 VAP 落地，网页界面与无线一次到位。', '',
          '- **24 小时制 + 同步浏览器时间（R420）**：界面 `fmtClock()` 用 `getHours()`(0-23)+补零，无 AM/PM；时区 `Asia/Shanghai`/`CST-8` 由本仓 profile 固化。系统后台点「同步浏览器时间」→ 本仓 mode 轨 CGI 兜底 `date -s` + `/etc/ztjm/time-browser-synced` 标记 + 停 sysntpd，S01 见标记重启不回灌编译日。', '',
         '| 机型 | 模式包 | 管理 IP | UBOOT 首次刷 | SYS 系统内升级 |', '|---|---|---|---|---|']
    for d, mkey in ((d, m) for d in (devs or ORDER) for m in (modes or MODE_ORDER)):
        def cell(k):
            fs = [f for f in fw if f['dev'] == d and f['mode'] == mkey and f['kind'] == k]
            return '[⬇ 下载](%s)' % fs[0]['url'] if fs else '⚠ 未产出'
        S.append('| %s | `%s` | %s | %s | %s |'
                 % (DEVICES[d][0], mkey, MODE_BY[mkey][3], cell('factory'), cell('sysupgrade')))
    S += ['', '🔴 **刷前必看**：64 位 U-Boot 必须先刷（见仓库 `最新UBOOT-RAX3000Q-VS010X64/`）；'
          '`-UBOOT.ubi` 是 UBI 卷镜像（来源 `factory.ubi`）、写进不用的系统槽，别改扩展名、别勾保留配置；VS010 串口 1.8V。',
          '🔴 **R222-A 现行**：3 机型 × 3 模式 = 9 套、18 份固件；**刷哪个包就是哪个模式，无需切换**。'
          '配置由本仓编译期固化（role / conffile / 模式页签锁定），主题仓现行只有一个合包。'
          'AP / WDS 主 `172.10.10.241/22`、WDS 客 `.242/22`，NTP 客户端 `172.10.10.254`；本机不发 DHCP，电脑手动设同段。'
          '逐项见仓库 `VS010-6.18-配置清单-R179.md` §3.37。']
    (rel / 'step-summary.md').write_text('\n'.join(S) + '\n', encoding='utf-8')

    # ⑤ 机器可读汇总
    (rel / 'download-summary.json').write_text(json.dumps({
        'repo': a.repo, 'run_id': a.run_id, 'tag': a.tag,
        'sys_version': 'OpenWrt 25.12', 'kernel_version': 'Linux 6.18.64', 'nss': '12.2-156 + LOW',
        'generated_at': now, 'build_time': a.build_time,
        'ztjm_version': a.ztjm_version, 'devices': devs, 'modes': modes,
        'device_count': len(devs), 'mode_count': len(modes), 'set_count': len(sets),
        'firmware_count': fw_count,
        'name_scheme': '<机型>-<5.4|6.18>-<AP|W-Z|W-K>-<版本号>-<YYYYMMDDHHmm>-<UBOOT|SYS>.<ubi|bin>',
        'name_note': 'R406：UBOOT=U-Boot救援页(.ubi UBI卷)/SYS=系统内升级(.bin)；时间精确到分；不带大小标识；每机型3模式×2用途=6包',
        'r408_user_policy': '每次编译拉 /releases/latest 最新主题包永不锁版本；无线仅 AX（5G HE160 / 2.4G HE40），其它模式不要；WDS 只开 5G（2.4G 关）/ AP 双频全开',
        'firmware': [{'device': f['dev'], 'mode': f['mode'], 'kind': f['kind'], 'name': f['name'],
                      'size': f['size'], 'sha256': f['sha256'], 'url': f['url']} for f in fw],
    }, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print('[page] ✅ %d 机型 × %d 模式 = %d 套 / %d 直链 / 5 份页面产物 → %s'
          % (len(devs), len(modes), len(sets), fw_count, rel))
    print('[page] 直链样例: %s' % (fw[0]['url'] if fw else '(无产物, 不造假链接)'))


if __name__ == '__main__':
    main()
