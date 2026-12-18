#!/bin/sh
# VS010-6.18 R175 累积补丁覆盖（含 R172/R173/R174 全部；在固件仓根目录执行）
set -eu
D="${1:-.}"; [ -f "$D/CHECKSUMS.sha256" ] || { echo "::error::不是固件仓根目录"; exit 1; }
S="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
python3 - "$S" "$D" <<'PY'
import os,sys,shutil
S,D=sys.argv[1],sys.argv[2]
skip={'覆盖.sh','补丁文件清单.txt','包大小标识-核验-R175.md','核验报告-R175-6套两包.md','5.4对照-出包逻辑核验.md','清单-R175.md','核验日志-R175.md'}
n=0
for r,_,fs in os.walk(S):
    for f in fs:
        if f in skip: continue
        p=os.path.join(r,f); rel=os.path.relpath(p,S); d=os.path.join(D,rel)
        os.makedirs(os.path.dirname(d),exist_ok=True); shutil.copyfile(p,d)
        try: shutil.copymode(p,d)
        except Exception: pass
        n+=1
print('[R175] 覆盖 %d 个文件（修改+新增）'%n)
PY
chmod +x "$D/nwrt/scripts/ci-gate.sh" "$D/ci-gate.sh" "$D/nwrt/scripts/ci/ztjm-fill-vendor.sh" "$D/nwrt/files/www/www/cgi-bin/ztjm-data" 2>/dev/null || true
bash "$D/nwrt/scripts/ci-gate.sh" | tail -1
echo "[R175] 完成：git add -A && git commit -m 'VS010-6.18: R175 6套编译每套自动出UBOOT+SYS' && git push"
