#!/bin/sh
# VS010-6.18 R176 累积补丁（含 R172/R173/R174/R175 全部）
# 用法: sh 覆盖.sh /path/to/OPENWRT6.18NSS-RAX3000Q-VS010
# 行为: ①按 删除清单.txt 合并掉 27 份日志/核验/报告碎片（板级资产绝不碰）
#       ②覆盖 39 个修改+新增文件 ③chmod ④现场跑门禁（期望 113/113 PASS）
set -eu
D="${1:-.}"; [ -f "$D/CHECKSUMS.sha256" ] || { echo "::error::不是固件仓根目录"; exit 1; }
S="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
python3 - "$S" "$D" <<'PY'
import os,sys,shutil
S,D=sys.argv[1],sys.argv[2]
# ① 删除（仅 删除清单.txt 明列；硬白名单二次拦截，防误删板级资产）
FORBID=('nwrt/board/','最新UBOOT-','nwrt/vendor/','nwrt/files','nwrt/patches/',
        '6.18系统备份文件/','CHECKSUMS.sha256','.github/','主题仓快照/','nwrt/config/','nwrt/scripts/ci/')
dels=[l.strip() for l in open(os.path.join(S,'删除清单.txt'),encoding='utf-8')
      if l.strip() and not l.startswith('#')]
n=0
for rel in dels:
    if any(rel.startswith(x) for x in FORBID):
        print('::error::删除清单含禁用路径，拒绝执行:',rel); sys.exit(1)
    p=os.path.join(D,rel)
    if os.path.isfile(p): os.remove(p); n+=1
print('[R176] 已合并删除旧日志/核验/报告碎片 %d 个（板级资产一字未动）'%n)
# ② 覆盖修改+新增
skip={'覆盖.sh','删除清单.txt','补丁文件清单.txt','包大小标识-核验-R176.md'}
m=0
for r,_,fs in os.walk(S):
    for f in fs:
        if f in skip: continue
        p=os.path.join(r,f); rel=os.path.relpath(p,S); d=os.path.join(D,rel)
        os.makedirs(os.path.dirname(d),exist_ok=True); shutil.copyfile(p,d)
        try: shutil.copymode(p,d)
        except Exception: pass
        m+=1
print('[R176] 覆盖 %d 个文件（修改+新增）'%m)
PY
chmod +x "$D/nwrt/scripts/ci-gate.sh" "$D/ci-gate.sh" "$D/nwrt/scripts/ci/ztjm-fill-vendor.sh" \
  "$D/nwrt/files/www/www/cgi-bin/ztjm-data" "$D/nwrt/scripts/consolidate-logs.py" 2>/dev/null || true
bash "$D/nwrt/scripts/ci-gate.sh" | tail -1
echo "[R176] 完成：git add -A && git commit -m 'VS010-6.18: R176 日志合并+唯一配置清单+深度核验' && git push"
