# ZTJM 内核+大小标识 · 覆盖文件包（R159，贴合你线上 R158 浅克隆机制）

你线上 `build.yml` 已是 **R158「浅克隆直取」**（不走 feeds），靠
`nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh` 把主题资源拷进 `openwrt/files/www/luci-static/ztjm`。
本包**不推翻你这套机制**，只在它基础上补「内核版本 + 大小标识」。

## 覆盖清单（放哪、覆盖谁）

| 本包文件 | 覆盖到（仓库内路径） | 作用 |
|---|---|---|
| `ci/nwrt-sync-ztjm-theme.sh` | 固件仓 `nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh` | 在你 R158 脚本基础上**新增大小统计**，写 `.ztjm-build` + `/etc/ztjm-release` |
| `build.yml`（本包根目录那份） | 固件仓 `.github/workflows/build.yml`（**两份**：根 + `nwrt/.github/workflows/`，须逐字节一致） | 仅把主题 step 升到 R159，补 `OPENWRT_DIR`/`ZTJM_FIRMWARE_VARIANT` 环境变量 |
| `etc/ztjm-release.in` | 固件仓 `nwrt/files/etc/ztjm-release.in`（可选） | 标识模板；实际值由脚本编译期生成，**可不传** |
| `Makefile`（`ztjm-release/`下） | 主题仓 `package/luci-theme-ap-wds-ztjm/Makefile` | 单独打 ipk/apk 时也写内核+大小标识（补你线上缺的那段） |

## 三步覆盖

```sh
# 固件仓
cp ci/nwrt-sync-ztjm-theme.sh  /path/to/OPENWRT6.18NSS-RAX3000Q-VS010/nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh
cp build.yml                   /path/to/OPENWRT6.18NSS-RAX3000Q-VS010/.github/workflows/build.yml
cp build.yml                   /path/to/OPENWRT6.18NSS-RAX3000Q-VS010/nwrt/.github/workflows/build.yml  # 若存在第二份
chmod +x /path/to/OPENWRT6.18NSS-RAX3000Q-VS010/nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh

# 主题仓（可选：想让单独打包的 ipk/apk 也带标识才需要）
cp ztjm-release/Makefile       /path/to/AP-WDS-ZTJM/package/luci-theme-ap-wds-ztjm/Makefile

git add -A && git commit -m "ztjm: R159 内核+大小标识" && git push
```

## 刷机后怎么区分 6.18 / 5.4 和大小

```sh
cat /etc/ztjm-release
cat /www/luci-static/ztjm/.ztjm-build
```

6.18 固件会看到：
```
ZTJM_KERNEL=6.18
ZTJM_LINUX_FULL=6.18.64
ZTJM_PKG_FMT=apk
ZTJM_THEME_SIZE_KB=180
ZTJM_THEME_SIZE_BYTES=184320
ZTJM_THEME_FILES=12
ZTJM_FIRMWARE_VARIANT=VS010-6.18-6.18.64
```
5.4 老仓固件同文件是 `ZTJM_KERNEL=5.4` / `ZTJM_PKG_FMT=ipk` / 6.18 用 `.ut`、5.4 用 `.htm`，一眼分开。

## 说明

- 脚本**只增不减**：原 R158 的克隆、资源定位、异内核模板剔除、防白屏告警逻辑全保留，只多写标识。
- 大小是「装进固件树的主题资源实际占用」(du)，稳定可复现；apk/ipk **压缩后**字节数需 release.yml 打包后 `stat -c%s` 回填（本包不含，需要再说）。
- 拉不到主题仓时回落 ubnt，绝不拦编译（沿用 R158 原则）。

> 〔R221-C 勘误〕本文涉及 `nwrt/files*`、`theme-ztjm.fragment`、`ztjm.feed.snippet`、
> `verify-rootfs*`、`sync-files.py` 等**均为分固件/UBNT 时代历史正文，不作为现行判据**；
> 上述实体已全部删除，现行口径见 `VS010-6.18-配置清单-R179.md` §3.13 与唯一主日志 `## R221-C`。
