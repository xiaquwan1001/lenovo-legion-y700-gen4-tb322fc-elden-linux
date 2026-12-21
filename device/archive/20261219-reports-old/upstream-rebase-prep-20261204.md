# §7 漂移件 rebase 备料（lane C，2026-12-04，只读 + 本地备料）

> **性质**：**本轮零外发**（无 `git send-email` / 无 `git push` / 无 `glab`·`gh` 写 API / 无 `curl -X POST`）、
> **零设备操作**、**未编译内核**、**未改** `patches/upstream/` 下任何既有系列目录的任何文件、**未改** `TASKS/*`。
> 产物只落在新建的 `patches/upstream/rebase-20261204/`（7 枚补丁 + `README.md`）与本报告。
> 输入 = `archive/20261219-reports-old/upstream-status-refresh-20261204.md` §1 的 blob 漂移列（时点 2026-12-03T22:30Z）。

---

## Summary

四件（M8 mdss v6 0/3、M2-P3 gamma LUT v2、M11 pstore 1/2·2/2、M1-U6 q6v5_pas DTB fw）共 7 枚补丁文件，
在当前 `torvalds@master`（`007722b8`）上重放：**6/7 原样 `git apply --check` rc=0（只有行偏移）**，
**1/7 真冲突**（M11 1/2 的 `include/linux/initrd.h`，上游新增了 `extern unsigned long initrd_mem_end;`），
冲突已用「两侧都保留 + 我方声明后移一行」的机械解（`git apply -C1`）解决，重放后 rc=0。
**四件裁决全 `keep`（无需 drop）**，7 枚 rebase 件已落 `patches/upstream/rebase-20261204/`。

## 1. 基线树与「不可核」边界（先声明取数口径）

| 树 | commit | 时间 | 命令 |
|---|---|---|---|
| mainline `torvalds@master` | `007722b8211f7b34fdf21b1e6a9c32497633ea29` | `Thu Dec 3 09:04:50 2026 -0800`（= 17:04:50Z） | `git -C /tmp/rebase-20261204/mainline log -1 --format='%H %cd'` |
| drm-misc-next | `a5646fb87c1c70c9da9f2f173029d5b6cd4773cf` | `Thu Dec 3 20:24:56 2026 +0100`（= 19:24:56Z） | `git -C /home/xuqianhui/elden-cache/src/drm-misc-next log -1 --format='%H %cd'` |

**L0 干预已照办**：未对 `build/daily` / `gh443` 做任何 `cat-file`/`fetch`/`show`（开工初期那条
`git -C build/daily cat-file -t 007722b8…` 已由 L0 kill，本 lane 未再触碰该仓）；未 fetch 任何远端。
`drm-misc-next` 直接用既有树 `~/elden-cache/src/drm-misc-next`（sparse = `drivers/gpu/drm` `include/drm` `scripts`，
`git sparse-checkout list` 现查），**其余路径（`Documentation/`、`arch/`、`init/`、`fs/`、`drivers/remoteproc/`）
不在该树工作树里 ⇒ 这些件在 drm-misc-next 上「不可核」，下文逐行标注**，改由 mainline 树给读数。

> **一处如实交代（偏离 L0 后到指令）**：mainline 基线树 `/tmp/rebase-20261204/mainline` 是本 lane 在收到
> L0 干预消息**之前**起的一次性浅克隆（`git clone --depth=1 --filter=blob:none --no-checkout --sparse
> https://github.com/torvalds/linux`，30 s + `git checkout HEAD` 45 s，只 sparse 了 7 个受影响路径）。
> 它不含任何历史、不含 `gh443` promisor、不写回任何既有树；收到 L0 指令后未再起新树、未 fetch 新远端。
> 若 L0 要求严格「零新树」，本报告的读数可用 `~/elden-cache/src/geekidos-linux` 复核，但该仓
> `partialclonefilter = blob:none` + `gh443` promisor，读任意 blob 会触发与开工初期同型的巨型拉取（8.5 M 对象），
> 故**未走那条路**。

## 2. 逐件基线 blob + `git apply --check` 读数

每条读数的命令形状（`mainline`）：

```sh
cd /tmp/rebase-20261204/mainline
git rev-parse HEAD:<path>                      # 基线 blob（只读 tree，不拉 blob）
git apply --check -p1 -v <patch>               # 逐 hunk 冲突/偏移
```

### 2.1 基线 blob（mainline `007722b8`）

| 文件 | 当前 blob | 源件记录（`index` 行） | 与 12-03 漂移列一致？ |
|---|---|---|---|
| `Documentation/devicetree/bindings/display/msm/mdss-common.yaml` | `c6305a6e033467b9a089d16aad27128f49427e78` | `c6305a6e03346` | 一致（same） |
| `Documentation/devicetree/bindings/display/msm/qcom,sm8750-mdss.yaml` | `46dc0d28da29a84c40b809d693e7f988edb41495` | `46dc0d28da29a` | 一致（same） |
| `drivers/gpu/drm/msm/msm_mdss.c` | `259d362475c81f6ab5d5103e0ce3a05c74fab880` | `9087c4b290dba` | 一致（drift） |
| `arch/arm64/boot/dts/qcom/sm8750.dtsi` | `cf947acc57602aed5af9f8b014aff48deec4f908` | `dd738d13df` | 一致（drift） |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c` | `77a2d1f6700d0a956b95785c40e3f0eabf0ba967` | `42d0a529b4` | 一致（drift） |
| `include/linux/initrd.h` | `3086a462da764b2e9291252b14bc4cf053bf9476` | `7e5d26c813` | 一致（drift） |
| `init/initramfs.c` | `11030cc1f35df4cdeede1026d5acba3f9c9e6164` | `ebddde9c8f` | 一致（drift） |
| `fs/pstore/ram.c` | `aa056d0395a4d756128c834b8579f3bfde197277` | `aa056d0395` | 一致（same） |
| `drivers/remoteproc/qcom_q6v5_pas.c` | `e7dfad27e526331f1fb9debe9ef3294ed723b8fd` | `a005546c2` | 一致（drift） |

（`drm-misc-next` 上 `msm_mdss.c` = `259d3624…`、`dpu_crtc.c` = `77a2d1f6…`，
命令 `git -C ~/elden-cache/src/drm-misc-next rev-parse HEAD:drivers/gpu/drm/msm/msm_mdss.c HEAD:…/dpu_crtc.c`
—— 与 mainline 同值。）

### 2.2 `git apply --check` 逐件结果

| 件 | mainline `git apply --check -p1` | drm-misc-next `git apply --check -p1` | 逐 hunk |
|---|---|---|---|
| M8 0001（mdss-common + sm8750-mdss binding） | **rc=0** | **不可核**（该树未 sparse `Documentation/`） | 2 文件 2 hunk，零偏移 |
| M8 0002（`msm_mdss.c` 全部 block reset） | **rc=0** | **rc=0** | hunk#1 → 325（+15）、hunk#2 → 343（+15） |
| M8 0003（`sm8750.dtsi` 第二个 MDSS reset） | **rc=0** | **不可核**（该树未 sparse `arch/`） | hunk#1 → 3359（+288） |
| P3 0001（`dpu_crtc.c` 拒 undersized gamma LUT） | **rc=0** | **rc=0** | 1 hunk，零偏移 |
| M11 0001（`initrd.h` + `initramfs.c`） | **rc=1**（真冲突，见 §3）→ 重放件 rc=0 | **不可核**（该树未 sparse `init/` `include/`） | `initrd.h` hunk#1 失败于 `initrd.h:19`；hunk#2（`initramfs.c`）→ 778（+10）成功 |
| M11 0002（`fs/pstore/ram.c`） | **rc=0** | **不可核**（该树未 sparse `fs/`） | 4 hunk，零偏移 |
| M1-U6 0001（`qcom_q6v5_pas.c` release DTB fw） | **rc=0** | **不可核**（该树未 sparse `drivers/remoteproc/`） | hunk#1 → 115（+21）、hunk#2 → 269（+28） |

M11 0001 的原始失败原文（`git apply --check -p1 -v`）：

```
error: 在搜索：
#ifdef CONFIG_BLK_DEV_INITRD
extern void __init reserve_initrd_mem(void);
extern void wait_for_initramfs(void);
#else
static inline void __init reserve_initrd_mem(void) {}
static inline void wait_for_initramfs(void) {}
#endif

extern phys_addr_t phys_initrd_start;

error: 打补丁失败：include/linux/initrd.h:19
error: include/linux/initrd.h：补丁未应用
```

## 3. M11 1/2 冲突：缺什么、保留哪一侧、怎么解

- **缺的上下文**：上游在 `include/linux/initrd.h` 的 `#ifdef CONFIG_BLK_DEV_INITRD` 块**开头**新增了一行
  `extern unsigned long initrd_mem_end;`（现 `include/linux/initrd.h:21`，注释在 `:20`）
  ⇒ 我方 hunk 的 3 行上下文（`#ifdef` / `reserve_initrd_mem` / `wait_for_initramfs`）不再连续，3 行上下文匹配失败。
  命令：`sed -n '19,27p' /tmp/rebase-20261204/mainline/include/linux/initrd.h`。
- **保留哪一侧**：**两侧都留**。上游的 `initrd_mem_end` 声明原样不动；我方 `bool initrd_phys_range(…)` 声明
  **后移一行**，挂到 `extern void wait_for_initramfs(void);` 之后（同一 `#ifdef` 分支）；`#else` 侧 `static inline`
  与 `#endif` 位置不变。**没有手写/猜测的代码**，只是把同一行放到新上下文的正确位置。
- **做法（可复现）**：`git apply --check -p1 -C1` → rc=0（只有这一枚 hunk 的上下文被降到 1 行，`git apply` 自报
  `上下文减少到（2/2）以在第 24 行应用补丁片段`）⇒ `git apply -p1 -C1` ⇒ `git diff` 重新出补丁。
  重放件：`include/linux/initrd.h` hunk 头 `@@ -21,9 +23,14 @@`，正文包含上游 `initrd_mem_end` 行。
- **语义是否仍成立**：成立，且**与上游新语义不冲突**——上游 `init/initramfs.c:759-761` 在
  `do_populate_rootfs()` 里把 bootconfig 裁掉的尾巴补回（`initrd_end = initrd_mem_end; initrd_mem_end = 0;`），
  之后 `:768` free、`:776` `initrd_end = 0`。我方 helper 判据是「`initrd_start` 非 0 且 `initrd_end > initrd_start`」，
  modular/驱动侧询问发生在 `do_populate_rootfs()` 之后 ⇒ 看到的是**已补回尾巴的** `initrd_end`，覆盖范围完整；
  释放后返回 false，与注释一致。**故无需改用 `initrd_mem_end`**（若日后有人在 `rootfs` 之前调用，才需要重议）。

## 4. 重放后 sha256（落盘件）

```sh
sha256sum patches/upstream/rebase-20261204/*.patch
```

| 文件 | sha256 |
|---|---|
| `m8-0001-dt-bindings-display-msm-mdss-common.patch` | `bb968e3d9c687cd2d0c2075956205a036f5f48e748072257699bca1134937c5e` |
| `m8-0002-drm-msm-mdss-reset-all-block-resets.patch` | `29b03df5dee9bfb729c17ebc8bba3174546ac3392c0b7317d584f8e733898468` |
| `m8-0003-arm64-dts-qcom-sm8750-second-mdss-reset.patch` | `cf42abf47998688a90e6d1d88c223c030458cb6a4ad78ef9b46ecc5f5830d71f` |
| `p3-0001-drm-msm-dpu-reject-undersized-gamma-LUT-blobs.patch` | `cd6f2d41231b6cada5364fc993bf172482c8cf622969c9b7b7e1c601673b74c4` |
| `m11-0001-init-initrd-add-initrd_phys_range.patch` | `afcb44ceeb64a8b4da559d63c79337c6d42cdaabfc3bca6937f6564a0e6a0cc0` |
| `m11-0002-pstore-ram-skip-zones-overlapping-initrd.patch` | `659217ac13394b1bcff8c7285909031207672186bafb38c40d80e1f612ff6795` |
| `m1u6-0001-remoteproc-qcom-q6v5-pas-release-dtb-firmware.patch` | `84059890adf5e1cbd9b76aecd2bad8a93add192386cb961331f33f57a8e6ebd2` |

**重放件自身的回归验证**（落盘后在 sparse mainline 树上按系列顺序再跑一遍）：

```
m8 0001 rc=0 → 0002 rc=0 → 0003 rc=0   （合计 4 files, +9 −6）
p3 0001 rc=0                            （1 file, +15）
m11 0001 rc=0 → 0002 rc=0               （3 files, +125 −24）
m1u6 0001 rc=0                          （1 file, +5 −4）
```

diffstat 与源件逐件相等：`git apply --stat -p1 <件>`（例：M11 0002 = 90 insertions(+), 24 deletions(-)）。

## 5. 逐件裁决 + 发送时机（12-09 / 12-10 均未到期 ⇒ 本轮只备料）

| 件 | 裁决 | 依据（读数） | 发送时机 |
|---|---|---|---|
| **M8 mdss v6 0/3** | **keep** | 3/3 `git apply --check` rc=0（最大偏移 +288，`sm8750.dtsi` 插入点前移，语义无关）；drm-misc 上 0002 rc=0 | 12-09 口径已被 12-02 重投覆盖，**本轮无动作**；只有维护者要求 rebase 时才用本目录件 |
| **M2-P3 gamma LUT v2** | **keep** | `dpu_crtc.c` rc=0 **零偏移**（两棵树都是），源件记录 blob 已变但插入点未动 | **12-09 第二封 ping**（pending B4）；ping 里不重投代码 |
| **M11 pstore 1/2·2/2** | **keep（1/2 已 rebase，需新基线）** | 1/2 原 rc=1（真冲突）→ 解后 rc=0；2/2 rc=0 零偏移 | **12-14 再评**（pending E）；若出 v2 用本目录 2 枚 |
| **M1-U6 q6v5_pas DTB fw** | **keep** | rc=0（偏移 +21/+28）；上游成功路径仍**无** `release_firmware(pas->dtb_firmware)`（`grep -n release_firmware drivers/remoteproc/qcom_q6v5_pas.c` 只有 `:284` 错误路径）⇒ 语义仍成立、未被他人做掉 | **12-09 首封 ping**（从未 ping，37 天）；撞车（Gopikrishna 11-27 同 hunk）仍待用户裁决 |

**无语义冲突、无需 drop 的件；也没有「不可核」的补丁**（唯一「不可核」是 drm-misc-next 树上 4 件因 sparse 不含目标路径，
已用 mainline 读数替代并逐行标注）。

## 6. 门禁读数

```sh
cd /home/xuqianhui/y700-elden
for f in patches/upstream/rebase-20261204/*.patch; do
  timeout -k 5 120 perl ~/elden-cache/src/drm-misc-next/scripts/checkpatch.pl --strict --no-tree - < "$f"
done
```

| 件 | checkpatch `--strict --no-tree`（走 stdin，`PITFALLS #725` 口径） |
|---|---|
| m8-0001 / m8-0002 / m8-0003 / m1u6-0001 / m11-0001 | **0 errors, 0 warnings**（后四枚仅 0–1 条 `checks`） |
| m11-0002 | 0 errors, **1 warning**：`LINUX_VERSION_CODE should be avoided` |
| p3-0001 | 0 errors, **1 warning**：`Unknown commit id '39a750ff5fc9'`（`Fixes:` 指向上游真实提交，`--no-tree` 无历史可查） |

**两条 W 都不是本轮引入**：对**源件**跑同一条命令，输出完全一致（`m11-0002` = 0E1W、`p3` = 0E1W），
`m11-0002` 的 W 命中的是**上游既有** `ramoops_init_przs(…, LINUX_VERSION_CODE, …)` 调用行的启发式，
`p3` 的 W 是 `--no-tree` 的取数限制。**故本报告不写「0E0W」，写 0E + 2 条继承性 W（带出处）**。

未做：DT 门（`dtbs_check`）——本轮**未编译内核**（无 build-slot take；任务明确「不编译」）。

## 7. 越界自查

```sh
git status --porcelain            # 只应出现：patches/upstream/rebase-20261204/（新建）、archive/20261219-reports-old/upstream-rebase-prep-20261204.md（新建）
git diff --quiet -- patches/upstream/ ':!patches/upstream/rebase-20261204'   # 已冻结
git diff --quiet -- TASKS/UPSTREAM.md TASKS/G1.md TASKS/G2.md
```
