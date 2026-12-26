# droid-juicer !46（`configs/lenovo,elden.toml`）上游源码语义与设备读数核对（2026-12-26）

> 任务：纯离线调研。**未写设备、未联网、未外发/push/评论、未改任何已跟踪文件**；只新建本报告。
> 对象：`mobian1/droid-juicer` MR `!46` 的 `configs/lenovo,elden.toml`，仓内同一份 =
> `distro/mobian/droid-juicer-elden-20261203/lenovo,elden.toml`（与 MR head `b8795b9c` 逐字节相同，见 §1）。
> 设备侧不可上机：无 `droid-juicer` 二进制/包/配置目录且 unit masked（`device/reports/device-tests-atl-gtk-misc-20261226.md` §4）。
> 本轮设备事实只引用既有只读读数（`device/reports/artifacts/device-tests-atl-gtk-misc-20261226/{11,12,13}-*.txt`、`device-tests-atl-gtk-misc-20261226.md` §4）。

## 0. 数字结论

1. **配置与 MR 一致**：本地 `lenovo,elden.toml` 95 行 = MR `!46` head `b8795b9ce227c9c90d0d63f885d29b565ece3e93` 的 diff 重建结果（逐行相等；`/tmp/lane_b/juicer-46-changes.json`）。MR 状态 `opened` / `mergeable` / `has_conflicts=false` / `user_notes_count=1` / `updated_at=2026-12-03T13:57:37Z`（`/tmp/lane_b/juicer-46-mr.json`，2026-12-26 09:22 现查；`upstream/versions/upstream-watch.tsv:17` 同一行）。
2. **结构**：`[juicer]` 键 = `dynpart / firmware / folders`（TOML 解析通过；**9 组 / 20 件 firmware + 2 组 / 2 项目录**；`rename` 含 `/` = 0；`.mdt` 条目 = 0）。
3. **`dynpart = "super"` + by-partlabel 缺 `vendor_a/b`：上游支持，配置写法成立**。上游 0.4.3 `mount_part()` 先试 `/dev/mapper/<p>{,_a,_b}` 再试 `/dev/disk/by-partlabel/<p>{,_a,_b}`（`src/firmware.rs:94-120`）；`dynpart` 走 `systemctl start make-dynpart-mappings@<p>.service`（`firmware.rs:215-229,236-270`）。本机 `super` 的 liblp 元数据里逻辑分区名是 `vendor_a`（`device/out/android-super-20261118/lpdump.txt:27-40`），映射后 `/dev/mapper/vendor_a` 命中 `firmware.rs:101-103`，**不需要 by-partlabel 有 `vendor_a/b`**。
4. **源路径与本地原厂/实机采集件逐项对上**：19 件 firmware 源文件全部在 `device/backup/fw/{vendor,modem,bluetooth}`；`vendor:/etc/sensors/sns_reg_config` 与 `vendor:/etc/sensors/config/` 在原厂 `vendor_a` 清单 `device/out/android-min-avb-20261118/inv-vendor_a.tsv:2736,2732`（139 个 json：`3192+`）；`persist:/sensors/registry/registry` 在同型机 `device/backup/HA2EXB0E-16+512/unique/part-persist.bin`（debugfs 只读：`/sensors/registry/registry/` 真实存在）⇒ **20 件源 + 2 目录源全部有本地证据，无源路径臆测**。
5. **发现 1 个实错字段（P1）**：GPU `gen80000_{gmu.bin,sqe.fw,aqe.fw}` 的 `destination = "qcom/sm8750"` **错**，应为 `destination = "qcom"`（只有 `gen80000_zap.mbn` 因板级 DT `firmware-name` 才落 `qcom/sm8750`）。上游内核 `adreno_request_fw()` 只请求 `qcom/<name>` 或裸 `<name>`（`adreno_gpu.c:546,560,576`），`a8xx_catalog.c:1409-1411` 的固定名是 `gen80000_sqe.fw`/`gen80000_gmu.bin`/`gen80000_aqe.fw`；设备 dmesg 实证 `loaded qcom/gen80000_{sqe.fw,gmu.bin,aqe.fw} from new location`。**若维持现状合入，纯 droid-juicer 装机（无板级固件包）的 GPU GMU/SQE/AQE 起不来。**
6. **结论（是否重推上游）**：**不是「已无风险」**。MR 仍 `opened`、尚未合并；应经用户批准后把第 5 条的修正（可直接拆成两条 GPU 目的组）用 `push --force-with-lease` 更新既有 `configs/lenovo-elden` 分支（**不新开 MR**），MR 描述/note 保持现口径即可。另 2 项非阻塞项见 §4（`folders` 落点语义待真跑复核；传感器目标路径在本机当前 Denial 上已漂到 `/var/lib/hrpcd-root`）。

## 1. 证据基线与「离线」限定

| 项 | 内容 |
|---|---|
| 被审配置 | `distro/mobian/droid-juicer-elden-20261203/lenovo,elden.toml`（= `device/out/gitlab-20261208-r54` 同源 MR `!46` head `b8795b9c`） |
| 上游源码基线 | `droid-juicer` **0.4.3**（Debian 包源 / crates.io `droid-juicer 0.4.3`）。本轮**未联网**；`src/firmware.rs`/`src/main.rs` 行号沿用仓内 2026-12-03 的源码分析报告（当时从 crates.io 0.4.3 取源、与 Debian 二进制 `strings` 交叉核对）：`device/archive/20261219-reports-old/droid-juicer-source-analysis-20261203.md`；`outbound-review-20261203.md:164` 复核过 `Config` 结构（`firmware.rs:79-86`）。**本轮未重新下载 crate 复核行号**，故行号属「仓内已有据」而非本轮复读。 |
| 内核实证 | `/tmp/linux-master/drivers/...`（宿主既有源码树，只读）：`adreno_gpu.c:546,560,576`、`a8xx_catalog.c:1409-1411`、`iris_platform_vpu3x.c:50`、`ath12k/hw.h:92-99`、`btqca.c:738-746,785`；设备 dmesg 摘录 `kernel/build/archive/20261219-reports-old/hw-capability-firmware-20261127.md:85-87`。 |
| 设备只读读数 | `device/reports/device-tests-atl-gtk-misc-20261226.md` §4；`device/reports/artifacts/device-tests-atl-gtk-misc-20261226/11-probe-gtk-dj.txt`、`12-probe-partlabels.txt`、`13-probe-dj-outputs-tmpclean.txt`（2026-12-26 04:0xZ）。 |
| 原厂/备份证据 | `device/out/android-min-avb-20261118/inv-vendor_a.tsv`（原厂 `vendor_a` 4269 条清单）、`device/out/android-super-20261118/lpdump.txt`、`device/backup/fw/{vendor,modem,bluetooth}`、`device/out/vendor-extract-20261127/`（官方 ROM `vendor_a` 抽出的 `/etc/sensors`）、`device/backup/HA2EXB0E-16+512/unique/part-persist.bin`（同型机 persist 备份）。 |
| MR 状态 | `upstream/versions/upstream-watch.tsv:17`；`/tmp/lane_b/juicer-46-{mr,changes,notes,commits,approvals,pipelines,closes}.json`（2026-12-26 09:22 落盘）。 |

## 2. 字段级核对：!46 配置 ↔ 上游 droid-juicer 0.4.3 语义

| 配置字段/写法 | 上游语义（`droid-juicer` 0.4.3） | 判定 |
|---|---|---|
| 文件名 `lenovo,elden.toml` | main 按 `/proc/device-tree/compatible` 逐条找 `/usr/share/droid-juicer/configs/<compatible>.toml`（`main.rs:75-91`，配置目录 `main.rs:17`）；设备 DT 首项 `lenovo,elden` | ✅ 一致 |
| 顶层仅 `[juicer]`，键 `dynpart/firmware/folders` | `Config { dynpart, firmware, folders, partdump }`（`firmware.rs:80-86`；`outbound-review-20261203.md:164` 原文） | ✅ 一致 |
| `dynpart = "super"` | `Config.dynpart`（`firmware.rs:82`）；`process()` 在 `236-270` 对 `""`、`_a`、`_b` 后缀逐个 `map_dynpart()`（`249-255`）；`map_dynpart()`（`215-229`）检查 `/dev/disk/by-partlabel/<part>` 存在后 `systemctl start make-dynpart-mappings@<part>.service`（`218-224`）；之后最多等 500 ms 出 `/dev/mapper` 节点（`261-268`）；9 个上游 config 有 `dynpart` 先例（`fairphone,fp5.toml:2`、`shift,otter.toml:2` 等） | ✅ 支持。本机 `/dev/disk/by-partlabel/super -> ../../sda10` 在位（`13-probe-dj-outputs-tmpclean.txt:23`）；`super` 元数据含逻辑分区 `vendor_a`（`lpdump.txt:27-40`） |
| `partition = "vendor"`（vendor 在 super 内） | `mount_part()` 顺序：`/dev/mapper/vendor` → `_a` → `_b` → `/dev/disk/by-partlabel/vendor` → `_a` → `_b`（`firmware.rs:94-120`；`PARTLABEL_DIR` 硬编码 `:50`）；`make-dynpart-mappings@super` 建出 `/dev/mapper/vendor_a` 即命中 `:101-103`；本机 by-partlabel **无 `vendor_a/b` 不构成问题** | ✅ 一致（前提：设备已装 `make-dynpart-mappings` 且 systemd 正常；droid-juicer Debian 包仅 `Recommends` 它） |
| `partition = "modem"` / `"bluetooth"` | 同上顺序，本机 by-partlabel 有 `modem_a/b`、`bluetooth_a/b`（`12-probe-partlabels.txt` `sde-list`；`11-probe-gtk-dj.txt`）；无 bare `modem`/`bluetooth` 时依次落到 `_a`（`firmware.rs:108-115`） | ✅ 一致。**注**：解析顺序固定先 `_a` 后 `_b`、不看当前 active 槽；本机现跑 Linux 槽 `_b`，但 `modem_a/bluetooth_a` = stock Android 槽 `_a`，内容即原厂（见 §4-F2） |
| `partition = "persist"`（folders） | 同上 `mount_part()`；本机 `persist -> ../../sda6` 在位（`11-probe-gtk-dj.txt`） | ✅ 一致 |
| `origin`（分区内目录，`mntpath/origin/name`） | `firmware.rs:289` `PathBuf::from(mntpath).join(&entry.origin).join(&file.name)`；`origin` 可为多级子目录（上游先例 `configs/google,sargo.toml:16`） | ✅ 一致（每条的源路径逐项见 §3） |
| `files[].name` / `rename` | 复制前 `.mdt` 特判 squash（`firmware.rs:305-308`，单文件 `.mbn`，不拷 `.bNN`）；落盘名 = `rename` 或 `name`（`firmware.rs:298-301`），用 `set_file_name` ⇒ **`rename` 不能含 `/`**（本配置 0 处含 `/`） | ✅ 一致（ADSP/CDSP 故意不列，避开 `.mdt` squash；与顶部注释相符） |
| `destination` | `extract_path`（`main.rs:14,43-59`，默认 `/lib/firmware/updates`；可被 `/etc/droid-juicer/config.toml [general].extract_path` 或 `firmware_class.path` 覆盖）`+ destination`（`firmware.rs:273` 与 `:298-301`）；绝对 `destination` 经 Rust `Path::join` 覆盖前缀（`firmware.rs:273,340`） | ⚠ 语义一致，但 **GPU 组的 `destination` 值错**（见 F1）；其余 destination 见 §3 |
| `folders` 组（`{partition, destination, folders:[{name}]}`） | `folders` 分支与 firmware 同构：`PathBuf::from(extract_path).join(destination)`（`firmware.rs:339-390`，`:340` 拼基目录、`:347` 挂 `/tmp/<partition>`、各自 umount/删目录）；`folders` 列表每项含 `name`（相对分区挂载点目录） | ⚠ 结构一致；**「复制到 `destination/<源目录 basename>` 还是保留整段相对路径」本轮离线未复读源码逐行**（既有分析只记 `:339-390` 与 `:340` join），列为待真跑复核项（§4-F4）。若按 basename，`etc/sensors/config`→`.../sensors/config/`、`sensors/registry/registry`→`.../sensors/registry/` 正好是 hexagonrpcd 扁平树 |
| `destination = "."`（触屏件落 firmware 根） | `PathBuf::join(".")` 等价于基目录自身；`create_dir_all` 合法（`firmware.rs:273-278`）；上游常见写法是 `destination = ""`，两者效果等价 | ✅ 可用（非错；若要贴上游风格可改 `""`，非必须） |
| 10 个 rename（见 §3） | 驱动请求名/硬编码路径见 §3「驱动名判据」 | ✅ 一致（逐条有据） |

## 3. 逐项对照：源路径（原厂/设备）↔ destination ↔ 驱动请求名

### 3.1 firmware 9 组 / 20 件

| # | 组（partition:origin） | name → rename | 本地源证据 | 配置 destination | 驱动/上游请求名判据 | 判定 |
|---|---|---|---|---|---|---|
| 1 | vendor:`firmware` | `gen80000_zap.mbn` | `inv-vendor_a.tsv:899`；`backup/fw/vendor/firmware/` 12088 B | `qcom/sm8750` | DT `zap-shader firmware-name="qcom/sm8750/gen80000_zap.mbn"`；内核 `adreno_gpu.c:82-90` 对 zap 直接用 DT 名字 | ✅ 正确 |
| 2 | vendor:`firmware` | `gen80000_gmu.bin` → 同名 | `inv-vendor_a.tsv:897`；88896 B | **`qcom/sm8750`** | `a8xx_catalog.c:1409-1411` 固定名；`adreno_gpu.c:546` 拼 `qcom/gen80000_gmu.bin`、`:576` 裸名回退；**绝不读 `qcom/sm8750/...`**；dmesg 实证 `hw-capability-firmware-20261127.md:85-87` | ❌ **destination 错**（F1） |
| 3 | vendor:`firmware` | `gen80000_sqe.fw` → 同名 | `inv-vendor_a.tsv:898`；111892 B | **`qcom/sm8750`** | 同上（`qcom/gen80000_sqe.fw`） | ❌ **destination 错**（F1） |
| 4 | vendor:`firmware` | `gen80000_aqe.fw` → 同名 | `inv-vendor_a.tsv:896`；25340 B | **`qcom/sm8750`** | 同上（`qcom/gen80000_aqe.fw`） | ❌ **destination 错**（F1） |
| 5 | vendor:`firmware` | `novatek_ts_csot_3k_fw.bin` | `inv-vendor_a.tsv:908`；253952 B | `.`（根） | DT `firmware-name="novatek_ts_csot_3k_fw.bin"`（`mobian-firstmr-20261123.md:24`）；设备 `/lib/firmware/novatek_ts_csot_3k_fw.bin` 在位 | ✅ 正确 |
| 6 | vendor:`firmware` | `aw882xx_acf.bin` → `y700-gen4-speakers.bin` | `inv-vendor_a.tsv:866`；1792 B | `awinic` | DT `firmware-name="awinic/y700-gen4-speakers.bin"`（`mobian-firstmr-20261123.md:24`）；设备在 `/lib/firmware/awinic/y700-gen4-speakers.bin` | ✅ 正确 |
| 7 | vendor:`firmware` | `vpu35_4v.mbn` → `vpu35_p4.mbn` | `inv-vendor_a.tsv:916`；2392776 B | `qcom/vpu` | 内核 `iris_platform_vpu3x.c:50` `.fwname="qcom/vpu/vpu35_p4.mbn"`；设备 `qcom/vpu/vpu35_p4.mbn` md5 与备份一致（`droid-juicer-g-e3-decisions-20261203.md`） | ✅ 正确 |
| 8 | modem:`image/peach` | `amss20.bin`→`amss.bin`；`aux_ucode20.elf`→`aux_ucode.bin`；`phy_ucode20.elf`→`m3.bin`；`bdwlan.elf`→`board.bin`；`qdss_trace_config_v2.cfg`→`qdss_trace_config.bin`；`regdb.bin` | `backup/fw/modem/image/peach/` 全在位（Python 核对 6/6；尺寸与设备目标落盘一致） | `ath12k/PEACH/hw2.0` | `ath12k/hw.h:92-99` 固定名 `amss.bin`/`m3.bin`/`aux_ucode.bin`/`regdb.bin`/`board.bin`；设备 `ath12k/PEACH/hw2.0/` 8 件在位（`13-probe-dj-outputs-tmpclean.txt` 前 8 行） | ✅ 正确（源分区按 Android 打包职责 = modem；原厂 vendor 清单无 PEACH 件） |
| 9 | modem:`image` | `tmel_peach_20.elf` → `tmel.bin` | `backup/fw/modem/image/tmel_peach_20.elf` 56752 B | `ath12k/PEACH/hw2.0` | 设备 `ath12k/PEACH/hw2.0/tmel.bin` 在；同 sha 于 `qca/tmel_peach_20.elf` | ✅ 正确 |
| 10 | bluetooth:`image` | `brhbtfw20.tlv`、`brhbtnv20.bin`、`brhperifw20.tlv`、`brhperinv20.bin` | `backup/fw/bluetooth/image/` 4/4 在位（219296/13319/19884/741 B） | `qca` | `btqca.c:738-746,785` 硬编码 `qca/` 前缀；设备 dmesg `QCA Downloading qca/brhbtfw20.tlv`（`hw-capability-firmware-20261127.md:77`） | ✅ 正确 |
| 11 | modem:`image` | `tmel_peach_20.elf`（同名，第 5 个 BT 件） | `backup/fw/modem/image/tmel_peach_20.elf` | `qca` | 设备 `/qca/tmel_peach_20.elf` 在位；缺它 BT 不注册（PITFALLS #454） | ✅ 正确 |
| 12 | vendor:`etc/sensors` | `sns_reg_config` → `sns_reg.conf` | `inv-vendor_a.tsv:2736`（271 B）；`device/out/vendor-extract-20261127/etc-sensors/sensors/sns_reg_config` 271 B | `/usr/share/qcom/sm8750/LENOVO/TB322FC/sensors` | 设备目标 `sensors/sns_reg.conf` 271 B 在位（`13-probe-dj-outputs-tmpclean.txt:12,19`）；绝对 destination 见 `firmware.rs:273` | ✅ 正确（但见 §4-F3：当前 Denial 的 hexagonrpcd 实际 `-R /var/lib/hrpcd-root`） |

### 3.2 folders 2 项

| # | partition | 源目录（`folders[].name`） | 本地源证据 | destination | 判定 |
|---|---|---|---|---|---|
| 1 | vendor | `etc/sensors/config` | `inv-vendor_a.tsv:2732`（目录）+ `3192+`（139 个 json）；`device/out/vendor-extract-20261127/etc-sensors/sensors/config/` 139 个 | `/usr/share/qcom/sm8750/LENOVO/TB322FC/sensors` | ✅ 源在；落点形态待真跑复核（F4） |
| 2 | persist | `sensors/registry/registry` | `device/backup/HA2EXB0E-16+512/unique/part-persist.bin` debugfs：`/sensors/registry/registry/` 含 `pakala_*` 校准件（非空）；与 hexagonrpcd 日志里 DSP 请求 `/mnt/vendor/persist/sensors/registry/registry/...` 同形（`denial-sensors-20261218.md:20-22`） | 同上 | ✅ 源在；本机 live persist 内容未读（设备报告未列），且 PITFALLS #94 记该目录曾为空；落点形态待真跑复核（F4） |

### 3.3 by-partlabel / 动态分区专项结论

- 设备 `by-partlabel` 现读（`12-probe-partlabels.txt`）：有 `super -> ../../sda10`、`persist -> ../../sda6`、`modem_a/b -> sde6/sde39`、`bluetooth_a/b -> sde7/sde40`；**无 `vendor_a/vendor_b`**；`lsblk` 里 `loop3 ext4 LABEL vendor`（`12-probe-partlabels.txt` `blkid-readonly`）是 Linux 侧已有挂载/loop，不是 Android 分区标签。
- 上游对此的预期路径 = **`dynpart` 建 `/dev/mapper/vendor_a`**（不是 by-partlabel）：`firmware.rs:236-270` 启动 `make-dynpart-mappings@super.service`；`mount_part()` 先看 `/dev/mapper`（`:100-106`）。本机 `super` 逻辑分区名实测 `vendor_a`（`lpdump.txt:32`；`lpunpack.log:49`）；live `super` 是 lpmake slim 版（7 个 `_a` 分区、无 `-cow`，`Android/archive/android-slim-v2-20261119.md:124,192`），仍有 `vendor_a` ⇒ **映射可成立**。
- 未做/未证实：`make-dynpart-mappings@super` 在本机 live super 上实际建出 `/dev/mapper/vendor_a`（需 dm 内核态变更；12-03 报告列为 R2 未跑）。这不影响「配置语义是否被上游支持」的判定（支持），但属上机真验前置。
- 结论：**「by-partlabel 缺 vendor_a/b + dynpart=super」不是配置缺陷，恰是上游预期用法**。

## 4. Findings（错/过时/前提不成立；按优先级）

### F1（P1，实错，阻塞合入）GPU `gmu/sqe/aqe` 的 destination 写成 `qcom/sm8750`

- 位置：`distro/mobian/droid-juicer-elden-20261203/lenovo,elden.toml:23-34`（第 4 组 GPU；MR 同文件同位置，`/tmp/lane_b/juicer-46-changes.json` diff 第 23-34 行）。
- 事实：
  - 驱动 `adreno_request_fw()`（`/tmp/linux-master/drivers/gpu/drm/msm/adreno/adreno_gpu.c:546`）先拼 `qcom/<fwname>` 请求（`:560`），失败才回退**裸 `<fwname>`**（`:576`）；**永远不请求 `qcom/sm8750/<fwname>`**。`a8xx_catalog.c:1409-1411` 的 fw 表 = `gen80000_sqe.fw`、`gen80000_gmu.bin`、`gen80000_aqe.fw`。
  - 设备 dmesg 多次实证：`[drm:adreno_request_fw] loaded qcom/gen80000_{sqe.fw,gmu.bin,aqe.fw} from new location`（`kernel/build/archive/20261219-reports-old/hw-capability-firmware-20261127.md:85-87`；`device/reports/artifacts/forensic-channel-20261219/device-2123-console-pstore_blk-0.txt:946-948`；`device/reports/trials/.../dmesg.txt:966-967`）。
  - 本机 `qcom/sm8750/gen80000_{sqe.fw,aqe.fw}` 是**旧副本**（`sqe` 111892 B vs 生效解压件 111476 B），`required-firmware.tsv:28-30` 明写「驱动只读 `qcom/<name>`；`qcom/sm8750/` 下另一份同名旧版驱动不读（§3.5）」。
  - 同类错误在 2026-11-27 已在 `mobian-20261123` 配置修过：`device/archive/20261219-reports-old/firmware-gate-a2-20261127.md:13`；但 !46 分支（`distro/mobian/droid-juicer-elden-20261203/`）**没带上这处修正**（`mobian-20261123/droid-juicer/lenovo,elden.toml` 现在已是 `destination="qcom"` 分列，`mobian-20261124/...` 亦然）。
  - 本配置源文件本身也在原厂 vendor：`/firmware/gen80000_{zap,gmu,sqe,aqe}`（`inv-vendor_a.tsv:896-899`）⇒ 只需改 destination，不用改源路径/rename。
  - 额外旁注（同一 bug 的「为什么旧版/新版」）：配置用 `origin="firmware"` 抽原厂顶级 `gen80000_sqe.fw` 111892 B；设备真正加载的是 `qcom/gen80000_sqe.fw` 解压自 `.zst`（111476 B，`hw-capability-firmware-20261127.md:243-249`）。修正 destination 后至少「路径对、能被加载」；版本较旧属可接受差异（`required-firmware.tsv:28-30` 标上游同源可换）。
- 最小修正（TOML 语义不变，建议把 GPU 组拆两条）：

```toml
    # GPU (Adreno 830): only zap-shader is named by the board DT
    # ("qcom/sm8750/gen80000_zap.mbn").  adreno_request_fw() loads the
    # gmu/sqe/aqe files as "qcom/<name>" (falling back to bare "<name>"),
    # never from qcom/sm8750/.
    { partition = "vendor", origin = "firmware", destination = "qcom/sm8750", files = [
            { name = "gen80000_zap.mbn" },
        ] },
    { partition = "vendor", origin = "firmware", destination = "qcom", files = [
            { name = "gen80000_gmu.bin" },
            { name = "gen80000_sqe.fw" },
            { name = "gen80000_aqe.fw" },
        ] },
```

- 影响：不改则合入后「只有 droid-juicer、没有 elden-firmware 包」的设备上 GPU 初始化找不到 `qcom/gen80000_{gmu,sqe,aqe}`（`Direct firmware load ... failed with error -2`），GPU 不可用。**这是需要重推上游的唯一硬理由。**

### F2（P2，注释/前提不准）「this device uses slot `_a`」与实际解析/当前槽位

- 位置：配置头注释 `lenovo,elden.toml:7-8`。
- 事实：droid-juicer 的 `mount_part()` 顺序固定 `<p>` → `_a` → `_b`（`firmware.rs:94-120`，既不看 `/proc/mounts` 也不看 active 槽），所以有 `modem_a/bluetooth_a` 时**永远选 `_a`**；本机当前 Linux 跑槽 `_b`（`device-tests-atl-gtk-misc-20261226.md` §5 `device-ctl who` active `_b`），但仍会读 `modem_a/bluetooth_a`（= stock Android 槽 `_a`，内容正确）。
- 判定：**运行结果在本机成立**（a=stock Android 固件在位），但注释「this device uses slot `_a`」不准确（不是「使用槽 `_a`」，而是「无 mapper 时优先命中 `_a`」）。建议注释改成「partition base names; droid-juicer resolves `<part>` then `_a` then `_b`, so it picks the `_a` copies on this device」。非阻塞。

### F3（P2，前提漂移）传感器 destination 与当前设备实际 served root 不一致

- 位置：`lenovo,elden.toml:74-89` 两条绝对 destination `/usr/share/qcom/sm8750/LENOVO/TB322FC/sensors`。
- 事实：上游 Mobian 既有 config（`configs/shift,axolotl.toml` 的 `/var/lib/droid-juicer/sensors`）用绝对 destination 是惯例；但**本机当前 Denial 部署里 hexagonrpcd-patched 实际是 `-R /var/lib/hrpcd-root/`**（`distro/packaging/elden-userland/files/usr/local/sbin/elden-sensorspd-start:17`；`droidloom/archive/20261219-denial-line/denial-sensors-20261218.md:34`），`kernel/build/archive/20261219-reports-old/hw-capability-firmware-20261127.md:254-260`（§3.8）已把「打包门禁查 `/usr/share/qcom/...` 是查无人读的旧路径」记为实缺口。12-26 设备只读探针仍见 `/usr/share/qcom/.../sensors/` 有文件（`13-probe-dj-outputs-tmpclean.txt:14-20`），说明旧路径文件在、但**当前链路消费的是 `/var/lib/hrpcd-root`**。
- 判定：**不是 droid-juicer 配置错**（按 Mobian 通用布局应保留该 destination），但「served from `/usr/share/qcom/...`」这一前提在本机当前 Denial 上已不成立；本机要靠 distro 侧映射（`stage.sh:234-246` 的 symlink/overlay 或 `elden-sensorspd-start -R`）才能消费。非阻塞上游，别在 MR 里当成已在机验证。

### F4（P3，待真跑复核）`folders` 复制后的目录层级

- 位置：`lenovo,elden.toml:81-89`。
- 事实：已有源码分析只确定 `folders` 分支同构挂载、`extract_path.join(destination)`（`firmware.rs:339-390`，`:340`），**未逐行记录 `folders[].name` 是「保留源目录 basename」还是「保留整段相对路径/拷内容进 destination」**。本配置按 basename 假设写成 `config/`、`registry/`（与 hexagonrpcd 扁平树一致）。
- 判定：**未证实**；真验时必须检查实际落点（§5 判据）。如果上游语义不同，修正只需改 `folders[].name` 或追加中间目录。非阻塞合入证据面，但属未验证项。

### F5（P3，文本）本地 `MR-DESCRIPTION.md` 已过时

- `distro/mobian/droid-juicer-elden-20261203/MR-DESCRIPTION.md`（2026-12-03 12:03 的 1424 C 草稿）说「16 件、全部 vendor」，与 MR 现在的描述（`/tmp/lane_b/juicer-46-mr.json`：取自 stock modem/bluetooth/persist + dynamic vendor；GPU/touch/ACF/WiFi/BT/sensor 覆盖；`Not verified on hardware yet`）不一致。README 已标它作废；**不要拿它当 MR 描述**（不需要改文件，仅记录）。

### F6（P3，文档口径）原厂 `vendor_a` 清单与 manifest 的 GPU 源路径标签不一致

- `device/versions/firmware-manifest.tsv:18-20,110-113` 把 gen80000 记在 `.../vendor_a:/vendor/firmware/qcom/gen80000_*.zst` 与 `.../qcom/sm8750/gen80000_*`；但**原厂 `vendor_a` 实测清单** `inv-vendor_a.tsv:896-899` 只有 `/firmware/gen80000_*` 顶层四件（同样出现在 `ext4-inventory.tsv:6895-6898`）。!46 的 `origin = "firmware"` 取顶层件是**对的**（有原厂清单支撑）；manifest 的来源标签是混入设备 rootfs 布局的旧笔记，别据此改 config。仅记录，非配置错。

## 5. 未来有包/容器时的最小安全验证方案（不写设备）

前提纪律：设备侧 `droid-juicer.service` 保持 masked；**永不启服务、不 unmask、不把 `extract_path` 指到 `/lib/firmware`**；所有抽取只落 `/tmp` 或宿主临时根；`make-dynpart-mappings` 建的 dm 设备在宿主/容器内可 `dmsetup remove`，不写盘。

### 5.1 零设备静态门（现在就能做，本轮已跑）

```bash
cd /home/xuqianhui/y700-elden
python3 - <<'EOF'
import tomllib
p='distro/mobian/droid-juicer-elden-20261203/lenovo,elden.toml'
j=tomllib.load(open(p,'rb'))['juicer']
assert set(j) <= {'dynpart','firmware','folders','partdump'}
files=[(e,f) for e in j['firmware'] for f in e['files']]
print('groups',len(j['firmware']),'files',len(files),
      'folder_groups',len(j['folders']),'folder_items',sum(len(e['folders']) for e in j['folders']))
assert not any('/' in f.get('rename','') for _,f in files), 'rename must not contain /'
assert not any(f['name'].endswith('.mdt') for _,f in files), '.mdt would be squashed to single .mbn'
EOF
```

期望：`groups 9 files 20 folder_groups 2 folder_items 2`（本轮实际输出；F1 修正后应为 `groups 10 files 20 ...`）。
再用 `required-firmware.tsv:1-31` 对照「配置 destination/rename 产出的相对路径 ⊆ 驱动请求路径集合」，抓 F1 类路径漂移（当前会抓到 3 条 `qcom/sm8750/gen80000_{gmu,sqe,aqe}` 不在请求集）。

### 5.2 宿主容器/loop 快测（推荐的第一份真跑；零设备写）

目标：验证 `folders` 落点、`status.json` 条目、20 件字节数/sha、dynpart 映射路径。做法：

1. 用本地原厂件搭 4 个 ext4 镜像（只读源）：
   - `vendor.img` 根 = `/firmware`、`/etc/sensors`（从 `device/backup/fw/vendor` + `device/out/vendor-extract-20261127/etc-sensors` 原样摆）；
   - `modem.img` 根 = `device/backup/fw/modem`（含 `image/`、`image/peach/`）；
   - `bluetooth.img` 根 = `device/backup/fw/bluetooth`（含 `image/`）；
   - `persist.img` 根 = 从 `device/backup/HA2EXB0E-16+512/unique/part-persist.bin` 复制（含 `sensors/registry/registry/`）。
2. 在 `unshare -m`（或一次性 QEMU/nspawn）里伪装设备节点，**不碰宿主真实 `/dev/disk/by-partlabel`**：
   - `mount --bind <loop_vendor> /dev/mapper/vendor_a`（`mount_part()` 先查 `/dev/mapper`，`firmware.rs:100-106`；先 `touch /dev/mapper/vendor_a` 供挂载点），或直接按 by-partlabel 摆 `modem_a`/`bluetooth_a`/`persist` 的临时节点；
   - `dynpart="super"` 的 `systemctl` 在容器里可能失败（`map_dynpart` 失败语义宽松，`firmware.rs:252-259`），只要 `/dev/mapper/vendor_a` 已在位即可走通 `mount_part()`。
3. 写好临时 `/etc/droid-juicer/config.toml`：`[general] extract_path = "/tmp/dj-out"`（**绝不指 `/lib/firmware`**；`main.rs:14,43-59,119-122,159`），并放 0.4.3 二进制/config：
   ```sh
   RUST_LOG=debug timeout 60 droid-juicer --config /tmp/lenovo,elden.toml \
     --general...   # 以实际 `droid-juicer --help` 为准；设备配置查找入口按 main.rs:75-91
   ```
   （按既有记录 `droid-juicer -d lenovo,elden` 可走兼容串查配置；若 `--config` 不提供，在容器里摆 `/usr/share/droid-juicer/configs/lenovo,elden.toml` + 伪造 `/proc`/compatible 不现实时就改用 `-d` 前先看 `--help`。）
4. 判据（任一条不满足即 FAIL）：
   - 退出码 0 且 `RUST_LOG=debug` 输出**无** `Unable to find ... on partition`（`firmware.rs:289-296`）、无 `warn`「create_dir/rename/copy」；
   - `status.json`（`main.rs:160-166` 写）`files` 列 **20** 条（F1 修正后 10 组仍 20 条）、`folders` 列 **2** 条；
   - `/tmp/dj-out` 实际存在 `ath12k/PEACH/hw2.0/` 8 件、`qca/` 5 件、`qcom/vpu/vpu35_p4.mbn`、`qcom/gen80000_{gmu.bin,sqe.fw,aqe.fw}`（F1 修正后）、`qcom/sm8750/gen80000_zap.mbn`、`awinic/y700-gen4-speakers.bin`、根 `novatek_ts_csot_3k_fw.bin`；sha256/尺寸对 `device/versions/firmware-manifest.tsv`（注意 manifest 的 GPU 行是旧命名/压缩条目，按实际源件尺寸 88896/111892/25340 对）；
   - `/tmp/dj-out`（F4 判据）额外确认传感器目录层级是 `sensors/config/` 139 json、`sensors/registry/` 扁平、`sensors/sns_reg.conf` 271 B（不是 `sensors/etc/sensors/config` 或 `sensors/sensors/...`）；
   - 清理：`losetup -d`、`dmsetup remove`（若建过映射）、删 `/tmp/dj-out` 与临时 config；**未生成/未写入任何 `/lib/firmware`、未动设备**。

### 5.3 将来设备侧最小只读验证（有包、经用户批准才做）

1. 先确认包面：`dpkg-query -W droid-juicer make-dynpart-mappings`、`droid-juicer --help`（**不改 unit**，保持 `/etc/systemd/system/droid-juicer.service -> /dev/null` masked）。
2. 把 `extract_path` 指到 `/tmp/dj-verify/fw`（临时改 `/etc/droid-juicer/config.toml` 前备份原文件；或 `unshare -m` 里 bind 一个临时 config），`RUST_LOG=debug timeout 60 droid-juicer ...`；**不要直接跑服务、不要跑 `--cleanup` 前不清点 `status.json`**（`--cleanup` 是上游清状态入口，先用只读副本核对）。
3. 判据：无 `Unable to find`；tmp 输出 20 件 sha/尺寸与 `firmware-manifest.tsv` 对照；`/lib/firmware` 前后 `find -newer` 无新增文件；`systemctl show droid-juicer` 仍 `masked`。
4. 清理：删 `/tmp/dj-verify`、恢复 `/etc/droid-juicer/config.toml`/`status.json`（若工具写了 `/var/lib/droid-juicer/status.json`，先备份再按原状恢复）；dm 映射用 `dmsetup remove` 清（若建过）。
5. 当前设备**不满足前提**（无包、无二进制、无配置目录，`11-probe-gtk-dj.txt`），所以此路只能等未来装包/容器窗口。

## 6. 当前是否需要重推上游

- **需要（经用户批准后）**，但**不是新开 MR**：MR `!46` 仍 `opened`/`mergeable`（`/tmp/lane_b/juicer-46-mr.json`），本地配置 = MR head `b8795b9c`；F1 是**明确的实错**（会令纯 droid-juicer 装机 GPU 失败），不是「已无风险」。建议动作：
  1. 在既有分支 `configs/lenovo-elden` 追加 1 个 commit（拆 GPU 两条 destination，见 §4-F1 片段；必要时把 F2 注释一并改准）；
  2. `git push --force-with-lease` 更新既有分支（更新 `!46`，不新开 MR）；
  3. 在 `!46` 留一条短 note 说明修了 GPU destination（引用驱动请求名证据）；如 F4 未验证，保持 MR 描述既有诚实限定「Not verified on hardware yet」即可（现描述已覆盖 20 件/4 分区，比本地已作废的 `MR-DESCRIPTION.md` 准确）。
- 若不重推：维护者按现状合并后，配置在「无 elden-firmware 包」的 stock 单位上 GPU 缺 3 件；这是可复现的字段错误，不是可留的风险。
- 本轮**未做任何 push/评论/外发**（任务硬约束）；以上只给建议。

## 7. 未证实项（诚实边界）

1. 上游 0.4.3 源码行号/`folders` 细节本轮未重新下载 crate 复读（沿用 12-03 仓内分析报告 `device/archive/.../droid-juicer-source-analysis-20261203.md`）；F4 的目录层级语义待真跑。
2. `make-dynpart-mappings@super` 在本机 live super 上实际建出 `/dev/mapper/vendor_a` 未执行（需 dm 内核态变更/上机窗口）；`dynpart` 上游支持性由源码逻辑 + `lpdump` 分区名 + 设备 by-partlabel 推得。
3. 设备 12-26 只读探针只核了分区节点与目标路径在位，**没有**跑过 droid-juicer（设备无二进制/包/配置目录，unit masked）；「20 件实际抽取成功」仍未上机验证。
4. 本机 live `persist` 当前内容未读（`11/12/13` 探针未列）；源路径由同型机 `part-persist.bin` 与 DSP 日志推得；stock 单机上是否非空仍需真机确认。
5. 传感器 `/usr/share/qcom/...` 与当前 `/var/lib/hrpcd-root` 的消费映射属 distro 侧（`stage.sh`/`elden-sensorspd-start`），不在 droid-juicer 配置范围内；本报告只记录前提已漂移。

## 8. 本轮命令与输出摘要（可复跑）

- `python3 -c tomllib.load(...)` → `top ['juicer'] / juicer ['dynpart','firmware','folders'] / groups 9 files 20 folder_groups 2 folder_items 2 / renames_with_slash [] / mdt_entries 0`。
- 源件核对（Python，遍历 20 firmware 条目 + 2 folders，查 `device/backup/fw/{vendor,modem,bluetooth}` + `vendor-extract`；19/19 firmware 源在，唯一缺本地 `sensors` 两项由 `device/out/vendor-extract-20261127` 与 `part-persist.bin` 补证）。
- `diff`/JSON 重建比对：MR diff 重建 95 行 == 本地 95 行（equal True）；MR JSON：`state=opened sha=b8795b9c merge_status=can_be_merged detailed_merge_status=mergeable has_conflicts=False`。
- `grep`/`sed` 核对：`inv-vendor_a.tsv:866,896-899,908,916,2732,2736,3192+`；`lpdump.txt:27-40`；`required-firmware.tsv:27-31`；`adreno_gpu.c:546,560,576,82-90`；`a8xx_catalog.c:1409-1411`；`iris_platform_vpu3x.c:50`；`ath12k/hw.h:92-99`；`btqca.c:738-746,785`。
- `debugfs -R 'ls -l /sensors/registry/registry' device/backup/HA2EXB0E-16+512/unique/part-persist.bin` → 实有 `pakala_*` 注册表文件（只读，未写镜像）。
- 未做：任何设备连接/写、任何 push/评论/网络、任何已跟踪文件修改；`git diff --cached` 空。
