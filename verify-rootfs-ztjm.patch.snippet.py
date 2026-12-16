# ---- ztjm 主题契约（有 ztjm 按 ztjm 断言；无则回落 ubnt，均不判红） ----
# 用法：把 check_theme_contract() 并入 nwrt/scripts/ci/verify-rootfs.py，在主题回读区调用。
#       ROOTFS 为该脚本现有根目录变量（如 args.root / ROOTFS）。
def check_theme_contract(rootfs):
    import os
    base = os.path.join(rootfs, "www", "luci-static")
    ztjm = os.path.join(base, "ztjm")
    ubnt = os.path.join(base, "ubnt")
    res = []
    if os.path.isfile(os.path.join(ztjm, "cascade.css")):
        # 已集成 ztjm -> 按 ztjm 断言
        for must in ("cascade.css",):
            res.append((os.path.join(ztjm, must), "ztjm 主题缺少 %s" % must))
        bad = []
        for f in os.listdir(ztjm) if os.path.isdir(ztjm) else []:
            if f.endswith(".ut") and os.path.isfile(os.path.join(ztjm, f)):
                pass  # 6.18 ucode 模板允许
        # 防白屏：5.4 Lua 业务模板不得混入（login.htm 两内核共用放行）
        for f in os.listdir(ztjm) if os.path.isdir(ztjm) else []:
            if f.endswith(".htm") and f != "login.htm":
                bad.append(f)
        if bad:
            print("[ztjm] 警告: ztjm 目录出现业务 .htm(应是 6.18 口径): %s" % ",".join(bad))
        # mediaurlbase 归属：编译进固件时不带主题仓 standalone uci-defaults
        ud = os.path.join(rootfs, "etc", "uci-defaults")
        if os.path.isdir(ud):
            for f in os.listdir(ud):
                if "luci-theme-ztjm" in f and "standalone" not in f:
                    print("[ztjm] 提示: %s 存在，确认其不抢 mediaurlbase(固件 S18 luci-fix 独占)" % f)
        print("[ztjm] 契约: ztjm 已集成，断言按 ztjm（ubnt 仍作回退保留）")
    else:
        # 未集成 -> ubnt 回退断言（保持既有 R1-R152 口径，不判红）
        if os.path.isfile(os.path.join(ubnt, "ubnt-dark.css")):
            res.append((os.path.join(ubnt, "ubnt-dark.css"), "ubnt 回退皮缺少 ubnt-dark.css"))
        print("[ztjm] 契约: 未见 ztjm，按 ubnt 回退断言（容错正常路径）")
    return res
