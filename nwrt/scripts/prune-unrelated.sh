#!/bin/sh
# R80 · 无关文件清理（默认 dry-run，一个都不删）
#
# ⚠ 重要结论：这是上游整树 fork，删源码树文件不会让固件变小、也不会加快编译，
#   反而会在 `sync-upstream.sh --merge` 时产生 modify/delete 冲突，违背「以后好拉上游」。
#   所以本脚本【只】列 A 档纯元数据，B 档（其它 target / 其它机型 DTS）一律不删。
#
# 🚫 绝对别删：.github/ci/ipq50xx/*.config（被 .config 拼接直接引用）、
#   target/linux/qualcommax/、config/ include/ scripts/ tools/ toolchain/ package/、
#   feeds.conf.default、Makefile、rules.mk、Config.in、nwrt/、CHECKSUMS.sha256。
set -eu
cd "$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)" || exit 1
A=".devcontainer .vscode README.upstream.md SECURITY.md \
   .github/workflows/build-h3c.yml .github/workflows/github-release.yml \
   .github/workflows/nss-tools.yml .github/dependabot.yml .github/ISSUE_TEMPLATE"
case "${1:-}" in
  --apply)
    for p in .github/ci/ipq50xx/h3c.config target/linux/qualcommax feeds.conf.default nwrt/files.manifest; do
      [ -e "$p" ] || { echo "❌ 编译输入缺失：$p —— 拒绝执行"; exit 1; }
    done ;;
  *) [ -d target/linux/qualcommax ] || echo "[warn] 当前目录只有迁移层（无上游源码树），dry-run 只列清单" ;;
esac
echo "== R80 可删清单（A 档 · 合计 < 0.1 MB，删了只是页面更干净） =="
for p in $A; do [ -e "$p" ] && echo "  $p"; done
echo "== B 档（约 37 MB）不删：其它 target/、其它机型 DTS、package/ 非本机包 =="
echo "   理由：fork 同步冲突 + make 只编选中 target，删了零收益。详见报告。"
case "${1:-}" in
  --apply) for p in $A; do [ -e "$p" ] && { rm -rf -- "$p"; echo "已删 $p"; }; done ;;
  *) echo "[dry-run] 未删除任何文件。确认后再跑：sh nwrt/scripts/prune-unrelated.sh --apply" ;;
esac
