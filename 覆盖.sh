#!/bin/sh
# VS010-6.18 R171 补丁覆盖（在固件仓根目录执行）
set -eu
D="${1:-.}"; [ -f "$D/CHECKSUMS.sha256" ] || { echo "::error::不是固件仓根目录"; exit 1; }
S="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
python3 - "$S" "$D" <<'PY'
import os,sys,shutil
S,D=sys.argv[1],sys.argv[2]; skip={'覆盖.sh','补丁文件清单.txt','包大小标识-核验-R171.md','逐行检查报告-R171.md','清单-R171.md','核验日志-R171.md'}
n=0
for r,_,fs in os.walk(S):
    for f in fs:
        if f in skip: continue
        p=os.path.join(r,f); rel=os.path.relpath(p,S); d=os.path.join(D,rel)
        os.makedirs(os.path.dirname(d),exist_ok=True); shutil.copyfile(p,d)
        try: shutil.copymode(p,d)
        except Exception: pass
        n+=1
print('[R171] 覆盖 %d 个文件'%n)
PY
chmod +x "$D/nwrt/scripts/ci-gate.sh" "$D/ci-gate.sh" 2>/dev/null || true
bash "$D/nwrt/scripts/ci-gate.sh" | tail -2
echo "[R171] 完成：git add -A && git commit -m 'VS010-6.18: R171 修fromJSON空输入+契约profile+回读断言' && git push"
