# droidloom cell（release 61）GApps add-on 安装实验（第六十九轮 lane g，2026-12-09）

> **授权**：用户本轮明确「允许装 gapp，设备没有数据」⇒ 允许清空 `data_dir` 的 `data/metadata` 做首次激活。
> **先例不重推**：`reports/droidloom-app-compat-20261125.md` §1.2（合约逐字段）、`reports/limbus-g2-integrity-r69-20261209.md` §2（G1–G10 判据）。
> 证据分级：[实测]（本轮原始输出，日志在 `out/droidloom-gapps-r69b/`）/ [静态]（源码/文档原文）/ [推断]。
> 设备入口：`scripts/device-lock.sh` + `ssh root@192.168.7.1`；droidloom cell u1001。

## 1. 现态（步骤 1，[实测]）

| 项 | 读数 | 证据 |
|---|---|---|
| cell 状态 | `cell u1001 is running from /etc/droidloom/cell.json; Android is ready` | `01-status.txt` |
| droidloomctl | `0.1.0`；子命令里**无 gapps**（install/backup/restore/update/start/stop/restart/status/wait/logs/crashes/launch/applications/dpi/gpu/window-mode） | `01-status.txt`、`02-tools.txt` |
| release | **61**（`/usr/share/droidloom/package.json`：`"architecture":"aarch64","release":61,"version":"0.1.0"`） | `03-helper.txt` |
| `/usr/lib/droidloom` | `current droidloom-package-helper images runtime storage` | `01-status.txt` |
| `find / -xdev -name '*gapps*'` | **0 命中**（设备上无任何 gapps 件/add-on） | `02-tools.txt` |
| `droidloom-gapps` 工具 | **设备上不存在**；`droidloom-package-helper` 只有 `prepare/gpu` 两个子命令 | `02-tools.txt`、`03-helper.txt` |
| cell.json | **无 `gapps_dir` 键**；`data_dir=/var/lib/droidloom/users/1001/data` | `01-status.txt` |
| base images | `/usr/lib/droidloom/images/images/{system,system_ext,product}.img`（11-20 03:55 各 959/258/232 MB）+ `vendor.raw.img`（1 GiB，12-06） | `05-images.txt` |
| data_dir 内容 | 顶层 `credential data metadata`；`data/` 50 项 4.0G；`metadata/` 13 项 | `04-datadir.txt` |
| `/var/cache/droidloom/` | 不存在（尚无 gapps 校验缓存） | `04-datadir.txt` |

**关键事实 [静态]**：`droidloom-gapps` 是**主机侧离线工具**（源码 `tools/droidloom-gapps/`，"Offline optional-package preparation. Never installs or starts Droidloom."），设备上没有属正常——需要主机自建。

## 2. 选件（步骤 2，[实测]）

合约（`tools/droidloom-gapps/src/import.rs` + `runtime/droidloom-contracts/src/gapps.rs` @ 0.1.0-52 源码，逐字读）：
- 归档必须 Magisk 模块形：根含 `module.prop` + `LICENSE` + `files/files.tar.xz`；
- `module.prop` 必须 `id=litegapps`、`litegapps_type=litegapps_regular`、`litegapps_variant=lite` —— **只收 LiteGapps regular lite 变体**（MindTheGapps/NikGApps 及其他一切形态直接被拒）；
- payload tar 必须只含一个 64 位架构目录，且路径前缀 `arm64/37/system/`（`SDK: u32 = 37`，Android 17）；
- ≤ 512 MiB；必须显式 `--sha256`；
- 核心 APK 路径：`system_ext/priv-app/GoogleServicesFramework/GoogleServicesFramework.apk`（gsf）、`product/priv-app/GmsCore/GmsCore.apk`（gms）、`product/priv-app/Phonesky/Phonesky.apk`（vending）。

**选件结果**：

| 项 | 值 |
|---|---|
| 文件 | `out/droidloom-gapps-r69b/LiteGapps-arm64-17.0-20261204-official.zip` |
| 来源 | SourceForge `litegapps/litegapps/arm64/37/lite/2026-12-04/LiteGapps-arm64-17.0-20261204-official.zip`（官方下载页 litegapps.github.io/download.html 的 Product=LiteGapps/arm64/17.0 路由指向同一目录；GitHub `litegapps/litegapps` release `lite-build-20260709-3` 只发到 16.0，17.0 只在 SourceForge） |
| 大小 | 116 758 066 B ≈ 111.3 MiB ≤ 512 MiB ✓ |
| sha256 | `dbf9553b08e4938f3f9a9dffbd5c7e664c01f3fc4679c086af873cfdc6bd78e3` |
| module.prop | `id=litegapps`、`litegapps_type=litegapps_regular`、`litegapps_variant=lite`、`litegapps_arch=arm64`、`litegapps_sdk=37`、`litegapps_android=17.0`、`litegapps_status=official`、`version=v5.1`、`date=04-12-2026` ✓（逐字段与合约一致） |
| zip 完整性 | `testzip: None`（39 members，`module.prop`/`LICENSE`/`files/files.tar.xz` 齐全）✓ |
| 目标 API | API 37（Android 17）= droidloom `SDK=37` 硬门 ✓ |

（试错记录：SourceForge `files-server/litegapps/arm64/37/37-lite.zip` 是 LiteGapps Controller 用的裸 `system/` 树、无 `module.prop`，**不是**模块形，弃用；下载中途曾因超时截断一次，aria2c `-c` 续传后完整性通过。）

## 3. 备份（步骤 3，[实测]）

| 项 | 值 |
|---|---|
| 命令 | `droidloomctl backup -` 经 ssh 流式落主机（device-lock 内，Android 停→写→自动重启） |
| 原始流 | `out/droidloom-gapps-r69b/cell-u1001-pre-gapps-20261209.tar`（1 775 326 894 B；**开头混有 device-lock.sh 的 58 字节锁 banner**，已剥离为干净流） |
| 干净备份 | `out/droidloom-gapps-r69b/cell-u1001-pre-gapps-20261209.tar.zst`（1 775 326 836 B，zstd） |
| sha256(zst) | `fffb89dcb2efc60e5b37afbcf86cd4058c0163abdd5d54d0f25599f036fd1d8a` |
| 校验 | `zstd -t` OK；解压 4 191 385 600 B tar、6831 members（`droidloom-backup.json`/`credential`/`data/`…） |
| 耗时 | 51 s（设备侧打印 `backup written; Android started again`） |
| 用途 | **回滚唯一保险**（含 GApps 激活前全部应用数据；supervisor 明文：GApps 激活后禁用需 pre-GApps 备份或全新数据） |

**教训 [实测]**：`droidloomctl backup -` 走 stdout 时，外层 `scripts/device-lock.sh` 的锁 banner 会混进流里——凡流式取设备数据要么经 `device-ctl`，要么恢复前先剥 banner。

## 4. 构建 add-on + 导入激活（步骤 4）

工具自建（[实测]）：设备与 release 61 包里都**没有** `droidloom-gapps` 二进制 ⇒ 从 0.1.0-52 源码（`~/dl-droidloom-52/droidloom-source-0.1.0-52.tar.gz`，`tools/droidloom-gapps/`）`cargo build --release -p droidloom-gapps`（4.9 s）。合约兼容性核对：release 61 的 `droidloom-supervisor` 二进制 strings 含同一套字段（`schema_version/architecture/sdk/archive/base_images/images/sync_adapters`、`gapps_dir`、`/var/cache/droidloom/gapps-verified.json`、`first GApps activation requires fresh Android data`）⇒ 52 工具产出的 manifest 与 61 supervisor 同代。
运行依赖：`bsdtar`（libarchive-tools 3.8.5，用户级提取到 `~/opt/bsdtar/`）+ `aapt2/apksigner`（`~/android-dev/sdk/build-tools/36.0.0/`）。`inspect` 读数：

```json
{"archive":{"sha256":"dbf9553b08e4938f3f9a9dffbd5c7e664c01f3fc4679c086af873cfdc6bd78e3","size":116758066},
 "module":{"id":"litegapps","litegapps_type":"litegapps_regular","litegapps_variant":"lite","litegapps_arch":"arm64","litegapps_sdk":"37","version":"v5.1","versionCode":"51", ...}}
```

（进行中，待补）

## 5. 判据读数（步骤 5）

（进行中，待补）

## 6. 回滚验证（步骤 6）

（进行中，待补）
