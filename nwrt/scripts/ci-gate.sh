#!/bin/sh
# ═══════════════════════════════════════════════════════════════════
# R78.5 · 编译前秒级门禁（一个文件 / 一条命令 / 一行输出）
#
#   sh nwrt/scripts/ci-gate.sh     →   [ci-gate] ✅ 24/24 PASS（约 5s）
#
# 只查「会让 GitHub 拒跑 / make 挂掉 / 出半残固件」的硬条件。
# 其余文档审计（老仓 1307 行 verify.sh）已归档到 nwrt/archive/legacy/，不进 CI。
# R79：新增 ⑯ 校验 workflow 真身与 nwrt/ 内快照副本 SHA256 一致（防两份不同步）。
#
# ★ #26/#28 的根因：GitHub 对「含 ${{ }} 的 run 块」按
#   「run 字节数 + 每行 10 空格缩进」算表达式长度，上限 21000；
#   报错版 = 20847 + 299×10 = 23837 → 解析阶段直接拒，jobs=0。
#   这条限制发生在 job 启动【之前】，只能在 push 前本地查，CI 里查不到。
# ═══════════════════════════════════════════════════════════════════
set -eu
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
python3 - "$@" <<'PY'
import yaml, pathlib, re, subprocess, shutil, tempfile, os, sys, time, hashlib

ROOT = pathlib.Path.cwd()
WF = ROOT/'.github/workflows/build.yml'
INJ = ROOT/'scripts/ci/inject-rootfs.sh'
F = []
def ck(name, cond, detail=''):
    if cond:
        if VERBOSE: print('  PASS ', name)
    else:
        print('  FAIL ', name, '|', str(detail)[:260].replace('\n',' ')); F.append(name)

VERBOSE = '-v' in sys.argv
t0=time.time()
try:
    src = WF.read_text(); d = yaml.safe_load(src); ck('① build.yml YAML 可解析', bool(d))
except Exception as e:
    print('  FAIL  ① build.yml YAML 可解析 |', e); print('[ci-gate] ❌ 解析失败'); sys.exit(1)

# ── ② 平台隐藏限制 + 每个 run 块语法 ──────────────────────────────
runs=[]; badn=[]; over=[]; big=[]
for jn,j in d['jobs'].items():
    for i,st in enumerate(j.get('steps',[]),1):
        r=st.get('run')
        if not isinstance(r,str): continue
        n=len(r.splitlines()); L=len(r.encode())+10*n       # GitHub 口径：含缩进
        has='${{' in r
        runs.append((L,has,jn,str(st.get('name',''))[:26]))
        if has and L>20000: over.append((L,jn,st.get('name')))
        if L>26000: big.append((L,jn,st.get('name')))
        t=re.sub(r'\$\{\{[^}]*\}\}','X',r)
        if subprocess.run(['bash','-n'],input=t,capture_output=True,text=True).returncode:
            badn.append((jn,i,st.get('name')))
ck('② 全部 run 块 bash -n', not badn, badn)
ck('③ ★ 含 ${{ 的 run 块 < 20000（GitHub 21000 红线）', not over, over)
ck('④ ★ 单 run 块 < 26000（防巨型块回归）', not big, big)
mx=max(runs) if runs else (0,False,'','')
if VERBOSE: print('       最大 run 块 %d B %s %s'%(mx[0],'★' if mx[1] else ' ',mx[3]))
ck('⑤ 外置注入脚本存在且 bash -n', INJ.is_file() and
   subprocess.run(['bash','-n'],input=INJ.read_text(),capture_output=True,text=True).returncode==0)

# ── ⑥ 注入门禁真跑：6 组合 mock（3 机型 × 2 用途），证明配置确实进 rootfs ──
M = pathlib.Path(tempfile.mkdtemp(prefix='nwrt-gate-'))
try:
    # R79：定制层在 nwrt/，mock 目录必须同构（注入脚本读 nwrt/files*）
    (M/'nwrt').mkdir(parents=True, exist_ok=True)
    for n in ['files','files.wds','files.ap','files.vs010','files.rax3000q','files.mr3000d-ci','files.manifest','scripts']:
        s=ROOT/n
        if s.is_dir(): shutil.copytree(s,M/'nwrt'/n)
        elif s.is_file(): (M/'nwrt'/n).parent.mkdir(parents=True,exist_ok=True); shutil.copy2(s,M/'nwrt'/n)
    sh=M/'openwrt/package/base-files/files/etc/shadow'
    sh.parent.mkdir(parents=True,exist_ok=True)
    sh.write_text('root:x:0:0:root:/root:/bin/ash\ndaemon:*:1:1:daemon:/var:/bin/false\n')
    subprocess.run(['git','init','-q'],cwd=M/'openwrt',check=True,capture_output=True)
    subprocess.run(['git','-c','user.email=a@b','-c','user.name=a','commit','-q',
                    '--allow-empty','-m','mock'],cwd=M/'openwrt',check=True,capture_output=True)
    # 34 项镜像回读清单（从 workflow 的「固件内容回读」step 现抓，不另抄一份）
    rr=[x for x in d['jobs']['build']['steps'] if '固件内容回读' in str(x.get('name',''))][0]['run']
    items=re.findall(r"chkg\s+(\S+)\s+'([^']*)'",rr)
    for dev,prof in [('vs010','wds'),('vs010','ap'),('rax3000q','wds'),('rax3000q','ap'),('mr3000d-ci','wds'),('mr3000d-ci','ap')]:
        e=os.environ.copy(); e.update(GITHUB_WORKSPACE=str(M),GITHUB_STEP_SUMMARY=str(M/'sum.md'),
            NWRT_DEVICE=dev,NWRT_PROFILE=prof,NWRT_BUILD_STAMP='20261203')
        r=subprocess.run(['bash',str(M/'nwrt/scripts/ci/inject-rootfs.sh')],cwd=M,env=e,
                         capture_output=True,text=True,timeout=60)
        ck('⑥ 注入门禁真跑 %s/%s'%(dev,prof),r.returncode==0,(r.stdout+r.stderr)[-300:])
        bad=[]
        for rel,needle in items:
            if needle in ('ssid5=WDS-Z','ssid2=AP-WIFI') and (needle=='ssid5=WDS-Z')!=(prof=='wds'): continue
            q=M/'openwrt/files'/rel
            if not q.exists(): bad.append('缺 '+rel)
            elif needle and needle not in q.read_text(errors='ignore'): bad.append(rel+' 缺 '+needle)
        ck('⑦ 镜像回读 %s/%s（workflow chkg %d 项）'%(dev,prof,len(items)),not bad,bad[:5])
finally:
    shutil.rmtree(M,ignore_errors=True)

# ── ⑧ 运行时红线（决定「不卡顿 / 不死机 / 配置在」）─────────────────
def rd(p): return (ROOT/p).read_text(errors='ignore') if (ROOT/p).exists() else ''
frag=rd('config/wds-ap.fragment'); seed=rd('config/common.seed')
seed618=rd('config/flyfish-6.18-nss.seed')
ck('⑧ NSS 12.2-156 + LOW 红线（防长跑 OOM 杀 hostapd）',
   'CONFIG_NSS_FIRMWARE_VERSION_12_2=y' in seed618 and 'CONFIG_NSS_MEM_PROFILE_LOW=y' in seed618
   and 'CONFIG_NSS_FIRMWARE_VERSION_12_2=y' in src)
ck('⑨ 出厂信号优先 149 / HE80 / 20（三份 user.cfg 一致）',
   all(rd(f).count('ch5g=149')==1 and rd(f).count('htmode=HE80')==1 and rd(f).count('txpower=20')==1
       for f in ['files/etc/nwrt/user.cfg','files.wds/etc/nwrt/user.cfg','files.ap/etc/nwrt/user.cfg']))
inits=' '.join(p.read_text(errors='ignore') for p in (ROOT/'files/etc/init.d').glob('*') if p.is_file())
ck('⑩ 零 procd 常驻（12 个 init.d 全一次性）',
   'USE_PROCD=1' not in inits and 'procd_open_instance' not in inits)
# R78.6：OK/INFO 类裸 logger 必须全走 nwrt_qlog（quiet 下不写），只剩 WARN/FAILED
_bad=[]
for p in (ROOT/'files').rglob('*'):
    if p.is_file() and p.stat().st_size<200000 and p.name!='log.sh':
        for i,l in enumerate(p.read_text(errors='ignore').splitlines(),1):
            if 'logger -t' in l and not any(k in l for k in ('FAILED','WARN','ERROR','CRIT')):
                _bad.append(str(p.relative_to(ROOT))+':'+str(i))
ck('⑪ logd 64KB 环形 + quiet + OK/INFO 日志全收敛（logread 只剩异常）',
   "log_size='64'" in inits and "log_type='circular'" in inits
   and (ROOT/'files/etc/nwrt/log-level').read_text().strip()=='quiet'
   and 'etc/nwrt/log.sh' in rd('files.manifest') and not _bad, _bad[:4])
ck('⑫ 状态页 4 秒轮询 + WDS 2.4G 彻底关总闸 + R78.3 功率真下发',
   'setInterval(tick,4000)' in rd('files/www/luci-static/ubnt/nwrt-traffic.js')
   and 'R78.2 WDS 2.4G' in rd('files/usr/sbin/nwrt-apply-mode')
   and 'R78.3 发射功率' in rd('files/usr/sbin/nwrt-apply-config'))
# ★ R78.12：R78.4 日志分级批量替换把 log.sh 引入行插到首行，shebang 被挤到第 3 行
#   → execve ENOEXEC / shell fallback 后 start() 只定义不调用 → S21 没建 br-lan、S23 没补 phy，
#   实机表现「有线无线都不通」。首行必须是合法 rc.common shebang，否则开机脚本集体静默。
_badsb=[str(p.name) for p in (ROOT/'files/etc/init.d').glob('*') if p.is_file()
        and p.read_text(errors='ignore').splitlines()[0].strip() != '#!/bin/sh /etc/rc.common']
ck('⑬ 全部 init.d 首行 = #!/bin/sh /etc/rc.common（防开机脚本集体静默）',
   not _badsb, _badsb)
# ★ R78.13：对照 5.4 老仓「配置注入两次 → 多个 br-lan」，本地真跑 49 checks
#   （manifest 全覆盖 / 无追加式写 UCI / 出厂段唯一 / 4 组合模拟注入 / 界面精简）
_r = subprocess.run([sys.executable, str(ROOT/'scripts/verify-inject-once.py')],
                    capture_output=True, text=True)
ck('⑭ 注入唯一性回归 49 checks（防多个 br-lan / 漏注入）',
   _r.returncode==0, (_r.stdout+_r.stderr)[-300:])
# ★ R78.14：配置注入链路【真跑】——mock uci/wifi + 真实 /bin/sh 跑 nwrt-apply-mode，
#   8 场景（4 组合首启 / 升级保持 / 旧 overlay 污染名 / phy 晚到 / WDS 客户端）
#   逐项回读 UCI 最终值，证明 user.cfg 的 149/HE80/20/WDS-Z 真的进了无线配置，
#   且 .configured 只写一次。静态 grep 抓不到「首启根本没调 apply-config」这类时序 bug。
_r2 = subprocess.run([sys.executable, str(ROOT/'scripts/verify-bootchain.py')],
                     capture_output=True, text=True)
ck('⑮ 配置注入链路真跑 70 checks（首启/升级/污染名/phy晚到/客户端）',
   _r2.returncode==0, (_r2.stdout+_r2.stderr)[-300:])

# ── ⑯ R79 · workflow 真身（GitHub 执行）与 nwrt/ 快照副本（校验脚本读）必须一致 ──
REPO = ROOT.parent
real = REPO/'.github/workflows/build.yml'
snap = ROOT/'.github/workflows/build.yml'
ck('⑯ workflow 真身与 nwrt/ 快照副本逐字节一致（防两份不同步）',
   real.is_file() and snap.is_file() and
   hashlib.sha256(real.read_bytes()).digest() == hashlib.sha256(snap.read_bytes()).digest(),
   '缺文件' if not (real.is_file() and snap.is_file()) else 'SHA256 不一致')
# ── ⑰ R79 · 定制层与上游源码树零路径冲突 ──
conflicts = []
for p in ROOT.rglob('*'):
    if p.is_file():
        rel = p.relative_to(REPO).as_posix()
        if not rel.startswith('nwrt/'): conflicts.append(rel)
ck('⑰ 定制层全在 nwrt/ 命名空间（merge upstream 零冲突）', not conflicts, conflicts[:4])

# ── ⑱ R80 · 大原则落地（ping 提示标红 / 日志唯一 / 配置不重复注入）──
_r3 = subprocess.run([sys.executable, str(ROOT/"scripts/check-principles.py")],
                     capture_output=True, text=True)
ck('⑱ 大原则落地 6 checks（ping 标红/日志合并/首启生效/无重复注入）',
   _r3.returncode==0, (_r3.stdout+_r3.stderr)[-300:])

# ── ⑲ R83/R87 · 上游修复保住 + 三机型一次出 + BDF 已补齐 ──
_up = ROOT/'scripts/check-upstream-fixes.py'
ck('⑲ 上游修复体检脚本存在', _up.is_file())
_y = (REPO/'.github/workflows/build.yml').read_text(encoding='utf-8')
ck('⑲ workflow 编译前真调用 check-upstream-fixes.py', 'check-upstream-fixes.py' in _y)
ck('⑲ both 已放开三机型（6 行 matrix / 无 both 限定）',
   _y.count('device: mr3000d-ci') >= 2 and 'vs010|rax3000q) ;; *) GO=false' not in _y)
_f = (ROOT/'config/wds-ap.fragment').read_text(encoding='utf-8')
ck('⑲ 三机型 DEVICE_PACKAGES 齐（含各自 BDF）',
   all(('DEVICE_'+d+'=') in _f and 'ipq-wifi-'+d in _f
       for d in ('cucc_vs010','cmcc_rax3000q','cmcc_mr3000d-ci')))
_fl87 = (ROOT/'docs/刷机与验收.md').read_text(encoding='utf-8')
ck('⑲ 刷机文档写明 R87 已补齐 BDF 且仍标红 caldata -110 风险',
   'R87 · MR3000D-CI 专用 BDF 已补齐' in _fl87 and
   'board-fallback.sh' in _fl87 and 'ath11k_patch_mac' in _fl87)

# ── ⑳ R84 · 精简 / 上游自动同步 / 首页 README ──
_home = ROOT/'README.home.md'
_readme = REPO/'README.md'
ck('⑳ 根 README 是本仓实际（不是上游 H3C 介绍）',
   _readme.is_file() and 'VS010-6.18' in _readme.read_text(encoding='utf-8')
   and 'H3C Magic NSS：OpenWrt 主线' not in _readme.read_text(encoding='utf-8'))
ck('⑳ README.home.md 副本与根 README 逐字节一致',
   _home.is_file() and _home.read_bytes() == _readme.read_bytes())
ck('⑳ 精简/同步/预检/本地同步 4 脚本齐',
   all((ROOT/'scripts'/n).is_file() for n in
       ('prune-unrelated.sh','sync-files.py','upstream-preflight.sh','sync-upstream.sh')))
_y84 = (REPO/'.github/workflows/build.yml').read_text(encoding='utf-8')
ck('⑳ workflow 编译前真调用 upstream-preflight.sh',
   'upstream-preflight.sh' in _y84 and _y84.find('上游比对与吸收') < _y84.find('- name: Feeds'))
_prune = (ROOT/'scripts/prune-unrelated.sh').read_text(encoding='utf-8')
ck('⑳ 精简脚本保护 qualcommax / generic / 3 个 .config / nwrt',
   all(x in _prune for x in ('qualcommax','generic','common.config','kmods-extra.config','h3c.config','nwrt/')))
_sync = (ROOT/'scripts/sync-files.py').read_text(encoding='utf-8')
ck('⑳ 同步器黑名单含 nwrt/ 与 README.md（不覆盖定制）',
   "'nwrt/'" in _sync and "'README.md'" in _sync and '绝不删' in _sync)
ck('⑳ 大原则文档固化「编译前比对上游」',
   '编译前比对上游' in (ROOT/'docs/VS010-6.18-修改大原则.md').read_text(encoding='utf-8'))

# ── ㉑ R85 · 真瘦身（历史压缩 + 增强精简） ──
_c = ROOT/'scripts/compact-repo.sh'
ck('㉑ 历史压缩脚本存在', _c.is_file())
_cs = _c.read_text(encoding='utf-8') if _c.is_file() else ''
ck('㉑ 压缩脚本默认 dry-run 且需 --yes-i-understand 才动',
   'MODE=dry' in _cs and '--yes-i-understand' in _cs and 'force-with-lease' in _cs)
ck('㉑ 压缩脚本带本地备份 tag', 'backup-pre-compact-' in _cs)
_ps = (ROOT/'scripts/prune-unrelated.sh').read_text(encoding='utf-8')
ck('㉑ 精简脚本有 --deep 资料档且默认不删',
   '--deep' in _ps and 'DEEP=0' in _ps and "nwrt/最新UBOOT-RAX3000Q-VS010X64" in _ps)
ck('㉑ 精简脚本写明「GitHub size 含历史」并指向压缩脚本',
   'GitHub' in _ps and 'compact-repo.sh' in _ps)
_sy = (REPO/'UPSTREAM-SYNC.md').read_text(encoding='utf-8')
ck('㉑ 同步文档写明 296.8MB / 73,488 历史才是大头',
   '296.8' in _sy and '73,488' in _sy and 'compact-repo.sh' in _sy)
ck('㉑ 首页 README 给出瘦身命令',
   'compact-repo.sh' in (REPO/'README.md').read_text(encoding='utf-8'))

# ── ㉒ R86 · 编译树来自上游 checkout，本仓无源码树也能编 ──
_y86 = (REPO/'.github/workflows/build.yml').read_text(encoding='utf-8')
ck('㉒ 第二次 checkout 指向上游 FlyFish-go/H3C-Magic-NSS',
   'repository: FlyFish-go/H3C-Magic-NSS' in _y86 and
   _y86.find('repository: FlyFish-go/H3C-Magic-NSS') > _y86.find('- name: Checkout 本仓'))
ck('㉒ checkout 到 openwrt/ 且 ref 默认 h3c-magic',
   'path: openwrt' in _y86 and "'h3c-magic'" in _y86 and 'fetch-depth: 1' in _y86)
ck('㉒ Assemble .config 三片段存在性早停 + 来自 $CI_DIR',
   _y86.count('$CI_DIR/common.config') >= 1 and
   '上游树缺 $CI_DIR/$f' in _y86)
ck('㉒ PIN 不再写死 1ccf836（改为 40hex 格式校验）',
   "grep -qxF 'PIN_FLYFISH_6_18_NSS=1ccf836" not in _y86 and
   '^[0-9a-f]{40}$' in _y86)
_pf = (ROOT/'scripts/upstream-preflight.sh').read_text(encoding='utf-8')
ck('㉒ preflight 读编译树 HEAD 且不再无条件下载整树',
   'git -C "$TREE" rev-parse HEAD' in _pf and '编译树就是上游最新' in _pf)
_su = (ROOT/'scripts/sync-upstream.sh').read_text(encoding='utf-8')
ck('㉒ sync-upstream 不再把源码写回本仓（无 --tree .）',
   '--tree .' not in _su and '只更新 PIN' in _su)
_sl = ROOT/'scripts/slim-to-custom-layer.sh'
ck('㉒ 纯定制层精简脚本存在且带 workflow 防呆',
   _sl.is_file() and 'repository: FlyFish-go/H3C-Magic-NSS' in _sl.read_text(encoding='utf-8')
   and 'MODE=dry' in _sl.read_text(encoding='utf-8'))
ck('㉒ 文档写明本仓无源码树 / 编译树来自上游',
   '纯定制层' in (REPO/'README.md').read_text(encoding='utf-8') and
   'checkout 上游' in (REPO/'UPSTREAM-SYNC.md').read_text(encoding='utf-8'))

# ── ㉓ R87 · 三机型板级资料：齐全 / 哈希自洽 / BDF 魔数 / 兜底脚本接线 ──
_bd = ROOT/'board'
_ck = (_bd/'CHECKSUMS.sha256').read_text(encoding='utf-8').splitlines() if (_bd/'CHECKSUMS.sha256').is_file() else []
_bad = []
for _line in _ck:
    _h,_rel = _line.split(None,1)
    _f = _bd/_rel.strip()
    if not _f.is_file() or hashlib.sha256(_f.read_bytes()).hexdigest() != _h: _bad.append(_rel.strip())
ck('㉓ board/CHECKSUMS 全自洽', len(_ck)>=16 and not _bad, _bad[:3])
_allbdf = list(_bd.glob('*/bdf/board-*'))
ck('㉓ 三机型 6 份 BDF 齐且魔数正确', len(_allbdf)==6 and
   all(x.read_bytes()[:16]==b'QCA-ATH11K-BOARD' for x in _allbdf), len(_allbdf))
_alldts = list(_bd.glob('*/dts/*.dts'))
ck('㉓ 三机型 3 份 DTS 齐', len(_alldts)==3, len(_alldts))
ck('㉓ MR3000D-CI 两份 BDF = 131188 B 且来源注明官方',
   all((_bd/'cmcc_mr3000d-ci/bdf'/('board-cmcc_mr3000d-ci.'+e)).stat().st_size==131188
       for e in ('ipq5018','qcn6122')) and
   'firmware_qca-wireless' in (_bd/'README.md').read_text(encoding='utf-8'))
_fb = (ROOT/'scripts/board-fallback.sh').read_text(encoding='utf-8')
ck('㉓ 兜底脚本：上游已有不覆盖 / 缺失才 cp / 先自检哈希',
   'sha256sum -c CHECKSUMS.sha256' in _fb and '不覆盖' in _fb and 'cp "$_src" "$_dst"' in _fb)
_pf87 = (ROOT/'scripts/upstream-preflight.sh').read_text(encoding='utf-8')
ck('㉓ preflight 在红线体检之前调用兜底脚本',
   _pf87.find('board-fallback.sh') >= 0 and
   _pf87.find('board-fallback.sh') < _pf87.find('check-upstream-fixes.py'))
ck('㉓ 板级说明写明 BDF≠ART / QCN6122 不改名 / 上游优先',
   all(k in (_bd/'README.md').read_text(encoding='utf-8') for k in ('BDF 补不了','QCN6102','不覆盖')))

# ── ㉔ R88 · 根 CHECKSUMS 防漂移（布局变了必须重算，中间文件不得入库）──
_cs = (REPO/'CHECKSUMS.sha256').read_text(encoding='utf-8').splitlines()
_badcs, _listed = [], set()
for _line in _cs:
    _h, _rel = _line.split(None, 1)
    _rel = _rel.strip(); _listed.add(_rel)
    _f = REPO/_rel
    if not _f.is_file() or hashlib.sha256(_f.read_bytes()).hexdigest() != _h:
        _badcs.append(_rel)
ck('㉔ 根 CHECKSUMS 全自洽（每条路径存在且哈希对）', not _badcs, _badcs[:3])
_allf = {q.relative_to(REPO).as_posix() for q in REPO.rglob('*')
         if q.is_file() and q != (REPO/'CHECKSUMS.sha256') and '.git' not in q.relative_to(REPO).parts}
_orphan = sorted(_allf - _listed)
ck('㉔ 仓内无未登记文件（防中间产物/布局漂移）', not _orphan, _orphan[:3])

print()
if F:
    print('[ci-gate] ❌ %d 项未过：%s'%(len(F),', '.join(F[:6]))); sys.exit(1)
print('[ci-gate] ✅ 24/24 PASS（%.1fs）— 可安全 push + Run workflow'%(time.time()-t0))
PY
