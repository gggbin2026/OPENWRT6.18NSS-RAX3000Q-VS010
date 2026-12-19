#!/bin/sh
# 不装 SDK 也能跑的自检：语法 + 是否写死实测值
set -u
fail=0
echo "== 1. shell 语法 =="
for f in $(find . -name '*.sh'); do
  sh -n "$f" 2>&1 && echo "OK  $f" || { echo "FAIL $f"; fail=1; }
done
echo
echo "== 2. workflow YAML 语法 =="
python3 - <<'PY'
import sys
try:
    import yaml
except ImportError:
    print("跳过（没装 pyyaml）"); sys.exit(0)
import glob
for f in glob.glob('.github/workflows/*.yml'):
    try:
        yaml.safe_load(open(f)); print("OK ", f)
    except Exception as e:
        print("FAIL", f, e); sys.exit(1)
PY
echo
echo "== 3. 页面是否写死实测值 =="
BAD=$(grep -rnE '\-43 ?dBm|1200 ?Mbps|-58|192\.168\.[0-9]+\.[0-9]+|VS0[0-9][0-9]' \
      --include=*.htm --include=*.html --include=*.js . 2>/dev/null | grep -v cgi-bin | head -20)
if [ -z "$BAD" ]; then echo "OK  没发现写死的速率/dBm/IP/型号"
else echo "$BAD"; fail=1; fi
echo
[ $fail -eq 0 ] && echo "== 自检通过 ==" || echo "== 有失败项 =="
exit $fail
