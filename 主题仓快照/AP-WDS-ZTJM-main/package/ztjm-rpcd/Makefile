# ============================================================
#  ztjm-rpcd —— ZTJM 主题取数后端（R254）
#  提供 /www/cgi-bin/ztjm-data（只读，输出 JSON）
#  只读系统真实值；取不到输出 null，页面显示 "--"
# ============================================================
include $(TOPDIR)/rules.mk

PKG_NAME:=ztjm-rpcd
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_LICENSE:=Apache-2.0
PKG_MAINTAINER:=ZTJM
PKG_ARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/ztjm-rpcd
  SECTION:=utils
  CATEGORY:=Utilities
  TITLE:=ZTJM theme data backend (read-only)
  DEPENDS:=+uci +jsonfilter +ip-full
endef

define Package/ztjm-rpcd/description
  Read-only CGI backend for the ZTJM AP/WDS/Admin theme.
  Emits real system values as JSON; never fabricates data.
endef

define Package/ztjm-rpcd/install
	$(INSTALL_DIR) $(1)/www/cgi-bin
	$(INSTALL_BIN) ./files/usr/bin/ztjm-data.sh $(1)/www/cgi-bin/ztjm-data
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_CONF) ./files/etc/uci-defaults/30_ztjm-rpcd $(1)/etc/uci-defaults/30_ztjm-rpcd
endef

define Package/ztjm-rpcd/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
chmod +x /www/cgi-bin/ztjm-data 2>/dev/null
exit 0
endef

$(eval $(call BuildPackage,ztjm-rpcd))
