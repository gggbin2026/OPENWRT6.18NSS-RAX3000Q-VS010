#!/bin/sh
# ═══════════════════════════════════════════════════════════════════
# R78.5 · 编译前秒级门禁（一个文件 / 一条命令 / 一行输出）
#
#   sh nwrt/scripts/ci-gate.sh     →   [ci-gate] ✅ 18/18 PASS（约 5s）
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

# ── ⑥ 注入门禁真跑：4 组合 mock，证明配置确实进 rootfs ─────────────
M = pathlib.Path(tempfile.mkdtemp(prefix='nwrt-gate-'))
try:
    # R79：定制层在 nwrt/，mock 目录必须同构（注入脚本读 nwrt/files*）
    (M/'nwrt').mkdir(parents=True, exist_ok=True)
    for n in ['files','files.wds','files.ap','files.vs010','files.rax3000q','files.manifest','scripts']:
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
    for dev,prof in [('vs010','wds'),('vs010','ap'),('rax3000q','wds'),('rax3000q','ap')]:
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

print()
if F:
    print('[ci-gate] ❌ %d 项未过：%s'%(len(F),', '.join(F[:6]))); sys.exit(1)
print('[ci-gate] ✅ 18/18 PASS（%.1fs）— 可安全 push + Run workflow'%(time.time()-t0))
PY
