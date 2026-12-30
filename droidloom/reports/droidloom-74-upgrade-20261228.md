# droidloom 67 → 74 升级上机记录（设备窗口）— 2026-12-28

> 任务单 = `t-20261228-bd06b4`（`[device] 执行 droidloom 67→74 升级（按预演方案，设备窗口）`）；决策单 = `t-20261228-11afa9`（用户已批准升级）。
> 预演 = `droidloom/reports/droidloom-74-upgrade-preflight-20261228.md`；前代上机 = `droidloom/local-patches/reports/droidloom-67-land-r128-20261217.md`。
> 设备 = TB322FC/elden（`root@192.168.7.1`，Linux 槽 b，`device-ctl who` 现态）；cell = `adb -s 10.177.0.2:5555`（P40 他人机零写）。
> 整笔设备动作持 `device/scripts/device-lock.sh`；设备侧命令经 `device/scripts/device-ctl ssh/put/get`；证据原件 = `droidloom/reports/artifacts/droidloom-74-upgrade-20261228/`。
> 边界：未写 GPT/分区/boot/固件槽（只写预演列出的 lib/share/bin/cell.json/polkit/denial provider 面）；未写删 `.sealing_reports`；未 fastboot/EDL；零外发、零 git push。

## 0 结论（先数字）

| 项 | 读数 [实测] | 判 |
|---|---|---|
| 脚本派生 | `droidloom/scripts/droidloom-74-upgrade.sh`（自 67 脚本逐字派生，sha `4b490cbf…4422b0`） | PASS |
| 宿主预检 | `sh -n` rc=0；`--selftest` **13/13 PASS**；`--check`（host-side offline）rc=0；`--bogus` rc=2 | PASS |
| 物料 sha | runtime `9614d206…6eb00c06`、image `86ffe60a…ecfa398d` 与上游 asset digest 逐项相等；host-bins 3 件 sha 与 `SHA256SUMS` 相等 | PASS |
| dry-run | 设备侧 `--dry-run` **DRYRUN_RC=0**（helper 74 官方件 runuser 形态命中） | PASS |
| apply | **APPLY_RC=0**、八判据 **8/8 PASS**、**未触发回滚**；phase log 全窗 `boot_id` 同值 | PASS |
| 设备现态 | `release=74`、`systemctl --failed` = 0、`droidloomctl status` → **Android is ready**、`adb 10.177.0.2:5555` = device、`/usr/bin/droidloom*` = **10 件、0 个 0 字节** | PASS |
| 宿主件生效 | `/usr/bin/{droidloomd,droidloom-wayland,droidloom-supervisor}` sha 与 `device/out/droidloom-74/runtime-bins/SHA256SUMS` 逐字节相等（`e11034dd…` / `0227461c…` / `9ea1173c…`）⇒ local 0002/0003 对 74 在役 | PASS |
| 74 新增件 | `/usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy` 778 B（`-s` 非空）；可选件 `/usr/share/denial/widget-providers/droidloom/provider.json` 152 B 在位 | PASS |
| cell.json | 合并工具 `merge: 无漏项（cell.json 已与 recipe 一致）`、diff=0 | PASS |
| 备份 | `/root/droidloom-backup-74-20261228-133503`（15 项；12 个 SHA256SUMS 条目 `sha256sum -c` 全「成功」；67 期 3 件宿主件 sha 与升级前一致） | PASS |
| 回滚可用性 | 设备侧脚本 `sh -n` 通过；`latest_backup` 发现该备份目录；回滚入口与备份内容核对见 §4（**未执行真回滚**） | 可用 |
| 相机 | 1 → **0**（与预演 §7 预期一致：74 看 `/usr/share/dbus-1/system-services/org.braun.service`，我方桩路径不被采信 + portal webcams 默认关） | 按预期变 |
| framework 服务数 | 275 → **277** | 记录（+2） |
| vendor.raw.img | 1 073 741 824 B → **76 345 344 B**（−996 MB） | 符合预期 |
| Limbus | `com.ProjectMoon.LimbusCompany` `versionName=1.122.0` 在 `before`/`after` 均在位 | PASS |
| 屏态收尾 | `fixture-screen-teardown.sh` → **screen_teardown=PASS**（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`） | PASS |
| `/tmp` 清理 | 设备侧 `/tmp/droidloom-74` 与 teardown 夹具 `/tmp/fixture-*` 已删，读回「没有那个文件或目录」 | PASS |
| `boot_id` | `d7658960-3b5c-4985-b248-4c4c5b516419`（升级窗内全程未变，含收尾读回） | 未复位 |
| 传感器 | before/after 均 `dumpsys sensorservice` → `No Sensors on the device` / `devInitCheck : -19`（sensorservice 服务已注册；**与本代无关，升级前即如此**，与 r128 的「3 h/w sensors」读数不同——见 §5 边界） | 未证实 |
| 滚回 | 未触发；自动回滚分支代码与备份均就绪（真回滚演练**未做**） | — |

## 1 备料与宿主预检（零设备写）

| 项 | 读数 | 证据 |
|---|---|---|
| 脚本 | 自 `droidloom-67-upgrade.sh` 逐字派生，delta = 预演 §5：代次标识（`PKG_DIR=/tmp/droidloom-74`、`RELEASE=74`、备份 `droidloom-backup-74-*`、锁 `droidloom-74-upgrade.lock`、phase log `droidloom-74-phase.log`、日志前缀 `[droidloom-74]`）+ 新增 ⑤b2 装必需件 polkit `confirm-credential.policy` + ⑤b3 装可选件 `provider.json` + `backup_all` 两件（无则记「无」）+ `rollback` 恢复/删除两件；**不装 `droidloom-gui`**；三判据 rc / 单实例锁 / 阶段标记 / `cell.json` 合并 / `check_helper_004` / 八判据 1–8 / `PITFALLS #913` 三处与 67 同源 | `01-script-preflight.txt` |
| 预检 | `sh -n` rc=0；`--selftest` 13/13；`--check` rc=0；`--bogus` rc=2 | `01-script-preflight.txt` |
| 物料 | 74 runtime/image 包（与上游 asset digest 相等）；host-bins = `device/out/droidloom-74/runtime-bins/` 三件 + `SHA256SUMS`（3/3 OK）；`cell-spec-arm64.json` sha `2d0c634a…d4d72c7`（与 67 同）；`droidloom-cell-override.sh` sha `4112c043…3bd654` | `01-script-preflight.txt`、`02-stage.txt` |
| 未装 | `droidloom-gui-0.1.0-74-aarch64.pkg.tar.zst`（GLIBC_2.43 > 设备 2.41，预演 §4.1） | — |

## 2 设备窗口时间线（05:34–05:36 UTC；整笔持 `device-lock`）

| 时刻 (UTC) | 事件 | 证据 |
|---|---|---|
| 05:34:21 | `collect.sh before`（release 67、三件 sha = 67 期、八判据基线、cell ready、Limbus 1.122.0、相机 1、传感器读数、boot_id） | `before-baseline.txt`、`who-before.txt` |
| 05:34:39 | 物料下发 `/tmp/droidloom-74/`（`device-ctl put` 逐件回显 sha）→ 设备侧解包 + 包 sha 核 + host-bins `sha256sum -c` 3/3 + helper 形态 B 命中 | `02-stage.txt` |
| 05:34:50 | 设备侧 `--dry-run` → `DRYRUN_RC=0` | `03-dryrun.txt` |
| 05:35:02 | `apply:stop_all` → `apply:backup`（`/root/droidloom-backup-74-20261228-133503`；新 policy/provider 记「不存在」） → `apply:install`（74 官方 `/usr/bin` 全量 → 3 件 host-bins → polkit policy → widget provider） → `apply:merge_overrides`（diff=0） | `04-apply.txt` |
| 05:35:05 | `apply:start_all`：第 5 s ctl 单绿（#854 陈旧态嫌疑）→ **第 10 s journal 主信号绿** | `04-apply.txt` |
| 05:35:20 | `apply:check_all`：八判据 **8/8 PASS**（1 主信号+ctl 双绿 / 2 adb device 沉降 0s / 3 journal 干净 / 4 无 failed unit / 5 release=74 / 6 wayland 进程在 / 7 wlr-randr 拓扑 PASS / 8 helper runuser 形态 A/B）；`APPLY_RC=0` | `04-apply.txt` |
| 05:35:35 | `collect.sh after` | `after-baseline.txt`、`who-after.txt` |
| 05:35:54 | 备份审计（15 项、SHA256SUMS 12/12 成功、67 宿主件 sha 对账）+ 回滚发现路径 + 设备侧 `--check` 8/8 PASS rc=0 | `05-backup-audit.txt` |
| 05:36:09 | 传感器补充读数（before/after 同）+ `--check` rc=0 复核 | `05-backup-audit.txt` |
| 05:36:1x | 屏态收尾 `fixture-screen-teardown.sh` → `screen_teardown=PASS`（`drm_dpms=Off`/`bl_power=4`/`fb_blank=4`） | `restore/screen-teardown-droidloom-74-upgrade.txt` |
| 05:36:25 | 清理设备 `/tmp/droidloom-74` + teardown 夹具并读回（不存在）；复读 `boot_id`/`release`/failed sha 均一致 | `06-cleanup.txt` |

## 3 前后读数对照

| # | 项 | before（67） | after（74） | 判读 |
|---|---|---|---|---|
| 1 | package.json `release` | 67 | **74** | 命中 |
| 2 | `droidloomctl status` | cell u1001 running / Android is ready | 同 | PASS |
| 3 | `systemctl --failed` | 0 | 0 | PASS |
| 4 | `/usr/bin/droidloom*` 件数 / 0 字节件 | 10 / 0 | 10 / 0 | PASS（不装 gui） |
| 5 | `droidloomd` sha | `0838a0f3…` | `e11034dd…`（= 74 host-bins） | 命中 |
| 6 | `droidloom-wayland` sha | `95bc2bc5…` | `0227461c…`（= 74 host-bins） | 命中 |
| 7 | `droidloom-supervisor` sha | `04da4fb7…` | `9ea1173c…`（= 74 host-bins） | 命中 |
| 8 | helper（`/usr/bin` 与 `/usr/lib` 同 sha） | `40e1ccff…` (1 553 408 B) | `8166a24d…` (1 623 736 B) | 74 官方件；`check_helper_004` 形态 B 命中（`strings | grep -c /usr/sbin/runuser` = 0 同 67 期口径） |
| 9 | polkit 面 | 仅 `org.droidloom.setup.policy` 766 B | `setup.policy` 766 B（未动）+ **`confirm-credential.policy` 778 B 新装** | 命中 |
| 10 | widget provider | 无 | `provider.json` 152 B | 命中（可选件） |
| 11 | vendor.raw.img | 1 073 741 824 B | **76 345 344 B** | −996 MB |
| 12 | runtime 树 `du -sh` | 121M | 122M | 同量级 |
| 13 | framework service list 行数 | 275 | 277 | +2，记录 |
| 14 | 相机设备数 | 1 | **0** | 按预演 §7 预期（`/usr/share/dbus-1/system-services/org.braun.service` 不在 ⇒ portal 路径 + webcams 默认关；桩 unit active+enabled 原样未动） |
| 15 | DRM | features 0 / plugins 不存在 / 仅 clearkey、`media.drm` Can't find | 逐项相同 | 不变 |
| 16 | 传感器 | `No Sensors on the device` / `devInitCheck : -19`（服务 `sensorservice` 已注册） | 同 | 与 before 相同；与 r128「3 h/w sensors」不同 ⇒ **未证实**（见 §5） |
| 17 | `am start -W Settings` | `Status: ok` / TotalTime 140 | `Status: ok` / TotalTime 108 | 单次样本不作性能结论 |
| 18 | Limbus | `com.ProjectMoon.LimbusCompany` 1.122.0 | 同 | 在位 |
| 19 | adb | `10.177.0.2:5555 device` | 同 | PASS |
| 20 | `boot_id` | `d7658960-3b5c-4985-b248-4c4c5b516419` | 同（含收尾读回） | 未复位 |
| 21 | `/root` 余量 | 30G used / 150G avail | 32G used / 149G avail | 备份（含 67 期 1 GiB vendor）落盘 |

## 4 回滚路径（未真回滚）

- **自动分支**：`--apply` 内 `check_all` 返回 rc=1 才自动 `rollback()`；本轮 `APPLY_RC=0` 未触发。阶段标记 `/root/droidloom-74-phase.log` 与 `boot_id` 同值可指向死点。
- **手工回滚**（脚本已在收尾时按边界从设备 `/tmp` 删除，需先重新下发；或直接按备份恢复）：
  ```sh
  # 宿主侧（持锁）
  device/scripts/device-lock.sh -w 300 bash -c '
    device/scripts/device-ctl put droidloom/scripts/droidloom-74-upgrade.sh /tmp/droidloom-74/droidloom-74-upgrade.sh
    S_TIMEOUT=600 device/scripts/device-ctl ssh "sh /tmp/droidloom-74/droidloom-74-upgrade.sh --rollback"'
  ```
- **备份路径**：`/root/droidloom-backup-74-20261228-133503`（15 项：`runtime/`、`images/`（含 67 期 1 GiB vendor）、`package.json`（release 67）、`cell.json`、`droidloom*` 10 件、`SHA256SUMS`；12 个文件条目 `sha256sum -c` 全「成功」）。
- **回滚动作**：`rollback()` 恢复 runtime/images/package.json/helper/cell.json/`droidloom*` 全量，并对两件 74 新增件按备份有无做「恢复/删除」——本备份中两件均不存在 ⇒ 回滚将 `rm -f` 删除 `confirm-credential.policy` 与 `provider.json`（代码分支已落盘，未执行真回滚）。
- **可用性核对**：`latest_backup` 发现 `/root/droidloom-backup-74-20261228-133503`；设备侧脚本 `sh -n` 通过；备份内容与 67 期 sha（`0838a0f3…`/`95bc2bc5…`/`04da4fb7…`）与升级前读数一致。
- **边界**：不写 GPT/分区/boot 槽/base 镜像（base 仍 0.1.0-49）⇒ 回滚无需 EDL/fastboot。

## 5 未证实 / 未上机边界

- **未证实（传感器）**：设备 `dumpsys sensorservice` 在 `before` 与 `after` 均为 `No Sensors on the device` / `devInitCheck : -19`（服务 `sensorservice`/`sensor_privacy` 已注册），与 r128 报告「3 h/w sensors」读数不同；升级前基线即如此 ⇒ 判定为**与本代升级无关**，其根因（HAL/适配器/运行态）本轮**未证实**、未动 sensors 面。
- **未证实（相机打开路径）**：74 相机读数按预演预期 1→0（`camera-v1.json` 默认关、桩不被采信）。要开相机需写 `~/.config/droidloom/camera-v1.json {"webcams":true}` 并确认平板 xdg-desktop-portal Camera 后端 —— **未上机/未证实**（本轮未写该配置、未看屏）；桩 unit 保持原状（retire 候选举措属 T110，本轮未动）。
- **未上机/未证实（文本输入与 OSK 手感）**：0002/0003 只有产物级证据（设备 3 件 sha 与 74 host-bins 相同）；人工敲键（长按/连续退格、OSK 落点、切任务收放）与 `adbbd1e` Android 侧 OSK 契约交互 —— **未上机/未证实**。
- **未做（音频 smoke）**：未跑 `check-audio-output.sh` PCM RMS 判据（74 quantum 256→512 / 延迟不增长属可选 smoke）—— **未上机**。
- **未做（真回滚演练）**：只做回滚可用性/备份对账，未执行真回滚。
- **未做**：未安装 `droidloom-gui`（GLIBC_2.43 不可装）；未跑资源占用/长时间稳定性观察；未改 `patches/local/droidloom-74/`（本轮沿用预演产物 `device/out/droidloom-74/runtime-bins/`，预演报告边界记录该目录为可部署产物）；未改 T110 台账、未改 `droidloom/single-key/scripts/droidloom-supervisor-repro.sh` 的 `EXPECTED_SHA`（预演 R8 记录的口径更新不在本单）。
- **遗留设备侧文件**：`/root/droidloom-backup-74-20261228-133503`（备份，保留）、`/root/droidloom-74-phase.log`、`/root/logs/ready-probe-20261228T053506Z.log`（与 67 期 `/root/logs/ready-probe-20261221T081904Z.log` 同形）。设备 `/tmp/droidloom-74` 与 `/tmp/fixture-*` 已删并读回。`/tmp/systemd-private-…-droidloom-braun-camera-stub.service-…` 属 systemd 自建运行目录，未动。
- **零外发 / 零 git push / 未 commit**。

## 6 证据清单（`droidloom/reports/artifacts/droidloom-74-upgrade-20261228/`）

| 文件 | 内容 |
|---|---|
| `01-script-preflight.txt` | 宿主 `sh -n` / `--selftest` 13/13 / `--check` rc=0 / `--bogus` rc=2 / 脚本与产物 sha / 74 包 sha |
| `who-before.txt`、`who-after.txt` | `device-ctl who` 现态（Linux 槽 b；adb 侧 P40 标注） |
| `before-baseline.txt`、`after-baseline.txt` | 升级前/后基线读数（21 项） |
| `02-stage.txt` | `device-ctl put` 回显 sha + 设备侧解包 + host-bins `sha256sum -c` + helper 形态读数 |
| `03-dryrun.txt` | 设备侧 `--dry-run` 全文 + `DRYRUN_RC=0` |
| `04-apply.txt` | 设备侧 `--apply` 全文 + 八判据 8/8 + `APPLY_RC=0` + 即时读数 + phase log |
| `05-backup-audit.txt` | 备份目录 15 项 / SHA256SUMS 12/12 / 67 期宿主件 sha / `--check` rc=0 / 传感器补充读数 |
| `06-cleanup.txt` | 清理 `/tmp/droidloom-74` 与夹具 + 读回 + post-state（boot_id/release/failed/sha/备份/df） |
| `restore/screen-teardown-droidloom-74-upgrade.txt` | 屏态收尾读回（`drm_dpms=Off`/`bl_power=4`/`fb_blank=4`/`verdict=PASS`） |
| `logs/screen-teardown-blank.out`、`logs/screen-teardown.stderr`、`logs/screen-readback.stderr` | 屏态收尾原始输出/错误流 |
