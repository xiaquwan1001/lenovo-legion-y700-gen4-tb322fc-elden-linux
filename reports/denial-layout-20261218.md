# Denial 线分区布局与 label 规划（2026-12-18，已上机写入 · 含 Limbus 最小安卓保留）

> 背景 1：设备 2026-12-18 被安卓恢复会话重刷后（`reports/android-linux-destroyed-20261218.md`），用户要求提前规划布局/label。
> 背景 2：同日用户裁决——**Limbus「带 root 安卓环境捕获探测点位」仍是高优先级待办**（`.pi/pending/ledger.jsonl` R127-B，`reports/limbus-rootcap-plan-20261215.md`），**不能在 Denial 布局里把安卓分区删光**。
> 最终结论：**LUN0 保留最小安卓分区集（super + vbmeta_system_a/b + metadata + userdata 64 GiB），其后 4 MiB 对齐起 `denial`（386.11 GiB）**；`pstoreblk` 移尾部 8 MiB；LUN4 完全不动（a 槽 = stock 安卓捕获槽，b 槽 = Denial Linux 槽）。

## 0. 现态（已执行并读回校验）

- 最终写入（2026-12-18 20:45 CST）：`out/gpt-denial-20261218/gpt0-limbus64_{main0,backup0}.bin`（16 项）。
  - 工具：`scripts/gpt-minimal-build.py --linux-name denial --allow-drop-live --keep-extra super,vbmeta_system_a,vbmeta_system_b,metadata --pre-part userdata:16777216 --tail-relocate pstoreblk:2048`（本轮新增 `--pre-part NAME:SECTORS`、前一轮新增 `--tail-relocate` / `--align-sectors`）。
  - 写入：`scripts/linux-gpt-apply.sh --lun 0 --gpt ...-limbus64_main0.bin --backup ...-limbus64_backup0.bin --enter-edl --apply`。
  - 读回校验：主表 sha `3c158ad6…f665b033`、备表 sha `dfe2768d…dd9df4ab`；主机读回逐字节一致 + 设备端 `qdl sha256` 一致。
  - 写前旧表（11 项）备份 = `backup/HA2EXB0E-16+512/edl-apply-readback-20261218-204510/pre-write-{primary,backup}.bin`（sha `1f694b43…`）；**回退** = 该目录 `rollback/`。
- 上一版「无安卓」11 项表（`out/gpt-denial-20261218/gpt0_{main0,backup0}.bin`，sha `1f694b43…`）已被本版取代；它写盘期间未向 `denial` 写过文件系统，**无数据损失**。
- 设备在 fastboot（`HA2EXB0E fastboot`，2026-12-18 20:47 CST）。

## 1. LUN0 最终表（扇区 4096 B，16 项）

| # | PARTLABEL | first..last（扇区） | 大小 | 说明 |
|---|---|---|---|---|
| 0 | `proinfo` | 6..773 | 3 MiB | 保留（出厂产品信息） |
| 1 | `lenovolock` | 774..901 | 512 KiB | 保留 |
| 2 | `lenovocust` | 902..77701 | 300 MiB | 保留 |
| 3 | `lenovoraw` | 77702..81797 | 16 MiB | 保留 |
| 4 | `ssd` | 81798..81799 | 8 KiB | 保留 |
| 5 | `persist` | 81800..89991 | 32 MiB | 保留（校准/设备唯一） |
| 6 | `misc` | 89992..90247 | 1 MiB | 保留（ABL BCB） |
| 7 | `keystore` | 90248..90375 | 512 KiB | 保留（TEE 密钥） |
| 8 | `frp` | 90376..90503 | 512 KiB | 保留 |
| 9 | `super` | 90504..5857671 | 22.00 GiB | **安卓最小保留**（原几何不变；super_1..8 原厂镜像在主机备份） |
| 10 | `vbmeta_system_a` | 5857672..5857687 | 64 KiB | **安卓最小保留**（flags 原样） |
| 11 | `vbmeta_system_b` | 5857688..5857703 | 64 KiB | **安卓最小保留**（flags 原样） |
| 12 | `metadata` | 5857704..5874087 | 64 MiB | **安卓最小保留**（原几何不变） |
| 13 | **`userdata`** | **5874688..22651903** | **64.00 GiB** | **安卓数据/Limbus 捕获产物**；4 MiB 对齐（5737×1024）；原 `rawdump` 起点的对齐空洞 5874088..5874687（600 扇区=2.34 MiB） |
| 14 | **`denial`** | **22651904..123869178** | **386.11 GiB** | **Linux 根（Denial Mobile root）**；4 MiB 对齐（22121×1024）；type=Linux filesystem；新 PARTUUID |
| 15 | `pstoreblk` | 123869179..123871226 | 8 MiB | 从 5970344..5972391 重定位到尾部（label/type/PARTUUID/flags 原样），供 `pstore/blk` 按 `/dev/disk/by-partlabel/pstoreblk` 挂载 |

删除条目（仅 4 个非保留项）：`linux17`、`rawdump`、`pstoredump`、旧几何 `userdata`（新 `userdata` 以新几何重建）。
LUN4 **未改**（78 项全留：`boot_a`/`init_boot_a`/`vbmeta_a` = 安卓捕获槽，`boot_b`/`init_boot_b` = Denial Linux 槽，其余固件/身份区不动）。LUN1/2/3/5 未改。
LUN0 条目 16（允许上限放宽到 16；不得再增，剩余需求进文件系统内）。

### 1.1 关于新 `userdata` 的注意

- 旧 `userdata` 的 ext4（449.75 GiB）在 12-18 线刷后创建，**大于**新 64 GiB 分区 ⇒ 使用前必须重建文件系统（`fastboot -w` / `mke2fs` / 刷原厂 userdata），否则挂载会报 fs 超出设备。属预期，Limbus 捕获前会重刷/格式化。
- Android 侧只保留最小集；`rawdump`/`pstoredump` 不再有分区，Linux 侧 crash 落盘走 `pstoreblk`（保留 8 MiB）。

## 2. label / 命名约定（避免后续踩坑）

| 层 | 名字 | 约定 / 理由 |
|---|---|---|
| GPT PARTLABEL（根） | **`denial`** | phonewave `image/initramfs/init` 按 PARTNAME 先找 `denial` 再找 `userdata`；`denial` 是 Denial Mobile 首选根名；不再使用 `linux17`/`linux`/`elden-*` |
| 文件系统 LABEL（根） | **`denial`** | 人读/`findfs LABEL=denial`；**参考内核 vk212 的 interim boot.img** cmdline 须从 `elden_root=LABEL=linux` 改成 `elden_root=LABEL=denial`（或保持既有 rootfs 逻辑） |
| 根 fs 挂载 | Denial 镜像 `fstab` 用 `UUID=@ROOT_UUID@`（`image/build` 填） | 不依赖 LABEL/PARTLABEL；首启 `x-systemd.growfs` 扩到全分区 |
| 安卓侧 | `super`/`userdata`/`metadata`/`vbmeta_system_a/b` 原名 | Limbus 捕获线按原厂槽位/分区名工作；保持几何/名字与原厂一致（userdata 尺寸缩小，其余几何与原厂一致） |
| GPT PARTLABEL（pstore） | `pstoreblk`（不变） | kernel/userspace 按 `/dev/disk/by-partlabel/pstoreblk` 找；重定位不改名不影响 |
| 禁止 | `linux17`/`linux18`/`elden-*`/`eldenesp` | 单 Linux 分区；新增需求先放进 `denial` 文件系统 |

## 3. 为什么这样折中（而不是全删或全留）

- **Limbus 捕获需要真实硬件 stock Android userspace**：唯一可用 root 环境 = 本机 a 槽 stock 259 + `out/android-root-20261119` KSU 套件，需要 `super/userdata/metadata/vbmeta_system + LUN4 boot 链`；捕获要做 R0–R8 多次设备窗口（重启/装包），不能靠回滚重建 Linux 根。
- **空间账**：原厂安卓占 `super` 22 + `userdata` 256.7 = 278.7 GiB；现在最小集 = `super` 22 + `userdata` 64 + metadata/vbmeta ≈ 86.1 GiB，Linux 根仍有 **386.11 GiB**（旧根实际约用 25 GiB），空间充足。
- **风险隔离**：独立 `super`/`userdata` + `denial` 边界明确；12-18 事故是安卓恢复会话全量线刷吞并 `linux17`，现在不再与 Linux 共用分区；反方向写 `denial` 也不会碰到 `super`（区间不相交，4 MiB 对齐）。
- **固件/资产**：`suite` 恢复资产全在主机侧：`backup/official-rom-15.10.259`（11 GiB，含 `super_*.img`）、`backup/android-restore-20261218/gpt/{gpt0-*,gpt4-*}`、`backup/android-root-20261119`；ADSP 的 `modem_b` 在 LUN4 未动。

## 4. 约束 / 后续动作

- 写 `denial` 根前：rootfs 镜像 fs LABEL=`denial`、新 UUID；`mke2fs -d` 生成后只写根前 6–8 GiB（`qdl write 0/22651904 <img>`）；起机后 `resize2fs`/`x-systemd.growfs` 扩到 386 GiB。
- `init_boot_b` 用 phonewave 共享 `init_boot`（8 MiB，LUN4 `init_boot_b` 2048 扇区）；`boot_b` 用 `android-gki` 打包（kernel + erofs tail）。
- 工具改动：`scripts/gpt-minimal-build.py` 增 `--tail-relocate NAME:SECTORS`、`--pre-part NAME:SECTORS`、`--align-sectors`（默认 1024=4 MiB）；旧默认行为不变。
- 旧 `RUNBOOK-BRINGUP/GPT-MINIMAL-DESIGN.md` 的 LUN0「单 `linux` 无安卓」与 LUN4 删除项**被本文件覆盖**（Denial 线还要求 LUN4 保留 `init_boot_a/b`）；保留区/对齐/三步校验原则沿用。

## 5. 护栏与提醒（防安卓 recovery/全量线刷覆盖 Linux）

### 5.1 分区布局本身能挡什么、不能挡什么

- **能挡（按名称写）**：原厂 `rawprogram` 的数据写入只按分区名/固定 LBA 写 `super`、`vbmeta_system`、`metadata`、`userdata`、`lenovocust/lenovoraw` 等；`denial`/`pstoreblk` 不在任何原厂 XML 里，且几何与它们不相交（已验证：`rawprogram_save_persist_unsparse0.xml` 全部 40 条 program 均在非受保护区，最远的 `super` 止于 LBA 3900949、`userdata` 止于 6053504，均 < `denial` 起点 22651904）。
- **不能挡（整表替换）**：原厂 `rawprogram` 里带 `gpt_main0.bin`/`gpt_backup0.bin`（`label="PrimaryGPT"/"BackupGPT"`）会整表换回原厂 16 项，`patch0.xml` 再把 `DISK` 上 userdata 的 last_lba 改成 `NUM_DISK_SECTORS-6`；之后若对扩展后的 userdata 跑 `fastboot -w`/mke2fs，ext4 的稀疏备份超级块会落进 `denial` 区间（例如 group 729 约在 userdata 起点 +24M 扇区）。**所以仅靠布局不够，必须配合下面的工具护栏**。
- **被换回后的提醒**：b 槽 `init_boot_b` 起来时按 PARTNAME 找不到 `denial` 会在 framebuffer 打 `No denial or userdata partition` 并进 rescue（SSH 10.77.71.2），这是设备侧最后一道可见提醒。

### 5.2 工具护栏（2026-12-18 已落地）

| 件 | 路径 | 作用 |
|---|---|---|
| canonical GPT | `DEVICE/gpt-denial-limbus64/{gpt0_main0.bin,gpt0_backup0.bin,SHA256SUMS}` | 16 项表的唯一真源（主 sha `3c158ad6…`，备 sha `dfe2768d…`），入库可追溯 |
| GPT 比对/恢复 | `scripts/elden-gpt-guard.py` | `check --main/--backup` 或 `check --edl [--enter-edl]`：与 canonical 逐字节比 + 条目 CRC 校验，**0=PASS / 1=DRIFT（列 missing/extra/changed）/ 2=ERROR**；`restore --enter-edl --apply` 走 `linux-gpt-apply.sh` 写回；`--self-test` 6 例（正例 + 合法漂移 + 主表漂移 + 坏 CRC + 空 + 截断）全过 |
| 护栏版原厂 XML | `scripts/make-stock-guarded-xml.py` | 从原厂 `rawprogram_save_persist_unsparse0.xml`+`patch0.xml` 生成 `rawprogram0.guarded.xml`（剥 `gpt_main0/gpt_backup0` 两条）+ `patch0.guarded.xml`（空 `<patches>`），并机检剩余每条 program 完全落在「canonical 非受保护区（denial/pstoreblk 除外）」；越界/落入 denial/跨边界/非 GPT patch 一律拒绝；`--self-test` 4 例通过；实测原厂包生成成功（保留 40 条含空 filename 占位、剥 GPT 2 条、丢 patch 26 条） |
| 全量线刷入口已接线 | `scripts/t2-stock-lun45.sh` | LUN0 step2 改用护栏版 XML（不再传原厂 `patch0.xml`）；写后读回主表 + 备表（`0/123871227+5`）并跑 `elden-gpt-guard.py check`，不一致 ⇒ **exit 8**（停、不 reset、不启动），并打印 `restore` 命令 |
| KSU/a 槽刷写入口已接线 | `scripts/android-ksu-flash.sh` | §2b 用 fastboot 零写直查 `partition-size:denial`=`0x60873FB000`、`userdata`=`0x1000000000`、`pstoreblk`=`0x800000`；任一不符 ⇒ 打印「GPT 不是 Denial 布局」+ restore 指引，`APPLY=1` 直接 exit 3 拒刷（2026-12-18 实测三值 PASS） |

### 5.3 操作口径（后续所有安卓侧动作）

1. 任何原厂全量/恢复线刷：**只走 `scripts/t2-stock-lun45.sh`**（已内置护栏 XML + 写后 guard）；**不要**直接 `qdl ... rawprogram_save_persist_unsparse0.xml patch0.xml`。
2. 任何 a 槽/安卓 fastboot 写：先跑 `scripts/android-ksu-flash.sh`（dry-run 即可看到 §2b 三值）或 `python3 scripts/elden-gpt-guard.py check --edl --enter-edl`。
3. 若 `denial` 消失/几何不对：先 `scripts/elden-gpt-guard.py restore --enter-edl --apply`（写回前会自动备份现表），**写回之前禁止 `fastboot -w`/任何格式化**，否则可能写坏 denial 数据。
4. 刷前/刷后可随时 `python3 scripts/elden-gpt-guard.py check --main F --backup F`（离线）/`--edl`（在线）拿三态结论；SKIP/读不到不算 PASS。
