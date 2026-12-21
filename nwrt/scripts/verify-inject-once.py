#!/usr/bin/env python3
# R78.13 · 注入唯一性回归（对照 5.4 老仓「配置注入两次 → 多个 br-lan」）
#
#   python3 scripts/verify-inject-once.py   →   RESULT: PASS (N checks)
#
# 只查四件事，不碰编译期配置：
#   ① manifest 全覆盖（有没有漏注入）
#   ② 全仓禁止追加式写 UCI / 追加式生成配置（有没有重复注入）
#   ③ 出厂 network 里 br-lan 定义唯一（有没有多个桥）
#   ④ 按真实顺序模拟 4 组合注入，验证每个路径最终只有 1 份、且内容符合 profile
# 另附界面精简与 bridge-netfix 幂等性检查。
import pathlib, re, shutil, sys, tempfile, subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent
F = []
N = [0]
def ck(name, cond, detail=''):
    N[0] += 1
    if cond:
        print('  PASS ', name)
    else:
        print('  FAIL ', name, '|', str(detail)[:240].replace('\n', ' '))
        F.append(name)

# ── ① manifest 全覆盖 ────────────────────────────────────────────
man = [l.strip() for l in (ROOT/'files.manifest').read_text().splitlines()
       if l.strip() and not l.strip().startswith('#')]
actual = [p.relative_to(ROOT/'files').as_posix()
          for p in (ROOT/'files').rglob('*') if p.is_file()]
ck('manifest 有但 files/ 缺（会拷空）', not (set(man)-set(actual)), sorted(set(man)-set(actual)))
ck('files/ 有但 manifest 未登记（★漏注入）', not (set(actual)-set(man)), sorted(set(actual)-set(man)))
ck('manifest 无重复条目', len(man)==len(set(man)), len(man)-len(set(man)))

# ── ② 禁止追加式写配置 ───────────────────────────────────────────
bad_append = []
for p in (ROOT/'files').rglob('*'):
    if not p.is_file(): continue
    for i, l in enumerate(p.read_text(errors='ignore').splitlines(), 1):
        if re.search(r'>>\s*/etc/config/|cat\s+.*>>.*config|uci\s+add\s+network\.', l):
            bad_append.append(f'{p.relative_to(ROOT)}:{i}')
ck('无追加式写 UCI / 无 uci add network（防重复段）', not bad_append, bad_append[:4])
inj = (ROOT/'scripts/ci/inject-rootfs.sh').read_text()
ck('注入脚本只用 install / cp -a / printf >（覆盖，不是 >>）',
   '>> "$GITHUB_STEP_SUMMARY"' in inj and not re.search(r'>>\s*openwrt/files/etc/config', inj))
# R79：兼容老仓（files.$P）与新仓 nwrt/ 命名空间（nwrt/files.$P）两种布局
_ppos = inj.find('cp -a "nwrt/files.$P/."'); _dpos = inj.find('cp -a "nwrt/files.$D/."')
if _ppos < 0:
    _ppos = inj.find('cp -a "files.$P/."'); _dpos = inj.find('cp -a "files.$D/."')
ck('注入脚本按 用途 → 机型 顺序覆盖且顺序固定（R79 双布局兼容）',
   0 <= _ppos < _dpos, (_ppos, _dpos))

# ── ③ 出厂 network 段唯一 ────────────────────────────────────────
for f in ['files/etc/config/network', 'files.ap/etc/config/network']:
    s = (ROOT/f).read_text()
    dev = len(re.findall(r"^\s*config device\b", s, re.M))
    lan = len(re.findall(r"^\s*config interface 'lan'", s, re.M))
    br  = len(re.findall(r"^\s*option name 'br-lan'", s, re.M))
    ck(f'{f}：device/lan/br-lan 各恰好 1 个', (dev, lan, br)==(1,1,1), (dev,lan,br))
bn = (ROOT/'files/etc/init.d/bridge-netfix').read_text()
ck('bridge-netfix 首行仍是合法 shebang', bn.splitlines()[0]=='#!/bin/sh /etc/rc.common')
ck('bridge-netfix 有旧 overlay 段唯一化（DUPSEC）', 'DUPSEC=' in bn and "uci -q delete \"network.$s\"" in bn)
ck('bridge-netfix 端口枚举单循环 + SEEN 显式去重',
   'SEEN=' in bn and bn.count('uci add_list network.br_lan.ports')==1)

# ── ④ 6 组合真实顺序模拟（3 机型 × 2 用途） ─────────────────────────────────────────
# 与 inject-rootfs.sh 一致：manifest 逐文件 → files.$P → files.$D → 编译期 printf
_KEEP = []   # 保持 TemporaryDirectory 引用到脚本结束，避免提前清理
def simulate(profile, device):
    td = tempfile.TemporaryDirectory(prefix='nwrt-inj-')
    _KEEP.append(td)
    out = pathlib.Path(td.name)
    for rel in man:
        src = ROOT/'files'/rel
        dst = out/rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dst)
    for d in (f'files.{profile}', f'files.{device}'):
        src = ROOT/d
        if not src.is_dir(): continue
        for p in src.rglob('*'):
            if p.is_file():
                dst = out/p.relative_to(src)
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(p, dst)
    (out/'etc/nwrt/profile').write_text(profile+'\n')
    (out/'etc/nwrt/cfg-rev').write_text('3\n')
    return out

for prof in ('wds','ap'):
    for dev in ('vs010','rax3000q','mr3000d-ci'):
        tag=f'{dev}/{prof}'
        tree = simulate(prof, dev)
        net = tree/'etc/config/network'
        s = net.read_text()
        ck(f'{tag}: etc/config/network 最终只有 1 份',
           net.is_file() and len(list((tree/'etc/config').glob('network*')))==1)
        ck(f'{tag}: br-lan 定义唯一', s.count("option name 'br-lan'")==1
           and len(re.findall(r"^\s*config device\b",s,re.M))==1)
        # R137：WDS / AP 出厂都是静态（5.4 同款「刷完 .241 能进 WEB」口径）
        ck(f'{tag}: etc/config/network 出厂 proto static',
           ("option proto 'static'" in s) and ("option ipaddr '172.10.10.241'" in s))
        cfg = (tree/'etc/nwrt/user.cfg').read_text()
        ck(f'{tag}: user.cfg lan_proto=static', ('lan_proto=static' in cfg))
        sysc = (tree/'etc/config/system').read_text()
        ck(f'{tag}: 机型覆盖未丢 zonename / log_size',
           "zonename 'Asia/Shanghai'" in sysc and "log_size '64'" in sysc)
        htm = (tree/'usr/lib/lua/luci/view/admin_nwrt/setup.htm').read_text()
        other = 'AP 接入点' if prof=='wds' else 'WDS 网桥'
        ck(f'{tag}: 界面不含另一模式文案', f'常用设置 · {other}固件' not in htm)
        ck(f'{tag}: 只读工具区已删', '只读工具</div>' not in htm and 'data-act="rf"' not in htm)
        ck(f'{tag}: nwOut 仍在（保存回执不空指针）', 'id="nwOut"' in htm)
        ck(f'{tag}: 流量卡 MB/s 仍在', 'data-nwrt-traffic' in htm)

        # R138 · 按真实编译期动作把模拟产物单模式化，验证 AP/WDS 各自没有对方界面
        #   subprocess 而不是 importlib：不生成 __pycache__/*.pyc（门禁 ㉔ / 护栏 ⑱ 判红）
        _ui = tree/'www/index.html'
        _r = subprocess.run([sys.executable, str(ROOT/'scripts/ci/inject-ui-profile.py'),
                             prof, str(_ui)], capture_output=True, text=True)
        ck(f'{tag}: R138 单模式化脚本正常退出', _r.returncode==0, (_r.stdout+_r.stderr)[-200:])
        _s = _ui.read_text(encoding='utf-8')
        ck(f'{tag}: R138 块标记已清理 + meta 烤死 {prof}',
           '<!-- R138:' not in _s and f'content="{prof}"' in _s)
        ck(f'{tag}: R138 保留高级后台互访入口', '高级设置（OpenWrt 后台）' in _s)
        _forbid = ('WDS 桥接链路','WDS 网桥','WDS/AP','WDS 角色','5G 4addr 回程') if prof=='ap' \
                  else ('AP 接入点','双频统一 SSID','AP 固件','已关联终端 · 射频信号')
        ck(f'{tag}: R138 产物零对方界面文案', not any(k in _s for k in _forbid),
           [k for k in _forbid if k in _s])
        ck(f'{tag}: R138 两时钟字段进 /etc/config/system',
           "option clock_hourcycle 'h23'" in sysc and "option clock_timestyle '1'" in sysc)
        # R139 · 四份视图单模式化与单位口径（模拟产物里直接回读）
        _st = (tree/'usr/lib/lua/luci/view/admin_nwrt/status.htm').read_text(encoding='utf-8')
        _ov = (tree/'usr/lib/lua/luci/view/admin_nwrt/overview.htm').read_text(encoding='utf-8')
        _su = (tree/'usr/lib/lua/luci/view/admin_nwrt/setup.htm').read_text(encoding='utf-8')
        _want = 'AP 接入点' if prof=='ap' else 'WDS 网桥'
        ck(f'{tag}: R139 四视图品牌按 profile 单模式化',
           '<%=nwname%> · UBNT' in _st and '<%=nwname%> · UBNT' in _ov
           and f'aria-label="{_want} 界面导航"' in _su
           and 'WDS/AP · UBNT' not in _su)
        ck(f'{tag}: R139 速率/内存/端口单位口径一致',
           '/dt/1000000' in (tree/'www/luci-static/ubnt/nwrt-traffic.js').read_text(encoding='utf-8')
           and 'v=(n-o)/t/1000000' in (tree/'www/cgi-bin/nwrt-state').read_text(encoding='utf-8')
           and 'string.format("%.1f MiB", n / 1024)' in _st
           and '状态不可测' in (tree/'www/luci-static/ubnt/nwrt-port-status.js').read_text(encoding='utf-8'))
        # R140 · 界面分家（AP 简 / WDS 繁）+ 互通 + 网口实际速率/<1G 红/已连接
        _u = (tree/'www/index.html').read_text(encoding='utf-8')
        ck(f'{tag}: R140 编译期裁块干净 + 两边界面复杂度分家',
           '<!-- R140:' not in _u and '/* R140:' not in _u
           and (('lc-sta-simple' in _u and 'lc-sta-body' not in _u
                 and '③ 速率 · 双向协商 + 吞吐' not in _u) if prof=='ap'
                else ('lc-sta-body' in _u and 'lc-sta-simple' not in _u
                      and '③ 速率 · 双向协商 + 吞吐' in _u)))
        ck(f'{tag}: R140 网口实际速率 + 低于 1G 标红 + 已连接',
           '.port-rate.slow' in _u and "sp<1000?'slow':'ok'" in _u
           and '<span class="tag t-ok">已连接</span>' in _u
           and '状态不可测' in _u and '低于 1G 标红' in _u
           and '.nw-rate-slow' in (tree/'usr/lib/lua/luci/view/admin_nwrt/overview.htm').read_text(encoding='utf-8')
           and 'nw-port-slow' in (tree/'www/luci-static/ubnt/nwrt-port-status.js').read_text(encoding='utf-8'))
        ck(f'{tag}: R140 与高级后台双向互通',
           'class="adv" href="/cgi-bin/luci/"' in _u
           and '🔧 在高级设置里改' in _u
           and '运行界面 ↔ 高级后台双向互通' in _u
           and '运行界面 ↔ 高级后台互通' in _st
           and '↩ 返回运行界面' in _st)
        # R141 · 三界面都要低于 1G 提示 + 已连接恒绿（红只给速率数值）
        _ov141 = (tree/'usr/lib/lua/luci/view/admin_nwrt/overview.htm').read_text(encoding='utf-8')
        _pj141 = (tree/'www/luci-static/ubnt/nwrt-port-status.js').read_text(encoding='utf-8')
        _cs141 = (tree/'www/luci-static/ubnt/ubnt-dark.css').read_text(encoding='utf-8')
        ck(f'{tag}: R141 三界面「低于 1G」提示齐 + 已连接恒绿',
           all(k in _u for k in ('port-slow-alert','低于 1G 提示','已连接恒绿',
                                 '<span class="tag t-ok">已连接</span>'))
           and all(k in _ov141 for k in ('nw-slow-note','.nw-rate-slow','已连接恒绿','低于 1G 提示'))
           and all(k in _pj141 for k in ('nw-port-slow-alert','nw-port-slow-note','已连接状态恒绿'))
           and 'nw-port-slow-alert' in _cs141
           and '.nw-port.slow{' not in _ov141)
        ck(f'{tag}: R141 速率红与已连接绿分离',
           "sp<1000?'slow':'ok'" in _u and "if(sp<1000) _slow.push" in _u
           and '_pa.className=_slow.length?' in _u
           and 'el.className=st.cls;' in _pj141
           and 'class="nw-port-slow"' in _pj141
           and 'local slow_txt = table.concat(slow_list' in _ov141)
        ck(f'{tag}: R139 窄屏让位回归已修 + 幂等标记升级',
           'R139-UI-PASS' in (tree/'www/luci-static/ubnt/ubnt-dark.css').read_text(encoding='utf-8')
           and "NEWMARK='R139-UI-PASS'" in (tree/'usr/sbin/nwrt-theme-fix').read_text(encoding='utf-8'))

# ── ⑤ 运行状态页精简 ─────────────────────────────────────────────
st = (ROOT/'files/usr/lib/lua/luci/view/admin_nwrt/status.htm').read_text()
ck('运行状态页删掉射频 phy / 接口 / LED / rc.d 自启四行',
   all(k not in st for k in ['{"射频 phy"','{"接口"','{"LED"','{"rc.d 自启"']))
ck('运行状态页保留 MemAvailable / NSS 固件 / 流量卡',
   '{"MemAvailable"' in st and '{"NSS 固件"' in st and 'data-nwrt-traffic' in st)

print()
if F:
    print(f'RESULT: FAIL ({len(F)}/{N[0]} 项): '+', '.join(F[:5])); sys.exit(1)
print(f'RESULT: PASS ({N[0]} checks) — 注入唯一性 + 界面精简全部通过')
sys.exit(0)
