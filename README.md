# VS010-6.18 最小改动重建包（只加“拉主题”，目标=编译成功）

## 定位
不是清空重建。在你现有仓库上，只改/补 4 个编译必经代码文件，
把“编译期拉主题”这条加进去，其余按配置清单原样保留。

## 用法（固件仓根目录，3 行）
  sh 覆盖.sh .
  bash nwrt/scripts/ci-gate.sh      # 门禁自检，期望 PASS
  git add -A && git commit -m "VS010-6.18: 加编译期拉主题+修编译(最小改动,保留板级)" && git push

## 然后
Actions → Run workflow（device=both / profile=both / image=both）→ 12 包
日志看到这两行就成：
  [assemble] ... defconfig OK
  [ztjm] 主题已就位 ... family=6.18 size=..KB fmt=apk

## 明细
见《本次改了什么-对齐配置清单.md》和《切勿删除-保留清单.md》。
