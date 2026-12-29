#!/usr/bin/env python3
# R408 补记 · 出厂默认双频开闭唯一校验器（编译期 apply + 产物 rootfs 共用一份真值）
# 🔴 R415 边界：只验【编译期生成的出厂默认文件】，不改文件、不进固件运行期、不读 overlay；
#   WDS 2.4G 关 / AP 双频全开只是默认值，用户后台可改可保存，本脚本不参与、不约束。
# 用法: check-dualband.py <etc/config/wireless> <期望 2.4G disabled: AP=0 / WDS=1>
#   WDS 模式：2.4G 关闭、只开 5G；AP 模式：2.4G 和 5G 都开启。
#   逐段核 wifi-device(radio) 与对应 wifi-iface 的 disabled，只验开闭，不改文件。
import sys, re

p, exp = sys.argv[1], sys.argv[2]
if exp not in ('0', '1'):
    print('::error::R408 补记 期望 2.4G disabled 只能是 0(AP) / 1(WDS)，实得 ' + exp)
    sys.exit(1)
t = open(p, encoding='utf-8').read()
dev, ifs = {}, []
# 🔴 R422 · 5.4.213 备份 / 5.4 仓 config/mode/*/wireless 形态：wifi-iface 匿名段。
#   主题仓 CGI w5_iface() 只认 @wifi-iface[N]；具名段会让界面数值全 --。
#   wifi-device 仍要求具名（6.18 mainline radio1/radio0，band 5g/2g 判据）。
for b in re.split(r'(?=^config\s)', t, flags=re.M):
    m = re.match(r"config\s+(\S+)(?:\s+'([^']+)')?", b)
    if not m:
        continue
    typ, n = m.group(1), m.group(2)
    kv = dict(re.findall(r"^\s*option\s+(\S+)\s+'([^']*)'", b, re.M))
    if typ == 'wifi-device':
        assert n, 'wifi-device 必须具名（uci get wireless.<radio>.band 判据）'
        dev[n] = kv
    elif typ == 'wifi-iface':
        ifs.append(kv)
d5 = [n for n, v in dev.items() if v.get('band') == '5g']
d2 = [n for n, v in dev.items() if v.get('band') == '2g']
assert len(d5) == 1 and len(d2) == 1, '期望 5g / 2g 各一个 radio 段，实得 %s / %s' % (d5, d2)
assert dev[d5[0]].get('disabled') == '0', '5G radio 必须开启（disabled=0）'
assert dev[d2[0]].get('disabled') == exp, '2.4G radio disabled 应为 %s，实得 %s' % (exp, dev[d2[0]].get('disabled'))
i5 = [k for k in ifs if k.get('device') == d5[0]]
i2 = [k for k in ifs if k.get('device') == d2[0]]
assert len(i5) == 1 and i5[0].get('disabled') == '0', '5G iface 必须开启（disabled=0）'
assert len(i2) == 1 and i2[0].get('disabled') == exp, '2.4G iface disabled 应为 %s，实得 %s' % (exp, i2[0].get('disabled'))
print('[dualband] 实证：5G 开 / 2.4G disabled=%s（WDS 只开 5G，AP 双频全开）✅' % exp)
