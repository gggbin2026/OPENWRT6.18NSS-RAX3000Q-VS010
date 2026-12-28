#!/usr/bin/env python3
# R221 · 大原则落地检查（独立脚本，ci-gate 调用一次）
# 🔴 R204 勘误（保留口径）：原版读 nwrt/files* / files.ap / files.wds 做历史护栏素材断言，
#   R183/R191 起编译链零引用、不进固件；R221 用户定调「清空旧主题安装文件」后
#   nwrt/files/ 与 nwrt/vendor/ztjm-theme/ 已整体删除，原版会 FileNotFoundError。
#   现改为只核【现行真值】：唯一日志 / 旧安装文件已清空 / 装机唯一来源 /
#   每次编译强制最新 / publish 修复 / 命名与门禁一致。勿拿本文件断言当旧固件口径。
import pathlib, re, sys, hashlib
R = pathlib.Path(__file__).resolve().parent.parent   # nwrt/
REPO = R.parent
F = []
def ck(name, ok, extra=""):
    print(("  PASS  " if ok else "  FAIL  ") + name + (("  " + extra) if extra and not ok else ""))
    if not ok: F.append(name)
def rd(p): return p.read_text(encoding="utf-8", errors="replace")
y = rd(REPO/'.github/workflows/build.yml')
cur = rd(REPO/'VS010-6.18-配置清单-R179.md')
main = rd(R/'docs/修复日志-全量合并-R1-R179.md')
readme = rd(REPO/'README.md')
gate = rd(REPO/'ci-gate.sh')
page = rd(R/'scripts/ci/make-release-page.py')

logs = sorted(REPO.glob('*修复日志*.md')) + sorted((R/'docs').glob('*修复日志*.md'))
logs = [p for p in dict.fromkeys(logs)]
_junk = [p.name for p in REPO.glob('*.md') if re.match(r'R\d+[-_]', p.name)]
_pyc = list(REPO.rglob('*.pyc')) + [p for p in REPO.rglob('__pycache__') if p.is_dir()]
_lists = sorted(REPO.glob('*配置优化清单*.md')) + sorted(REPO.glob('*基准清单*.md'))
ck('① 唯一日志 + 零单轮报告 + 零 pyc + 唯一现行清单 + 首页/清单标题',
   len(logs)==1 and not _junk and not _pyc and len(_lists)==1
   and '# VS010-6.18 · 三机型 × 三模式分固件' in readme and 'R222-A 现行架构' in readme
   and '十九、首页介绍与固定文件口径' in cur,
   'logs=%s junk=%s pyc=%d lists=%s' % ([p.name for p in logs], _junk, len(_pyc), [p.name for p in _lists]))
ck('② 旧主题安装文件已清空（147 份）',
   not (R/'files').exists() and not (R/'vendor/ztjm-theme').exists()
   and all(not (R/k).exists() for k in ('scripts/ci/ztjm-preflight.sh','scripts/ci/ztjm-fill-vendor.sh',
      'scripts/ci/ztjm-entry.sh','scripts/make-download-page.py'))
)
ck('③ 装机唯一来源 = 主题仓 ztjm-suite 单包（主件 R221-K 同步 R384 副本 / 转发版不变）',
   'ZTJM_STRICT: \'1\'' in y and 'ztjm-fetch-apk.sh' in y and 'ztjm-install-suite.sh' in y
   and hashlib.sha256(rd(R/'scripts/ci/ztjm-install-suite.sh').encode()).hexdigest()
       =='9bd3901021f4404af66d1d6eb23607647e09c83724fd3b493bbeb97175408ca3'
   and hashlib.sha256(rd(R/'scripts/ci/ztjm-fetch-apk.sh').encode()).hexdigest()
       =='ce4ae536d1e5879be64f1fc216044f0134a4f4c69bd8b763c8d68fbfe53bc5c1')
ck('④ 每次编译强制最新（权威清单 / fail-fast / 版本真值落地 / 拒回退）',
   all(k in y for k in ('latest-release.json+api-assets','拒绝回退旧三路链','拒绝降级/混存老包',
      'ZTJM_PKG_TAG=$PKG_TAG','out/ztjm-version.txt','files/etc/ztjm-release'))
   and 'unset ZTJM_LOCAL_PKG' not in y)
ck('⑤ publish 5.4 式修复（checkout 先 / env.TAG / 生成器 / tag 输出 / 一条 create）',
   'actions/checkout@v4' in y and 'TAG: 25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y
   and 'make-release-page.py' in y and '--notes-file release/release-body.md' in y
   and 'echo "tag=$TAG" >> "$GITHUB_OUTPUT"' in y and 'out-all/*.ubi' in y
   and '⬇ 下载' in page)
ck('⑥ 命名 R221 + 门禁 363/363 + 主日志 ## R221 + 两份门禁/workflow 一致',
   '25.12-6.18.64-${{ needs.meta.outputs.batch }}' in y and '25.12-6.18.64-<批次>' in cur and '## R221' in main
   and '363/363' in cur and gate == rd(R/'scripts/ci-gate.sh')
   and y == rd(R/'.github/workflows/build.yml'))
print('[principles] ' + ('✅ 6/6 PASS' if not F else '❌ %d 项未过' % len(F)))
sys.exit(1 if F else 0)
