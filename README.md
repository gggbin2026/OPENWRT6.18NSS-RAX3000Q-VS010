# VS010-6.18 · 三机型 × 三模式分固件（R444 清仓版）

极简编译仓：只保留**编译链运行代码 + 出厂配置真值 + 板级存档 + 刷机资料**。
历史清单、轮次日志、旧轨脚本已全部删除；唯一现行说明见 [`清仓核验报告.md`](清仓核验报告.md)。

## 编译

Actions → `Build WDS / AP 分固件（本仓定制 · 6.18NSS）` → Run workflow。
一条直线：PIN 上游底板 → 本仓已验证快照与板级存档强制写回 → 拉主题仓最新权威包 →
按模式固化出厂真值 → 回读红线（缺件即停编）→ `.config` → make → 出 18 份固件 → 发布 Release。

- 上游：`FlyFish-go/H3C-Magic-NSS` 固定 PIN `1ccf836`（`source_ref` 可临时换）
- 主题包：走 `AP-WDS-ZTJM` 的 `/releases/latest/download/latest-release.json` 权威清单，
  按 `matrix.mode` 拉对应模式包，拒降级、拒混存老包
- 矩阵：`vs010 / rax3000q / mr3000d-ci` × `ap / wds-master / wds-client` = 9 套、18 份固件

## 三模式出厂真值

| 模式 | 管理地址 | 5G | 2.4G | 其他 |
|---|---|---|---|---|
| AP | 172.10.10.241 | AP_WIFI / 12345678 | AP_WIFI | 双频全开、DHCP 忽略 |
| WDS 主 | 172.10.10.241 | WDS-Z / WDS123456 | 关 | 5G ap、STP 开 |
| WDS 客 | 172.10.10.242 | WDS-Z / WDS123456 | 关 | 5G sta、STP 开 |

统一：CN / 28dBm / 5G HE160 / 2.4G HE40 / 自动信道 / 仅 AX、IPv6 关、本机不发 DHCP、
admin 口令走 `/etc/shadow`、LuCI 系统后台 `rpcd` 全 ACL 组、`luci.sauth` 会话链。

## 刷机前必读

本机不发 DHCP：电脑设 `172.10.10.x / 255.255.252.0` 才能通 `172.10.10.241`。
首次刷 factory 别勾「保留配置」；留另一个系统槽；别 `apk upgrade`。
VS010 TTL 是 1.8V；MR3000D-CI 无实机验证，刷机风险自担。64 位 U-Boot 资料在
`最新UBOOT-RAX3000Q-VS010X64/`。

## 上传后核验（本地）

```sh
sh ci-gate.sh                          # 现行链门禁
python3 nwrt/scripts/check-principles.py  # 6 条现行原则
sha256sum -c CHECKSUMS.sha256          # 逐文件校验
```

刷机后：

```sh
logread | grep -E 'wifi-heal|hostapd|led'
wifi status; uci show wireless | grep path
cat /sys/class/leds/green:wan/trigger; cat /sys/class/leds/green:wan/brightness
ubus call session access
```

绿灯为内核 `default-on` 常亮；红灯 netdev 随真实无线收发包亮灭（红+绿同亮 = 视觉黄）；
蓝灯不参与任何相位。主题界面 13 段取数由包内 `/cgi-bin/ztjm-data` 只读采集本机
`uci/iw/iwinfo/ip/brctl/jsonfilter` 真值，取不到显示 `--`，不编造数值。

## 如实边界

编译成功 ≠ 实机可用。满速、满格、WDS 桥接、7×24 长稳、内存 CPU 不暴增由出厂真值
（逐机型 BDF、NSS 12.2+LOW 红线、零常驻服务）与产物层断言在守，最终以实机验收为准。
