# VS010-6.18 · 三机型 × 三模式分固件

## 一眼看懂（现行唯一口径）

| 项 | 真值 |
| --- | --- |
| 固件 | 3 机型（VS010 / RAX3000Q / MR3000D-CI）× 3 模式（ap / wds-master / wds-client）× 2 类（UBOOT.ubi 首刷 / SYS.bin 升级）= **18 份**，一次编译全发 |
| 用法 | **刷哪个包就是哪个模式**，输 IP 直接进该模式界面，无需切换；配置由本仓编译期固化，后台可改可保存 |
| 刷前必做 | 先刷 `最新UBOOT-RAX3000Q-VS010X64/` 的 **64 位 U-Boot**，首次刷 `-UBOOT.ubi` 写进不用的槽并从该槽启动，**不勾保留配置** |
| 管理地址 | AP / WDS 主 `http://172.10.10.241`、WDS 客 `.242`（/22）；本机不发 DHCP，电脑手动设 `172.10.10.x/22` |
| 登录 | `root / admin`（出厂 `/etc/shadow` 固化 admin hash）；**系统后台改密等校验依赖 `openssl-util`，本仓已 =y 并产物层实证** |
| 无线 | 出厂 AX（5G HE160 / 2.4G HE40），`rc.local` 开机 `wifi up` + S97 60s 有限自愈双保险；WDS 只开 5G，AP 双频 |
| 下载 | 看 [Releases](https://github.com/gggbin2026/OPENWRT6.18NSS-RAX3000Q-VS010/releases/latest) 的 `default.html`；Actions Artifacts 只是中间产物 |
| 详情 | 逐项真值见 `最新配置清单-R408.md`；修复链见 `nwrt/docs/修复日志-全量合并-R1-R179.md`（唯一主日志） |

<details>
<summary>历史口径与逐项真值（R222-A 起各轮补编，点开看细节；与上表冲突一律以上表为准）</summary>

> ## 🔴 R222-A 现行架构（本页下方所有历史小节与此冲突时，一律以本段为准）
>
> **每机型出 3 个模式包**：`ap`（AP 模式）/ `wds-master`（WDS 主）/ `wds-client`（WDS 客户端）；
> **每个包再出 UBOOT 刷机包（`-UBOOT.ubi`，来源即 `factory.ubi`）与系统升级专用包（`-SYS.bin`）**
> → **3 机型 × 3 模式 × 2 类 = 18 份固件**，一次编译一个 Release 全发齐。
> **刷哪个包就是哪个模式：输 IP 直接是该模式界面，无需运行期切换模式**；系统后台可设置配置/密码/高级设置。
> **配置由本仓编译期自己解决**：`apply-mode-profile.sh` 固化 `/etc/ztjm/role`、
> `/etc/ztjm/mode-locked` 与本仓 `nwrt/config/ztjm-mode-profiles/<mode>.conf` 出厂 conffile，
> 并锁定系统后台「切换模式」页签；真值源 = 主题仓 `最新配置与设置清单-R386.md`（含 R387~R403 补编）
> + 5.4.213 三份备份语义真值。主题仓现行只有一个 `ztjm-suite` 合包，9 套各从
> `/releases/latest` 权威清单拉同一包，**不是三份不同的主题包**。
> 🔴 **R405 主题仓建议（现行对接口径，已采纳）**：主题仓每内核出三个模式主题包
> （`ztjm-theme-ap` / `ztjm-theme-wds-master` / `ztjm-theme-wds-client`），本仓按 `matrix.mode`
> 从 `latest-release.json` 的 `mode_packages` / `assets[apk][包名].latest_url` /
> `recommended[apk][包名]` / `compat.MODE` 精确拉**对应模式包**；主题包不再下发任何配置，
> 全部由固件仓编译期固化（uhttpd `index_page=ztjm.html`、shadow、wireless radio 段、网络、主机名、NTP、时区）。
> 🔴 **R411 全仓消歧**：轨由【本轮权威清单 schema】判定——含 `mode_packages` → mode 轨按模式拉对应
> 主题包；仍是合包 schema → suite 轨 9 套各拉同一权威包（不是三份不同的主题包）。
> **轨判定与任何具体版本号无关**，每轮都从 `/releases/latest` 拉最新安装包（R408 永不锁版本）；
> R407 起 `v1.0.62` 三模式包已发版、mode 轨已生效。下文历史章节与下方现行表里出现的
> `v1.0.61` 均为 R405 设计时的时点实证，**只作历史留痕、非现行判据**。
> 🔴 **R408 用户定调**：① **每次编译都拉主题仓 `/releases/latest` 的最新安装包，永不锁版本**
> （`v1.0.62` 只是 R407 时点实证；权威 tag 每轮动态取，清单 tag≠权威 latest 即拒编，本轮真 tag 见 `/etc/ztjm-release`）；
> 🔴 **R408 补记**：**WDS 模式 2.4G 关闭、只开启 5G；AP 模式 2.4G 和 5G 都开启**，
> 由 `check-dualband.py` 在编译期与产物 rootfs 逐段实证 `disabled`，口径见 `最新配置清单-R408.md` 9.4。
> ② **无线一定要 AX 模式，其它模式不要**（5G `HE160` / 2.4G `HE40`，编译期 wireless + 首启 uci-defaults +
> S97 自愈 + 产物 rootfs 四处硬断言，非 HE 一律收敛或拒编）。逐项落点见 `最新配置清单-R408.md` 二-quater。
> 🔴 **R407 实证（2026-12-28）**：主题仓 **`v1.0.62` 已发版**（HEAD `08edb8f1…`、
> 36 件资产、三份 `ztjm-theme-<模式>-1.0.62-r1.apk`），本仓已自动切 mode 轨并修掉 5 处
> 「不改必拒编」硬伤（`compat.apk.MODE` 取法、具体 tag 直链优先、主件真包 11 文件树断言、
> apply mode 轨自建 conffile/天然无切换页签、产物 rootfs 分轨）。现行判据与「还需要修改/修复/优化」
> 审阅清单见 **`最新配置清单-R408.md`** 第九节，逐项修法与实桩见 **本仓主日志 `## R407` 章节（另导出可读日志）**。
> ⚠ 下文 R221 及之前历史小节里「3 套 / 6 份」「不分 WDS/AP 模式」「切换与配置全由主题仓解决」
> 「输 IP 默认 AP 再切模式」均为**旧单包切换架构口径，已作废**，仅作修复记录保留。
> 现行逐项真值见 **[`VS010-6.18-配置清单-R179.md`](VS010-6.18-配置清单-R179.md) §3.37** 与主日志 `## R222-A`。
> **R222-B 补充（配置由本仓编译期自己解决）**：除 `role` / `mode-locked` / 出厂 conffile 外，
> 本仓再由 `apply-mode-profile.sh` 生成 `/etc/ztjm/mode-profile.env`（模式真值数据）与
> `/etc/uci-defaults/99-nwrt-mode-profile`（首次开机 `uci set` network / system / dhcp / wireless
> 业务真值后 commit）；**不覆盖整份 `/etc/config/network`、不写 radio 探测段**，避开 6.18 DSA 与
> R221-X 的射频时序坑。**R405 设计时的时点实证 v1.0.61 只作历史留痕、非现行判据**；
> 现行轨由本轮清单 schema 判定，唯一现行判据见 **[`最新配置清单-R408.md`](最新配置清单-R408.md)**。
> **R431 现行补充（#75 编译失败修复 · 内核 netdev trigger 落点回正）**：线上在 Assemble 二次
> defconfig 后报 `R428 LED netdev 内核符号被二次 defconfig 规整掉`，9 套全拒。真因是
> `CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y` 写在顶层 .config，而 OpenWrt `config/Config-kernel.in`
> 没有对应 `KERNEL_` 定义 → `make defconfig` 静默规整掉未知符号，**断言钉在一个不可能成立的符号上**。
> R431 把真值落回本仓 baseline 存档 `nwrt/board/baselines/.../upstream/config-6.18` 的
> **`CONFIG_LEDS_TRIGGER_NETDEV=y`**（`inject-pinned-upstream.sh` 在 Feeds 前 `critical` 强制写回
> `target/linux/qualcommax/config-6.18`，由 `kconfig.pl` 合进内核 .config）；Assemble 改验模板，
> 编译步加内核 .config 合并实证（找不到只 warning、不拒编），fragment 旧行降为历史留痕注释。
> 门禁 ㊿·R431 两键（**407/407**）；闪黄灯/ netdev 相位、R428/R429/R430 全部真值、
> 编译链与 5.4 式发布链一字未动；主题仓、5.4 仓零改动，详见清单 9.25。
> **R430 现行补充（#74 编译失败修复 · 护栏字面串执行级自洽）**：线上 `dd045fd` 的 9 套 build
> 全挂在注入步 `R428 LED hotplug 缺 device_name 回填（VAP 出现也不闪）`，2m11s 拒编、未进 make。
> 真因是 `inject-led-wifi.sh` 与两份 build.yml 产物层共 3 处
> `grep -qF 'printf '%s\n' "$IFC" > "$R/device_name"'` —— 嵌套单引号被 shell 拼成
> `printf %s\n "$IFC" > "$R/device_name"`，与 hotplug 真实行 `printf '%s\n' ...` 永远对不上，
> **护栏把自己拒编**。`sh -n` 语法合法、门禁只验"文案存在"、实桩没真跑注入脚本，所以本地全绿而真 runner 挂。
> R430 回正为不含嵌套单引号的字面子串 `"$IFC" > "$R/device_name"`（及 initd 同款
> `"$(max_b "$G")" > "$G/brightness"`），门禁加「grep -qF 单引号行偶数引号」自洽防回归键（**405/405**）。
> 编译链、拉包链、R428/R429 全部真值一字未动；主题仓、5.4 仓零改动，详见清单 9.24。
> **R429 现行补充（用户点名「闪黄灯」口径锁死）**：三机型 DTS **全无独立黄灯节点**
> （VS010 红 GPIO31/绿 GPIO33、RAX3000Q 红 24/绿 19、MR3000D-CI 红 30/绿 46），黄只能由
> **红+绿同时亮**合成。现行相位正是用户要的：绿灯路 `none`/max **全程不闪**，红灯路 netdev
> `tx=1 rx=1 link=0` 随真实收发包亮灭 → 空闲 `(绿亮,红灭)`=绿，有包 `(绿亮,红亮)`=**视觉黄（闪黄灯）**。
> 本轮把这条分路升为编译期 / 注入护栏 / 产物层 / 门禁四层硬断言，并把全仓旧「黄绿交替」、
> 「S98 守护管理」措辞统一退役（绿不闪、零常驻、无独立黄灯、不是 timer 周期闪）。
> **主题仓、5.4 仓零改动**，详见清单 9.23。
> **R428 现行补充（参考 5.4.213 备份 LED 设置，让 LED 有无线流量才闪）**：三份备份
> `etc/config/system` 实为 **4 段 `config led`**（`trigger netdev` + `mode 'link tx rx'` +
> `dev wifi0/wifi1/br-lan/eth0` + `sysfs pwr` + `default 0/1`），这是"有无线数据闪灯"的真值来源。
> 6.18 本仓此前只有 S98/hotplug 手写 sysfs、且 VAP 未起时完全不挂 trigger → 事件一丢就永不闪，
> 产物层也从未验过这条链。R428 按备份语义固化**两段出厂 UCI `config led`**（绿 `none`/default 1
> 静态绿；流量 `netdev` + `mode 'link tx rx'`/default 0，sysfs 按颜色名运行期解析、dev 解析真实 VAP），
> 由官方 `/etc/init.d/led`(S96) 应用；S98 改为**预挂 netdev 并留空 device_name**（内核此时不点灯，
> 开机绝不闪），hotplug 在 VAP `add` 时只回填 `device_name` 即激活，`link=0 tx=1 rx=1 interval=50`
> = 仅真实收发包闪黄。Assemble 钉死 `CONFIG_KERNEL_LEDS_TRIGGER_NETDEV=y`，产物层五件实证。
> QSDK 的 `wifi0/wifi1`、单灯 `pwr` 明确不照抄；全部出厂默认 UCI，用户改值不回滚（R222-C）。
> **主题仓、5.4 仓零改动**，详见清单 9.22。
> **R425 现行补充（精简 / 丝滑 / 桥接 / 满速四链一次收口）**：R424 调完 uhttpd 槽位后
> 又核出第二个响应链隐患——R423 的 LuCI `ccache` 守卫是"段存在才 set"，mode 轨从没验过
> `/etc/config/luci`，段不存在就静默跳过，系统后台/文件传输 ucode 页仍每次重编译模板。
> R425 改成"文件在即保证段与键存在"（只补两键、不覆盖整份 luci），产物层补落点实证。
> 同时一次核清四链：精简（**40 个 =y 包**，PPP/VPN/防火墙/DNS/DHCP 全 `not set`，
> 常驻仅 S99 `iperf3 -s` 一个 procd、其余 init.d 全一次性）、丝滑（uhttpd 8/4/15 + ccache）、
> 桥接稳定（`force_link`/`delegate`/组播/按模式 STP + R421 自启双链）、
> 无线满速（R211 四项 + ECM + NSS 12.2/LOW + zram 双件 + 6 份机型 BDF + AX 出厂默认可改）。
> **主题仓、5.4 仓零改动**，配置仍可改可保存。详见清单 9.21。
> **R424 现行补充（"点什么卡"根因定位）**：**不是主题仓问题**——主题仓
> `ztjm.js` 四份（含 `resources-5.4` / `resources-6.18`）逐字节一致（sha `380deabfd3006b02`），
> 5.4/6.18 用同一套前端与同一套 `ztjm-data` CGI，前端本身就是链式 setTimeout + 5s 轮询 + inflight 闸防堆积。
> **是固件仓 uhttpd 脚本槽位**：官方 `uhttpd.config` 明确 `max_requests` = 最大并发
> CGI/Lua/ucode 请求数，超出排队；`script_timeout 60` 让慢脚本占槽 60 秒。（官方 uhttpd.config / uhttpd 配置样例）
> 6.18 mainline 的 `ztjm-data` 单次 **207 个子 shell**（28 `uci` / 17 `iwinfo` / 17 `station dump` /
> 12 `jsonfilter`），5s 心跳 + 切页 + 系统后台/文件传输 ucode + 测速 CGI 兜底全抢备份同款的 3 个槽，
> 三槽占满即"点什么都排队"。R424 按 mainline 重 CGI 调参：`max_requests 8`、
> `max_requests_per_source 4`（25.12.7 修复版新增 （OpenWrt 25.12.7 公告））、
> `script_timeout/network_timeout 15`、`max_connections 200`，并保留 R423 的
> LuCI `ccache`（5.4 备份同款，ucode 页不重编译模板）。**主题仓、5.4 仓零改动**，
> 仍是出厂默认 UCI、可改可保存。详见清单 9.20。
> **R423 现行补充（5.4.213 备份逐项比对二次收口）**：三份备份的
> `etc/config/{network,uhttpd,luci,system,dhcp,rpcd}` 等 27 份配置 + 5.4 仓现行
> `config/mode/*` 全量一一比对后，二次吸收：① `network.lan` 的 `force_link=1`、
> `delegate=0`、`igmp_snooping=0`、`multicast_querier=0` 与**按模式 `stp` 落到 netifd 真实桥**
> （备份备注「WDS 桥接模式…有线侧开 STP」之前只在 `ztjm.global.stp`、mode 轨无引擎读它）；
> ② `uhttpd` 的 `home/max_requests/max_connections/超时/keepalive/ubus_prefix` 备份同款显式化
> （界面主题加载 + 1s 心跳轮询响应快丝滑）；③ LuCI `ccache.enable=1`（ucode 页首屏更快）。
> **明确不照搬** `redirect_https`/`listen_https`/证书/`lua_prefix`/`[::]:80` 等 QSDK 项
> （本仓无证书，强制跳 HTTPS 反而让界面加载失败或等超时）。均为出厂默认 UCI、可改可保存不回滚。
> 详见清单 9.19。
> **R422 现行补充（5.4.213 三模式备份参考）**：逐行核过 5.4 仓
> `5.4系统备份文件/编译固件用的备份文件/5.4内核备份文件/` 三份 `.tar.gz` 与
> `config/mode/{AP,WDS-Z,WDS-K}/wireless`：备份用**匿名 `config wifi-iface`**（主题仓真 CGI
> `w5_iface()` 只枚举 `@wifi-iface[N]`，具名段时枚举为 0 → 界面数值全 `--`）、
> **`/etc/rc.local` 的 `sleep 10 + wifi up`**（开机显式起无线）、每段显式 `disabled`、
> 5G `wds=1` / WDS 客 `mode sta`。本仓据此把编译期 wireless 的 iface 改匿名段、落
> `rc.local`，并同步 `check-dualband.py` / `check-ztjm-data-chain.sh` 两份校验器；
> QSDK 专有项（`qcawificfg80211`/`ifname ath*`/`wband`/`hwmode`/`qcacfg80211`/`ucitrack`
> 与 `mu_beamformer` 等）**不照搬**到 6.18 mainline mac80211。详见清单 9.18。
> **R421 现行补充（#R421 串口实证两个问题）**：「没有网页界面」根因是 **apk 镜像不执行包 postinst、
> uhttpd 无 `/etc/rc.d/S*` 自启软链** → 80 端口无服务（有线能 ping 通但无界面），本仓编译期固化
> `S50uhttpd` + `S02` 幂等 `uhttpd/rpcd enable` 兜底；「无线没开启」根因是**编译期 radio 段缺
> `option path`**，mac80211 绑不到 phy，且旧 S97 只 reload 一次 → 射频全 probe 完仍无 wlan*，
> 本仓 S97 改为 `wifi detect` 回填 path（只补驱动探测产物）+ VAP 落地有限重试 5×3s。
> 两项**都归固件仓**，主题仓零改动、只给意见；不改任何出厂业务真值、不锁用户配置。详见清单 9.17。
> **R420 现行补充（时间口径）**：固件侧时区 `Asia/Shanghai` + `CST-8` 由本仓 profile 固化，
> 界面时钟 `fmtClock()` 用 `getHours()`（0-23）+补零，**本来就是 24 小时制、无 AM/PM**；
> 系统后台「同步浏览器时间」在 mode 轨由本仓 CGI 兜底补上（R393 同口径：`date -s` +
> `/etc/ztjm/time-browser-synced` 标记 + 停 sysntpd），S01 见标记**重启不再拉回编译日**。
> R221-G 的编译时间仍作开机初始墙钟与版本戳真值，两者不冲突。详见清单 9.16。
> **R419 现行补充（#72 编译失败修复）**：产物层 rpcd 断言按上游真实安装路径
> `/sbin/rpcd` + `/etc/init.d/rpcd`（`package/system/rpcd/Makefile:58/60`），
> R417 误写 `/usr/sbin/rpcd` 导致 9 套在产物断言全被误杀；测速补链四件与其余链一字未动。详见清单 9.15。
> **R418 现行补充（交付包命名）**：本仓是 **6.18 固件仓**，出给用户的补丁包 / 全包一律用
> 本仓自己的 `VS010-6.18-<版本号>-<大小标识>-<简述>` 口径（不是主题仓 `ZTZM-` 前缀），
> 版本号取本轮轮次 `R418`，大小标识取 MB；固件产物名仍不带大小标识。详见清单 9.14。
> **R417 现行补充（测速 / 文件传输）**：`iperf3` 与 `luci-app-filebrowser` 编译期固化，
> 产物层硬断言 `usr/bin/iperf3`、filebrowser 的 ucode 页面 + 菜单 + `/cgi-bin/luci` 路由三件齐。
> **WDS 两端都能点「⇅ 测速」**：本仓 S99 `iperf3 -s` 服务端每套自带；mode 轨补链
> `ubus ztjm.speed`（`/usr/libexec/rpcd/ztjm` + 未登录 ACL + `/usr/sbin/nwrt-speed` + CGI 兜底），
> 单次 3 秒单流，目标留空自动取对端（主 `.241`→客 `.242` / 客→主），出的就是**这一段无线桥接链路**
> 的真实吞吐，不是外网宽带；失败明确报原因，绝不编造 Mbps。详见清单 9.13。
> **R416 现行补充（界面取数）**：仿 U-Boot 的 AP 界面 / 网桥界面里
> 5G 频宽、协商（匹配）速率、两端实际速率、频段信号（频点/RSSI/SNR/噪声/CCQ）、
> 连接用户表、网口速率、两端距离等，全部由主题包 `ztjm.js` → `/cgi-bin/ztjm-data`
> 一次返回 **13 段 JSON** 真值填充（取不到按铁律显示 `--`，不编造）。本仓编译期
> `check-ztjm-data-chain.sh` 锁死：CGI 可执行、`cgi_prefix=/cgi-bin`、
> `iw`/`iwinfo`/`jsonfilter`/`uci`/busybox 全在固件、契约字段齐；改 `HE80` 后
> `ht_mhz` 与协商速率由 `uci`/station dump 回读。**距离只认两端坐标 haversine**
> （`config location`，出厂留空可后台填），严禁 RSSI 反推。详见清单 9.12。
> **R415 现行最高口径（用户定调）**：**所有配置都能修改和保存，不锁死**。5G 出厂默认
> `HE160`，后台可手动改 `HE80`/`HE40`（或任意可选值）并保存；IP、设备名、SSID、信道、功率、
> 双频开闭等同样可改可保存。AX/HE160、WDS 2.4G 关 / AP 双频全开**都只是出厂默认值**：
> 编译期/产物断言只验默认文件、不读 overlay；首启 uci-defaults 与 S97 自愈只在 `htmode` 缺项时补一次默认，
> 已有任何值一律不动，见 `/etc/ztjm/user-config` 标记整段跳过。自己编译、自己修改、自己保存。
> 逐项边界见唯一现行清单 9.11 节。
> **R222-C 现行补充（用户定调）**：WDS 主 IP `.241`、WDS 客户端 IP `.242`、AP 模式 IP `.241`；
> **IP 在系统后台修改后可以保存**（`cfgsave` 写 `ztjm.global.ip_*` + `/etc/ztjm/user-config` 标记，
> 本仓 `99-nwrt-mode-profile` 见该标记即整体跳过、开机不 force 回滚，用户值优先）；
> 设备名 **AP = `AP-<本机 MAC>`**（本仓 uci-defaults 按 `mac_id()` 同取法生成）、
> **WDS 主 = `WDS-Z`**、**WDS 客 = `WDS-K`**。**所有出厂配置由固件仓解决**，主题仓只提供界面与权威合包。

> # 🔴 刷之前必看：本仓固件是 **64 位（aarch64 / ARM64）系统**
>
> **必须先下载本仓库 [`最新UBOOT-RAX3000Q-VS010X64/`](最新UBOOT-RAX3000Q-VS010X64/) 目录里的
> 64 位 U-Boot（IPQ50XX-Uboot）并刷进路由器，再刷 Releases 里的固件。**
> 只有这个新版 U-Boot 支持 64 位系统；**32 位原厂 U-Boot 引导不了 64 位内核**，
> 固件刷进去会**启动不了**（卡 `Starting kernel ...` / 亮红灯 / 反复回 U-Boot），不是固件坏了、也不是编译失败。
>
> | 机型 | 要刷的 64 位 U-Boot |
> |---|---|
> | 联通 VS010 | `VS010/ipq5018_cucc_vs010.mbn`（+ 同目录 `-ram.uimg`，如带） |
> | 移动 RAX3000Q | `RAX3000Q/ipq5018_cmcc_rax3000q.mbn`（+ 同目录 `-ram.uimg`，如带） |
> | 移动 MR3000D-CI | `3000D-CI/` 下对应 `config@mp03.3-m1` 的 U-Boot，**不能与另两台混用**（该机无实机验证） |
>
> 刷法见目录内 `刷UBOOT教程.doc` 与 `中国移动 RAX3000Q - IPQ50XX-Uboot.pdf`；
> 串口出现 `Jumping to AARCH64 kernel via monitor` 即已就位。
> 完整说明（含上游「原厂 U-Boot 未验证」的精确口径、1.8V TTL、UBI 卷语义）见
> [`nwrt/docs/64位U-Boot必读.md`](nwrt/docs/64位U-Boot必读.md)。
> **顺序：先刷 64 位 U-Boot → 再刷 `factory.ubi` → 才会亮绿灯进系统。**

> 新仓，以后只在这里修复、优化、编译。
> 上游：[FlyFish-go/H3C-Magic-NSS](https://github.com/FlyFish-go/H3C-Magic-NSS)（OpenWrt 主线 + 内核 6.18 + Qualcomm NSS 卸载），本仓是它的 fork。
> 命名：`VS010-6.18-Rxx-*`，与 5.4 老仓 `VS010-5.4-*` 区分。

</details>

## 这个仓库是什么

一个**精简的 WDS 网桥 / AP 接入点固件**编译仓，不是上游的 H3C Magic 全家桶。

| | |
|---|---|
| 机型 | 联通 **VS010**、移动 **RAX3000Q**、移动 **MR3000D-CI** |
| 用途 | 每台出 **AP / WDS 主 / WDS 客户端** 3 个模式包，刷哪个包就是哪个模式 |
| 一次编译 | `device=both / mode=both` → **3 机型 × 3 模式 = 9 套 = 18 份固件**，18 个直链、一个 Release |
| 内核 | 6.18（随上游同步）+ **NSS 12.2-156 + LOW**（256MB 不死机红线，绝不升 12.5） |
| 界面 | 刷完输 IP 直接进该模式界面（`ap.htm` / `wds.htm`），系统后台可设置；模式页签已锁定、不跨模式切换 |
| 出厂无线（**主题仓 R384 现行真值**） | `CN · 28dBm`（仅 802.11ax）；AP 双频 **`AP_WIFI`** / `12345678`，WDS 组 5G **`WDS-Z`** / `WDS123456`，加密 **`psk2+ccmp`**；5G 自动信道 + `HE160`（160MHz）、2.4G 自动信道 + `HE40`（40MHz，按驱动族归一）；WDS 2.4G 整段关；主机名 `AP-<本机 MAC>`/`WDS-Z`/`WDS-K`（详见清单 §3.23） |
| 管理地址 | AP/WDS 主 `http://172.10.10.241`、WDS 客 `http://172.10.10.242`（/22）；`root / admin` |

R125 全仓重构后：定制层收在 **`nwrt/`**；根目录只放**交付层**——两份 README、`UPSTREAM-SYNC.md`、`CHECKSUMS.sha256`、唯一现行清单、全仓文件清单，以及刷机必留的 `最新UBOOT-RAX3000Q-VS010X64/`。层次地图见 [`VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-配置优化清单.md`](VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-配置优化清单.md) 第 2 节。

## 🔴 实机验证情况说明（R135 · 刷前必读）

> **编译成功 ≠ 实机可用**。一次编译出 3 机型 × 2 用途 = 6 个包，
> 但只有手里有机器的机型才做过实机验证；未经实机的机型只保证「编译通过、文件齐全、校验一致」。

| 机型 | 实机 | 说明 |
|---|---|---|
| 联通 **VS010** | ✅ 有实机 | WDS / AP 两份都刷过：串口、有线、无线、高级后台、管理地址均实测 |
| 移动 **RAX3000Q**（3000Q） | ✅ 有实机 | 手里有 3000Q 机器，可刷可测 |
| 移动 **MR3000D-CI**（3000D-CI） | 🔴 **没有实机试**、没有实际机器测试过 | 手里无此机型、无法测试；U-Boot `config@mp03.3-m1`、2 份专用 BDF、`ath11k_patch_mac` caldata、**射频能否起来全部未验证**，刷机风险自担 |

- 🔴 **3000D-CI 的固件不保证能刷能起**；上游同样标注「无实机测试」。刷前务必留好另一个系统槽。
- **7×24 长稳 / 温度 / 连续 RSSI 数据**三机型都没有，不编造结论；长稳自行跑几天看 `free`、`dmesg | grep -iE 'oom|killed|reset'`。
- 🔴 **安全口径（R414）**：上游固定 PIN `1ccf836` 的 uhttpd 源码已锚定
  `2026.11.05~93b05e0b`（修复 commit `93b05e0b`），**已含 GHSA-788h-w5m4-j5xv
  （CVSS 9.8，/ubus 未认证 root 命令执行）及同批 7.5/3.7 两项修复**，不在 25.12.0~25.12.6
  受影响版本内。本仓 4 口全 LAN 无 WAN、无防火墙，管理面 `172.10.10.241/22` 仅内网可达；
  仍**勿把 80/443 端口映射/暴露到公网**。编译期 `check-uhttpd-security.sh` 锁死该锚点，
  低于修复版拒编。详见唯一现行清单 9.10 节。
- 编译成功发布的 Release 里每套都恰好 **1 份 `UBOOT.ubi` + 1 份 `SYS.bin`**（R413 双包保证）：UBOOT 是 `UBI#` 卷镜像供 U-Boot 救援页首次刷，SYS 是**原生 `sysupgrade.bin`** 供系统内升级，两者逐字节不同；无原生 sysupgrade 直接停编、绝不复制 factory 冒充升级包。**刷前先看本表**，口径同步写在唯一现行清单 9.9 节与唯一主日志。

## 🔴 刷机前必读

- 🔴 **第一件事：先刷 64 位 U-Boot**（见本页顶部红块）。本仓固件是 **64 位（aarch64 / ARM64）**，
  只有本仓库 `最新UBOOT-RAX3000Q-VS010X64/` 里的新版 U-Boot 支持；32 位原厂 U-Boot 引导不了，
  直接刷固件会**启动不了**。别把"卡 Starting kernel / 亮红灯"当成固件坏了反复重刷。
- **本机不发 DHCP**：电脑「自动获取 IP」拿不到地址，会误以为「网口不通」。手动设 `172.10.10.x / 255.255.252.0` 才能 ping 通 `172.10.10.241`。四个 RJ45 平级，随便插。
- **留另一个系统槽**作退路；首次刷 factory **别勾「保留配置」**；**别 `apk upgrade`**（会把固件搞坏）。
- **VS010 TTL 是 1.8V**，3.3V 模块必须加电平转换，禁止直连。
- **MR3000D-CI 的 U-Boot 是 `config@mp03.3-m1`**，与另两台的 `mp02.1` **不能混用**；它**有专用 BDF 实体文件**（2 份 131188 B，`QCA-ATH11K-BOARD` 魔数正确），但**上游标注无实机测试、caldata 仍用 `ath11k_patch_mac`**，射频能否起来未验证。
- 测试版，**没做过 7×24 长稳测试**；长稳请跑几天看 `free`、`dmesg | grep -iE 'oom|killed|reset'`。

刷机步骤、逐口验证、开机回读见 **`nwrt/docs/刷机与验收.md`** 与 `README.wds-ap.md`。

## 编译

**Actions → 「Build WDS / AP 分固件（本仓定制 · 6.18NSS）」→ Run workflow**（左侧只有这一个入口，push 不触发编译）。

- `device=both` / `profile=both` → 一次三台 6 个包
- 点名 `vs010` / `rax3000q` / `mr3000d-ci` → 只出该机型 2 个包

编译前会自动做三件事（R84 起）：**比对上游 HEAD → 有更新就吸收内核/驱动/板级修复 → 跑上游修复红线体检**，任一不过直接停编。下载页与构建日志会写明本次对齐的上游 commit。

## 上游同步与精简

```sh
sh nwrt/scripts/sync-upstream.sh --check      # 只看上游有没有新提交 / 红线是否还在
sh nwrt/scripts/sync-upstream.sh --merge      # 吸收上游修复 + 更新 PIN + 门禁
sh nwrt/scripts/prune-unrelated.sh            # dry-run 看可删清单
sh nwrt/scripts/prune-unrelated.sh --apply    # 真删：无关平台 + 杂项，幂等
sh nwrt/scripts/ci-gate.sh                   # ✅ 178/178 PASS 才 push
```

同步走**文件级**（不 `git merge`），所以不会和 `nwrt/`、根 README、精简清单打架；每次同步后会自动重跑精简，仓库始终干净。详见 `UPSTREAM-SYNC.md`。

## 每次修改的大原则（固化在 `nwrt/docs/VS010-6.18-修改大原则.md`）

系统精简 · 速度快 · 不死机 · 长时间有线无线无死机 · 内存与 CPU 不暴增 · 三套仿 UBNT 界面 · 注入配置不重复且**首次启动就生效** · 编译代码精简 · 日志合并精简 · 重要提示**标红** · 🔴 必须提示「网口 ping 不通」的真实原因（本机不发 DHCP）· 命名 `VS010-6.18-Rxx` · 可随时拉上游内核/驱动修复。

## 目录速查

| 路径 | 用途 |
|---|---|
| `nwrt/files*` | 注入固件的配置、UBNT 主题、WDS/AP 页面、开机脚本 |
| `nwrt/config/wds-ap.fragment` | 第 4 个 `.config` 片段（最后覆盖，精简 + 三机型无线包） |
| `nwrt/scripts/` | 门禁、注入/回读、上游同步、精简、下载页生成 |
| `nwrt/docs/` | 刷机验收、大原则、**唯一一份**合并修复日志 |
| `.github/ci/ipq50xx/` | 上游 3 个 `.config` 输入（**不能删**） |
| `.github/workflows/build.yml` | 唯一编译入口 |

> 上游原始技术文档见上游仓库 `README.ipq50xx.md` / `README.upstream.md`；本仓首页只讲我们自己的固件。

## 仓库体积（R85 实测）

GitHub 显示 **296.8 MB**，其中工作树只有 74.78 MB（R84 精简后 42.18 MB），**剩下约 222 MB 是 73,488 条上游 commit 的 `.git` 历史**。
🔴 删工作树文件不会让这个数字变小 —— 历史里还存着那些 blob。

```sh
sh nwrt/scripts/prune-unrelated.sh --apply    # 页面文件数 11,611 → 5,420（保编译、保刷机资料）
sh nwrt/scripts/compact-repo.sh               # 看体积体检，0 改动
sh nwrt/scripts/compact-repo.sh --apply --yes-i-understand   # 压历史，地址不变
```

详见 `UPSTREAM-SYNC.md` 的「仓库体积」一节。

## R86 · 本仓只留定制层，编译直接拉上游

✅ **已完成 2026-12**（历史说明，勿重复执行）：清空源码树 / 压历史这两步已经做过，以下是当时记录。

🔴 当时说明：编译树不再来自本仓，所以可以清空仓库。

| | 改前（R79~R85） | 改后（R86） |
|---|---|---|
| 编译树 | 第二次 checkout 拉「本仓自己」到 `openwrt/` | 第二次 checkout 拉 **FlyFish-go/H3C-Magic-NSS:h3c-magic** 到 `openwrt/` |
| 本仓要存什么 | 11,340 个上游源码文件 + `nwrt/` | **只有 `nwrt/` + workflow + 说明**（约 282 文件 / 5 MB） |
| 上游修复怎么进 | `git merge upstream` 或编译前 tarball 同步 | **每次 Run workflow 自动用上游最新** |
| `.github/ci/ipq50xx/*.config` | 必须留在本仓 | 来自 `openwrt/`（上游树自带），本仓不用留 |
| 仓库体积 | 296.8 MB（含 73,488 条历史） | 精简 + 压历史后约 **5 MB** |

编译前 `upstream-preflight.sh` 仍会比对上游 HEAD、写对齐报告、跑 🔴 红线体检（NSS 12.2+LOW / RAX3000Q caldata / 三机型板级），上游改坏了直接停编。`source_ref` 填 commit 可锁定复现；**留空 = 用本仓锁定的上游 PIN `1ccf836`**（要跟进上游最新需手填 `source_ref`）。

```sh
# ① 解压覆盖 R86 包（build.yml 已改为拉上游）
sh nwrt/scripts/ci-gate.sh                                   # ✅ 178/178
git add -A && git commit && git push
# ② 🔴 现在才允许清：把 fork 整树清成纯定制层（带防呆，workflow 没改会拒绝）
sh nwrt/scripts/slim-to-custom-layer.sh                     # 看清单
sh nwrt/scripts/slim-to-custom-layer.sh --apply --yes-i-understand
# ③ 压掉 73,488 条上游历史（地址不变）
sh nwrt/scripts/compact-repo.sh --apply --yes-i-understand
# ④ Actions → Run workflow（both/both 一次三台 6 包）
```

🔴 **顺序别反**：必须先传 R86 包再清源码树，否则编译必挂（脚本会拦你）。刷机红线不变：留另一个槽、VS010 TTL 1.8V、首次别勾保留配置、别 `apk upgrade`、本机不发 DHCP。


## R91 · 概览页回归 + 三页互访（分固件口径不变）

老仓 5.4 的三个独立页面（`/ubnt/` 概览、`/bridge/` 网桥、`/ap/` AP）在 6.18 仓
R67 分固件 + R69 单入口主题改造后变成「WDS 包一个设置页 / AP 包一个设置页 + 运行状态页」。
**R91 把概览页加回来**，作为 LuCI 视图 `admin/nwrt/overview`：

```
📊 概览   ⚙ 常用设置   📈 运行状态   🔧 系统后台
   └── 三页顶部同一条导航，点开互访；全站仍只有 /cgi-bin/luci/ 一个入口、一套登录
```

- 概览页只读：KPI 四卡（设备名 / 运行 / 内存 / NSS 固件）、无线射频出厂值、
  纯二层上行拓扑、网口 carrier、流量卡、🔴 ping 不通标红提示。
  整页只 1 次 `nwrt-status-snapshot`，其余用 `io.open` 内建读，零 fork、零写入、零常驻。
- 导航条样式只在 `cascade.css` 写一处，三页共用；手机竖屏横向 pill 滚动不隐藏。
- **WDS 固件仍只带网桥设置页、AP 固件仍只带 AP 设置页**（`switch.htm` 模式切换页继续不生成）；
  概览 / 运行状态 / 控制器 / 主题放在公共层，两固件共用。
- 6 包产物、16 步编译链、`cfg-rev=4` 首启注入、auto/HE160/HE40、NSS 12.2-156+LOW 一字未动；
  `build.yml` 只加 7 行镜像回读断言。`ci-gate` 26/26 → **27/27**。
- 刷完跑 `nwrt-factory-check`，[5] 会报「概览视图 / 三页导航条 3/3」；
  本地 `sh nwrt/scripts/verify-rootfs-map.sh wds vs010` 打印 69 文件 + 12 链接全树。

---

## 现行口径速查（R222-A · 历史小节口径见首段覆盖声明）

> 上文是仓库一直沿用的首页介绍，**原文保留不动**（R182 找回）。上文里的
> 「6 个包 / 12 个直链 / 6 份日志合并 / 178-178 PASS / UBNT 深色主题 / 管理地址进 LuCI」
> 属 R135 时代历史口径，**不是现行真值**，不要拿它当编译或刷机判据。
> 现行真值只以 **[`VS010-6.18-配置清单-R179.md`](VS010-6.18-配置清单-R179.md)**（文件名固定、
> 内容已收敛为 R192 唯一现行版）与
> **[唯一主日志 `nwrt/docs/修复日志-全量合并-R1-R179.md`](nwrt/docs/修复日志-全量合并-R1-R179.md)** 为准。

### 🔴 本仓编译出来的系统版本与内核（一眼看清）

| 项 | 真值 | 依据（不瞎编） |
|---|---|---|
| 系统版本 | **OpenWrt 25.12**（主线 SNAPSHOT 口径） | 上游 `FlyFish-go/H3C-Magic-NSS:h3c-magic` 是 OpenWrt main 分支；`CONFIG_VERSION_NUMBER` 未设 → `VERSION_NUMBER=SNAPSHOT`，`CONFIG_VERSION_DIST` 已删 → 回退 `OpenWrt`，`CONFIG_VERSION_CODE="WDS-AP-UBNT-6.18NSS"`；包体系 `CONFIG_USE_APK=y`（25.12 SDK 出的 `.apk` 是 `ADBd` v3 容器，本仓用 `ztjm-apk-extract-shim.py` 解包） |
| 内核版本 | **Linux 6.18.64** | 上游 `target/linux/qualcommax/Makefile` 的 `KERNEL_PATCHVER:=6.18` + `target/linux/generic/kernel-6.18` 的 `LINUX_VERSION-6.18 = .64`（hash `020d4551…`）；仓内全仓清单文件名亦标 `k6.18.64` |
| NSS 卸载 | **12.2-156 + LOW**（256MB 不死机红线，绝不升 12.5） | 上游 common.config / 本仓 6.6 段 B 级反向红线 |
| 主题包版本 | **编译期由 API 拉主题仓最新 Release，不写死**（核验时最新为 ztjm-suite 1.0.47 / **v1.0.49**，主题仓 R370 上线） | 落地 `files/etc/ztjm-release` 版本戳，回读步校验；主题包版本号不写进固件名 |

**所以交付包与固件名一律带系统版本 + 内核版本**（用户 R210 点名）：
🔴 **R406 现行产物命名（用户定调，不带大小标识）**：
`<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-{UBOOT.ubi,SYS.bin}`，
例如 `vs010-6.18-W-Z-6.18.64-202612280746-UBOOT.ubi` / `vs010-6.18-W-Z-6.18.64-202612280746-SYS.bin`；
`<AP|W-Z|W-K>` = 三模式，`UBOOT` = U-Boot 救援页首次刷（`.ubi` UBI 卷）、`SYS` = 系统内升级（`.bin`），
时间 `YYYYMMDDHHmm` 精确到分（北京时间）；**每机型 3 模式 × 2 用途 = 6 包，3 机型共 18 份**。
Release tag 仍是 `25.12-6.18.64-<批次>`（`YYYYMMDD-HHMM`），**只作下载直链与版本锚点，不是文件名前缀**；
系统版本 `25.12` 与内核 `6.18.64` 写在下载页/Release 标题；**「不带大小标识」只约束固件产物名**
（编译前未知大小，以 `UBOOT`/`SYS` 用途区分）。🔴 **R418：出给用户的 zip 补丁 / 全包仍带 MB 大小标识**，
且必须用**本仓 6.18 交付包口径**（用户定调「不是 6.18 仓库吗，名称应该是 VS010-6.18-版本号-大小标识」）：
```
VS010-6.18-<版本号>-<X.XMB>-<简述>.zip
```
| 段 | 规则 |
|---|---|
| 仓/机型前缀 | 固定 `VS010-6.18`（本仓是 6.18 固件仓，**不套主题仓 R330 的 `ZTZM-` 前缀**） |
| 版本号 | 本轮轮次版本号 `R418`（沿用历史 `VS010-6.18-…-R161.zip` 的轮次号性质，按用户定调前移） |
| MB 大小标识 | 包字节数 / 1048576；`<0.1MB` 两位小数、否则 1 位；**一律 MB、不再出现 KB** |
| 简述 | `累计补丁包` / `清空重建全包` / `累积补丁`（.patch 同名口径，不改扩展名） |

历史 `VS010-6.18-12包矩阵-9KB-R161.zip` ~ `VS010-6.18-全包-90.4MB含离线包-R169.zip` 的
`VS010-6.18` 前缀与大小标识本就是本仓现行口径；R222 起 `6.18固件仓-Rxxx-*.zip` 无标识命名、
以及 R418 初稿误套的 `ZTZM-累计补丁包-…`，均为**非现行命名，不再使用**。
> `meta` job 一次算好后经 `outputs.batch` 传给三套 `build` / `publish` / `summary`，
> 同一轮所有固件、artifact、Release tag、下载页直链完全一致；时间天然有序，一眼看出新旧，不会下错包。
> `25.12`（OpenWrt 系统版本）与 `6.18.64`（Linux 内核）保留在包名与首页，不因换时间而丢失。
> 🔴 R221-D / #56 复盘：编译 3 套全过、发布步 `exit 123` 是「扫 dist 全树 xargs 批量上传」
> 把 3 个同名 `ztjm-version.txt` 当资产 → 422 重名 → xargs 123；现改为按已校验的 `F/S`
> 显式逐份上传 6 份固件 + 页面文件单独传，元数据不进 Release。详见清单 §3.16。
> 🔴 R221-E / 现行：`publish` 已完全对齐 5.4 仓 `release` job —— `merge-multiple: true`
> 合一棵扁平树，**一条 `gh release create`** 把 6 份固件 + 3 份页面文件全作为位置参数发布，
> 不再有 `view`/`upload`/`xargs`/`clobber`，123 的结构性根因消失。详见清单 §3.17。
> 🔴 **LED 绿灯全部由本仓自己解决，主题仓不再管**：三份 DTS 绿灯存档经 `inject-dts.sh`
> 强制写编译树 + R186 三件套（`nwrt-led-wifi` initd / hotplug / `S98`）静态绿 +
> 内核 `netdev` trigger 仅 WiFi 收发闪黄；主题包 `led_boot=green` 只是声明、不执行、不依赖。
> 绿灯类问题只查本仓，不再给主题仓提建议。详见清单 §3.18 与 `nwrt/docs/LED行为.md`。
> 🔴 **所有网口都是 LAN 口（R221-I）**：三机型 4 个 RJ45 全在 `br-lan`（`lan1~lan4`），
> 02_network 不生成独立 `wan` 逻辑接口；**防火墙 / DNS 已卸载**（编译期 `firewall4`/`firewall`/
> `odhcpd`/`dnsmasq` 全 `is not set`），**DHCP 已关闭**（主题包 `dhcpd=0` + `dhcp.lan.ignore=1`）；
> `nftables-nojson`/`kmod-nft-bridge` 是二层 DHCP Snooping 通道，不是防火墙，保留。详见清单 §3.21。
> 🔴 **PPP / VPN / 隧道类插件根本不拉取（R221-J）**：三份配置源整批 51 条 `is not set`，
> `=y`/`=m` 都被 Assemble 回读硬停编拦住（`=m` 也会让 `make download` 拉源码）；
> 文件传输用官方 **`luci-app-filebrowser`**（纯 ucode 页面、`form.FileUpload` 上传、零常驻）；
> 三机型 4 个 RJ45 全是 LAN、`&gmac0` 也不再叫 WAN。除点名插件只留系统必要件，详见清单 §3.22。
> 🔴 **现行口径权威速查 · R221-K（主题仓 R384 备份真值对齐）**：出厂 `lan_proto=static`
> 三态全静态（AP/主 `.241/22`、客 `.242/22`）；SSID **`AP_WIFI`**（AP 双频）/ **`WDS-Z`**（WDS 组）、
> 密码 `12345678` / `WDS123456`、加密 **`psk2+ccmp`**、主机名 **`AP-<本机 MAC>`/`WDS-Z`/`WDS-K`**；
> **输 IP 默认就是 AP 模式及界面**（按 `/etc/ztjm/role` 分流），点「系统后台」登录切 AP/WDS 主/WDS 客，
> 主客切换 IP 随之切换；首刷 `role=ap` + `apply ap force=1` 一次落齐 IP/主机名/双频无线/加密，
> 无线不会停在上游 `OpenWrt` 默认。旧指针「第三节「刷机后实际配置与三模式清单」」为历史叫法；
> 旧值 `WDS_AP`/`AP`/`AP-WIFI`/`dhcp_fallback` **一律作废**，
> 前面各段带 R213/R218/R370 标注的推导是历史留痕，现行判据只认 **清单 §3.23**。
> 主件 `ztjm-install-suite.sh` 已同步 R384 副本（sha `28e2f720…`），15 处门禁锚点同步，
> **这是本轮编译不报红的必要动作**，其余编译链零改动。
> 🔴 **R221-V 勘误（上述主件 sha 已作废）**：主题仓 v1.0.60 合包不再装机 `/www/index.html`
> （R393/R396，运行期与 luci-base 零 clash），旧主件 34 项映射先判「缺 www/index.html」直接拒编；
> 主题仓 `firmware-integration/6.18/` 主件已进 **R393/R396**（从随包模板只补缺并前移到映射之前，
> R393 主机名断言回 `AP-$mid`）。本仓已同步这 1 个文件到 **`95d4673f…`**、门禁锚点同步，
> 转发版/shim/编译链零改动；**主题仓零改动**。现行判据只认清单 §3.34。
> 🔴 **R221-L 编译失败修复（run 51872645838 · Step 15 `Assemble .config`）**：
> `nss-tools-dwmac` → `kmod-qca-nss-ecm` 的 DEPENDS 含 `+kmod-ppp` + `+kmod-pppoe`，
> defconfig 的 `select` 强制写回这两个 `=y`，撞上 R221-J 禁拉硬停编（3 个 build job 同处挂）。
> **仅这两个内核模块 =y 放行**（源码在 linux 树内、不拉外部源码、不启 pppd、不生成 WAN）；
> `ppp`/`ppp-mod-pppoe`/`luci-proto-ppp`/`kmod-qca-nss-drv-pppoe` 仍全关，其余 PPP/VPN/隧道 `=y/=m` 仍停编。
> 51 条 off 行 = 49 条真禁拉 + 2 条 NSS ECM 豁免；主件 sha 与编译链其余零改动，详见清单 §3.24。
> 🔴 **R221-M 满速保证**：只要放行这两个 =y，编译期就强制回读
> `CONFIG_PACKAGE_kmod-qca-nss-ecm=y`（ECM 是 NSS 加速核心，6.6 段 12 项与 R211 四项原本查不到它），
> 且 `kmod-qca-nss-drv-pppoe` 仍不得被拉回；A 级 12 项 MUST、R211 四项满速件、
> 12.2/LOW 红线、25 快照/6 BDF/3 DTS 全部一个不松。编译期只锁「不掉档的必要条件」，
> 实机满速按清单 §3.22 ⑤ 用 iperf3 + NSS 规则命中验收，本仓不编造数值，详见 §3.25。
> 🔴 **R221-N（#61 两仓核验）**：线上 `06ac68e` 与本包逐字节一致、主题仓
> `v1.0.55` 的 6.18 主件 sha 同为 `28e2f720…` → **主题仓零责任、零改动**。
> 再次挂同一处是因 R221-L 放行只认 `=y`，而 defconfig 的 tristate `select` 可落 `=m`；
> 现仅对 `kmod-ppp`/`kmod-pppoe` 的 `=y/=m` 放行，命中项打进 `::error::R221-N 实际命中项：`
> 单行（annotation 直接可见具体包名，不用登录看日志）。满速护栏一个不松，详见 §3.26。
> 🔴 **R221-O（#62 整链收口）**：annotation 报出余下
> `kmod-pppox=y` / `ppp=m` / `ppp-mod-pppoe=m` —— 是 ECM→PPPoE 依赖链递归展开，
> 不是漏网插件。现**一次列全 5 个符号**精确豁免：内核件 `kmod-ppp|kmod-pppoe|kmod-pppox`
> 允许 `=y/=m`；用户态 `ppp|ppp-mod-pppoe` **仅 `=m`**（不进镜像），落 `=y` 仍停编。
> 整链真值打进日志、ECM 兜底扩到整链、主正则未放宽；镜像仍无 pppd / WAN / VPN 插件。
> 满速护栏一个不松，详见 §3.27。
> 🔴 **R221-P（#63 实机消歧）**：编译期主题包 34 项与 `luci-app-filebrowser` **都已实证进镜像**；
> 文件传输是 LuCI 页面，入口 `http://<管理IP>/cgi-bin/luci/admin/system/filebrowser`，
> ZTJM 独立界面不渲染 LuCI 菜单；下载页资产统一用 `default.html`（不再 404），
> 主题包真 tag 从 `out/ztjm-version.txt` 注入正文「本轮锁定 X」，写死 v1.0.49 作废。
> 首次刷别勾「保留配置」、写进不用的系统槽并从该槽启动，否则会"看不到主题界面"。
> 🔴 **R221-X（#1436 串口实证）**：AP 界面已正常，剩「无无线 / admin 提示密码错」。
> 时序真因：`procd - init`（~11s）比 `ath11k` 首个 probe（~33s）早 20s+，
> 原 S97 与主题包 `wifi_ensure_config()` 跑 `wifi config` 时探不到射频 → 永不建 VAP。
> 本仓 S97 改为等 `/sys/class/ieee80211/phy*` 就绪的 60s 有限后台重试（不常驻），
> 并把 `usr/bin/openssl` / S97 三件升为产物 rootfs **硬断言**（编译自己证明进固件）；
> `openssl-util` 也补进 MUST。shadow 的 admin hash 经 `openssl passwd -1` 实跑逐字吻合，
> 不是固化值错。给主题仓 5 条意见（无线时机 / wifi reload / 密码文案 / 登录页 200 误判 / mid 回退）
> 在 §3.36，主题仓本轮零改动。详见 §3.36。
> 主题仓 v1.0.55 本轮零改动；详见 §3.28。
> 🔴 **R221-Q（刷完没界面，一次性修好）**：根因是主题包 `34_ztjm-entry-guard` 属 uci-defaults、
> 首次开机跑一次就自删，保留配置/旧 overlay 会把 `/www/index.html` 与 `uhttpd.main.index_page` 盖回。
> 本仓新增 `S02nwrt-entry-heal`（每次 boot 从主题包模板恢复入口 + 幂等回正 index_page，不写界面实体），
> 并在编译成功后加 **产物 rootfs 层硬断言**（8 件 + ztjm-entry，缺一停编），不再让用户刷完才发现。
> 主题仓零动作；验 `logread | grep entry-heal`、`uci get uhttpd.main.index_page`。详见 §3.29。
> 🔴 **R221-R（#1733 实机串口实证）**：64 位引导/UBI 写槽/`lan1~lan4` 全 LAN/
> `172.10.10.241/22`/ath11k 双射频/NSS 12.2+LOW/ECM 全绿，主题包确实进镜像了。
> 四问题归仓：无线没起 → 无 radio 段 + `apply()` 只 network reload（本仓加 `S97nwrt-wifi-heal`
> 补 `wifi config` 探测段 + VAP 兜底，主题仓需修引擎 `device=` 绑定）；后台密码提示错 →
> 主题仓 `check_syspass()` 依赖 `openssl passwd`，本仓三源补 `openssl-util=y`；
> 无文件传输 → LuCI 页入口（主题仓 `admin.htm` 加按钮）；界面卡 → 无线未起致 CGI 探测阻塞。
> 详见 §3.30 与「给主题仓的可粘贴建议」。
> 🔴 **R221-S（#64 发布失败）**：3 个 build job 全绿、6 份产物齐全，只挂在 publish 的
> step 5「发布 Release」10s exit 1（无自定义 error annotation、1733 tag 未存在、权限与 5.4 一致）。
> 已把发布链收敛回 **5.4 仓认定的逻辑**：生成步输出 tag → `${{ steps.page.outputs.tag }}` →
> **一条 `gh release create`**，资产由 shell glob 直接展开；撤掉咱仓比 5.4 多出的
> ASSETS 数组 / 机型循环 / find / UBI# 魔数 / N=6 计数 / --repo。编译链一字未动，详见 §3.31。
>
> 🔴 **R221-T 测速 / 文件传输入口（不是插件图标）**：`iperf3` 编译期就装了（三源 =y +
> 产物 rootfs 硬断言 `usr/bin/iperf3`），但它是 CLI，测速按钮在主题包后台界面「⇅ 测速」
> → `ubus ztjm.speed` → 3s 单流；**R221-U 起本仓 `S99nwrt-iperf3-server`（S99 `iperf3 -s`）服务端，两端刷同款即主/客都能点测速，无需界面设置、无需手动跑 -s**；文件传输是 LuCI 页
> `http://<管理IP>/cgi-bin/luci/admin/system/filebrowser`。详见 §3.32。

> 🔴 **系统时间 = 本轮编译当天北京时间（`YYYY-MM-DD HH:MM CST`，精确到分）**：
> `meta` 唯一时钟输出 `build_disp`/`build_epoch`，build job 落 `files/etc/nwrt-build-time`
> 与 `S01nwrt-buildtime`（`USE_PROCD=0` 一次性设墙钟），零常驻、不写 UCI；
> 下载页/汇总同钟显示。NTP 客户端若可达仍由主题包自行校时。详见清单 §3.19。
光看包名就知道「系统 25.12、内核 6.18.64、第 R221 轮」，不用再翻日志猜。

### 编译与产物

| 项 | 现行口径 |
|---|---|
| 编译 | **3 机型 × 3 模式 = 9 套编译**（`vs010` / `rax3000q` / `mr3000d-ci` × `ap` / `wds-master` / `wds-client`），每套一次 make 同时出 **UBOOT 刷机包(factory.ubi) + 同模式系统升级包(sysupgrade.bin) = 18 份固件** |
| 固件仓职责 | 只出**精简满速稳定固件**：关 IPv6 网络层、DTS/BDF/已验证快照全用本仓改好的强制覆盖上游（开机绿灯、信号满格、满速）、少量硬件开机脚本；不写 `/etc/config/network`、`/etc/config/system` 等配置（**例外一**：用户 R207 点名的 `files/etc/config/ttyd`，只含 TTYD 服务项；**例外二**：R209 的 `files/etc/shadow`，只固化出厂 root 密码 hash，**不是 UCI 配置**；二者都不碰 IP/掩码/NTP/24h/主题/界面）。R193 起上游删 BDF 占位文件也由本仓存档 create 写回；**R194 起三机型 DTS / BDF / 共享 dtsi 全强制读本仓 `nwrt/board/` 存档，上游删不删改不改跟这没关系**；主题包改走 API 资产通道预下载，避免 CDN 403 导致编译失败；R195 起两件接线补丁逐字节同步主题仓 6.18 现行版，仓内不放 5.4 接线套件与补丁包文档碎片；R196 起主件同步 R346（认 25.12 `ADBd` v3 容器），编译期用本仓 `ztjm-apk-extract-shim.py` 作 `ZTJM_APK_BIN` 纯 Python 解包，保证最新主题包能落地；R197 起显式 `chmod +x` 并按官方 `ADBd` deflate 口径还原压缩层；R198 起接线补丁对齐主题仓 R347 `.htm` 独立界面真值；**现行（R212）两件接线补丁逐字节同步主题仓 R348**（主件 `9f937a9f…` / 转发版 `9cdfb981…`，34 项映射） |
| 主题与配置（R411 消歧） | 每轮从 `/releases/latest` 拉本轮最新主题包（R408 永不锁版本），轨由清单 schema 判定、不认版本号：**mode 轨（现行）**按 `matrix.mode` 拉 `ztjm-theme-<模式>-*.apk`，主题包只装界面、零配置下发（真包 11 文件树断言）；**suite 合包轨**走 `ztjm-suite` 权威合包（34 项映射 + S96 开机链，历史轨口径）。**配置全由固件仓编译期固化**：`apply-mode-profile.sh` 固化 uhttpd 入口 / shadow / wireless radio 段 / network / 主机名 / NTP / conffile，并锁定模式页签 —— 刷完即该模式，无需切换 |
| 🔴 性能底线（用户 R209 点名） | 无线信号**满格**（本机型 **2 份**专属 BDF 逐字节强制注入，三机型共 6 份，魔数 `QCA-ATH11K-BOARD`）、无线速率**满速**与有线数据**满速**（NSS 12.2 + LOW / `nss-tools-dwmac` / `nss-firmware` / ath11k 双固件 / 无线 offload）；6.6 段 12 项 A 级硬校验 + 回读步「机型专属 BDF + 满速件」双回读，掉档即停编 |
| 清理 | 仓库级全局只留最新 5 条编译条目（含其他来源）、成功后只留 5 个固件目录 |
| 交付/产物命名（R406） | `<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-UBOOT.ubi` + 同前缀 `-SYS.bin`；每机型 6 包、不标识大小；Release tag `25.12-6.18.64-<批次>` 只作下载直链 |

### 🔴 固件下载位置（编译成功后 · Releases 才是长期下载页）

**`GITHUB_STEP_SUMMARY` 的「下载页汇总」只是说明页，Actions 页的 Artifacts 是 30 天过期的编译中间产物，二者都不是 Releases。**
R214 起编译链新增 **`publish` job**：`build` 九个 job 全 success 后，把 9 套 artifact 的 18 份固件
发成一个 GitHub **Release**（tag `25.12-6.18.64-<批次>`），路径
`https://github.com/gggbin2026/OPENWRT6.18NSS-RAX3000Q-VS010/releases/tag/25.12-6.18.64-<批次>`，
或看 `/releases/latest`；`keep-five.sh` 的 `MODE=all` 只保留**最近 5 个 Release**（同时仍只留 5 条编译条目）。
> **R221 现行口径（编译发布 / 强制最新 / 全量干净）**：
> publish job 先 `actions/checkout@v4` 再下载产物（否则生成器路径不存在），生成下载页 step 带 `env.TAG`；
> 接入步 prefetch 失败或来源非权威清单直接停编（**不再回退旧三路链**），并把
> `ZTJM_PKG_TAG`/`NAME`/`SHA256`/`SOURCE` 写进 `files/etc/ztjm-release` 与 `out/ztjm-version.txt`。
> 仓内旧主题预置层 `nwrt/files/`、旧界面快照 `nwrt/vendor/ztjm-theme/`、未调用旧链脚本共 **147 份已清空**，
> 装机唯一来源是主题仓 `ztjm-suite` 最新单包；现行命名 `<机型>-6.18-<AP|W-Z|W-K>-6.18.64-<YYYYMMDDHHmm>-{UBOOT.ubi,SYS.bin}`、门禁 `363/363`。

> **主题包版本口径（R220）**：编译期由 `ztjm-prefetch-api.py` 读主题仓
> `/releases/latest/download/latest-release.json` 权威清单，再用【精确资产名】走 API 拿 asset id；
> 清单 tag == API latest tag == 资产名版本、文件 sha256 == 清单 sha256 == `.sha256` 资产三方强校验，
> 清掉 DEST 残留旧包，stamp 写 `ZTJM_PKG_TAG` / `ZTJM_PKG_NAME` / `ZTJM_PKG_SHA256`，
> Actions 汇总打印 tag + 包名 + sha 前 12 供主题仓一眼核对。**版本号不写死**，核验时主题仓 R373 / v1.0.49；
> 主题仓推 `v*` 新发版后必须重编，否则 R368~R373 一行都进不了镜像。

### 🔴 4 网口全内网（R219 现行口径）

物理 4 个 RJ45（`lan1~lan4`）全部在 `br-lan`；编译期 `02_network` 的 `cucc,vs010` 档只设 lan、
不生成独立 `wan` 逻辑接口，`cmcc,rax3000q`/`cmcc,mr3000d-ci` 档本轮不动。主题仓 R372 按桥成员显示恰好
4 张卡、`speed=-1` 显示 `--`。详见 `VS010-6.18-配置清单-R179.md` §3.10。

🔴 **R218 下载页修复（对齐 5.4 仓体验）**：publish job 调 `nwrt/scripts/ci/make-release-page.py` 生成
`固件下载页.html`（卡片页：每机型 × 模式一张卡、`-UBOOT.ubi` + `-SYS.bin` 各一个 **⬇ 下载** 按钮）、
`release-body.md`（**GitHub Release 介绍页里表格直接点 [⬇ 下载] 直链**）、`step-summary.md`（Actions 汇总页同款直链）、
`sha256sums-all.txt` 与 `download-summary.json`；三处直链都指向本 Release 里真实存在的资产，缺产物如实标「本次未产出，不提供假链接」。
页面还写全 64 位 U-Boot / 1.8V TTL / UBI 卷语义、R370 首刷直落 `.241/22`、NTP 服务端 `172.10.10.254`、
选模式配置表、性能底线与逐字节校验；**在下载页内就能下载**，不用再去 Artifacts 翻。
之前 Releases 页空不是编译失败，是**推倒收敛时把发布 job 弄丢了**：产物只到 `actions/upload-artifact`，
而 keep-five 仍在清理 Release；旧 tag `fw-6.18NSS-*-split` 是旧发版留下的孤立 tag，不是 Release。

### 🔴 R217 实机串口核（无线没起 / IP 仍是 192.168.1.1）

完整串口日志显示 ath11k 双射频、NSS 12.2-156 LOW、ECM、UBI squashfs 全部正常起来，
**BDF 串用与固件编译错已排除**；无线无 VAP、`br-lan` 仍是上游默认 `192.168.1.1/24`，
是主题包 `S96ztjm-role → ztjm-role boot → apply()` 开机收敛链没跑的同一根因
（`set_ip` 与 `wireless_ap` 在 `apply()` 里前后脚）。TTL 紫框现在会在实际 IP ≠ 出厂地址时
提示「跑 `ztjm-role boot` 后查 `uci show network.lan`」，且版本戳已压成单行不再撑破框。

🔴 若 `http://192.168.1.1` 打开是「网上营业厅 / 10010 / SK-D740-C」之类页面，
**不是本固件或主题包的页面**（两仓全文无该字样），是同网段其它设备或浏览器缓存；
本机入口应为主题包登录页。逐行归因见现行清单 3.8 节。

> 🔴 **R218 现行指针（主题仓 R370 / v1.0.49 已上线）**：上一节「R217 实机串口核」是 R213 产物时代的**历史归因快照**。
> 主题仓 R370 已把开机收敛落到 `30_ztjm-role` 的 uci-defaults 直调 `ztjm-role boot` +
> `99-ztjm-lan-fallback` hotplug 第二触发点 + `lan_baseline_selfcheck()` / `entry_ready_check()` 末位兜底；
> 首刷由 `set_ip_static_baseline()` 直落 static `172.10.10.241/22`；`stp_eff()` 角色自适应（AP/首刷关 STP、WDS 双路径开）；
> 登录闸 / `ui-entry-pending→chosen` / `encryption=psk2` / `board.json` 型号回退均已发版。
> **刷机请用本次编译拉到的 v1.0.49 口径包**；固件仓编译链与两件接线主件 sha 未变（R370 刻意不动）。
> 🔴 **R221-K 勘误（主题仓 R384）**：上面这段是 **R370/v1.0.49 时点指针**。R384 起出厂
> `lan_proto=static`、SSID `AP_WIFI`/`WDS-Z`、加密 `psk2+ccmp`、主机名 `AP-<本机 MAC>`/`WDS-Z`/`WDS-K`，
> 输 IP 默认 AP 界面、首刷即下发无线；**主件 sha 已同步 `28e2f720…`（不再是 `9f937a9f…`）**。
> 现行口径见上方 R221-K 速查与清单 §3.23；本段保留仅供旧包排查。

### 🔴 测速能力：编译期带 iperf3（R216）

主题包自带「桥接链路测速」，但它是 noarch 脚本包、**不含测速二进制**：
`ztjm-role` 的 `speed_once()` 能力检测 `iperf3`，缺失就明确报「固件未安装 iperf3」，绝不编造 Mbps。
所以 **R216 起固件编译期放行 `CONFIG_PACKAGE_iperf3=y`**（三份 seed/fragment 统一、gen-config 硬校验）。
🔴 别在刷机后 `apk add iperf3`：离线固件无索引，会踩 R362 的 `no such package` 同款坑。
用测速还需**对端跑 `iperf3 -s`**；目标 IP 留空自动取对端，测的是桥接链路吞吐不是外网宽带。
iperf3 不常驻、不启服务，只在点测速时 `timeout 8 iperf3 -c <对端> -t 3 -P 1`，不影响精简/不死机。

### 🔴 实机三症状诊断（能进系统，但一直刷 / 型号 `--` / 仍是 192.168.1.1）

> **R218 勘误**：本节是 R215 时代的历史诊断链；其中「S96 开机收敛链没跑 / 每秒刷新回环」在主题仓 R370 / v1.0.49
> 已由 uci-defaults+hotplug 双触发点、`ztjm-entry` 登录闸（去 meta refresh）、`apply_lan_pending` 串行修复。
> 保留原文仅供历史留痕与旧包排查，**不要拿它当现行包的故障判据**。

这**不是编译失败**：装配树 50 文件、R348 主件 34 项映射、`S96ztjm-role` 软链、`ztjm-data` CGI 都在编译期回读过。
根在**主题包运行期开机收敛链**：出厂 `lan_proto=dhcp_fallback` 由 `S96ztjm-role` → `/usr/sbin/ztjm-role boot`
→ `set_ip()` 落地；boot 没跑或被 `already` 跳过，`network.lan` 就保持上游静态默认 `192.168.1.1`。
设备型号取 `/tmp/sysinfo/model` → `pretty_hostname` → `/proc/device-tree/model`，三处都空按主题仓铁律显示 `--`（不编造）。
取数 `/cgi-bin/ztjm-data` 不通时前端保留 **1s 时钟心跳 + 5s 链式取数重试**，看起来像"每秒都在刷新"；
未登录 LuCI 时 `requireLogin()` 跳 `/cgi-bin/luci` 也可能形成跳转循环。

🔴 **TTL 里立即自救**（只读诊断）：
```
uci show network.lan                  # 看地址真值
/usr/sbin/ztjm-role boot             # 或 ztjm-role ap：手动跑一次开机收敛
curl -s /cgi-bin/ztjm-data | head -c 300   # 看取数 JSON 是否通
cat /tmp/sysinfo/model               # 看型号源；ls -l /etc/rc.d/S96ztjm-role 看 S96
```
手跑 boot 后立刻变对 → S96 开机链没跑（**R215/R217 历史诊断口径**；主题仓 R370 已修 uci-defaults/hotplug 双触发点，见上方 R218 现行指针）；CGI 404/500 → ztjm-data 落地/可执行位问题。
固件仓 **R215 已在编译期把 S96→init.d→uci-defaults→引擎→CGI→ztjm 真值整条链逐项回读**，并继续**不写 `/etc/config/network`**。

### 🔴 刷机后实际 IP 与配置（务必先看）

**编译出来的固件，刷机后的实际管理 IP 不是固件仓写死的，而是主题仓库安装包 `/etc/config/ztjm` 里的值。**
固件仓只在编译期写 `files/etc/sysctl.conf` 关 IPv6，不写 `/etc/config/network`、不写 `/etc/config/system`。
首次开机由主题包 `30_ztjm-role` 只在缺失时写 `/etc/config/ztjm`，`S96ztjm-role` 跑 `ztjm-role boot`
把配置回灌进 uci；之后在界面「配置」页改、点保存（`cfgsave`）就写入用户值，开机不再 force 回滚。

出厂基线：管理 IP `172.10.10.241`（WDS 客为 `.242`）、掩码 `255.255.252.0`、网关 `.241`、
附加管理 IP 别名 `.254`；NTP **客户端模式**（当前主题仓服务端 `172.10.10.254`）、24 小时制；
🔴 **出厂 `lan_proto=static` 三态全静态（R384 现行口径，清单 §3.23）**：首刷 `role=ap` + `apply ap force=1` 一次落齐 IP/主机名/双频无线/加密，**直接 static `172.10.10.241/22`**，不经「先切 dhcp 再回落」；WDS 主固定 `.241`、客 `.242`（主客切换 IP 随之切换）。旧 `dhcp_fallback` 出厂值已作废，仅用户日后显式 `uci set ztjm.global.lan_proto=dhcp_fallback` 并走 `apply()` 时生效（无 DHCP 由 `lan_fallback_check()` 回落 `.241/22`）。
**所以首刷实际管理地址就是 `172.10.10.241`**（WDS 客 `.242`）；本机不发 DHCP，电脑手动设同段 `172.10.10.x/22` 才 ping 得通管理页。
**本机不发 DHCP**（服务端 `dnsmasq`/`odhcpd` 停且 `dhcp.lan.ignore=1`）；R384 起设备自己也不做 DHCP 客户端（`lan_proto=static`），两者口径一致不矛盾。

**在界面选择模式后，SSID、DHCP、无线频段会随之变更或关闭**（不是编进固件的两套固件）：

| 模式（角色） | 管理 IP | 5G SSID / 形态 | 2.4G | DHCP 服务端 | 防火墙 | 其它 |
|---|---|---|---|---|---|---|
| WDS 主 `master` | `172.10.10.241/22` | **`WDS-Z`** / `WDS123456` / `psk2+ccmp` / AP+WDS 4addr (`wds=1`, HE160) | **整段关** | **关闭**（dnsmasq/odhcpd 停） | 关 | STP 开（R370）；主机名 **`WDS-Z`**；5G trusted 上行，不下发 DHCP 拦截 |
| WDS 客 `client` | **`172.10.10.242/22`** | 连 **`WDS-Z`** / `WDS123456` / STA+WDS (`wds=1`，可锁 bssid/信道) | **整段关** | **关闭** | 关 | STP 开（R370）；主机名 **`WDS-K`**；下挂终端从上级 DHCP 正常拿 IP；主客切换 IP 随切 |
| AP `ap`（默认） | `172.10.10.241/22` | **`AP_WIFI`** / `12345678` / `psk2+ccmp` / 纯 AP (HE160) | **`AP_WIFI`** / `12345678`，HE40 | **关闭** | 关 | **STP 关**（R370 角色自适应：AP 单上行）；主机名 **`AP-<本机 MAC>`**；**下发无线侧 DHCP Offer 拦截**（防私开 DHCP） |

三模式共同（**R384 现行真值**）：`network.lan.proto=static`、`psk2+ccmp`、仅 802.11ax、28dBm、自动信道、
IPv6 关、NTP 客户端服务端 `172.10.10.254`、24h、开机绿灯、
`dhcp_snooping=1`、失联回滚 30s、切换只 `wifi reload`（动 IP 才 network reload）。
**输 IP 默认按 `/etc/ztjm/role` 分流进 AP/WDS 界面**，去系统后台登录切模式、主客切换 IP 随之切换（清单 §3.23）。
逐项真值与"哪个键管哪一项"见 `VS010-6.18-配置清单-R179.md` §3.23（唯一现行判据）；
下载页（Actions 汇总）与 Release 正文同样列出该表，刷前请对照。

### TTL 串口（能正常显示、能操作）

VS010 串口 **1.8V**，3.3V USB-TTL 必须加电平转换、禁止直连；`ttyMSM0 115200n8`。
首次刷 / 救砖：U-Boot 救援页 → 固件更新 → 把 `factory.ubi` 写进**不用的那个系统槽**（UBI 卷镜像，不是 raw `.bin`；别改扩展名、别按 `.bin` 整片写 mtd），另一个槽留退路。
登录后显示之前的**紫色双线框**（沿用 `etc/banner` 风格）：框里继续用亮紫高亮**设备真实 IP**
（`br-lan` 实际地址 / `/etc/config/ztjm` 真实配置，如 `172.10.10.241`，不写死不瞎编），
并显示真实账号（`/etc/passwd` uid 0）、登录密码真值状态（`/etc/shadow` 判定：未设置/锁定 ·
出厂默认 admin · 已修改，不编造明文）与 🔴 **请及时修改登录密码**（`passwd` / 系统→管理权）提示；
其余显示真实掩码、角色、版本与操作命令（`uci show ztjm` / `ztjm-role boot` / `wifi status`）。
显示片段不写 uci、不写 `/etc/config`、不启服务、零常驻，配置真值全由主题包定。
编译页面条目按仓库全局只留最新 5 条（含当前 run），其他来源条目一并清理。

### TTYD 网页终端（正常登录 · 正常使用 · 正常显示 · 零报错）

`:7681`（LuCI → 服务 → 终端 / 直连 `http://<设备真实 IP>:7681`）。服务配置固化 `option command '/bin/login'`
（官方真实认证，**不用** `-f root` 免密后门），**不绑 interface** 以规避官方 issue #18525
「IP 变化后服务不可用」：主题包切模式 `.241↔.242` 后终端照常能进。出厂 `/etc/shadow` 已按 R209 **真的固化 `admin` 的 hash**，`/bin/login` 出厂用 `admin` 登录（不是免密放行）；
按紫色框 🔴 提示 `passwd` 改密后，用真实新密码登录，全程真值不瞎编。详见下一节。TTYD 登录 shell 走 `/etc/profile` → `/etc/profile.d/`，紫色框按真实终端列数自适应，
窄屏也正常显示、零转义报错。

🔴 口径例外（R212 消歧）：R191 起固件仓不写 `network`/`system` 等 UCI 配置，**例外一** `files/etc/config/ttyd`
是用户 R207 要求下授权的 TTYD 服务项；**例外二** `files/etc/shadow` 是 R209 的出厂 root 密码 hash，
**不是 UCI 配置**。二者都不碰 IP/掩码/NTP/24h/主题/界面。

### 出厂默认密码 admin 与 TTL 显示口径（用户 R209 定调）

R209 起出厂 `/etc/shadow` **真的固化了 `admin` 的 hash**（`files/etc/shadow`，只换 root 第二字段，
其余 4 行逐字节取自上游 `base-files`），所以「默认密码 admin」是**真实值**，不是 TTL 框里编出来的字面量：
TTYD `:7681` / TTL / SSH 走官方 `/bin/login`，出厂就用 `admin` 登录。

- **没改之前**：紫色框显示 `默认密码 admin`，并**每次登录都**给 🔴「这是默认密码，请及时修改登录密码：
  `passwd` / 系统→管理权」提示（用户原话「他没改之前你要老提示他」）。
- **人家改完以后**：`passwd` 一改，`/etc/shadow` 第二字段就变；紫色框的密码行与默认密码提示
  **整行不显示**——「一进 TTL 大家都一知道密码」的口子直接堵死，也不再显示任何密码明文。
- **想查密码状态**：框内给 `grep '^root:' /etc/shadow`（只看得到 hash/状态，明文系统不存、不反查、
  不编造）；这正对应用户「你可以通过命令去查密码啊」。
- 首页 `root / admin` 是 R135 时代原文（按 R182 要求保留、不作判据）；紫色框三态里
  `未设置/锁定` 只是异常态兜底（给出 🔴 设置密码提示），`已修改` 态不打印任何密码。

### 首页介绍与清单

README 与四份清单/契约列为**固定文件**，覆盖脚本、日志合并、引用同步一律不替换、不改写、不删除；
本小节与配置清单属"只追加/收敛现行口径"的例外，按 R192 要求执行。

> 〔R221-C 勘误〕本文涉及 `nwrt/files*`、`theme-ztjm.fragment`、`ztjm.feed.snippet`、
> `verify-rootfs*`、`sync-files.py` 等**均为分固件/UBNT 时代历史正文，不作为现行判据**；
> 上述实体已全部删除，现行口径见 `VS010-6.18-配置清单-R179.md` §3.13 与唯一主日志 `## R221-C`。

## R432 · #76 编译失败：编译步重复 defconfig 静默判红（已修）

`ae13e8c` 的 #76 九个 job 全挂「编译」步首行 `make defconfig 2>&1 | tail -30`：
默认 shell 带 `-eo pipefail`，失败即静默 `exit 1`，错误被 `tail` 吞进需登录才能看的
日志；`.config` 其实已由 Assemble 步首次+二次 defconfig 成功生成。修法：编译步删
重复 defconfig 直接进 `make`；`assemble-config.sh` 二次 defconfig 失败由 `::warning::`
改为 `die` + 完整日志，正确性收口在 Assemble 步。详见 `最新配置清单-R408.md` §9.26。

## R433 · #77 编译失败：探测型赋值在默认 shell 下静默判红（已全量加固）

`bash --noprofile --norc -e -o pipefail {0}` 会把「赋值里的 `find | head`」返回值当赋值
退出码；`build_dir` 早期不存在即静默 `exit 1`。已把全仓 19 处同构探测行统一加 `|| true`，
并在门禁加动态扫描键防第三次复发。详见 `最新配置清单-R408.md` §9.27。

## R434 · 上游更新评估：不换底板，只加护栏

上游 `h3c-magic` 已由 `1ccf836` 更新到 `006eb8a`（内核 6.18.64→6.18.68、pre.9、
4406 文件改动）。本仓保持已验证 PIN + 25 份快照，不擅自跟进；新增 R434 内核锚点
守卫防「跟进后产物名仍写旧内核」的静默失真。完整评估数据与将来跟进的 6 步清单见
`UPSTREAM-SYNC.md` §R434、`最新配置清单-R408.md` §9.28。

## R435 · 主题仓 R413~R416 更新适配（装配零缺口 / 护栏补齐）

主题仓 main 已补记到 R416，但最新 Release 仍是 v1.0.65；固件仓按权威清单拉最新包，
不拉主题仓源码。用 main 真包跑三模式全链 30/30 PASS。本轮补三处护栏：取数链实证
真接 rc、`ip-full`（R413 网络页接口/路由真值）、`authed`/`ports`/`operstate` 契约字段与
`?v=` 页面资源落点。详见 `最新配置清单-R408.md` §9.29。

## R437 · #78 编译失败根治：源码包「编译前拉齐 + 多镜像兜底 + 失败早停」

#78 的 13 个 job 里 7 套成功、2 套（`mr3000d-ci/wds-master`、`vs010/wds-client`）
挂在「编译」步，8 条 error 全是同一条级联：`dl/ath11k-firmware-2024.10.14~15f05012.tar.zst`
下载失败 → `package/firmware/ath11k-firmware/compile Error 1` → `world Error 2`。
9 套并发各自撞官方源，2 套被限流；旧 `Download sources` 步只 `::warning::` 继续，
真失败拖到 2 小时后的 make world 才炸。**R435 补丁已上传成功且生效**（线上
`95d19cd` 与 R435 树零差异，7 个成功 job 的 24 step 全绿），与本次失败无关。

修法：新增 `nwrt/scripts/ci/prefetch-dl-critical.sh`——从下载日志解析失败包 +
叠加编译树关键包 PKG_SOURCE，按三个官方 sources 镜像与 `PKG_SOURCE_URL` 逐个
curl 重试、`PKG_HASH` 为 64 位 sha256 时严格校验；`Download sources` 失败即调兜底
并 `make download -j1` 复核，仍缺件在**下载步** `::error::R437` 早停并打印缺件名；
编译步首轮失败也复用同一脚本（不硬拒编，保留三次重试语义）。门禁 R437 两键、
清单 §9.30、两份 build.yml / ci-gate / CHECKSUMS 同步。R431~R435 链、拉包/装配/
发布链、主题仓、5.4 仓一字未动。

## R438 · #79 编译失败根治：兜底脚本永不判红，唯一裁判是 make download

#79（head `4370dd48` = R437 树）9 套 job 全挂在 STEP16「Download sources」、
各 3 errors + 8 warnings = 11 标注、7 分钟早停 —— R437 的"下载步早停"确实
生效了（不再拖 2 小时），但**护栏自己成了新拒编点**：R437 兜底脚本第 ② 步
把 Makefile 的 `PKG_SOURCE` 字面串直接当文件名，OpenWrt 的 backports 写的是
`backports-$(PKG_SOURCE_VERSION).tar.zst`（含未展开 Make 变量），被当真缺件去
三个镜像下载 → 必然全失败 → 脚本 `exit 1` → 下载步 `|| exit 1` → 9 套全停。

**结构性根治（一次性）**：兜底脚本新增 `valid_fn()` 统一过滤（只允许
`[A-Za-z0-9_.+~-]` + 白名单扩展名，含 `$`/`(`/`)`/`/`/空格一律丢弃），
且**永不 `exit 1`、永不 `::error::`**——全镜像失败只 `::warning::` 汇总返回 0；
下载步改 `|| true`，**唯一裁判 = `make download -j1` 的 rc**：复核成功即编译
（dl/ 实际齐了就行），复核仍失败才由工作流 `::error::R437` 在下载步早停给缺件名。
这样"护栏误判"在结构上不可能再杀编译。门禁 R438 两键、清单 §9.31、主日志
`## R438` 章节记录两份 build.yml / ci-gate / CHECKSUMS 同步；R431~R437 链、拉包/装配/
发布链、主题仓、5.4 仓一字未动。

## R439 · #80 编译失败根治（真因到底）：.config 先于 make download

#80（head `ccf3ef28` = R438 树）9 套全挂 STEP16「Download sources」，2 errors + 7 warnings；
错误原文：
```
For a resolution refer to Documentation/kbuild/kconfig-language.rst
subsection "Kconfig recursive dependency limitations"
ncurses: cannot initialize terminal type ($TERM="unknown"); exiting
make[1]: *** [include/toplevel.mk:170: menuconfig] Error 1
make: *** [include/toplevel.mk:128: .config] Error 2
```
**这才是一直没挖到底的根因**：`include/toplevel.mk:129-133` 的 `.config` 规则在
`.config` 不存在或没有 `CONFIG_HAVE_DOT_CONFIG` 时调 `menuconfig`（mconf/ncurses），
CI 无终端 `TERM=unknown` 必失败。而本仓 workflow 把 `Download sources` 放在
`Assemble .config` **之前** → 下载步时权威 `.config` 还没生成 → `make download`
先撞 `.config` 目标 → menuconfig 退出 → 源码包从未在下载步拉齐。
#78 时该失败被无 pipefail 的 `tee|tail` 吞掉（STEP16 假 success），到编译步才以
`dl/...tar.zst Error 1` 暴露；R437 加 `set -o pipefail` 后暴露在下载步，
R438 的 `make download -j1` 裁判又把它误判成"关键源码包未拉齐"。

**一次性结构性根治**：把 `Assemble .config` 整个 step 移到 `Download sources` 之前
（顺序 回读 → Assemble → Download → 编译）。权威 `.config` 由 gen-config +
两次 `make defconfig` 先生成（带 `CONFIG_HAVE_DOT_CONFIG=y`，非交互），
`make download` 不再触发 menuconfig，R437 的 pipefail / R438 的兜底不判红 /
`make download -j1` 唯一裁判 / 早停给缺件名全部保留且从此代表真实下载结果。
门禁 ㊲ 顺序契约与 R437 键同步、新增 ㊿·R439 两键、清单 §9.32、主日志 ## R439、
两份 build.yml / ci-gate、CHECKSUMS 同步。R431~R438 链、拉包/装机/发布链、
产物名与 18 份结构、主题仓、5.4 仓一字未动。

## R440 · 日志整合消歧 + 刷机后登录链产物层实证

首页/下载页改「一眼看懂 + 历史细节折叠」，消除 `index_page=index.html` 等旧轨歧义；
补产物 rootfs 层 `/etc/shadow` admin hash、`usr/bin/openssl` 可执行、`svc_enable rpcd`
三项硬断言与 `openssl passwd -1` 同口径实跑，闭环 5.4 仓同款「后台输 admin 报错」链。
详见 `最新配置清单-R408.md` §9.33 与唯一主日志 `## R440`。
