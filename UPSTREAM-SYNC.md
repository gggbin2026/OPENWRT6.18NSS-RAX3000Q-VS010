# 上游同步与仓库体积 · R86

上游：[FlyFish-go/H3C-Magic-NSS](https://github.com/FlyFish-go/H3C-Magic-NSS) · 分支 `h3c-magic` · 基线记录见 `nwrt/baseline.env` 的 `PIN_FLYFISH_6_18_NSS`。

## 🔴 架构：编译树不存于本仓

`build.yml` 第二次 **checkout 上游** 仓库直接拉到 `openwrt/`：

```yaml
- name: Checkout 上游源码树（FlyFish 6.18NSS）
  uses: actions/checkout@v7
  with:
    repository: FlyFish-go/H3C-Magic-NSS
    ref: ${{ github.event.inputs.source_ref || 'h3c-magic' }}
    fetch-depth: 1
    path: openwrt
```

- 本仓只需 `nwrt/` 定制层 + workflow + 说明，**不再存 Makefile / target/ / package/ / .github/ci/ipq50xx/**
- 上游的内核、驱动、DTS、BDF、caldata、NSS 修复 **每次编译自动生效**，不用 fork 整树、不用 `git merge`
- `.config` 的 3 个上游片段、feeds.conf.default、板级全由 `openwrt/` 提供（`CI_DIR` 是相对编译树路径）；Assemble .config 加了三片段存在性早停，checkout 错仓库会立刻停编
- `source_ref` 填 commit 可锁定复现；**留空 = 用本仓锁定的上游 PIN `1ccf836`**，跟进上游最新需手填 `source_ref`

## 三条命令

```sh
sh nwrt/scripts/sync-upstream.sh --check     # 打印上游 HEAD / 本仓 PIN
sh nwrt/scripts/sync-upstream.sh --merge     # 上游红线体检 + 更新 baseline.env 的 PIN 记录（不写源码回本仓）
sh nwrt/scripts/ci-gate.sh                   # push 前硬门禁 ✅ 178/178
```

`--merge` 会临时解包上游 tarball 跑 `check-upstream-fixes.py`，验完即删；**不会**把 11,340 个源码文件写回本仓。PIN 只是「上次核验过的基线」记录，编译前由 `upstream-preflight.sh` 比对，写死某个 sha 反而会挡住上游跟进。

## 编译前自动（不用手动跑）

`build.yml` 在 Checkout 上游之后、Feeds 之前有「上游比对与红线体检」step：

- 取上游 HEAD → 与 PIN 比 → 读编译树真实 HEAD → 写 `upstream-head.txt` / `upstream-sync-report.txt`
- 编译树 HEAD == 上游 HEAD → 打印「对齐上游最新」，继续编译
- 用户锁定旧 ref → 只 warning、不擅自覆盖
- 编译树不是 git 仓库（离线 tarball 兜底）→ 才走 `sync-files.py` 文件级同步
- 🔴 随后跑红线体检：NSS 12.2-156 + LOW、RAX3000Q caldata raw extract、QPIC ECC、三机型板级；任一不过 `::error::` 停编

## 🔴 仓库体积：这次可以真正清空

| 项 | 数值 |
|---|---|
| 改前 GitHub `size` | **296.8 MB**（工作树 74.78 MB + 约 222 MB 的 73,488 条上游历史） |
| R84 精简工作树 | 42.18 MB / 5,420 文件 |
| **R86 纯定制层** | **约 282 文件 / 5 MB**（`nwrt/` + workflow + 说明） |

```sh
sh nwrt/scripts/slim-to-custom-layer.sh                      # dry-run 看清单（0 删除）
sh nwrt/scripts/slim-to-custom-layer.sh --apply --yes-i-understand   # 清掉全部源码树文件
sh nwrt/scripts/compact-repo.sh --apply --yes-i-understand  # 压 73,488 条历史，地址不变
```

🔴 **防呆**：`slim-to-custom-layer.sh` 会先检查 workflow 第二次 checkout 是否已指向 `FlyFish-go/H3C-Magic-NSS`；没改就拒绝执行 —— 因为那时清空必挂。白名单：`nwrt/`、`.github/workflows/build.yml`、根 README / README.wds-ap / UPSTREAM-SYNC / CHECKSUMS / .gitignore / .gitattributes。`nwrt/最新UBOOT-RAX3000Q-VS010X64/` 刷机资料在 `nwrt/` 里，永远保留。

`compact-repo.sh` 会自动识别纯定制层仓并跳过 `prune-unrelated.sh`。压完 GitHub 页面不再显示「up to date with upstream」（本来内容就不同了），但 fork 标签与仓库地址不变；旧对象等 GitHub 后台 GC 后释放。

### 顺手清存储

Actions → 删除旧 workflow runs / artifacts（一次 6 包固件约 220 MB）；旧 Releases 附件也删。右侧 **About 描述**不是文件，要在 Settings 手动改：
```
VS010 / RAX3000Q / MR3000D-CI 三机型 WDS 网桥 / AP 分固件 · 6.18NSS · 仿 UBNT 界面 · 纯二层桥
```

## 本地想自己 make 怎么办

```sh
git clone --depth 1 -b h3c-magic https://github.com/FlyFish-go/H3C-Magic-NSS.git openwrt
# 把本仓 nwrt/ 放在 openwrt/ 的同级（即 $GITHUB_WORKSPACE/nwrt/）
cd openwrt && ./scripts/feeds update -a && ./scripts/feeds install -a
cat .github/ci/ipq50xx/{common,kmods-extra,h3c}.config ../nwrt/config/wds-ap.fragment > .config
make defconfig && make -j$(nproc)
```

## 当前上游状态（2026-12-05 实测）

`h3c-magic` HEAD 仍是 `1ccf836`（2026-11-29），**无新提交**。上游已带的修复：RAX3000Q caldata raw extract（防 `wmi -110`）、NSS 12.2-156+LOW、QPIC ECC、netifd 晚到、ath11k NSS 256M tx 补丁。

🔴 已知缺口：MR3000D-CI **已有 2 份专用 BDF 实体文件**（各 131188 B、魔数 `QCA-ATH11K-BOARD`），但**上游标注无实机测试、射频与 LED 未实机验证**；红线体检只 warning 不拦编译，详见 `nwrt/docs/刷机与验收.md`。

🔴 **边界**：编译依赖 GitHub runner 能访问上游公开仓库。内网/离线编译需要给 `UPSTREAM_TARBALL` 并提供 `openwrt/` 目录（preflight 有兜底同步），否则 checkout 那一步会失败。

---

> 🔴 R215 现行指针：本页「门禁 178/178」为历史口径，正文按固定文件原则不改写。
> 现行门禁 **363/363**、命名与判据以 `VS010-6.18-配置清单-R179.md` 为准；
> 上游 checkout 留空仍锁本仓 PIN `1ccf836…`，三机型 DTS/BDF/dtsi 一律强制读本仓存档（R194 原则不变）。

> 〔R221-C 勘误〕本文涉及 `nwrt/files*`、`theme-ztjm.fragment`、`ztjm.feed.snippet`、
> `verify-rootfs*`、`sync-files.py` 等**均为分固件/UBNT 时代历史正文，不作为现行判据**；
> 上述实体已全部删除，现行口径见 `VS010-6.18-配置清单-R179.md` §3.13 与唯一主日志 `## R221-C`。

## R434 · 上游跟进评估与操作清单（2026-12-30 实测）

**上游确实大更了**，实测数据（非传闻）：

| 项 | 本仓 PIN | 上游 `h3c-magic` HEAD |
|---|---|---|
| commit | `1ccf836b4a…`（2026-11-29） | `006eb8a82670…`（2026-12-27） |
| 内核 | 6.18.64 | **6.18.68**（`target/linux/generic/kernel-6.18` 的 `LINUX_VERSION-6.18`） |
| 发布标识 | pre.8 | **pre.9**（`h3c.config` 的 `CONFIG_VERSION_CODE`/`CONFIG_H3C_UPDATE_RELEASE`） |
| 合并 | — | OpenWrt main 2026-12-21、kuncy7/openwrt-nss-edma 10dc2e86d3 |

两 commit 间 **4406 个文件改动**（A 2065 / M 1205 / D 1136；`target/` 3290、`package/` 1033），其中与本仓相关的：
- **6 份 CRITICAL pinned 快照漂移**：`common.config`、`kmods-extra.config`、`h3c.config`、`config-6.18`、`ipq-wifi/Makefile`、`image/ipq50xx.mk`；`feeds.conf.default` 未变（本仓快照与上游 HEAD 逐字节一致）
- `target/linux/qualcommax/config-6.18` 删了 `CONFIG_ARM64_PTR_AUTH`/`_KERNEL`/`CONFIG_ARM64_SVE`，且**上游 HEAD 不含 `CONFIG_LEDS_TRIGGER_NETDEV=y`**（本仓 R431 快照独有）
- 新增 `.github/ci/ipq50xx/h3c.feeds`：把 packages/luci/routing/telephony/nss feeds 钉到 pre.9 的固定 commit；上游 `build-h3c.yml` 改为 `cp "$CI_DIR/h3c.feeds" feeds.conf`
- 新增 6 个 ath11k 稳定性补丁（CE 描述符 waitqueue / cooling device / 固件重启期 WMI 拦截 / AHB CE 中断寄存器串行化 / root pd notifier 空指针等）、4 个 dnsmasq DNSSEC 校验绕过修复、uhttpd EC curve P-256→P-384（`PKG_SOURCE_VERSION` 仍是 R414 锚点 `93b05e0b`，安全守卫不受影响）
- `ipq5018-mr3000d-ci.dts` 删了 `nand-ecc-step-size/strength`（commit `32a7931017` "correct default ECC settings"），**本仓 `nwrt/board/cmcc_mr3000d-ci/dts/` 存档仍带这两行**；`ipq5018-rax3000q.dts` 仅加空行
- `h3c.config`/`kmods-extra.config` 加的是 batman-adv、kmod-zram、libstdcpp、OpenVPN 依赖等 =m 仓库包；`256m.config` 加 3 个新机型

**结论：当前不跟进 PIN，保持 `1ccf836` + R433 修复链先跑通编译。** 理由：
1. #74~#77 四次失败全部是本仓 workflow 自身问题（引号 / 内核符号落点 / 重复 defconfig / 探测赋值），与上游源码无关；R433 已修好但真 `make world` 尚未实证，此时换底板等于用未验证树替换已验证树。
2. 本仓 R104/R194 架构是「上游只是底板，25 份已验证快照强制写回」：跟进后 6 份 CRITICAL 会被本仓旧快照覆盖（多 6 条漂移 warning），上游这部分的更新**根本不生效**，反而形成「6.18.68 新内核 + 含 `ARM64_PTR_AUTH`/`SVE` 旧 config 模板」的混合态，`make defconfig` 规整后可能打掉 R211/R416/R417 关键项。
3. 2539 个 `patches-6.18`/板级改动、6 个 ath11k 补丁、DTS ECC 改动均未过本仓三机型实机验证；且产物名固定 `6.18.64`，跟进后下载页会静默失真。
4. 实测上游 HEAD 三机型红线仍齐（NSS dtsi / platform.sh / 02_network 分支 / qpic-snand 补丁 ≥2 / RAX3000Q caldata raw extract），**不存在「不跟进就有安全/功能硬缺口」的紧迫性**；R414 的 uhttpd 修复 commit 在上游 HEAD 也未回退。

**已做的零风险吸收/铺路（R434）**：`inject-pinned-upstream.sh` 在 Feeds 前加内核锚点守卫，读编译树真实 `LINUX_VERSION-6.18` 与 `baseline.env` 的 `KERNEL_HINT` 比对，不一致即 `::error::R434` 拒编并打印完整同步清单（当前 PIN 下 PASS、零影响）；门禁加 R434 防回归键；本节给出跟进清单。**不擅自改 PIN、不改 6 份快照、不改 DTS 存档、不改产物名、不动 feeds 源。**

**若将来决定跟进 `006eb8a`（或更新的 HEAD），按此清单一次做完，别逐项试**：
1. `nwrt/baseline.env`：`PIN_FLYFISH_6_18_NSS` → 目标 sha，`KERNEL_HINT_FLYFISH_6_18_NSS` → `6.18.68`；`build.yml` 的 Checkout `ref` 默认值同步。
2. 6 份 CRITICAL pinned 快照：从新树取真值重做 `nwrt/board/baselines/flyfish-6.18-nss/upstream/` 对应文件，**务必保留 `config-6.18` 里的 `CONFIG_LEDS_TRIGGER_NETDEV=y`**（R431 闪黄灯落点，上游不带），并复核 `CONFIG_ARM64_PTR_AUTH`/`SVE` 删除后 `make defconfig` 是否仍保住 R211/R416/R417 全部关键项。
3. 产物名锚点：`build.yml` STEP17 的 `6.18.64`、meta/summary/publish job 文案、`README`、配置清单全部改 `6.18.68`，CHECKSUMS 重算。
4. 板级存档：`nwrt/board/cmcc_mr3000d-ci/dts/ipq5018-mr3000d-ci.dts` 删 `nand-ecc-step-size/strength` 两行（对齐上游 `32a7931017`），**保留本仓 R106 绿灯改造与 R221-I 的 `label = "lan4"`**；其余两份 DTS 核对后按需同步；`nwrt/board/CHECKSUMS.sha256` 重算。
5. feeds 若想照上游固定 commit：新增 `h3c.feeds` 并改 STEP6，但注意本仓 `feeds.conf.default` 是 CRITICAL 快照，改动等同于换快照，须单独验证 `./scripts/feeds update -a` 可达性。
6. 跑 `ci-gate.sh`、`check-principles.py`、`check-upstream-fixes.py`（新树）、三模式全量断言实桩，再发一轮 9 套编译 + 三机型实机刷机验证，最后才更新 PIN。
