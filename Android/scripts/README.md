# Android/scripts — 原生 Android 操作脚本/工具索引

本目录是**只读归档 + 入口索引**：把仓库内与原生 Android（ZUXOS TB322FC / 动态分区 super / A/B 槽位 /
GPT / EDL / fastboot）操作有关的脚本从 `device/scripts/` 与 `device/reports/artifacts/` **逐字节复制**过来，
附用途与来源说明。**原件仍在原路径，且仍是唯一改动源**；本目录不改源、不新写逻辑。
所有副本与源文件 `cmp` 一致（`aslot-invest-20261218/SHA256SUMS.txt` 亦对副本校验通过）。

> 跨脚本依赖说明：副本内部仍按仓库布局写 `$(dirname $0)/../..`（= 仓库根，与本目录深度相同，仍可解析）
> 与 `$ROOT/device/scripts/<x>`（调用的是**原件**）。所以副本可直接跑，但行为以 `device/scripts/` 原件为准。

## 0. 必须遵守的 AGENTS 纪律（先看）

1. **能用 fastboot 完成的不进 EDL**：进 EDL（9008）是例外路径，写盘前必须按 `device/scripts/linux-gpt-dump.sh` 一类入口先只读 dump。
2. **写分区/GPT/boot 槽前必须备份**：先 dump 将被覆盖的分区 + GPT 双表并记回滚路径；写后读回校验（`linux-gpt-apply.sh` 自带写前对账 + 写后逐字节读回；`android-ksu-flash.sh --backup-only` 先做 EDL 只读备份）。
3. **`fastboot --set-active` 单发 + 读回**：禁止连续/中断调用（历史两次砖，见 `gpt-slot-swap-guids.py` / `760…` 案）；发完必须读回 `current-slot`（`slot-switch.sh status`）。`--set-active` 会搬 partition type GUID，**不是**「只改 ACTIVE 位」。
4. **`f2fs -l` / `dump.f2fs` 会改被读镜像**：归档 `.img` 严禁原地运行；取证必须先复制副本（见 `references/android-a-slot-forensics-20261121-README.md`；用 `odirect-sha.py` 口径取哈希）。
5. **设备现态判据 = `device/scripts/device-ctl who`**（或用 `slot-switch.sh status` 读槽位）；`adb` 非空 ≠ 在 Android。
6. **设备侧脚本只写 POSIX sh**，整文件 `scp` 到 `/tmp` 再 `sh`；设备侧查进程用 `ps -eo comm | grep -cx`（禁 `pgrep -x`）。
7. **不猜设备**：多台在线时必须显式给序列号；`partlun.py` 的「标签 ∈ LUN 静态表 + sysfs 反查一致才允许写」是写前闸门。

## 1. 表说明

`分类` 列：**推荐入口** = 现行流程首选；**工具/只读** = 主机侧只读或辅助分析；**历史工具** = 已被后续件取代或只适用于当时现场，保留作口径记录，勿作日常入口。

### 1.1 原生 Android 资产/镜像主机侧工具（来自 `device/scripts/android-*`）

| 脚本名 | 用途 | 来源路径 | 分类 |
|---|---|---|---|
| `android-super.py` | 纯 Python liblp（AOSP 动态分区 super）读写：`list`/`size`/`extract`/`assemble`，无 lpunpack/lpdump 也能用 | `device/scripts/android-super.py` | 推荐入口（只读/拆包） |
| `android-lpdump.py` | 只读解析 Qualcomm 线刷包的分段 super（LP geometry/metadata/extents），可 `--extract` 分区、`--verify` checksum、`--probe` 判 FS | `device/scripts/android-lpdump.py` | 工具/只读 |
| `android-super-scan.py` | 取证扫描分段 super：LP magic 校验（geometry/metadata checksum）+ XML 覆盖区间与 metadata extent 交集，找包内缺块空洞 | `device/scripts/android-super-scan.py` | 工具/只读（取证） |
| `android-rom-segassemble.py` | 按 rawprogram XML 把被拆成多段的分区（如 `metadata_1..8.img`）按 LBA 拼回整镜像，空洞按 0 稀疏填充 | `device/scripts/android-rom-segassemble.py` | 工具/只读 |
| `android-img-inventory.py` | 用 `debugfs` 只读遍历 ext4 镜像，输出 TSV 清单（type/mode/uid/gid/size/path）+ `--summary` 体积聚合 | `device/scripts/android-img-inventory.py` | 工具/只读 |
| `android-img-lswalk.py` | 用 `debugfs` 只读递归列目录，输出 TSV（镜像 + 根路径，不读内容） | `device/scripts/android-img-lswalk.py` | 工具/只读 |
| `android-img-grepmap.py` | 在 ext4 镜像里按字面串定位「哪个文件含有它」（grep 字节偏移 → 块号 → `debugfs icheck/ncheck`），免 root/loop | `device/scripts/android-img-grepmap.py` | 工具/只读 |
| `android-ext4-slim-test.py` | 在**副本**上删指定子树并 `e2fsck -fy`，量真实可回收块数（拒绝在原包上跑，`--i-know` 才跳过） | `device/scripts/android-ext4-slim-test.py` | 工具（须副本） |
| `android-apk-pkgname.py` | 从 apk 自解二进制 AndroidManifest.xml 读 package 名（无 aapt/jadx 依赖） | `device/scripts/android-apk-pkgname.py` | 工具/只读 |
| `android-assets-extract-20261119.py` | 从已上机精简 `system_a.img` 提取原厂资产到 `device/assets/android-20261119/`（唯一重建路径，依赖 `device/out/` 旧件，非自包含） | `device/scripts/android-assets-extract-20261119.py` | 历史工具（重建专用） |
| `android-launcher-db-check.py` | 校验 `launcher.db` 默认布局不再引用已删包，命中即 `VIOLATION` 且 rc=1 | `device/scripts/android-launcher-db-check.py` | 工具/只读（判据门） |
| `android-launcher-db-trim.py` | 按待删包清单裁 `/system/etc/launcher.db` 的 favorites 行并清空文件夹（不改原文件，写 `.trimmed`） | `device/scripts/android-launcher-db-trim.py` | 工具 |
| `android-min-build.sh` | 「最小安卓全量线刷包」构建器：stage 化（`extract`/`debloat`/`mkfs`/`report`/`all`），需 root（mount/属主保真） | `device/scripts/android-min-build.sh` | 工具（构建，需 root） |
| `android-slim-v2-plan.sh` | 「安卓干净瘦身 v2」**只打印不落盘**计划器（变体 A/B）；头注标 SUPERSEDED-BY v3 | `device/scripts/android-slim-v2-plan.sh` | 历史工具（dry-run 口径记录） |
| `android-ksu-avb-build.py` | 造 KernelSU(LKM) 修补 `init_boot` + 自洽 `vbmeta_a`（ksud boot-patch → 剥/重加 AVB footer → 重建 vbmeta → 自检），纯主机侧 | `device/scripts/android-ksu-avb-build.py` | 工具（构建） |
| `android-ksu-flash.sh` | 刷/回退 KSU `init_boot_a`+`vbmeta_a`（默认 dry-run，`--apply` 才执行；`--backup-only` 先 EDL 只读备份；只动名字带 `_a` 的两个分区） | `device/scripts/android-ksu-flash.sh` | 推荐入口（写设备须 `--apply` + 备份） |
| `android-linux-coexist-check.py` | 安卓/Linux「共存分区契约」核对：LBA 段逐字节比对 + 两两不重叠 + 禁旧单分区 + super 镜像不越界 | `device/scripts/android-linux-coexist-check.py` | 推荐入口（只读写前门） |
| `c0-android-evidence.sh` | C0 真 Android 对照取证采集器（adb + 设备侧 `su -c` 单条）：身份属性/DRM/传感器/分区与包清单 | `device/scripts/c0-android-evidence.sh` | 历史工具（覆盖 a 槽前一次性取证） |
| `dev-super-relabel.sh` | 设备侧 POSIX sh：把 `super` 分区零搬移转成 Linux 分区（只改 GPT 类型码+名字，可逆；默认 dry-run，`--apply` 须显式 `SN=`） | `device/scripts/dev-super-relabel.sh` | 历史工具（设备侧） |

### 1.2 槽位 / GPT / EDL / fastboot 入口（来自 `device/scripts/`，按与原生 Android 分区/槽位相关性选取）

| 脚本名 | 用途 | 来源路径 | 分类 |
|---|---|---|---|
| `slot-switch.sh` | A/B 槽位一键往返：`status`/`a`/`b`（+`--reboot`）；fastboot 命令已拆单条，回 b 槽自动置 boot_successful | `device/scripts/slot-switch.sh` | 推荐入口 |
| `slot-attr.py` | 读/改 TB322FC LUN4 GPT 条目的 A/B 属性字节（ACTIVE/SUCCESSFUL/UNBOOTABLE/tries），带 CRC 重算 | `device/scripts/slot-attr.py` | 推荐入口（读/写，谨慎） |
| `partlun.py` | TB322FC 分区名 → UFS LUN 静态表 + 同名歧义拒绝；`resolve`/`verify-dev`/`check-label` 作为写前闸门 | `device/scripts/partlun.py` | 推荐入口（写前闸门） |
| `extract-avbpubkey.py` | 从带 AVB vbmeta header 的镜像提取 public key blob（`.avbpubkey`） | `device/scripts/extract-avbpubkey.py` | 工具/只读 |
| `fix-ab-mark-successful.sh` | 让每次启动把所在 A/B 槽标记 BOOT_SUCCESSFUL（Debian 根走 `--install`+`--mark-once`+systemd 单元；`--alpine-install` 为历史分支） | `device/scripts/fix-ab-mark-successful.sh` | 推荐入口（装机，需确认根） |
| `gpt-dump.sh` | 设备（mainline Linux）侧 dump LUN0 GPT 主/备表（4096 B 扇区；dev 默认 `/dev/sda`） | `device/scripts/gpt-dump.sh` | 工具（设备侧 POSIX sh） |
| `linux-gpt-dump.sh` | EDL 只读 dump 六 LUN 的 GPT 主表+备表并写 SHA256SUMS（每发 qdl 带 `-R` 留在 9008） | `device/scripts/linux-gpt-dump.sh` | 推荐入口（写前备份） |
| `linux-gpt-apply.sh` | 把一对 GPT 表写进指定 LUN：默认 dry-run，`--apply` 写；带写前快照复验 + 写后逐字节读回 | `device/scripts/linux-gpt-apply.sh` | 推荐入口（唯一写表路径） |
| `gpt-preflight.py` | 写前 GPT 快照复验：CRC/主备一致/重名拒/几何快照（`check`/`snapshot`），纯离线可跑 | `device/scripts/gpt-preflight.py` | 推荐入口（写前门） |
| `gpt-audit-tb322fc.py` | 设备 GPT dump 与官方 259 包逐字节对账（CRC 自检 + 条目差异 + 属性字节位图解码） | `device/scripts/gpt-audit-tb322fc.py` | 工具/只读 |
| `elden-gpt-guard.py` | LUN0 分区表护栏：设备读回表与 canonical（`device/docs/DEVICE/gpt-denial-limbus64/`）逐字节比对；`--restore` 走 linux-gpt-apply | `device/scripts/elden-gpt-guard.py` | 推荐入口（护栏） |
| `gpt-slot-flip-active.py` | 在一对 GPT 表上只改 `boot_a/boot_b` 属性字节 6（补 ACTIVE 位），重算条目/头 CRC，不动 GUID | `device/scripts/gpt-slot-flip-active.py` | 工具（仅当 GUID 侧已正确时） |
| `gpt-slot-swap-guids.py` | 交换 A/B 槽 partition type GUID 侧并按 MarkPtnActive 语义修属性位（修 `ValidateSlotGuids` 掉 fastboot 的「GUID≠ACTIVE」错配） | `device/scripts/gpt-slot-swap-guids.py` | 工具（离线造表，写盘另走 linux-gpt-apply） |
| `recover-lun4-slotguid.sh` | 修「ABL 报 ValidateSlotGuids ⇒ 掉 fastboot」：读现表判优先级 → 写回基线或仅补属性位（默认 dry-run，`--apply` 才写） | `device/scripts/recover-lun4-slotguid.sh` | 工具（恢复路径，谨慎） |
| `gpt-surgery-tb322fc.py` | shrink `userdata` 并在 TB322FC LUN0 追加分区（4 KiB 扇区，纯 Python 改表，不写设备） | `device/scripts/gpt-surgery-tb322fc.py` | 历史工具（分区手术造表） |
| `gpt-restore-tb322fc.py` | 反向手术：恢复 `userdata` 扩到 last_usable、删 `linux*`；带双指纹门，只出镜像不写设备 | `device/scripts/gpt-restore-tb322fc.py` | 历史工具（带 fail-closed 门） |
| `rawprogram-preflight.py` | 线刷包 rawprogram XML 写前几何预检（R1-R6：缺字段/越界/重叠/镜像过大/缺件/split-super 齐备） | `device/scripts/rawprogram-preflight.py` | 推荐入口（写前门） |
| `lib-soft-bootloader.sh` | Linux → bootloader 软路径唯一实现（`soft_to_bootloader`，探测 systemd `--reboot-argument` 形态） | `device/scripts/lib-soft-bootloader.sh` | 推荐入口（库） |
| `to-fastboot.sh` | Linux → fastboot 软路径入口（调用 lib-soft-bootloader；`--boot` 组合不推荐） | `device/scripts/to-fastboot.sh` | 推荐入口 |
| `lib-fastboot.sh` | fastboot/ssh 安全封装（不同时 ssh+fastboot、`timeout -k 2`、输出不进管道、sshc BatchMode） | `device/scripts/lib-fastboot.sh` | 推荐入口（库） |

### 1.3 现场取证/恢复流水线脚本（历史工具，按原调查目录分组）

副本保持在 `aslot-invest-20261218/`、`restore-20261218/` 子目录，**全部是 2026-11-21 ~ 12-18 当时现场的一次性脚本**：
内部硬编码旧仓库布局（`out/`、`backup/`、`scripts/` 在仓根，2026-12-21 分仓后已迁至 `device/`）与固定序列号 `HA2EXB0E`，
**不能原样重跑**，仅作流程/口径参考。`aslot-invest-20261218/SHA256SUMS.txt` 为原目录校验和清单（对副本已校验通过）。

| 脚本名 | 用途 | 来源路径 | 分类 |
|---|---|---|---|
| `aslot-invest-20261218/01-fix-attempt.sh` | 查安卓 a 槽：写回原厂 metadata + 自签 flags=1 vbmeta_a，再 `fastboot --set-active=a` 观测启动 | `device/reports/artifacts/android-aslot-invest-20261218/scripts/01-fix-attempt.sh` | 历史工具 |
| `aslot-invest-20261218/02-stock-super-attempt.sh` | 备份在机 v1 super 后写原厂 super（14.54 GiB）+ 清 BCB，观察首启 | `device/reports/artifacts/android-aslot-invest-20261218/scripts/02-stock-super-attempt.sh` | 历史工具 |
| `aslot-invest-20261218/03-patch-debug-images.py` | 造 a 槽 debug 补丁（只改 `build.prop`/`init.qcom.usb.rc` 字节不改正 ext4 元数据），产出 qdl 块命令 | `device/reports/artifacts/android-aslot-invest-20261218/scripts/03-patch-debug-images.py` | 历史工具 |
| `aslot-invest-20261218/04-debug-adb-attempt.sh` | EDL 写 5 个 4K debug 块后 reset 抢 adb 抓 logcat/dmesg | `device/reports/artifacts/android-aslot-invest-20261218/scripts/04-debug-adb-attempt.sh` | 历史工具 |
| `aslot-invest-20261218/05-restore-b-and-log-linux.sh` | 收尾：EDL 写回 pre LUN4 GPT 双表回 Linux `_b` 并核对健康/sha | `device/reports/artifacts/android-aslot-invest-20261218/scripts/05-restore-b-and-log-linux.sh` | 历史工具 |
| `aslot-invest-20261218/06-ei-odp-capex.sh` | E-I：把 GSI 完好 `com.android.ondevicepersonalization.capex` 换入 `system_a` 的 5 段写回（**后被证实段映射写错，见 Android/android-aslot-redeploy-20261225.md §0.2**） | `device/reports/artifacts/android-aslot-invest-20261218/scripts/06-ei-odp-capex.sh` | 历史工具（已知缺陷，勿复用） |
| `aslot-invest-20261218/07-reset-ei.sh` | E-I 完全复位：`--set-active=b` + EDL 写回 5 段 pre 备份 + 写回 pre LUN4 GPT | `device/reports/artifacts/android-aslot-invest-20261218/scripts/07-reset-ei.sh` | 历史工具 |
| `aslot-invest-20261218/07b-reset-gpt.sh` | E-I 复位续：设备已在 EDL，写回 pre LUN4 GPT 双表并 reset 回 Linux | `device/reports/artifacts/android-aslot-invest-20261218/scripts/07b-reset-gpt.sh` | 历史工具 |
| `restore-20261218/apply-ei-and-observe.sh` | 原厂全量线刷 + `fastboot -w` 后写入完好 capex 5 段补丁并观测 a 槽启动 | `device/reports/artifacts/android-restore-20261218/apply-ei-and-observe.sh` | 历史工具 |
| `restore-20261218/fix-bootlun-and-observe.sh` | `Boot lun: 2 and BootableSlot: _a do not match` 定因后，同槽 `--set-active=a` 触发 boot LUN 2→1 + reboot 观测 | `device/reports/artifacts/android-restore-20261218/fix-bootlun-and-observe.sh` | 历史工具 |
| `restore-20261218/phase2-stagea.sh` | `set-active=a` → EDL 校验 GPT/LUN → 重打 debug-adb 5 块 → 写 BCB `--wipe_data` 进 recovery 双清 | `device/reports/artifacts/android-restore-20261218/phase2-stagea.sh` | 历史工具 |
| `restore-20261218/phase2-observe.sh` | 双清后观察 recovery → Android 启动，抓 adb 判据 | `device/reports/artifacts/android-restore-20261218/phase2-observe.sh` | 历史工具 |
| `references/android-a-slot-forensics-20261121-README.md` | a 槽取证归档目录说明（只读判据件清单与「`dump.f2fs` 会改镜像、先复制」纪律） | `device/reports/artifacts/android-a-slot-forensics-20261121/README.md` | 参考文档 |

## 2. 硬编码危险点（写前必读，逐条风险提示）

- **`slot-attr.py`**：`--device` 默认写死 `/dev/sde`（LUN4）；脚本虽有校验，但默认值本身是硬编码。**必须显式 `--device` 并先 `show` 核对**，禁止把 LUN0 的 `/dev/sda` 传进来。
- **`gpt-dump.sh`**：`DEV` 默认 `/dev/sda`（LUN0）；`dd` 写设备属另说，此件只读。换盘序时**必须显式 `DEV=`**。
- **`gpt-surgery-tb322fc.py`**：docstring 内嵌设备侧 `dd ... of=/dev/sda bs=4096 seek=61390843`（**256 GB/234 GiB 旧布局 LBA**，与现机 512 GB 的 `last_usable` 不同）——**禁止直接抄**；本机 4 KiB 扇区，用 sgdisk/gdisk 会读错。每单元现 dump 再手术（AGENTS 禁止跨容量档复用 GPT 二进制）。
- **`gpt-restore-tb322fc.py`**：硬编码 TB322FC 布局 LBA（`super 90504..5857671`、`userdata 5972392..`、`last_usable 123871226` 512 GB）并打印设备侧 `dd of=/dev/block/sda` 步骤（会**删 `linux*` 分区**）；已有双指纹 fail-closed 门，**不得 `--force` 绕过**。
- **`android-linux-coexist-check.py`**：硬编码 LBA 契约（`super 90504..5857671`、`userdata 5972392..73277434`、`linux17 73277435..123871226`）——**仅对 16+512 单元/当前双轨表成立**；换单元或改表需重定口径，否则判据会误报/漏报。
- **`elden-gpt-guard.py`**：`--serial` 默认 `HA2EXB0E`（写死单机）；canonical 表路径写死 `device/docs/DEVICE/gpt-denial-limbus64/`（带 SHA256SUMS）。
- **`recover-lun4-slotguid.sh`**：`SN` 默认 `HA2EXB0E`；`--apply` 走 `linux-gpt-apply.sh` 真写表，**默认 dry-run 别直接 `--apply`**。
- **`android-lpdump.py` / `android-rom-segassemble.py`**：硬编码绝对路径 `ROM=/home/xuqianhui/y700-elden/device/backup/official-rom-15.10.259` 与默认 `--outdir`；`android-lpdump.py` 的段映射表写入绝对 LBA（`super_1.img@90504` 等）——**换包/换单元必须重验**。
- **`android-slim-v2-plan.sh` / `android-assets-extract-20261119.py` / `android-min-build.sh`**：默认路径指向 `device/out/...` 旧产物（`device/out/` 已 gitignore 且旧件可能不在盘上），脚本不写死但**不可自包含**；头注已标 SUPERSEDED（v3 构建器未入库，仅报告在 `device/archive/`）。
- **`android-ksu-flash.sh`**：默认 dry-run；`--apply` 前必须先 `--backup-only`（EDL 只读备份）；只写 `vbmeta_a`/`init_boot_a`（结构上不碰 b 槽与 super/GPT），但**仍要求设备在 fastboot 且 `current-slot=a`**。
- **`dev-super-relabel.sh`**：改 GPT 类型码/名字（零数据搬移）；`--apply` 必须显式 `SN=<序列号>`，否则拒绝。**这是改分区表语义，属写 GPT 类操作，先 dump 双表**。
- **`fix-ab-mark-successful.sh`**：`--alpine-install` 是 Alpine/OpenRC 历史分支，**Debian 根勿跑**（用 `--install` + systemd 单元）。
- **`aslot-invest-20261218/*` 与 `restore-20261218/*`**：全部写死 `S=HA2EXB0E`、`QDL=/home/xuqianhui/edl/qdl/build/qdl` 与旧仓根路径（`out/`、`backup/`、`scripts/`），且含裸 EDL 写 super/GPT 逻辑（含已证伪的 `06-ei-odp-capex.sh` 段映射）；**仅作历史参考，勿在当前仓库布局下直接执行**。

## 3. 推荐入口速查（现行流程）

- 看当前在哪个系统/槽：`slot-switch.sh status`
- 切 Android a 槽 / 回 Linux b 槽：`slot-switch.sh a --reboot` / `slot-switch.sh b --reboot`（内部已保证 `--set-active` 单发 + `fix-ab-mark-successful.sh`）
- 写分区/GPT 前：`linux-gpt-dump.sh`（EDL 只读 dump）→ `gpt-preflight.py check`（离线复验）→ `partlun.py check-label`（LUN 闸门）→ `linux-gpt-apply.sh --apply`（写后逐字节读回）
- 写 GPT 前另跑：`elden-gpt-guard.py check --edl`（LUN0 canonical 护栏）
- 写超级包（EDL）前：`rawprogram-preflight.py <rawprogram*.xml>`
- 读/拆 super 分区镜像：`android-super.py list|size|extract`、`android-lpdump.py`
- 校验删预装后桌面无占位：`android-launcher-db-check.py`
- Linux → fastboot 软路径：`to-fastboot.sh`（库 `lib-soft-bootloader.sh`）；fastboot/ssh 封装 `lib-fastboot.sh`
- 写 KSU 前：`android-ksu-avb-build.py`（造件）→ `android-ksu-flash.sh --backup-only` → `android-ksu-flash.sh --apply`
