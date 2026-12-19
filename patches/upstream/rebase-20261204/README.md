# §7 漂移件 rebase 备料（2026-12-04 lane C）

> **STATUS: DRAFT（非邮件；本轮零投递、零外发）**。本目录只放「已在当前基线上重放并核对过」的补丁文本；
> 在飞系列的既有 `.patch`（证物）与 `TASKS/` 状态行**一字未改**。
> 发送时机：12-09 / 12-10 两条触发条件本轮均**未到期**（见 `archive/20261219-reports-old/upstream-rebase-prep-20261204.md` §5），
> 故本轮只备料，不 `--request`、不 `--approve`、不发。

## 1. 基线树（两份，均只读）

| 树 | 位置 | commit | 取法 |
|---|---|---|---|
| mainline `torvalds@master` | `/tmp/rebase-20261204/mainline`（`--depth=1 --filter=blob:none --sparse`） | `007722b8211f7b34fdf21b1e6a9c32497633ea29`（2026-12-03T17:04:50Z 提交时间 +0000 = `-0800 09:04:50`） | 一次性浅克隆（见报告 §1 说明；**未碰 `build/daily` / `gh443`**） |
| drm-misc-next | `~/elden-cache/src/drm-misc-next`（既有树，sparse = `drivers/gpu/drm` `include/drm` `scripts`） | `a5646fb87c1c70c9da9f2f173029d5b6cd4773cf`（2026-12-03T19:24:56Z = `+0100 20:24:56`） | 只读 `git apply --check` |

`mainline` 树按 `--no-cone` sparse 只取 7 个受影响路径（`drivers/gpu/drm/msm/`、`drivers/remoteproc/`、
`init/initramfs.c`、`include/linux/initrd.h`、`fs/pstore/`、`arch/arm64/boot/dts/qcom/sm8750.dtsi`、
`Documentation/devicetree/bindings/display/msm/`），因此 `git apply --check` 读到的 pre-image 就是树上的 blob。

## 2. 本目录 7 枚件（全部 `git apply --check` rc=0，按系列顺序重放亦 rc=0）

| 文件 | 源目录（在飞件） | mainline `git apply --check` | drm-misc-next `git apply --check` | diffstat | sha256 |
|---|---|---|---|---|---|
| `m8-0001-dt-bindings-display-msm-mdss-common.patch` | `m8-mdss-v6-20261202/0001-…` | rc=0 | 未核（该树 sparse 无 `Documentation/`） | 2 files, +5 −2 | `bb968e3d…4937c5e` |
| `m8-0002-drm-msm-mdss-reset-all-block-resets.patch` | `m8-mdss-v6-20261202/0002-…` | rc=0（偏移 +15 / +15） | rc=0（偏移 +15 / +15） | 1 file, +2 −3 | `29b03df5…e898468` |
| `m8-0003-arm64-dts-qcom-sm8750-second-mdss-reset.patch` | `m8-mdss-v6-20261202/0003-…` | rc=0（偏移 +288） | 未核（该树 sparse 无 `arch/`） | 1 file, +2 −1 | `cf42abf4…0d71f` |
| `p3-0001-drm-msm-dpu-reject-undersized-gamma-LUT-blobs.patch` | `dpu-gamma-lut-v2-20261113-sent-20261117/0001-…` | rc=0（零偏移） | rc=0（零偏移） | 1 file, +15 | `cd6f2d41…73b74c4` |
| `m11-0001-init-initrd-add-initrd_phys_range.patch` | `pstore-ram-initrd-overlap-20261116/0001-…` | 原文 rc=1；重放件 rc=0（`-C1` 解决，见 §3） | 未核（该树 sparse 无 `init/`） | 2 files, +35 | `afcb44ce…a6a0cc0` |
| `m11-0002-pstore-ram-skip-zones-overlapping-initrd.patch` | `pstore-ram-initrd-overlap-20261116/0002-…` | rc=0（零偏移） | 未核（该树 sparse 无 `fs/`） | 1 file, +90 −24 | `659217ac…12ff6795` |
| `m1u6-0001-remoteproc-qcom-q6v5-pas-release-dtb-firmware.patch` | `m1-pas-dtbfw-20261027/0001-…` | rc=0（偏移 +21 / +28） | 未核（该树 sparse 无 `drivers/remoteproc/`） | 1 file, +5 −4 | `84059890…f57a8e6ebd2` |

完整 sha256 与逐 hunk 读数见 `archive/20261219-reports-old/upstream-rebase-prep-20261204.md` §2/§3。

## 3. 与源件的差异（只有两种，都是 rebase 副作用 + 一处真冲突的机械解）

逐件 `diff <(awk '/^diff --git/{p=1} p' 源件) <(… 本目录件)`（已滤掉 `index` 行）：

1. 尾部署名 `-- \n2.53.0` 不复制（沿用 `rebase-20261201/` 的做法）；
2. **hunk 头行号**随基线变化（M8 0002/0003、M11 0001、M1-U6）；正文一字未改；
3. **仅 M11 0001 的 `include/linux/initrd.h` hunk#1 有真冲突**：上游在同处新增了
   `extern unsigned long initrd_mem_end;`（`initrd.h:21`，在 `#ifdef CONFIG_BLK_DEV_INITRD` 内），
   我方 hunk 的 3 行上下文（`#ifdef` / `reserve_initrd_mem` / `wait_for_initramfs`）因此不再连续 ⇒ `git apply --check` rc=1。
   **保留哪一侧：两侧都留**——上游的 `initrd_mem_end` 声明原样保留，我方 `initrd_phys_range()` 声明**后移一行**
   挂到 `extern void wait_for_initramfs(void);` 之后（同一个 `#ifdef` 分支内）。做法 = `git apply -C1`
   （上下文从 3 行降到 1 行，只有这一枚 hunk 被降级），随后 `git diff` 重新出补丁；
   `#else` 侧的 `static inline` 与 `#endif` 位置未变。**没有任何手写代码**。

## 4. 用法（12-09 判据触发后）

| 件 | 现役已发件 | 触发后正确动作 |
|---|---|---|
| M8 mdss v6 0/3 | 15045565/15045566/15045567（12-02 已投，`new`×3，仅 sashiko） | 只等；若维护者要求 rebase，用本目录 3 枚原样重投（新 blob 上 rc=0） |
| P3 gamma LUT | 14991578（v2，11-17）；12-09 是第二封 ping 触发日 | **发 ping**（本目录件留给「维护者要求重发」时用；不要在 ping 里重投代码） |
| M11 pstore 1/2·2/2 | 14986696/14986697；12-14 再评 | 若出 v2 补 `linux-fsdevel`/VFS 收件人，用本目录 2 枚做底（1/2 已按 §3 解冲突） |
| M1-U6 q6v5_pas | 14918444（v1，10-27；从未 ping）；12-09 首封 ping | **发首封 ping**（若维护者要 rebase 再用本目录件重投 v2；注意与 Gopikrishna 11-27 同 hunk 撞车仍待裁决） |

版本前缀（`[PATCH v2]`/`v3`）与 `In-Reply-To` 由发送时 `git send-email` 参数决定，本目录件**不预置**。
