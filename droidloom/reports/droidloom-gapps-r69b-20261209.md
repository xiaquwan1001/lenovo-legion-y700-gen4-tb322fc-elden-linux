# droidloom cell（release 61）GApps add-on 安装实验（第六十九轮 lane g，2026-12-09）

> **授权**：用户本轮明确「允许装 gapp，设备没有数据」⇒ 允许清空 `data_dir` 的 `data/metadata` 做首次激活。
> **先例不重推**：`archive/20261219-reports-old/droidloom-app-compat-20261125.md` §1.2（合约逐字段）、`reports/limbus-g2-integrity-r69-20261209.md` §2（G1–G10 判据）。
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

### 4.1 构建 [实测]

- base：设备 images 与主机 `~/下载/droidloom-base-0.1.0-49-aarch64.pkg.tar.zst` 解出的三镜像 **sha256 逐一相同**（system `7f5520…44327`、system_ext `ae33e6…beb20`、product `376a43…fe7513`，`06-base-hashes.txt`）⇒ 哈希绑定用主机副本等价。
- `droidloom-gapps build --archive … --sha256 dbf955…78e3 --base …/images --output addon --aapt2/apksigner ~/android-dev/sdk/build-tools/36.0.0/*` 一次通过（依赖补齐：`fakeroot`/`libfakeroot`/`attr` 用户级提取到 `~/opt/bsdtar/`）。
- 产物（`out/droidloom-gapps-r69b/addon/`）：`manifest.json`（2 355 B）、`images/{product.img 430 964 736 B, system_ext.img 202 674 176 B}`、`LICENSE.LiteGapps`、`NOTICE`、`import-report.json`；工具自校验 `Verified optional add-on: addon`。

### 4.2 上机 + 激活 [实测]

1. `device-ctl put` 逐件传 `/usr/lib/droidloom/addons/gapps/{manifest.json,LICENSE.LiteGapps,NOTICE,images/*.img}`（两侧 sha256 全对，`07-addon-pushed.txt`）；目录链 `root:root 755`、文件 `644`。
2. `cell.json` 注入 `"gapps_dir": "/usr/lib/droidloom/addons/gapps"`（`/root/cell.json.pre-gapps` + `out/…/cell.json.pre-gapps.bak` 双备份，改后 python json 校验通过）。
3. 按合约清空 `data_dir/{data,metadata}`（用户已授权；`credential` 保留）。
4. **两次启动失败（都是真约束，已修）**：
   - ① root 跑 `droidloomctl start` → `Droidloom's desktop owner must be an ordinary user` ⇒ 必须经 uid 1001 会话单元启动；
   - ② `GApps path must be root-owned …: /usr/lib` —— 本机部署时 `/usr`、`/usr/lib` 目录属主是 uid 1000 ⇒ 非递归 `chown root:root /usr /usr/lib`（标准 Debian 属主，metadata-only）；base images 不走属主检查，无需动。另：`droidloom-recovery.service` 会在 stop 后自动拉起 cell，事务前要先停它。
5. 启动成功：`Android is ready` + **`/var/cache/droidloom/gapps-verified.json` 写入**（manifest sha + 5 张镜像的 dev/inode/size/mtime/ctime 绑定，`16-start2.txt`）。

## 5. 判据读数（步骤 5，GApps cell，[实测]）

| 判据 | 读数 | 证据 |
|---|---|---|
| `pm list packages` gms/gsf/vending | **3 命中**：`com.google.android.gsf`、`com.android.vending`（Phonesky 50.7.34）、`com.google.android.gms`（26.15.32） | `17-g2-readings.txt`、`18-counts.txt` |
| 总包数 | **137**（GApps 前为 139；fresh data 后基线不同，回滚后复核） | `18-counts.txt` |
| Android API | `ro.build.version.sdk=37`、release 17；`ro.build.tags=release-keys`（supervisor 投影）、`ro.boot.verifiedbootstate=green` | `37-widevine-identity.txt` |
| GMS 出网 | cell→Google 端点（play/droidguard.googleapis.com 等 443）**全部超时**（本网 GFW；宿主同网也不通，cell 无代理通路） | `33-google-conn.txt` |
| `dumpsys media.drm` | `Can't find service: media.drm`（装 GApps 前后一致） | `37-widevine-identity.txt` |
| DRM HAL | 仅 `android.hardware.drm-service.clearkey`；无 drm/widevine feature ⇒ **ClearKey 唯一实现，Widevine 无 L3 库**（与 G6/G7 先验一致） | 同上 |
| **SPIC PI 请求** | 三层推进：① 原版 SPIC → `-2 PLAY_STORE_NOT_FOUND`（PlayCore `zzw.zza` 对 `com.android.vending` 的 `getApplicationInfo` 被包可见性挡住；SPIC targetSdk=33 且无 `<queries>`，appops `QUERY_ALL_PACKAGES allow` **无效**）；② 重打 SPIC 注入 `<queries>{vending,gms,gsf}</queries>`（apktool 2.9.3 + apksigner 自签）→ -2 消失，请求**真正打到 `com.android.vending/Finsky IntegrityService`**；③ 回包 = `-17`，Finsky 原文：`integrity key attestation record generation failed: ProviderException: Failed to generate key pair`（**cell 无 TEE/证明锚**，与 C3 判定一致）+ `getSingleSnapshot failed`（DroidGuard 60 s 超时，Google 不可达） | `31-logcat-ctx.txt`、`34-spic-queries-retry.txt`、`36-logcat-17.txt`、`spic-06-error17.png` |
| SafetyNet | 不测（2024 停服，仅历史对照；SPIC SafetyNet tab 未跑） | — |

**PI 结论（本轮）**：从「不可测」推到「**可测且请求已入 Play Store 服务**」，但 `deviceRecognitionVerdict` 仍拿不到——两个独立硬阻断：① key attestation 需 TEE 证明锚（结构性，同 C3）；② cell→Google 无通路（环境性，需代理决策）。回包错误原文已存档。

**SPIC 变体记账**：改动版 `out/droidloom-gapps-r69b/spic-queries-aligned.apk`（sha256 `da31df…c849`，自签 `CN=spic-local-test`，**非官方签名**——只用于本地可见性实验，appIntegrity 档注定 UNEVALUATED/失败，不影响「把请求送进服务」这一步）。

## 6. 回滚验证（步骤 6，[实测]）

按派单顺序逐步执行，全部成功：

1. 停 `droidloom-recovery.service + droidloom.service` + `droidloomctl stop`（`38-rollback-step1.txt`）。
2. 还原 `cell.json`（gapps_dir 计数归 0，仍保留 `/root/cell.json.pre-gapps`）。
3. `droidloomctl restore -` 流式灌入干净 zst 备份：**restored 6830 entries**，旧（GApps 期）存储自动保留在 `/var/lib/droidloom/users/1001/data.before-restore-20261209-070324`（1.5 G）（`39-restore.txt`；restore 需要 root 的 `droidloomd.service` 先在——system unit，`systemctl start droidloomd`）。
4. 启动验收（`40-rollback-verify.txt`、`41-final-state.txt`）：
   - release **61** ✓（`/usr/share/droidloom/package.json`）
   - `Android is ready` ✓
   - 总包数 **139 = 原值** ✓，gms 计数 **0** ✓，SPIC 已不在 ✓
   - 遗留的 `/var/cache/droidloom/gapps-verified.json`（stale 缓存）已手工删除。

### 保留 GApps 的条件与风险（未执行，仅记录）

- **重激活路径**（已验证到「能启动」这一步）：add-on 文件仍在设备 `/usr/lib/droidloom/addons/gapps/`（root:root）+ GApps 期数据在 `data.before-restore-20261209-070324`。重装 = cell.json 加 `gapps_dir` → 清空 `data/{data,metadata}` → uid 1001 会话启动；若直接用 GApps 期数据则需把它 mv 回 `data/data`、`data/metadata`（含 DataState 的 `.droidloom-gapps.json` 才能通过「已初始化」检查）。
- **哈希绑定风险**：`gapps-verified.json` 把 add-on 与**当时代的 base 三镜像**（dev/inode/size/mtime/ctime）绑死；droidloom base 镜像任何更新（升级/重装 image 包）⇒ 校验不匹配 ⇒ **启动失败且不回退**（supervisor 明文）。升级 base 时必须先删 `gapps_dir` 或重建 add-on。
- **PI 硬阻断不变**：key attestation（无 TEE 证明锚）与 cell→Google 无通路，二者都不是 GApps 重装能解的。

## 7. 一句话验收

**GApps 装上了**（LiteGapps arm64 17.0 official v5.1 经 `droidloom-gapps` 契约导入、`gapps-verified.json` 哈希绑定、GMS/Play/GSF 三件套在 cell 内可查）；**PI 有读数但无 verdict**（请求已打进 Play Store IntegrityService，被「无 TEE 证明锚 + cell→Google 无通路」两个独立阻断，错误原文存档）；**回滚成立**（release 61 + Android is ready + 包数 139 回原值，全程 59 s restore）。

## 8. 复现命令（本轮实际跑过的关键路径）

```sh
cd /home/xuqianhui/y700-elden
# 工具构建（源码 0.1.0-52）
cargo build --release -p droidloom-gapps --manifest-path /tmp/dl52-src/droidloom/Cargo.toml
export PATH=~/opt/bsdtar/usr/bin:$PATH
# 选件检验
tmp/dl52-src/droidloom/target/release/droidloom-gapps inspect out/droidloom-gapps-r69b/LiteGapps-arm64-17.0-20261204-official.zip
# 构建 add-on（base 哈希已与设备逐字节核对）
droidloom-gapps build --archive out/…/LiteGapps-arm64-17.0-20261204-official.zip \
  --sha256 dbf9553b08e4938f3f9a9dffbd5c7e664c01f3fc4679c086af873cfdc6bd78e3 \
  --base /tmp/dl-base/usr/lib/droidloom/images --output out/droidloom-gapps-r69b/addon \
  --aapt2 ~/android-dev/sdk/build-tools/36.0.0/aapt2 --apksigner ~/android-dev/sdk/build-tools/36.0.0/apksigner
# 上机（device-ctl put 双侧哈希）+ cell.json 加 gapps_dir + 清 data/metadata + uid 1001 会话启动
# 回滚：stop(+recovery) → 还原 cell.json → systemctl start droidloomd → droidloomctl restore - < 备份zst → 启动
```

**未做（显式）**：未装 PIF/伪装类对策；未登录任何 Google 账号；未改 slot、未刷分区、未重启整机；未动宿主代理/TUN（cell→Google 通路属环境性决策，留给用户）。
