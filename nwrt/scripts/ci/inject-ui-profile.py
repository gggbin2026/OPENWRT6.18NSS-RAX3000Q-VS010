#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""R138/R140 · 编译期把 /www/index.html 单模式化（AP 简 / WDS 繁，各自没有对方的界面）
用法: inject-ui-profile.py <ap|wds> <index.html 路径>
只由 scripts/ci/inject-rootfs.sh 在 rootfs 合并完成后调用；仓库侧源文件保持
「双模式母版 + R138 块标记」，便于 verify-inject-once.py 用同一个脚本做模拟断言。
🔴 不动 ucode *.ut、不写 UCI、不新增常驻/定时器；只改静态 HTML 文本与可见块。
"""
import sys, re, pathlib

P = sys.argv[1] if len(sys.argv) > 1 else 'ap'
if P not in ('ap', 'wds'):
    print('::error::R138 profile 只能是 ap / wds'); sys.exit(1)
F = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else 'openwrt/files/www/index.html')
s = F.read_text(encoding='utf-8')
orig_len = len(s)

# ─────────── ① 按 profile 做「全局可见文本单模式化」 ───────────
# 精确短语替换：静态 HTML 与 JS 字面量一起改，故产物里连 JS 都不再含对方界面文案。
# 绝不替换单个 "AP" / "WDS" 字符（会破坏 CSS class / 变量名）。
COMMON = [
    # (母版文本, AP 产物, WDS 产物)
    # R145 · 编译期只定固件身份；「WDS 主 / WDS 客户端」是运行时 role 真值，
    #   由 nwrt-state 的 mode_label 在页面加载时覆盖 title/brand，不烤死在产物里。
    ('<title>WDS/AP · UBNT</title>', '<title>AP 接入点 · UBNT</title>', '<title>WDS 网桥 · UBNT</title>'),
    ('<div class="brand">WDS/AP <em>· UBNT</em></div>',
     '<div class="brand">AP 接入点 <em>· UBNT</em></div>',
     '<div class="brand">WDS 网桥 <em>· UBNT</em></div>'),
    ('<div class="side-foot">WDS / AP · UBNT<br>深色 · 左手边菜单</div>',
     '<div class="side-foot">AP 接入点 · UBNT<br>深色 · 左手边菜单</div>',
     '<div class="side-foot">WDS 网桥 · UBNT<br>深色 · 左手边菜单</div>'),
    ('<h1 id="title">WDS 网桥</h1><span class="sub" id="subtitle">5G 4addr 回程 · 2.4G 关闭</span>',
     '<h1 id="title">AP 接入点</h1><span class="sub" id="subtitle">双频统一 SSID · 静态管理地址</span>',
     '<h1 id="title">WDS 网桥</h1><span class="sub" id="subtitle">5G 4addr 回程 · 2.4G 关闭</span>'),
    ('<div class="k-note">AP = 上级 DHCP 租约 / 无 DHCP 回落 .241；WDS = 静态 .241/22</div>',
     '<div class="k-note">出厂静态 172.10.10.241/22 · 可切自动获取（DHCP）</div>',
     '<div class="k-note">静态管理地址 172.10.10.241/22（主端 / 客户端由角色定）</div>'),
    ('<!-- 右列：本机网络（只显示内网 IP 口径）+ RF LINK + WDS 链路 -->',
     '<!-- 右列：本机网络 + 射频 / 终端 -->', '<!-- 右列：本机网络 + WDS 桥接链路 -->'),
    ('上方高亮的「本机内网 IP」就是 <b>br-lan 的实时内网地址</b>，由 CGI 每 6 秒回读：AP 拿到上级 DHCP 租约就显示租约地址（如 192.168.18.97），上级没 DHCP 就显示回落 172.10.10.241；WDS 显示静态 172.10.10.241/22。<br>',
     '上方高亮的「本机内网 IP」就是 <b>br-lan 的实时内网地址</b>，由 CGI 每 6 秒回读：出厂静态 172.10.10.241/22；在设置页切「自动获取（DHCP）」且上级有 DHCP 时显示租约地址，上级没有 DHCP 时保持 .241/22 回落。<br>',
     '上方高亮的「本机内网 IP」就是 <b>br-lan 的实时内网地址</b>，由 CGI 每 6 秒回读：WDS 主端静态 172.10.10.241/22，客户端静态 172.10.10.242/22。<br>'),
    ('🔴 本机是纯二层网桥 / AP，', '🔴 本机是纯二层 AP，', '🔴 本机是纯二层 WDS 网桥，'),
    ('<!-- R118 · WDS 桥接链路大卡（合并原 RF LINK + 5G WDS 链路，按已确认布局图） -->',
     '<!-- R118 · 射频 / 已关联终端大卡 -->', '<!-- R118 · WDS 桥接链路大卡 -->'),
    ('<h2><span id="rf-title">WDS 桥接链路</span>',
     '<h2><span id="rf-title">无线连接用户 · 射频信号</span>',
     '<h2><span id="rf-title">WDS 桥接链路</span>'),
    ('<div class="lc-empty" id="lc-sta-empty">未建立 · 无已关联客户端；客户端那台点「搜索周边 WDS 主端」→ 选用 → 自动跟信道 → 保存</div>',
     '<div class="lc-empty" id="lc-sta-empty">暂无无线连接用户 · 终端连上本 AP 后自动列出</div>',
     '<div class="lc-empty" id="lc-sta-empty">未建立 · 无已关联客户端；客户端那台点「搜索周边 WDS 主端」→ 选用 → 自动跟信道 → 保存</div>'),
    ('⑤ 已关联客户端 · 逐个列出', '⑤ 已关联终端 · 逐个列出', '⑤ 已关联客户端 · 逐个列出'),
    ('<div class="gt">📶 2.4G 射频（AP 可用）', '<div class="gt">📶 2.4G 射频（AP 可用）', '<div class="gt">📶 2.4G 射频（WDS 恒关）'),
    ('<span id="f-2g-en-t" class="tag t-ok">AP 双频 · 已启用</span>',
     '<span id="f-2g-en-t" class="tag t-ok">AP 双频 · 已启用</span>',
     '<span id="f-2g-en-t" class="tag t-ok">WDS 口径恒关</span>'),
    ('<div class="gnote" id="f-2g-note">AP 固件：2.4G / 5G 可共用同一 SSID 与密码；HE40 = 40 MHz，干扰大时改 HE20。</div>',
     '<div class="gnote" id="f-2g-note">AP 固件：2.4G / 5G 可共用同一 SSID 与密码；HE40 = 40 MHz，干扰大时改 HE20。</div>',
     '<div class="gnote" id="f-2g-note">WDS 固件按口径只用 5G 做回程，2.4G 恒关（不是故障）。</div>'),
    ('      WDS 固件 2.4G 恒关（分组置灰，不是故障），管理地址静态 <b>172.10.10.241/22</b>；AP 固件 2.4G 可设信道 / <b>频宽 HE20·HE40</b> / SSID / 密码。<br>',
     '      AP 固件 2.4G / 5G 可设信道 / <b>频宽 HE20·HE40</b> / SSID / 密码；出厂静态管理地址 <b>172.10.10.241/22</b>。<br>',
     '      WDS 固件 2.4G 恒关（分组置灰，不是故障），管理地址静态 <b>172.10.10.241/22</b>。<br>'),
    ('      🔴 <b>AP 本机不开 DHCP 服务端、也不写固定 IP</b>：LAN 是 DHCP 客户端由上级分配；<b>上级没有 DHCP 时开机即自动回落 172.10.10.241/22</b>，保证刷完就能进设置页（拿到租约后自动撤回落）。多台 AP 同时无 DHCP 会都回落 .241，请接 DHCP 或逐台改不同末段。改完立即由 <b>nwrt-apply-config</b> 下发，无需重启。',
     '      🔴 <b>AP 本机不开 DHCP 服务端</b>：LAN 出厂静态 172.10.10.241/22（R137 根治刷完没 IP 进不去 WEB）；可在设置页切「自动获取（DHCP）」，由上级分配且有多台免冲突能力，S28 / hotplug / S99 三层回落守护照旧。多台同交换机时请逐台改不同「管理 IP」。改完立即由 <b>nwrt-apply-config</b> 下发，无需重启。',
     '      🔴 <b>WDS 本机不开 DHCP 服务端</b>：主端 .241 / 客户端 .242，掩码 /22 恒静态；切角色由 <b>nwrt-apply-config</b> 下发，无需重启。'),
    ('  WDS/AP（仿 UBNT）· 6.18NSS',
     '  AP 接入点（仿 UBNT）· 6.18NSS', '  WDS 网桥（仿 UBNT）· 6.18NSS'),
    # JS 里的双模式字面量：统一成本方，避免产物里残留对方界面文案
    ("wds?'WDS 网桥':'AP 接入点'", "wds?'AP 接入点':'AP 接入点'", "wds?'WDS 网桥':'WDS 网桥'"),
    ("wds?'5G 4addr 回程 · 2.4G 关闭':'双频统一 SSID · LAN 自动获取'",
     "wds?'双频统一 SSID · 静态管理地址':'双频统一 SSID · 静态管理地址'",
     "wds?'5G 4addr 回程 · 2.4G 关闭':'5G 4addr 回程 · 2.4G 关闭'"),
    ("wds?'WDS 口径恒关（不可改）':'AP 双频 · 已启用'",
     "wds?'AP 双频 · 已启用':'AP 双频 · 已启用'", "wds?'WDS 口径恒关（不可改）':'WDS 口径恒关（不可改）'"),
    ("      ? 'WDS 固件按口径只用 5G 做回程，2.4G 恒关（不是故障）。AP 固件才开放 2.4G 信道 / 频宽 / SSID / 密码。'",
     "      ? 'AP 固件：2.4G / 5G 可共用同一 SSID 与密码；HE40 = 40 MHz，干扰大时改 HE20。'",
     "      ? 'WDS 固件按口径只用 5G 做回程，2.4G 恒关（不是故障）。'"),
    ("  : 'AP 固件：2.4G / 5G 可共用同一 SSID 与密码；HE40 = 40 MHz，干扰大时改 HE20。';",
     "  : 'AP 固件：2.4G / 5G 可共用同一 SSID 与密码；HE40 = 40 MHz，干扰大时改 HE20。';",
     "  : 'WDS 固件按口径只用 5G 做回程，2.4G 恒关（不是故障）。';"),
    ("wds?'WDS 桥接链路':'无线连接用户 · 射频信号'",
     "wds?'无线连接用户 · 射频信号':'无线连接用户 · 射频信号'",
     "wds?'WDS 桥接链路':'WDS 桥接链路'"),
    ("wds?'无线链路 · RF LINK':'无线连接用户 · 射频信号'",
     "wds?'无线连接用户 · 射频信号':'无线连接用户 · 射频信号'",
     "wds?'无线链路 · RF LINK':'无线链路 · RF LINK'"),
    ("wds?'对端 MAC / 空闲':'终端 MAC / 空闲'",
     "wds?'终端 MAC / 空闲':'终端 MAC / 空闲'", "wds?'对端 MAC / 空闲':'对端 MAC / 空闲'"),
    ("D.link_24g||'WDS 已关闭'", "D.link_24g||'2.4G 已启用'", "D.link_24g||'WDS 已关闭'"),
    # R148 · 无线模式真值由 nwrt-state 的 radio_mode_label 下发，产物里不再拼 4addr WDS
    ("set('r1-mode',D.radio_mode_label||'接入点AP');",
     "set('r1-mode',D.radio_mode_label||'接入点AP');",
     "set('r1-mode',D.radio_mode_label||'—');"),
    # R152 · 扫码切角色时同步联动 .242；AP 值不含「WDS 客户端」字面（AP_FORBID）
    ("    tip.textContent='已自动切为 WDS 客户端并跟随主端信道 '+ch+'，管理 IP 已联动 172.10.10.242；请填对端密码再点保存';",
     "    tip.textContent='已跟随主端信道 '+ch+'；请填对端密码再点保存';",
     "    tip.textContent='已自动切为 WDS 客户端并跟随主端信道 '+ch+'，管理 IP 已联动 172.10.10.242；请填对端密码再点保存';"),
    # R138 · 连可见注释也单模式化，编译期 shell 断言不会被历史叙述误伤
    ("  // ── R111 · RF LINK / WDS 链路卡（复用现有 4s tick，零新增定时器）──",
     "  // ── R111 · 射频 / 终端链路卡（复用现有 4s tick，零新增定时器）──",
     "  // ── R111 · RF LINK / WDS 链路卡（复用现有 4s tick，零新增定时器）──"),
    ("  // ── R118 · WDS 桥接链路大卡（复用现有 6s tick，零新增定时器）────────",
     "  // ── R118 · 射频 / 终端大卡（复用现有 6s tick，零新增定时器）────────",
     "  // ── R118 · WDS 桥接链路大卡（复用现有 6s tick，零新增定时器）────────"),
    ("  $('card-wds').style.display=wds?'':'none';",
     "  $('card-wds').style.display='';", "  $('card-wds').style.display=wds?'':'none';"),
    ("? 'WDS 固件按口径只用 5G 做回程，2.4G 恒关（不是故障）。'",
     "? 'AP 固件 2.4G / 5G 共用同一个 SSID 与密码。'",
     "? 'WDS 固件按口径只用 5G 做回程，2.4G 恒关（不是故障）。'"),
    ("    : 'AP 固件 2.4G / 5G 共用同一个 SSID 与密码。';",
     "    : 'AP 固件 2.4G / 5G 共用同一个 SSID 与密码。';",
     "    : 'WDS 固件按口径只用 5G 做回程，2.4G 恒关（不是故障）。';"),
    ("'<b>上级主端</b> ← 5G 4addr → <b>本机 WDS-Z</b> → br-lan → <b>4 个 RJ45 / 5G</b><br>纯二层，无 NAT、无 DHCP 服务端、无 IPv6 委派'",
     "'<b>上级网络</b> → br-lan → <b>本机 AP</b> ⇢ 2.4G / 5G 终端<br>纯二层，静态管理地址，无 DHCP 服务端'",
     "'<b>上级主端</b> ← 5G 4addr → <b>本机 WDS-Z</b> → br-lan → <b>4 个 RJ45 / 5G</b><br>纯二层，无 NAT、无 DHCP 服务端、无 IPv6 委派'"),
    ("'<b>上级网络</b> → br-lan → <b>本机 AP</b> ⇢ 2.4G / 5G 终端<br>纯二层，LAN 自动获取地址，无 DHCP 服务端'",
     "'<b>上级网络</b> → br-lan → <b>本机 AP</b> ⇢ 2.4G / 5G 终端<br>纯二层，静态管理地址，无 DHCP 服务端'",
     "'<b>上级主端</b> ← 5G 4addr → <b>本机 WDS-Z</b> → br-lan → <b>4 个 RJ45 / 5G</b><br>纯二层，无 NAT、无 DHCP 服务端、无 IPv6 委派'"),
]
idx = 1 if P == 'ap' else 2
for old, a, w in COMMON:
    new = a if P == 'ap' else w
    if old not in s:
        print('::warning::R138 母版文案未命中（可忽略）:', old[:60])
        continue
    s = s.replace(old, new)

# ─────────── ② 按 profile 裁掉「对方专属界面块」 ───────────
# 块标记写在母版里：<!-- R138:WDS_ONLY --> ... <!-- R138:/WDS_ONLY -->
other = 'WDS_ONLY' if P == 'ap' else 'AP_ONLY'
mine  = 'AP_ONLY'  if P == 'ap' else 'WDS_ONLY'
pat = r'<!-- R138:' + other + r' -->[\s\S]*?<!-- R138:/' + other + r' -->\n?'
s, n = re.subn(pat, '', s)
print(f'[R138] 裁掉 {other} 块 {n} 处')
s = s.replace('<!-- R138:' + mine + ' -->', '').replace('<!-- R138:/' + mine + ' -->', '')

# ─────────── ②-bis R140 · AP 简 / WDS 繁（裁复杂度块，不只改文案）───────────
#   WDS_FULL 包住 WDS 专属的 6 段链路诊断 + 多客户端大表；AP_SIMPLE 是 AP 的 4 列简表。
#   同标记可出现多段，用非贪婪逐段裁；产物里连注释标记也清干净。
_other140 = 'WDS_FULL' if P == 'ap' else 'AP_SIMPLE'
_mine140  = 'AP_SIMPLE' if P == 'ap' else 'WDS_FULL'
_p140 = r'<!-- R140:' + _other140 + r' -->[\s\S]*?<!-- R140:/' + _other140 + r' -->\n?'
s, _n140 = re.subn(_p140, '', s)
# JS 里的同名块用 /* */ 标记（不能塞 HTML 注释进 <script>），与 HTML 块一起裁/留
_p140js = r'/\* R140:' + _other140 + r' \*/[\s\S]*?/\* R140:/' + _other140 + r' \*/\n?'
s, _n140js = re.subn(_p140js, '', s)
print(f'[R140] 裁掉 {_other140} 块 HTML {_n140} 处 / JS {_n140js} 处（AP 简 / WDS 繁）')
s = s.replace('<!-- R140:' + _mine140 + ' -->', '').replace('<!-- R140:/' + _mine140 + ' -->', '')
s = s.replace('/* R140:' + _mine140 + ' */', '').replace('/* R140:/' + _mine140 + ' */', '')

# ─────────── ③ 烤死 profile meta（与 inject-rootfs.sh 的 sed 幂等） ───────────
s = re.sub(r'<meta name="nwrt-profile" content="[^"]*">',
           '<meta name="nwrt-profile" content="' + P + '">', s, count=1)

# ─────────── ④ 产物自检（编译期硬断言，失败停编） ───────────
AP_FORBID = ['WDS 桥接链路', 'WDS 网桥', 'WDS/AP', '5G 4addr 回程', 'WDS 固件',
             'WDS-Z', '4addr WDS', '已关联客户端', 'WDS 角色', '搜索周边 WDS 主端',
             '对端 BSSID', 'WDS 客户端', 'AP + 4addr',
             # R140 · WDS 复杂诊断块在 AP 产物里一块都不许留
             '① 链路身份', '信号 RSSI / 均值', '协商速率明细', '实际吞吐（真实）',
             '⑤ 已关联客户端', '频宽（iw info 实测）', '⑤ 多客户端逐个列出']
WDS_FORBID = ['AP 接入点', '接入点AP', '双频统一 SSID', 'AP 固件', '已关联终端 · 射频信号',
              'AP 双频', '本机 AP', 'LAN 自动获取', 'AP 本机不开 DHCP',
              # R140 · AP 简表不进 WDS 产物
              '已关联终端（简要）', '无线连接用户', 'lc-sta-simple']
# 只看可见内容（去掉 HTML 注释 / JS 块注释），历史叙述注释不算「对方的界面」
visible = re.sub(r'<!--[\s\S]*?-->', '', s)
visible = re.sub(r'/\*[\s\S]*?\*/', '', visible)
visible = re.sub(r'//[^\n]*', '', visible)
bad = [k for k in (AP_FORBID if P == 'ap' else WDS_FORBID) if k in visible]
if bad:
    print('::error::R138 单模式化后仍含对方界面文案:', bad); sys.exit(1)
for must in ['高级设置（OpenWrt 后台）', 'nwrt-profile" content="' + P + '"',
             # R140 · 两个界面都要有实际速率 + 低于 1G 标红 + 与高级后台互访
             '.port-rate.slow', '低于 1G 标红', 'status 不可测' if False else '状态不可测',
             '🔧 在高级设置里改',
             # R141 · 三界面提示条 + 已连接恒绿（产物级自检）
             'port-slow-alert', '低于 1G 提示', '已连接恒绿']:
    if must not in s:
        print('::error::R138 缺互访入口 / profile meta:', must); sys.exit(1)
if '<!-- R138:' in s or '<!-- R140:' in s or '/* R140:' in s:
    print('::error::R138/R140 块标记未清理干净'); sys.exit(1)
if P == 'ap' and 'lc-sta-simple' not in s:
    print('::error::R140 AP 简表被误裁'); sys.exit(1)
if P == 'wds' and 'lc-sta-body' not in s:
    print('::error::R140 WDS 多客户端大表被误裁'); sys.exit(1)
F.write_text(s, encoding='utf-8')
print(f'[R138] UI 单模式化 OK profile={P} 母版 {orig_len}B → 产物 {len(s)}B')
