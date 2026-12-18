# R174 核验报告：两仓旧 UBNT 主题遗留与「抢回链」清零

## 结论先行

**两个仓库都有旧 UBNT 遗留**（6.18 仓 11 个路径 + 100+ 文件引用；5.4 仓 4 个路径 + 40+ 文件引用），但**真正会抢新 ZTJM 主题的只是少数几行活代码**。本轮把 6.18 仓（我这一块）的抢回链全部清零、把口径统一、把门禁钉死；5.4 仓正在编译，只出清单不动手，留给你用它核验。

## 一、6.18 仓查出的 4 个「抢回点」（全部已修）

| # | 位置 | 原来会怎样 | R174 修法 |
|---|---|---|---|
| 🔴1 | `nwrt/files/etc/init.d/nwrt-entry-guard` 第 136 行（S99 开机） | `uci -q set uhttpd.main.index_page='index.html'` —— **每次开机把根入口改回旧自研 UBNT 单页**，直接抢掉 R170 的 `ztjm.html`。这是最狠的一个，之前契约只查了 luci-fix 没查 S99 | 改成 `'ztjm.html'`；相关日志/自检文案一并改 |
| 🔴2 | `nwrt/files/etc/nwrt/user.cfg` 第 53 行 | `theme=ubnt` 是出厂配置，`nwrt-apply-config` 读它写 mediaurlbase → LuCI 后台一保存就把主题抢回 ubnt 皮（含 files.ap / files.wds 副本） | `theme=ztjm`，三份副本同步 |
| 🔴3 | `nwrt/files/usr/sbin/nwrt-apply-config` 第 273 行 | `case "$THEME" in ubnt|bootstrap) ;; *) THEME=ubnt ;; esac` + 第 275 行写 `mediaurlbase=/luci-static/$THEME` —— 白名单里根本没有 ztjm | 收敛为 `ztjm) ;; *) THEME=ztjm ;; esac`，ZTJM 唯一；不回落旧皮（R173 单文件修法的彻底版） |
| 🔴4 | `nwrt/files/etc/init.d/luci-fix` 第 83 行及 74-113 段 | `theme=ubnt` 初值 + 「按 ubnt 覆盖层设回」+ ztjm 仅在条件成立时优先；旧注释明写「S18 随后会按 ubnt 覆盖层设回」 | `theme=ztjm`；删「按 ubnt 覆盖层设回」分支；ZTJM 唯一真值源，只有 ZTJM 资源真丢了才回退官方 bootstrap 防白屏 |

**出厂真值源现在四个一致**：`etc/config/luci` 的 `mediaurlbase '/luci-static/ztjm'`、`etc/config/uhttpd` 的 `index_page 'ztjm.html'`、luci-fix S18、entry-guard S99、nwrt-apply-config 运行时写者，全部指向 ZTJM。

## 二、口径统一（不改功能，只清「乱七八糟的旧路径/旧说法」）

- `nwrt-entry-check` 期望 `index_page=ztjm.html`；`nwrt-factory-check` / `nwrt-luci-check` 文案改 ZTJM
- `etc/config/luci` 注释、luci-fix 旧注释（R63/R69/R109/R112 段的「无条件设 ubnt」等）改成 ZTJM 口径或明确标注「已废/仅兼容皮」
- `offline-check.sh`、`verify-rootfs-map.sh`、仓根 `verify-rootfs.py` 里硬断言 `'/luci-static/ubnt'` 改成 ztjm —— 这两份根自检以前与 ci 版口径**相反**，拿它们核验会得出错结论
- `ztjm-theme-contract.sh`、`theme-ztjm.fragment`、两个 snippet、「回落 ubnt」表述清掉：R172 已有 `ztjm-fill-vendor.sh` 仓内全量补齐，不再回落旧皮
- 门禁 ⑪ 里**明写「原主题资源完整保留（不删 ubnt）」的断言被替换**，新增 ⑭ 段 7 项「UBNT 抢回链清零」硬断言（S99 / user.cfg / apply-config / luci-fix / 运行期自检 / 历史自检 / 两份 ci-gate 一致），以后谁把旧口子加回来立刻判红

## 三、保留的东西及原因（不是漏清）

| 类别 | 内容 | 为什么不删 |
|---|---|---|
| 高级后台兼容皮 | `nwrt/files/www/luci-static/ubnt/` 11 个文件、files.manifest 10 项、`inject-rootfs.sh` 43 处编译期皮段断言、`verify-rootfs.py` 46 项回读断言、`nwrt-theme-fix`、`ensure_ubnt_theme` ucode 模板 | 它们是 **LuCI 高级后台的深蓝皮与 ucode header 模板源**，不写 mediaurlbase、不改 index_page、不抢 ZTJM。删掉会让 `/cgi-bin/luci/` 后台 "Unable to render any theme header template"、破 252 项固件回读与编译期烤死文案。R174 已把它们全部标注为「兼容皮，非主题真值源」 |
| 旧自研主界面 | `nwrt/files/www/index.html` | R170 设计里保留为 `/index.html` 兼容入口，`ztjm.html` 的跳转页上就有「原自研主界面」链接；不删资产，只是入口不再指向它 |
| 品牌/产品标识 | `CONFIG_VERSION_CODE="WDS-AP-UBNT-6.18NSS"`、`PRODUCT=WDS/AP（仿UBNT）`、界面文案 `· UBNT` | 这是**视觉风格与产品名**（ZTJM 主题本身就是 UBNT 深蓝风格），改了会影响固件 release 名 / 产物命名 / 既有口径，不属于"抢主题的代码路径" |
| 历史文档 | docs/ 修复日志、配置优化清单、核验报告、6.18系统备份文件、UBOOT、BDF/DTS、86MB 离线包、主题仓快照 | 历史留痕与板级资产，用户多次要求逐字保留；不进编译链 |

## 四、5.4 仓的遗留清单（只核验，不动文件）

5.4 仓**同样有** UBNT 遗留，但形态不同：
- 4 个路径：`nwrt/variant/ubnt-index.html`（36157B 旧自研单页）、`nwrt/variant/ubnt-dark.css`、`verify-ubnt-dark-ui.py`（tools/ 与 ci/ 两份）
- **会抢主题**：`nwrt/files/usr/sbin/vs010-apply-config` 第 64 行写 `mediaurlbase='/luci-static/vs010-ubnt'`（当前前置条件不成立，70 项找回后会抢）；`Assemble files` 把 ubnt-index.html 写成 www/index.html（主题 step 在其后覆盖成 ZTJM 跳转，旧页留 `/portal.html`，所以当前不抢）
- **口径噪音**：`verify.sh` 两份各 285 行 ubnt 断言（旧线自检、R190 已日志化非阻断）、`vs010-build.yml` 49 行（与 .github 那份不一致、不跑）、三份 .config / files.manifest / variant-tune.py 的 ubnt 注释
- 本轮**一个文件没动**（你正在编译），逐项位置见《两仓UBNT遗留对照清单.md》

## 五、实测与边界

- 门禁 **96/96 PASS**（89 → 删 2 条旧断言 + 加 7 条 ⑭ + 其他断言不变，口径统一后全绿）
- 覆盖到线上 `d614bed` 431 文件 → 433 文件，与 R174 目标树**逐字零差异**；门禁在覆盖后现场再跑一遍 96/96
- 四场景仿真（WDS/AP × apk成功/403失败）：补齐、入口 `ztjm.html→/ztjm/<mode>.htm`、契约、vendor 主题 87KB/14 文件全 PASS，与 R172 基线一致（verify-rootfs 桩树 29/34 项假阳性数字不变）
- 静态核验：全仓已无「写 mediaurlbase→ubnt」「写 index_page→index.html」「theme=ubnt」的活跃代码，仅剩门禁断言文本
- **边界**：沙盒跑不了 1 小时真 make、实机刷机/开机 S18+S99 与 LuCI 保存设置未验证；5.4 仓本轮 Actions 结果未出。R174 是累积补丁（含 R172/R173 全部），**不需要先传 R171/R172/R173**。
