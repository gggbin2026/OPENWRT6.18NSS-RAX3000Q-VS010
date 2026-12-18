# 两仓旧 UBNT 遗留对照清单（回答"是不是都有"）

**答：都有。** 6.18 仓已清理（R174），5.4 仓只列不动（正在编译）。

| 类别 | 6.18 仓（R174 前 → 后） | 5.4 仓 `104a005` |
|---|---|---|
| 含 ubnt 的路径/文件名 | 11 个（`nwrt/docs/主题与UBNT界面.md` + `www/luci-static/ubnt/` 10 个静态资源） | 4 个（`variant/ubnt-index.html`、`variant/ubnt-dark.css`、`verify-ubnt-dark-ui.py` ×2） |
| 含 ubnt 引用的文件 | 100+（docs 修复日志 14 份最多 134 行/份） | 40+（`verify.sh` 两份各 285 行最多） |
| 开机抢根入口 | 🔴 `nwrt-entry-guard` S99 写 `index_page='index.html'` → **R174 改 ztjm.html** | Assemble 写 ubnt-index.html 为 www/index.html，主题 step 随后覆盖成 ZTJM 跳转；旧页留 `/portal.html`（当前不抢） |
| 保存设置抢主题 | 🔴 `user.cfg theme=ubnt` + `nwrt-apply-config` 白名单 ubnt\|bootstrap → **R174 全改 ztjm** | `vs010-apply-config` 第 64 行写 `mediaurlbase=/luci-static/vs010-ubnt`，前置条件 `vs010-ubnt/cascade.css` 存在；该皮属 70 项缺失，当前不抢、找回后会抢 |
| 开机主题真值源 | 🔴 `luci-fix theme=ubnt` + 「按 ubnt 覆盖层设回」→ **R174 theme=ztjm、分支已删** | 主题包 uci-defaults `30_luci-theme-ap-wds-ztjm` 写 ztjm；S18 `vs010-luci-fix` 属 70 项缺失（断链） |
| 出厂 config 值 | `etc/config/luci` 早已是 `/luci-static/ztjm` ✅；`uhttpd index_page='ztjm.html'` ✅ | 三份 `.config` 只有注释提及 ubnt；`etc/config/luci` / `uhttpd` 属 70 项缺失 |
| 编译期"编译的东西" | `inject-rootfs.sh` 43 处 ubnt 皮段烤死/断言（**兼容皮，不抢主题，保留**）、`offline-check.sh` / `verify-rootfs-map.sh` / 根 `verify-rootfs.py` 旧硬断言 → **R174 口径统一 ztjm** | `vs010-build.yml` 49 行（不跑的那份）、`files.manifest` 18 行、`variant-tune.py` 28 行、`diy-part2.sh` 1 行白名单注释 |
| 自检/门禁把旧皮钉死 | 🔴 `ci-gate.sh` 曾明写「原主题资源完整保留（不删 ubnt）」→ **R174 删断言、加 7 项防回归断言** | `verify.sh` 285 行 ubnt 断言（R190 已日志化非阻断）、`verify-ubnt-dark-ui.py` 21 行 ×2 |
| 品牌/产品标识 | `WDS-AP-UBNT-6.18NSS`、`WDS/AP（仿UBNT）`、界面 `· UBNT`（**保留**：风格名非主题路径） | 基准清单、release 文案多处「仿 UBNT」 |
| 本轮动作 | 25 修改 + 2 新增（累积补丁，0 删除），门禁 96/96 | **0 改动**（只核验） |

## 用 5.4 核验 6.18 时别踩的坑
1. 5.4 仓根 `vs010-build.yml` 与 `.github/workflows/build.yml` 不一致，GitHub 只跑后者；6.18 两份逐字节一致。
2. 5.4 的 `verify.sh` 是旧线自检，ubnt 断言只打 `::warning::`；6.18 的 `offline-check.sh` / 根 `verify-rootfs.py` 以前硬断言 ubnt，R174 已统一 ztjm —— 别拿旧版 6.18 自检当判据。
3. 6.18 的 `www/luci-static/ubnt/` 静态资源是**高级后台兼容皮**（ucode 模板源），删了后台会没皮；它不写 mediaurlbase/index_page，不构成"抢主题"。
