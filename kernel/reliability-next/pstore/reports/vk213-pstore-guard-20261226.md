# vk213 — vk212 生产基线 + pstore/ram initrd-overlap guard（离线构建与静态/QEMU 验收）

日期：2026-12-26（CST）｜lane `T-pstore-guard-vk213`｜状态词：**已上机（`fastboot boot` 零写盘 PASS）/ 未写 boot_b / 未走 GRUB 臂**

---

## 0. 数字结论（先看这一段）

| 项 | 值 |
|---|---|
| vk 号 | **vk213**（`device/scripts/vk-alloc.sh alloc T-pstore-guard-vk213 …`，`vk-registry.tsv` 末行） |
| 源树 | `kernel/cache/trees/active/pstore-guard-v2-20261226`，分支 **`vk213-pstore-guard`**，HEAD **`b0e1bc378bffc47352f227e8b0bb5252cfbcf51b`**（clean，父提交 `0c176e8fd5eb` = vk212 源提交） |
| 内核改动 | **仅 3 文件**：`fs/pstore/ram.c` +103/−24、`include/linux/initrd.h` +7、`init/initramfs.c` +12（测试 DTS 已 `git checkout --` 还原） |
| UTS | `7.4.0-rc6-debug-vk189-suspend-rustbinder-gb0e1bc378bff`（**无 `-dirty`**） |
| `Image.gz` | 21 494 902 B，sha **`ef756e8279fe55db535a8e436c7ae1f905d17821e851eebeeb4cc228cb21587a`** |
| `Image`（解压） | 65 298 944 B，sha **`da666d35cd6643cdd9da52c15474d89d721d5dc26fd2ccf1d51edd87df6903b5`** |
| DTB | 153 467 B，sha **`0a4452acfc4e7546f6c1d82d52054a6a68ecee5f742c342af698a46ba2fff53d`** = **与 vk212 生产 DTB 逐字节相同** |
| ramdisk | 64 595 425 B，sha **`3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e`**（`device/out/ramdisk-vk181-working.cpio.gz`，与 vk212 同件） |
| boot 镜像 | `device/out/boot-elden-vk213.img`，86 253 568 B，sha **`9c566a375c91b7e8624b1ffd0ebb92a896361d53afe88a05e4ba0983654769a3`**（O_DIRECT） |
| manifest | `device/out/boot-elden-vk213.manifest`，`verification=NOT_TESTED_ON_DEVICE` |
| guard 串命中（解压 `Image`） | `overlaps the initrd` **2**、`every zone overlaps` **1**、`initrd_phys_range` **1**（vk212 对照 = 0/0/0；`Image.gz` 压缩段内命中 0 属正常） |
| DTB ramoops 状态 | `fdtget … /reserved-memory/ramoops@c2000000 status` = **`disabled`**，`reg` = `<0 0xc2000000 0 0x400000>`（`/soc/ramoops@c2000000` → `FDT_ERR_NOTFOUND`，照报告勘误） |
| cmdline | `… elden_root=LABEL=linux androidboot.slot_suffix=_b crashkernel=640M`（保留 `crashkernel=640M`；与 vk212 逐字相同） |
| 门禁 | `build-kernel.sh` 符号守卫 OK；`--selftest` **4/4 PASS**；`assert-kernel-sane.sh`（KDIR=本树）rc=0 |
| QEMU | 全链 `qemu-full-chain-smoke.sh` **PASS 4/4**（12–13 s，串口 UTS = 新串、`ramoops` 行 0）；guard A/B：**守卫 PASS** / **无守卫 expect-fail PASS** |
| 模块 | 树内 1520 个 `.ko`（= vk212 同数），vermagic `…-gb0e1bc378bff`；已部署到设备 `/lib/modules/<UTS>` 并读回校验 **1520/1520** |
| 身份表 | `vk-kernel-identity.tsv` 新增 `vk213` 行（171→176 行；`--update` 报「新增 5 / 更新 1 / 保留 169」，**无行丢失**） |
| 真机（2026-12-26 晚） | active=b 下 `SER=HA2EXB0E device/scripts/fb-boot.sh device/out/boot-elden-vk213.img` → 12 s 内 SSH 起来：`uname -r`=新 UTS、`boot_id=2259ea21-…`、`Unpacking initramfs`=1、`broken padding`/`no cpio`=0、`overlaps the initrd`/`every zone overlaps`=0（生产 DTB disabled 预期）、ramoops 参数全默认（`mem_size=0`）、`/sys/fs/pstore` 空、`systemctl --failed`=0、`lsmod`=53、`device-regression --quick` 9P/0F/1S（a11y 用 `ATSPI_PROBE=phosh/ux/scripts/atspi-probe.sh`）、`boot_b` sha 仍 `d7265948…` |
| 未做 | 未写 `boot_b`、未刷 `recovery_b`/p71 UEFI；GRUB 菜单臂见 §4.4 |

---

## 1. 构建（可复现步骤）

```bash
T=kernel/cache/trees/active/pstore-guard-v2-20261226
git -C $T checkout -- arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts   # 还原测试 DTB 改动
git -C $T checkout -b vk213-pstore-guard                                  # 在 0c176e8fd5eb 上建本地分支
git -C $T add fs/pstore/ram.c include/linux/initrd.h init/initramfs.c
git -C $T commit -m "pstore/ram: skip zones overlapping the initrd (vk213 guard)"   # → b0e1bc378bff

cp kernel/build/patches/config-pstore-blk-20261214 $T/.config
KDIR=$T JOBS=16 kernel/build/scripts/build-kernel.sh Image.gz dtbs        # OK
KDIR=$T JOBS=16 kernel/build/scripts/build-kernel.sh modules              # 1520 .ko
```

要点与偏差：

- **树内提交避免 `-dirty`**：vk212 的 UTS 由 `git describe` 决定，dirty 树会带 `-dirty` 并使身份表判 `dirty_drift`。本树在 `kernel/cache/`（非主仓）建分支 `vk213-pstore-guard` 提交 3 个文件，工作树 clean。
- **config sha 差异（必须记）**：`config-pstore-blk-20261214`（文件 sha `0bb07a1d…`）里的 `CONFIG_RUSTC_VERSION*` 是构建 vk212 时的宿主机 rustc 1.99.1；本机 rustc = 1.100.1，`syncconfig` 自动改写那 3 行 ⇒ 生效 `.config` sha = **`a20a2a95526c11795dd06dfe617ff03ddcb77dfce38d2eaca4854394cd7d9137`**（与 vk212 构建树 `.config` 逐字节相同）。语义/kconfig 项无变化，manifest 的 `config_sha256` 记的是生效件。
- **DTB 已回到生产态**：还原 DTS 后重编，`sm8750-lenovo-elden.dtb` 与 `device/out/device-baseline-20261226/boot_b-vk212/elden.dtb` **sha 相同**（`0a4452ac…`），即 vk213 的 DTB 不含 `ramoops@b3000000/okay` 测试改动，ramoops 为 `disabled`。
- 模块构建：`modules` 目标产出 1520 个 `.ko`（与 vk212 同数），vermagic 全部为新 UTS。

---

## 2. 离线验收（命令与读数）

```bash
# 串（解压件）
for s in 'overlaps the initrd' 'every zone overlaps' 'initrd_phys_range' 'ramoops_skip_zone'; do
  echo -n "$s: "; grep -ac "$s" $T/arch/arm64/boot/Image; done
# overlaps the initrd: 2 / every zone overlaps: 1 / initrd_phys_range: 1 / ramoops_skip_zone: 0
grep -E ' (initrd_phys_range|ramoops_skip_zone|ramoops_probe)$' $T/System.map
# ffff80008003c008 T initrd_phys_range
# ffff800080867850 t ramoops_skip_zone
# ffff800080867e68 t ramoops_probe

# 镜像内复核（--unpack 后）
fdtget dtb /reserved-memory/ramoops@c2000000 status   # disabled
fdtget dtb /reserved-memory/ramoops@c2000000 reg      # 0 -1040187392 0 4194304（= 0 0xc2000000 0 0x400000）
fdtget dtb /soc/ramoops@c2000000 status               # Error … FDT_ERR_NOTFOUND（路径勘误）
# unpack 出的 kernel/dtb/ramdisk sha 与 manifest 三处逐字节对账一致：
#   0a4452ac…(dtb)  ef756e82…(kernel)  3282ae6c…(ramdisk)

bash kernel/build/scripts/build-kernel.sh --selftest          # == selftest 4/4 PASS ==
KDIR=$T bash kernel/build/scripts/assert-kernel-sane.sh        # rc=0（ABI 27 项一致 / UTS 对齐）
```

`ramoops_skip_zone` 在 `Image` 里 0 命中属正常：它是 file-static 小函数（可能被内联），符号在 `System.map` 可见（`t ramoops_skip_zone`）。三条判据串全部命中。

### 2.1 QEMU 全链（AAVMF → GRUB → EFI-stub → 内核 → 串口）

```bash
bash device/scripts/qemu-full-chain-smoke.sh --keep \
  $T/arch/arm64/boot/Image device/out/initramfs-slim.cpio.gz
# PASS: J1 Linux version / J2 EFI-stub 交接 / J3 initramfs 执行到 /init / J4 ramfb fbcon 有后端
# == FULL-CHAIN PASS (4/4)；用时 12 s
```

串口实证（[全链日志](artifacts/vk213-pstore-guard-20261226/qemu-full-chain-serial.log)）：

```
[ 0.000000] Linux version 7.4.0-rc6-debug-vk189-suspend-rustbinder-gb0e1bc378bff (elden@y700) … #2 SMP PREEMPT Sat Dec 26 18:48:17 CST 2026
```

`ramoops` 相关行 **0**（QEMU virt DTB 无 ramoops 节点）。

### 2.2 QEMU guard A/B（ramoops 盖住 initrd）

脚本 = `device/reports/artifacts/qemu-pstore-ab-20261224/qemu-ramoops-initrd-ab.sh`（同一条因果链，不新写脚本）：

| 臂 | 内核 | 读数 | 结论 |
|---|---|---|---|
| guard | vk213 `Image` | `ignoring console zone = 2`、`Run /init = 2`、`unpack failed = 0`、`panic/oops = 0` | **PASS(guard)** |
| expect-fail | vk212 `device-baseline-20261226/boot_b-vk212/Image.decompressed` | `ignoring = 0`、`Run /init = 0`、`unpack failed = 142`、`panic/oops = 426` | **PASS(expect-fail)** |

守护日志原文（[guard 日志](artifacts/vk213-pstore-guard-20261226/qemu-ramoops-ab-guard.log)）：

```
[    0.219807] ramoops 4ff00000.ramoops: ignoring console zone 0x50000000-0x500fffff: it overlaps the initrd (0x50000000-0x50104a82)
[    0.862611] Run /init as init process
```

### 2.3 打包与身份

```bash
python3 device/scripts/mkbootimg.py --header_version 2 --os_version 15.0.0 --os_patch_level 2025-08 \
  --kernel $T/arch/arm64/boot/Image.gz --ramdisk device/out/ramdisk-vk181-working.cpio.gz \
  --dtb $T/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb \
  --cmdline "console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 \
             clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux \
             androidboot.slot_suffix=_b crashkernel=640M" \
  --base 0x00000000 --kernel_offset 0x00008000 --ramdisk_offset 0x01000000 --second_offset 0x00f00000 \
  --tags_offset 0x00000100 --dtb_offset 0x01f00000 --pagesize 4096 \
  -o device/out/boot-elden-vk213.img                                   # wrote … (86253568 bytes)

KDIR=$T RAMDISK_FILE=…/ramdisk-vk181-working.cpio.gz CMDLINE="…" MKBOOTIMG_ARGS="…" \
  VERIFICATION=NOT_TESTED_ON_DEVICE bash kernel/build/scripts/build-manifest.sh vk213
python3 device/scripts/odirect-sha.py --tsv --require-odirect <镜像/内核/DTB/ramdisk/模块 tar>
python3 kernel/build/scripts/vk-identity.py --update
python3 kernel/build/scripts/vk-identity.py --check          # rc=1（见 §2.4，既有欠账）
```

O_DIRECT 读数（[清单](artifacts/vk213-pstore-guard-20261226/odirect-sha.tsv)）：

```
device/out/boot-elden-vk213.img                                                       86253568  9c566a375c91b7e8624b1ffd0ebb92a896361d53afe88a05e4ba0983654769a3
kernel/cache/trees/active/pstore-guard-v2-20261226/arch/arm64/boot/Image.gz           21494902  ef756e8279fe55db535a8e436c7ae1f905d17821e851eebeeb4cc228cb21587a
kernel/cache/trees/active/pstore-guard-v2-20261226/arch/arm64/boot/Image              65298944  da666d35cd6643cdd9da52c15474d89d721d5dc26fd2ccf1d51edd87df6903b5
kernel/cache/trees/active/pstore-guard-v2-20261226/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb  153467  0a4452acfc4e7546f6c1d82d52054a6a68ecee5f742c342af698a46ba2fff53d
device/out/ramdisk-vk181-working.cpio.gz                                              64595425  3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e
device/out/vk213-bundle/modules-7.4.0-rc6-…-gb0e1bc378bff.tar.gz                      20206056  c95500f3f1b7498d2a6003b0425f71bd507950432fa31f3ffd54d389c700fc6f
```

manifest 关键字段：`kernel_payload_sha256=da666d35…`（= 解压内核）、`kernel_release_matches_image=yes`、`kernel_identity_source=packed`、`kernel_git_state=clean`、`verification=NOT_TESTED_ON_DEVICE`。

### 2.4 身份表 / 注册表

- `kernel/build/versions/vk-registry.tsv`：新增末行
  `vk213  T-pstore-guard-vk213  2026-12-26  …`（由 `device/scripts/vk-alloc.sh alloc` 写入，flock）。
- `kernel/build/versions/vk-kernel-identity.tsv`：`--update` 报「新增 5 / 更新 1 / 保留（扫描面外）169」，行数 171 → **176**。新增行：
  `vk213  boot-elden-vk213.img  vk213  7.4.0-rc6-debug-vk189-suspend-rustbinder-gb0e1bc378bff  da666d35cd66  b0e1bc378bff  missing  <空>  b0e1bc378bff  clean  src_missing`
  （同批补入此前未入表的 `battmgr-base-20261224` / `battmgr-v4-20261224` / `pstore-guard-20261224` / `pstore-guard-v2-20261226`，并把 `(unversioned) boot-elden.img` 行刷新到当前扫描态 —— 这是 `--update` 的既定行为）。
- **无行丢失**（集合比对：仅 `(unversioned) boot-elden.img` 那一行被同键刷新，无其他缺失）。
- `--check` rc=1，原因**全是既有欠账**：`表独有 22 行 / 扫描独有 0 行`（22 行 = `736-*`、`lts72-*`、`t82-*`、`vk197..vk200` 等已归档/已删镜像，早于本次构建；对照：更新前同一命令为 `表独有 22 行 / 扫描独有 5 行`）。**扫描独有 0** ⇒ 所有现存镜像（含 vk213）都已在表里。
- **未写 `kernel-src-archive.tsv`**（有意）：该表文件头写明「新镜像不能借这张表蒙过」，登记 vk213 等于自给豁免。因此 `vk-identity.py --gate` 仍有 `FAIL … vk213(b0e1bc378bff)`（源树缺失且未登记）+ 同类的 4 条既有 FAIL（`battmgr-*` / `pstore-guard-*`，均 `uts_dup*`）。**可核性说明**：`b0e1bc378bff` 存在于本机 `kernel/cache/build/replay-20261129/pristine-7.3.6` 仓（`git cat-file -t` = commit），而 `vk-identity.py` 只认 `kernel/geekidos-linux/`（该 slim bundle 树既缺 `0c176e8fd` 也缺 `b0e1bc378`）⇒ 属「暂不可核」而非「核对失败」；如何降级登记由台账维护方决定，本轮不改规则。

---

## 3. 明确未做 / 未改（子代理阶段；真机执行见 §4.3）

- 子代理阶段（离线构建）：未连接设备、未写分区；**2026-12-26 晚已另起真机验证**（§4.3）：切 active=b、部署模块、`fastboot boot` 零写盘。
- **未写 `boot_b`**、未签名、未替换生产件（`device/out/boot-elden-vk212*`、`device/out/kernel-r102/*`、`device/out/denial-step2-20261219/boot_b-rollback-vk212.img` 一字未动）；真机读回 `boot_b` sha 仍 `d7265948…`。
- 模块原为 staging（1520 枚 tar 在 `device/out/vk213-bundle/`）；**真机阶段已部署**并读回 1520/1520。
- **未写** `uefi/`、`device/reports/`、仓根文件。
- 主仓只新增了 5 个新文件（镜像在 `device/out/` 被 .gitignore 忽略）：`device/out/boot-elden-vk213.img`(+`.manifest`)、`device/out/vk213-bundle/…tar.gz`、本报告 + [附件](artifacts/vk213-pstore-guard-20261226/)；以及 `kernel/build/versions/{vk-registry.tsv,vk-kernel-identity.tsv}` 两行的脚本写入。**未 commit**。

---

## 4. 上机验证判据（下一步，需另起授权；先做零写盘）

### 4.0 前置（只读/主机侧）

1. **槽闸复核**：`device/scripts/device-ctl who`（或 `fastboot getvar current-slot`）确认 **active = `_b`**。
   依据：2026-12-25T03:39Z 的最后一次设备读数 `qbootctl` = `Active slot: _b`、`UNAME=…-g0c176e8fd5eb`（= vk212 生产核）——证据 `device/reports/artifacts/pstore-guard-v2-20261226/post-production.remote.txt`，**非本次实测**。若 active=`a`（stock Android，`dtbo_a` 非假件），**禁止** `fastboot boot`（AGENTS 硬规则；先 `device/scripts/slot-switch.sh b`）。
2. **新 UTS 模块树必须先部署**（AGENTS 硬规则：RAM 起新核前先部署整套 `/lib/modules/<UTS>`；本版 UTS 已变，不部署则所有 `=m` 驱动 defer ⇒ 假绿/假红）：
   `kernel/build/scripts/deploy-modules.sh --from kernel/cache/trees/active/pstore-guard-v2-20261226 --lock`（或 `--bundle device/out/vk213-bundle/modules-7.4.0-rc6-…-gb0e1bc378bff.tar.gz --uts <UTS>`），读回校验 1520/1520。
3. 确认 `boot_b` 仍为生命线 `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`（`device/out/denial-step2-20261219/boot_b-rollback-vk212.img` 同 sha）。

### 4.1 首选：`fastboot boot` 零写盘（不动 `boot_b`）

```bash
device/scripts/fb-boot.sh device/out/boot-elden-vk213.img     # 走槽闸入口，勿裸 fastboot
```

判据（全绿才算过）：

| # | 判据 | 期望 |
|---|---|---|
| 1 | `uname -r` | `7.4.0-rc6-debug-vk189-suspend-rustbinder-gb0e1bc378bff` |
| 2 | `boot_id` | 与上一轮（vk212 `ab11fe54-…`）不同 |
| 3 | dmesg | 无 `Initramfs unpacking failed` / `broken padding` / `no cpio magic`；有 `Unpacking initramfs...` + `Run /init` |
| 4 | ramoops | **不期望**任何 `ignoring … overlaps the initrd` / `every zone overlaps` / `ramoops … registered`（本件 DTB 把 ramoops 置 `disabled`，guard 只作防御；出现 `ignoring` 反而说明 DTB 不对） |
| 5 | 功能 | `systemctl --failed` = 0；`device-regression --quick` **8P/0F/2S**；phoc/phosh=1、`renderD128` 在、音频卡在、`/dev/fastrpc-adsp` 在（vk212 同款判据） |
| 6 | 生命线 | `boot_b` sha 仍 `d7265948…`（`fastboot getvar`/备份件对账） |

失败处置：不掉 boot_b，重上电即回 vk212；保留 `dmesg`/`journal` 证据到新工单。

### 4.2 可选：GRUB 独立菜单项（写 `/boot` 才做，需单独批准）

写 `linux17` 根的 `/boot`：`Image-vk213-guard`（**必须用解压后的 `MZ`+`ARMd` 件**，即 `Image.decompressed` 形态；gz 段在 GRUB 路径 QEMU 判 FAIL 0/4）、`initrd.img`（`ramdisk-vk181-working.cpio.gz`）、`elden.dtb`（`0a4452ac…`），并在 `grub.cfg` **新增独立 menuentry**（不改默认项、保留 vk212/reboot 项）。判据：`/proc/cmdline` 含该菜单项唯一令牌、`uname -r` = 新 UTS、`boot_id` 变化、root `LABEL=linux`、dmesg 无 `broken padding`、无 ramoops 注册行。若做阳性对照（换启用 ramoops 的测试 DTB），应能看到 `ignoring … overlaps the initrd` + `every zone overlaps` 且仍进 `/init`/SSH。

### 4.3 真机执行结果（2026-12-26 晚；证据 [vk213 真机读数](../../../general/reports/artifacts/vk213-ondevice-20261226/device-evidence.txt)）

实际步骤：`SER=HA2EXB0E device/scripts/slot-switch.sh b --reboot`（Android `_a` → fastboot `--set-active=b` → 读回 `current-slot: b` → Linux vk212 起来，SSH ~29 s）
→ `DEPLOY_ANY_UTS=1 kernel/build/scripts/deploy-modules.sh --from kernel/cache/trees/active/pstore-guard-v2-20261226 --lock`（设备 1520/1520，`modules.dep` 1520 行）
→ `device-ctl --yes boot-bootloader`（软路径本次 180 s 内报未进 fastboot，但随后 `device-ctl who` 显示 fastboot 在线 `HA2EXB0E current-slot=b`）
→ `SER=HA2EXB0E device/scripts/fb-boot.sh device/out/boot-elden-vk213.img`（槽闸 `--check` OK active=b；`Booting OKAY`）
→ SSH **~12 s** 起来。

关键读数（`device-evidence.txt`）：`UTS=7.4.0-rc6-debug-vk189-suspend-rustbinder-gb0e1bc378bff`；`BOOTID=2259ea21-1862-4f1f-aef2-7a75dd720dc3`；`broken padding=0`、`no cpio=0`、`Unpacking initramfs=1`、`overlaps the initrd=0`、`every zone overlaps=0`；`/sys/fs/pstore` 0 项；ramoops 参数全默认（`mem_size=0`、`mem_address=0`，无 dmesg ramoops 行）；`systemctl --failed`=0；`lsmod`=53；`boot_b sha=d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`；`renderD128`、`/dev/fastrpc-adsp`、音频卡 `LenovoY700Gen4` 均在。

`device-regression --quick`：首次 8P/1F/1S，唯一 FAIL 是**仓库重构后的脚本路径欠账**（`device-regression.sh` 默认找 `phosh/scripts/atspi-probe.sh`，实际已移到 `phosh/ux/scripts/atspi-probe.sh`），与内核无关；加 `ATSPI_PROBE=$PWD/phosh/ux/scripts/atspi-probe.sh` 后 **9P/0F/1S**（`ui-row` 仅 `--ui` 才跑）。

当前设备运行态 = 本 `fastboot boot` 的 vk213（RAM）；`boot_b` 未写，**下次普通重启自动回 vk212 生产核**。待用户决定是否把 vk213 落成生产 `boot_b`。

### 4.4 真机 GRUB 菜单臂（2026-12-26 晚，已完成）

在确认 p71 UEFI（R76+R77+R78）能经现盘 LUN4 ESP(FAT32 4K) 加载 GRUB 后，做 GRUB 独立菜单项验证：

1. 写（备份在 `uefi/reports/artifacts/uefi-grub-vk213-20261226/grub.cfg.orig`，sha `9a03b0ea…`）：`/boot/Image-vk213-guard` = 解压 `Image`（sha `da666d35…`）；`/boot/grub/grub.cfg` 新增独立 menuentry（`elden_bootmenu=grub-vk213-guard elden_grub_token=20261226`，引用已有 `/boot/initrd.img` `3282ae6c…` 与 `/boot/elden.dtb` `0a4452ac…`）。测试时临时 `set default=1`，测完已恢复 `default=0`（最终 `/boot/grub/grub.cfg` sha `06c23a40…`，vk212 仍为默认第 0 项）。
2. `SER=HA2EXB0E fb-boot.sh device/out/r21-sbstop-p71/uefi-preamble71-r1.img` → SSH **121 s** 起来：
   - `uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-gb0e1bc378bff`
   - `boot_id` = `71760fef-cc82-41d9-8c4a-9d30ed6c412e`
   - `/proc/cmdline` 含 `BOOT_IMAGE=/boot/Image-vk213-guard … elden_bootmenu=grub-vk213-guard elden_grub_token=20261226`
   - `Unpacking initramfs`=1、`broken padding`=0、`no cpio`=0、`overlaps the initrd`=0、`every zone overlaps`=0（生产 DTB disabled 预期）；`/sys/fs/pstore` 空；`systemctl --failed`=0；`/lib/modules` 1520 `.ko`；`boot_b` sha 仍 `d7265948…`
   - 证据：`uefi/reports/artifacts/uefi-grub-vk213-20261226/`（含 `device-regression-grub-vk213` 日志）。
3. 测完已 `reboot` 回生产 vk212（ABL 直启 b 槽，cmdline 无 GRUB 令牌，`boot_id=5db8fb71-…`，`boot_b` sha `d7265948…`）；设备现态 = Linux vk212 `_b`。

### 4.3 只有在 4.1（与 4.2）全绿 + 用户批准后，才考虑写生产 `boot_b`

仍须先核 `vbmeta_b` 的 AVB chain / 自签路径，写入后 O_DIRECT 读回 sha 一致；否则 `boot_b` 保持不动。

---

## 5. 回滚判据

| 场景 | 回滚动作 | 判据 |
|---|---|---|
| `fastboot boot` 失败/不回 SSH | **无需回滚**（零写盘）；重上电回 vk212 | `uname -r` 回到 `…g0c176e8fd5eb`；`boot_b` sha 仍 `d7265948…` |
| 模块已部署但新核未起 | 旧 UTS 目录仍在（`/lib/modules/7.4.0-rc6-…-g0c176e8fd5eb`），必要时删新目录；备份 tar 在设备 `/var/tmp/modules-backup-<UTS>-<ts>.tar.gz` | vk212 启动后 `vermagic` 拒载 0 |
| 写了 `/boot`（GRUB 菜单项） | 删除新增 `Image-vk213-guard` 与菜单项（保留 vk212 项）；或用旧 `grub.cfg` 备份还原 | GRUB 菜单回到单/默认 vk212 项 |
| 写了 `boot_b` 且出问题 | `fastboot flash boot_b device/out/denial-step2-20261219/boot_b-rollback-vk212.img`（sha **`d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`**），读回 sha 一致 | 冷启回 vk212 UTS、`systemctl --failed`=0 |

---

## 6. 残留风险（如实）

3. **身份表 22 行既有欠账**使 `vk-identity.py --check` rc=1（与本次构建无关，更新前即为 22）；`--gate` 对 vk213 仍报 `src_missing`（按规则未登记进 `kernel-src-archive.tsv`）。
4. **config sha 与 vk212 manifest 不同**（`a20a2a95…` vs 补丁件 `0bb07a1d…`），差异只在 `CONFIG_RUSTC_VERSION*` 三行（宿主机 rustc 1.99.1→1.100.1；语义相同、与 vk212 实际构建 `.config` 逐字节一致）。
5. **guard 不解决 Mu UEFI `AllocatePages` / LoadFile2 / 内存图类问题**（见取证报告 §3.3）；本件生产 DTB 的 ramoops 为 `disabled`，所以守卫在正常路径**不会被触发**，它只是「将来重新启用 ramoops 或换测试 DTB」时的保险。
6. QEMU A/B 的 `expect-fail` 臂用的是 vk212 件（`Image.decompressed`），不是 vk213 去掉 guard 的重编件 —— 属同基线对照（同为 `0c176e8fd5eb` 血统），未另编「vk213 无守卫」对照件。

---

## 7. 证据清单

| 文件 | 内容 |
|---|---|
| [附件目录](artifacts/vk213-pstore-guard-20261226/) | 本报告的构建与 QEMU 证据 |
| [odirect-sha.tsv](artifacts/vk213-pstore-guard-20261226/odirect-sha.tsv) | 6 件 O_DIRECT sha（镜像/内核/DTB/ramdisk/模块 tar） |
| [qemu-full-chain-serial.log](artifacts/vk213-pstore-guard-20261226/qemu-full-chain-serial.log) | QEMU 全链串口日志（UTS = 新串，ramoops 行 0） |
| [qemu-ramoops-ab-guard.log](artifacts/vk213-pstore-guard-20261226/qemu-ramoops-ab-guard.log) | guard 臂串口（`ignoring console zone` ×2 + `Run /init`） |
| [qemu-ramoops-ab-expect-fail.log.gz](artifacts/vk213-pstore-guard-20261226/qemu-ramoops-ab-expect-fail.log.gz) | 无守卫对照臂串口（142 次 unpack failed） |
| [vk-identity-check.txt](artifacts/vk213-pstore-guard-20261226/vk-identity-check.txt) | `--check` 输出（表独有 22 / 扫描独有 0） |
| `device/out/boot-elden-vk213.img` `.manifest` | 镜像与 manifest（`verification=NOT_TESTED_ON_DEVICE`） |
| `device/out/vk213-bundle/modules-7.4.0-…-gb0e1bc378bff.tar.gz` | 1520 枚 `.ko`（§4.3 已部署） |
