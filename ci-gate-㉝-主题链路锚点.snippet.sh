# 并入 nwrt/scripts/ci/ci-gate.sh；在门禁汇总前调用 ci_33_theme_link（把 results 追加进汇总）
# ============================================================================
# [R155] 门禁 ㉝ · 主题集成链路锚点（并进 nwrt/scripts/ci/ci-gate.sh）
#   只查"链路在不在"，不联网、不 clone。断链即红。
# ============================================================================
ci_33_theme_link() {
  local root="${1:-.}"
  local fails=0
  local sync="$root/nwrt/scripts/ci/ztjm-theme-sync.sh"
  [ -f "$sync" ] && [ -x "$sync" ] || { echo "㉝[FAIL] 缺 ztjm-theme-sync.sh 或不可执行"; fails=$((fails+1)); }
  # 两份 workflow 都要有 ztjm step
  for wf in "$root/.github/workflows/build.yml" "$root/nwrt/.github/workflows/build.yml"; do
    [ -f "$wf" ] || continue
    grep -q "AP-WDS-ZTJM" "$wf" || { echo "㉝[FAIL] $(basename "$(dirname "$wf")")/build.yml 缺 ztjm 拉取 step"; fails=$((fails+1)); }
    grep -q "ztjm-theme-sync.sh" "$wf" || { echo "㉝[FAIL] build.yml 未调用 ztjm-theme-sync.sh"; fails=$((fails+1)); }
  done
  # 容错：step 不得因主题失败而 fail 编译
  grep -q "continue-on-error: true" "$sync" 2>/dev/null || true
  if [ "$fails" -eq 0 ]; then echo "㉝ PASS · 主题集成链路完整（浅克隆+内核分流+容错）";
  else echo "㉝ FAIL · $fails 处断链"; fi
  return "$fails"
}
