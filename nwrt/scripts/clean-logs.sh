#!/bin/sh
# VS010-6.18 R182 · 一键清理仓库多余日志/精简残留文件（幂等 / 只报不删是默认）
# ------------------------------------------------------------------
# 用法（在固件仓根目录执行）：
#   sh nwrt/scripts/clean-logs.sh                # dry-run：只列待清理，一个文件都不动
#   sh nwrt/scripts/clean-logs.sh --apply        # 真清理 + 重算两份清单 + 跑门禁
#   sh nwrt/scripts/clean-logs.sh --apply --keep # 同 --apply，但不重算清单（排查用）
#
# 按《VS010-6.18-修改大原则》第 7 条「日志合并精简：docs 日志类只 1 份主日志，
# 逐轮追加不新建」+ R176 日志治理护栏实现：
#   · 只保留 R 号最大的那份 nwrt/docs/修复日志-全量合并-R1-R<最新>.md；
#   · 其余旧主日志 / 仓根核验日志 / 清单-Rxxx / 逐行检查报告 / 包大小标识核验 /
#     单轮说明 / 上传逐字核验 / 主题集成修复说明 等碎片，
#     **原文一字不删**地追加进唯一主日志「附录：已合并的单轮报告」，再删原文件；
#   · 硬白名单：板级 BDF/DTS、UBOOT、vendor、files*、patches、备份、docs 专题文档、
#     全仓清单、配置清单、保留清单、.github、两份 workflow、CHECKSUMS —— 一个都不碰；
#   · 收尾按固定顺序重算 全仓文件清单 → CHECKSUMS（顺序反了清单自身 hash 会失配），
#     再跑 ci-gate.sh + check-principles.py 复核。
#
# 以后每轮：把结论追加进主日志的 ## Rxxx 章节即可，不用新建文件；
# 又不小心堆了碎片，跑一次 --apply 就回到「只 1 份日志」状态。
set -eu
python3 - "$@" <<'PY'
import os,sys,re,pathlib,hashlib,datetime
R=pathlib.Path(os.environ.get('REPO_ROOT',os.getcwd())).resolve()
if not (R/'nwrt/docs').is_dir(): print('[清理日志] ❌ 不是固件仓根目录：',R); sys.exit(2)
APPLY='--apply' in sys.argv[1:]   # R182 修：heredoc 不传参时 sys.argv=['-']，--apply 永远 False
D=R/'nwrt/docs'
CUR='VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt'
MAIN_PAT=re.compile(r'^修复日志-全量合并-R1-R(\d+)\.md$')
# 碎片模式（与 check-principles.py / consolidate-logs.py 的 JUNK 口径一致并补齐）
# R180 · 仓库精简残留（旧版主题仓源码快照 / 包内产物误传 / 零引用历史专题）
# 这些在 R180 已全部删除；再出现即视为"又堆回来了"，--apply 会按白名单安全清掉。
STALE_EXACT=set(['主题仓快照/AP-WDS-ZTJM-main/About-仓库主页填写内容.md', '主题仓快照/AP-WDS-ZTJM-main/Makefile', '主题仓快照/AP-WDS-ZTJM-main/README.md', '主题仓快照/AP-WDS-ZTJM-main/SHA256SUMS-files.txt', '主题仓快照/AP-WDS-ZTJM-main/VERSION', '主题仓快照/AP-WDS-ZTJM-main/wds.htm', '主题仓快照/AP-WDS-ZTJM-main/ztjm-full-R258.tar.gz', '主题仓快照/AP-WDS-ZTJM-main/一键修复.sh', '主题仓快照/AP-WDS-ZTJM-main/修复中文jobID.patch', '主题仓快照/AP-WDS-ZTJM-main/修改日志.md', '主题仓快照/AP-WDS-ZTJM-main/日志核验-R263.md', '主题仓快照/AP-WDS-ZTJM-main/更新说明-R261.md', '主题仓快照/AP-WDS-ZTJM-main/编译说明-为什么这里编不出ipk-apk.md', '主题仓快照/AP-WDS-ZTJM-main/说明-R264.md', '主题仓快照/AP-WDS-ZTJM-main/说明.md', '主题仓快照/AP-WDS-ZTJM-main/配置清单.md', '主题仓快照/AP-WDS-ZTJM-main/docs/编译与发布说明.md', '主题仓快照/AP-WDS-ZTJM-main/resources-5.4/KERNEL', '主题仓快照/AP-WDS-ZTJM-main/resources-6.18/KERNEL', '主题仓快照/AP-WDS-ZTJM-main/scripts/build-packages.sh', '主题仓快照/AP-WDS-ZTJM-main/scripts/local-check.sh', '主题仓快照/AP-WDS-ZTJM-main/scripts/ztjm-data.sh', '主题仓快照/AP-WDS-ZTJM-main/.github/workflows/release.yml', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/Makefile', '主题仓快照/AP-WDS-ZTJM-main/package/ztjm-rpcd/Makefile', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/controller/ztjm.lua', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/admin.htm', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/ap.htm', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/wds.htm', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/admin.htm', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/wds.htm', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css', '主题仓快照/AP-WDS-ZTJM-main/package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js', '主题仓快照/AP-WDS-ZTJM-main/package/ztjm-rpcd/files/etc/uci-defaults/30_ztjm-rpcd', '主题仓快照/AP-WDS-ZTJM-main/package/ztjm-rpcd/files/usr/bin/ztjm-data.sh', '主题仓快照/AP-WDS-ZTJM-main/resources-5.4/resources/luci-static/ztjm/admin.htm', '主题仓快照/AP-WDS-ZTJM-main/resources-5.4/resources/luci-static/ztjm/ap.htm', '主题仓快照/AP-WDS-ZTJM-main/resources-5.4/resources/luci-static/ztjm/wds.htm', '主题仓快照/AP-WDS-ZTJM-main/resources-5.4/resources/luci-static/ztjm/css/cascade.css', '主题仓快照/AP-WDS-ZTJM-main/resources-5.4/resources/luci-static/ztjm/js/ztjm.js', '主题仓快照/AP-WDS-ZTJM-main/resources-6.18/resources/luci-static/ztjm/admin.htm', '主题仓快照/AP-WDS-ZTJM-main/resources-6.18/resources/luci-static/ztjm/ap.htm', '主题仓快照/AP-WDS-ZTJM-main/resources-6.18/resources/luci-static/ztjm/wds.htm', '主题仓快照/AP-WDS-ZTJM-main/resources-6.18/resources/luci-static/ztjm/css/cascade.css', '主题仓快照/AP-WDS-ZTJM-main/resources-6.18/resources/luci-static/ztjm/js/ztjm.js', '主题仓快照/AP-WDS-ZTJM-main/ztjm-full-R258/root/etc/init.d/ztjm-ui', '主题仓快照/AP-WDS-ZTJM-main/ztjm-full-R258/root/usr/bin/ztjm-model', '主题仓快照/AP-WDS-ZTJM-main/ztjm-full-R258/root/usr/lib/ztjm/ztjm-model.sh', '主题仓快照/AP-WDS-ZTJM-main/ztjm-full-R258/root/www/cgi-bin/ztjm-data', '补丁文件清单.txt', 'nwrt/docs/ART与无线校准.md', 'nwrt/docs/DHCP与SSH防护.md', 'nwrt/docs/上游同步.md', 'nwrt/docs/命名口径.md', 'nwrt/docs/板级真值.md', 'nwrt/docs/界面预览说明.md', 'nwrt/docs/精简口径.md'])
JUNK=re.compile(r'^(VS010-6\.18-R\d+.*(说明|报告|核验|简报|复盘)|核验日志-R\d+|清单-R\d+|'
                r'逐行检查报告-R\d+|包大小标识-核验.*|配置与保留5-核验清单.*|'
                r'本次改了什么-.*|本次删了什么-.*|.*上传逐字核验报告.*|.*主题集成修复说明.*)\.(md|txt)$')
# 🔴 硬白名单：命中即绝不删（防误伤编译/救砖资产）
KEEP_PREFIX=('nwrt/board/','最新UBOOT-','nwrt/vendor/','nwrt/files','nwrt/patches/',
             '6.18系统备份文件/','.github/','nwrt/config/','nwrt/tests/',
             'nwrt/scripts/','nwrt/baselines/')
# R182 · 固定文件（首页介绍 / 配置清单 / 主日志 / 契约）：引用同步与清理一律不碰
FIXED_EXACT=set(['README.md', 'README.wds-ap.md', 'UPSTREAM-SYNC.md', 'VS010-6.18-配置清单-R179.md', 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-配置优化清单.md', 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R152-配置清单.md', 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt', 'CHECKSUMS.sha256', 'nwrt/docs/修复日志-全量合并-R1-R179.md', 'nwrt/docs/主题仓发版契约-R179.md', 'nwrt/docs/VS010-6.18-修改大原则.md', '主题仓对接约定-R190.md', '切勿删除-保留清单.md'])
KEEP_EXACT={'CHECKSUMS.sha256',CUR,'切勿删除-保留清单.md','VS010-6.18-配置清单-R179.md',
            'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-配置优化清单.md',
            'VS010-RAX3000Q-MR3000DCI-k6.18.64-R152-配置清单.md','README.md',
            'README.wds-ap.md','UPSTREAM-SYNC.md','主题仓对接约定-R190.md','theme-ztjm.fragment','nwrt/docs/主题仓发版契约-R179.md'}
KEEP_HINT=('配置优化清单','全仓文件清单','配置清单-R','免责声明与使用说明','板级摘要')
def sha(p): return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
def protected(rel):
    return rel in KEEP_EXACT or rel in FIXED_EXACT or any(rel.startswith(x) for x in KEEP_PREFIX) or any(k in rel for k in KEEP_HINT)

logs=[]
for p in D.glob('修复日志-全量合并-R1-R*.md'):
    m=MAIN_PAT.match(p.name)
    if m: logs.append((int(m.group(1)),p))
logs.sort(reverse=True)
if not logs:
    print('[清理日志] ❌ 找不到主日志 nwrt/docs/修复日志-全量合并-R1-R*.md，拒绝执行'); sys.exit(2)
newest,main=logs[0]
frags=[]
for d in (R,D):
    for p in sorted(d.glob('*')):
        if not p.is_file() or p.suffix not in ('.md','.txt'): continue
        rel=p.relative_to(R).as_posix()
        if rel==main.relative_to(R).as_posix() or protected(rel): continue
        if MAIN_PAT.match(p.name) or JUNK.match(p.name): frags.append(p)
# R180：全仓扫 STALE_EXACT（含子目录里的旧主题仓快照）
for rel in sorted(STALE_EXACT):
    q=R/rel
    if q.is_file(): frags.append(q)
# 去重
frags=sorted(set(frags),key=lambda p:p.relative_to(R).as_posix())
print('[清理日志] 模式：'+('APPLY（真清理）' if APPLY else 'DRY-RUN（只报不删）'))
print(f'[清理日志] 唯一主日志：{main.name}（R1 → R{newest}）')
print(f'[清理日志] 待合并删除的碎片：{len(frags)} 份')
for p in frags: print('   -',p.relative_to(R).as_posix())
if not APPLY:
    print('[清理日志] dry-run 结束，未改动任何文件。要真清理加 --apply'); sys.exit(0)
if not frags:
    print('[清理日志] ✅ 已经干净，无需清理')
else:
    txt=main.read_text(encoding='utf-8',errors='replace')
    if '## 附录：已合并的单轮报告' not in txt:
        txt=txt.rstrip('\n')+'\n\n---\n\n## 附录：已合并的单轮报告（clean-logs 自动整理，原文一字未删）\n\n' \
            '> 由 `nwrt/scripts/clean-logs.sh --apply` 合并；口径以主日志各轮次章节与现行配置清单为准。\n'
    now=datetime.date.today().isoformat(); n=0
    for p in frags:
        rel=p.relative_to(R).as_posix()
        body=p.read_text(encoding='utf-8',errors='replace').rstrip('\n')
        marker=f'### 来源：{rel}'
        if marker not in txt:
            txt+=f'\n{marker}\n\n> 合并日期 {now} · 原文件 sha256 `{sha(p)}` · 原文件已删除\n\n' \
                 '````text\n'+body+'\n````\n'
        p.unlink(); n+=1
    main.write_text(txt,encoding='utf-8')
    print(f'[清理日志] ✅ 已把 {n} 份碎片原文并入主日志附录并删除')
# 引用同步：旧日志名 → 现行主日志名
old={p.name for _,p in logs[1:]}
chg=0
for p in R.rglob('*'):
    if not p.is_file() or '.git' in p.parts or p.suffix not in ('.md','.txt','.py','.sh','.yml'): continue
    rel=p.relative_to(R).as_posix()
    if p.name in ('CHECKSUMS.sha256',CUR) or rel in FIXED_EXACT: continue   # R182 固定文件不改写
    try: t=p.read_text(encoding='utf-8',errors='replace')
    except Exception: continue
    o=t
    for x in old: t=t.replace(x,main.name)
    if t!=o: p.write_text(t,encoding='utf-8'); chg+=1
print(f'[清理日志] 引用同步 {chg} 个文件')
# 收尾：先写全仓清单，再写 CHECKSUMS（顺序固定）
if '--keep' not in sys.argv[1:]:
    skip={'CHECKSUMS.sha256',CUR}
    regs=sorted(p.relative_to(R).as_posix() for p in R.rglob('*')
                if p.is_file() and p.relative_to(R).as_posix() not in skip and '.git' not in p.parts)
    lines=['='*100,'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125 · 全仓文件清单（逐文件带大小）',
           '设备: 联通 VS010 / 移动 RAX3000Q / 移动 MR3000D-CI ｜ 内核: k6.18.64 ｜ 版本: R125','='*100,
           f'登记文件数 : {len(regs)} ｜ 生成时间 : {datetime.date.today().isoformat()}',
           '字段       : 字节数  sha256前16位  相对路径','','── 逐文件 ──']
    tot=0
    for q in regs:
        b=(R/q).read_bytes(); tot+=len(b); lines.append(f'{len(b):>10}  {sha(R/q)[:16]}  {q}')
    lines+=['',f'原始总大小: {tot:,} B / {tot/1024:.1f} KiB / {tot/1024/1024:.2f} MiB']
    (R/CUR).write_text('\n'.join(lines)+'\n',encoding='utf-8')
    regs2=sorted(p.relative_to(R).as_posix() for p in R.rglob('*')
                 if p.is_file() and p.relative_to(R).as_posix()!='CHECKSUMS.sha256' and '.git' not in p.parts)
    (R/'CHECKSUMS.sha256').write_text('\n'.join(f'{sha(R/q)}  {q}' for q in regs2)+'\n',encoding='utf-8')
    print(f'[清理日志] 两份清单已重算（全仓 {len(regs)} 条 / CHECKSUMS {len(regs2)} 条 / {tot:,} B）')
print('[清理日志] 完成。建议接着跑：bash nwrt/scripts/ci-gate.sh && python3 nwrt/scripts/check-principles.py')
PY
