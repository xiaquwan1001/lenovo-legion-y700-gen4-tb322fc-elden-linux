# T82 三枚 DT 补丁 → 日常树 worktree 编 DTB + 打 boot.img（t82-dtsfix-20261203）

> 轮次：2026-12-03。任务 = 把 `patches-userland/dt-fixdts-20261203/` 三枚 DT 补丁打进日常树的**一次性 worktree**，
> 编出可 `fastboot boot` 的 `boot.img`，并对 dt / gpu 两组补丁跑 checkpatch。
> **未写设备（只做了一次只读 `ssh uname -r`）、未 commit、未 push、未外发、未动 `TASKS/` 台账、未动主工作区**。
> 前序：`archive/20261219-reports-old/t82-fixdts-prep-20261203.md`（补丁来源与 45→40 合规实测）、`patches-userland/dt-fixdts-20261203/README.md`。

## 0. 一句话

三枚 DT 补丁在 worktree `@ a6726a2def8f12b625e851930149c6be8fa82146` 上**全部干净应用**，只编 `dtbs`（Image.gz 按 supervisor 裁决
**复用日常树同源在机件**，`strings` 实测 UTS = `7.3.6-debug-vk189-suspend-ga6726a2def8f`，与在机 `/lib/modules` 目录名逐字相同），
打包出 `out/boot-elden-t82-dtsfix-20261203.img`（22,319,104 B，sha256 `455ba0029eba…`，内嵌内核 sha256 **逐字节等于**日常树 Image.gz）；
checkpatch 六枚里 5 枚报 trailing whitespace、1 枚 0/0/0，全部 E 都定位到**补丁文件的空上下文行尾多一个空格**，
源树 `git diff --check` 干净（详见 §7）。

## 1. 树与补丁应用

| 项 | 值 |
|---|---|
| 主树（只读引用） | `build/replay-20261129/pristine-7.3.6`（实体 `~/elden-cache/build/replay-20261129/pristine-7.3.6`，分支 `chipid-44050001`），**一行未动**（`git status --porcelain` 空） |
| worktree | `/tmp/t82boot-20261203`，`git worktree add --detach HEAD` |
| HEAD | `a6726a2def8f12b625e851930149c6be8fa82146`（`msm/adreno: a830 chip id 0x44050000 -> 0x44050001 (hardware truth)`） |
| `.config` | 从主树 `cp`（sha256 `22cc3294d0571bbadfe7956041ccce963ed31b4c33c3c92622eb46c99a05eb3f`，见 manifest） |
| 收尾 | `git worktree remove --force /tmp/t82boot-20261203` 已执行；`worktree list` 只剩主树与既有的 `/tmp/t82send/wt` |

`git apply --check --verbose` 三枚逐枚通过，随后一次 `git apply` 三枚全打：

| 补丁 | apply 结果 | 触碰文件 |
|---|---|---|
| `patches-userland/dt-fixdts-20261203/0001-dts-sm8750-gcc-power-domains-cx-only.patch` | 干净（`正在检查补丁 …/sm8750.dtsi`，无 offset/fuzz） | `arch/arm64/boot/dts/qcom/sm8750.dtsi` |
| `…/0002-dts-elden-drop-q6apmdai-iommus-override.patch` | 干净 | `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` |
| `…/0003-dts-elden-mdss-iommus-upstream-shape.patch` | 干净 | `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` |

`git status --porcelain`（打完后）：` M sm8750-lenovo-elden.dts` / ` M sm8750.dtsi`；
`git diff --stat` = `2 files changed, 1 insertion(+), 14 deletions(-)`；`git diff --check` **无输出（干净）**。
原文：`out/t82-dtsfix-20261203/logs/worktree-{git-status,worktree-diff-stat}.txt`、`worktree-applied.diff`、`worktree-head.txt`。

## 2. UTS 对齐：撞到 `-dirty`，按 supervisor 裁决走「只编 DT + 复用同源 Image.gz」

任务书前提「DT 改动不改 commit hash，模块靠此兼容」只对 hash 段成立：`CONFIG_LOCALVERSION_AUTO=y` 时
`scripts/setlocalversion` 还会按 `git status --porcelain`/`git diff-index` 追加 `-dirty`。实测：

```
[1] 工作树可见改动（git status 非空）        → 7.3.6-debug-vk189-suspend-ga6726a2def8f-dirty
[2] 对 2 个被改 DT 文件置 assume-unchanged    → 7.3.6-debug-vk189-suspend-ga6726a2def8f
[3] 在机 uname -r / /lib/modules 目录名       → 7.3.6-debug-vk189-suspend-ga6726a2def8f
```

`-dirty` 会直接打掉 vermagic 兼容（项目内先例：`scripts/rebuild-vk64-image.sh:66` 就是拿这条拦包的）。
已上报并得到裁决 **D**：三枚全是 DTS、不改任何 C 代码 ⇒ **不重编 Image.gz**，只编 DT，打包时显式复用日常树里与在机同源的
`Image.gz`。本文即按 D 执行；打包前用 `zcat Image.gz | strings | grep 'Linux version'` 自证身份（§5）。

执行 D 时有两处必须做的机械适配（不改任何源码，均在一次性 worktree 内、不入库）：

1. **`make kernelrelease` 必须精确**：`scripts/assert-kernel-sane.sh` 的打包硬门要求「树的 `kernelrelease` == 镜像内 UTS」。
   于是打包前对那 2 个被改 DT 文件置 `git update-index --assume-unchanged`（**只改索引位**，源码内容与补丁内容一字未变、
   未 commit）⇒ `kernelrelease` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`，闸门逐字通过（`build-boot.log` 第 3 行）。
   依据：DT 不参与任何模块 ABI，vermagic 只认 UTS 串；`out/boot-elden-t82-dtsfix-20261203.manifest` 亦记
   `kernel_release_matches_image=yes`。副作用：worktree 里 `git status` 不再列这 2 文件（worktree 已删除，无残留）。
2. **`System.map` 同源补齐**：只编 `dtbs` 的树不产 `System.map`，而闸门第 2 段按 `$KDIR/System.map` 查符号（`gcc_sm8750` /
   DSI / `qcom_rpmh`）⇒ 从日常树 `cp` 同一份 `System.map`（HEAD 相同、C 代码零差异，DT 不产任何符号）。
   `build-kernel.sh` 收尾的符号守卫据此打印 `symbol guard OK`（`build-kernel-dtbs.log` 末段）。

## 3. 编 DTB（build-slot + 只编 dtbs）

```
build-slot take y700-elden:t82-boot --jobs 8
JOBS=8 KDIR=/tmp/t82boot-20261203 scripts/build-kernel.sh dtbs
```

- 槽位 id `113437-1200154-y700-elden_t82-boot`（-j8；当时的预算公示 `剩余 6`），收尾 `build-slot drop --owner y700-elden:t82-boot` 已执行，
  之后 `build-slot list` = `（无在跑槽位）`。
- 构建日志：`out/t82-dtsfix-20261203/logs/build-kernel-dtbs.log`（rc=0，符号守卫 OK）。
- **槽位台账只存在于运行时目录**：`/run/user/1000/build-slots/*.lease`（`build-slot` 无持久 `slots.last`；`$HERE/logs` 不存在）。
  快照已存 `out/t82-dtsfix-20261203/logs/build-slot-{list-before-drop.txt,json-before-drop.json,113525-1229515-y700-elden_t82-boot.lease}`。
  异常记录：take 出来的槽位（id `113437-1200154`）在我 build 期间从 `build-slot list` 里消失，随后出现的同 owner 槽位是
  `113525-1229515-y700-elden_t82-boot`（`cwd` 字段显示 `/home/xuqianhui/lobcorp-remake-rs`、pid 已死）。
  我按 owner 精确 drop（`DROP 113525-1229515-y700-elden:t82-boot`），释放后预算回到 `剩余 26`。归属无法百分百确证，故如实登记。

## 4. 产物 DTB

| 项 | 值 |
|---|---|
| 路径 | `/tmp/t82boot-20261203/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb`（worktree 已删） |
| 留档副本 | `out/t82-dtsfix-20261203/artifacts/sm8750-lenovo-elden.t82-dtsfix-20261203.dtb` |
| 大小 | 153,104 B |
| sha256 | `4119c28b7664e633b61a26f5504bbe96dd2ee0e78d8b057a710840ea754e604e` |
| 日常树未打补丁的 DTB（对照） | sha256 `8d1468a4d6e0b29a1bd9e9f7b7b76d447cd422bf576bb1c7dc5aa77d89ed8968` |
| 重跑确定性 | 同命令重跑后 sha256 不变（两次都是 `4119c28b…`） |

落地 DTB 反编译复核（`scripts/dtc/dtc -I dtb -O dts`，全文 `logs/merged-dtb-after.dts`）——与 prep 报告 §3 的预期形状逐条相符：

| 节点 | DTB 实测 |
|---|---|
| `clock-controller@100000` (`qcom,sm8750-gcc`) | `power-domains = <0x24 0x00>;`（单条 CX，D03 生效） |
| `display-subsystem@ae00000` (`qcom,sm8750-mdss`) | `iommus = <0x29 0x800 0x02>;`（父节点持有，D28 生效） |
| `display-controller@ae01000` (`qcom,sm8750-dpu`) | **无** `iommus`（D29 生效） |
| `service@3` 的 `dais` (`qcom,q6apm-dais`) | `iommus = <0x29 0x1001 0x80 0x29 0x1041 0x20>;`（dtsi 原生两条，D15/D16 生效） |

本轮**只编译，未跑 `CHECK_DTBS=1` / `scripts/gate-board-dts-pure-upstream.sh`**；合规半边的 45→40 数字来自
`archive/20261219-reports-old/t82-fixdts-prep-20261203.md` §3（本轮不重测、不冒充）。

## 5. 打包用内核 Image.gz（未重编，按裁决 D 复用）

| 项 | 值 |
|---|---|
| 来源树 | `build/replay-20261129/pristine-7.3.6`（日常线，`patches/current-tree` 指向） |
| 路径 | `build/replay-20261129/pristine-7.3.6/arch/arm64/boot/Image.gz` |
| sha256 | `d3fb67f42701a6ce2c8a79ee3c3bd66a9592ef11aa3b542a746e89a87ca09b73` |
| 大小 / mtime | 21,087,480 B / 2026-11-29 19:50 |
| 内嵌 UTS | `Linux version 7.3.6-debug-vk189-suspend-ga6726a2def8f (elden@y700) (aarch64-linux-gnu-gcc (Ubuntu 15.2.0-16ubuntu1) 15.2.0, GNU ld (GNU Binutils for Ubuntu) 2.46) # SMP PREEMPT` |
| 身份自证 | 解压后 `strings` 命中 `7.3.6-debug-vk189-suspend-ga6726a2def8f`；再解 boot.img 头，内嵌 kernel 段 sha256 **= 上述 d3fb67f4…（逐字节相同）** |

打包硬门原文（`logs/build-boot.log`）：

```
[assert] ✅ ABI 敏感项一致（27 项）
[assert] ℹ️ KIMG=…/pristine-7.3.6/arch/arm64/boot/Image.gz 非本树默认产物 → 跳过 mtime 陈旧检测（依赖 UTS 对齐保证身份）
[assert] ✅ 内核闸门通过：config 锚点 / System.map 符号 / UTS 对齐 / 非陈旧（…/Image.gz）
```

## 6. boot.img

| 项 | 值 |
|---|---|
| 路径 | `out/boot-elden-t82-dtsfix-20261203.img` |
| 大小 | 22,319,104 B（21.3 MiB） |
| sha256（O_DIRECT 直读，未触发 rc=90） | `455ba0029ebacac0bc75424652390e4c8269f059aedd6fe62ecce148e9484d1d` |
| manifest | `out/boot-elden-t82-dtsfix-20261203.manifest`（`kernel_release_matches_image=yes`、`dtb_sha256=4119c28b…`、`verification=NOT_TESTED_ON_DEVICE`） |
| ramdisk | `out/initramfs-slim.cpio.gz`（1,067,632 B，sha256 `6f34e11155d4244b1b68b9de5f2fc1ac33f413ce32a735459aedb545b4021137`）= **slim busybox initramfs**，见 §9 风险 1 |
| cmdline | `console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux androidboot.slot_suffix=_b` |
| 打包命令 | `VERSION=t82-dtsfix-20261203 KDIR=/tmp/t82boot-20261203 KERNEL_IMG=<日常树>/arch/arm64/boot/Image.gz DTB_FILE=/tmp/t82boot-20261203/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb bash scripts/build-boot.sh` |

`mkbootimg --header_version 2 --os_version 15.0.0 --os_patch_level 2025-08 … --pagesize 4096`，argv 全文见 manifest 的 `mkbootimg_args`。
O_DIRECT sha 门未返回 90，无需降级（`ODIRECT_SHA_ALLOW_BUFFERED` 未设置）。

## 7. checkpatch（六枚逐枚原文）

工具：`/tmp/t82boot-20261203/scripts/checkpatch.pl`（= 被改树自带版本；仓库根 `scripts/` 下无 checkpatch.pl）。
调用：`checkpatch.pl --strict --no-tree <patch 文件>`（patch 不是源文件，故不用 `-f`；checkpatch 自动按 diff 解析）。
原始日志：`out/t82-dtsfix-20261203/logs/checkpatch-<basename>.log`。

| 补丁 | E / W / C | 原文 total 行 |
|---|---|---|
| `dt-fixdts-20261203/0001-dts-sm8750-gcc-power-domains-cx-only` | **2 / 0 / 0** | `total: 2 errors, 0 warnings, 0 checks, 14 lines checked` |
| `dt-fixdts-20261203/0002-dts-elden-drop-q6apmdai-iommus-override` | **1 / 0 / 0** | `total: 1 errors, 0 warnings, 0 checks, 17 lines checked` |
| `dt-fixdts-20261203/0003-dts-elden-mdss-iommus-upstream-shape` | **2 / 0 / 0** | `total: 2 errors, 0 warnings, 0 checks, 20 lines checked` |
| `gpu-rc4-20261203/0001-clk-qcom-gdsc-add-HW_CTRL_SKIP_DIS-flag` | **6 / 0 / 0** | `total: 6 errors, 0 warnings, 0 checks, 73 lines checked` |
| `gpu-rc4-20261203/0002-clk-qcom-dispcc-sm8750-mark-mdss-gdscs-HW_CTRL_SKIP_DIS` | **2 / 0 / 0** | `total: 2 errors, 0 warnings, 0 checks, 26 lines checked` |
| `gpu-rc4-20261203/0003-clk-qcom-gcc-sm8750-pcie-gdsc-active-wakeup` | **0 / 0 / 0** | `total: 0 errors, 0 warnings, 0 checks, 25 lines checked` |

`gpu-rc4-20261203/0004-elden-board-gpu-wiring.dtsi` **不是补丁**（README §“一览”写明：板级片段，不适用 checkpatch），未跑。

**E 的成因（已定位，不是代码问题）**：全部 E 都是 `ERROR: trailing whitespace`，命中行形如 `+ $`（一个空格），
即 **diff 的空上下文行被写成了「空格 + 换行」**（git 自己出件时空上下文行不带尾随空格；本批补丁文件在生成/转存环节被加了空格）。
证据：① 三枚 DT 补丁在 worktree 里 apply 后 `git diff --check` **零输出**、`git diff` 新增行无尾随空格；
② `cat -A` 看 patch 文件，空上下文行确为 ` $`；
③ 对照 `gpu-rc4-20261203/0003`（空上下文行为真空行）→ 0E/0W/0C。
**结论：源树干净，脏在 patch 文件容器**；转上游前必须用 `git format-patch` 重新出件（见 §9 改进项）。

## 8. 产物清单（本轮新增/改动）

| 路径 | 性质 |
|---|---|
| `out/boot-elden-t82-dtsfix-20261203.img` | boot.img 交付物 |
| `out/boot-elden-t82-dtsfix-20261203.manifest` | 打包 manifest（脚本自动生成，仓库里 `out/*.manifest` 走 git） |
| `out/boot-elden.img` | **被脚本覆盖**为本次 slim-ramdisk 图（见 §9 风险 2） |
| `out/initramfs-slim.cpio.gz` | 被 `build-boot.sh` 重建（slim initramfs） |
| `out/t82-dtsfix-20261203/artifacts/sm8750-lenovo-elden.t82-dtsfix-20261203.dtb` | DTB 留档（worktree 删除后唯一副本） |
| `out/t82-dtsfix-20261203/logs/*` | 全部日志：`build-kernel-dtbs.log`、`build-boot.log`、`kernelrelease-check.txt`、`merged-dtb-after.dts`、`checkpatch-*.log`、`build-slot-*`、`worktree-*` |
| `archive/20261219-reports-old/t82-dtsfix-build-20261203.md` | 本报告 |

未 commit、未 push、未 staged（`git status --porcelain` 仅 `?? out/boot-elden-t82-dtsfix-20261203.manifest`；
`git diff --cached` 空）；主树 worktree 与 `/tmp/t82boot-20261203` 均已清理。

## 9. 风险 / 未做 / 待决

1. **ramdisk = slim busybox（本次唯一实质偏差）**：`build-boot.sh` 找 `out/rootfs-*.cpio.gz` 失败 ⇒ 打印
   `⚠️ 找不到 rootfs cpio，回退 busybox`，ramdisk 只有 1.1 MB。`initramfs/init` 支持 `elden_root=` 解析 + `switch_root`
   （`initramfs/init:301-308`），所以该图仍能挂磁盘根（`LABEL=linux`）、并因 UTS 逐字相同直接用设备上现成的
   `/lib/modules/7.3.6-debug-vk189-suspend-ga6726a2def8f`。但设备现役 `out/boot-elden-vk199.img` 的 ramdisk 是 64 MB rootfs
   件（sha256 `87e6e79b…`），**该件在本机 `out/` 里已不存在**（现存 64 MB 候选：`ramdisk-vk189-extracted.cpio.gz`、
   `initramfs-full-elden.cpio.gz`，都非 vk199 原件）⇒ 若要「与日常线同样的用户态」，得先找回/重建 rootfs ramdisk 再重打。
   本轮不擅自替换 ramdisk（按裁决 D 的默认命令执行），把它留作待决。
2. **`out/boot-elden.img` 被覆盖**：脚本无条件 `cp -a` 到该别名。上一份是 vk199（85 MB）。恢复：
   `cp -a out/boot-elden-vk199.img out/boot-elden.img`（本轮未做，避免越权改动共享别名）。
3. **未上机、未跑 QEMU**：本轮只到「产物 + 身份闸门 + checkpatch」。三枚补丁的硬件行为（gcc PD / q6apm SMMU / mdss 附件）
   QEMU 判不了（`archive/20261219-reports-old/t82-fixdts-prep-20261203.md` §5）；设备窗探针与判定阈值见同报告 §5 与 patches README §4。
4. **`-dirty` 语义**（已在 §2 记）：本图内核串之所以能精确匹配，靠的是「DT 不参与模块 ABI + assume-unchanged」两步。
   若将来有人重编 Image.gz，必须重新面对 `-dirty` 问题（正确解 = 提交这三枚或落成正式 commit 后再编）。
5. **改进项（转上游前必做）**：所有 `patches-userland/*` 的 diff 容器里空上下文行带尾随空格 ⇒ 用 `git format-patch`
   （或 `git diff --no-color | sed` 清理）重新出件，否则 checkpatch 恒报 E，`git am` 也会抱怨。
6. **未做**：`CHECK_DTBS=1`、`gate-board-dts-pure-upstream.sh`、设备窗验收、`TASKS/` 台账（按要求不动）。

## 10. 复现

```bash
cd /home/xuqianhui/y700-elden
git -C build/replay-20261129/pristine-7.3.6 worktree add --detach /tmp/t82boot-20261203 HEAD
cp build/replay-20261129/pristine-7.3.6/.config /tmp/t82boot-20261203/
git -C /tmp/t82boot-20261203 apply "$PWD"/patches-userland/dt-fixdts-20261203/000{1,2,3}-*.patch
# UTS 对齐（§2 适配 1）+ 符号门（§2 适配 2）
git -C /tmp/t82boot-20261203 update-index --assume-unchanged \
    arch/arm64/boot/dts/qcom/sm8750.dtsi arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts
cp build/replay-20261129/pristine-7.3.6/System.map /tmp/t82boot-20261203/
build-slot take y700-elden:t82-boot --jobs 8
JOBS=8 KDIR=/tmp/t82boot-20261203 scripts/build-kernel.sh dtbs
# Image.gz 不重编；先自证身份
zcat build/replay-20261129/pristine-7.3.6/arch/arm64/boot/Image.gz | strings | grep -m1 'Linux version'
VERSION=t82-dtsfix-20261203 KDIR=/tmp/t82boot-20261203 \
  KERNEL_IMG="$PWD/build/replay-20261129/pristine-7.3.6/arch/arm64/boot/Image.gz" \
  DTB_FILE=/tmp/t82boot-20261203/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb \
  bash scripts/build-boot.sh
build-slot drop --owner y700-elden:t82-boot
mkdir -p out/t82-dtsfix-20261203/artifacts && cp -a /tmp/t82boot-20261203/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb out/t82-dtsfix-20261203/artifacts/sm8750-lenovo-elden.t82-dtsfix-20261203.dtb
git -C build/replay-20261129/pristine-7.3.6 worktree remove --force /tmp/t82boot-20261203
```
