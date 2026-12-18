# ===== R158 主题契约回读（粘贴进 verify-rootfs.py 的回读检查段）=====
# root = 镜像根路径变量（你脚本里可能叫 rootfs/imgroot/target，按实际改）
import os as _os
import subprocess as _sp

def check_theme_contract(root):
    d = _os.path.join(root, "www", "luci-static", "ztjm")
    kv = _os.environ.get("KERNEL_VER", "6.18")
    sc = _os.path.join("nwrt", "scripts", "ci", "ztjm-theme-contract.sh")
    if not _os.path.isdir(d) or not _os.listdir(d):
        print("主题契约 SKIP（无 ztjm，由 ztjm-fill-vendor.sh 补齐）")
        return True
    if not _os.path.isfile(sc):
        print("::warning::[ztjm] 缺 ztjm-theme-contract.sh，跳过契约校验")
        return True
    r = _sp.run(["bash", sc, d, kv], capture_output=True, text=True)
    out = (r.stdout or "").strip()
    if out:
        print(out)
    # ztjm 存在但不合规才判红；不存在永远不拦
    return not (r.returncode != 0 and _os.path.isdir(d))

# 调用示例（放在你的断言汇总处）:
#   if not check_theme_contract(root):
#       errors.append("主题契约校验失败（ztjm 存在但不合规）")
# R174: luci-static/ubnt 仅作高级后台兼容皮（不写 mediaurlbase、不改 index_page）；
#       主题真值源唯一 = ZTJM，旧皮不得抢回。
