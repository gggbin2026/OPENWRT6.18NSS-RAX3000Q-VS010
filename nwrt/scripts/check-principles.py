#!/usr/bin/env python3
# VS010-6.18 · R444 现行原则核验（只核运行代码，不核历史轮次）
import pathlib, sys, yaml
R = pathlib.Path.cwd()
y = (R/'.github/workflows/build.yml').read_text(encoding='utf-8')
d = yaml.safe_load(y); BS = d['jobs']['build']['steps']
def rd(p): return (R/p).read_text(encoding='utf-8', errors='replace')
def ck(n, c):
    print(('  PASS  ' if c else '  FAIL  ') + n)
    return c
amp = rd('nwrt/scripts/ci/apply-mode-profile.sh'); pre = rd('nwrt/scripts/ci/ztjm-prefetch-api.py')
pin = rd('nwrt/scripts/ci/inject-pinned-upstream.sh'); dat = rd('nwrt/scripts/ci/check-ztjm-data-chain.sh')
ins = rd('nwrt/scripts/ci/ztjm-install-suite.sh'); li = rd('nwrt/scripts/ci/led-wifi.initd')
r = []
r.append(ck('① 单轨 mode：无合包分支 / 无 S96 开机收敛链',
   'if [ "$PKG_TRACK" = "suite" ]' not in y and 'ZTJM_PACKAGE_TRACK' in y))
r.append(ck('② 每次编译拉主题仓最新权威包、拒降级',
   'latest-release.json' in pre and '按模式拉对应包' in y and 'ZTJM_STRICT' in ins
   and '混入多个主题 apk' in y))
r.append(ck('③ 配置编译期注入固件：role / conffile / wireless / uhttpd / shadow / rpcd',
   all(k in amp for k in ('SSID5_EFF','mode-locked','/etc/config/rpcd','/etc/config/wireless','shadow'))
   and 'apply-mode-profile.sh' in y))
r.append(ck('④ 板级唯一真值源在本仓：pinned 快照 + 3 DTS + 6 BDF',
   'for dev in cucc_vs010 cmcc_rax3000q cmcc_mr3000d-ci' in pin
   and 'inject-dts.sh' in y and 'inject-bdf.sh' in y and 'sha256sum "$b"' in y))
r.append(ck('⑤ 绿灯唯一写者：default-on 常亮 + 同向保绿，无老 S97/S98 写者',
   "uci -q set system.nwrt_green.trigger='default-on'" in amp
   and 'uci -q delete system.led_wan' in amp
   and 'echo none > "$G/trigger"' in li
   and '97:nwrt-led' not in y and '98:nwrt-led-color' not in y))
r.append(ck('⑥ 主题界面取数只读取本机真值：13 段契约 + 采集命令 + 缺件拒编',
   all(k in dat for k in ('wireless','traffic','peer','interfaces','routes','leases','ht_mhz()',
      'iwinfo','jsonfilter','config location'))
   and 'check-ztjm-data-chain.sh' in y
   and (R/'ci-gate.sh').read_bytes()==(R/'nwrt/scripts/ci-gate.sh').read_bytes()
   and (R/'.github/workflows/build.yml').read_bytes()==(R/'nwrt/.github/workflows/build.yml').read_bytes()))
print('[principles] %s %d/6 PASS' % ('✅' if all(r) else '❌', sum(r)))
sys.exit(0 if all(r) else 1)
