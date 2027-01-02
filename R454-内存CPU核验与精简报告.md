# R454 核验报告 · 内存/CPU 占用逐行核验与精简

## 一、核验结论

**刷完机显示内存 60% 左右，主因不是本仓塞了多余插件，而是 256MB 板 + NSS 卸载固件 + zram 压缩交换 + 基础服务 + 界面取数的固定成本。** 全仓 93 文件逐行核验后，编译进镜像的包已被门禁逐件硬断言绑定，没有"顺手带进来的大件"；uhttpd 并发/超时、开机链、自愈链、日志链都已收敛，不存在无限循环或后台常驻轮询。

真正还能精简、且安全有效的是**运行期频率**：界面每 5 秒跑一次 13 段全量真值采集（单次 CGI 1048 行、涉及数十次外部命令），页面常开时形成周期性 CPU 尖峰。本轮把三模式出厂 `poll_interval` 从 5s 调到 15s（合法域 3~60s），CPU 尖峰降到原来约三分之一，其余口径一字不动；并新增 P1~P6 六项护栏防止回退与偷偷加常驻。

## 二、证据链（逐行分类所得）

| 面 | 数量 | 说明 |
|---|---|---|
| 全仓文件 | 93 | 72 个纯文本逐行核；21 个二进制（BDF/U-Boot/备份包/PDF）无运行期文案 |
| 编译期 =y 包符号 | 63 种（含上游基底与片段交叉出现） | 其中本仓第 4 片段 `wds-ap.fragment` 固定 31 件，全部被门禁 R181/I5/D/E 组硬断言绑定 |
| 编译期显式关闭真值行 | 271 条 | `# CONFIG_X is not set`，O6 固化，一条不少 |
| 编译期注入运行期文件 | 14 件 | sysctl、ttl-login、ttyd、3 个 initd、nwrt-speed、rpcd/ztjm、ACL、CGI 等 |
| 开机 rc.d 软链 | 5 条 | S01 时间、S02 自愈、S50 uhttpd、S97 无线自愈、S99 iperf3 服务端 |
| 主题包形态 | 14 文件 | 现行三模式包，含 `ztjm-data` CGI 与 `ztjm.js` 取数引擎 |
| 前端定时器 | 1 个 1s 表 + 1 条链式 setTimeout | 链式调度（上次请求完成才排下次）、inflight 闸、隐藏页停表；零 setInterval 轮询、零 crontab |

## 三、分级核验清单

### A 类 · 可安全精简（本轮已改）

**A1 界面取数轮询 5s → 15s（唯一真正的 CPU 热点）**
- 位置：三份 `nwrt/config/ztjm-mode-profiles/*.conf` 的 `option poll_interval '5'`；由 `apply-mode-profile.sh` 原样 cp 成 `/etc/config/ztjm`，主题包 `ztjm-data` 的 `poll_interval()` 读它随响应下发，`ztjm.js` 的 `applyPoll()` 改下一次链式 setTimeout 间隔。
- 机理：每次请求由 `/cgi-bin/ztjm-data`（1048 行）跑 13 段全量采集，规模参考：awk 59、ip 39、cat 28、uci 24、iwinfo 23、jsonfilter 12、iw 11、grep 10、brctl 3、df 2 处；含 `iw dev station dump`、`iwinfo info/txpower`、`brctl showmacs`、`ip -4 addr/route/neigh`、`uci show wireless`、`/proc/stat` 相邻采样等。5s 一次在 256MB 低频 CPU 上就是周期性尖峰。
- 改法：三份统一 15（合法域 3~60，非法值才回退默认 5）。**不改**前端链式 setTimeout/inflight 闸/隐藏页停表、**不新增**定时器、**不改**采集段数与契约字段，13 段真值照旧全采，只是频率降到 1/3。
- 边界：只在浏览器打开界面时生效；固件后台没有这条轮询，不开页面时 CPU 不受它影响。

**A2 iperf3 服务端职责文案去歧义**
`nwrt-iperf3-server.initd` 原写"有限生命周期"，实际是 `START=99 / USE_PROCD=1` 的 `iperf3 -s` 测速对端常驻（WDS 两端点测速要对打），空闲零负载、`respawn 5 5 5` 有限保活。改职责行为"测速对端常驻，空闲零负载"；与 gen-config 里"iperf3 仅点测速时单次 3s 单流，不常驻"（说的是客户端 `iperf3 -c`）不再互相打架。逻辑零改动。

### B 类 · 固定成本（占住 60% 的主体，不可删）

- **NSS 卸载固件预留**：`CONFIG_NSS_FIRMWARE_VERSION_12_2=y` + `CONFIG_NSS_MEM_PROFILE_LOW=y` 已是 256MB 板的最低档；12.5 / MEDIUM / HIGH 被 gen-config 与 build.yml 双向硬停编。NSS 固件与描述符预留属上游/硬件固定成本，本仓无法再压，也不该压（压了丢硬件加速）。
- **zram 压缩交换**：`zram-swap` + `kmod-zram` + `vm.swappiness=100` / `vm.vfs_cache_pressure=200` / `vm.min_free_kbytes=4096`（R448 实机四链修复成果）。swappiness=100 会让内核积极把匿名页换进压缩盘，压缩后仍计入"已用"，**这正是"60% 观感"的一大来源，但它不是泄漏**：真值看 `MemAvailable` 与可回收页缓存，不是 `free` 的 used 列。关掉 zram 会让 256MB 板在 NSS + hostapd + LuCI 同时工作时更容易 OOM。
- **页缓存 / tmpfs / squashfs**：rootfs 只读压缩，overlay 与 `/tmp` 上的 CGI 前值缓存（`/tmp/ztjm-cpu.prev`，固定覆盖不增长）会随时间涨到稳定值，属正常可回收缓存。
- **必需常驻进程**：uhttpd(S50)、rpcd、dropbear、ttyd、hostapd/wpad-mesh-mbedtls、netifd、ubusd，以及白名单内唯一的 procd 常驻 `iperf3 -s`(S99)。每一件都被门禁硬断言绑定：uhttpd/rpcd/ttyd/dropbear/bootstrap/zram 在 gen-config 的 12 项 MUST；rpcd/uhttpd-mod-ubus/ip-full/iw/iwinfo/jsonfilter/ubus 在 R416/R435/R417 取数链断言；iperf3/openssl-util/luci-app-filebrowser 在测速与文件传输断言。
- **中文与时区**：luci-i18n-base-zh-cn、zoneinfo-core/asia，体积极小，是中文界面与 24h/上海时区的真值来源。

### C 类 · 已收敛（无需再动，动了反而判红）

- 编译期剔除 PPP/VPN/隧道 60+ 项、单机型（另一机型打开会撑爆 256MB rootfs）、luci-app 白名单仅 ttyd/filebrowser 两件、luci 元包断链。
- uhttpd 并发/超时收敛：`max_requests 8` / `max_connections 64` / `max_requests_per_source 4` / `script_timeout 15` / `network_timeout 15` / `http_keepalive 10` / `tcp_keepalive 1`；R423 备份同款键逐项硬断言。
- 开机链全部有限：S01 一次性时间固化（USE_PROCD=0）、S02 幂等 enable、S98 绿灯唯一写者 `default-on`、S97 射频稳定窗口 `MAXTRY=30×2s` 与 VAP 检查 `8×3s`、`rc.local` 后台等 phy + `sleep 10` + `wifi up` 不阻塞、hotplug 同向保绿。
- 日志：`logger -t` 与 `echo >>` 均为开机/事件一次性，全仓仅 1 处固定覆盖写 `/tmp`，无无限增长文件。
- LED netdev 采样 `interval 50` 的内核 20Hz 定时与 S98/hotplug 绑定，是 R428/R429 闪黄灯实机效果的实现，非异常占用。

### D 类 · 可选精简（需实机 A/B 拍板，本轮不动）

1. `vm.swappiness=100 → 60~80`：可减少不必要换页、降低"已用内存"观感与换页 CPU 抖动；但 256MB 板 OOM 余量变薄，**必须先跑几天 `dmesg | grep -iE 'oom|killed|reset'` 再定**。
2. LED `interval 50 → 100/200ms`：内核采样 20Hz → 10/5Hz，省一点 CPU，闪灯灵敏度下降。
3. 摘 `luci-compat`：需先确认 `luci-app-filebrowser` 在 25.12 是否仍依赖兼容层；门禁未把它列进 MUST，但 defconfig 可能按依赖拉回，属"实机验证后再动"。
4. 主题仓侧把 13 段采集拆分段/缓存：本仓不能改主题包，只能提建议。
5. `iperf3 -s` 改按需启动：会让 WDS 两端点一下即出桥接速率的功能失效，不建议。

## 四、本轮落地改动

| 文件 | 改动 |
|---|---|
| 三份 `ztjm-mode-profiles/*.conf` | `option poll_interval '5'` → `'15'` |
| `nwrt-iperf3-server.initd` | 职责行去歧义（逻辑零改动） |
| `ci-gate.sh` | 新增 P1~P6 护栏（85 → 91 项） |
| `更新日志-完整.md` / `更新日志.md` / `README.md` / 本报告 | 轮次同步到 R454、追加详细节 |
| `CHECKSUMS.sha256` | 按新树重算 |

P 组护栏：P1 三模式 15s 且合法域一致；P2 零 setInterval/crontab、无新增常驻；P3 内存 sysctl 与 uhttpd 收敛口径未回退；P4 常驻白名单闭合（仅 iperf3 -s 一件 USE_PROCD=1）；P5 LED 采样与 S97 有限上限仍在；P6 fragment 31 件锁定，不偷偷加插件也不误删取数链依赖。

## 五、实证

- 门禁 **91/91**、原则 6/6、CHECKSUMS 逐项 0 失败；YAML 可解析、全部 sh/initd/hotplug/cgi `sh -n`、py ast、json 可解析、run 块 bash -n 全过。
- **conffile 生效实桩**：`apply-mode-profile.sh ap` 生成的 `/etc/config/ztjm` 与真值源逐字节一致，读出 `poll_interval '15'`；主题包 `poll_interval()` 函数实跑返回 15，`ztjm.js` 的 `applyPoll()` 合法域判定 `15*1000` 命中，链式 setTimeout 与隐藏页停表口径不变。
- **取数链/产物层实桩**：rootfs 取数链校验器 `rc=0`；下载页生成器出 5 份页面产物 + 日志恰好 2 条。
- **P 段负向实桩**：临时副本把 conffile 塞回 5 → P1 精确判红；塞入 `setInterval(` → P2 判红；其余项仍过。
- 编译链逻辑零改动：本轮仅 4 个文件有内容变化（3 份配置各 1 行、1 个 initd 职责行），加门禁新增 P 段；无条件、变量、流程改动，二进制与板级真值逐字节不动。

## 六、实机验收命令（刷后自查，判断 60% 是不是真紧张）

```sh
free; cat /proc/meminfo | grep -E 'MemTotal|MemAvailable|Cached|Slab|SReclaimable|SwapTotal|SwapFree'
ps w | head -40; top -bn1 | head -20
cat /sys/block/zram0/compr_data_size /sys/block/zram0/orig_data_size 2>/dev/null
dmesg | grep -iE 'oom|killed|reset'; logread | grep -iE 'oom|killed|reset'
```

判据：看 `MemAvailable` 而非 `free` 的 used 列；`SReclaimable`/`Cached` 大说明是缓存可回收；zram 的 `compr_data_size` 说明有多少匿名页被压缩存放；连续几天无 oom/killed/reset 且 loadavg 平稳，就是稳态。若 `MemAvailable` 长期低于 20MB 或出现 oom，再考虑 D 类第 1 项并回退观察。

## 七、如实边界

- 本轮不改固件内容、不改出厂真值、不新增判红点、不删任何包；产物与 R453 同口径，下轮正常 Run workflow 即可。
- 主题包体是沙盒按现行三模式包源码形态构造的实桩（出口对 `release-assets.githubusercontent.com` 403，未下载线上包体字节）；契约与 14 文件树由编译期清单 sha、`.sha256` 资产与文件 sha 三方校验兜底。
- 未跑 9 套真 `make world`、未实机复刷；"60%" 的具体构成为按配置与进程面的推算，需按第六节命令在实机上确认。R454 只保证"不在本仓引入新的内存/CPU 负担，并把界面 CPU 尖峰降到 1/3"。
