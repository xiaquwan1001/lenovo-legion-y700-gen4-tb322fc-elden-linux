# 持久化显示/电源状态日志 — 设计草案（2026-12-27）

> 背景：2026-12-26 夜测试后平板亮屏过夜（电流 −0.75~−0.88A、电池 31°C、load 0.02–0.22），
> 但「屏亮」结论只能由 `/var/lib/elden/suspend-resource.tsv` 反推——上一夜 boot 的 journal 已被清空，
> 缺直接 `DPMS=On/Off` / 背光 / 锁屏状态日志。本草案给出一个**不依赖 journal 保留窗口**的持久化方法。
> 性质：**设计 + 可运行原型（未部署/未上机）**；不改设备、不改既有服务、不提交 services.tsv。
> 状态：**未上机**（原型仅在 host 以假 sysfs 跑过 `selftest`）。

## 0. 结论（数字先行）

- 两个低成本落点叠加，缺一不可：
  1. **专用小日志环** `/var/lib/elden/display-state.tsv`：30 s 采样一行（~170 B），只读 sysfs，按 8 MiB ×2 轮转；
     日增约 **0.5 MB**，可留 **~32 天**，完全不受 37 次 boot-loop 8 MB journal 挤压影响。
  2. **journald 保留上限显式提高**：`/etc/systemd/journald.conf.d/99-elden-persist.conf`
     （`SystemMaxUse=2G` / `SystemMaxFileSize=32M` / `SystemMaxFiles=256` / `MaxRetentionSec=2week`）；
     根分区 `/dev/sda17` 可用 **152 GB**，2G 无压力，37 次 boot-loop（≈300 MB）也挤不掉上一夜 journal。
- 采样字段覆盖「屏态直接证据」：`drm_dpms`、`bl_power`、`brightness`/`actual_brightness`、`fb_blank`、
  `phoc`/`phosh` 进程数、`boot_id`/`uptime_s`、电池 `capacity/status/current_now/temp`、`suspend_stats`。
- 30 s 定时采样（非长驻轮询）沿用现有 `elden-resource-sample.{service,timer}` 的 units-extra 模式；
  oneshot 失败不拖桌面，timer 每 30 s 仅几十毫秒；`SYNC=1` 可显式落盘，默认靠 ext4 commit=5s + 干净关机 sync。

## 1. 为什么不用「只把 journald 调大」或「只靠 suspend-resource.tsv」

| 方案 | 能证明 | 问题 |
|---|---|---|
| 只调大 journald | 有 `DPMS` 状态时整夜 journal 可留 2 周 | 本次被挤掉根因就是 journal 体积（37 次 boot-loop × 8 MB ≈ 300 MB + 原来已达 ~470–526 MB）；单独依赖 journal 仍有被异常日志挤爆风险；且 journal 含大量噪声 |
| 只靠 `suspend-resource.tsv`（30 min） | 电流/温度/负载趋势（已证足够判「比平时高 4–5 倍」） | 无 `dpms`/背光/会话态，无法直接证明「屏亮」；采样间隔 30 min 抓不到熄屏时刻 |
| **本方案：专用 display-state.tsv + journald 调大** | 直接 DPMS/背光证据，按分钟级时间线跨 boot 可查；journal 同时保底 | 需要部署一次 timer（脚本+2 units+1 drop-in） |

## 2. 方法 A：专用 display-state 采样器

### 2.1 文件与落点（拟）

| 源（仓内，待落地） | 目标（设备） | 说明 |
|---|---|---|
| `device/drafts/persistent-display-log-20261227/elden-display-state.sh` | `/usr/local/sbin/elden-display-state.sh`（755） | 草案原型，可先 `selftest` |
| 同上 `elden-display-state.service` | `/etc/systemd/system/elden-display-state.service` | oneshot；`ExecStart=/bin/sh /usr/local/sbin/elden-display-state.sh tick`（经 `/bin/sh` 走 D2 可解析，仿 T9） |
| 同上 `elden-display-state.timer` | `/etc/systemd/system/elden-display-state.timer` | `OnBootSec=30s; OnUnitActiveSec=30s; AccuracySec=5s` |
| 同上 `99-elden-persist.conf` | `/etc/systemd/journald.conf.d/99-elden-persist.conf` | journald 保留上限（见 §3） |

> 落点遵循 T9 先例：脚本放仓内脚本源，units 放 `distro/rootfs/debian/units-extra/`（stage.sh 自动安装并建
> `timers.target.wants` 软链），部署在 `phosh/scripts/deploy-desktop-shell.sh` 的 T9 段旁加一段 check/fix；
> 在未加部署段前**不要单独提交 units-extra**，否则新根会启用一个找不到脚本的 timer。

### 2.2 输出格式（`/var/lib/elden/display-state.tsv`，TAB 分隔）

首行表头：

```
ts	iso	uptime_s	boot_id	drm_dpms	bl_power	brightness	actual_brightness	fb_blank	phoc	phosh	bat_capacity	bat_status	bat_uA	bat_temp_mc	suspend_ok	suspend_fail
```

- 每 30 s 追加一行；缺失的 sysfs 字段写 `na`，不写空字段/不写换行。
- `drm_dpms` 取 `/sys/class/drm/card*-DSI-1/dpms`（`On`/`Off`）；`bl_power`/`brightness`/`actual_brightness`
  取 `/sys/class/backlight/*/`；`fb_blank` 取 `/sys/class/graphics/fb0/blank`（4=FB_BLANK_POWERDOWN）。
- `boot_id` + `uptime_s` 用于跨重启对齐；**注意本机 RTC 每次开机回 1970/慢 3h+，NTP 校正前 `ts/iso` 会跳**，
  所以跨 boot 比较以 `boot_id` 分组 + `uptime_s` 差为准，`ts` 只做 NTP 校正后的参考。
- 轮转：文件超过 `MAX_BYTES`（默认 8 MiB）→ 旧文件改名 `display-state.tsv.1`（只留 1 份旧档）；
  8 MiB ≈ 16 天，×2 份 ≈ 32 天；异常情况下写满也最多 16 MB。

### 2.3 读法（无需额外工具）

```sh
# 看最近 24 行
tail -24 /var/lib/elden/display-state.tsv
# 按 boot 统计 DPMS=On 的采样点数（30s/点：120 点 ≈ 1h）
awk -F'\t' 'NR>1{c[$4" "$5]++} END{for(k in c) print c[k], k}' /var/lib/elden/display-state.tsv | sort -k2
# 看所有熄屏/亮屏切换时刻（前后行）
awk -F'\t' 'NR>1 && $5!=p {print NR": "$2" up="$3" dpms="$5" bright="$8; p=$5}' /var/lib/elden/display-state.tsv | tail -20
# 昨夜的 10 分钟粒度摘要（以 NTP 校正后的 iso 为准）
awk -F'\t' 'NR>1 && $2 ~ /^2026-12-27T0[0-6]/ {print substr($2,1,15), $5, $12"%", $14"uA", $15"mC"}' \
  /var/lib/elden/display-state.tsv | uniq -c
```

### 2.4 原型自测（host，零设备写）

```sh
cd device/drafts/persistent-display-log-20261227
sh elden-display-state.sh selftest    # 已在本机跑过：SELFTEST PASS（假 sysfs + 表头/追加/轮转）
```

## 3. 方法 B：journald 保留上限 drop-in

`/etc/systemd/journald.conf.d/99-elden-persist.conf`：

```ini
[Journal]
Storage=persistent
SystemMaxUse=2G
SystemMaxFileSize=32M
SystemMaxFiles=256
MaxRetentionSec=2week
```

- 现状：设备 `/etc/systemd/journald.conf` 已有 `MaxRetentionSec=1week`、`ForwardToSyslog=yes`；
  `/var/log/journal` 实测约 470–526 MB，12-27 05:48 前的老 boot journal 已被清空（`journalctl --list-boots`
  最早只剩 05:35 的 boot-loop 轮次）——本次「无直接 DPMS 日志」的直接原因就是它。
- 设备根分区：`/dev/sda17 189G`，已用 28G、可用 152G ⇒ 2G 上限安全。
- 落地后：`systemctl restart systemd-journald`（或下次重启生效）；验收 `journalctl --disk-usage` 上限放宽、
  `journalctl --list-boots` 可跨多日，且 `journalctl -b -1` 在 boot-loop 后仍保留。
- 边界：**不是**替代 display-state；journal 只保底，专用小日志提供无噪声、分钟级直接证据。

## 4. 建议部署顺序（单独任务，未做）

1. 把原型脚本落到 `distro/packaging/elden-userland/extra/usr/local/sbin/elden-display-state.sh`（或确认与 T9 同处），
   units 落到 `distro/rootfs/debian/units-extra/`，并新增 `99-elden-persist.conf` 到 stage overlay/部署脚本。
2. `phosh/scripts/deploy-desktop-shell.sh` 的 T9 段（§12）旁加新段：check 四件（脚本 sha、timer enabled+active、
   TSV ≥2 行、journald drop-in sha）→ fix 时 scp + `systemctl daemon-reload && systemctl enable --now
   elden-display-state.timer` + 立即 `tick` + `systemctl restart systemd-journald`。
3. 上机验收：`systemctl list-timers | grep elden-display-state`；`tail -2 /var/lib/elden/display-state.tsv` 有
   `drm_dpms/brightness` 真值；用现有 `phosh/shell/phosh-2018/scripts` 的 `uinput-power`（或
   `org.gnome.ScreenSaver.SetActive`）熄屏→亮屏，确认 30 s 内 TSV 出现 `Off` 行且 `bl_power=4`；
   再做一次 `reboot` 确认 `boot_id` 变化且旧行保留。
4. 与夹具收尾的关系：夹具 `exit_restore` 仍**当场**读 `dpms`/`actual_brightness`（不等 30 s）；
   display-state.tsv 负责「事后追责/过夜取证」——两层互补。

## 5. 关键决策与边界

- **采样频率 30 s**：一夜 2880 行 ~0.5 MB；能分辨「测试 22:14 收尾后到 00:04 充电断开」这类分钟级切换；
  若想更细可改 timer `OnUnitActiveSec=10s`（仍只 ~1.5 MB/天），代价只是多 3× 唤醒。
- **不写 sync 每次**：ext4 commit=5s + 干净关机路径（`elden-powerlog` 同路径会 sync），尽量少写 flash；
  真要硬实时落盘设 `SYNC=1`。
- **不采集 `wakeup_count`**：其读取会阻塞（PITFALLS #651），已有采样器也套 timeout；本采样器只读普通小文件。
- **不采集锁屏/blanked 语义**：phosh locked/blanked 状态需 D-Bus/gdb，成本高且版本相关；
  `drm_dpms` + `bl_power` + `fb_blank` 已足以判「屏亮/屏灭」，会话锁屏态由夹具 `readback` 另行采集。
- **未部署/未上机**：本目录只是可运行原型与设计；实际落点/部署/验收全在后续任务。
