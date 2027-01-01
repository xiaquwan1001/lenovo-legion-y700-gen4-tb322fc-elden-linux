# Limbus ZUXOS C1a/C1b/C2 证据重挖：12-25 rcap `.sealing_reports`/配置/时序 vs cell — 2026-12-30

- 任务：taskboard `t-20261230-d21507`（`[integrity][host] 12-25 ZUXOS rcap 证据重挖：.sealing_reports/配置/网络行为时序对照`）。
- 边界：**纯 host-only 数据分析**——零设备动作（未调用 `device-ctl`/`adb`/`ssh`/`fastboot`）、零外发、未 commit/push/stage、未改任何原始证据；只新增本草稿。
- 输入（只读）：`integrity/evidence/zuxos-risk-20261225/{probe-20261225a,probe-20261225b,limbus-baseline,collect}`、`play-integrity-20261225/limbus-baseline-after-store/`、`zuxos-cil-h0-20261230/raw`、`zuxos-b63-uprobe-20261230/attempt2/raw`、`zuxos-readonly-20261230/`、`cell-ftrace-20261230/`、`cell-uprobe-gates-20261230/`、`droidloom-limbus-run-20261228/`、`droidloom-e1e2-20261228-device/`、`droidloom-e8f-{device,uprobe}-20261230/`；参照既有报告 `gaming/limbus/reports/limbus-rootcap-{run,complete}-20261225.md`、`integrity/reports/limbus-droidloom-{20063-zuxos-diff,20063-zuxos-uprobe}-20261230.md`。
- 状态词仅用：已实证 / 未证实 / 未解 / 未上机 / 未部署。

## 0. 结论速览（数字先行）

> **后续勘误**：以下为当次路径与时序复核，不是最新任务清单。[三件 APK](../reports/cell-readonly-compare-20261230.md) 两侧 SHA-256 均一致。[离线对照](limbus-appsealing-config-source-20261230.md)确认 base.apk 内有 21 个 AppSealing 资产；路径无命中不代表包内没有资产。静态默认规则均允许目标 socket，生效配置与调用结果未证实。[主报告](../reports/limbus-droidloom-20063-zuxos-diff-20261230.md) §8 汇总后续证据。

1. **12-25 两个 probe 窗的 `.sealing_reports` app-family 路径访问集合（已实证）**：
   - `probe-20261225a`（1.118.0，`app_rows=11711`，paths.tsv 322 行/count 合计 4565）：**仅 1 个文件、1 次事件** = `.../.sealing_reports/com_ProjectMoon_LimbusCompany/2026-06-11AM053229.str`（`count=1`，`rcap_openat2`，`first_rel_s=0.460276`，落在 dump_window `[0.2, 2.8]` 区间内）；`.ro` / `.so.hkr` / `.hkr` / `.sealing_reports_info` 在 app-family 路径面 **0 次**。
   - `probe-20261225b`（1.122.0，`app_rows=78905`，paths.tsv 7169 行/count 合计 18815）：**`.sealing_reports` 相关 0 行 0 次**。
   - 与 cell 对照：cell 11 次有快照的 launch 中，`.ro` **11/11** 均新建且 `ErrCode=20061`；`.str` **7/11**；`.hkr` **9/11**（20059 或 20063）；`.so.hkr` **3/11**（20059 或 20063）。⇒ 题设「cell 每次 launch 必建 .str+.ro+(.so.hkr)」中「必建 .str」与证据不符（已实证不成立）；「`.ro` 恒 20061」成立。
2. **对 C1 的判读（未证实）**：12-25a 只有 `.str` 路径事件、无 `.ro/.so.hkr/.hkr`，**既不支持 C1a（`cfg+628==0` 压掉报告）为已证实，也不能证实「当时没触发」**。原因：12-25a 磁盘上实际有 `.str`+`.ro`（ErrCode=70036，报告记载），说明报告落盘并非全被 cfg 门压掉；而 paths.tsv 只含 app-family 行、无 pid/bucket 列、原始 trace 不在仓，写件也可能落在非 app-family 进程（AppZygote/isolated）或探针面外。**C1a/C1b/C2 仍为未证实/未解**。
3. **配置/资产来源（未证实）**：两个 ZUXOS 12-25 paths.tsv 中 **0** 条 `appsealing|libcovault|*.sPK`、**0** 条 `assets/AppSealing/*`、**0** 条 `.sealing_reports_info`；`assets` 命中仅 Unity 资源（b 16 行/29 次，全部 `split_UnityDataAssetPack.apk/assets/...` 与 `files/Assets/Sound/FMODBuilds`）。`shared_prefs` 仅 Firebase/GMS/Unity/`ASANRCollector` 等；**没有可定位 AppSealing cfg 的路径证据**。cell 侧有 syscall 路径 trace（`cell-ftrace-20261230/app-events.tsv`，1181 唯一路径）同样未出现 `assets/AppSealing`/`*.sPK`；两侧 cfg 来源均 **未证实**。
4. **netlink（未证实）**：12-25 探针面只有 `openat2`/`faccess` 文件路径 + libc 属性 uprobe（无 `socket/bind/send/syscall` 探针），paths.tsv 中 netlink/socket 计数 0 **只是未观测**，不是阴性。12-30 h0 logcat `avc=27` 中无 netlink/socket；attempt2 `avc=8` 中无 netlink；h0 的 `/proc/<pid>/net/netlink` 快照（19 行，pid 6626/6653 均无自有 socket）仅弱阴性，不能排除瞬态 socket；`dmesg` 被拒。⇒ ZUXOS app netlink 行为 **未证实**。
5. **时序/AppZygote/pid（已实证，勿混窗）**：12-25 18:43 基线主进程 **16346** + 第二 init **16416**（+0.693 s）；12-25 19:05 after-store 主进程 **19282** + `AppZygoteInit` **19352** + `ip_service` **19373**（1.0 s 后 `isolated not needed` 被杀）；12-30 attempt2 主进程 **5828** + AppZygote **6169** + `ip_service` **6198**；12-30 h0 主进程 **6626** + 子进程 **6653** + AppZygote **6712** + `ip_service` **6737**。题述「6169 与 16346/5828 穿插」实为跨窗拼合：6169/5828 属 12-30 attempt2，16346 属 12-25 18:43 基线，不是同一 launch。
6. **latch 前置判阳迹象（未证实）**：全部 ZUXOS 窗 `Kill Process=0`、无 signal 14/Alarm clock、logcat 除 init/ASBA/Initiate 外无 ErrCode 行；AppZygote/`ip_service` 退出一律是 Android `isolated not needed`/zygote 清理的 **signal 9**。唯一异常报告是 12-25a 1.118.0 的 `.ro ErrCode=70036`（`PackageManager2 size: 1 (RO)`，`Root_Detection` 空，hackTime 350–425 ms，不杀、无 `.hkr`）。**无第 10 位 latch 被置位的正面证据；但因 `cfg+628==0` 会吞掉判阳输出，也不能据此推出 latch=0** ⇒ C1b 仍 **未证实**。

---

## 1. Q1 — 12-25 两 probe 窗 `.sealing_reports` 访问 vs cell

### 1.1 数据口径与限制（先看，避免过度推断）

`paths.tsv` 由 `integrity/scripts/limbus-probe-analyze.py` 产出（已实证：读脚本 `write_outputs()`），列为 `count / category / first_rel_s / probe / path`：
- **只统计 app-family 行**（`if r["app"]`）；`non_app` 行（12-25a 405,012 行；12-25b 460,470 行）**不写入 paths.tsv**。app-family 由 `--app-match`/已知 pid + `/proc/<tid>` 枚举推断（`summary.json:app_pids_inferred`）。
- **无 pid、无 bucket 列**；每路径只保留 `first_rel_s`（全窗首次出现时刻相对 `t0=min(app ts)`）与一次命中的 probe 名；`count` 是该路径在整个 trace 的 app-family 路径事件总数（跨 in/dump/out 窗）。
- 原始 trace 路径见 `summary.json`（`device/out/limbus-rootcap-20261225/r3/trace-rcap2-norm.txt`、`device/out/limbus-rootcap-20261225b/r3r4/11-trace-rcap.txt`）；**本仓无 `device/out/limbus-rootcap-20261225*`**（`ls` 报 No such file or directory）⇒ 无法回查 pid/bucket/non_app。
- 探针面：kprobe `rcap_openat2`=`do_sys_openat2`、`rcap_faccess`=`do_faccessat`；uprobe 为 libc 属性读写（`pfind/pget/preadcb/pforeach/pserial`），**不含 socket/connect/send/syscall 类探针**（`gaming/limbus/patches/limbus-rootcap-r121-20261217/probes-stock-r121.spec:24-46`）。
- 12-25a = 1.118.0 首轮（无水无资源，报告 `gaming/limbus/reports/limbus-rootcap-run-20261225.md`）；12-25b = 1.122.0 完整资源轮（`limbus-rootcap-complete-20261225.md`）。

### 1.2 ZUXOS 12-25 访问集合（已实证，路径面）

| probe | APK | parsed_rows | app_rows | in/dump/out | `.sealing_reports` 路径行 | 文件 | 首次 rel (s) | probe | 备注 |
|---|---|---|---:|---:|---|---|---|---:|---|---|
| `probe-20261225a` | 1.118.0 (code 487) | 416,723 | 11,711 | 103 / 7,835 / 3,773 | **1**（count=1） | `com_ProjectMoon_LimbusCompany/2026-06-11AM053229.str` | 0.460276 | `rcap_openat2` | 仅 `.str`；无 `.ro/.so.hkr/.hkr/.sealing_reports_info` |
| `probe-20261225b` | 1.122.0 (code 514) | 539,375 | 78,905 | 247 / 1,279 / 77,379 | **0** | — | — | — | 全路径面无 `.sealing_reports*` |

同一 12-25 窗口的磁盘态（报告记载，非本次 paths 复算）：
- 1.118.0 首轮：每次 launch 生成 `.str`（`ErrCode=-1` / `LAUNCH`）+ `.ro`（`ErrCode=70036`，`msg=/#@!/PackageManager2 size: 1 (RO)`，`Root_Detection` 空，hackTime 350–425 ms），**无 `.hkr`**，不杀、存活 >5 min（`limbus-rootcap-run-20261225.md` §R2/§6）；该 `.ro` 原件不在仓（`device/out/...` 缺失）。
- 1.122.0 轮：启动前/后 `.sealing_reports` 均 0 文件，存活 70 s 标题页、`Kill Process=0`（`limbus-rootcap-complete-20261225.md` §0）。
- 12-25 25 s 基线（18:43，pid 16346）与 after-store 基线（19:05，pid 19282）：`sealing-pre.txt`/`sealing-post.txt` 只有 `rc=` 行、无任何文件行；`result.txt` 均 `seconds=25 kill_process_count=0 ps_lines=2 alive=yes`。

### 1.3 cell 每次 launch 的 `.sealing_reports` 新件集合（已实证，11 次有快照）

| # | 窗口/launch（文件时间戳/名称） | `.hkr` | `.ro` | `.str` | `.so.hkr` | 结果/动作 |
|---:|---|---|---|---|---|---|
| 1 | 12-28 `droidloom-limbus-run` (`AM031127.hkr` / `AM031138.*`) | 20059 | 20061 | — | 20059 | 另有 `requestExit.ext`/`working`；无 `.str` |
| 2 | 12-28 e1e2 pre-e1 (`PM025226`) | 20059 | 20061 | -1(LAUNCH) | — | `kill_20059=1` |
| 3 | 12-28 e1e2 e1 (`PM025247`) | 20059 | 20061 | -1(LAUNCH) | — | 同上 |
| 4 | 12-28 e1e2 post-e1 (`PM025307`) | 20059 | 20061 | -1(LAUNCH) | — | 同上 |
| 5 | 12-28 e1e2 e2 (`PM025327`) | 20059 | 20061 | -1(LAUNCH) | — | 同上 |
| 6 | 12-28 e1e2 post-e2 (`PM025348`) | 20059 | 20061 | -1(LAUNCH) | — | 同上 |
| 7 | 12-30 ftrace (`AM105049`) | — | 20061 | — | 20059 | 另新建 `requestExit.ext` |
| 8 | 12-30 e8f-uprobe (`PM042432`) | **20063** | 20061 | -1(LAUNCH) | — | `dead_ms=3627`、`kill_20063=1` |
| 9 | 12-30 e8f-device fg (`PM031412`) | **20063** | 20061 | 新建 | — | `dead_ms=3552` |
| 10 | 12-30 e8f-device bg (`PM031426`) | 20059 | 20061 | — | — | `dead_ms=6704` |
| 11 | 12-30 cell-uprobe-gates (`PM055206`) | — | 20061 | — | **20063** | `dead_ms=3628`、`kill_20063=1`、`removed=1` |

计数：`.ro` **11/11**（全部 `ErrCode=20061`）；`.str` **7/11**（出现时 `ErrCode=-1`/`LAUNCH`，634 B 或同构）；`.hkr` **9/11**（`Root_Detection=1`，20059 或 20063）；`.so.hkr` **3/11**（20059 或 20063，164 B 或 158 B）。
→ 题设「cell 每次 launch 必建 `.str`+`.ro`+(`.so.hkr/20063 或 20059`)」实测为：**`.ro` 每次必建（20061）已实证**；`.str` 仅 7/11；`.so.hkr` 仅 3/11；`.hkr` 9/11。

### 1.4 对 C1 的谨慎判读

- **已实证**：ZUXOS 12-25a 的 app-family 路径面只出现 1 次 `.str` openat2（`+0.460 s`），未出现 `.ro/.so.hkr/.hkr`；12-25b 全窗 0 次 `.sealing_reports` 访问。
- **已实证（对照）**：cell 每次有快照的 launch 都新建 `.ro`（`ErrCode=20061`，永不 20059/20063），即 `.ro` 的生成与 root 判定无关、更像每启动固定产物；`.hkr`/`.so.hkr` 才是携带 20059/20063 的检测报告。ZUXOS 12-25a 磁盘有 `.str`+`.ro`（70036）无 `.hkr`，说明它在 1.118.0 首轮是「有非 root 异常报告、无 root 判定 kill」。
- **未证实（C1a vs 没触发）**：`只出现 .str、无 .ro/.so.hkr` 与下列三种情形都相容，当前数据无法区分：
  1. 20059/20063 判定路径当时未触发（无报告可写）；
  2. C1a（`cfg+628==0` 在 `0x98ca0/0x98ca4` 跳过 report/alarm）——但 12-25a 的 `.str`+`.ro` 已被写出，说明并非所有报告都被压掉；
  3. `.ro`/`.so.hkr` 写在非 app-family 进程（12-25 1.122.0 基线已实证存在 AppZygote 19352 与 `ip_service` 19373 两个独立 pid）或落在 `openat2/faccess` 探针面之外，被 paths.tsv 过滤。
- **结论**：Q1 证据 **不支持 C1a 已证实**，也 **不支持「必然没触发」**；C1a/C1b 维持 **未证实**，总机制 **未解**。要闭合需 ZUXOS 侧完整 syscall 面（含非 app pid、socket）或 root 直读 `.sealing_reports`（见 §5）。

---

## 2. Q2 — ZUXOS AppSealing 启动读取的配置/资产/数据文件

### 2.1 ZUXOS 12-25 paths.tsv 分类计数（已实证）

| 模式（path 文本） | probe a rows / count | probe b rows / count | 说明 |
|---|---:|---:|---|
| `sealing_reports`（含 `.str`） | 1 / 1 | 0 / 0 | a 仅 `.str` |
| `sealing_reports_info` | 0 / 0 | 0 / 0 | 两侧均未观测 |
| `appsealing|libcovault|\.sPK` | 0 / 0 | 0 / 0 | 无 AppSealing 命名路径/资产包 |
| `/assets/`（任意） | 0 / 0 | 16 / 29 | 全部 Unity 资源：`split_UnityDataAssetPack.apk/assets/bin/Data/*` 与 `/storage/emulated/0/.../files/Assets/Sound/FMODBuilds/*` |
| `shared_prefs` | 7 / 32 | 10 / 31 | 见 §2.2 |
| `^/data/user/0/com.ProjectMoon.LimbusCompany` | 41 / 101 | 18 / 55 | 含 prefs/files/app_payload_lib/databases/.sealing_reports |
| `^/data/data/com.ProjectMoon.LimbusCompany` | 2 / 6 | 1 / 3 | 仅 `databases/google_app_measurement_local.db`、`files/datastore` |
| `config|policy|\.cfg|\.json|\.xml`（去 UnityCache/shared_prefs） | 25 行命中多为系统 GPU/配置与属性 | 10 行命中同 | 系统侧：`qgl_config.txt`、`adreno_config.txt`、`yamato_panel.txt`、`lgsi_systembarcolor_config.xml`、`performanceconfig.xml`、`vendor/etc/display/*.json`；**无 AppSealing 配置** |
| 应用侧 `*.json` | 1：`files/.crashlytics.v3/.../com.crashlytics.settings.json`；`files/PersistedInstallation...json`（Firebase） | 同左 + `files/Assets/Sound/FMODBuilds/voiceStatusInfo.json` | 均 Firebase/Unity |
| `libcovault` | 0 / 0 | 0 / 0 | 加载发生在 trace 起点前/非 openat2 面（cell syscall trace 有 1 次 faccessat） |

### 2.2 ZUXOS 读取的 `shared_prefs` 清单（已实证）

- probe a（7 行/32 次）：`FirebaseHeartBeatW0R...xml`（18）+ `.bak`（5）、`com.google.firebase.crashlytics.xml`（4）+ `.bak`（1）、目录 `shared_prefs`（2）、`ASANRCollector.xml`（1，`first_rel_s=0.066254`）+ `.bak`（1）。
- probe b（10 行/31 次）：`com.google.android.gms.measurement.prefs.xml`（10）+ `.bak`（3）、`com.ProjectMoon.LimbusCompany.v2.playerprefs.xml`（5）+ `.bak`（1）、`com.ProjectMoon.LimbusCompany_preferences.xml`（1）+ `.bak`（1）、`UNITY_STORED_NOTIFICATION_IDS.xml`（4）+ `.bak`（1）、`u_notification_data_986.xml`（4）+ `.bak`（1）。
- 两侧均无 `*appsealing*` / `*sealing*` / `*policy*` / `*config*` 命名的 shared_prefs。`ASANRCollector.xml` 同名件在 cell syscall trace 也出现（`SharedPreferenc-70061` `faccessat .../shared_prefs/ASANRCo...`，2310 前），但两仓均无内容快照 ⇒ 是否承载 AppSealing 配置 **未证实**。

### 2.3 应用私有目录其余路径（已实证，无 cfg 来源）

- `files/`：`generatefid.lock`、`PersistedInstallation.*.json`（Firebase Installation）、`.crashlytics.v3/.../{com.crashlytics.settings.json,open-sessions/*/report,start-time,initialization_marker,userlog}`、`datastore/firebase_session_*_data.preferences_pb`、`vkqcache.bin`、`vkqualitydata.vkq`、`splitcompat/<ver>/{native-libraries,verified-splits}`。
- `app_payload_lib/`：`com_ProjectMoon_LimbusCompany/{*.dex,oat}`、`*_empty_classes/*.zip`、`.com_ProjectMoon_LimbusCompany.meta`、`empty_classes.zip`（Unity 拆包载荷）。
- `databases/`：`google_app_measurement_local.db`。
- APK 侧：a 打开 `base.apk` 4 次（+0.416 s）、`split_config.arm64_v8a.apk` 4 次；b 打开 `base.apk` 20 次（+0.086 s）、`split_UnityDataAssetPack.apk` 487 次（+8.114 s 起）、`split_config.arm64_v8a.apk` 3 次。
- **未出现**：`assets/AppSealing/*.sPK`（既有内存 strings 证据提到该字符串，但路径事件 0）、任何 AppSealing 专用 config/policy 文件、任何服务端下载缓存目录（除 Firebase/Crashlytics/UnityCache 外无独立缓存）。

**判读（未证实）**：12-25 ZUXOS paths.tsv 不能定位 AppSealing cfg 的来源；cfg 可能嵌在 `base.apk` 资产/`libcovault-appsec.so` 只读数据或启动前已在内存中，也可能经其它加载路径（AssetManager/mmap）读取，均 **未证实**。因此「同 app 同 config」前提在路径面仍无证据。

### 2.4 cell 侧路径证据对照（已实证）

- `cell-ftrace-20261230/app-events.tsv`：8,688 行 syscall 路径事件（`openat 2013 / newfstatat 3482 / faccessat 492 / readlinkat 2700` 成对），1181 唯一路径；原始 trace 对路径字符串截断到 ~64 字节（如 `.sealing_reports_inf...`、`.sealing_reports/com...`），完整后缀无法从该 trace 读出（以 `.sealing_reports` 前后 sha 快照为准）。
- 关键词计数（`app-events.tsv`）：`sealing` 16 行、`shared_prefs` 100 行、`selinux` 3 行、`libcovault` 1 行、`assets` 1 行、`AppSealing` 0 行、`netlink` 0 行。
- `sealing_reports` 16 行：全部由 `n.LimbusCompany-70026`/`Thread-3-70063`/`FileObserver-70040`/`Thread-12-70191` 产生，含 `faccessat`（2）、`openat` 读写创建（多）、`newfstatat`（2）；覆盖 `.sealing_reports_info`、`.sealing_reports` 目录、`com...` 文件与 `working`。这与 ZUXOS 12-25（a 仅 1 次 `.str` openat2、b 0 次）形成**已实证差异**。
- cell 侧同样 **无** `assets/AppSealing`/`*.sPK`/AppSealing 专用 cfg 路径（`assets` 仅 1 行且为 Unity 相关语境）；`shared_prefs` 中亦有 `ASANRCo...`。
- cell 侧有 `Thread-3` 的 SELinux 文件访问（`/selinux_version` openat ×2、`/sys/fs/selinux/load` newfstatat ×1），ZUXOS 12-25 paths **0** 条 selinux 路径（见 §3）。
- **缺项说明**：cell 侧有 syscall 路径 trace（有，已实证）、但路径截断；ZUXOS 侧 12-25 有 path trace 但无 pid/bucket，12-30 ZUXOS 无 syscall trace（tracefs 受 root 门）。两侧「同 config」均 **未证实**。

---

## 3. Q3 — netlink / socket / 进程状态 / SELinux 访问

### 3.1 可观测面确认（已实证）

- 12-25 两个 probe 的 trace 只注册了：`k:rcap_openat2(do_sys_openat2)`、`k:rcap_faccess(do_faccessat)`、libc 属性 uprobe（`pfind/pget/preadcb/pforeach/pserial`）；`summary.json.app_probe_counts` 亦无任何 socket/syscall/netlink probe（a 桶含 `rcap_faccess/openat2/pfind/pforeach/pget/preadcb/pserial`；b 桶含 `faccess/openat2/pfind/pget/preadcb/pserial`）。
- 因此 paths.tsv 里 `netlink`/`socket` 文本命中 0（a=0、b=0）**不能当作「无 netlink 行为」的阴性证据**；`paths.tsv` 根本不覆盖网络 syscall。
- 12-30 ZUXOS 侧可用证据 = logcat（avc 文本）、`/proc/<pid>/net/netlink` 文本快照、`/proc/<pid>/status`（只读窗）；**无 syscall/ftrace 采集**（`uprobe_events`/`kprobe_events` 对 shell 只读，见 `zuxos-b63-uprobe-20261230` 报告）。

### 3.2 `/proc/<pid>/status` 与 `/proc`/`/sys` 敏感路径访问

| 项 | probe a（1.118.0） | probe b（1.122.0） |
|---|---|---|
| `/proc/self/status` | 0 | 1 行/1 次（`first_rel_s=10.190558`，`rcap_openat2`，out_of_window） |
| `/proc/self/maps` | 1 行/4 次（`+0.720480`，dump_window） | 0 |
| `/proc/modules` | 0 | 1 行/9 次（`+0.080049`，`rcap_openat2`） |
| `/sys/module*` | 0 | 6 行/7 次（`redfinger_audio` ×2、`vboxsf/{srcversion,notes,coresize,sections,uevent}` ×1，`+0.079984–0.080047`） |
| `/proc/self/mounts` / `mountinfo` | 0 / 0 | 0 / 0 |
| `/proc/self/environ` / `cmdline` | 0 / 0 | 0 / 0 |
| `/proc/kallsyms` | 0 | 0 |
| `/proc/self/task`（及 `/proc/<pid>/status` 线程枚举） | 57 行/1504 次 status 类（含 `/proc/self/task` 44 次） | 134 行/1704 次 status 类（`/proc/self/task` 23 次） |
| `/sys/fs/selinux*` 或 `/selinux_version` | **0** | **0** |
| `/system/etc/hosts` | 1 行/46 次（`+0.249858`） | 1 行/26 次（`+5.417818`） |

- 12-25 `collect/proc-status.txt`：`TracerPid: 0 / NoNewPrivs: 0 / Seccomp: 0 / Seccomp_filters: 0`——这是 **shell/采集侧** 读数，**不能代表 app**（12-25 报告亦注明）。
- 12-30 `zuxos-readonly` 只读窗（app 主进程 pid 6512）：HOST 从 `pull/logs/proc__6512__status.rejected.txt` 抽得 **`Seccomp: 2` / `Seccomp_filters: 1`**（`raw/proc-status-seccomp-extracted.txt`），与 cell 侧 app 同值（既有报告记录 cell `Seccomp: 2 / Seccomp_filters: 1`）——**已实证**；但 app seccomp filter 程序内容未读（**未证实**，C3 未解）。
- `/sys/fs/selinux` 访问：ZUXOS 12-25 paths 0 条（**未证实**其是否访问/返回值）；12-30 h0 logcat 的 avc 目标为 `device`、`build_bootimage_prop`、`sysfs module`、`cache`、`default_prop`，无 selinuxfs。cell `cell-ftrace` 则有 `/selinux_version`、`/sys/fs/selinux/load`（已实证，cell 侧）。

### 3.3 netlink 行为证据汇总

| 证据 | 内容 | 判读 |
|---|---|---|
| 12-25 paths.tsv | netlink/socket 0；探针面无 socket/syscall | **未观测/未证实**（不可当阴性） |
| 12-30 attempt2 logcat | `avc_lines=8`，`netlink_lines=0`（列出的 8 条 avc 无 netlink/socket） | 无 netlink 拒绝的阳性证据；dmesg 拒绝读，dontaudit 未排除 ⇒ 不足以证伪 |
| 12-30 h0 logcat | `avc_lines=27`（27 条为 read dir/file/lnk_file；无 netlink/socket）；`dmesg` 不可读 | 同上 |
| 12-30 h0 `raw/app-netlink.txt` | 对 pid 6626、6653 各输出 `/proc/<pid>/net/netlink` 19 行（两段相同）；owner Pid 列取值 `{0,1510,1597,1989,1991,2035,2042,2043,2045,2070,2106,2586,3227,5441,...}`，**无 6626 / 6653** | 弱阴性：采样时刻（20 s 窗结束后、force-stop 前）app 无持久 netlink socket；**不能排除判定瞬间的瞬态 socket** ⇒ 未证实 |
| 12-30 h0 `raw/appsealing-init.txt` | 7 行（pid 6626×4、6712×3），无 ErrCode/socket 行 | — |

**结论（未证实）**：ZUXOS AppSealing 在 12-25/12-30 是否调用 `socket(AF_NETLINK,...)`、是否成功、send 返回值均 **未证实**；现有全部证据都不能替代根权限下的 uprobe/syscall trace（§5）。

---

## 4. Q4 — 12-25 与 12-30 的 AppSealing 初始化 / AppZygote / 报告 / 存活时序对照

### 4.1 各窗口 pid 与事件（已实证；pid 按窗隔离，勿交叉）

| 窗（日期/证据根） | 主进程 pid | AppSealing init（主） | 第二 init / AppZygote preload | 隔离服务 (`ip_service`) | `.sealing_reports`（磁盘/日志） | Kill/存活 |
|---|---|---|---|---|---|---|
| 12-25 18:43 `limbus-baseline`（只存 `-s AppSealing:V`） | **16346**（`18:43:50.543–.571` 5 行含 `[JAVA] AppSealingLoader`/BUILD/DATE/ASBA/Initiate） | 已实证 | **16416** `18:43:51.236–.255`（4 行，无 JAVA loader 行；+0.693 s）——角色未存全量 logcat ⇒ **未证实**（形态同 AppZygote） | 未存 | `sealing-pre rc=0`/`post rc=1` 均无文件行（0 文件） | `Kill Process=0`；ps 2 行（16346+16364）；alive=yes（25 s） |
| 12-25 19:05 `limbus-baseline-after-store`（有 full logcat） | **19282**（`19:05:29.891–.911`，5 行含 loader） | 已实证 | **19352** `AppZygoteInit`：`19:05:30.515` begin、`.521–.545` AppSealing BUILD/ASBA/Initiate、`.547` done（+0.61 s） | **19373** `Start proc` `19:05:30.565`；`19:05:31.588` `Killing ... isolated not needed` | 0 文件（pre/post 无文件行） | `Kill Process=0`；ps 2 行（19282+19300）；alive=yes（25 s） |
| 12-25a 1.118.0 probe（`probe-20261225a`；报告） | 本仓无该窗 pid 记录（`app_pids_inferred` 含 15146…15300 共 40 个 tid） | 报告已实证（AppSealing 2.35.1.0 载入） | 未记录 | 未记录 | 每次 launch `.str`(-1) + `.ro`(**70036**, hackTime 350–425 ms)，无 `.hkr`；本 trace app 面 `.str` openat2 1 次 @+0.460 s | `Kill Process=0`；存活 >5 min |
| 12-25b 1.122.0 probe（`probe-20261225b`；报告） | **28481**（报告，+线程 28534） | 已实证 | 未记录 | 未记录 | 路径面 0 次 `.sealing_reports`；磁盘空；存活 70 s 标题页 | `Kill Process=0` |
| 12-30 attempt2 `zuxos-b63-uprobe`（`attempt2/raw/logcat-dump.txt`） | **5828**（`05:15:10.711 Start proc`；**无任何 AppSealing 日志行**） | 主进程 0 行（未打印 init） | **6169** AppZygote：`11.227 Forked`、`11.279` begin、`11.283–.297` BUILD/DATE/ASBA/Initiate（`AppSealing:` 4 行，无 JAVA loader；全 logcat `AppSealing` 子串计数 11、含非 tag 行）、`11.298` 载入 `libcovault-appsec.so`、`11.299` done；`05:15:17.350` exited **signal 9** | **6198** `11.312 Start proc`；`12.331 Killing ... isolated not needed`；`12.341` exited signal 9 | 不可读（shell Permission denied/run-as not debuggable） | `kill_process_lines=0`；alive 8.4 s（`alive_at_end=1`）；avc=8；netlink_lines=0 |
| 12-30 h0 `zuxos-cil-h0`（`raw/logcat-dump.txt`） | **6626**（`05:15:16.072 Start proc`、`.127` loader、`.135–.145` BUILD/DATE/ASBA/Initiate、`.146` 载入 libcovault）；子进程 **6653** | 已实证（4 行/init 文件） | **6712** AppZygote：`16.822 Forked`、`16.874` begin、`16.880–.891` BUILD/DATE/ASBA/Initiate、`16.892` 载入 libcovault、`16.893` done（+0.75 s）；`16.907` 派生 6737；`22.947` 自身 exited **signal 9** | **6737** `16.909 Start proc`；`17.928 Killing ... isolated not needed`；`17.940` exited **signal 9** | 不可读（同窗 shell 限制） | `kill_process_lines=0`、`limbus_died_lines=0`；主进程存活至 20 s 窗末（`ps-after` 6626+6653）；avc=27；netlink 0 |
| 12-30 `zuxos-readonly` | **6512**（子 6535） | 未抓 logcat（本窗只读 pull，无 logcat 证据） | 未抓 | 未抓 | 未读（严格不读不写不删） | 12.04 s 后仍存活（`ps` 2 行）；`Seccomp:2 / filters:1` |

**pid 混窗澄清（已实证）**：题述「12-25 初次基线里 AppZygote 6169 与主进程 16346/5828 等穿插」中——**6169 与 5828 同属 12-30 attempt2**；**16346 属 12-25 18:43 基线**（其同窗第二 init 是 16416）；**12-30 h0 同窗为 6626 / 6653 / 6712 / 6737**；**12-25 19:05 after-store 为 19282 / 19352 / 19373**。四组不同窗口，不得互相拼接。

### 4.2 是否存在「latch 前置检查判阳」的迹象

- **已实证（阴性迹象）**：所有 ZUXOS 窗 `Kill Process` 行数 0（h0=0、attempt2=0、12-25 baseline=0、after-store=0）；无 `ErrCode=20059/20063` 日志行（AppSealing logcat 仅 init/ASBA/Initiate 与 `ZuiAutoRunManager` 提及 `AppSealingIPService`）；无 signal 14/Alarm clock 记录；主进程均存活到观测窗末（25 s / 70 s / 8.4 s / 20 s / 12.04 s）。
- **已实证（进程退出但非 alarm）**：ZUXOS 的 AppZygote（6169/6712）与 `ip_service`（6198/6737）退出均为 **signal 9（Killed）**；其中 `ip_service` 在启动约 1 s 后即被 `ActivityManager ... isolated not needed` 系统杀掉，AppZygote 在其子进程退出后约 5 s 退出。这些与 Android 隔离进程/预加载生命周期一致，**没有 alarm(14) 证据**。
- **已实证（唯一异常报告）**：12-25a 1.118.0 的 `.ro ErrCode=70036`（`msg=PackageManager2 size: 1 (RO)`，hackTime 350–425 ms，`Root_Detection` 空，无 `.hkr`，不杀）。这证明 ZUXOS 在 1.118.0 曾出现「非 root 异常判定结果仍可写进 `.ro` 且不触发 kill」的形态；但它发生在 1.118.0 首轮无资源环境，是否对应 latch bit 0x10/更早检查，**未证实**。
- **未证实/不能推断**：若 C1a/C1b 的 `cfg+628==0` 成立，任何更早检查判阳都会静默置 latch bit 0x10（`cf220`+flip 执行、report/alarm 被 `0x98ca0/0x98ca4` 跳过），运行期只表现为「无 Kill、无日志、无 `.hkr`」——与本次所有 ZUXOS 观测完全同形。因此：**当前数据既无 latch 判阳的正面证据，也不能由「无 Kill/无 ErrCode/无 hkr」推出 latch=0** ⇒ C1b **未证实**、根因 **未解**。
- **混杂因素（未证实）**：执行载体不同——cell E8-F 窗的 init + 20063 + kill 全在主进程 pid 1455（既有报告），而 ZUXOS attempt2 的 init 只在 AppZygote 6169、主进程 5828 无 init 行；h0 则主进程 6626 与 AppZygote 6712 都有 init 行；12-25 19:05 亦然（19282 + 19352）。AppZygote preload 是否继承/写入 state/latch、是否单独执行判定，**未证实**（H6 执行载体差异）。

---

## 5. Q5 — 未解项当轮证据清单（历史）（已有数据可闭合 vs 必须 root / 新窗口）

> 状态口径：已实证 / 未证实 / 未解 / 未上机 / 未部署。

| # | 证据项 | 当前结论（状态） | 已有数据能否闭合 | 下一步（根/窗需求） |
|---:|---|---|---|---|
| 1 | ZUXOS 12-25a/b `.sealing_reports` app-family 路径集合 | a=仅 `.str`×1@+0.460 s；b=0（**已实证**） | 能（本报告 §1.2） | — |
| 2 | 12-25a/b 非 app-family pid 与 bucket（AppZygote/isolated 是否写 `.ro/.so.hkr`） | **未证实**（paths.tsv 无 pid/bucket；raw trace 不在仓） | 不能 | 找回 `device/out/limbus-rootcap-20261225*/` 原始 trace（host-only 回收即可，无需上机）；否则需 ZUXOS 新 syscall trace 窗（见 #7） |
| 3 | cell 每次 launch 的 `.sealing_reports` 新件与 ErrCode 分布 | `.ro` 11/11=20061、`.str` 7/11=-1、`.hkr` 9/11、`.so.hkr` 3/11（**已实证**） | 能（§1.3） | — |
| 4 | 12-25a `.ro`(70036) 字段与 `.str` 原件 | 报告记载 **已实证**；原件不在仓（**未证实** 原件级） | 不能（原件缺） | 若需原件：从 `device/out/limbus-rootcap-20261225*/` 回收；否则标注报告级证据 |
| 5 | ZUXOS `.sealing_reports` 当前文件列表与内容 | **未证实**（shell `/data/data/...` Permission denied；`run-as` not debuggable） | 不能 | **新 ZUXOS 窗 + root**（恢复 KSU/`su` 后只读列目录/取内容与 sha） |
| 6 | ZUXOS `cfg+628/629`、latch bit `0x10`、20063 块逐门运行期值 | **未证实**（C1a/C1b/C2 未解） | 不能 | **root + uprobe**（复用 `zuxos-b63-uprobe-20261230/scripts/zuxos-b63-probe.sh`；至少 `0x98068/0x98078`、`0x98c84/0x98ca0/0x98ca4`、`0x93ce4`、`0x98a04` 等；需 device 锁与批准） |
| 7 | ZUXOS app netlink syscall/socket 行为（socket/send 返回值） | **未证实**（12-25 探针面无 socket；h0 仅 20 s 后 `/proc/net/netlink` 快照无自有 socket + avc 无 netlink + dmesg 拒） | 不能 | **root + uprobe** `0x9f0a4/0x9f0dc/0x9f0e4/0x98c4c/0x98c50/0x98c54`；或 root 下 syscall trace + `dmesg` 读 avc |
| 8 | ZUXOS app syscall 全路径面（含非 app pid、`/sys/fs/selinux`、`/selinux_version`、`/proc/self/mounts` 等） | **未证实**（12-25 仅 openat2/faccess+属性；12-30 ZUXOS 无 syscall trace） | 不能 | **root + tracefs syscall 事件**（对照 `cell-ftrace-20261230` 口径，采集 openat/faccessat/newfstatat/readlinkat/socket 等） |
| 9 | ZUXOS app `/proc/<pid>/status` 的 Seccomp/过滤器内容 | `Seccomp:2 / Seccomp_filters:1` 与 cell 同值（**已实证**）；filter 程序内容 **未证实**（C3 未解） | 部分能（值已取） | filter 内容需 **root** 读 `/proc/<pid>/syscall` 不适用，需 ptrace/内核态或 seccomp 工具；至少先记 C3 未解 |
| 10 | ZUXOS loaded binary policy vs CIL | 已拉 `/odm/etc/selinux/precompiled_sepolicy`（1,372,733 B，sha `5027ac06…93880`），setools 核对 `untrusted_app` netlink_route_socket allow、无 dontaudit（**已实证**，见 `limbus-zuxos-readonly-window-20261230.md` §3）；运行期 `/sys/fs/selinux/policy` 直读仍 **未证实** | 磁盘面能（已有证据） | 运行期直读需 root（低优先） |
| 11 | 12-25/12-30 AppZygote 是否继承/触发 state/latch（H6） | **未证实** | 不能 | **root + uprobe** 同时挂主进程与 AppZygote pid（如 6626/6712 同类），或新窗抓 preload 路径 |
| 12 | 「同 app 同 config」：APK sha / AppSealing 配置态 | ZUXOS 3 个 APK sha 已取（**已实证**，readonly manifest：base `27ebaf49…a439df`、UnityData `36bb68e0…4114c`、arm64 `a37db600…7d4c18`）；cell APK sha 与两侧 cfg/表同值 **未证实** | 部分能（ZUXOS 侧） | cell 侧只读窗取 cell APK sha（可与 ZUXOS 对照）；cfg/表同值需 root 读内存结构 |
| 13 | 12-25 1.122.0 基线 `16416`（18:43）角色 | **未证实**（仅 `-s AppSealing:V` 日志，缺全量 logcat） | 不能（证据未留存） | 新 ZUXOS 窗抓全量 logcat 复核（可无 root） |
| 14 | 12-25 cell 侧 `droidloom-limbus-run` 与 e1e2 各窗统一性 | 已实证（§1.3） | 能 | — |

**可仅靠已有数据闭合的**：#1、#3、#10（磁盘策略面）、#12（ZUXOS APK sha 部分）、#14、以及 12-25/12-30 时序/avc 文本统计（§4、§3）。
**必须 root 或新窗口的**：#2（若原 trace 不可回收）、#4（原件回收）、#5、#6、#7、#8、#9（filter 内容）、#11、#12（cell sha/配置同值）、#13。
**人工门（已实证，勿再试）**：ZUXOS a 槽当前无可用 root（`su` 不存在、`/proc/modules` 无 kernelsu、`adb root` 拒、`uprobe_events` Permission denied、`/sys/fs/selinux/policy` 拒读）⇒ 上述 root 项均为人工门阻塞；恢复 root 属写设备/用户决策，本任务不涉及（**未上机/未部署**）。

---

## 6. 复现命令（host-only，全部只读）

```sh
# Q1 — ZUXOS 12-25 访问集合
python3 - <<'PY'
import csv
for t in ['a','b']:
    p=f'integrity/evidence/zuxos-risk-20261225/probe-20261225{t}/paths.tsv'
    rows=list(csv.DictReader(open(p),delimiter='\t'))
    hit=[r for r in rows if 'sealing_reports' in r['path']]
    print(t, 'rows',len(rows),'sum',sum(int(r['count']) for r in rows),'sealing',hit)
PY
grep -n sealing_reports integrity/evidence/zuxos-risk-20261225/probe-20261225{a,b}/paths.tsv
# 12-25 基线与报告面
cat integrity/evidence/zuxos-risk-20261225/limbus-baseline/{result.txt,sealing-pre.txt,sealing-post.txt,ps.txt}
# cell 新件（11 次快照；列出新文件名）
for s in integrity/evidence/{droidloom-e1e2-20261228-device/device-results/*/summary.txt,droidloom-e8f-device-20261230/device-results/*/summary.txt,droidloom-e8f-uprobe-20261230/device-results/capture/summary.txt,cell-uprobe-gates-20261230/device-results/capture/summary.txt}; do
  echo "== $s"; grep -m1 new_sealing_files "$s"; done
cat integrity/evidence/droidloom-limbus-run-20261228/com_ProjectMoon_LimbusCompany/*

# Q2 — 配置/资产/数据路径
python3 - <<'PY'
import csv,re
for t in ['a','b']:
    rows=list(csv.DictReader(open(f'integrity/evidence/zuxos-risk-20261225/probe-20261225{t}/paths.tsv'),delimiter='\t'))
    for pat in [r'sealing_reports',r'sealing_reports_info',r'appsealing|libcovault|\.sPK',r'/assets/',r'shared_prefs',r'^/data/user/0/com\.ProjectMoon\.LimbusCompany',r'^/data/data/com\.ProjectMoon\.LimbusCompany']:
        h=[r for r in rows if re.search(pat,r['path'])]
        print(t,pat,len(h),sum(int(r['count']) for r in h))
PY
grep -inE "/assets/|shared_prefs|sealing_reports|appsealing|libcovault|\.sPK" integrity/evidence/zuxos-risk-20261225/probe-20261225{a,b}/paths.tsv
# cell syscall trace 对照（路径被 trace 截断到 ~64B）
head -3 integrity/evidence/cell-ftrace-20261230/app-events.tsv
grep -c sealing_reports integrity/evidence/cell-ftrace-20261230/app-events.tsv   # 16
grep -c netlink         integrity/evidence/cell-ftrace-20261230/app-events.tsv   # 0

# Q3 — netlink/proc/selinux
for t in a b; do f=integrity/evidence/zuxos-risk-20261225/probe-20261225$t/paths.tsv
  for pat in '/proc/self/status' '/proc/self/maps' '/proc/modules' '/sys/module' '/sys/fs/selinux' '/selinux_version' '/proc/self/mounts'; do
    printf "%s %-20s %s\n" "$t" "$pat" "$(grep -c "$pat" "$f")"; done; done
cat integrity/evidence/zuxos-cil-h0-20261230/raw/app-netlink.txt
grep -aE "avc: *denied|netlink" integrity/evidence/zuxos-cil-h0-20261230/raw/logcat-dump.txt | head
cat integrity/evidence/zuxos-cil-h0-20261230/raw/{h0-summary.txt,appsealing-init.txt}
cat integrity/evidence/zuxos-readonly-20261230/raw/proc-status-seccomp-extracted.txt

# Q4 — 时序与 pid（按窗）
cat integrity/evidence/zuxos-risk-20261225/limbus-baseline/logcat-appsealing.txt
cat integrity/evidence/play-integrity-20261225/limbus-baseline-after-store/logcat-appsealing.txt
grep -aE "AppZygote|AppSealingLoader|ASBA:|Initiate AppSealing|Kill Process|has died|exited due to signal" \
  integrity/evidence/play-integrity-20261225/limbus-baseline-after-store/logcat-full.txt
grep -aE "Start proc .*LimbusCompany|AppZygoteInit|BUILD VERSION|ASBA:|Initiate AppSealing|Kill Process|exited due to signal|Start proc .*ip_service" \
  integrity/evidence/zuxos-cil-h0-20261230/raw/logcat-dump.txt
grep -aE "Start proc .*LimbusCompany|AppZygoteInit|BUILD VERSION|ASBA:|Initiate AppSealing|Kill Process|exited due to signal|Start proc .*ip_service" \
  integrity/evidence/zuxos-b63-uprobe-20261230/attempt2/raw/logcat-dump.txt
```

---

## 7. 当轮状态（后续勘误见 §0）

- **已实证**：12-25a app-family 路径面仅 `.str` 1 次（+0.460276 s）；12-25b 0 次；cell 11 次快照的 `.ro`（11/11=20061）/.str（7/11=-1）/.hkr（9/11）/.so.hkr（3/11）分布；ZUXOS 12-25 路径面无 AppSealing cfg/资产来源；12-25/12-30 各窗主进程/AppZygote/ip_service pid 与存活/退出信号 9；所有 ZUXOS 窗 `Kill Process=0`、无 signal 14；12-25a 报告记载 `.ro 70036`；ZUXOS `Seccomp:2 / Seccomp_filters:1` 与 cell 同值；ZUXOS `/odm` 预编译策略 netlink 允许面与 CIL 一致（readonly 报告）。
- **未证实**：C1a（`cfg+628==0` 吞 20063 report/alarm）；C1b（更早检查判阳→latch bit0x10=1）；C2（cfg 640/641/642 等差异）；ZUXOS app netlink/socket 行为；ZUXOS `.sealing_reports` 运行期内容/列表；ZUXOS `/sys/fs/selinux`、`/selinux_version` 访问；AppSealing cfg 文件/来源；AppZygote 是否继承 state/latch（H6）；12-25 18:43 第二 init 16416 的进程角色；两侧「同 app 同 config」（cell APK sha、cfg 同值）。
- **未解**：ZUXOS 不报 20063 的机制（C1a/C1b/C2/C3 候选均未定）。
- **未上机 / 未部署**：本任务零设备动作；任何 root/新 ZUXOS 窗、cell 补采窗、uprobe 方案均 **未上机、未部署**。
- **零改动确认**：本文件为唯一新增；未改原证据、未 commit/push/stage。
