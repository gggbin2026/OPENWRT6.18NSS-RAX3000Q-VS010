# R104 · 离线源码包（vendor/dl）

> 目的：`make download` 每次去外网拉 Linux / backports / ath11k-firmware /
> hostapd / mac80211 等 tarball，是编译失败的第二大来源。
> 把这些「反复拉、容易 404 / hash 不符」的包放进**本仓**，编译期先预置进
> `openwrt/dl/`，`make download` 就直接命中本地，不再看外网脸色。

## 一次性填充（只需做一次）

从**一次成功编译**的工作目录（或本地构建机）取：

```sh
cp openwrt/dl/*.tar.* nwrt/vendor/dl/     # 或只挑反复失败的那几个
sh nwrt/scripts/ci/make-vendor-dl-manifest.sh
git add nwrt/vendor/dl && git commit -m "R104 vendor dl 离线包" && git push
```

`make-vendor-dl-manifest.sh` 会生成 `MANIFEST.sha256`（`sha256  文件名`）。

## 编译期发生什么

`build.yml` 在 `Download sources` 之前调用：

```sh
sh nwrt/scripts/ci/stage-vendor-dl.sh openwrt "$GITHUB_WORKSPACE"
```

- 按 MANIFEST 逐条 `sha256sum` 校验，**坏包直接停编**（不拿坏包编半残固件）；
- 校验过的 `cp -n` 进 `openwrt/dl/`，`make download` 直接复用；
- 清掉上次失败留下的 `dl/*.dl` 锁文件（这是「重跑还是失败」的常见元凶）；
- 清单为空 → 只打 `::warning::` 并给填充方法，**不阻断编译**。

## 如实边界

- ✅ **已填一次**：`ath11k-legacy-firmware-2024-03-14~795809c7.tar.zst`
  （90,547,129 B / 86.35 MiB，sha256 `b55bf720…a9daa`）取自一次成功编译的
  `openwrt/dl/`，与 pinned 上游 `ath11k-firmware-Makefile` 的 `MIRROR_HASH`
  逐字一致。run #11 里 `rax3000q,wds` / `vs010,ap` 两个最慢 job 因 CDN 只有
  30~45 KB/s、四轮重试都拉不完这一个大包而失败；预置后 step 12 校验并 `cp`
  进 `openwrt/dl/`，`make download` 直接命中本地，不再看 CDN 脸色。
- ⚠️ **其余包仍走外网**：Linux/backports/firmware 等其余 tarball、6 个 feed 的
  固定 commit sha 未做全量 vendoring（整树 ~1 GB），见基准清单 A14。
- 🔴 `MANIFEST.sha256` 每行必须是「64 位 sha256 + **两个空格** + 文件名」，
  文件名前**不要** `*`：编译期 `stage-vendor-dl.sh` 用 `set -- $line` 取第二
  字段当文件名。Windows Git Bash 的 `sha256sum` 默认二进制模式会输出
  `hash *文件名`，本仓已规范为双空格；Linux runner 默认文本模式即双空格。
- 只想解决「偶发网络抖动」：即使不填，`build.yml` 已把 download 改成
  **清 .dl 残留 → 三次重试 → 从 vendor 再补一次 → 仍失败才停编**，并打印
  具体未完成的包名。

## R441 · 另一种落点：把大源码包放 Releases（不进仓库）

嫌 86MB 进仓库太重、又想让 9 套 job 别各自从外网重拉，就走这条：

1. 按 [`RELEASE-DL.sha256`](RELEASE-DL.sha256) 的 8 行下载对应包（文件名逐字一致，含 `~`）；
   每条 sha256 与 pinned 上游 Makefile 的 `PKG_HASH` / `MIRROR_HASH` / `HASH` 逐字一致。
2. 在本仓建一个 **Release，tag 固定 `vendor-dl`**，把包作为资产上传（资产名 = 文件名）。
   该 tag 已被 `keep-five.sh` 保护，**不参与「只留 5 条固件 Release」清理**。
3. 上传 R441 累加补丁包覆盖仓根后重编：`Download sources` 步调
   `fetch-release-dl.sh` 从 `releases/download/vendor-dl/<文件名>` 预取并按 sha256 校验，
   命中即 `make download` 直接复用本地。

纯辅助：拉不到 / 校验不过只 warning，坏包丢弃不用，唯一裁判仍是 `make download -j1` 的 rc；
不往仓库塞任何二进制，R221-C「全部走网络拉最新」的开关不变（缺件仍走外网 + R438 三镜像兜底）。
