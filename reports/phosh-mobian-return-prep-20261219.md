# phosh+mobian 回归接续备料（2026-12-19，只读整理）

> **2026-12-20 更新**：状态已前移（设备在线 vk212 + Debian forky/sid 新根、fork 件未覆盖、传感器安全态），详见 `reports/android-line-history-followup-20261220.md` §3。
>
> 性质：**只读**调研产出（零设备动作、零代码/SSOT 改动、零外发）。
> 口径：现状以 2026-12-19 15:5x CST 文档 + 主机侧现查为准。标记：**【直接】**= 文件/主机实测原文；**【解读】**= 基于证据的判断；**【推断】**= 待证，不进结论。
> 本报告所有"现查/实测"= 主机侧 `ls`/`sha256sum`/`blkid`/`file`/`tar -t`（未跑任何设备命令）。

---

## 0. 结论（一句话）

phosh+mobian 在设备上**已经不存在**（原 `linux17` 12-18 被原厂线刷 + GPT 重排删除，LUN0 现唯一 Linux 分区是 386.11 GiB `denial`，装的是 Denial/Arch 根），所以"回切"是**重建 + 覆盖写**而不是恢复；主机侧只有 6 GiB 的 11-19 trixie minbase 与 10-26 的 phosh 0.58 完整树（都比在役基线旧），且在役 fork 件 sha 散在报告里没有单一 manifest；LUN0 GPT 条目已到 16/16 上限、**没有第二个 Linux 分区**可放 phosh 根。上行线未收口 **17 条**（10 在飞等对方 / 3 只等用户裁 / 4 设备侧未收口），另 1 条台账疑过期。因此 L1 结束后第一件事不是刷 phosh：① 物理回 BL 刷 vk212 回滚件恢复可观测，② 把 Denial 根（含 12-18 23:5x 之后只在设备的增量，主机 tar 里没有）备份出来，③ 主机侧重建 phosh+mobian 根，④ 才谈覆盖写 `denial`。

---

## 1. phosh+mobian 线现状（未收口项）

### 1.1 上游在飞（等对方，10 条）【直接】

| # | ID | 对象 / 链接 | 现态 | 阻塞 / 等什么 | 证据指针 |
|---|---|---|---|---|---|
| 1 | T79 | phosh **!2005**（monitor power-save） | 第三轮 2026-12-18：按 guidog 12-17 四条改，rebase `cb545cc` 重推 `521037e`；回帖 note 2969966/2969967，4 讨论 resolve | 等 guidog | `patches-userland/phosh-2005-review-20261218/README.md`、`TASKS/UPSTREAM.md:93` |
| 2 | T84 | phosh **!2018**（rotation-suggest）+ phosh#1165 | opened 12-07（13 文件，描述 1017 字符）；等 guidog 评审 + pipeline 1160454 跟读 | 等 guidog | `reports/t84-phosh-mr-2018-20261207.md`、`TASKS/UPSTREAM.md:96` |
| 3 | T133 + H54 | p-m-s **#26**（applications 自适应面板） | guido 12-13 四条已改 + 回帖 note 2965025；r131 再发行副标题 Comment note 2969970；**未开 MR** | 等 guido 一句才开 MR（H54） | `TASKS/next/T133.md` §12、`TASKS/HUMAN.md` H54 |
| 4 | T79/T37 | stevia **#127** | 仅口头认错（15:04Z）；欠 Wayland trace + 最小复现客户端 | 我方欠件 | `TASKS/next/T79.md`、`TASKS/UPSTREAM.md:93` |
| 5 | T35/D13 | phoc **!829**（edge-swipe 手势，Draft）+ phoc **#437** | 12-15 guidog 7 条评审 → 我方回 note 2967057（保 Draft、改无消费者手势本体、删 cursor close）；**代码未改未 push** | 等 #437 / wayland-protocols #343 协议层结论 | `TASKS/UPSTREAM.md:89`、`out/mr829-reply-20261215/` |
| 6 | T136 | phoc **#438** + phoc **!838**（per-output layout-transaction prep） | #438 12-17 已回 note 2968796；!838 Draft 已开（`f356af96…`）；**CI 唯一阻塞 = `build-gtkdoc`**（`phoc_output_get_layout_transaction` 缺 `(transfer none)`），修复草稿未应用未 push | 等 guidog 回帖 | `TASKS/next/T136.md` 末节、`reports/t136-mr838-watch-r122-20261217.md` |
| 7 | T133 §r106–r111 | stevia **!350**（分栏键盘 Draft MR，引 #72） | r111 处理 guido 评审后 head `d9e43aa6…`（3 commits）、pipeline 1165969 success、封回 3 条 review + inline | 等 guido | `TASKS/next/T133.md` r111 节 |
| 8 | T41/T67 | Mobian `Mobian-team/devices/kernels/qcom-linux` **issue #61** + fork `xuqianhui/qcom-linux` 分支 `wip/mobian-sm8750-7.3`（base `upstream/7.3.8`=`5c986616`）+ `patches/distro/mobian-sm8750-7.3-20261210/`（debian 脚手架 + 11 枚 quilt，非 debian 路径 0 差异 `77decb3f…` vs `b18ebb72…`） | issue #61 末条我方 2026-12-07T12:52Z（3 条 note 全我方）；**MR 未投**；追评草稿 `out/mobian-r73/issue-61-followup-draft.md` 未发 | 等维护者答分支名 / payload 形态（树内 vs quilt） | `TASKS/UPSTREAM.md:90`、`TASKS/next/T41.md`、`reports/mobian-7.3-quilt-pack-r73-20261210.md` |
| 9 | T95 | stevia **#1329**（+ !348 已 merged 12-04） | #1329 末条我方 12-02T10:54Z；**无待投内容** | 等维护者 | `TASKS/UPSTREAM.md:99` |
| 10 | T29 | gmobile **!131** merged 11-30（= 上游 HEAD `1ef79d06`） | 等 0.7.6 发版 + Debian 跟进后撤本机面板件 | 等发版 | `TASKS/UPSTREAM.md:88` |

### 1.2 备料就绪、只等用户裁/批准（3 条）【直接】

11. **T85/T74 — wayland-protocols #343 Draft MR 包**：`patches/upstream/wayland-navigation-intent-20261129/draft-20261219/` 9 文件（XML 逐字节 `be305b06…`、7 行 `wp_`→`xx_` 改名件、commit/MR 描述），scanner `--strict` 五模式 10/10 rc=0。**只等用户批准外发**（`reports/wayland-343-draft-mr-prep-20261219.md`）。
12. **T138 — PMS `gcc-panels` 上游 issue 草稿**：G1–G4 全 PASS（已上机 Wi-Fi Settings 入口 PASS）；上游 issue 三落点待裁，**未外发**（`reports/t138-upstream-issue-draft-20261217.md`、`TASKS/next/T138.md`）。
13. **T79 — phoc#125 搬运/关 MR**：13 条 note，最后 11-28T09:42Z 我方，**待用户一句裁决**。

### 1.3 设备侧未收口（回归必带，4 条）【直接】

14. **H53 三指手势 C7/C8**：2026-12-18 用户真手指复测**仍不生效**（Screenshots 无新文件），用户 12-15 已把优先级下调（疑与自动旋转/方向判定有关）→ `reports/device-tests-r133-20261218.md`。
15. **T28 IME 弹窗（keyboard intent）**：协议层 T2/T5 已 PASS；**可视层 + T3 未闭**（门 A `relay.c:226`、门 D `input-popup.c:100-102`）；下一步 = 一条可上机实验区分门 A/门 D → `reports/t28-relay-r69-20261209.md` §3。
16. **T126（blocked）+ T128（open）**：指针/OSK 四件（U 采样器已交 / 卡片滑清补丁待上机 / B 已在役 / C 外接键盘收敛待插拔）；T128 = OSK 下滑收起后再点同一输入框回弹（登记不改）。
17. **D13 touch-to-wake**（ledger open，agent，低优先）：熄屏状态下单靠触摸屏唤醒不支持。

### 1.4 台账矛盾（1 条，只记不改）【直接 + 解读】

18. ledger **B24**（`state=open`「回 phoc#436 guidog + 关/不关」）与 `TASKS/HUMAN.md` **H43**（2026-12-11 已回 note 2963638 + `state=closed` 11:03:54Z）**冲突** ⇒ 疑为过期未核销行。本报告不改台账，留待下一轮核销。

### 1.5 已关账（防重复投入，供对账）【直接】

- **T139 / phosh!1563 GTK4 重基线**：`done`（12-18）。guidog note 2969324 方向性负评 → 停止 !1563 线、不回复、不追加投入；上游路线 = GTK 侧 gtk!10010 `GdkCustomSurface` + phosh#65（`reports/phosh-1563-guidog-audit-20261218.md`）。
- phosh **!2013** closed 11-30（D25）；phoc **#436 / !830** closed 12-10/11（T114）；stevia **!344** closed → #127；phosh **#1165** 已回帖（H20/H15）。

**计数**：未收口 **17 条**（10 在飞 + 3 待裁 + 4 设备侧），另 **1 条**台账疑过期。

---

## 2. 设备 / 分区前置

### 2.1 Denial 现在占了什么【直接】

**LUN0 GPT = 16 项**（canonical 真源 `DEVICE/gpt-denial-limbus64/`：主表 `3c158ad6…`、备表 `dfe2768d…`；`archive/20261219-denial-line/denial-layout-20261218.md` §1）：

| 分区 | 扇区 | 大小 | 角色 |
|---|---|---|---|
| `super` / `vbmeta_system_a,b` / `metadata` | 90504..5857671 / … / 5857704..5874087 | 22.00 GiB / 64 KiB×2 / 64 MiB | 安卓 + Limbus 捕获最小保留 |
| `userdata` | 5874688..22651903 | 64.00 GiB | 安卓数据 / Limbus 捕获产物 |
| **`denial`** | **22651904..123869178** | **386.11 GiB** | **Linux 根（Denial/Arch）** |
| `pstoreblk` | 123869179..123871226 | 8 MiB（尾部重定位） | pstore/blk |

- 删掉的：`linux17`（193.00 GiB）、`rawdump`、`pstoredump`、旧几何 `userdata`；**LUN4 未动**（`boot_a`/`init_boot_a`/`vbmeta_a` = 安卓捕获槽；`boot_b`/`init_boot_b` = Linux 槽）。
- **条目已到 16/16**（文档口径「允许上限放宽到 16；**不得再增**，剩余需求进文件系统内」）⇒ **没有第二个 Linux 分区可用**。
- **fs LABEL = `linux`**（主机实测：`out/denial-rootfs/rootfs-denial-trixie-20261218.ext4.img` volume name `"linux"`；`elden-rootfs-20261218.tar.zst` 同源）。⚠ 与 `archive/20261219-denial-line/denial-layout-20261218.md` §2「fs LABEL 应为 `denial`」的**计划口径不一致**（实际落地 = `linux`，与 vk212 cmdline `elden_root=LABEL=linux` 对得上）。
- **boot_b 现值（2026-12-19 15:5x）** = 调试内核签名件 **`eafb1595…`**（`7.3.7-devices1-elden` + `CONFIG_PSTORE_BLK=y`）；设备**仅背光、无 USB/SSH**，停在它。回滚件 = `out/denial-step2-20261219/boot_b-rollback-vk212.img` **`d7265948…`**（= vk212）。
- Denial 根资产（主机）：`out/denial-rootfs/rootfs-denial-trixie-20261218.ext4.img`（**6,442,450,944 B**，sha **`5d7af0fc…`**，12-19 09:05 补 suid/属组 38 项）；`out/denial-rootfs/elden-rootfs-20261218.tar.zst`（**794,921,194 B**，**12-18 21:20**）；`/opt/elden/denial-rootfs`（2.5 G，942 包，含 `denial` 包）——INDEX 12-19 09:0x 记该主机树**仍需** `sudo bash /tmp/fix-host-denial-rootfs.sh`（suid 未修）。
- 槽标记机制欠账：设备 `/usr/local/sbin/slot-attr.py` 缺 `partlun.py` ⇒ `mark-successful b` 从未生效（INDEX §0 ④；独立欠账）。

### 2.2 phosh+mobian 的根 / 资产在哪

**设备上：没有。** `linux17`（193.00 GiB）12-18 17:14–17:23 被原厂全量线刷 + `fastboot -w` 覆盖后又在 GPT 重排里被删；仓内**无** `linux17` 全量归档（`reports/linux-rebuild-plan-20261218.md` §0）。【直接】

**主机侧可复用件（本文件现查数字）**【直接】：

| 资产 | 路径 / 数字 | 状态 |
|---|---|---|
| 6 GiB minbase ext4 | `out/min-restore-20261119/rootfs-minbase-gadget-20261119.ext4.img`，**6,442,450,944 B**，sha **`abf96ec4…`**，LABEL=`linux` | 11-19 trixie 165 包**中间态**（无 0.59 桌面）；**⛔ 禁止作为当前基线/写盘镜像（2026-12-19 #948）** |
| 完整 Debian 根树 | `/opt/elden/mobian-rootfs`：**1.9 G / 833 包 / forky/sid**，**phosh + phoc 都是 0.58.0-1**，dpkg status 时间 **2026-10-26** | **落后在役基线**（phosh `0.59.0-1+b1+elden8` / phoc r119） |
| 重建入口 | `rootfs/debian/build-rootfs.sh`（`SUITE=sid`，apt-list.txt **153 行**含 `phoc`/`phosh` **无版本钉**）；**`ROOTSPEC` 默认 `LABEL=linux17`** ⇒ 新布局必须显式 `ROOTSPEC=LABEL=linux` | 可用，需改参数 |
| 部署 / 验收链 | `scripts/mobian-daily-baseline.sh`、`deploy-desktop-shell.sh`（`--check`）、`mesa-deploy.sh`/`install-mesa-a830.sh`、`phoc-install.sh`、`ime-single-stack.sh`、**`scripts/zero-to-desktop-check.sh`**（只读一条命令）、`packaging/elden-userland`（**260 文件**） | 在 |
| 在役 fork 件（文件现查 + sha 与报告对上） | phosh `elden8`：`out/phosh-abi21-r77/phosh_0.59.0-1+b1+elden8_arm64.deb`（6,591,514 B）+ `phosh-common_…elden8_all.deb`；phoc r119：`out/t136-rot-anim-r119-20261216/phoc-r119-anim` → **`cc4052b7…`**；stevia D5：`out/stevia-d5d6-device-r117-20261216/phosh-osk-stevia.d5-r117` → **`8b13616a…`**；pms：`out/t138-pms/phosh-mobile-settings` → **`861ec12a…`**（4,262,904 B）；mesa 26.1.6：`out/mesa-a830-26.1.6/` | 5 件齐 |
| 内核 / 启动（vk212 全套） | `out/kernel-r102/boot-elden-adsp-heap-nomap.img` **86,257,664 B / `1718a8fe…`**（**header v2，内嵌 ramdisk `3282ae6c…`**）；`out/kernel-r102/modstage/lib/modules/7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb/` + `bundle/modules-full-….tar.gz`（20.9 MB）；`scripts/sign-boot-b.sh`、`backup/vbmeta_b-20261110.img`、`out/dtbo-dummy.img` | 齐 |
| 资产面计数 | `patches-userland` **118**（phosh 家族 **53**）；`out/` 下 `phosh\|phoc` **55** + `stevia\|pms` **18** 目录；分仓 `armlinux-phosh` **414 文件 / 190 commits**（红线 927 行）、`armlinux-ime` 108 文件；`versions/local-bins.tsv` 登记 **4** 条本地 divert（phoc / stevia / pms / mesa-turnip） | 齐 |
| 主机磁盘 | `/` 可用 **239 GiB**（rootfs 目标 ~15–20 GiB） | 够 |

**明确缺件**：

- **无 phosh+mobian 根镜像 / 全量归档**（只有 6 GiB 11-19 minbase + 10-26 的 0.58 根树）【直接】
- **无「在役件 sha 清单」单一文件**：5 件 sha 散在报告；`versions/local-bins.tsv` 只登记 4 条 divert 路径【直接】
- **Denial 根最新备份缺失**：tar 是 12-18 **21:20** 版，实测 `tar -t` **不含 `etc/denial/session.conf`**（0 命中）；主机副本 `out/denial-rootfs/device/session.conf` 仍带 `DENIAL_NO_VULKAN=1`，而 INDEX 12-18 23:5x 记设备已去掉 ⇒ **12-18 23:5x（Vulkan 根治/IME/传感器/droidloom 67）与 12-19 的设备侧变更只在设备上**【直接】

### 2.3 回切需要做什么（零写盘优先 → 备份 → 写盘 → 回滚判据）【解读】

**通道 0（零写盘，先做）**：
- `fastboot -s HA2EXB0E getvar partition-size:denial` 期望 `0x60873FB000`（GPT 未被改）
- `python3 scripts/elden-gpt-guard.py check --edl --enter-edl`（与 canonical 逐字节比；`0`=PASS）
- 恢复 vk212 后只读面：`scripts/zero-to-desktop-check.sh`（自述只读）、`scripts/device-regression.sh --quick`、`scripts/check-doctor.sh`
- ⚠ **`fastboot boot` 不是零影响**：vk212 cmdline 是 `elden_root=LABEL=linux`，该 label 现在指向 **Denial 根（Arch）**，用 Debian 内核去挂它会**写 Denial 根**。在 phosh 根镜像存在之前，「零写盘试 phosh」无对象。【推断，需设备窗确认】

**备份（任何写 `denial` 动作之前必须）**：Denial 根当前**唯一完整副本在设备**；先 tar/rsync 设备增量面（`/etc/denial`、`/usr/local`、`/opt`、`/var/lib/hrpcd-root*`、`/home`、已装包清单）到主机；判据 = 主机回读 sha + 关键件抽样逐字节一致。

**两条路线（互斥）**：
- **A 覆盖写 `denial`**：phosh 根做成 ext4 镜像（`ROOTSPEC=LABEL=linux`）→ `qdl write 0/22651904 <img>`（写前 6–8 GiB，起机 `resize2fs`/`x-systemd.growfs` 扩到 386 GiB）→ 写前先保 `boot_b` 回滚件 `d7265948…`。代价 = **Denial 根被覆盖**。
- **B 并存（不覆盖 Denial 根）**：把 phosh 根做镜像文件放进 `denial` 文件系统 + initramfs loop 挂载 —— 仓内**无**此类 initramfs 支持证据 ⇒ **未证实**（见 §4）。
- ⚠ 旧 `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md` §3 的 S3（加回 `linux17` + `eldenesp`）在 16/16 条目上限下**不可用**；`fs LABEL` 与 vk212 cmdline 都是 `linux`，**两者一致才 boot**。

**回滚判据**：GPT 回滚 = `backup/HA2EXB0E-16+512/edl-apply-readback-20261218-204510/rollback/`（+ `elden-gpt-guard.py restore --enter-edl --apply`）；`boot_b` 回滚 = `d7265948…`；phosh 根回滚 = §2.3 备份 tar；清零写盘前 `fastboot getvar` 与 guard 读数。

### 2.4 回切后的验收判据（可测数字）【直接，取自历史门】

- `uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；`sha256sum /dev/disk/by-partlabel/boot_b` 读回 = `d7265948…`
- `scripts/deploy-desktop-shell.sh --check` → **MISS=0**；`scripts/mobian-daily-baseline.sh --check` → **MISS=0**
- `scripts/zero-to-desktop-check.sh` rc=0；`scripts/check-doctor.sh` **FAIL=0**；`scripts/device-regression.sh --quick` **8P/0F/2S**；`systemctl --failed` = 0；`phoc`/`phosh`/stevia 各 1
- 逐件回归（按各自 report 判据）：OSK 单栈 `ime-single-stack.sh --check`、分栏键盘几何门 `check-split-kbd-geometry.py`、PMS 面板（T133/T138）、H53/T28/T126/T128/D13

---

## 3. 与 L1（Denial 上游化 / 开箱即用）的依赖

### 3.1 必须等 L1 结束【直接 + 解读】

1. **设备窗口与 `boot_b`**：现在 `boot_b` = 失败的 debug 件，物理回 BL + 刷回滚件 vk212 正是 `archive/20261219-denial-line/denial-k1-port-20261219.md` §8.4 的待办 1–2；同一槽不能两边轮流占（「一次窗口一个目的」）。
2. **覆盖写 `denial`**：会抹掉 Denial 根（L1 的 Step2/Step3 还要它）⇒ 必须等 L1 收敛 **且** §2.3 备份完成。
3. **外发**：L1 的 PR 投递（linux-perpetua device PR / phonewave PR / denial issue）顺延到 Step2 通过；当前全仓零外发口径仍在（#343 Draft MR 也还等用户批）。
4. **`slot-attr.py` 缺 `partlun.py`**（`mark-successful b` 从未生效）：共用槽机制，phosh 回归同样需要它先修好。

### 3.2 可提前离线备料（零设备）

- **P1** 根重建配方复核（dry-run、apt 源、`ROOTSPEC=LABEL=linux` 改写）
- **P2** 主机侧重建 phosh+mobian 根（apt 需网络，数小时量级）
- **P3** 在役件 manifest 整理（文档 sha ↔ `out/` 文件 ↔ 主机实件）
- **P4** 备份/回滚脚本与清点（Denial 根设备增量面清单 + 回滚件清点）
- **P5** 上游在飞小件（零设备）：!838 CI 修复草稿应用 + 本地构建复核、T138 三落点、#61 追评草稿（未发）、#343 待批（等用户）
- **P6** 静态门复跑：`scripts/check-phosh-fork-syntax.sh`、`out/kernel-r102/gate.sh`、`scripts/check-doctor.sh --selftest` 类

### 3.3 建议顺序（动作 / 验收 / 证据 / 设备窗）

| # | 动作 | 验收命令或可测数字 | 证据指针 | 需设备窗 |
|---|---|---|---|---|
| 1 | 用户物理长按电源进 BL → 刷 `boot_b` 回滚件 vk212 → reboot | `ssh` 回；`uname -r` = `7.4.0-rc6-…g0c176e8fd5eb`；`boot_b` sha `d7265948…` | `denial-k1-port-20261219.md` §8.4 | 是（用户物理动作；L1 也需） |
| 2 | 只读体检：GPT / 分区 / 槽属性 | `fastboot getvar partition-size:denial`=`0x60873FB000`；`elden-gpt-guard.py check --edl` = 0；`slot-attr.py show` 双表 | `denial-layout-20261218.md` §5.3 | 是（只读） |
| 3 | 备份 Denial 根设备增量面到主机 | 主机回读 sha + 关键件（`etc/denial/session.conf`、`/usr/local/sbin`、包清单）逐字节一致 | INDEX 12-19 09:0x；本报告 §2.2 | 是（只读） |
| 4 | 根重建配方 dry-run | `bash rootfs/debian/build-rootfs.sh --dry-run` rc=0；确认 `ROOTSPEC=LABEL=linux` | `rootfs/debian/build-rootfs.sh:33-35` | 否 |
| 5 | 主机侧重建 phosh+mobian 根（tar/ext4） | 产物 tar/ext4 存在；`dpkg -l` 含 `phosh`（应 ≥0.59） | `linux-rebuild-plan-20261218.md` §2 S3-B | 否 |
| 6 | 在役件 manifest 对账（5 件 sha + divert 台账） | 5 件 sha 与本文 §2.2 表一致；`versions/local-bins.tsv` 4 行 | 本报告 §2.2 | 否 |
| 7 | 写盘前回滚点登记 | 备份 sha 记档；回滚目录 `…/rollback/` 存在；`boot_b` 回滚件 `d7265948…` 在 | `denial-layout` §1 回退行 | 否 |
| 8 | 覆盖写 `denial`（**需 L1 收口 + 用户授权**） | `qdl write 0/22651904` 后设备端 `qdl sha256` = 主机值 | `denial-layout` §4 | 是（写盘） |
| 9 | 刷 `boot_b`（vk212 签名件）+ `set-active b` + `mark-successful b`（先修 `slot-attr`） | 读回 sha = 签名件 sha；槽属性 bit6+tries=7 | `linux-rebuild-plan` §2 S4 | 是（写盘） |
| 10 | 起机收敛到桌面（网络 → 基线 → 桌面 → GPU → overlay） | §2.4 全套（MISS=0 / FAIL=0 / 8P-0F-2S） | `linux-rebuild-plan` §2 S5–S7、`ZERO-TO-DESKTOP.md` | 是 |
| 11 | 逐件回归（OSK/分栏/PMS/手势/H53/T28/T126/T128/D13） | 按各自 report 判据；H53 12-18 复测 FAIL 需重排 | §1.3 各指针 | 是（部分需真手指） |
| 12 | 上游面复位（按 §1.1–1.2 逐条排期） | T85 #343 待用户批；!838 CI 绿；T138 三落点裁定；#61 追评 | §1.1/§1.2 | 否 |

---

## 4. 未证实 / 缺失项（不许猜）

1. **路线 B（Denial 文件系统内放 phosh 根镜像）**：仓内无 initramfs loop/镜像引导支持证据。
2. **`init_boot_b` 是否被 Denial 改写过 / phosh 回归是否要回写**：无文档证据。vk212 `boot.img` 是 header **v2** 且内嵌 ramdisk（`boot-elden-adsp-heap-nomap.manifest`）⇒【推断】不依赖 `init_boot_b`，**需设备验证**。
3. **设备 Denial 根在盘实况**（实际用量、12-18 23:5x 之后装了什么）：SSH 不可达，**未知**；主机 tar 21:20 已滞后。
4. **用 vk212 `fastboot boot` 是否会写 Denial 根**：未试；以上为推断。
5. **`/opt/elden/mobian-rootfs` 与在役基线差多少**：只查到 0.58 vs 0.59，**差异清单未量化**。
6. **设备 `denial` 分区 fs 实际 LABEL/UUID**：GPT PARTLABEL=`denial` 是直接证据；fs LABEL 是从主机镜像实测推断为 `linux`（设备侧未复核）。
7. **U1（`HA2ABH62`）能否做 phosh 回归的备用机**：`DEVICE/README.md` 表记「已逆手术：`linux17` 删、/data 回 211 GiB；mainline 需重做手术」⇒ 需重做 GPT 手术，**未评估时窗与风险**。
8. **`apt-list.txt` 无版本钉** ⇒ 重建出来的 phosh 是 0.59 还是更新版本，**未查**（APT 现查未做，本轮禁网络）。
9. **B24 是否已随 H43 完成**（台账矛盾，见 §1.4）。
10. **`/opt/elden/denial-rootfs` 的 suid 修复是否已做**（INDEX 记「仍需 fix-host-denial-rootfs.sh」）——未复核。

---

## 5. 证据（kept 源）

- `INDEX.md` §0（2026-12-19 15:5x 条：Denial Step2 失败 / 设备停在 debug 件）
- `TASKS/UPSTREAM.md` §7 行 85–99（phosh 家族在飞/已裁）
- `TASKS/NEXT.md` §4、`TASKS/next/{T79,T84,T133,T136,T138,T41,T67,T28,T35,T95,T29}.md`
- `TASKS/dim/{D2,D3,D10,D13,D18,D22,D25}.md`、`TASKS/HUMAN.md`（H43/H53/H54）、`.pi/pending/ledger.jsonl`（B24/D13/T126/T128/T138/T139/T140/T141）
- `archive/20261219-denial-line/denial-layout-20261218.md`、`archive/20261219-denial-line/denial-line-elden-plan-20261218.md`、`reports/linux-rebuild-plan-20261218.md`、`archive/20261219-denial-line/denial-k1-port-20261219.md`（§7/§8）、`archive/20261219-denial-line/denial-pr-prep-20261219.md`、`archive/20261219-denial-line/denial-rootfs-suid-strip-20261219.md`
- `reports/phosh-1563-guidog-audit-20261218.md`、`reports/round-134-summary-20261219.md`、`reports/t84-phosh-mr-2018-20261207.md`、`reports/wayland-343-draft-mr-prep-20261219.md`、`reports/t138-pms-gcc-panels-20261217.md`
- `DEVICE/README.md` §1.1 / §U1-U2 表、`MIGRATED.md`、`versions/local-bins.tsv`
- 主机实测（本文件现跑）：`out/denial-rootfs/*.ext4.img`（`file`/`blkid`/`sha256sum`）、`out/denial-rootfs/elden-rootfs-20261218.tar.zst`（`tar -t` grep）、`out/kernel-r102/boot-elden-adsp-heap-nomap.{img,manifest}`、`out/min-restore-20261119/*`、`out/phosh-abi21-r77/`、`out/t136-rot-anim-r119-20261216/phoc-r119-anim`、`out/stevia-d5d6-device-r117-20261216/`、`out/t138-pms/`、`/opt/elden/mobian-rootfs`（dpkg status）、`df -h /`
