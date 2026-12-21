# vk200：preserve 路径 `smr_mask_mask` 定宽落成生产件
> 轮次：2026-12-04 第十一轮 lane K（worker，纯主机侧**核验 + 落账**）。零编译、零设备写、零外发；
> 内核树 `build/replay-20261129/pristine-7.3.6` **只读**（未打补丁、未改 assume-unchanged 位、未编译）。
## 0. 一句话

`out/boot-elden-vk200.img` = lane I 零写盘上机 PASS 的试机件 `out/boot-elden-t82-preserve-mask-20261204.img`
的**逐字节同件**（85 848 064 B，sha256 `4947b447…61cff5`，未重打包、未重编），出处 = 树 `a6726a2def8f`
+ 单枚 fork-local 补丁 `bfb99f3b…b64f7`，UTS 与在机 `/lib/modules` 同名 ⇒ 模块 delta = 0。
## 1. 独立复核实测（不引用报告转述；命令都写在这里，父代理可原样重跑）

| # | 项 | 读数 | 命令 |
|---|---|---|---|
| 1 | 件 sha256 | `4947b447b399ec97f0c353ccfaa294b9e17dbb5520a71d82366462c78761cff5`（85 848 064 B） | `sha256sum out/boot-elden-t82-preserve-mask-20261204.img out/boot-elden-vk200.img` |
| 2 | 自拆三段（`mkbootimg.py --unpack`） | kernel / dtb / ramdisk 见 §2 表 | `python3 scripts/mkbootimg.py --unpack <img> --unpack-dir /tmp/k-unp` |
| 3 | dtb 与树 | `cmp` **IDENTICAL**（153 136 B） | `cmp /tmp/k-unp/dtb build/replay-20261129/pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb` |
| 4 | ramdisk 与生产全量件 | `cmp` **IDENTICAL**（64 595 425 B） | `cmp /tmp/k-unp/ramdisk out/ramdisk-vk189-extracted.cpio.gz` |
| 5 | 补丁 sha256 | `bfb99f3b700bcae09e2d15ed54fd61e7a37cd63600f0682cb89ff30bec2b64f7` | `sha256sum patches-userland/arm-smmu-preserve-mask-20261204/0001-*.patch` |
| 6 | 补丁在**件**里 | 件内 kernel `strings` 命中 `preserved SMR mask width` = **1**；树自产 `arch/arm64/boot/Image.gz` 命中 = **0** | `zcat /tmp/k-unp/kernel \| strings \| grep -c 'preserved SMR mask width'` |
| 7 | 打包闸门 | `KDIR=build/replay-20261129/pristine-7.3.6 scripts/assert-kernel-sane.sh /tmp/k-unp/kernel` → **rc=0**（ABI 27 项一致、UTS 对齐、核心段非陈旧） | 同左 |
| 8 | vk200 件与试机件同字节 | 两文件 sha 相同、inode 不同（真实拷贝，非 `cp -l`） | `stat -c '%i %n' out/boot-elden-vk200.img out/boot-elden-t82-*.img` |
## 2. 件与段哈希表

| 段 | 大小 | sha256 | 对照 |
|---|---|---|---|
| 整件 `out/boot-elden-vk200.img` | 85 848 064 B | `4947b447b399ec97f0c353ccfaa294b9e17dbb5520a71d82366462c78761cff5` | = 试机件（逐字节） |
| kernel（`Image.gz`） | 21 087 099 B | `7525da06b5805cd05a273ea4260c088c4c221f38d6045019dbb5e71406b5b30f` | 件内回读 |
| dtb | 153 136 B | `8d1468a4d6e0b29a1bd9e9f7b7b76d447cd422bf576bb1c7dc5aa77d89ed8968` | = 树 DTB（生产 DTB） |
| ramdisk | 64 595 425 B | `3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e` | = `out/ramdisk-vk189-extracted.cpio.gz`（全量） |
| UTS（件内） | — | `Linux version 7.3.6-debug-vk189-suspend-ga6726a2def8f` | = 在机 `/lib/modules` 目录名 |
## 3. 出处链（**含一处计划描述与实测不符**）

- 源码 = `build/replay-20261129/pristine-7.3.6` @ `a6726a2def8f12b625e851930149c6be8fa82146`（`git log -1` 实读）。
- 补丁 = `patches-userland/arm-smmu-preserve-mask-20261204/0001-iommu-arm-smmu-measure-smr-mask-width.patch`
  （+38 行，1 文件；sha 见 §1 #5）。
- **实测事实（推翻 PLAN §0 的叙述）**：PLAN/派发说明称「补丁打在树的**工作区**，git assume-unchanged 掩蔽」。
  实测该树：`git status --porcelain` 空、`git ls-files -v` **无任何** assume-unchanged / skip-worktree 条目、
  `grep -c arm_smmu_measure_smr_mask_width arm-smmu.c` = **0**、`arm-smmu.c` mtime 仍为 Nov 29 14:08。
  即：**pristine 树从未打过这枚补丁**。补丁只活在 lane I 建的一次性 worktree `/tmp/t82pm-build`
  （`git worktree add --detach` + `git apply` + `update-index --assume-unchanged`），该 worktree 已删除。
  ⇒ 这是**隐患提醒**：件的完整构建上下文不在盘上，复查只能靠件内证据 + 补丁文件 + 本节的复现配方；
  任何人从 pristine 树直接重编都**不会**得到本件（会退回未修 `smr_mask_mask` 的行为）。
- 门禁侧口径同步：`gate.sh` 的 K5 原判据（grep 树内 `arm-smmu.c` 含新函数）与本树"pristine"口径互斥，
  经父代理 2026-12-04 裁定 B 改为等强的**件内**证据（补丁文件 sha + 件内命中 1 + 树自产 Image.gz 命中 0）。
- `manifest` 记录同名 provenance：`build_worktree=/tmp/t82pm-build (deleted 2026-12-04)`、
  `provenance_note=…`、`verification=TRIAL_PASS_ON_DEVICE_2026-12-04`。
## 4. 可复现的重建配方（原 worktree 已删；**本 lane 未执行**，不重编）

```bash
cd /home/xuqianhui/y700-elden
WT=/tmp/t82pm-build                       # 与原 worktree 同名
git -C build/replay-20261129/pristine-7.3.6 worktree add --detach $WT a6726a2def8f
cp build/replay-20261129/pristine-7.3.6/.config $WT/.config      # 源 sha 22cc3294d057…
git -C $WT apply "$PWD"/patches-userland/arm-smmu-preserve-mask-20261204/0001-*.patch
git -C $WT update-index --assume-unchanged drivers/iommu/arm/arm-smmu/arm-smmu.c   # 钉住 setlocalversion
. scripts/env-build.sh
make -C $WT ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" syncconfig
build-slot take y700-elden:vk200-rebuild --jobs 12
JOBS=12 KDIR=$WT bash scripts/build-kernel.sh
VERSION=vk200 KDIR=$WT RAMDISK="$PWD/out/ramdisk-vk189-extracted.cpio.gz" bash scripts/build-boot.sh
build-slot drop --owner y700-elden:vk200-rebuild
```

mkbootimg 参数（`manifest` 的 `mkbootimg_args` 原文）：`--header_version 2 --os_version 15.0.0
--os_patch_level 2025-08 --kernel $WT/arch/arm64/boot/Image.gz --ramdisk out/ramdisk-vk189-extracted.cpio.gz
--dtb $WT/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb` + cmdline（`… arm-smmu.disable_bypass=0
elden_root=LABEL=linux androidboot.slot_suffix=_b`）+ `--base 0x0 --kernel_offset 0x8000 --ramdisk_offset 0x1000000
--second_offset 0xf00000 --tags_offset 0x100 --dtb_offset 0x1f00000 --pagesize 4096`。
## 5. 模块 delta = 0 的依据

| 判据 | 读数 | 证据 |
|---|---|---|
| `arm-smmu` 是 builtin | 树 `.config`：`CONFIG_ARM_SMMU=y`（连带 `CONFIG_ARM_SMMU_QCOM=y`） | `grep -E '^CONFIG_ARM_SMMU(=|_)' build/replay-20261129/pristine-7.3.6/.config` |
| 补丁只改 builtin 源 | 补丁 diff stat = `drivers/iommu/arm/arm-smmu/arm-smmu.c \| 38 +`（单文件） | 补丁本身 |
| UTS 与在机模块树同名 | `7.3.6-debug-vk189-suspend-ga6726a2def8f` = 在机 `/lib/modules/` 目录名 | 件内 UTS（§2）|

⇒ 补丁不进任何 `.ko`，`/lib/modules/<UTS>` 无需重部署；上机只需换 `boot_b`。
**结论**：vk200 的 UTS 与在机 `/lib/modules` 同名 ⇒ 零模块部署；**这不是缺陷，是 preserve-mask 只改 builtin 的必然结果**。
（因此身份表把它记成 `uts_dup4` —— 多个不同二进制共享同一 UTS 串是「钉 LOCALVERSION」的设计后果，
按既有口径在 `versions/vk-ledger-known-issues.tsv` 登记一行 `vk200 uts_dup` 才降级为 WARN；**不是重号**，vk200 只有一个件。）
## 6. 上机证据

`archive/20261219-reports-old/t82-preserve-mask-device-20261204.md`：**零写盘** `fastboot boot out/boot-elden-t82-preserve-mask-20261204.img`
（同件）真机 PASS；重启即回生产槽，未写任何分区。vk200 是该件的生产命名副本，判据/读数不因改名变化
（父代理本轮后续 `flash-b.sh` 到 `boot_b` = 首次持久化）。
## 7. 复现风险

该件的构建工作树 `/tmp/t82pm-build` 已删，二次构建只能**逐字节核对 kernel 段哈希 `7525da06…`**：
同一树 + 同一补丁 + 同一 config 理论上可复现 `Image.gz`，但 `uname -v` 里的构建时间戳/编译器调用序
会让 `Image.gz` 可能不同 —— 不同则以段哈希 + `--version` 口径对账（**不要**为了"可复现"去重编本 lane 的件）。
## 8. 回滚路径

`boot_b` 回滚件 = **vk199**（`out/boot-elden-vk199.img`，85 848 064 B sha `90bbd750…f97f`，= 现生产件）：
`bash scripts/flash-b.sh out/boot-elden-vk199.img --reboot`。试机阶段的零写盘路径（`fastboot boot <img>` + 直接重启）
仍然可用，不落任何分区。
## 9. 落账与门禁读数

| 项 | 结果 |
|---|---|
| `versions/vk-registry.tsv` | **只追加** vk200 行（bucket `replay-736-preserve-mask`，2026-12-04）；历史行未动，行数 149 → 150 |
| `out/boot-elden-vk200.img` | 85 848 064 B，sha `4947b447…61cff5`（`cp` 真拷贝，inode 与来源不同） |
| `out/boot-elden-vk200.manifest` | 由 t82 manifest 派生（改名 version/image、`project_git_head` → 当前 HEAD `e99134d9bc112a351867b91d85723bc8485d9499`、`verification=TRIAL_PASS_ON_DEVICE_2026-12-04`、加 `build_worktree` / `artifact_source` / `provenance_note` / `rollback_image`；**未重打包**，四段哈希与 t82 件同值） |
| `scripts/assert-kernel-sane.sh` | rc=**0**（对 `/tmp/k-unp/kernel`，`KDIR=` pristine 树；跳过 mtime 陈旧检测，见脚本 §4 注释） |
| `versions/vk-kernel-identity.tsv` | 在 vk199 行后插入 vk200 行（取自 `python3 scripts/vk-identity.py` 的**只读 stdout**；整表未重生成 —— 重生成会丢掉已归档件行）；`src_missing\|kbin_shared2\|uts_dup4` |
| `versions/kernel-src-archive.tsv` | 追加 vk200 行 + 注释（三列 `vk200 / boot-elden-vk200.img / a6726a2def8f`；源树不在 `linux/` 约定路径 ⇒ 与 T82 各件同口径"暂不可核"） |
| `versions/vk-ledger-known-issues.tsv` | 追加 `vk200 uts_dup` 一行（理由见 §5：刻意复用在机 UTS ⇒ 零模块部署；不加则 §5d 报硬错 `uts_dup4`）。**该表不在 lane K 原文件清单内**，属"清零 05 门的最小补充"，已报备父代理 |
| `scripts/assert-kernel-sane.sh` | rc=**0**（对 `/tmp/k-unp/kernel`，`KDIR=` pristine 树；跳过 mtime 陈旧检测，见脚本 §4 注释） |
| `bash scripts/check-doctor.sh --only 05` | **FAIL=0**（5 条 WARN 全是存量：源树不可核 22 行 / 已知例外 / `boot-elden.img` 无号拷贝 / 云盘归档 / 降级一致 C=2） |
| `bash .pi/plans/2026-12-04-第十一轮-派发/gate.sh --lane k` | **rc=0**（K5 按裁定 B 换件内证据；K7 按裁定 A 换「vk50/vk199 锚点 + 行数 ≥149」——原写死 `≥199` 与实际行数口径不符） |
## 10. 复跑命令（父代理独立复核用，全部只读）

```bash
cd /home/xuqianhui/y700-elden
sha256sum out/boot-elden-vk200.img out/boot-elden-t82-preserve-mask-20261204.img
rm -rf /tmp/k-unp && python3 scripts/mkbootimg.py --unpack out/boot-elden-vk200.img --unpack-dir /tmp/k-unp
sha256sum /tmp/k-unp/kernel /tmp/k-unp/dtb /tmp/k-unp/ramdisk
zcat /tmp/k-unp/kernel | strings | grep -c 'preserved SMR mask width'         # 期望 1
KIMG=/tmp/k-unp/kernel KDIR=build/replay-20261129/pristine-7.3.6 bash scripts/assert-kernel-sane.sh
bash scripts/check-doctor.sh --only 05
bash .pi/plans/2026-12-04-第十一轮-派发/gate.sh --lane k
```

## 11. 上机持久化（第十一轮，2026-12-04 16:0x CST；父代理串行）

`bash scripts/flash-b.sh out/boot-elden-vk200.img --reboot` → `boot_b` 写前 `byte6=0x77 retry=6 active=1 succ=1`，
签名件 sha256 `7bb214c4…2bb3bd`（O_DIRECT 直读，96 MiB），readback 同值 ⇒ OK。新 boot_id `78f20fa7-0ec6-4d41-a018-b4039433b47f`。

| 判据 | vk199（上一 boot） | **vk200（本 boot）** |
|---|---|---|
| `SMR mask .* out of range` | 22 | **0** |
| `Adding to iommu group` | 26 | **35** |
| `fastrpc:compute-cb@…` 附上 group | 0（11 个被打挂） | **15** |
| `Unhandled context fault` | 0 | 0 |
| `card0-DSI-1` / `phoc` / `--failed` | connected / 1 / 0 | connected / 1 / 0 |
| `device-regression --quick` | 7P/0F/3S | **8P/0F/2S** |

manifest 的 `verification` 已由 `TRIAL_PASS_ON_DEVICE_2026-12-04` 补成
`…;PERSISTED_boot_b_2026-12-04(boot_id=78f20fa7;smr_out_of_range=0;iommu_groups=35;fastrpc_cb=15)`；
音频/传感器与新门读数见 `archive/20261219-reports-old/audio-selfheal-acceptance-20261204.md`。回滚件仍是 vk199。
