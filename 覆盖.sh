#!/bin/sh
# VS010-6.18 R170 补丁覆盖（在固件仓根目录执行）
# 用法: sh 覆盖.sh /path/to/OPENWRT6.18NSS-RAX3000Q-VS010
set -eu
D="${1:-.}"; [ -f "$D/CHECKSUMS.sha256" ] || { echo "::error::不是固件仓根目录"; exit 1; }
S="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
python3 - "$S" "$D" <<'PY'
import os,sys,shutil
S,D=sys.argv[1],sys.argv[2]
n=0
for r,_,fs in os.walk(S):
    for f in fs:
        if f in ('覆盖.sh','补丁文件清单.txt','包大小标识-核验-R170.md','逐行检查报告-R170.md','清单-R170.md','核验日志-R170.md'): continue
        p=os.path.join(r,f); rel=os.path.relpath(p,S); d=os.path.join(D,rel)
        os.makedirs(os.path.dirname(d),exist_ok=True); shutil.copyfile(p,d)
        try: shutil.copymode(p,d)
        except Exception: pass
        n+=1
print('[R170] 覆盖 %d 个文件'%n)
PY
chmod +x "$D/nwrt/scripts/ci/ztjm-fetch-apk.sh" "$D/nwrt/scripts/ci/ztjm-entry.sh" 2>/dev/null || true
sh "$D/nwrt/scripts/ci-gate.sh" 2>/dev/null || bash "$D/nwrt/scripts/ci-gate.sh" | tail -3
echo "[R170] 完成：git add -A && git commit -m 'VS010-6.18: R170 输入IP直达最新主题界面+安装包拉取'"
