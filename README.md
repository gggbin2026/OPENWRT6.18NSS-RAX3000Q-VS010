# VS010-6.18 ZTJM 主题「自带包」R164

思路：不编译期浅克隆源码、不现场挑文件，直接把主题资源**打进固件仓** `nwrt/vendor/ztjm-theme/`，
安装脚本只做本地拷贝 → 编译期零联网、结果可复现、不会再因路径/网络出错。

## 覆盖
    sh 覆盖.sh <固件仓根目录>
    bash nwrt/scripts/ci-gate.sh
    git add -A && git commit -m "VS010-6.18: R164 主题改自带包(零联网)" && git push

## 内容
- nwrt/vendor/ztjm-theme/resources-6.18/  6.18用(ucode模板.ut + css/js + login.htm)
- nwrt/vendor/ztjm-theme/resources-5.4/   5.4用(Lua模板.htm)
- nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh 安装脚本(自带优先)
- nwrt/scripts/ci/ztjm-fetch-by-kernel.sh 主题仓官方取数脚本(备用)

## 行为
- 默认 ZTJM_MODE=vendor：只用自带包，不联网
- ZTJM_MODE=live：联网拉主题仓 main 最新 resources-<内核>，失败自动回退自带包
- 6.18 自动删业务.htm(留login.htm)防白屏；5.4 删.ut
- 不装 30-luci-theme-ztjm-standalone，不写 mediaurlbase（按主题仓R190约定，由固件luci-fix设）
- 写标识：files/etc/ztjm-release 与 files/www/luci-static/ztjm/.ztjm-kernel

## 想更新主题
    ① 联网跑一次: ZTJM_MODE=live sh nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh  (在openwrt/父目录)
    ② 或手动: 从主题仓 resources-6.18/ 覆盖 nwrt/vendor/ztjm-theme/resources-6.18/ 后 commit
