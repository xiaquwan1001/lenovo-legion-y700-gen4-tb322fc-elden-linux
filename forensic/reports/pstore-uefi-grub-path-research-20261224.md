# pstore 原 Mu UEFI/GRUB 固件分配路径：为何未复现与复现条件（只读调研，2026-12-24）

- 范围：只读文件与设备只读查询；未刷盘、未改 GPT/分区/固件、未装包、未 git 写设备。
- 结论文档：`kernel/general/drafts/pstore-ram-initrd-overlap-rebase-20261224/README.md` §5/§6、v1 `kernel/general/drafts/pstore-ram-initrd-overlap-20261116/README.md`、`device/pitfalls/sessions/300-Mu把initrd分配到ramoops保留区.md`、`device/docs/RUNBOOK-BRINGUP/GPT-MINIMAL-DESIGN.md` §3.3。
- 说明：子代理 researcher 多次因上游 429/502 中断，本文由父会话按同一工单直接完成，证据均带锚点。

> **2026-12-31 更新：已真机复现** —— p69–p71 修复后 ESP 在 LUN4 `vendor_boot_b`、GRUB 菜单可进，
> 用 `fastboot boot` p71（active=`_b`，无需写 GPT/`eldenesp`）恢复 Mu UEFI→GRUB→Image+initrd 链路：
> initrd `0xc1c10000-0xc59aa5e0` 覆盖 `ramoops@c2000000`（`0xc2000000-0xc23fffff`），守卫核 dmesg
> 三段 `ignoring … overlaps the initrd`；证据见 `uefi/reports/pstore-mu-uefi-initrd-overlap-repro-20261231.md`。
> 下文为 2026-12-24 只读调研原文，保留作历史背景。

## 0. 结论（先看）

1. **当前设备无法直接复现原路径，原因已查实**：原 v1 走的是 `eldenesp`(FAT32 ESP) → GRUB(UEFI/EFI stub 嵌入菜单) → `Loader.efi`/`/boot/Image` + 64 MB initrd 的 UEFI 链；而当前设备是 **stock/minimal GPT（无 `eldenesp` 分区）+ ABL 直接 `boot_b` 启动**，`/sys/firmware/efi` 不存在、`/boot` 为空、`/boot/grub` 无内容。见 §1 证据。
2. **原「Mu UEFI 把 initrd 分配进 `ramoops@c2000000`」是固件 `AllocatePages` 行为**（pitfall #665：DTB 的 `ramoops@c2000000` 8 MB `no-map` 对 Mu UEFI 不可见，其 LoadFile2 64 MB initrd buffer 覆盖到 `0xc1ab0000-0xc584a5e0`）；该行为只能由 Mu UEFI 实际交接 initrd 触发，**QEMU/EFI stub 模拟不能复现固件分配策略**。
3. **本轮已完成的可替代验证只覆盖内核守卫**：`fastboot boot` + 测试 DTB（把 `ramoops@b3000000` 放到与实测 initrd `0xb4264000-0xb7ffe5e0` 重叠）→ 真机三段 zone `ignoring … overlaps the initrd`、`every zone overlaps the initrd; ramoops disabled for this boot`、启动到 `/init` 并起 SSH（`device/reports/artifacts/pstore-battmgr-rebase-20261224/arm-pstore-guard.remote.txt:111-114`、`pstore-boot-journal-search.txt:23-26`）；QEMU A/B guard PASS / expect-fail PASS。均未覆盖「Mu UEFI 分配器把 initrd 放进 ramoops 区」的固件路径。
4. **若要真复现**：需恢复 ESP+UEFI 链路（给 GPT 加回 `eldenesp` 512 MiB + 恢复 ESP 四件/字体/grubenv + 通过 `boot_a`/arming GRUB 走 `set_active a` → Mu UEFI → GRUB）；这涉及写 GPT/分区与启动槽，**属写盘高风险/人工门，本次未做**。见 §3 条件与步骤。
5. **未证实项**：恢复 ESP+UEFI 链路后，Mu UEFI 是否仍把 initrd 分配到 `ramoops@c2000000` 旧区；当前固件/当前 DTB（`ramoops@b3000000` vs 原 `c2000000`）下分配落点是否仍重叠；原 `out/grub-*`、`Loader.efi`、`boot-elden-vk192.img` 资产与新内核/新 GPT 是否仍兼容。

## 1. 证据：原路径 vs 当前设备

### 1.1 原 v1 真机路径（2026-11-16 PASS）

- `kernel/general/drafts/pstore-ram-initrd-overlap-20261116/README.md:46`：`set_active a` → Mu UEFI → 自打嵌入菜单 GRUB(`cc6391b3…`) → `elden.dtb`（含 ramoops）→ `/boot/Image`（本轮核）+ 64 MB initrd；initrd `0xc1ab0000-0xc584a5e0` 整段盖住 ramoops 8 MB；三段 zone `ignoring … overlaps the initrd`、`ramoops disabled for this boot`、`Unpacking initramfs…` → `Run /init` → 60 s 起 SSH ⇒ PASS。
- `device/pitfalls/sessions/300-Mu把initrd分配到ramoops保留区.md`：
  - 根因：DTB `ramoops@c2000000`（8 MB，`no-map`）是 Linux 侧保留区，Mu UEFI 读不到 ⇒ `AllocatePages` 把 64 MB initrd buffer 铺在该区上面（6 发 base `0xc23e0000`、`0xc18b0000`）。
  - 判据：同内核/同 initrd/同菜单只删 DTB ramoops 节点 → 32 s 起 SSH、`ELDEN[unpack-in]/[unpack-out] sum=0x5c53688e`；换回带 ramoops → 立刻 broken padding。
  - 地址平移：Mu 无 `EFI_RNG_PROTOCOL` ⇒ KASLR 退化，initrd 落点由 Image 尺寸决定。
- 当前 DTB 的 ramoops 节点（当前生产 `_b`）：`device/reports/artifacts/pstore-battmgr-rebase-20261224/01-device-bootinfo.txt`：`/proc/device-tree/reserved-memory/ramoops@c2000000/status = disabled`，`reg = 0xc2000000+0x400000`；当前内核据实测 `linux,initrd-start/end = 0xb4264000-0xb7ffe5e1`（`01-device-bootinfo.txt` chosen 段），说明当前 `fastboot boot` 的 initrd 落点与旧 UEFI LoadFile2 分配的 `0xc1ab0000-0xc584a5e0` 不同（当前 0xb4…，旧 0xc1…）。

### 1.2 当前设备状态（2026-12-24 只读复查）

- `device/reports/artifacts/pstore-battmgr-rebase-20261224/00-device-recon.txt`：
  - `QBOOTCTL: Active slot: _b`；`SLOTS` 列表只有 `boot_a/boot_b/dtbo_a/dtbo_b/init_boot_a/init_boot_b/linux17/vbmeta_a/vbmeta_b/vbmeta_system_a/b` 等，**无 `eldenesp`**；
  - `BOOT DIR` 只有 `.`/`..`（`/boot` 空）；`FIRMWARE EFI: ls: 无法访问 '/sys/firmware/efi': 没有那个文件或目录`；
  - cmdline 为 ABL Android 风格（`androidboot.slot_suffix=_b`、`androidboot.bootdevice=1d84000.ufshc`），无 GRUB/EFI 线索。
- 父会话只读复查 `device-ctl ssh`（2026-12-24，经 device-lock）：同样 `/sys/firmware/efi` 不存在、`/boot` 空、`qbootctl -a` = `_b`、`cat /proc/cmdline` = 上述 ABL cmdline，无 ESP/GRUB 痕迹。
- `device/docs/RUNBOOK-BRINGUP/GPT-MINIMAL-DESIGN.md`：
  - 表格 `linux17 / eldenesp / elden-su` 被单个 `linux` 取代（`:70`），**ESP 链路同时退役**（`:214-215`），最小系统直接 `ABL → boot_b`；
  - `:216`：需要多臂菜单时 `--keep-esp-gib 0.5` 加回分区，再按 `DEVICE/README.md` §1.1 的现役件清单还原；
  - `:239`：历史 `elden-super/elden-data/eldenesp` 已删，禁止再造 `linux17/18`、`elden-*`。
- v1 复现所需的 ESP/GRUB 件在主机仍有备料（只读核对）：`device/out/grub-arm64-arming-20261116/`、`device/out/grub-20261114/`、`device/out/boot-elden-vk192.img`、`device/out/uefi-*`、`device/backup/HA2EXB0E-16+512/` 等存在；但当前活动件 sha/版本未逐件核对（需按 `device/docs/DEVICE/README.md` §1.1 唯一台账复核）。

## 2. 能否在当前设备/离线条件复现

| 方式 | 能否复现「Mu UEFI 固件分配器覆盖 ramoops」 | 覆盖什么 | 判据/限制 |
|---|---|---|---|
| 当前 `fastboot boot` + 测试 DTB | **否**（已做） | 内核 `ramoops_probe()` 守卫对真 64 MB initrd 重叠的拦截（2026-12-24 PASS） | `arm-pstore-guard.remote.txt:111-114`；不经过 Mu UEFI LoadFile2 分配器 |
| QEMU `-M virt` + `qemu-ramoops-initrd-ab.sh` / `qemu-full-chain-smoke.sh` | **否**（已做） | EFI stub 交接 + 内核守卫（guard PASS / expect-fail PASS） | QEMU 的 initrd 放置由命令行/loader 指定，无 Mu UEFI `AllocatePages` 策略；不能证明固件路径 |
| 恢复 ESP+UEFI（`eldenesp` + GRUB + `set_active a`） | **是（唯一能真复现固件分配器的路径）** | 原 v1 全链路（Mu UEFI → GRUB → Image/initrd） | 需要写 GPT/分区/ESP + 启动槽切换 + 备齐现役件；本次未做（写盘风险/人工门） |
| 其它（改 DTB 把 ramoops 写进当前 initrd 物理区间） | **否**（已做等价） | 仅内核守卫 | 与 `fastboot boot` 测试 DTB 同效 |

## 3. 若要真复现：最小条件与步骤（只列方案，未执行）

前置（缺一不可）：
1. **写盘备份与许可**：先 dump 当前 6 LUN GPT 双表与将覆盖分区 + 记录回滚路径（AGENTS 硬规则）；确认用户批准写 GPT/分区。
2. **恢复 `eldenesp` 512 MiB FAT32 分区**：按 `GPT-MINIMAL-DESIGN.md:216` 用 `--keep-esp-gib 0.5` 重新生成/写回 GPT（参考 `Android/scripts/gpt-minimal-build.py`、`device/backup/HA2EXB0E-16+512/` 旧 GPT dump；注意 `:239` 当前约束与是否与现有 `linux` 分区布局冲突，需先只读审计）。
3. **恢复 ESP 现役件**（按 `device/docs/DEVICE/README.md` §1.1 台账逐件 sha 核对）：`EFI/BOOT/BOOTAA64.EFI`（GRUB v10 嵌入菜单，sha `15a8ddf8…`，或 arming 件）、`EFI/elden/Loader.efi`（r73）、`boot/boot.img`、`menu.cfg`、`grubenv`、字体、`.bak`；参考 `device/out/grub-arm64-arming-20261116/` 与 `out/grub-20261114/`。
4. **a 槽/arming**：`boot_a` 留原厂或空载件，准备 arming GRUB 件；按 `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:190-192` 的 (ii) ESP/UEFI 路线；`fastboot -s HA2EXB0E --set-active=a`（或 `slot-switch.sh`）+ 需通过 `fastboot boot` 同源测试核（含 0001/0002 rebase 补丁，DTB `ramoops@c2000000` enabled 原样）。
5. **验证判据（原 v1 同口径）**：真机 dmesg 出现 `ramoops@c2000000` 三段 `ignoring … overlaps the initrd` + `ramoops disabled for this boot`，`Unpacking initramfs…` → `Run /init` → SSH 可达；记录 initrd 物理区间与 ramoops 区间交集；同时跑阴性对照（去掉内核守卫/expect-fail 或旧核）确认会 `broken padding`。
6. **回滚**：完成后恢复当前 `_b` 生产启动链（或保持新链前明确告知）。

## 4. 未证实 / 风险（如实列出）

- **未证实**：当前设备恢复 ESP 后 Mu UEFI 是否仍按旧 `ramoops@c2000000` 区域分配 64 MB initrd；当前 Image 尺寸/DTB（`ramoops@c2000000` disabled 状态）下 `AllocatePages` 落点是否仍与 ramoops 重叠；现有 ESP/GRUB/Loader 资产与当前内核/分区布局是否完全兼容。
- **风险**：GPT 手术/分区写为高风险写盘（曾有 11-17 事故，见 `LINUX-STATE-REPRO.md` §2/§6）；`GPT-MINIMAL-DESIGN.md:215` 已删 ESP，恢复属于逆向操作，必须先全量备份 GPT/分区并留回滚。
- **结论**：**当前状态下原 Mu UEFI/GRUB 固件分配路径不可复现（缺 ESP+UEFI 链路 + 需写盘恢复）；已用真机 `fastboot boot`+测试 DTB 与 QEMU A/B 覆盖内核守卫，但不覆盖固件分配器；真复现需按 §3 恢复 ESP+UEFI 并另行批准写盘。**
