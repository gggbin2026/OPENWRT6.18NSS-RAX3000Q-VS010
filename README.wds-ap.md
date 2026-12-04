# WDS / AP 分固件定制层（本仓 = 上游源码树 fork）

本仓库是 [FlyFish-go/H3C-Magic-NSS](https://github.com/FlyFish-go/H3C-Magic-NSS) 的
完整源码树 fork（OpenWrt main / 内核 6.18 / Qualcomm NSS 卸载），**上游 README 见
[README.md](README.md)，本文件只说明我们的定制层**。

- 定制层全部在 **[`nwrt/`](nwrt/)** 命名空间：界面、设置、脚本、配置、U-Boot/BDF 资料、日志。
  与上游 11,340 个文件**零路径冲突**，所以可以直接 `git merge upstream/h3c-magic`
  跟进内核、驱动、DTS、NSS 修复。
- 编译入口：**Actions → `Build WDS / AP 分固件（本仓定制 · 6.18NSS）` → Run workflow**
  （`device=both` / `profile=both`）。`workflow_dispatch`，push 不触发编译。
- 产物：**2 机型 × 2 用途 = 4 个固件包**（VS010/RAX3000Q × WDS/AP），
  每包 `factory.ubi` + `sysupgrade.bin`，附一个下载页 + 合并构建日志。

| 想做什么 | 看哪里 |
|---|---|
| 刷机 / 验收 | [`nwrt/docs/刷机与验收.md`](nwrt/docs/刷机与验收.md) |
| 哪些配置开、哪些关 | [`nwrt/docs/固件配置全量清单-开与关.md`](nwrt/docs/固件配置全量清单-开与关.md) |
| 全部修复历史（唯一日志） | [`nwrt/docs/修复日志-全量合并-R1-R79.md`](nwrt/docs/修复日志-全量合并-R1-R79.md) |
| 跟进上游内核/驱动 | [`UPSTREAM-SYNC.md`](UPSTREAM-SYNC.md) |
| 本地编译前秒检 | `sh nwrt/scripts/ci-gate.sh` |

> 老仓 `gggbin2026/gggbin2026-vs010-rax3000q-6.18` 已归档停用，不再出包。
> 上游自认测试版、未做长稳测试；刷前留另一个系统槽，VS010 TTL **1.8V**，
> 首次刷不要勾「保留配置」，别 `apk upgrade`。
