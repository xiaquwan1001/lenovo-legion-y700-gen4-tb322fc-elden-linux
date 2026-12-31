# pstore/ram: 跳过与 initrd 重叠的 zone —— v1 在 2026-12-24 master 上的 rebase 备料

**STATUS: ping-08（末封 ping）已于 2026-12-25 发送**（MID `<179817548819.2753143.2141894663996874486@mail.ustc.edu.cn>`，Result 250，lore 200；v1/v2 补丁本体未重投；2026-12-24 QEMU full-chain smoke 与 ramoops/initrd A/B 已重跑通过；同日真机 `fastboot boot` + 重叠 DTB 重测守卫生效，原 Mu UEFI/GRUB 路径因当前设备无 ESP 未复现，见 §6；同日完成 §5 修订：cover/0002 段落压缩 + R1 块注释精简，msg-style-check GREEN）**。
原目录 `kernel/general/drafts/pstore-ram-initrd-overlap-20261116/` 原样保留。

## 1. 基线

- 真源 = torvalds/linux `master` = **`8e6c3adc3a617e5bc13163945af4cbece30ee0f3`**
  （2026-12-23 16:26:05 -0800，`Merge tag 'asm-generic-7.5' ...`），
  只读浅克隆于 `/tmp/linux-master`；`git apply --check` / `git am --3way` / W=1 均在该树做。
- 2026-12-24 只读现查：`initrd_phys_range` 在 torvalds master 与 linux-next master 都为 0；
  `fs/pstore/ram.c` 的 `initrd` 命中两边都为 0；主线没有同类修复。
  （`init/initramfs.c` 19297 B，`fs/pstore/ram.c` 26504 B，HTTP 200；见 `logs/12-facts-upstream.txt`。）

## 2. 本目录件

| 文件 | 说明 | sha256 |
|---|---|---|
| `0000-cover-letter.patch` | cover（3 段 / 30 行），`base-commit` 更新到 `8e6c3adc3a61`，AI 披露 / SoB | `7e57ff703a676eba020dfe813772d2df89bf49b0b1f4ca976684647742065f78` |
| `0001-init-initrd-add-initrd_phys_range.patch` | 1/2（helper 注释 1 行） | `d2cbec5c58a095bf86cf86b7fb3391e87a5d1d8cb3325b38b0c1d6c5b5cf1da3` |
| `0002-pstore-ram-skip-zones-overlapping-the-initrd.patch` | 2/2（message 3 段，注释 1 行） | `4445a3275dbd308030392aa660bef01e612835880e5114dea41f03aa9615b1a7` |

diffstat（两枚合计）：`3 files changed, 93 insertions(+), 24 deletions(-)`。

## 3. 相对 v1 改了什么

- **rebase 本身（代码逻辑零变化）**：`0001` 只改 `include/linux/initrd.h` hunk 的上下文与行号
  —— 上游在 `#ifdef CONFIG_BLK_DEV_INITRD` 内新增了 `extern unsigned long initrd_mem_end;`
  （`initrd.h:21`），v1 的 3 行上下文不再连续 ⇒ v1 0001 `git apply --check` rc=1；新 hunk 以
  `extern unsigned long initrd_mem_end;` 起头，把 `initrd_phys_range()` 声明放在
  `wait_for_initramfs()` 之后（同一 `#ifdef` 分支），新增代码行一字未改；`init/initramfs.c`
  hunk 行号 768→778。`0002` 逻辑未改。
- **2026-12-24 文本压缩（本轮 §5 修订，逻辑/行为不变）**：
  - `0000` cover 正文 9 段/39 行 → **3 段/30 行**（问题+日志+修法 / 检查窗口+QEMU 与真机实测 /
    stable 询问+披露句）；`base-commit: 8e6c3adc3a61` 与 SoB 保留。
  - `0002` commit message 4 段 → **3 段**（第 3 段检查窗口并入第 2 段）。
  - R1 两块 17 行长注释各压成 1 行：`0001` `init/initramfs.c` kernel-doc → `/* Report the initrd
    physical range; false once it is freed. */`（原 kernel-doc 内容已在 commit message 中）；
    `0002` `fs/pstore/ram.c` ramoops_skip_zone 注释 → `/* Skip a zone whose physical range overlaps
    the still-live initrd. */`。
  - `0001`/`0002` 的 `*** AI-assistance disclosure ***` 段与 SoB 保留；diff 行数
    `0001` 28→12、`0002` 90→74，合计 125→93 insertions。

## 4. 门读数（2026-12-24，原始输出在 `logs/`）

| 门 | 命令 | 读数 |
|---|---|---|
| checkpatch（裸跑） | 空目录 `perl /tmp/linux-master/scripts/checkpatch.pl --strict --no-tree 0001 0002` | **0 errors**；`0001` 1 CHECK（头文件 `extern`，40 行）；`0002` 1 WARNING（`LINUX_VERSION_CODE` 既有行）+ 1 CHECK（新增 pmsg 分支缩进后的对齐，`fs/pstore/ram.c:835`，133 行）；rc=1 → `logs/00-checkpatch-raw.log` |
| checkpatch（ignore） | 同上 `--ignore=UNKNOWN_COMMIT_ID` | 计数相同（两次都没有 UNKNOWN_COMMIT_ID 报告）；rc=1 → `logs/01-checkpatch-ignore-unknown.log` |
| msg-style-check | `python3 kernel/upstream/scripts/msg-style-check.py <本目录>` | **VERDICT: GREEN**，rc=0（`0000` 3 段/30 行、`0001` 2 段/9 行、`0002` 3 段/17 行，均无 R1 WARN）；修订前为 RED（9/4 段 + 两块 17 行注释）→ `logs/02-msg-style-check.log` |
| SoB | 两枚各 `grep -c '^Signed-off-by: Qianhui Xu ...$'` | 2/2 = 1（共 2 处） |
| ASCII | `LC_ALL=C grep -c '[^[:print:][:space:]]'` | 2/2 = 0 行非 ASCII |
| git mailinfo | 两枚逐枚 `git mailinfo` | 2/2 rc=0（Author/Email/Subject/Date 均可解析）→ `logs/03-mailinfo-sob-ascii.log` |
| apply-check | 干净 master worktree（`8e6c3adc3a61`）逐枚 `git apply --check` | **2/2 rc=0**（v1 0001 同树 rc=1，0002 rc=0）→ `logs/10-apply-check-am.log` |
| git am --3way | 同 master 干净 worktree 两枚顺序 `git am --3way` | **rc=0**，两 commit 落地，diffstat = `3 files changed, 93 insertions(+), 24 deletions(-)` → `logs/10-apply-check-am.log` |
| W=1 编译（可选） | `ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/build-w1 W=1 fs/pstore/ram.o init/initramfs.o`（defconfig + PSTORE/PSTORE_RAM/BLK_DEV_INITRD=y） | **rc=0**，0 warning → `logs/11-build-w1.log` |
| QEMU full-chain smoke | `timeout -k 5 300 device/scripts/qemu-full-chain-smoke.sh` | **PASS 4/4**（J1 Linux version / J2 EFI-stub 交接 / J3 initramfs 到 /init / J4 simpledrm，用时 15 s）→ `device/reports/artifacts/qemu-smoke-20261224/qemu-full-chain-smoke-20261224.log` |
| QEMU ramoops/initrd A/B（12-24 rebase 树重编内核） | 守卫版 = `/tmp/linux-master`（`957d208a4`+`e70e95073`），未守卫版 = `/tmp/linux-master-check`（`8e6c3adc3`）；均 arm64 defconfig + `PSTORE{,_RAM,_CONSOLE,_PMSG}`/`BLK_DEV_INITRD`，`-M virt,acpi=off` + 注入 ramoops 节点覆盖 initrd，脚本 `qemu-ramoops-initrd-ab.sh`（取自 `1c4149de0c`） | 守卫版 **PASS**：`ignoring console zone=2`、`Run /init=2`、`unpack failed=0`、`panic/oops=0`；未守卫版 **PASS(expect-fail)**：`Initramfs unpacking failed: invalid magic`（0.288954 s）→ `device/reports/artifacts/qemu-pstore-ab-20261224/` |

## 5. 仍存风险 / 未做

- **§5 文本修订已完成（2026-12-24）**：`0000`/`0002` 段落压缩、两块 R1 长注释压成 1 行，
  msg-style-check **GREEN**、checkpatch 0 errors、W=1 rc=0、apply-check/am 2/2 rc=0（见 §3/§4）。
  剩余 watch 项：`0001` 头文件 `extern` CHECK 与 `0002` 的 `LINUX_VERSION_CODE` WARNING 为上游既有/
  沿用写法，按惯例接受。
- **可选待办（2026-12-31 已复现，草稿过 upstream-gate，未外发）**：`②` 向上游/高通报告 Mu UEFI 固件 bug
  （LoadFile2/AllocatePages 把 64 MB initrd 分配到 DTB `no-map` 保留区 `ramoops@c2000000` 之上，
  见 pitfall session 300）。2026-12-31 用 p71（`fastboot boot`，active=`_b`，ESP=`vendor_boot_b`）
  真机复现：initrd `0xc1c10000-0xc59aa5e0` 覆盖 ramoops `0xc2000000-0xc23fffff`，守卫核 dmesg
  `ignoring … overlaps the initrd`；证据/草稿/gate 见 `uefi/reports/pstore-mu-uefi-initrd-overlap-repro-20261231.md`
  与 `uefi/drafts/pstore-mu-uefi-initrd-overlap-20261231/`（外发前须用户二次核对 + send-gate）。
- **原 Mu UEFI/GRUB 路径未复现（未证实）**：当前设备为 stock GPT + Linux `_b`（`boot_a`/`boot_b` 均在，
  `eldenesp` 分区不在，`/sys/firmware/efi` 不存在，`/boot` 空）；v1 那条 `set_active a` → Mu UEFI →
  嵌入菜单 GRUB → `/boot/Image` + 64 MB initrd 的链路在当前设备上已不具备（v1 会触发「固件把 initrd
  分配进 `ramoops@c2000000`」的原始路径）。本轮真机验证改走 `fastboot boot` + 启用 ramoops 的测试 DTB
  （把 ramoops 挪到与实测 initrd 物理区间重叠），只覆盖内核守卫本身，不覆盖固件分配器路径 ⇒ 原路径标
  **未证实/需恢复 ESP+UEFI 链路后再上机**。
- **未改收件面 / 未发信**：`0000` 仍按 v1 的 To/Cc 语义；ping 收件面以 `out/mail-20261209/`
  那边为准。

## 6. 真机重测（2026-12-24，rebase 树 + `fastboot boot` 零写盘）

> 证据目录 `device/reports/artifacts/pstore-battmgr-rebase-20261224/`（`arm-pstore-guard.remote.txt`、
> `pstore-boot-journal-search.txt`、`build-evidence.txt`、`qemu-full-chain-smoke-20261224.log`）。

- **QEMU full-chain smoke（验收要求先跑）**：`timeout -k 5 300 device/scripts/qemu-full-chain-smoke.sh`
  → **PASS 4/4**（J1/J2 EFI-stub/J3 `/init`/J4 simpledrm，12 s），日志
  `device/reports/artifacts/pstore-battmgr-rebase-20261224/qemu-full-chain-smoke-20261224.log`。
- **测试内核**：`lts-74` @ `0c176e8fd5eb`（7.4.0-rc6 + elden payload）worktree 上顺序 `git apply` 本目录
  `0001`/`0002`（3 files, +125/-24 与 rebase 树一致）；仅测试 DT 改 `ramoops@b3000000`：
  `status="okay"`、`reg=<0 0xb3000000 0 0x5000000>`（80 MiB）、`record=1M/console=32M/pmsg=16M`。
  boot.img sha256 `73c7b75a04cc61516cc38ebe60c08359fbd65e5a6821f22acb5608f473389399`
  （kernel UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb-dirty`，`#1 SMP PREEMPT Thu Dec 24 16:16:31 CST 2026`）。
- **设备基线**：在机 `_b` 槽 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，
  实测 `linux,initrd-start/end` = `0xb4264000-0xb7ffe5e1`（63 080 KiB，与 v1 同一 64 MB ramdisk）；
  stock GPT 下 `boot_a`/`boot_b` 路径无 ESP、无 UEFI，`qbootctl -a` 见 §5。
- **真机发射**（全部经 `device/scripts/device-lock.sh -w 7200` 串行；软路径进 fastboot 用时 **186 s**，
  `fastboot -s HA2EXB0E boot` `OKAY` Booting 10.106 s，新核 SSH 上线 ~108 s）：
  ```
  12月 24 16:23:04 elden kernel: ramoops b3000000.ramoops: ignoring dmesg zone 0xb3000000-0xb4ffffff: it overlaps the initrd (0xb4264000-0xb7ffe5e0)
  12月 24 16:23:04 elden kernel: ramoops b3000000.ramoops: ignoring console zone 0xb5000000-0xb6ffffff: it overlaps the initrd (0xb4264000-0xb7ffe5e0)
  12月 24 16:23:04 elden kernel: ramoops b3000000.ramoops: ignoring pmsg zone 0xb7000000-0xb7ffffff: it overlaps the initrd (0xb4264000-0xb7ffe5e0)
  12月 24 16:23:04 elden kernel: ramoops b3000000.ramoops: every zone overlaps the initrd; ramoops disabled for this boot
  12月 24 16:23:04 elden kernel: Unpacking initramfs...
  12月 24 16:23:04 elden kernel: Freeing initrd memory: 63080K
  12月 24 16:23:04 elden kernel: Run /init as init process
  ```
  （原文见 `arm-pstore-guard.remote.txt` 与 `pstore-boot-journal-search.txt`）。测试核 boot_id `186c50a5-0fef-4c3d-aae5-79c84d479e3f`，
  SSH 可达且 systemd 已起动，`/sys/fs/pstore` 空、`/sys/module/ramoops/parameters/*` 为模块默认值（本 boot 未注册
  ramoops）；随后 `sync; systemctl reboot` 回生产 `_b` 核（boot_id `5c74eb8d-…`，UNAME 无 `-dirty`，uptime 13 s）。
- **结论**：rebase 后 `initrd_phys_range()` + `ramoops_probe()` 守卫在真机（SM8750 + 真 64 MB initrd）成功拦截
  与 initrd 重叠的三段 zone 并继续启动（**真机守卫行为 PASS**）；原 UEFI/GRUB 固件分配路径 **未复现/未证实**（见 §5）。
