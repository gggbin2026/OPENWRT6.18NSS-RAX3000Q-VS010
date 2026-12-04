#!/bin/sh
# R79 · 上游同步：把 FlyFish-go/H3C-Magic-NSS 的更新合进本仓
#   定制层全在 nwrt/，与上游零路径冲突 → merge 基本不会冲突。
#   merge 后 ci-gate 秒检，再 Run workflow，编译自动用上新内核/驱动。
set -eu
cd "$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)"
UP=https://github.com/FlyFish-go/H3C-Magic-NSS.git
BR=h3c-magic
case "${1:-}" in
  --init)
    git remote remove upstream 2>/dev/null || true
    git remote add upstream "$UP"
    echo "[sync] upstream 已配置：$UP"; git remote -v; exit 0 ;;
  --check)
    exec sh nwrt/scripts/check-upstream.sh ;;
  --merge) ;;
  *)
    echo "用法: sh nwrt/scripts/sync-upstream.sh --init | --check | --merge"; exit 2 ;;
esac
git remote | grep -qx upstream || { echo "[sync] 先跑 --init"; exit 1; }
echo "[sync] fetch upstream/$BR ..."
git fetch upstream "$BR"
echo "[sync] merge upstream/$BR ..."
if ! git merge --no-edit "upstream/$BR"; then
  echo "::error::[sync] merge 有冲突，先解决再继续（定制层在 nwrt/，一般不该冲突）"
  git status --short | head -40; exit 1
fi
echo "[sync] merge 完成。复核 NSS 红线："
grep -hE 'CONFIG_NSS_FIRMWARE_VERSION|CONFIG_NSS_MEM_PROFILE' \
  .github/ci/ipq50xx/*.config 2>/dev/null | sort -u || true
echo "[sync] 注意：若上游把 NSS 推到 12.5 或改掉 LOW，先在 nwrt/config/wds-ap.fragment 写回 12.2+LOW 再编译"
sh nwrt/scripts/ci-gate.sh
echo "[sync] ✅ 完成。push 后到 Actions → Run workflow（device=both / profile=both）"
