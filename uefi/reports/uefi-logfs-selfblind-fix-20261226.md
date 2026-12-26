# 2026-12-26：修 R68Trace 自盲（logfs 按 GPT 认）+ 补 p69 ESP-first 的现盘命中缺口（FAT 卷标认）

> 线：UEFI（G1-29）/ **主机侧**改动。**零设备动作**（未 adb / fastboot / ssh / EDL，未写任何分区）。
> **状态（先看）：`p71` 已真构建并真机上机验证（`fastboot boot`，零写盘）** —— 2026-12-26 晚还原
> Mu 源树 `7-mu-lenovo`（`mu_wide_platforms@6b6ac42a` + 全部子模块），依次构建 p70（sha `5b161ca1…`）
> 与 p71（sha `9427e573280099a085e40db5925738c32616414eb7dc7eb1a23fc6d509e7fdcb`，增加 **R78** FatDxe 小 FAT32 修复）。
> 上机结果：p70 验证了 R76（`[K] tr how=name`）但 ESP 未挂载 → p71 验证 `R68LOG n=1..2 … s9:esp-ld-ok`，成功进 GRUB 菜单并起 Linux；
> 详见 §5.0；未刷 `recovery_b`/BCB、未写 `boot_b`。

---

## 0. 数字结论

| 项 | 数字 / 事实 |
|---|---|
| 自盲根因（实证） | `device/out/uefi-deploy-20261226/logfs-full.bin`（8 388 608 B，sha `10798664…`）与 `logfs-tail-16k.bin`（16 384 B，sha `4fe7b59a…`）在**整分区**范围内 `grep -acF SBLOG0` = **0**、`R68LOG` = **0**、`R66STG` = **0**；尾 16 KiB 全 0 |
| 旧判据 | `R66IsLogfs()` 只认「分区最后 16 KiB 里搜到 `SBLOG0`」（R66 起，R68 复用）⇒ 上表状态下 `R68Trace` 一次都不写，且不报错 |
| 新判据（R76） | GPT **分区名 `logfs`**（精确匹配）或 **分区类型 GUID `bc0330eb-3410-4951-a617-03898dbe3372`**；`SBLOG0` 指纹降为**第三级兜底**；命中方式打屏 `[K] tr how=<name\|type\|sb0>`，全没认出打 `how=none` |
| logfs 类型 GUID 核对 | 本机 LUN4 GPT dump **28 份**里含 logfs 的全部同值（抽样写入校验脚本的 4 份：`official-rom-15.10.259/gpt_main4.bin`、`HA2EXB0E-16+512/activeb-gpt-20261226/gpt4-primary.bin`、`edl-20261226-v2-pre/gpt4-primary.bin`、`android-root-wechat-20261221/pre/lun4-gpt-primary.bin`），并与固件侧写 SBLOG 用的 `gEfiLogFSPartitionGuid` 同值 |
| 现盘 ESP 命中缺口（实证） | 盘上**没有** GPT 名 `eldenesp`（`/dev/sda18` = `pstoreblk`，8 MiB）；ESP 实为 LUN4 `vendor_boot_b`，镜像 `device/out/uefi-bslot-20261121/esp4k.img`（100 663 296 B，sha `af97b799…`）= **FAT32 / 4096 B 扇区 / root_entries 0 / 卷标@0x47 = `ELDENESP   ` / 签名 `0x55AA`** |
| 新兜底（R77） | 第 3 级：`R64EspByName`（GPT 名 `eldenesp`）miss 时，按 **FAT 卷标 `ELDENSP`** 逐 BlockIo 扫第 0 扇区 → `ConnectController` → `LoadImage(\EFI\BOOT\BOOTAA64.EFI)`；判据 `[K] espf lbl=1 i=N` / `[K] espf ld=<Status> i=N` / `[K] espf none`，磁盘信标多一个 `s6:espf-try` |
| 补丁量 | R76：`+130 / -9`（`BdsEntry.c`，6 个 hunk）；R77：`+158`（`BdsEntry.c`，2 个 hunk）；两份**都不改 `BdsDxe.inf`**（用到的 `PartitionInfo`/`BlockIo`/`SimpleFileSystem` 协议已由 R64 收进 inf） |
| 主机侧校验 | `uefi-r76r77-static-check.py` **ok=29 / fail=0**；`uefi-r76r77-syncheck.sh` **PASS**（`clang -fsyntax-only -Wall -Wextra` 0 error / 0 实质 warning，且 R76/R77 的 hunk 上下文**逐行**对上重建基座） |
| 真构建 / 上机 | **未构建**（无 Mu 源树）、**未上机** |
| 未做（非主任务） | `uefi-flashed-trial.sh` 的 `set_active a` / 清 `dtbo_a` 过期写死**未改**，只在 §7 给出行号级待办 |

---

## 1. 为什么这么改（取舍写清）

### 1.1 R76：为什么按 GPT 元数据、而不是「固定 LBA 偏移」或「写回 SBLOG0 指纹」

* **不能用固定 LBA 偏移**：logfs 的容量在所有 dump 里都是 8 MiB（2048×4096），但「分区身份」若只靠
  「尾部 16 KiB 落点」等于**没有身份**——本机同时存在 8 MiB 的 `bluetooth_a/b`、`pstoreblk`（R65 就撞过这个坑，
  按容量认分区实测 0 命中，PITFALLS #585），固定 LBA 只是把撞车条件从「容量相同」换成「容量相同且同在 LUN4」，
  并没有消掉，而且换容量档就失效（AGENTS：「禁止跨容量档复用」）。故仅保留容量护栏（2–256 MiB）做量纲检查。
* **不能手写伪造 `SBLOG01`**：那会把「尾窗有没有 SBLOG」这条本来能反映 FV LinuxLoader 是否落盘的证据污染掉。
  本补丁只写尾窗**第 2 块**（`R68LOG`），第 0 块（SBLOG 环）不动。
* **GPT 名 + 类型 GUID 两条并列**：名 `logfs` 可读、类型 GUID 抗改名；任一条命中即认。两者都在
  `EFI_PARTITION_INFO_PROTOCOL.Info.Gpt` 里（`PartitionName` / `PartitionTypeGUID`）。
* **PartitionInfo 句柄与 BlockIo 句柄不是同一个怎么办**：`R68Trace` 遍历的是 **BlockIo** 句柄，
  而 `R76IsLogfs` 需要分区元数据。EDK2 的 PartitionDxe 通常把 BlockIo+PartitionInfo 装在同一分区句柄上，
  但**本树未在场核对**，所以代码做成两级：
  * ① 先 `gBS->HandleProtocol(Handle, &gEfiPartitionInfoProtocolGuid, …)`（同句柄，最省）；
  * ② 拿不到就按 device path 里 `HARDDRIVE_DEVICE_PATH.Signature`（= GPT UniquePartitionGUID）去对
    PartitionInfo 句柄——**这条正是 R64 已在真机上跑通的那条路**（`R64EspByName` 就是这么比的）。
  ⇒ 不依赖「两个协议必须同句柄」这条未证假设。
* **`SBLOG0` 留作第三级兜底**：只有 ①② 都拿不到 PartitionInfo 时才会用到；它一旦被用到，屏上 `how=sb0`
  会明确告诉你「这台机器上 PartitionInfo 路不可用」——不是静默退回旧行为。
* 已知**未证**点（上机一发就能判）：`[K] tr how=` 打出 `name`/`type` 才说明 ①② 生效；打出 `sb0` 说明
  退化回了旧判据；打出 `none` 说明连分区层都没出来（`how=none` 是新加的显式判据行——旧版在这种情况下
  一行都不打，正是这次踩的自盲）。
* `R66IsLogfs` 里「同一个分区是否被重复写」的口径没动：`m_R76Logged` 一次启动只打一行 `how=`；
  `R68Trace` 的写入 LBA 公式 `((Total - 16384) / Bs) + 1`、`R68LOG n=` 单调计数、整块重写，全部保持原样。

### 1.2 R77：为什么按 FAT 卷标、而不是继续猜 GPT 名

* **R54 的第一级（逐 SimpleFileSystem 卷 `LoadImage`）已经覆盖「任意含 `\EFI\BOOT\BOOTAA64.EFI` 的 SFS 卷」**，
  所以本次不重复做「SFS 全扫描」；缺口在**现盘 ESP 的 GPT 名不是 `eldenesp`** 且卷标是唯一稳定标识。
* 卷标判据 = 直接读分区**第 0 扇区**（`BlkIo->ReadBlocks(..., Lba=0, BlockSize)`）+ 只信
  「`0x55AA` 签名 + 卷标 11 字节右补空格」；FAT32 在 0x47、FAT12/16 在 0x2B，用
  `root_entries == 0` 分支（本机 ESP 实测 `root_entries=0`、`nfats=2`、`reserved=32`、BlockSize=4096）。
  同为 4 KiB 扇区的分区（`vendor_boot_b`）也能读：`BlockSize=4096` 已作为入参时校验（`512 ≤ Bs ≤ 4096`）。
* 命中后才 `ConnectController(该分区句柄, …, TRUE)`（R54 早已对全部 BlockIo 句柄做过一次，重复调用幂等），
  再 `FileDevicePath(该分区句柄, "\EFI\BOOT\BOOTAA64.EFI")` + `LoadImage` —— 用 BlockIo 句柄的 device path
  加载，固件按路径前缀找 SFS 卷，**不假设 SFS 一定装在同一个句柄上**。
* 命中方式与 R68 信标对齐：`[K] espf lbl=1 i=<Index>` 说明卷标命中（屏），`R68Trace(6,"espf-try")` 说明
  这一发真的走到了这一级（盘）。

---

## 2. 改了哪些文件（全部在 `uefi/` 下）

| 文件 | 动作 | 说明 |
|---|---|---|
| `uefi/mu-silicium/patches/20261226R76-logfs-gpt/0001-bdsdxe-logfs-by-gpt-partition.patch` | 新增 | 6 个 hunk：#define 区加 `m_R76LogfsType`/`m_R76Logged`；`R66IsLogfs` → `R76Logfs` 新实现；调用点传 `Handles[Index]`；循环尾 `how=none` |
| `uefi/mu-silicium/patches/20261226R77-esp-fatlabel/0001-bdsdxe-esp-by-fat-volume-label.patch` | 新增 | 2 个 hunk：新增 `m_R77Buf`/`R77LblEq`/`R77EspByLabel`（插在 R54TryEspBoot 之前）；`if (!Found)` 里加第三级调用 + `R68Trace(6,"espf-try")` |
| `uefi/mu-silicium/patches/p70-recipe.txt` | 新增 | `p70` = `p69`（84 个 patch 行）+ R76 + R77 = **86 个 patch 行** |
| `uefi/mu-silicium/patches/README.md` | 改 | 新增 §0a0（p70 世代表）+ 顶部目录数 116→118 登记 |
| `uefi/mu-silicium/scripts/uefi-r21-p7-ladder.sh` | 改 | `--gen p70` 分支（配方/构建归档名 `uefi-20261226R77-p70`/输出目录 `r21-sbstop-p70`）；`--list` 已实测可用 |
| `uefi/mu-silicium/scripts/uefi-r76r77-static-check.py` | 新增 | 主机侧静态核对（GPT dump 的 logfs type GUID、ESP 第 0 扇区卷标判据、p70 配方顺序），**可在此机直接跑** |
| `uefi/mu-silicium/scripts/uefi-r76r77-syncheck.sh` + `uefi-bdsdxe-syncheck-stub.h` | 新增 | 无源树的隔离语法检查：重建 R54→R68 的 `BdsEntry.c` 区段 → 打 R76/R77 → `clang -fsyntax-only -Wall -Wextra` |
| `uefi/versions/patches-uefi-status.tsv` | 改 | 追加 R76 / R77 两行（ACTIVE，注明「未构建/未上机」） |
| `uefi/reports/uefi-logfs-selfblind-fix-20261226.md` | 新增 | 本文件 |

> 未动：`device/`、`kernel/`、仓根；未 commit；未 stage。

---

## 3. 验证到了哪一层（逐条可复现）

| 层 | 做了什么 | 结果 |
|---|---|---|
| L1 判据事实 | 复核 `logfs-full.bin` / `logfs-tail-16k.bin` 的 `SBLOG0` / `R68LOG` / `R66STG` 命中数；复核 LUN4 GPT dump 里 logfs 的类型 GUID；复核 `esp4k.img` 的第 0 扇区 | **SBLOG0=0（整分区）**；GUID `bc0330eb-…`（28 份一致）；卷标 `ELDENESP   `@0x47、签名 `0x55AA`、BlockSize 4096、root_entries 0 |
| L2 补丁上下文 | 用 `p69` 配方里的 R54→R68 六个 BdsDxe 补丁重建 `BdsEntry.c` 的对应区段（真树里该区段就是这六个叠出来的），再 `git apply` R76/R77 | **R76 / R77 均干净应用**；重建后与作者工作副本**逐字节相同**（round-trip 已做） |
| L3 C 语法/警告 | 抽出 R76/R77 新增的 4 个函数 + R64 两个 helper，配 stub 头 `clang -fsyntax-only -std=c99 -fshort-wchar -Wall -Wextra` | **0 error / 0 实质 warning**（只有隔离编译必然的 unused-function，已用 `-Wno-unused-function` 关掉） |
| L4 真构建 | `uefi-build-variant.sh`（`build_uefi.py -d lenovo-y700g4 -t RELEASE`）→ FD → `uefi-repack-v2aligned.py` → 上机件 | **已做（2026-12-26 晚）**：`uefi-preamble70-r1.img` 67 194 880 B，sha **`5b161ca17bb4f1a53b8448c9a54b5e024661bcb4001251926d4802601e7fce0d`**；FD 内层串 `tr how=`=1、`ELDENESP`=1、`espf lbl=`=1、`espf-try`=1、`R68LOG`=3；`R76Logfs` 为静态符号不落 FV 串属正常。构建日志 `uefi/reports/artifacts/uefi-20261226R77-p70/build.log` |
| L5 上机 | 屏见 + logfs 尾窗 + ESP 哈希 | **已做（2026-12-26 晚）**：p70 一发暴露 R77 `espf ld=Not Found`（根因 FatDxe 拒小 FAT32）→ 加 R78 后 p71 一发成功：`R68LOG n=1 … s9:esp-ld-ok`、GRUB token `elden_bootmenu=grub elden_grub_token=20261226`、SSH 121 s；详见 §5.0 |

复现命令（都只读、只写 `/tmp`）：

```bash
cd ~/y700-elden
python3 uefi/mu-silicium/scripts/uefi-r76r77-static-check.py     # 期望：ok=29 fail=0
bash    uefi/mu-silicium/scripts/uefi-r76r77-syncheck.sh         # 期望：PASS
bash    uefi/mu-silicium/scripts/uefi-r21-p7-ladder.sh --gen p70 --list
```

---

## 4. 真构建（2026-12-26 晚已完成；留命令清单与踩坑）

**结果**：Mu 源树已还原到 `kernel/cache/build/uefi-woa-prep/repos/7-mu-lenovo`（`6b6ac42a` + 子模块与 p69 manifest 一致，树内 `git status` 干净）；
工具链在盘（`clang 21.1.8`、`lld-link`、`iasl`、`mono`、`~/.local/bin/stuart_build`、`edk2toolext`）。
构建命令：

```bash
cd ~/y700-elden
REPACK_BASE=$PWD/device/out/uefi-deploy-20261226/uefi-preamble69-r1.img \
  bash uefi/mu-silicium/scripts/uefi-r21-p7-ladder.sh --gen p70 --mkimg-only --rebuild
```

产出：`device/out/r21-sbstop-p70/uefi-preamble70-r1.img`（67 194 880 B，sha `5b161ca1…`）+ 同目录各 stop 档；
构建归档与 manifest 在 `uefi/reports/artifacts/uefi-20261226R77-p70/`。

**本次构建踩到并已修的 4 点（重要，复现时会再遇到）**：
1. **不要先套 `20261109-treebase-localmods.patch`**：它是 R54→R65 累计脏树快照（含 R14 等改动），套上后 p70 配方里 R14 等补丁会 apply 失败；从干净 `6b6ac42a` 直接跑配方即可。
2. **配方里的 patch 路径是旧布局**：`p70-recipe.txt` 写 `mu-silicium/patches/...`，重构后在 `uefi/mu-silicium/patches/...`；已修 `uefi-r21-p7-ladder.sh` 的 `patch)` 分支（先试 `$ROOT/$val`，不在再试 `$ROOT/uefi/$val`）。
3. **R76 补丁缺前置声明**：`R76IsLogfs()` 调用 `R64NameEq`/`R64DpPart` 早于其定义，clang C99 报 implicit declaration/conflicting types；已在 R76 补丁首个 hunk 加两行 `STATIC` 前置声明（hunk 计数 +2，后续 hunk 新行号同步 +2）。
4. **stuart 的 NuGet 依赖**：三个 NuGet 包（`mu_nasm@20016.1.1`、`mu-uncrustify-release@73.0.8`、`edk2-acpica-iasl@20230628.0.1`）因 mono 对微软新 CA 链校验失败拉不动；已用 curl 从 Azure flat2 feed 直接下载 nupkg 解到 `~/.nuget/packages/<pkg>/<ver>/<pkg>/` 缓存布局，绕过 mono TLS（`stuart_update` 随后 rc=0）。

**历史阻塞点记录（已解除）**：`uefi-build-variant.sh` 的默认源树
`$HOME/y700-elden/kernel/cache/build/uefi-woa-prep/repos/7-mu-lenovo` 曾**不存在**。

源树的出处已在历史报告里锁定（`uefi-consolidated-20261030.md`、`uefi-mu-espfirst-replay-20261121.md`、
`uefi/mu-silicium/patches/20261109R65-loader-snapshot/README.md`）：

* 仓库 = `sunflower2333/mu_wide_platforms`，提交 = **`6b6ac42a7edcdef984497efe2280db5309eb0001`**（2026-10-05，
  浅克隆单提交，`git fetch origin 6b6ac42a…` 可取），子模块 11 个（`MU_BASECORE 3609e51f…`、`Common/MU 039747f3…`
  等，清单见 `uefi/reports/artifacts/uefi-20261110R70-p69/manifest.txt` 的 `submodules=` 一行）；
* 本地树改 = `uefi/mu-silicium/patches/20261109-treebase-localmods.patch`（5 个文件，**不含** `BdsEntry.c`，
  所以不影响本次两个补丁的上下文）。

```bash
# 1) 还原源树（已执行；放在 uefi-build-variant.sh 认的路径；这一步会写 ~6 GB）
TREE=$HOME/y700-elden/kernel/cache/build/uefi-woa-prep/repos/7-mu-lenovo
git clone https://github.com/sunflower2333/mu_wide_platforms "$TREE"      # 直连慢时按历史报告走镜像
git -C "$TREE" fetch origin 6b6ac42a7edcdef984497efe2280db5309eb0001
git -C "$TREE" checkout -f 6b6ac42a7edcdef984497efe2280db5309eb0001
git -C "$TREE" submodule update --init --recursive
git -C "$TREE" apply ~/y700-elden/uefi/mu-silicium/patches/20261109-treebase-localmods.patch  # 若是「工作区脏改」快照，需人工筛选可 apply 的块

# 2) 构建 p70（从 p70-recipe.txt 重建；~5–10 min，JOBS 建议 ≤8：`uefi-build-variant.sh` 里是 build_uefi.py 自己分核）
cd ~/y700-elden
bash uefi/mu-silicium/scripts/uefi-r21-p7-ladder.sh --gen p70 --mkimg-only --rebuild
#    产出：device/out/r21-sbstop-p70/uefi-preamble70-r1.img（+ p70-*.img 各档）
#    注意：REPACK_BASE 未设时会退回「上一代 preamble 件」当 base（脚本 :199-211），
#    若要与现役 p69 件同基座，显式给：REPACK_BASE=device/out/uefi-deploy-20261226/uefi-preamble69-r1.img

# 3) 构建段校验（比不了 sha，见 PITFALLS #510）
python3 uefi/mu-silicium/scripts/uefi-fv-strings.py device/out/r21-sbstop-p70/uefi-preamble70-r1.img \
  --grep 'R76Logfs\|tr how=\|ELDENESP\|espf lbl=\|espf-try'     # 期望 5 条全命中
```

**注意**：R76/R77 的 `@@` 行号是按重建基座换算过的（R68 之后真树快照里 `#define R66_BUF_SZ` 在 873 行）；
真树上若 `git apply` 报上下文不匹配（例如树基线不是 `6b6ac42a`），先看 `build.log` 里 `failed to apply` 那一条，
**不要**用 `--ignore-whitespace` 糊过去之后再上机。

---

## 5. 上机验证步骤与判据（2026-12-26 晚已执行：p70 → p71，均 `fastboot boot` 零写盘）

### 5.0 执行结果（证据：`uefi/reports/artifacts/uefi-p70-ondevice-20261226/`、`uefi-p71-ondevice-20261226/`）

- **p70（`5b161ca1…`）一发**（active=b，`fb-boot.sh`；SSH 109 s 回 vk212）：日志/环里 `[K] tr how=name`（R76 GPT 判据生效）、`[K] espf lbl=1 i=91` 但 `[K] espf ld=Not Found i=91`、`[K] espf none`，`R67 blk=120 fs=7`（ESP 不在 7 个 SFS 里）⇒ R77 找到 FAT 卷标但 FatDxe 拒挂；退回 FV LinuxLoader 起 `boot_b` vk212（cmdline `elden_bootpath=uefi`，无 GRUB token）。
- **根因与 R78**：现盘 ESP=`device/out/uefi-bslot-20261121/esp4k.img`（sha `af97b799…`，96 MiB、FAT32、4096 B 扇区、`mkfs.fat -F 32 -S 4096`）只有 **24,496 clusters**；EDK2 `FatOpenDevice()` 在 FAT32 分支见 `MaxCluster < FAT_MAX_FAT16_CLUSTER(65525)` 直接 `EFI_VOLUME_CORRUPTED`。R78 在 `Common/MU_TIANO/FatPkg/EnhancedFatDxe/Init.c` 放开该启发式（仅保 `MaxCluster >= FAT_MIN_CLUSTER`），并加入 `p71-recipe.txt`。
- **p71（`9427e573…`）一发**（`fastboot boot`，SSH 121 s）：`R68LOG n=1 b=… bs=4096 s1:bds-in s2:r54-in s3:blk-enum s4:blk-conn s5:fs-enum s9:esp-ld-ok`；cmdline `BOOT_IMAGE=/boot/Image … elden_bootmenu=grub elden_grub_token=20261226`，`uname -r`=vk212、`boot_id=32e66c49-…`；无 `broken padding`/`no cpio`；`boot_b` sha 仍 `d7265948…`，`vendor_boot_b` sha 仍 `af97b799…`；第二发（GRUB 独立 vk213 菜单项）`R68LOG n=2 … s9:esp-ld-ok`，详见 vk213 报告。
- 当前设备已 `reboot` 回生产 vk212（ABL 直启 b 槽，无 GRUB token，`boot_id=5db8fb71-…`）。

前置纪律（沿用 `uefi-dual-boot-survey-20261225.md` §3.2/§4）：任何写盘前先只读 dump + sha；失败后**先保 logfs 再恢复设备**；
`fastboot boot` 必须 `active=b`（AGENTS 槽闸）；不要在 active=a 时 `fastboot boot`。

### 5.1 发射前（主机侧只读）

```sh
# 记录当前基线（只读；dd 必须断言 8 388 608）
ssh root@192.168.7.1 'dd if=/dev/disk/by-partlabel/logfs bs=1M status=none' > pre-logfs.bin
[ "$(stat -c%s pre-logfs.bin)" = 8388608 ] || echo SHORT-READ
sha256sum pre-logfs.bin
dd if=pre-logfs.bin bs=1 skip=$((0x7FC000)) count=$((0x4000)) status=none | sha256sum   # 期望 4fe7b59a…
```

### 5.2 一发（`recovery_b` 形态，或先做 `fastboot boot p70` 对照）

* **判据 1（自盲已修）**：回来后 `dd` logfs 尾窗，出现 `R68LOG n=<比上一发大> …`。
  * 若**只有旧值/无变化** 且屏上出现 `[K] tr how=none` ⇒ 分区层没认出 logfs（看 `how=`）；
  * 屏上 `[K] tr how=name`（或 `type`）⇒ R76 的 GPT 判据在真机生效（这就是自盲修复的正面证据）。
* **判据 2（ESP 命中现盘）**：屏上按顺序看
  `[K] esp in v=R64` → `[K] esp blk=N` → `[K] esp fs=M` → `[K] R67 blk=N fs=M`（停 10 s）→
  `[K] pi n=` / `[K] pi i=<名>` / `[K] fs i=… p=… nm=…` → `[K] espb name=0`（现盘必然 0）→
  **`[K] espf lbl=1 i=<k>` → `[K] espf ld=Success i=<k>`**（R77 命中）→ 之后应进 GRUB 菜单/内核。
  * `[K] espf none` ⇒ 一个 FAT 卷标都没命中（分区层没出来，或 ESP 卷标被改过）；
  * `[K] espb name=1` ⇒ 盘上竟然有 `eldenesp`（盘面变了，先复核 GPT 再谈别的）。
* **判据 3（盘上信标）**：`grep -a R68LOG` 里应为
  `s1:bds-in s2:r54-in s3:blk-enum s4:blk-conn s5:fs-enum s7:census s6:espf-try s9:esp-ld-ok`
  （`s7` 在 `s6` 之前是预期顺序：census 在 R64 那级之前、espf-try 在之后）。
* **判据 4（为什么没有 `s9`）**：若停在 `s6:espf-try` 且无 `s9`，说明进入 R77 但 LoadImage 失败或崩在其后；
  此时看屏上 `[K] espf ld=<Status>` 的 Status 值即可分叉（`Not Found` = 卷标对了但文件不在；`Security Violation`/
  `Load Error` = 加载器问题）。
* **判据 5（ESP 内容未被改）**：`vendor_boot_b` 整分区 sha 应仍 `af97b799…`（只读、只在 ESP loader 自己写盘时才变）。

### 5.3 明确「未上机」项（不要在报告里当成已验）

1. `PartitionInfo` 与 `BlockIo` 是否同句柄 —— 代码两级都写了，但**真机上走哪一级未知**（看 `how=` 与是否要读尾窗）。
2. `PartitionTypeGUID` 字段在本树 `PartitionInfo.h` 里是否就叫这个名字 —— 由 R64 已用 `PartitionName`/`UniquePartitionGUID`
   推断同结构体，**未在本树 grep 核对**（源树不在盘）。构建若报该字段不存在，先 `grep -n PartitionTypeGUID
   MU_BASECORE/MdePkg/Include/Protocol/PartitionInfo.h` 再改。
3. p70 是否真能把 p69 的 ESP-first 走通（`s9:esp-ld-ok`）—— 涉及 GRUB stub / `linux17:/boot` / `linux` label 等一整套
   现存问题（survey §3.2 E），**不是本补丁能保证的**。
4. `recovery_b` 形态（BCB）与 `fastboot boot`（RAM）形态的差异 —— 本补丁两形态都该生效，但只由真机判。

---

## 6. 现盘 ESP 命中判据速查（供上机时对着屏读）

| 现象 | 结论 |
|---|---|
| `[K] esp fs=M` 后 `[K] esp ld=Success i=<k>` 出现 | R54 第一级就命中了（现盘 ESP 已被 FatDxe 绑上） |
| 只有 `[K] espb name=0` 且 `[K] espf lbl=1` + `ld=Success` | R77 兜底命中（**本次补丁的正面判据**） |
| `[K] espf none` 且 `[K] fs i=… nm=…` 里没有 `vendor_boot_b` | 分区/FAT 层没绑出来（`fs=M` 太小 ⇒ 先查 `[K] R67 blk=N fs=M`） |
| `[K] espf lbl=1` 但 `[K] espf ld=Not Found` | 卷标对，但该卷上没有 `\EFI\BOOT\BOOTAA64.EFI`（ESP 内容被清/写错） |
| 整场无 `[K] tr how=` | R76 没进（BdsDxe 没跑到 stage 1，或补丁没编进去——用 `uefi-fv-strings.py` 先验镜像） |

---

## 7. 顺带评估：`uefi-flashed-trial.sh` 的过期写死（**未改**，只列待办）

实查（`uefi/mu-silicium/scripts/uefi-flashed-trial.sh`，358 行）：

| 行 | 现状 | 现盘后果 |
|---|---|---|
| 283 | `fbx set_active a`（写死 a） | 在 active=b 的盘上会把槽切回 a（单发 `--set-active` 是复合操作，AGENTS 要求谨慎） |
| 195-209 | 写 `*_a` 时自动跑 `uefi-a-slot-prepare.sh` 清 `dtbo_a`（32 MiB 全 0） | 现盘 Android a 槽**依赖原厂 `dtbo_a`** ⇒ 会打坏 Android a 槽的启动 |
| 224 | `device/scripts/trial.sh gate --slot "${PART#boot_}"` | 只对 `boot_<slot>` 命名成立；`recovery_b` 会得到 `recovery_b` 这种非 slot 串 |
| 355-356 | 回滚文案写死 `boot_a`/`vbmeta_a` 与对应备份件 | 与 `--part recovery_b` 不符 |
| 151-152 | 前置 sha 只采 `boot_a/boot_b/vbmeta_a/vbmeta_b` | 不采 `recovery_b`/`vendor_boot_b`（本轮要看的两个分区） |

结论：**现盘不可原样跑**（`--part recovery_b --skip-a-slot-prep --no-reboot` 也仍会在 283 行 `set_active a`）。
要复用它的「pre/post 8 MiB logfs + O_DIRECT sha 门 + 短读重试 3 次」逻辑，需要把它改成
「`--slot b|a`（默认从 `qbootctl -a`/槽属性读）+ `--part` 任意 + a-slot-prep 只在 `--slot a` 且 `--part` 属 a 槽时跑 +
回滚文案按 `--part` 生成」—— 属**另一个改动**（涉及写盘脚本，需要独立验证与用户批准），本报告只登记，**未动一行**。

另：`uefi/mu-silicium/scripts/esp-install-grub.sh` / `esp-apply.sh` / `esp-put-loader.sh` 的
`/dev/sda18`、`eldenesp`、`LUN=0` 默认值同样过期（survey §3.2 已记），本轮**未改**。

---

## 8. 证据索引

* 自盲事实：`device/out/uefi-deploy-20261226/logfs-full.bin`（sha `10798664…`，8 388 608 B）、
  `logfs-tail-16k.bin`（sha `4fe7b59a…`，16 384 B 全 0）、`13-logfs-check.txt`（`logfs -> ../../sde68`）；
  取证报告 `device/reports/device-d1-ondevice-20261226.md`。
* logfs 类型 GUID：`device/backup/official-rom-15.10.259/gpt_main4.bin`、
  `device/backup/HA2EXB0E-16+512/activeb-gpt-20261226/gpt4-primary.bin`（12-26 现态）等 28 份 LUN4 GPT dump。
* ESP 卷标判据：`device/out/uefi-bslot-20261121/esp4k.img`（sha `af97b799…`，100 663 296 B）。
* 旧判据源码：`uefi/mu-silicium/patches/20261109R66-beacon2/0001-bdsdxe-raw-sector-beacon-v2.patch`（`R66IsLogfs`）、
  `20261110R68-trace/0001-bdsdxe-beacon-v3-trace-and-stage-fix.patch`、`20261109R64-pidicensus/…`（`R64EspByName`）、
  `20261108R54-espfirst/…`（SFS 首扫）。
* 源树/基线：`uefi/reports/artifacts/uefi-20261110R70-p69/manifest.txt`（`repo_head=6b6ac42a…` + 子模块表）、
  `uefi/mu-silicium/patches/20261109R65-loader-snapshot/README.md`（基线声明与复现命令）、
  `uefi/archive/20261219-reports-old/uefi-mu-espfirst-replay-20261121.md`（`mu_wide_platforms@6b6ac42a` 取证）。
* 盘面/槽/BCB 口径：`uefi/reports/uefi-dual-boot-survey-20261225.md`（§2.2/§3.1/§3.2/§4）。
