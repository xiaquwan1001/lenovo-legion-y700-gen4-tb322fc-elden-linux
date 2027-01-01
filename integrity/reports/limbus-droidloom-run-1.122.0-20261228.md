# droidloom cell 实跑 Limbus 1.122.0：AppSealing 启动早期触发 Root_Detection=1 / 20059（2026-12-28）

- 任务：taskboard `t-20261228-446d55`（承接 `t-20261228-56f6c3`）
- 来源：`integrity/reports/limbus-risk-control-zuxos-20261225.md` §0/§4；`integrity/reports/limbus-droidloom-surface-probe-20261227.md`；历史基线 = 1.118.0 在 cell 被判 `Root_Detection=1/20059`
- 设备：TB322FC/elden，Linux 槽 `_b`（`device-ctl who` 在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，host `elden`，boot_id `d7658960-…`，`uptime -s` 2026-12-27 14:19:28）
- cell：`cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；adb `10.177.0.2:5555`；Android 17 / SDK 37；`ro.build.fingerprint=Lenovo/droidloom_elden/elden:17/CP2A.260605.016/15885347:user/release-keys`
- 边界：**未写分区/GPT/boot/固件；未 ptrace/Frida/LD_PRELOAD；未写/删 `.sealing_reports`（只读读取/只读拷出；文件由 app 自身创建）；未切槽/未重启主机；设备写入 = cell 安装 Limbus 包（包名 `com.ProjectMoon.LimbusCompany`，versionCode 514/1.122.0；留在盘面）+ 平板 `/tmp` 临时件（已删）+ `fixture-readback-restore` 脚本（已删）；零外发、未 commit/push**。
- 证据根：`integrity/evidence/droidloom-limbus-run-20261228/`（`tablet-tmp/{logcat-dump.txt,logcat-live.txt,appsealing-extract.txt,launch.txt,am-start.txt,alive-samples.txt,summary.txt,top-activity-t5.txt,top-activity-end.txt,screen-t5.png,ps-after.txt}`、`com_ProjectMoon_LimbusCompany/{2026-12-28AM031127.hkr,2026-12-28AM031138.so.hkr,2026-12-28AM031138.ro,requestExit.ext}`、`restore/screen-teardown-droidloom-limbus-run.txt`）

## 0. 结论（数字先行）

1. **安装成功**：host 备料三 split（`device/out/limbus-from-vivo-20261225/apk/`：base 34,559,864 B sha256 `27ebaf49…39df`；split_config.arm64_v8a 70,592,496 B sha256 `a37db600…4c18`；split_UnityDataAssetPack 1,450,719,451 B sha256 `36bb68e0…114c`）上传到平板 `/tmp`（远端 sha 三件与 host 一致）后 `adb -s 10.177.0.2:5555 install-multiple -r base.apk split_config.arm64_v8a.apk split_UnityDataAssetPack.apk` = **Success**（`install_rc=0`，2026-12-28T03:09:39Z→03:09:46Z）。读回：`package:com.ProjectMoon.LimbusCompany`、`versionName=1.122.0` `versionCode=514`、`primaryCpuAbi=arm64-v8a`、`splits=[base, UnityDataAssetPack, config.arm64_v8a]`；cell `/data` 可用 151G→150G（host `/` 28G→30G used）。**19G 的 vivo `/data/media/0/Android/data/com.ProjectMoon.LimbusCompany` 资产目录未复制**（不需要：AppSealing 早期判定不依赖它；标题页/资源完整性亦未到达）。
2. **AppSealing 启动早期即触发：`Root_Detection=1` / `ErrCode=20059` / `hackingDetectedTimeFromLaunch=81 ms`**（AppSealing 2.35.1.0，与 ZUXOS 12-25 同版本）：
   - logcat（pid 1825，t0=`03:11:27.450Z`）：`03:11:27.507` `AppSealing: BUILD VERSION : 2.35.1.0` / `Initiate AppSealing Security : ARM64`；**`03:11:27.636` `E AppSealing: !!!!!!!!!!! Kill Process ..........................[20059]`**（t0+0.186 s；距 AppSealing 初始化 +0.129 s）。
   - `.sealing_reports/com_ProjectMoon_LimbusCompany/2026-12-28AM031127.hkr`（779 B，创建 03:11:27.6397Z）逐字含：`Root_Detection$%^1`、`Emulator_Detection$%^`（空）、`KERNEL_VER$%^7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`、`ErrCode$%^20059`、`msg$%^[20059] Launching the App on rooting device is not allowed. The APP will be closed./#@!/-1 / 0`、**`hackingDetectedTimeFromLaunch$%^81`**。
   - 二次触发（同包 `:alert_dialog` 之后的 job bound-service 进程 pid 2278，03:11:38.155 起）：`03:11:38.317` 再出 `Kill Process [20059]`；`2026-12-28AM031138.so.hkr`（164 B）`ErrCode$%^20059` + 同 msg；`2026-12-28AM031138.ro`（89 B）`ErrCode$%^20061` msg `Error - -3 / 0`。
3. **进程族 / 存活时长**：主进程 `com.ProjectMoon.LimbusCompany` pid 1825（ActivityManager Start proc 03:11:27.480，line 18）+ phantom 1840（first seen t0+0.229 s）+ app zygote pid 1911（AppSealing 预加载，03:11:28.022 起，03:11:34.072 被 SIGKILL，`Zygote: Process 1911 exited due to signal 9 (Killed)`）+ `:ip_service:AppSealingIPService` pid 1938（03:11:28.046 起，03:11:29.056 `isolated not needed` 被杀）；AppSealing 弹 `com.inka.appsealing.AppSealingAlertDialog`（03:11:29.475 START、03:11:29.546 Displayed +73 ms、`requestExit.ext` 03:11:29.522 写入 1 B `0x00`）；**`03:11:30.027` pid 1825 自身 `Process: Sending signal. PID: 1825 SIG: 9`，03:11:30.056 死亡（`Process com.ProjectMoon.LimbusCompany (pid 1825) has died: cch CEM`，logcat-dump.txt:829）⇒ 自 t0 存活 2.606 s、自 Start proc 2.576 s、自首次见到 2.376 s**；`com.ProjectMoon.LimbusCompany:alert_dialog` pid 2075 于 03:11:39.549 死亡；pid 2278 于 03:11:41.337 死亡（存活 ~3.18 s）。收尾时 `ps -A | grep [L]imbusCompany` = `no_limbus_proc`，top resumed = `com.android.droidloom.home/.HomeActivity`。
4. **未到标题页**：全程 top resumed 在 03:11:29.475–03:11:39.5 是 `AppSealingAlertDialog`（`top-activity-t5.txt`），之后回 home；Unity 仅见初始化日志（`Unity: prevState : None, nextState : PlayVideo`、`Auth state changed`），没有标题/正文画面；`screen-t5.png` 仅记录 `AppSealingAlertDialog` 期间画面（未作视觉内容解释）。另 logcat 有 `GooglePlayServicesUtil: ... requires the Google Play Store, but it is missing.`（cell 无 GMS/Vending），但 AppSealing 的 81 ms / 20059 发生在它之前，**不与 GMS 归因**。
5. **`.sealing_reports` 合规**：启动前 cell 无 `com.ProjectMoon.LimbusCompany` 包/数据目录（`limbus_pkg=ABSENT`，host 数据目录不存在）；启动后 app 自身创建 `.sealing_reports/{working, com_ProjectMoon_LimbusCompany/{…hkr, …so.hkr, …ro, requestExit.ext}}` 共 5 个文件 + `.sealing_reports_info/` 4 个文件。本轮仅只读读取并 `scp` 拷出；**未写/未删任何 `.sealing_reports` 原件**；收尾 sha256 与本地副本一致（hkr `930e6b33…56a9`、ro `33b2e024…6263`、so.hkr `e36c4d2b…9aea`、requestExit.ext `6e340b9c…01d`、working `e3b0c442…b855`）。
6. **未做行为级单变量（T3 已证 cell-config 层无杠杆；本轮未重建/补丁 supervisor/init/内核）**：本轮有同包两次独立触发（pid 1825 与 2278）互作重复；未做「改一项 → A/B/阴性对照」。C1–C4 的可行实验设计/门槛见 `integrity/reports/limbus-droidloom-c1-c4-single-var-20261228.md` §1。
7. **收尾读回正常**：平板 `/tmp/limbus-*`、`/tmp/fixture-*.sh` 已删并复查不存在；cell `/data/local/tmp` 仅遗留 2026-12-20 两个 sha 文件（未新增/未删旧件）；Limbus 包保留 `package:com.ProjectMoon.LimbusCompany`（versionName 1.122.0）；`droidloomctl status` = Android is ready；`device-ctl who` 在线（Linux）active slot `_b`；boot_id `d7658960-…` 未变（host 未重启）；`fixture-screen-teardown.sh --mode blank` = PASS（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`）。

## 1. 时间线（UTC，logcat threadtime 与本地采集对齐）

| 时刻/相对 | 事件 | 来源 |
|---|---|---|
| 03:09:39–03:09:46 | `install-multiple -r` Success；包读回 1.122.0/514/arm64-v8a/3 splits | install 命令输出；README §0.1 |
| 03:11:27.450 (t0) | 脚本发 `am start -n com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity`（rc=0） | `tablet-tmp/am-start.txt`、`launch.txt` |
| 03:11:27.507 | `AppSealing: BUILD VERSION : 2.35.1.0`（pid 1825，line 37） | logcat-dump.txt:37 |
| t0+0.069 | `AppSealing: Initiate AppSealing Security : ARM64 (Core Version = C220605-002)`（pid 1825，03:11:27.519，line 40） | `logcat-dump.txt:40` |
| t0+0.186 | **`E AppSealing: Kill Process [20059]`**（pid 1825 tid 1849） | `logcat-dump.txt:45` |
| t0+0.189 | `.hkr` 落盘（`Root_Detection=1`/`ErrCode=20059`/`hackingDetectedTimeFromLaunch=81`） | host 原文件 mtime 03:11:27.6397 |
| t0+0.229 | 采样首次看到 pid 1825 | `launch.txt`、`alive-samples.txt` |
| t0+0.620 | `ActivityTaskManager: Displayed com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity for user 0: +605ms`（03:11:28.070，line 214） | `logcat-dump.txt:214` |
| t0+2.025 | `AppSealingAlertDialog` START（uid 10105）；03:11:29.546 Displayed +73 ms（line 763） | `logcat-dump.txt:714-763` |
| t0+2.072 | `requestExit.ext` 落盘（1 B 0x00） | host 原文件 mtime 03:11:29.522 |
| t0+2.577 | `Process: Sending signal. PID: 1825 SIG: 9`（03:11:30.027，app 自身发 SIGKILL） | `logcat-dump.txt:825` 邻域 |
| t0+2.606 | 主进程 pid 1825 死亡（`Process … (pid 1825) has died: cch CEM`，line 829；`Zygote: Process 1825 exited due to signal 9` 03:11:30.057） | `logcat-dump.txt:829-833` |
| t0+10.705 | `Start proc 2278:com.ProjectMoon.LimbusCompany… for bound-service {AppMeasurementJobService}`（03:11:38.155，line 939） | `logcat-dump.txt:939` |
| t0+10.867 | 二次 `Kill Process [20059]`（pid 2278，03:11:38.317，line 966），写 `.so.hkr`(20059)/`.ro`(20061) | `logcat-dump.txt:966`；host 文件 mtime 03:11:38.317 |
| t0+13.887 | pid 2278 死亡（03:11:41.337，line 1138）；采样循环结束 03:11:41.449 | `logcat-dump.txt:1138`；`launch.txt` |
| 03:11:27–03:11:42 | 全程 top resumed = AppSealingAlertDialog → 之后 HomeActivity；未到标题页 | `top-activity-t5.txt`/`top-activity-end.txt` |

## 2. 判据三口径（验收）

| 口径 | 读数 | 证据 |
|---|---|---|
| logcat / 进程族 | pid 1825(+1840)、1938(ip_service，isolated not needed 被杀)、2075(alert_dialog)、2278(+2297)；收尾 `no_limbus_proc` | `tablet-tmp/logcat-dump.txt`、`ps-after.txt`、`alive-samples.txt`、`summary.txt` |
| AppSealing 日志 + `.sealing_reports`（只读） | `Kill Process [20059]` ×2；`.hkr` `Root_Detection=1`、`ErrCode=20059`、`hackingDetectedTimeFromLaunch=81`；`.so.hkr` 20059；`.ro` 20061 | `tablet-tmp/appsealing-extract.txt`、`com_ProjectMoon_LimbusCompany/…` |
| 存活时长 | 主进程自 t0 2.606 s（自 first seen 2.376 s）；`.hkr` 判定时间 81 ms；二次进程 ~3.18 s | `tablet-tmp/launch.txt`（注：脚本内 awk 转义失败导致 `survival_since_t0=` 空；本报告数值由 logcat 时间戳与 `t0_epoch=1798427487.450` 复算，原始样本 `alive-samples.txt` 可复核） |

## 3. 结论边界

- **已实证**：droidloom cell 可装下 1.122.0 三 split 并启动；AppSealing 2.35.1.0 在该 cell 上启动早期（`hackingDetectedTimeFromLaunch=81 ms`，logcat t0+0.186 s）以 `Root_Detection=1`/`ErrCode=20059` 触发并终止进程；与历史 1.118.0 的 20059 同向（版本升级未改变结果）；不依赖 GMS/Play Store/19G 资产。
- **未解**：droidloom cell 上 20059 的根因（与 ZUXOS 带 su/KSU 仍存活差异；本轮未做行为级单变量）。
- **未证实**：C1–C4 任一是否为判据（T3 已证 cell 配置层无法改到 props/mounts/SELinux/seccomp；需重建/补丁审批后单变量）。
- **未上机**：无（本轮 Limbus 已上机并采集）；但「到标题页/游戏内表现」未上机（被 AppSealing 在标题前终止）。
- **未部署**：本轮未保留任何系统/内核/镜像修改；仅保留 Limbus 1.122.0 安装态。

## 4. 设备写入与回滚登记

| 写入 | 内容 | 备份/回滚 | 读回 |
|---|---|---|---|
| cell 安装包 | `install-multiple -r` 三 split；落 `/data/app/…/com.ProjectMoon.LimbusCompany-…`；占用 ~1.5–2G | 未卸载（任务要求安装并运行；如需清：`adb -s 10.177.0.2:5555 uninstall com.ProjectMoon.LimbusCompany`；本轮未删数据/报告） | `pm list packages` 命中；versionName 1.122.0/514；splits 三件 |
| 平板 `/tmp/limbus-apk-20261228/` | 三 APK 1.55G（上传 sha 校验一致） | 已 `rm -rf` | `ls` 不存在 |
| 平板 `/tmp/limbus-run-20261228/`、`/tmp/limbus-run.sh` | 采集脚本/原始日志/截图 | 已删 | `ls` 不存在 |
| cell `.sealing_reports` | **app 自身创建**（5 文件），本轮只读/只读拷出 | 不写不删；原件保留 | sha256 与本地副本一致（§0.5） |
| 平板 `/tmp/fixture-*.sh` | teardown 夹具脚本 | 已删 | `ls` 不存在 |
