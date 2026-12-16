<<<<<<< HEAD
# VS010-6.18 最小改动重建包（只加“拉主题”，目标=编译成功）

## 定位
不是清空重建。在你现有仓库上，只改/补 4 个编译必经代码文件，
把“编译期拉主题”这条加进去，其余按配置清单原样保留。

## 用法（固件仓根目录，3 行）
  sh 覆盖.sh .
  bash nwrt/scripts/ci-gate.sh      # 门禁自检，期望 PASS
  git add -A && git commit -m "VS010-6.18: 加编译期拉主题+修编译(最小改动,保留板级)" && git push

## 然后
Actions → Run workflow（device=both / profile=both / image=both）→ 12 包
日志看到这两行就成：
  [assemble] ... defconfig OK
  [ztjm] 主题已就位 ... family=6.18 size=..KB fmt=apk

## 明细
见《本次改了什么-对齐配置清单.md》和《切勿删除-保留清单.md》。
=======
# ZTJM 主题编译期注入补丁（内核感知 + 大小标识）

让你的 `OPENWRT6.18NSS-RAX3000Q-VS010` 在**编译固件时**直接拉取
`gggbin2026/AP-WDS-ZTJM` 主题仓，按**内核版本（5.4 / 6.18）**选对应资源打进固件，
并在固件里写入 `/etc/ztjm-release` 标识（内核名称 + 大小），刷机后一眼区分 5.4。

## 补丁内容

```
ztjm-theme-feed-patch/
├── apply-patch.sh                        # 覆盖安装脚本（默认预览，--apply 真覆盖）
├── README.md
└── nwrt/
    ├── config/
    │   ├── ztjm.feed.snippet             # feed 行：src-git ztjm ...;main（可改 ^sha 锁版本）
    │   └── build.yml.step.snippet.yml    # 粘进 build.yml 的 step
    ├── scripts/
    │   └── 40_ztjm_theme_feed.sh         # 核心：追加 feed + 按内核选资源 + 生成标识
    └── files/
        └── etc/
            └── ztjm-release.in           # 固件内标识模板（编译期填充真实值）
```

## 怎么用（3 步）

```sh
# 1) 进你仓库根（含 nwrt/ 和 .github/ 的那层）
cd /path/to/OPENWRT6.18NSS-RAX3000Q-VS010

# 2) 先预览，再覆盖
sh /path/to/apply-patch.sh
sh /path/to/apply-patch.sh --apply

# 3) 把 step 粘进 .github/workflows/build.yml
#    位置：拉上游源码到 openwrt/ 之后、"make defconfig" 之前
#    内容见 nwrt/config/build.yml.step.snippet.yml
```

然后提交推送、Run workflow：

```sh
git add -A && git commit -m "feat: 编译期拉取 ZTJM 主题 + 内核/大小标识" && git push
```

## 它做了什么

1. 把 `src-git ztjm https://github.com/gggbin2026/AP-WDS-ZTJM.git;main`
   追加进编译树 `feeds.conf.default`（幂等，已存在则跳过）。
2. `./scripts/feeds update ztjm && ./scripts/feeds install -a -p ztjm`。
3. 读编译树 `Makefile` 的 `LINUX_VERSION` 判定内核：
   - `5.4`  → 主题资源 `主题包源码-5.4/resources`
   - `6.18` → 主题资源 `主题包源码-6.18/resources`
   - 其它   → 默认按 6.18 处理并告警
4. 往 `.config` 写 `CONFIG_PACKAGE_luci-theme-ap-wds-ztjm=y`、
   `CONFIG_PACKAGE_ztjm-autoupdate=y`、`CONFIG_PACKAGE_luci-app-commands=y`（更新按钮依赖）。
5. 生成固件内 `/etc/ztjm-release`：内核标签、完整内核、资源目录、主题版本、
   feed 仓库/commit、构建时间、主题大小、固件变体名。

## 刷机后怎么区分 5.4 / 6.18

```sh
cat /etc/ztjm-release
```

示例输出（6.18 固件）：

```
ZTJM_KERNEL=6.18
ZTJM_KERNEL_FULL=6.18.0
ZTJM_THEME_RES=主题包源码-6.18/resources
ZTJM_THEME_URL=/luci-static/ztjm
ZTJM_THEME_PKG=luci-theme-ap-wds-ztjm
ZTJM_THEME_VER=1.0.0
ZTJM_FEED_REPO=gggbin2026/AP-WDS-ZTJM
ZTJM_FEED_COMMIT=main
ZTJM_BUILD_DATE=2026-12-16 13:07:00 CST
ZTJM_THEME_SIZE=180K
ZTJM_FIRMWARE_VARIANT=VS010-6.18-6.18NSS
```

5.4 老仓固件里同样有这个文件，`ZTJM_KERNEL=5.4`、`ZTJM_THEME_RES=主题包源码-5.4/resources`，
一眼区分。也可在 LuCI 里看，或 `uci get luci.main.mediaurlbase` 应为 `/luci-static/ztjm`。

## 锁版本（可复现）

把 `nwrt/config/ztjm.feed.snippet` 的 `;main` 改成 `^<commit_sha>`：

```
src-git ztjm https://github.com/gggbin2026/AP-WDS-ZTJM.git^abcdef1234567890
```

## 注意

- 脚本幂等，可重复执行；MUSL/sh 环境用 POSIX sh 写法。
- 主题仓 Makefile 需支持按 `CONFIG_LINUX_6_18` / `CONFIG_LINUX_5_4` 选资源目录，
  否则 6.18 固件可能误用 5.4 样式（见上一轮对话说明）。
- 首次刷机浏览器 `Ctrl+F5` 强刷一次，避免旧 CSS 缓存。
- Release 包未签名，apk 侧更新脚本已带 `--allow-untrusted`。
>>>>>>> 2f66117c8ec8e0aa55d4ae4645c46ab19a3dd942
