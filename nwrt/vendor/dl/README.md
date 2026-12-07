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

- 本仓**没有**预置二进制 tarball：Linux/backports/firmware 等几十 MB 的文件
  必须从一次真实成功编译取得，我不能凭空生成。本轮落地的是**完整机制 + 校验 +
  一键登记脚本**，你填一次之后就是真·零外网下载。
- 只想解决「偶发网络抖动」：即使不填，`build.yml` 已把 download 改成
  **清 .dl 残留 → 三次重试 → 从 vendor 再补一次 → 仍失败才停编**，并打印
  具体未完成的包名。
