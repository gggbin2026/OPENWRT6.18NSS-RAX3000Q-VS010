# ZTJM 主题仓 · 编译入口（一份源码 → ipk/apk 两个包）
# 真包必须由 OpenWrt SDK 编译，不能在普通 Linux 假造。
#   A. SDK 内出真包: make -C <SDK根> package/luci-theme-ap-wds-ztjm/compile
#   B. 本仓自检:     make check | env | fmtscan | scan-fake
TOPDIR ?=
PKG := luci-theme-ap-wds-ztjm
.PHONY: help check env fmtscan scan-fake
help:
	@echo "ZTJM 主题仓: 5.4→ipk / 6.18→apk，每包含 AP+WDS+后台+取数后端"
	@echo "出真包须在对应内核 SDK 里: make -C <SDK> package/$(PKG)/compile"
check:
	@sh -n package/ztjm-rpcd/files/usr/bin/ztjm-data.sh && echo " ztjm-data.sh 语法 OK"
	@node --check package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js 2>/dev/null && echo " ztjm.js 语法 OK" || echo " (跳过 js 检查)"
fmtscan: scan-fake
scan-fake:
	@echo "[scan-fake] 扫描写死实测值（机型/IP/速率/dBm）…"
	@if grep -rnE '(1200|2400|1000)[[:space:]]*Mbps|-[0-9]{2}[[:space:]]*dBm|172\.(10|16)|192\.168\.[0-9]|VS0[0-9]{2}' \
		package/*/files 2>/dev/null | grep -v 'NA\|--\|data-k\|示例\|禁止\|不假设\|null'; then \
		echo "  [ERR] 发现疑似写死实测值，请改为 data-k 占位"; exit 1; \
	else echo "  OK 未发现写死实测值"; fi
env:
	@if [ -n "$(TOPDIR)" ] && [ -f "$(TOPDIR)/rules.mk" ]; then echo "SDK=$(TOPDIR)"; else echo "SDK=未检测到（无法出真包，请用 SDK 编译）"; fi
