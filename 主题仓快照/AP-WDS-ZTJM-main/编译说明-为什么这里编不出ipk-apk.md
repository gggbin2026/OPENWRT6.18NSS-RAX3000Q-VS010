# 为什么本环境编不出 ipk / apk（实测结论）

| 检查项 | 结果 |
|---|---|
| make | 有（本机 GNU make，不是 OpenWrt 的） |
| OpenWrt SDK（qualcommax/ipq50xx） | 无 |
| 目标架构 aarch64_cortex-a53 工具链 | 无 |
| apk-tools 3（apk mkpkg） | 无 |
| 结论 | 只能做语法检查、tar 直装包；ipk/apk 必须在 SDK 里编 |

## 在你电脑上用 SDK 出真包（RAX3000Q = ipq5000 / qualcommax-ipq50xx）

5.4 内核（24.10，出 ipk）：
  SDK=~/sdk-24.10-qualcommax-ipq50xx
  mkdir -p $SDK/package/ztjm && cp -r ztjm-full-R258/root $SDK/package/ztjm/ztjm-full/files
  # 按 OpenWrt 规范写 Makefile（见仓库 package/ 下现有写法），然后：
  make -C $SDK package/ztjm-<名字>/compile V=s

6.18 内核（主线/25.12，出 apk）：同上，换 25.12 或主线 SDK。

SDK 下载：downloads.openwrt.org/releases/24.10.x/targets/qualcommax/ipq50xx/
注意：名字必须含 qualcommax-ipq50xx，不要下 filogic / x86_64。

## 仓库 CI（GitHub Actions）出包失败常见原因
1. SDK URL 不存在或 404（版本号写错）
2. runner 磁盘满（完整源码树编译需 20G+）
3. 包名/目录与 Makefile 的 PKG_NAME 不一致
把 Actions 日志的红色报错整段发我，我来改 workflow。
