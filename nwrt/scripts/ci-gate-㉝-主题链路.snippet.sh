# ===== ㉝ 主题链路（有 ztjm 按 ztjm 断言；无则 SKIP，不判红）=====
# 粘贴位置: ci-gate.sh 其他 ci_XX_() 函数之后；并在汇总调用处加  ci_33_theme_link || rc=1
ci_33_theme_link() {
  local d="openwrt/files/www/luci-static/ztjm"
  local kv="${KERNEL_VER:-6.18}"
  if [ ! -d "$d" ] || [ -z "$(ls -A "$d" 2>/dev/null)" ]; then
    echo "㉝ 主题链路 SKIP（无 ztjm，由 ztjm-fill-vendor.sh 补齐）"
    return 0
  fi
  [ -f "$d/cascade.css" ] || { echo "㉝ 主题链路 FAIL 缺 cascade.css"; return 1; }
  [ -f "$d/login.htm" ]  || { echo "㉝ 主题链路 FAIL 缺 login.htm";  return 1; }
  case "$kv" in
    6|6.*)
      for f in ap.ut wds.ut; do
        [ -f "$d/$f" ] || { echo "㉝ 主题链路 FAIL 缺 $f"; return 1; }
      done
      for f in "$d"/*.lua; do
        [ -f "$f" ] && { echo "㉝ 主题链路 FAIL 6.18 混入 Lua 模板 $(basename "$f")"; return 1; }
      done
      ;;
    5|5.*)
      for f in ap.htm wds.htm; do
        [ -f "$d/$f" ] || { echo "㉝ 主题链路 FAIL 缺 $f"; return 1; }
      done
      for f in "$d"/*.ut; do
        [ -f "$f" ] && { echo "㉝ 主题链路 FAIL 5.4 混入 ucode 模板 $(basename "$f")"; return 1; }
      done
      ;;
  esac
  if [ -f "$d/.ztjm-build" ]; then
    echo "㉝ 主题链路 PASS（$(sed -n 's/^family=//p' "$d/.ztjm-build") / $(sed -n 's/^commit=//p' "$d/.ztjm-build")）"
  else
    echo "㉝ 主题链路 PASS（无留痕，非本次拉取）"
  fi
  return 0
}
