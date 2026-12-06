#!/bin/sh
# Recompute root CHECKSUMS.sha256 for YOUR repo (ci-gate ㉔ requires 0 orphans).
# usage: sh tools/refresh-checksums.sh /path/to/repo
set -eu
REPO=${1:-.}
cd "$REPO" || exit 1
python3 - <<'PY'
import pathlib, hashlib
R=pathlib.Path('.')
rows=[]
for q in sorted(R.rglob('*')):
    if not q.is_file(): continue
    rel=q.relative_to(R).as_posix()
    if rel=='CHECKSUMS.sha256' or '.git' in pathlib.Path(rel).parts: continue
    rows.append(hashlib.sha256(q.read_bytes()).hexdigest()+'  '+rel)
(R/'CHECKSUMS.sha256').write_text('\n'.join(rows)+'\n',encoding='utf-8')
print('CHECKSUMS.sha256 已重算:',len(rows),'项')
PY
sha256sum -c CHECKSUMS.sha256 2>&1 | grep -v ': OK' || echo "全部 OK"
