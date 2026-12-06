#!/bin/sh
# R99 post-apply gate. usage: sh verify.sh /path/to/repo
set -u
REPO=${1:-.}
cd "$REPO" || { echo "ERROR: 仓库不存在 $REPO"; exit 1; }
echo "===== R99 编译前验收 / $REPO ====="
BAD=0

echo "[1] CHECKSUMS.sha256"
X=$(sha256sum -c CHECKSUMS.sha256 2>&1 | grep -v ': OK' || true)
if [ -z "$X" ]; then echo "  PASS 全部 OK"; else echo "$X" | head -5; BAD=1; fi

echo "[2] 两份 workflow 逐字节一致"
cmp -s .github/workflows/build.yml nwrt/.github/workflows/build.yml \
  && echo "  PASS" || { echo "  FAIL"; BAD=1; }

echo "[3] 定制层 shell sh -n"
F=0
for f in $(find nwrt/files -type f \( -name '*.sh' -o -path '*etc/init.d/*' \
           -o -path '*hotplug.d/*' -o -path '*usr/sbin/*' -o -path '*cgi-bin/*' \
           -o -path '*uci-defaults/*' \)); do
  sh -n "$f" 2>/dev/null || { echo "  FAIL $f"; F=1; }
done
[ "$F" = 0 ] && echo "  PASS" || BAD=1

echo "[4] R99 关键值（IP 直达 / 主题 / 四项 / LED）"
python3 - <<'PY'
import pathlib,re,sys
A=pathlib.Path('.')
def r(p): return (A/p).read_text(encoding='utf-8')
c={
 'uhttpd.index_page 值=index.html': re.search(r"option index_page\s+'index.html'",r('nwrt/files/etc/config/uhttpd')) is not None,
 '/www/index.html 在': 'class="side"' in r('nwrt/files/www/index.html'),
 '左侧竖排菜单': '.side{width:216px' in r('nwrt/files/www/index.html'),
 '24h 时钟': 'r97tick' in r('nwrt/files/www/index.html'),
 '28dBm 默认': '<option selected>28</option>' in r('nwrt/files/www/index.html') and 'txpower=28' in r('nwrt/files/etc/nwrt/user.cfg'),
 '2.4G 信道/频宽': 'name="ch24g"' in r('nwrt/files/www/index.html') and 'name="ht24"' in r('nwrt/files/www/index.html'),
 'UBNT 统一深色 CSS': 'R99-UBNT' in r('nwrt/files/www/luci-static/ubnt/ubnt-dark.css'),
 'cascade.css 吃到': 'R99-UBNT' in r('nwrt/files/www/luci-static/ubnt/cascade.css'),
 'main/login.css 齐': all('R99-UBNT' in r('nwrt/files/www/luci-static/ubnt/'+f) for f in ['main.css','login.css']),
 'S99 入口守卫': '99:nwrt-entry-guard' in r('nwrt/scripts/ci/inject-rootfs.sh') and (A/'nwrt/files/etc/init.d/nwrt-entry-guard').is_file(),
 'S99 真机验收命令': 'http://127.0.0.1/' in r('nwrt/files/usr/sbin/nwrt-entry-check'),
 'aurora sidebar 兜底': "option nav_type 'sidebar'" in r('nwrt/files/etc/config/aurora'),
 'NTP enabled=1': "option enabled '1'" in r('nwrt/files/etc/config/system'),
 'NTP 界面真写 UCI': 'R98 NTP UCI' in r('nwrt/files/usr/sbin/nwrt-apply-config'),
 '完整时区名': "zonename 'Asia/Shanghai'" in r('nwrt/files/etc/config/system'),
 'zoneinfo 缺包停编': 'R98 上游 feed 无 zoneinfo' in r('.github/workflows/build.yml'),
 'LED 默认绿三色': 'LED_COLOR=green' in r('nwrt/files/etc/nwrt/led.conf'),
 'manifest 登记 R99 新件': all(x in r('nwrt/files.manifest') for x in ['etc/init.d/nwrt-entry-guard','usr/sbin/nwrt-entry-check','www/luci-static/ubnt/ubnt-dark.css']),
 '产物回读验值(非只验存在)': "option index_page\\s*'index.html'" in r('.github/workflows/build.yml'),
}
for k,v in c.items(): print(('  PASS ' if v else '  FAIL ')+k)
sys.exit(0 if all(c.values()) else 1)
PY
[ $? = 0 ] || BAD=1

echo "[5] verify-inject-once.py"
(cd nwrt && python3 scripts/verify-inject-once.py 2>&1 | tail -1)
echo "[6] verify-bootchain.py"
(cd nwrt && python3 scripts/verify-bootchain.py 2>&1 | tail -1)
echo "[7] ci-gate.sh（真跑 6 组合注入，约 80 秒）"
if python3 -c 'import yaml' 2>/dev/null; then
  G=$(cd nwrt && sh scripts/ci-gate.sh 2>&1 | tail -2)
  printf '%s\n' "$G"
  printf '%s' "$G" | grep -q '❌' && BAD=1
else
  echo "  SKIP 本地缺 pyyaml；GitHub Actions 仍会跑"
fi
echo "===== RESULT: $([ "$BAD" = 0 ] && echo 'PASS - 可以 push / Run workflow' || echo 'FAIL - 看上面 FAIL 项') ====="
exit "$BAD"
