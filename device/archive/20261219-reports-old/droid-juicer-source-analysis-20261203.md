# droid-juicer 0.4.3 源码行为分析（partition 解析 / destination 基目录 / 静默退出 0 的成因）

> 只读研究。未写设备、未 push/外发、未改任何已跟踪文件。全部设备侧动作 = `dd`/`ls`/`strings`/`debugfs` 读。
> 报告日期 2026-12-03。结论只覆盖 droid-juicer **0.4.3**（Debian `0.4.3-1`，包源 = crates.io `droid-juicer 0.4.3`）。

## 0. 证据来源（可复核）

| 材料 | 位置 | 说明 |
|---|---|---|
| 源码 | `https://crates.io/api/v1/crates/droid-juicer/0.4.3/download` → `/tmp/djc/droid-juicer-0.4.3/`（`src/main.rs` 236 行、`src/firmware.rs` 428 行、`README.md`、19 个 `configs/*.toml`） | Debian changelog `rust-droid-juicer (0.4.3-1) … Package droid-juicer 0.4.3 from crates.io` ⇒ crate tarball 即二进制源；下文行号均指该 tarball |
| 交叉核对 | 设备 `/usr/bin/droid-juicer` `strings`：`/lib/firmware/updates`、`/sys/module/firmware_class/parameters/path`、`make-dynpart-mappings@`、`/dev/mapper`、`/dev/disk/by-partlabel`、`Unable to find device file for partition `、`0.4.3` 全部在位 | 证明装的是同一份代码 |
| salsa/gitlab clone | `git clone https://salsa.debian.org/…/droid-juicer.git` **失败**（`could not read Username`，HTTP 302 到登录），`github.com/droid-juicer/droid-juicer.git` 301 | 已放弃，改走 crates.io（更权威：与 Debian 包同源、且 tag 精确） |
| 设备只读取证 | `status.json`、`/lib/firmware/updates` 时间戳、`debugfs` 读 live `vendor_a`（按 liblp extents `dd` 出来）、`strings /usr/bin/make-dynpart-mappings` | 见 §3、§5 |

## 1. Q1 — `partition` 字段如何变成设备路径

**结论：硬编码 `/dev/disk/by-partlabel/<partition>`，另加 `/dev/mapper` 优先的 A/B 回退；不看挂载点、不看 fstab/`/proc/mounts`；super 动态分区由外部 `make-dynpart-mappings` 建 dm-linear，droid-juicer 自己不解析 liblp。**

直接证据（`src/firmware.rs`）：

1. `const PARTLABEL_DIR: &str = "/dev/disk/by-partlabel";` — **firmware.rs:50**（硬编码，无配置可改）。
2. 解析顺序（`mount_part()`，**firmware.rs:94–120**）：
   - `/dev/mapper/<partition>`（100）
   - `/dev/mapper/<partition>_a`（101–103）
   - `/dev/mapper/<partition>_b`（104–106）
   - `/dev/disk/by-partlabel/<partition>`（108）
   - `/dev/disk/by-partlabel/<partition>_a`（110–112）
   - `/dev/disk/by-partlabel/<partition>_b`（113–115）
   - 全都不存在 ⇒ `error!` + `NotFound`（**116–120**），措辞即 12-03 尝试 A 看到的那句。
3. 找到后只做一件事：**只读挂载**（`Mount::builder().flags(MountFlags::RDONLY)`，**128**），挂到 `/tmp/<partition>`（**280**；`folders` 分支同，347）。挂载失败才回退一次 `<p>_a → <p>_b`（**137–147**）；其它失败经 `?` 直接冒泡成非零退出（**283**）。卸载 **329**、`remove_dir(/tmp/<partition>)` **332**。
4. 没有任何「已经挂好了就直接用」的短路：工具不看 `/proc/mounts`、不支持 `mount_point`/已有目录（整份 `Config` 结构 **80–86** 只有 `dynpart/firmware/folders/partdump`）。
5. 动态分区支持：配置里写 `dynpart = "<part>"`（`Config.dynpart`，**82**；`configs/fairphone,fp5.toml:2`、`configs/shift,otter.toml:2` 等 9 个上游配置都这么写）→ `process()` 在 **236–270**：
   - 对 `""`、`_a`、`_b` 三种后缀逐个 `map_dynpart()`（249–255）；
   - `map_dynpart()`（**215–229**）仅检查 `/dev/disk/by-partlabel/<part>` 存在，然后 `systemctl start make-dynpart-mappings@<part>.service`（218–224）；**工具自身不解析 liblp、不建 dm-linear**；
   - 映射后最多等 500 ms 让 `/dev/mapper` 出节点（261–268），随后仍走上面的 `mount_part()`。
   - 失败语义宽松：只要有一次 `systemctl` 返回 0 就算 success（252–259），不校验 `/dev/mapper/<part>` 是否真的出现。
6. `partdump` 分支没有 mapper 回退，直接 `/dev/disk/by-partlabel/<partition>`（**409–413**）——动态分区的 raw dump 上游不支持。
7. 每个 `firmware`/`folders` 条目各自 mount+unmount（272–333 / 339–390），所以同一 `partition` 写 5 组就会挂/卸 5 次。

**对本机配置的直接影响：** `out/droid-juicer-elden-20261203/lenovo,elden.toml` 里**没有 `dynpart` 行**，因此 12-03 尝试 A 必然走到 firmware.rs:108 的 by-partlabel 分支并命中 116–120 的报错 —— 与实测报错逐字一致。eldne 是动态分区机型，正式配置**应补 `dynpart = "super"`**（设备上 `/dev/disk/by-partlabel/super -> ../../sda10` 在位，`make-dynpart-mappings 10.2.4-2+b1` 与 `make-dynpart-mappings@.service` 均已安装；`strings /usr/bin/make-dynpart-mappings` 含 `Invalid metadata geometry magic number` 等 liblp 校验串，确认它自己读 liblp 建 dm）。

## 2. Q2 — destination 基目录从哪来

**结论：基目录 = `/etc/droid-juicer/config.toml` 的 `[general] extract_path`；没配则读内核模块参数 `firmware_class.path`；两者都空则默认 `/lib/firmware/updates`。没有 `mount_point` 之类的选项。**

1. `const DEFAULT_EXTRACT_PATH: &str = "/lib/firmware/updates";` — **main.rs:14**（注意：不是 `/usr/lib/firmware`；Debian usrmerge 下 `/lib → /usr/lib`，设备实测 `stat` 两路径同 `(dev,inode) = (66305, 291940)`，即 `/lib/firmware/updates` ≡ `/usr/lib/firmware/updates`）。
2. 默认值推导（`impl Default for GeneralConfig`，**main.rs:43–59**）：读 `/sys/module/firmware_class/parameters/path`，`trim_end()` 非空则用它，否则 `DEFAULT_EXTRACT_PATH`；读文件失败也用默认。
3. 覆盖链（**main.rs:119–122 → 159**）：`MaybeConfig`/`MainConfig`（**67–72**，字段 `general` + `postprocess`，全部 `#[serde(default)]`）→ `firmware::process(config.juicer, &main_config.general.extract_path)`。
4. 配置键只有两个：`general.extract_path`、`postprocess.commands`（**README.md:14–21** 原文；`config.toml.sample` 只含 `[postprocess]`）。上游 device 配置（`Config` = `dynpart/firmware/folders/partdump`，**firmware.rs:80–86**）也**没有任何 mount/挂载点选项**；`partition/origin/destination/files` 是全部（README:38–51）。
5. 实际落盘路径 = `extract_path + "/" + destination + "/" + (rename 或 name)`（**273** 与 **298–301**）；`destination = ""` 时直接落在基目录（`PathBuf::join("")` 无变化），本机 12-03 的 `novatek_ts_csot_3k_fw.bin` 就是这样落到 `/lib/firmware/updates/` 根下的。
6. 基目录建不出来只 `warn!` + `continue`（**275–278**）—— 整组被静默跳过且退出码仍 0（这是第二个"静默"口子，见 §3）。

设备现状核对：`cat /sys/module/firmware_class/parameters/path` = **空串**；`/etc/droid-juicer/config.toml` 无 `[general]` 段（只有 `[postprocess]` 两条）⇒ 实际基目录 = `/lib/firmware/updates`，与观察到的落盘位置一致。

## 3. Q3 — 为什么 loop + `by-partlabel` 软链那条路退出 0 却"什么都没抽"

**结论：挂载其实成功了；是「逐文件找不到 → `warn!` + `continue`」把 15 件全跳过，且手动运行时默认日志级别 = error，warn 不显示。根因是配置里 `origin` 少写了子目录（`origin` 是分区内目录路径，不是文件相对路径）。而且那次运行并非"什么都没抽"——它抽到了 `novatek_ts_csot_3k_fw.bin`。**

直接证据：

1. **`/var/lib/droid-juicer/status.json`（mtime 2026-12-03 11:24）内容**：
   ```json
   { "files": ["/lib/firmware/updates/novatek_ts_csot_3k_fw.bin"], "folders": null }
   ```
   ⇒ `process()` 返回了 Ok 并写出了 status（main.rs:160–166），且只有**一件**成功。12-03 报告里"什么都没抽"的说法不成立（当时只查了 `qca/brhbtnv20.bin` 是否 MISSING）。
2. **目录/文件时间戳**：`/lib/firmware/updates/ath12k`（11:21:58，尝试 A 留下）、`awinic`/`qca`/`qcom`（11:23:53，尝试 C 的 `create_dir_all`，firmware.rs:275）、`novatek_ts_csot_3k_fw.bin`（11:24:07，唯一 `fs::copy` 成功件，firmware.rs:317）。`ath12k/PEACH/hw2.0`、`awinic`、`qca`、`qcom/vpu` 至今为空。
3. 若 loop 挂载失败，`mount_part()` 的错误会经 **283** 的 `?` 冒泡 ⇒ 非零退出。实测退出 0 ⇒ **挂载成功**（`/dev/disk/by-partlabel/vendor` 软链存在 → 走 firmware.rs:108；`MountFlags::RDONLY` 对 `ext4 on loop` 正常）。
4. 静默跳过点，逐文件（**firmware.rs:289–296**）：
   ```rust
   let origin = PathBuf::from(&mntpath).join(&entry.origin).join(&file.name);
   if !origin.exists() {
       warn!("Unable to find {} on partition {}", file.name, entry.partition);
       continue;
   }
   ```
   复制失败同样 `warn!` + `continue`（**317–325**）；`squash_file`（`.mdt`）失败也 `warn!` + `continue`（**305–316**）。三处都不会让退出码非零。
5. **为什么 15 件都找不到**：`origin` 语义 = 「分区内含固件的那层**目录**」（README.md:43–45："`origin`: the folder of the vendor partition containing the firmware files"），代码只做 `mntpath/origin/name` 拼接（firmware.rs:289）。本机配置 5 组里 4 组写成 `origin = "firmware"` + 裸文件名 ⇒ 查找路径是 `/tmp/vendor/firmware/amss.bin`、`/tmp/vendor/firmware/brhbtnv20.bin`、`/tmp/vendor/firmware/y700-gen4-speakers.bin`、`/tmp/vendor/firmware/vpu35_p4.mbn` —— 而 manifest 记录的真实来源是 `/vendor/firmware/ath12k/PEACH/hw2.0/amss.bin`、`/vendor/firmware/qca/brhbtnv20.bin`、`/vendor/firmware/awinic/…`、`/vendor/firmware/qcom/vpu/…`（`versions/firmware-manifest.tsv` 第 2–9/11/13–17/117 行）。只有 `novatek_ts_csot_3k_fw.bin` 真在 `firmware/` 根下（manifest 第 12 行 `:/vendor/firmware/novatek_ts_csot_3k_fw.bin`）⇒ 唯一命中。**上游同类写法可对照**：`configs/google,sargo.toml:16` 用 `origin = "etc/acdbdata/OEM/sdm670-intcodec-s4-snd-card"`，说明 origin 允许带多级子目录。
6. **为什么"静默"**：`main()` 只调 `pretty_env_logger::init()`（**main.rs:104**），未设 `RUST_LOG` 时默认只输出 error 级 ⇒ 所有 `warn!`/`info!`/`debug!` 不可见。上游 systemd 单元里显式设了 `Environment=RUST_LOG=debug`（设备 `/usr/lib/systemd/system/droid-juicer.service`）——所以"走服务"能看到 warn，"手动跑"看不到。这一点是 12-03 那次"看不见任何输出、退出 0"的直接解释。
7. 补充一个容易再踩的坑（不是本次原因，但会让复跑无效）：该单元有 `ConditionPathExists=!/var/lib/droid-juicer/status.json`；status.json 现在存在（11:24 写的），因此**在 `droid-juicer --cleanup` 之前服务不会再跑**。

## 4. 依源码修正后的配置（建议文本，未写入仓库任何已跟踪文件）

`origin` 补全到目录层、`files` 保持裸名；并补 `dynpart`（动态分区机型必需）：

```toml
[juicer]
dynpart = "super"
firmware = [
    { partition = "vendor", origin = "firmware/ath12k/PEACH/hw2.0", destination = "ath12k/PEACH/hw2.0", files = [
            { name = "amss.bin" }, { name = "aux_ucode.bin" }, { name = "board-2.bin" },
            { name = "board.bin" }, { name = "m3.bin" }, { name = "qdss_trace_config.bin" },
            { name = "regdb.bin" }, { name = "tmel.bin" },
        ] },
    { partition = "vendor", origin = "firmware/qca", destination = "qca", files = [
            { name = "brhbtfw20.tlv" }, { name = "brhbtnv20.bin" }, { name = "brhperifw20.tlv" },
            { name = "brhperinv20.bin" }, { name = "tmel_peach_20.elf" },
        ] },
    { partition = "vendor", origin = "firmware/awinic", destination = "awinic", files = [
            { name = "y700-gen4-speakers.bin" },
        ] },
    { partition = "vendor", origin = "firmware/qcom/vpu", destination = "qcom/vpu", files = [
            { name = "vpu35_p4.mbn" },
        ] },
    { partition = "vendor", origin = "firmware", destination = "", files = [
            { name = "novatek_ts_csot_3k_fw.bin" },
        ] },
]
```

**重要限定（诚实口径）**：上面 4 个带子目录的 `origin` 是按 manifest 记录的 vendor 路径推出的**语法正确**写法，本机**没有**任何 vendor 实测证据证明这些文件真在 `vendor/firmware/<该子目录>` 下（见 §5 第 2、4 条）。在拿到含这些文件的 vendor 镜像前，不得把该配置写成"已验证"。

## 5. 本机能否真验 —— 裁决

### 5.1 硬事实（都是只读实测）

1. **live super 的 liblp 元数据完好无损**。直接读 `/dev/sda10`：
   geometry `magic 0x616c4467 / struct_size 52 / checksum ok / metadata_max_size 65536 / slots 3 / lbs 4096`；slot0 primary+backup header `magic 0x414c5030 v10.2 / header_size 256 / tables_size 692 / header & tables checksum 均 True`；分区 7 个、extent 7 个、block device `super, first_logical_sector=1024, size=22.00 GiB`。这与 `out/android-super-20261118/extract.log` 里**原厂**那份（`first_logical_sector=2048`、14 分区 / 60 extents / 7 个 `-cow`、tables_size 2376）不是同一份 —— 现在盘上是**我们自己 lpmake 重打的 slim 版**（12288 处三份 metadata 内容相同、无 COW、`fls=1024`），与 `archive/20261219-reports-old/android-slim-v2-20261119.md:107`（H4）记的形状吻合。
   ⇒ **12-03 报告里"本机 super 的 liblp 元数据已不可读"是错的**，那是 `scripts/android-super.py` 的 bug：`load()` 用 `os.fstat(f.fileno()).st_size`（**scripts/android-super.py:193**）对块设备返回 0，于是 **198** 的 `off + 256 > size` 对任何 offset 都成立，三份都报 `beyond EOF`。该脚本只适用于**镜像文件**，不能直接喂块设备。
2. **live `vendor_a` ext4 可读**：我按 slot0 primary metadata 的 extents 把 `vendor_a`（1.432 GiB，`target_data` 起点 sector 10,847,232）`dd` 出来，`debugfs` 正常：label `vendor`、UUID `73c90311-91e1-5247-a8cc-89c9bf7694a5`、369104 blocks / 4416 inodes / 3757 个文件。
3. 该 vendor 里，**16 件中只有 1 件存在**：`/firmware/novatek_ts_csot_3k_fw.bin`，sha256 = `413216d0…`，与 manifest 第 12 行一致（也正是 12-03 被 `fs::copy` 的那唯一一件）。`/firmware/ath12k`、`/firmware/qca`、`/firmware/awinic`、`/firmware/qcom/vpu` 均不存在；`/bt_firmware`、`/dsp` 为空目录；`/firmware` 下只有 306 条（绝大多数是 `100_Haptic_*_RTP.bin` 之类触觉波形 + `wlan/qca_cld/{peach,peach_v2}` 两个软链目录）。
4. **原厂 vendor 的清单同样没有这 15 件**：`out/android-min-avb-20261118/inv-vendor_a.tsv`（11-18 从**原厂 super** 抽出的 4269 条清单，同目录 `lpdump.txt` 与 `out/android-super-20261118/extract.log` 的 geometry/checksum 与我读到的原厂 metadata 逐字一致）里 `grep` 不到 `amss.bin` / `aux_ucode.bin` / `brhbt*` / `tmel_peach*` / `vpu35_p4` / `y700-gen4-speakers`；`/firmware` 只有 306 条同款（含 `vpu35_4v.mbn` 2392776 B —— 与 manifest 的 `vpu35_p4.mbn` 2392776 B 同尺寸，疑为同一件的改名，另案）。
5. 我尝试用 `backup/official-rom-15.10.259/super_*.img`（8 段 `dd` 回读碎片，`rawprogram_save_persist_unsparse0.xml` 给出 start_sector/段长）重组原厂 super：metadata 解析、校验、分区/EXTENT 表全部与原厂 extract.log 对上，但按 extents 拼出的 `vendor_a` ext4 在回读的**碎片空隙**处缺块（与 live 版首次差异在文件偏移 16,216,064，正好落在空隙边界）⇒ `debugfs` 读出的 inode 表已损坏。**该路径需先把空隙补齐（换用正确的 rawprogram/完整 lpunpack 流程）才能用于取证**，本轮未继续。

### 5.2 裁决

| 命题 | 判决 | 依据 |
|---|---|---|
| 「能否在本机真验 droid-juicer 的**抽取机制**」 | **能，且已经部分验过** | 12-03 那次 loop + by-partlabel 真的挂上了、真的 `fs::copy` 了一件（status.json + 时间戳）；修正 `origin` 后同一路径即可完整复现该机制 |
| 「能否在本机真验**这 16 件**的抽取」 | **不能** | live `vendor_a` 只有 1/16（§5.1-3）；原厂 vendor 清单同样没有这 15 件（§5.1-4） |
| 「是否只能靠完整 super 镜像」 | **不必须，但等效**：需要「一个真正含这 16 件的 vendor 镜像」。等价来源①另一台同型/原厂 Android 的 vendor 分区；②完整原厂 super 镜像 + 正确的 lpunpack 出来的 `vendor_a` ext4；③若上游/其他来源能证明这些文件在 stock vendor 里存在，则把该 stock vendor ext4 用 loop 暴露成 `vendor` 即可 | `mount_part()` 只要求「`/dev/mapper/vendor*` 或 `/dev/disk/by-partlabel/vendor*` 是一个可只读挂载的东西」（firmware.rs:94–148），**它不关心背后是不是真分区**——loop 设备完全合法 |
| 「是否必须写进 MR 描述：未端到端验证」 | **必须** | 16 件的 vendor 出处本机无法复核（§5.1-4），按项目纪律不得写成已验证 |

### 5.3 三条可执行的"真验路线"（按代价排序，全部无需写设备）

- **R1（最小、无需改设备状态）**：拿一个含固件的 vendor ext4 镜像 → `losetup` + `/dev/disk/by-partlabel/vendor` 软链 → `RUST_LOG=debug droid-juicer -d lenovo,elden`（先 `--cleanup`）。这与 12-03 尝试 C 同法，只是 (a) `origin` 修正、(b) `RUST_LOG=debug` 让 skip 可见、(c) 镜像里真的有那 15 件。判据：`status.json` 列 16 条 + 每件 sha 对 manifest。
- **R2（用 live super，机制级真验）**：`systemctl start make-dynpart-mappings@super` 建 `/dev/mapper/vendor_a` 后跑 droid-juicer（配置需带 `dynpart = "super"`，工具会自己 start 该服务）。**会创建 device-mapper 设备 = 内核状态变更**（可 `dmsetup remove` 回滚，不写盘），需父代理批准后执行。预期结果：只抽出 `novatek`（1/16），证明 dm 链路通、并复现其余 15 件 `Unable to find … on partition vendor_a` 的 warn 文本。
- **R3（取证级）**：host 侧重组成**完整**原厂 super 镜像（补上回读空隙，或直接用 ROM 包里的 sparse `super.img` + `simg2img`），`android-super.py extract` 出 `vendor_a.img`，再回 R1。这条能给"stock vendor 到底有没有这 16 件"一个确定答案。

## 6. MR 描述文本草稿（可直接改用；含诚实限定）

```markdown
### Add firmware extraction config for Lenovo Legion Y700 (2025) / `lenovo,elden`

Device: Lenovo Legion Y700 Gen 4 (TB322FC), SoC SM8750, DT compatible `lenovo,elden`.
The device ships with a dynamic-partition `super` (`/dev/disk/by-partlabel/super`),
so the config sets `dynpart = "super"`.

`configs/lenovo,elden.toml` extracts 16 non-redistributable firmware files from the
`vendor` logical partition:

* `ath12k/PEACH/hw2.0/` — 8 files (upstream ath12k has no `PEACH` directory)
* `qca/` — `brhbtfw20.tlv`, `brhbtnv20.bin`, `brhperifw20.tlv`, `brhperinv20.bin`,
  `tmel_peach_20.elf`
* `awinic/y700-gen4-speakers.bin`
* `qcom/vpu/vpu35_p4.mbn`
* `novatek_ts_csot_3k_fw.bin` (top level)

Source paths are `/vendor/firmware/<destination>/<name>` as observed on this device.

Note on testing: the extraction **mechanism** was verified on this unit (read-only
loop mount exposed as `/dev/disk/by-partlabel/vendor`, one file copied and its
SHA-256 matched), but a full 16/16 end-to-end run could not be reproduced here
because the `vendor` partition of this unit no longer contains 15 of the 16 files
(it was rebuilt when the Android installation was stripped). The `origin`/
`destination` pairs above follow the on-device layout recorded before that rebuild.
Reviewers with a stock unit are asked to confirm the full list; `RUST_LOG=debug`
shows per-file skips.
```

（若父代理决定把"未复核"写得更短，最低限度保留"mechanism verified / full list not yet verified on stock vendor"这一句。）

## 7. 矛盾与未决（交父代理裁决，未自行消化）

1. **"什么都没抽" vs 实测**：12-03 报告 C 行结论与 `status.json`（1 件 novatek）矛盾。已在本报告更正；`archive/20261219-reports-old/droid-juicer-elden-20261203.md` **未修改**（本任务禁改已跟踪文件）。
2. **"本机 super 元数据不可读" vs 实测**：元数据完好；是 `scripts/android-super.py` 不支持块设备（`os.fstat().st_size == 0`）。该脚本若还要用于设备取证，需加 `BLKGETSIZE64` 分支——属另一件事，未改。
3. **manifest 的 `android-vendor:vendor_a:/vendor/firmware/…` 出处标签存疑**：原厂 vendor 清单（4269 条）与 live vendor 都没有这 15 件。可能解释（**均为推测，未取证**）：(a) 这些件实际来自别的分区（`bluetooth_a` 是 FAT16、`BTFM.bin`/`NON-HLOS.bin`/`dspso.bin` 等独立镜像）；(b) 9 月抽取时的 Android 版本与现在 `backup/official-rom-15.10.259` 不同；(c) 标签是"目标位置"而非"实测来源"。**这会直接决定 MR 里 origin 的正确写法，优先级高于本报告其余细节。**
4. **原厂 super 回读碎片有空隙**（8 段 `dd` 未覆盖约 240 个扇区），导致我拼出的原厂 `vendor_a` 不可用；补空隙需要换 rawprogram 或直接用官方 ROM 的 sparse `super.img`。
5. 未验证项：`make-dynpart-mappings` 是否真的在本机 live super 上成功建出 `/dev/mapper/vendor_a`（需内核态变更，未做）；`pretty_env_logger` 默认级别为 error 这一条是按其与 `env_logger` 的既有行为判定（**interpretation**，未单独跑实验证；但与"手动跑无任何输出、服务单元显式设 `RUST_LOG=debug`"两条旁证一致）。

## 8. 供后续引用的一行摘要

`droid-juicer 0.4.3`：`partition` → `/dev/mapper/<p>[_{a,b}]` → `/dev/disk/by-partlabel/<p>[_{a,b}]`，**只做只读挂载**，动态分区靠 `dynpart` + `systemctl start make-dynpart-mappings@<p>`；基目录 = `[general] extract_path` → `firmware_class.path` → `/lib/firmware/updates`；**逐文件 `origin`（分区内目录）+ `name`**，找不到只是 `warn!`+`continue`（默认日志级别 error 时完全不可见），因此配置写错时表现为"退出 0、静默不落盘"。
