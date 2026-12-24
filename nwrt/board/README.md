# nwrt/board · 三机型 6.18NSS 板级资料（DTS / BDF / caldata / 网口）

> R87 收拢、R194 改口径。**三机型 DTS / BDF / dtsi 是本仓唯一真值源，编译期强制读自己的：
> 上游删不删、改不改，跟这没关系**（用户当初存这批就为防上游老改动）。
> 现行编译链：`inject-pinned-upstream.sh`(R104 create 级) + `inject-dts.sh`(强制覆盖 3 DTS +
> 写回 3 dtsi) + `inject-bdf.sh`(R92 兜底) 全用本目录存档；`board-fallback.sh` 是 R87 历史
> 兜底脚本，**现行 workflow 不调用它**，"上游有一律不覆盖"是已作废的旧口径。
> 内核 / 驱动 / NSS / caldata / 编译链配置仍随上游 checkout，不在本目录强制覆盖范围内。

## 目录

| 机型 | DTS | BDF | 摘要 |
|---|---|---|---|
| CUCC VS010（MP02.1） | `cucc_vs010/dts/ipq5018-cucc-vs010.dts` | `cucc_vs010/bdf/` ×2 | `cucc_vs010/板级摘要.md` |
| CMCC RAX3000Q | `cmcc_rax3000q/dts/ipq5018-rax3000q.dts` | `cmcc_rax3000q/bdf/` ×2 | `cmcc_rax3000q/板级摘要.md` |
| CMCC MR3000D-CI | `cmcc_mr3000d-ci/dts/ipq5018-mr3000d-ci.dts` | `cmcc_mr3000d-ci/bdf/` ×2 | `cmcc_mr3000d-ci/板级摘要.md` |

`shared/` 放共用件：`dtsi/` 3 份、`11-ath11k-caldata.txt`、`02_network.txt`、
`ipq50xx-三机型Device.mk.txt`、`ipq-wifi-Makefile-三机型条目.txt`。
`ipq5018.dtsi` 来自内核源码树，不重复收（精简）。

## 来源（逐字节，未改名未裁剪）

| 文件 | 来源 | 字节 |
|---|---|---|
| 3 份 DTS + 3 份 dtsi + caldata + 02_network + ipq50xx.mk 片段 | `FlyFish-go/H3C-Magic-NSS` `h3c-magic` @ `1ccf836` | 见 CHECKSUMS |
| VS010 / RAX3000Q 的 4 份 BDF | 上游 `package/firmware/ipq-wifi/files/` | 131240 / 131244 |
| MR3000D-CI 的 2 份 BDF | `openwrt/firmware_qca-wireless` `main`，2026-02-17 合入的 `ipq5018: add BDFs for CMCC MR3000D-CI` | 各 131188 |

MR3000D-CI 两份 SHA256 全值：

```
61d81cce410dcc113aee2088bf8c46f481dc1533ec89f93df5c528c4b2360b1a  board-cmcc_mr3000d-ci.ipq5018
8f810c5ee16afe844e55845c1c5c78337dadc71aaada6623f54b4f063620b934  board-cmcc_mr3000d-ci.qcn6122
```

🔴 **为什么仍要本地存（用户本轮重申）**：上游 `ipq-wifi/Makefile` 列了 `cmcc_mr3000d-ci`，
但 `files/` 下这两份实体文件不存在 → 上游编出来的是空包。
`board-fallback.sh` 在 Checkout 之后、Feeds 之前把它们补进编译树，
红线体检里「MR3000D-CI 缺 BDF」的 WARN 随之消失。
R194 起不等上游：6 份 BDF 一律从本仓 `nwrt/board/<机型>/bdf/` 强制写回（#38 上游删占位
文件导致停编的旧路已修），3 份 DTS 同理用改好的绿灯存档无条件覆盖。

## 编译期现行规则（R194 · 全用本仓存档，上游形态无关）

1. `inject-pinned-upstream.sh`(R104)：Feeds 前把 25 份已验证快照 + **6 份 BDF + 共享 dtsi**
   用 `create` 级强制写回编译树（目标不存在也 mkdir + cp 本仓存档）；25 份编译链快照的
   CRITICAL 目标不存在仍停编（那是 checkout 错树的信号，与板级无关）。
2. `inject-dts.sh`：`mkdir -p` 目标目录（上游改目录不停编）→ 3 份共享 dtsi 从 `shared/dtsi/`
   强制写回 → 3 份 DTS 无条件 `cp` 本仓绿灯版 → 开机全绿值断言只认落进编译树的结果。
3. `inject-bdf.sh`(R92)：`$SRC` 缺件时从 `nwrt/board/<机型>/bdf/` 兜底补齐，再走魔数校验，
   两份 `board-2.bin` 进通用 rootfs。
4. `check-upstream-fixes.py` 红线体检仍在，只管内核/驱动/NSS/caldata/三机型板级红线。

🔴 **R194 起不再「绝不反向覆盖上游」**：板级 DTS / BDF / dtsi 一律以本仓存档为准，
上游改红、删占位、挪目录都被盖掉或重建；`board-fallback.sh` 的"一致跳过 / 不一致只 warning
不覆盖"仅作 R87 历史留痕，**不在现行 workflow 调用链**。

## 🔴 三个坑（BDF ≠ ART）

1. BDF 是板级通用数据（板型 / 前端 / 功率表），ART 是逐机校准 + 本机 MAC。
   校准仍走 `caldata_extract "0:art" 0x1000 0x20000`（2.4G）/ `0x26800 0x20000`（5G），
   MAC 在 `0:art` 的 `0x0 / 0x6 / 0xc / 0x12`。**BDF 补不了丢失的 ART**，备份各自留好。
2. 别把 `QCN6122/hw1.0` 改成 `QCN6102` —— IPQ5018 上 ath11k 走 QCN6122 固件路径。
3. 别把 5.4 QSDK 的裸切片、CIq（MT7981 / RTL8198D）BDF 混进来，分区与布局完全不同。

## 救砖：生成运行时文件名的副本

本仓不重复存改名副本（省 ~790 KB），需要 scp 到机器时本地生成：

```sh
cp nwrt/board/cmcc_mr3000d-ci/bdf/board-cmcc_mr3000d-ci.ipq5018 IPQ5018_hw1.0_board-2.bin
cp nwrt/board/cmcc_mr3000d-ci/bdf/board-cmcc_mr3000d-ci.qcn6122 QCN6122_hw1.0_board-2.bin
# 目标：/lib/firmware/ath11k/IPQ5018/hw1.0/board-2.bin 与 QCN6122/hw1.0/board-2.bin
sha256sum IPQ5018_hw1.0_board-2.bin QCN6122_hw1.0_board-2.bin
```

🔴 本仓刷机红线：VS010 TTL **1.8V**；MR3000D-CI 的 U-Boot 是 `config@mp03.3-m1`，
**不能**和 VS010 / RAX3000Q 的 `config@mp02.1` 混；留另一个系统槽；首次别勾保留配置；
别 `apk upgrade`。用户提到的「官方 25.12.6 网口异常 / 3.3V / U-Boot 密码 netpower」
是别的树别的机型，不适用本仓。

## 仍存的一条 WARN（如实，不打包票）

MR3000D-CI 的 caldata 段仍用 `ath11k_patch_mac` + `ath11k_set_macflag`
（RAX3000Q 已改成 raw extract 避开 `wmi unified ready -110`）。
上游未改、本仓不擅自改上游树。实机真遇到 `-110` 再按 `刷机与验收.md` 热修。


## R103 · 三机型 DTS 修正与强制注入（2026-12-06）

用户提供了 5.4 老仓 `gggbin2026/OPNWRT5.4-WDS-AP-RAX3000Q-VS010`。三方互证：

| 证据 | 内容 |
|---|---|
| 5.4 `sourcebuild/target/ipq50xx/ipq5000-vs010.dts` r29.63 注释 | 「上电常亮的 GPIO31/pwr 是**红**灯，GPIO33/mesh 是**绿**灯；原厂把红 pwr 设 on、绿 mesh 设 off → 开机整段时间红」；修法只改 `default-state`：mesh=on、pwr=off |
| 5.4 `reference/.../VS010-反编译DTS.dts`（原厂运行态 FDT） | `led@30 label="pwr" default-state="on"`、`led@35 label="mesh" default-state=off` |
| 6.18 实机 `nwrt-led-set cycle` 轮播（用户肉眼） | `0,1=绿` `1,0=红` `1,1=红黄` `0,0=全灭` |

→ **VS010 是两路 GPIO 合成三色**：GPIO33(status 路)=绿、GPIO31(power 路)=红、两路同亮=红黄。
RAX3000Q / MR3000D-CI 是**独立单色灯**（上游已标 `LED_COLOR_ID_*`，`led-running` 本就指绿灯），核对后不改。

🔴 **6.18 红灯根因**：上游 DTS `led-running = &led_power`（GPIO31 红）且**没写 `default-state`**，
官方 `base-files/diag.sh` 的 `set_state done` 点亮 running → 红灯死常亮。5.4 靠 default-state
压住了红，6.18 上游漏抄。R103 把 `led-boot/led-running` 改指绿灯、补 `color` 与
`default-state`，S98 运行时再兜一次。

🔴 **存档 ≠ 生效**：`board-fallback.sh` 是「上游已有只 warning 不覆盖」，而编译树每次
checkout 上游。所以新增 `nwrt/scripts/ci/inject-dts.sh`，在「合并 rootfs」步**强制覆盖**
三份 DTS 并做值断言，缺一停编。只改本目录文件不跑这个脚本 = 完全不生效。

## R103 · 反复导致编译失败的资产本地化清单

| 资产 | 本仓位置 | 编译链保障 |
|---|---|---|
| 三机型 DTS ×3 | `nwrt/board/*/dts/` | `inject-dts.sh` 强制注入 + 值断言 |
| BDF ×6 | `nwrt/board/*/bdf/` | `board-fallback.sh` 缺件补齐 + `inject-bdf.sh` 进通用 rootfs |
| 三片段 `.config` / `config-6.18` / `feeds.conf.default` / `ipq-wifi-Makefile` | `nwrt/board/baselines/flyfish-6.18-nss/upstream/` | 溯源快照；`build.yml` 三片段存在性与红线体检 |
| `zoneinfo-core/asia` | `.config` 硬勾 | 缺包**停编**（R99 起不再静默 warn） |
| NSS 12.2-156 + LOW / RAX3000Q caldata / 三机型板级 | `check-upstream-fixes.py` | 红线体检 FAIL 直接停编 |
| 定制层文件清单 | `nwrt/files.manifest` + 根 `CHECKSUMS.sha256` | `ci-gate ㉔` 零孤儿 / 零缺件 |

🔴 `feeds.conf.default` 的 `src-git luci` 未锁 commit，每次编译拉最新 LuCI 是最大的
不定因素；建议后续锁 commit（不在 R103 改动范围，避免本轮再引入变量）。

## 收发闪红黄（R103）

依 5.4 `vs010-led-apply` / `vs010-led-traffic` r29.63 的 **dual 双色合成**语义：

- 空闲：绿=1 红=0 → `0,1` 绿常亮
- 有收发：绿=1 红=1 → `1,1` 红黄，与绿交替 ≈2.5Hz
- 优先内核 `netdev` trigger（零常驻）：红路 `trigger=netdev` + `tx/rx=1`，绿路常亮
- 内核没编 netdev → 自动降级 `nwrt-led-traffic` 守护（空闲 1s / 忙 0.2s，零 fork 读 sysfs）并打 WARN
- 运行期可改：`nwrt-led-set traffic auto|eth1|phy1-ap0|off|status`

🔴 NSS 硬件卸载的报文不经过 netdev 统计，无线接口可能闪得稀；这是卸载架构固有现象，
`nwrt-led-set traffic eth1` 可换设备试。


## R103 · 借鉴 5.4 的三条编译期固化

1. **静态 `/etc/config/wireless`**（`nwrt/files*/etc/config/wireless`，WDS/AP 两份）：
   用户 2026-12-06 实机 `uci show wireless` 仍是 `OpenWrt / disabled=1 / 20dBm`，
   根因是 6.18 全靠开机 `S24 nwrt-mode` 生成，动作层没跑就全禁用。
   5.4 是 workflow 里 `uci commit wireless` 静态烤进 rootfs，所以开机就对。
   R103 用实机 radio path（`c000000.wifi` = 2g、`b00a040.wifi` = 5g）写死出厂基线，
   动作层降级为兜底。
2. **rc.d 链接数产物级硬断言 >=14**：用户实机只有 8 条，动作层整条断。
3. **LED 事件编译期登记**：仿 5.4 `99-vs010-zfinalize`，两段 `config led` 静态进
   `/etc/config/system`，LuCI「系统 → LED 配置」可见。

> 🔴 **R125 注**：5.4 `reference/...` 资料已删除，本表为历史对照，不指向现存文件。


## R194 · 三机型板级存档清单（用户点名"我记得三个机型都有"）

| 机型 | DTS（改好的绿灯版） | BDF ×2 | 共享 dtsi |
|---|---|---|---|
| CUCC VS010 | `cucc_vs010/dts/ipq5018-cucc-vs010.dts`（8509 B） | `cucc_vs010/bdf/` 131240 B ×2 | `shared/dtsi/` 3 份 |
| CMCC RAX3000Q | `cmcc_rax3000q/dts/ipq5018-rax3000q.dts`（7911 B） | `cmcc_rax3000q/bdf/` 131244 B ×2 | 同上 |
| CMCC MR3000D-CI | `cmcc_mr3000d-ci/dts/ipq5018-mr3000d-ci.dts`（8947 B） | `cmcc_mr3000d-ci/bdf/` 131188 B ×2 | 同上 |

三份 DTS 与本目录 `baselines/flyfish-6.18-nss/upstream/` 的上游快照 **sha 全不同、体积更大**，
正是 R103/R106 改过并保存下来的开机绿灯版（VS010 红灯根因已修）；MR3000D-CI 的 DTS 与
2 份 BDF 在上游 baselines 里根本没有，只在本仓。**编译期强制读这些，不读上游。**

> 〔R221-C 勘误〕本文涉及 `nwrt/files*`、`theme-ztjm.fragment`、`ztjm.feed.snippet`、
> `verify-rootfs*`、`sync-files.py` 等**均为分固件/UBNT 时代历史正文，不作为现行判据**；
> 上述实体已全部删除，现行口径见 `VS010-6.18-配置清单-R179.md` §3.13 与唯一主日志 `## R221-C`。
