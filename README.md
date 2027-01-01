# VS010-6.18 · 三机型 × 三模式分固件

极简编译仓：唯一编译入口 + 唯一门禁 + 单轨 mode 编译链 + 出厂配置真值 + 板级存档 + 刷机资料。

## 最近两次更新

> 只显示本次与上次；完整历史、逐项口径见 [更新日志-完整.md](更新日志-完整.md)。

**本次 · R447（2027-01-01）· 编译失败修复**
- 更新：恢复编译链必需的 `flyfish-6.18-nss.seed`；门禁新增 5 项资产存活核验，上传后即查误删。
- 修复：#83 Assemble .config 缺 seed、9 个编译 job 全挂；补回 12.2/LOW 等符号来源。

**上次 · R446（2027-01-01）· 日志显示收敛**
- 更新：首页、下载页、Release 正文、Actions 汇总统一只显示最近两条；详细历史单独收进完整日志，每次更新追加。
- 修复：清掉页面里堆积的 R4xx 长篇口径与折叠历史块，不再显得乱。

## 编译

Actions → `Build WDS / AP 分固件（本仓定制 · 6.18NSS）` → Run workflow。
矩阵 `vs010 / rax3000q / mr3000d-ci` × `ap / wds-master / wds-client` = 9 套、18 份固件。
上游固定 PIN `1ccf836`；主题包走 `AP-WDS-ZTJM` 的 `/releases/latest/download/latest-release.json` 权威清单，按模式拉对应包，**单轨 mode，无合包回退**。

## 三模式出厂真值

| 模式 | 管理地址 | 5G | 2.4G |
|---|---|---|---|
| AP | 172.10.10.241 | AP_WIFI / 12345678 | AP_WIFI |
| WDS 主 | 172.10.10.241 | WDS-Z / WDS123456 | 关 |
| WDS 客 | 172.10.10.242 | WDS-Z / WDS123456 | 关 |

统一：CN / 28dBm / 5G HE160 / 2.4G HE40 / 自动信道 / 仅 AX、IPv6 关、本机不发 DHCP、admin 口令走 `/etc/shadow`、LuCI 后台可登录可操作。

## 刷机前必读

本机不发 DHCP：电脑设 `172.10.10.x / 255.255.252.0` 才通 `172.10.10.241`。
首次刷 factory 别勾「保留配置」；留另一个系统槽；别 `apk upgrade`。
64 位 U-Boot 资料在 `最新UBOOT-RAX3000Q-VS010X64/`；VS010 TTL 是 1.8V；MR3000D-CI 无实机验证，风险自担。

## 上传后核验

```sh
sh ci-gate.sh
python3 nwrt/scripts/check-principles.py
sha256sum -c CHECKSUMS.sha256
```

## 如实边界

编译成功 ≠ 实机可用。满速、满格、WDS 桥接、长稳由出厂真值与产物层断言在守，最终以实机验收为准。
主题界面 13 段取数由包内 CGI 只读采集本机真值，取不到显示 `--`，不编造数值。
