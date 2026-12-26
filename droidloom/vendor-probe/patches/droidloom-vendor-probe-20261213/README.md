# droidloom-vendor-probe-20261213 — vendor.raw.img 离线重打包探针（T131 Step 0 / P1-b 可行性）

本目录是 **`TASKS/next/T131.md` 前置决策点 P1 的 Step 0 实验件**：证明「解开 vendor.raw.img → 加 1 个文件 →
重打包 → 其余文件树逐件 sha 全等 → 可回滚」在本机**离线**可做。报告见
`reports/droidloom-vendor-repack-r91-20261213.md`。

**边界**：零 ssh / adb / fastboot / device-ctl，零设备写，零 root，零 `mount -o loop`。全部用 e2fsprogs 的
`debugfs` 直接对 ext4 镜像文件读写（不需要挂载、不需要 root）。

## 跑

```sh
# 默认源镜像 = 61 代包内件（设备现役代次），产物 out/droidloom-r91/
timeout -k 10 1200 patches-userland/droidloom-vendor-probe-20261213/probe.sh

# 换代次（例：64 代包内件，不保留 2 GiB 镜像副本）
SRC=$PWD/out/droidloom-r91-64/src/usr/lib/droidloom/images/images/vendor.raw.img \
OUT=$PWD/out/droidloom-r91-64 KEEP_IMAGES=0 \
  timeout -k 10 1200 patches-userland/droidloom-vendor-probe-20261213/probe.sh
```

退出码：`0`=演练通过（1 added / 0 removed / 0 changed + e2fsck clean + supervisor 两闸过）；
`2`=前置条件不满足（缺工具/缺镜像/磁盘不足）；`3`=断言失败。

## 它证明了什么 / 没证明什么

| 已证（本机实测） | 未证（需设备，本轮不做） |
|---|---|
| 镜像可被 `debugfs -w` 原地改（`write` + `sif`），`e2fsck -fn` 仍 clean | cell 用改后镜像能不能起来 |
| 改动只增 1 个路径，其余 211 个文件内容 sha、mode、uid、gid、size 全等 | `/vendor/etc/vintf/manifest/*sensors*.xml` 能否被 cell 的 VINTF 扫描接受 |
| 镜像仍是 raw 非 sparse、偏移 1080 处 ext4 magic 完好（= 过 supervisor 的两道启动闸） | `/vendor/etc/init/*.rc` 能否被 init 解析、SELinux 上下文行为 |
| 演练链 12 秒、峰值 2.5 GB、全新可复跑、回滚即丢弃副本（源镜像从未被改） | 设备现役镜像与包内件是否逐字节相同（需上机 `readlink -f` + sha256） |

## 目录

- `probe.sh` — 演练脚本（S0 前置 → S1 判定 fs → S2 复制 → S3 注入 → S3b supervisor 两闸 → S4 fsck →
  S5 改后超级块 → S6 全树元数据 → S7 全树内容 sha → S8 差异清单 → S9 提取树交叉校验 → S10 回滚命令 → S11 判定）
- `payload/droidloom-probe` — 52 字节探针（sha256 `743bca5937db17f9da705aa45b3382b7aa92fd9a660d702d7d311333aa83ff0e`）

## 回滚

本地：`rm -f out/droidloom-r91/vendor-r91-{base,probe}.img`（源镜像自始只读，从未被改）。
上机（将来）：见脚本产出的 `out/droidloom-r91/10-rollback.txt`（含备份/回写/判据命令；本轮**未执行**）。
