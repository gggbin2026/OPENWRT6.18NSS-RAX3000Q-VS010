# ZTJM 仿 UBNT 主题：纯静态 CSS，包格式由 SDK 决定
# 24.10 SDK → ipk（5.4 内核口径）；25.12 SDK → apk（6.18 内核口径）
# 同一份源码两个 SDK 各编一次，不需要维护两套 Makefile
include $(TOPDIR)/rules.mk

LUCI_TITLE:=ZTJM AP/WDS Theme (UBNT style)
LUCI_DEPENDS:=+luci-base
PKG_VERSION:=1.0.1
PKG_RELEASE:=1
PKG_MAINTAINER:=gggbin2026
PKG_LICENSE:=Apache-2.0

include $(TOPDIR)/feeds/luci/luci.mk
# 老树把 luci.mk 放在 feeds/luci/，新树在 ../luci.mk，SDK 里两处都试过
ifeq ($(wildcard $(TOPDIR)/feeds/luci/luci.mk),)
include ../../luci.mk
endif

# 刷机首次开机自动切到本主题
DEFAULT:=y

$(eval $(call BuildPackage,luci-theme-ap-wds-ztjm))
