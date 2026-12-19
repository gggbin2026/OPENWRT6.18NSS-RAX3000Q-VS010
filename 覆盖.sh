#!/bin/sh
# VS010-6.18 R180 仓库精简补丁覆盖：sh 覆盖.sh <固件仓根目录>
# 只覆盖 7 个变更文件 + 按删除清单删 59 个无用文件；白名单资产一个不碰。
set -eu
SRC=$(cd "$(dirname "$0")" && pwd)
D=${1:-.}
cd "$D"
[ -d nwrt ] || { echo "❌ $D 不是固件仓根目录"; exit 2; }
CHANGED='CHECKSUMS.sha256 VS010-6.18-配置清单-R179.md VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt ci-gate.sh nwrt/docs/修复日志-全量合并-R1-R179.md nwrt/scripts/ci-gate.sh nwrt/scripts/clean-logs.sh'
for f in $CHANGED; do cp -f "$SRC/$f" "$f"; done
echo "[覆盖] 7 个变更文件已覆盖"
n=0
# 删除清单里每行 "  - 路径"，只删白名单之外的纯文档/旧快照/包内产物
while IFS= read -r line; do
  case "$line" in '  - '*) f=${line#  - };; *) continue;; esac
  case "$f" in
    nwrt/board/*|最新UBOOT*|nwrt/vendor/*|nwrt/files*|nwrt/config/*|nwrt/scripts/*|\
    nwrt/patches/*|nwrt/tests/*|.github/*|6.18系统备份文件/*|CHECKSUMS.sha256|*全仓文件清单*|\
    *配置清单*|*主日志*|*修复日志*) echo "  ⚠ 白名单保护，跳过: $f"; continue;;
  esac
  if [ -f "$f" ]; then rm -f "$f"; n=$((n+1)); fi
done < "$SRC/删除清单-R180.txt"
echo "[覆盖] 已删除 $n 个无用文件（应为 59 或 0）"
# 旧主题仓快照整目录（若清单路径已删则目录为空）
rm -rf 主题仓快照 2>/dev/null || true
find . -name '__pycache__' -type d -prune -exec rm -rf {} + 2>/dev/null || true
find . -name '*.pyc' -delete 2>/dev/null || true
chmod +x nwrt/scripts/ci/*.sh nwrt/scripts/*.sh 2>/dev/null || true
echo "[覆盖] R180 精简完成，当前文件数: $(find . -type f -not -path './.git/*' | wc -l)"
bash nwrt/scripts/ci-gate.sh
python3 nwrt/scripts/check-principles.py
python3 nwrt/scripts/consolidate-logs.py --check .
sh nwrt/scripts/clean-logs.sh
