# nwrt/board · 三机型 6.18NSS 板级资料（DTS / BDF / caldata / 网口）

> R87 收拢。**编译仍以每次 checkout 的上游树为准**，本目录是
> **① 上游缺失时的编译兜底 ② 救砖/换板调参资料 ③ 溯源快照**。
> 三条同时成立，不冲突：上游有的文件一律不覆盖，上游修复照旧自动进固件。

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

🔴 **为什么仍要本地存**：上游 `ipq-wifi/Makefile` 列了 `cmcc_mr3000d-ci`，
但 `files/` 下这两份实体文件不存在 → 上游编出来的是空包。
`board-fallback.sh` 在 Checkout 之后、Feeds 之前把它们补进编译树，
红线体检里「MR3000D-CI 缺 BDF」的 WARN 随之消失。
等上游自己补上了，脚本会自动让位（已有且哈希一致 → 跳过；不一致 → 只 warning，保留上游）。

## 编译前兜底规则（board-fallback.sh）

1. 先 `sha256sum -c` 自检本仓 6 份 BDF + 3 份 DTS + 3 份 dtsi，坏一份 → `::error::` 停编；
2. 上游目标已有同名文件 → 比哈希，**一致跳过 / 不一致只 warning 不覆盖**；
3. 上游目标缺失 → 从本仓 `cp` 补齐（BDF 6 份、DTS 3 份、dtsi 3 份）；
4. 打印 `[board] PASS：… 兜底注入 N 份`，随后才跑 `check-upstream-fixes.py` 红线体检。

**绝不反向覆盖上游** —— 内核、驱动、NSS、caldata、DTS 的修复永远以上游最新为准。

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
