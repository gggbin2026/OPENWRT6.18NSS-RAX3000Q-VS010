# R99 增量包 · 在【已打过 R98】的仓库上补最后一层

> 适用基线：**已经应用 `R98-源码补丁包.zip`** 的仓库（`nwrt/files/etc/init.d/nwrt-led-color` 存在）。
> 如果你还没打 R98 / 想要一步到位 → 用 **`R99-全包.zip`**。
>
> 本包只含 **19 个差异文件**（R98 → R99），不含 R98 已改的 33 个文件。

---

## 〇、先正面回答「是不是没修改、没注入」

我把 R98 应用后的树逐行核了一遍，**结论分三类**：

| 你点的项 | R98 里写了没 | 为什么你还是没看到 |
|---|---|---|
| **输入 IP 自动进 AP/网桥界面** | ⚠️ 写了 `index_page='index.html'`，但**没保证** | 🔴 `build.yml` 产物回读是 `chkg etc/config/uhttpd "option index_page"` —— **只验「有这一行」，不验值**；旧 overlay 把配置覆盖成 `cgi-bin/luci`、或 S18 `luci-fix` 没跑（rc.d 断链）时，**没有任何兜底**，IP 就落到 LuCI 登录页 / 403。R90 注释里自己写过这个风险，但一直没补 |
| **仿 UBNT 主题、左手边菜单按钮** | ❌ **方向错了** | 🔴 R94 自研界面是**顶部横向胶囊 `.nav`**（`display:flex` 横排），不是 UniFi 那种**左侧竖排按钮**；🔴 `r96-dark.css` 往 LuCI `cascade.css` 追加的是 `aside/nav/.menu` 通用猜测选择器，且 6.18 是 **bootstrap ucode 模板**（本仓 `.config` 明确 `# CONFIG_PACKAGE_luci-theme-aurora is not set`），R98 又往模板里 sed 注入 `<link>` / 24h JS，**没验到底命中几个文件** |
| NTP / 完整时区 / 24h / 28dBm | ✅ R98 都改了 | 这四项已落地，但产物级回读**没有逐项验运行态**；本轮补上硬校验，并再核一遍值 |

另外查到一条上游事实：6.18 上游树里带 `luci-theme-aurora` 的 ucode 模板，它加载 `main.css`/`login.css` 而不是 `cascade.css`，且支持 `nav_type='sidebar'`（左手边竖排）。本仓默认**不编它**，但我做了兜底，见下。

**所以不是「没注入」，是「入口只验存在不验值 + 主题布局做反了 + 兜底缺失」。R99 就是把这三处结构性漏洞堵死。**

---

## 一、R99 改了什么（19 个文件）

### ① IP 直达：三道锁 + 验值（你最强调的「一定要保证」）
- **新增 S99 `nwrt-entry-guard`**（排在开机最后）：强制 `uci set uhttpd.main.index_page=index.html` → commit → reload；`/www/index.html`、`nwrt-state`、`ubnt-dark.css` 被旧 overlay whiteout 时**从 `/rom` 恢复**。`stop()` 不反操作，机器在跑就一直是自研界面。
- `luci-fix`(S18) 再显式调一次守卫；`uci-defaults/99-nwrt-firstboot` enable 列表加它（13→14）；`inject-rootfs.sh` rc.d 加 `99:nwrt-entry-guard`。
- **CI 验值不再验存在**：`inject-rootfs.sh`、`build.yml`、`ci-gate.sh` 全部改成
  `option index_page\s*'index.html'` + `/www/index.html` 非空 + `class="side"` + `R99-UBNT` + S99 文件存在，任一不满足**停编**。

> 三层：静态 `etc/config/uhttpd`（编译期）→ S18 `luci-fix`（首启）→ **S99 守卫（最后一道，专治保留配置/链接失效）**。

### ② 仿 UBNT 主题 + 左手边竖排菜单按钮
- **`www/index.html` 改版**：`.top` 横排胶囊 → `<aside class="side">` **左侧固定竖排按钮菜单**（概览 / 常用设置 / 运行状态 / 高级设置），右侧 `<main>` 内容区；深色 UniFi 配色、选中态蓝色按钮；手机窄屏自动折成顶部横排。24h 时钟、2.4G 字段、28dBm 默认全部保留。
- **新增统一 `ubnt-dark.css`**（`R99-UBNT` 标记）：一套 CSS 同时覆盖 bootstrap 的 `.nav/#menubar/.cbi-tabmenu`、aurora 的 `.sidebar-panel/.sidebar-list`、通用 `aside/nav`，把菜单**强制竖排成按钮**，卡片/表单/表格/登录页全深色。
- 同时提供 `ubnt/main.css`、`ubnt/login.css`（给加载这两个名字的 ucode 主题）；`cascade.css` 尾部 R98 那套替换成 R99 版；S99 开机**探测实际存在的 CSS 逐个幂等追加**，谁在就喂谁，不再猜模板路径。
- 新增 `etc/config/aurora`：`nav_type='sidebar'`（万一上游主题被编入，直接就是左手边菜单）。
- 24h JS 同样改为「探测含 `</head>` 的模板幂等注入」，自研界面自带 24h 时钟不依赖它。

### ③ 其余四项：补运行态硬校验
NTP `enabled=1`、`zonename=Asia/Shanghai`、`r97tick` 24h、`txpower=28` 全部进产物回读门禁；`zoneinfo` 缺包**停编**（R98 已改，本轮确认）；新增 `nwrt-entry-check` 真机验收命令，会**真的 `wget http://127.0.0.1/` 看返回是不是自研界面**。

### ④ 同步解锁
`files.manifest` 登记 6 个新件、`factory-check` 链接表加 S99、`build.yml` 两份同步、rc.d 回读 12→14、`ci-gate.sh` 加 ㉘ 六项硬校验、`verify-bootchain.py` 加 3 项、`CHECKSUMS.sha256` 重算。

---

## 二、验证（补丁应用在基线上真跑，不预支结论）

```
sha256sum -c CHECKSUMS.sha256        全部 OK
两份 workflow 逐字节一致             OK
全部定制层 shell sh -n / UI JS node --check    OK
RESULT: PASS (67 checks)  verify-inject-once.py
RESULT: PASS (95 checks)  verify-bootchain.py
[ci-gate] ✅ 119/119 PASS（含 6 组合真跑 inject-rootfs.sh）
git apply --check R99-source.patch   exit 0
apply.sh 覆盖式 + git apply 两条路径 → 与 FINAL 树逐文件一致
```

---

## 三、怎么打

```sh
unzip R99-增量包.zip && cd R99-增量包
sh apply.sh /path/to/仓库         # 自动备份到 .r99-backup-<时间戳>/
sh verify.sh /path/to/仓库        # 全量门禁，PASS 再继续
git add -A && git commit
# 然后 GitHub → Actions → Run workflow 重编
```

或 `git apply --check R99-source.patch && git apply R99-source.patch`。

> 仓库里若有额外未登记文件（ci-gate ㉔ 会报「仓内无未登记文件」），跑
> `sh tools/refresh-checksums.sh <仓库根>` 重算校验和即可。

---

## 四、重编后怎么确认「一定是」

```sh
nwrt-entry-check              # 真发 HTTP GET / 验是不是自研 AP/WDS 界面
/etc/init.d/nwrt-entry-guard status
```

浏览器直接输 `http://172.10.10.241/` → **深色 + 左手边竖排按钮菜单的 WDS 网桥 / AP 接入点界面**；右上角「🔧 高级设置」进 LuCI，仍是同一套仿 UBNT 深色 + 竖排菜单。

`nwrt-entry-check` 会逐项报：IP 直达 / 左侧菜单 / UBNT 主题 / S99 / NTP / 完整时区 / zoneinfo / 24h / 28dBm / 5G 无回归。

---

## 五、如实边界

- 🔴 **28 dBm 是配置值**，实际 EIRP = `min(board-2.bin CTL, CN 法规限值, 28)`；用 `iw dev phy1-ap0 info | grep -i txpower`、`iw reg get` 看实际值，无线电功率以当地法规为准。
- 🔴 LED 默认绿 `LED_GREEN_PS=0,1` 是依据 5.4 FDT + 6.18 极性的**推导**；不是绿就用 `nwrt-led-set scan` / `invert` / 改 `led.conf`，**不用重编第二次**。
- ⚠ zoneinfo 包缺失现在会**停编**（不再静默出半残固件）；上游 feed 没有这两个包就先补 feed。
- ⚠ 24h 的 LuCI 后台部分靠 S99 往模板注入 JS；模板无字面 `</head>` 时后台时间格式不变，自研界面 24h 时钟不受影响。
- ⚠ 两台默认都是 `172.10.10.241`，别同时接同一交换机；电脑手动设 `172.10.10.x / 255.255.252.0`。
- ⚠ 刷机老三样：留另一个系统槽、首次别勾「保留配置」、VS010 TTL **1.8V**、别 `apk upgrade`。

## 六、回退

```sh
cp -a <仓库>.r99-backup-<时间戳>/. <仓库>/
# 或 git 方式：git apply -R R99-source.patch
```

---

## 七、包内

```
overlay/                 19 个差异文件（按仓库根相对路径）
R99-source.patch         unified diff，已 git apply --check 通过
apply.sh / verify.sh     应用 + 全量门禁
tools/refresh-checksums.sh
README.md
```
