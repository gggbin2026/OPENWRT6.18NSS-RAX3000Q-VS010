# R190 主题仓 ↔ 固件仓 对接约定

## 六项落地核对表(主题仓侧, 已全部完成)

| # | 事项 | 状态 | 落点 |
|---|------|------|------|
| ① | 建 6.18 / 5.4 分支(或 tag), 固件按内核取分支 | 已铺目录+映射; 分支需推远端时建 | `BRANCH-MAP.json`; 取不到分支退回 main 同名 `resources-<kernel>/` |
| ② | 仓根 feeds 可识别布局 | 已完成 | 仓根 `Makefile` 软链 → `package/luci-theme-ap-wds-ztjm/Makefile`; feeds 与"丢进 package/"都能认 |
| ③ | mediaurlbase 边界: uci-defaults 仅装包路径生效 | 已完成 | 编译进固件不装 `30-luci-theme-ztjm-standalone`; 固件侧 luci-fix 独占写权; uci-defaults 内含 `/tmp/ztjm-skip-mediaurl` 让位开关 |
| ④ | apk world 钉住自动解除 | 已完成 | `usr/lib/nwrt/ztjm-apk-unpin.sh`; 更新脚本装完调一次 `apk add luci-theme-ap-wds-ztjm`(不带路径) |
| ⑤ | cascade.css 自带完整深色 登录/表单/下拉/checkbox | 已完成 | `resources-6.18/cascade.css` 与 `resources-5.4/cascade.css`; **无 @import bootstrap**, 深色自足 |
| ⑥ | README 5.4 口径对齐 | 已完成(本文件) | 见下"5.4 资源来源口径" |

## 5.4 资源来源口径(对齐固件仓 README)

- **固件仓 5.4 拉取, 从本主题仓 `resources-5.4/` 取, 不是直接从 5.4 老仓取.**
  固件仓 README 里"5.4 口径静态资源逐字节取自 5.4 老仓"这句, 指**本主题仓在制作 `resources-5.4/` 时**首次从老仓逐字节对齐一次; 之后固件编译期一律从本仓 `resources-5.4/` 拉取, 不再回老仓.
- 好处: 固件构建不依赖老仓可用性; 5.4 与 6.18 的资源版本随本仓 tag 一起固化, 可追溯.

## 覆盖顺序(固件仓侧)
inject-rootfs.sh 最后跑, ztjm 资源落在 ubnt 之后; 断言按"有 ztjm 就查 ztjm".
编译期不带 ztjm-autoupdate(零新增常驻/定时器); 单独装包才有, 且为纯手动.

## 分支内容(防白屏的隔离规则)
- 6.18: ucode 模板(`.ut`) + 静态资源. **不得有业务 `.htm`**; `login.htm` 为两内核共用, 放行.
- 5.4:  Lua 模板(`.htm`) + 静态资源. **不得有 `.ut`**.
- 拉取脚本断言(`patches-for-firmware-repo/ztjm-fetch-by-kernel.sh.example`):
  - 6.18 目录出现业务 `.htm`(非 login.htm) → 拒绝, 防 Lua 模板流进 6.18 白屏
  - 5.4 目录出现 `.ut` → 拒绝
  - 取不到 `resources-<kernel>` → 退出, 不静默装空目录

## 两条路的边界(编译进固件 vs 装 ipk/apk)
- 编译进固件: `Package/install` 只放静态资源(css/js/模板)+取数脚本; **不装**设 mediaurlbase 的 uci-defaults. mediaurlbase 由固件侧 luci-fix 设.
- 单独装 ipk/apk: 才带 `30-luci-theme-ztjm-standalone`; 装完跑 apk-unpin.
- 双保险: uci-defaults 见到 `/tmp/ztjm-skip-mediaurl` 标记即退出让位.

## cascade.css 说明(⑤ 根治白底看不见字)
- 不 `@import bootstrap`, 深色下自带: 登录页/输入框/下拉(自绘箭头)/checkbox+radio(自绘对勾)/按钮/表格/信号色标.
- 深色调 :root 令牌完整; 浅色 `[data-theme=light]` 覆盖.
- 两内核目录各一份, 内容一致.
