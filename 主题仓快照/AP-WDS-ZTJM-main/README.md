# AP-WDS-ZTJM · 仿 UBNT 风格 OpenWrt LuCI 主题

> 一句话：一套仿 UBNT 风格的 OpenWrt LuCI 界面，含 **AP 接入点 / WDS 网桥 / 高级后台** 三套界面。
> 界面上所有数值都取设备实测值，**取不到就显示 `--`，不写死、不拿信号强度估距离**。

![界面](dist/shots/效果图/wds-dark.png)

---

## 这个仓库是干嘛的

给跑 OpenWrt 的无线设备（网桥 / AP）做一套**看得清连接状态**的管理界面，替代 LuCI 默认主题：

- **AP 界面**：频段、速率、客户端、网口
- **WDS 网桥界面**：本端 / 对端逐行对齐，主端 / 客户端三档模式，距离按两端坐标算
- **高级后台**：总览 / 网络 / 无线 / 系统 / 服务 / 日志 六个页签
- 深色 + 浅色（UBNT 深蓝皮），满屏自适应、不缩放

## 编译出来的包是做什么用的

| 用途 | 怎么做 | 结果 |
|---|---|---|
| **刷固件自带主题** | 编译时 feeds 拉本仓库 | 刷机开 LuCI 就是 ZTJM 界面，不用手切 |
| **装到已运行的系统** | 装现成 ipk / apk | 立刻换界面，点「检查主题更新」或每半月自动更新，**免重启** |

## 支持什么版本 / 设备

| 内核口径 | SDK | 产物格式 | 说明 |
|---|---|---|---|
| 5.4 | OpenWrt 24.10 | `.ipk` | opkg 安装 |
| 6.18 | OpenWrt 25.12 / 主线 | `.apk` | apk 安装，需 `--allow-untrusted` |

- **目标平台**：qualcommax / ipq50xx（**IPQ5000 / IPQ5018**），如 RAX3000Q 等
- 一次 push，CI 用两套 SDK 并行各编一个包（包格式由 SDK 决定，一个 SDK 出不了两种格式）
- 主题本体是纯静态 CSS，无内核模块、无常驻服务，更新不用重启设备

## 快速开始

**编译固件（自带主题）**
```sh
echo 'src-git ztjm https://github.com/gggbin2026/AP-WDS-ZTJM.git' >> feeds.conf.default
./scripts/feeds update ztjm && ./scripts/feeds install -a -p ztjm
make defconfig && make -j$(nproc) V=s
```

**装现成包（不编译）**
```sh
# 24.10 / opkg
opkg install luci-theme-ap-wds-ztjm_*.ipk
# 25.12 / apk
apk add --allow-untrusted luci-theme-ap-wds-ztjm-*.apk
```

**本地自检（不用 SDK）**
```sh
make check && make fmtscan     # 查语法 + 扫页面有没有写死的假数据
```

## 自动更新

- LuCI → 系统 → 自定义命令 → **检查主题更新**（需 `luci-app-commands`）
- 或 SSH：`/usr/bin/ztjm-autoupdate --now`
- 默认每月 1 / 16 日 04:17 自动检查，可 `uci set ztjm.autoupdate.interval='halfmonth|monthly|weekly|off'`
- 更新只清 LuCI 缓存、不重启设备；浏览器 Ctrl+F5 强刷一次即可看到新界面

## 目录

```
package/                        # 主题本体 + 自动更新器（OpenWrt 包）
resources/ 主题包源码-5.4/ 主题包源码-6.18/   # 两套内核口径静态资源
.github/workflows/release.yml   # 双 SDK 矩阵发版（ipk + apk，只留最近 5 条 Release）
scripts/ docs/                  # 本地打包脚本 + 说明文档
修改日志-累计.md                 # 累计修改日志（只追加，不覆盖）
配置清单.md                     # 现行配置铁律
```

## 口径（重要）

- 界面数值全部实测，取不到显示 `--`，**不回退示例值**
- 距离由两端坐标推算，**不用 RSSI 估算**
- 效果图中的数字仅为示意，不代表实机读数
- 仅做 UBNT 界面**风格参考**，不使用其商标 / 图标 / 配色

## 来源与声明

- 风格参考：UBNT 界面、猫主题 1.3（MaoFan）；静态资源部分取自 5.4 老仓
- 仅供研究与个人学习、自己编译固件使用，**不得用于商业活动**
- 完整声明见 `DISCLAIMER.md`、`DISCLAIMER-补充.md`；致谢与「不借鉴」栏见 `CREDITS.md`
- UBNT / UniFi 是 Ubiquiti Inc. 商标，本仓库与其无任何关联或授权
