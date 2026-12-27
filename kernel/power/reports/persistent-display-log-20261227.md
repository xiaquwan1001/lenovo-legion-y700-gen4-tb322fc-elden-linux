# 持久化显示/电源状态日志 — 设计草案（2026-12-27）

> 背景：2026-12-26 夜测试后平板亮屏过夜（电流 −0.75~−0.88A、电池 31°C、load 0.02–0.22），
> 但「屏亮」结论只能由 `/var/lib/elden/suspend-resource.tsv` 反推——上一夜 boot 的 journal 已被清空，
> 缺直接 `DPMS=On/Off` / 背光 / 锁屏状态日志。本草案给出一个**不依赖 journal 保留窗口**的持久化方法。
> 性质：**已部署**（脚本/units/journald drop-in 已落设备并 enable；2026-12-27）。
> 状态：2026-12-27 14:13 CST 已上机部署并验收（timer enabled+active、TSV 17 列、drop-in 顺序生效）；
> 落点：脚本 `kernel/power/scripts/elden-display-state.sh` → `/usr/local/sbin/`；units 在 `distro/rootfs/debian/units-extra/`；
> journald drop-in 在 `distro/rootfs/debian/systemd/journald.conf.d/`。实测与偏差见 §6，部署记录见 §7。

## 0. 结论（数字先行）

- 两个低成本落点叠加，缺一不可：
  1. **专用小日志环** `/var/lib/elden/display-state.tsv`：30 s 采样一行（~170 B），只读 sysfs，按 8 MiB ×2 轮转；
     日增约 **0.5 MB**，可留 **~32 天**，不受 boot-loop 期间 journal 轮转/清空影响。
  2. **journald 保留上限显式提高**：`/etc/systemd/journald.conf.d/journal-persist-elden.conf`
     （`SystemMaxUse=2G` / `SystemMaxFileSize=32M` / `SystemMaxFiles=256` / `MaxRetentionSec=2week`）；
     根分区 `/dev/sda17` 可用 **152 GB**，2G 无压力；实测直接触顶项是默认 `SystemMaxFiles=100`，`256` 为对症项。
- 采样字段覆盖「屏态直接证据」：`drm_dpms`、`bl_power`、`brightness`/`actual_brightness`、`fb_blank`、
  `phoc`/`phosh` 进程数、`boot_id`/`uptime_s`、电池 `capacity/status/current_now/temp`、`suspend_stats`。
- 30 s 定时采样（非长驻轮询）沿用现有 `elden-resource-sample.{service,timer}` 的 units-extra 模式；
  oneshot 失败不拖桌面，timer 每 30 s 仅几十毫秒；`SYNC=1` 可显式落盘，默认靠 ext4 commit=5s + 干净关机 sync。

## 1. 为什么不用「只把 journald 调大」或「只靠 suspend-resource.tsv」

| 方案 | 能证明 | 问题 |
|---|---|---|
| 只调大 journald | 有 `DPMS` 状态时整夜 journal 可留 2 周 | 本次被挤掉根因是文件数上限（默认 `SystemMaxFiles=100` 已被 101 文件触顶，叠加 RTC 归零反复 rotating）；单独依赖 journal 仍有被异常日志挤爆风险；且 journal 含大量噪声 |
| 只靠 `suspend-resource.tsv`（30 min） | 电流/温度/负载趋势（已证足够判「比平时高 4–5 倍」） | 无 `dpms`/背光/会话态，无法直接证明「屏亮」；采样间隔 30 min 抓不到熄屏时刻 |
| **本方案：专用 display-state.tsv + journald 调大** | 直接 DPMS/背光证据，按分钟级时间线跨 boot 可查；journal 同时保底 | 需要部署一次 timer（脚本+2 units+1 drop-in） |

## 2. 方法 A：专用 display-state 采样器

### 2.1 文件与落点（拟）

| 源（仓内，待落地） | 目标（设备） | 说明 |
|---|---|---|
| `kernel/power/scripts/elden-display-state.sh` | `/usr/local/sbin/elden-display-state.sh`（755） | 采样器源码，可先 `selftest` |
| `distro/rootfs/debian/units-extra/elden-display-state.service` | `/etc/systemd/system/elden-display-state.service`（新根装 `/usr/lib/systemd/system/`） | oneshot；`ExecStart=/bin/sh /usr/local/sbin/elden-display-state.sh tick`（经 `/bin/sh` 走 D2 可解析，仿 T9） |
| `distro/rootfs/debian/units-extra/elden-display-state.timer` | `/etc/systemd/system/elden-display-state.timer`（新根装 `/usr/lib/systemd/system/`） | `OnBootSec=30s; OnUnitActiveSec=30s; AccuracySec=5s` |
| `distro/rootfs/debian/systemd/journald.conf.d/journal-persist-elden.conf` | `/etc/systemd/journald.conf.d/journal-persist-elden.conf` | journald 保留上限（见 §3） |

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
  取 `/sys/class/backlight/*/`；`fb_blank` 取 `/sys/class/graphics/fb0/blank`（实测恒 4，**不能**用于判屏灭，仅作参考列；判屏态以 `drm_dpms` + `bl_power`/`actual_brightness` 为准，见 §6.1）。
- `boot_id` + `uptime_s` 用于跨重启对齐；**注意本机 RTC 每次开机回 1970/慢 3h+，NTP 校正前 `ts/iso` 会跳**，
  所以跨 boot 比较以 `boot_id` 分组 + `uptime_s` 差为准，`ts` 只做 NTP 校正后的参考。
- 轮转：文件超过 `MAX_BYTES`（默认 8 MiB）→ 旧文件改名 `display-state.tsv.1`（只留 1 份旧档）；
  8 MiB ≈ 16 天，×2 份 ≈ 32 天；异常情况下写满也最多 16 MB。

### 2.3 读法（无需额外工具）

```sh
# 看最近 24 行
tail -24 /var/lib/elden/display-state.tsv
# 按 boot+dpms 统计采样点数（30s/点：120 点 ≈ 1h）
awk -F'\t' 'NR>1{c[$4" "$5]++} END{for(k in c) print c[k], k}' /var/lib/elden/display-state.tsv | sort -k2
# 看所有熄屏/亮屏切换时刻（前后行）
awk -F'\t' 'NR>1 && $5!=p {print NR": "$2" up="$3" dpms="$5" bright="$8; p=$5}' /var/lib/elden/display-state.tsv | tail -20
# 昨夜的分钟粒度摘要（以 NTP 校正后的 iso 为准）
awk -F'\t' 'NR>1 && $2 ~ /^2026-12-27T0[0-6]/ {print substr($2,1,15), $5, $12"%", $14"uA", $15"mC"}' \
  /var/lib/elden/display-state.tsv | uniq -c
```

### 2.4 原型自测（host，零设备写）

```sh
cd device/drafts/persistent-display-log-20261227
sh elden-display-state.sh selftest    # 已在本机跑过：SELFTEST PASS（假 sysfs + 表头/追加/轮转）
```

## 3. 方法 B：journald 保留上限 drop-in

`/etc/systemd/journald.conf.d/journal-persist-elden.conf`：

```ini
[Journal]
Storage=persistent
SystemMaxUse=2G
SystemMaxFileSize=32M
SystemMaxFiles=256
MaxRetentionSec=2week
```

- 现状（2026-12-27 实测）：`/etc/systemd/journald.conf` 全为注释默认值；`MaxRetentionSec=1week` 来自 `/etc/systemd/journald.conf.d/journal-max-retention.conf`，`ForwardToSyslog=yes` 来自发行版 `/usr/lib/systemd/journald.conf.d/syslog.conf`；`/var/log/journal` 实测 649.4M / 101 files（默认 `SystemMaxFiles=100` 已触顶），12-27 11:53 前的 boot journal 已被清空——本次「无直接 DPMS 日志」的直接原因就是它。
- 设备根分区：`/dev/sda17 189G`，已用 28G、可用 152G ⇒ 2G 上限安全。
- 落地后：`systemctl restart systemd-journald`（或下次重启生效）；验收 `journalctl --disk-usage` 上限放宽、
  `journalctl --list-boots` 可跨多日，且 `journalctl -b -1` 在 boot-loop 后仍保留。
- 边界：**不是**替代 display-state；journal 只保底，专用小日志提供无噪声、分钟级直接证据。

## 4. 部署顺序（已按此落地，见 §7）

1. 脚本落 `kernel/power/scripts/elden-display-state.sh`，units 落 `distro/rootfs/debian/units-extra/`，
   journald drop-in 落 `distro/rootfs/debian/systemd/journald.conf.d/` 并由 `stage.sh` 安装到 `/etc/systemd/journald.conf.d/`。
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
  `drm_dpms` + `bl_power`/`actual_brightness` 已足以判「屏亮/屏灭」，会话锁屏态由夹具 `readback` 另行采集。
- **已部署**：2026-12-27 已在设备安装 timer + drop-in 并验收（见 §7）；后续只需观察跨夜数据。

## 6. 上机核实（2026-12-27，只读；未安装/未改 /etc /usr）

设备现态：`device-ctl who` = 在线（Linux），host=elden，active=b，当前时间 2026-12-27 13:35 CST
（`timedatectl`：System clock synchronized=yes，NTP active；RTC time=**1970-01-11 21:53:33**，印证 §2.2 的 RTC 归零假设）。

### 6.1 sysfs 依赖实测（17 字段全部可读，大小写/路径核对）

| 草案依赖 | 设备实测 | 结论 |
|---|---|---|
| `/sys/class/drm/card*-DSI-1/dpms` | `card0-DSI-1` 存在；`dpms=On`，另有 `enabled=enabled`、`status=connected` | ✅ 路径/取值符合 |
| `/sys/class/backlight/*` | 唯一 `aw99706-backlight`；`bl_power=0`、`brightness=1024`、`actual_brightness=1024`、`max_brightness=4095` | ✅ 路径/字段符合 |
| `/sys/class/graphics/fb0/blank` | 存在且可读，**当前值恒为 `4`**（此时 `dpms=On`、`brightness=1024`、屏亮） | ⚠️ **语义偏差**：Linux 桌面走 DRM，fbcon 已 blank 故 `fb0/blank=4` 与真实屏态无关；**不能**用 `fb_blank==4` 判「屏灭」，判屏态以 `drm_dpms` + `bl_power`/`actual_brightness` 为准 |
| `/sys/power/suspend_stats/{success,fail}` | 目录存在，`success=0`、`fail=0`（本 boot 无挂起尝试） | ✅ 可读；另还有 `last_failed_*` 等字段 |
| `/sys/class/power_supply/qcom-battmgr-bat` | 存在；`capacity=89`、`status=Charging`、`current_now=0`（充电时可为 0，随后采样见 `-41000`/`-128000`）、`temp=331` | ✅ 路径符合；注意 `temp` 单位是 **0.1°C**（331=33.1°C），列名 `bat_temp_mc` 沿用了既有 `suspend-resource.tsv` 命名但并非毫摄氏度 |
| `/proc/sys/kernel/random/boot_id`、`/proc/uptime` | `c06c5b5c-...`、`1615.25 ...` | ✅ |
| `ps -eo comm` 计 `phoc`/`phosh` | 各命中 1 个 | ✅（进程数统计可用） |
| `/var/lib/elden` | 存在；当前只有 `suspend-resource.tsv`、`voice/`，无 `display-state.tsv`（另见一条既有自指软链 `elden -> /var/lib/elden`，与本草案无关） | ✅ 落盘目录存在 |

### 6.2 脚本设备侧运行验证（`/bin/sh -> dash`，POSIX sh）

- `put` 整文件到 `/tmp/elden-display-state-test.sh`（sha 对齐 5784 B），设备侧执行：
  - `selftest`：`SELFTEST PASS`（rc=0，含表头/追加/轮转）
  - `probe` 真机读数（单行 17 字段）：`... dpms=On, bl_power=0, brightness=1024, actual_brightness=1024, fb_blank=4, phoc=1, phosh=1, capacity=89, Charging, bat_uA=-41000, bat_temp_mc=331, suspend_ok=0, suspend_fail=0`
  - `tick` 写 `OUT=/tmp/display-state-test.tsv`（非 `/var/lib`）：两次 rc=0，3 行（表头+2 行），每行 17 字段
  - 缺路径探测（全部输入指向 `/nonexistent`）：仍输出 17 字段、缺失值 `na`，rc=0
  - 小 `MAX_BYTES=200` 连写 8 次：生成 `.tsv` + `.tsv.1` 轮转正常
  - `OUT` 父目录不存在（`/tmp/display-nodir/sub/...`）：自动 `mkdir -p` 并落盘，rc=0
- 设备侧工具链齐全：`date/tr/wc/mktemp/mkdir/dirname/grep/cat/rm/mv/sync/awk` 均在 `/usr/bin`。
- 脚本未安装到 `/usr/local/sbin/`，`/etc/systemd/system` 无 `elden-display-state.*`（当前只有既有 `elden-resource-sample.*`）。

### 6.3 journald 现状与草案假设的偏差（重要）

- **配置来源与草案描述不符**：`/etc/systemd/journald.conf` 当前**全部是注释掉的默认值**，并无草案 §3 所说
  「已有 `MaxRetentionSec=1week`、`ForwardToSyslog=yes`」。实际：
  - `MaxRetentionSec=1week` 来自 `/etc/systemd/journald.conf.d/journal-max-retention.conf`（32 B，2024-11-21）；
  - `ForwardToSyslog=yes` 来自 `/usr/lib/systemd/journald.conf.d/syslog.conf`（发行版自带）。
  - `Storage=persistent` 已事实生效（`/var/log/journal/13733ab7.../` 存在）。
- **实测用量/文件数**：`journalctl --disk-usage` = **649.4M**（草案写 470–526 MB，已增长）；目录 `du -sh` = 650M；
  目录内共 **101 个文件** = 47 个 `.journal` + 54 个 `.journal~`（归档），单文件 8 MiB。
  当前保留 `journalctl --list-boots` 54 个 boot，**最早只到 2026-12-27 11:53:32**（即只剩当天 11:53 之后的
  boot-loop 轮次，前几日 journal 已不在）。
- **根因修正**：`/etc/systemd/journald.conf` 注释行显示默认 `SystemMaxFiles=100`；实测文件数 101 已越过该上限。
  同时 journald 日志显示每次 boot-loop 因 RTC 回 1970 反复出现
  `Realtime clock jumped backwards relative to last journal entry, rotating` / `Time jumped backwards, rotating`，
  **每次异常重启会新开/归档多份 journal 文件**。因此旧 journal 消失更像是**文件数上限（100）先被触顶**
  （约每 boot-loop 2 份文件 ≈ 50 次即满），而不是草案所说「37×8 MB≈300 MB 挤爆体积」；
  `SystemMaxUse=2G` 仍有价值，但草案 `SystemMaxFiles=256` 才是直接对症项。
- **drop-in 命名排序坑（需落盘前修正）**：systemd journald 按文件名顺序叠加 `journald.conf.d/*.conf`；
  草案文件名 `99-elden-persist.conf` 的 `'9'` 排在现有 `journal-max-retention.conf` 的 `'j'` **之前**，
  现有 `MaxRetentionSec=1week` 会覆盖草案的 `2week`。落盘时应改名使排序在其后（如
  `journal-persist-elden.conf`，`'p' > 'm'`），或直接改现有 drop-in。
- 根分区核实与草案一致：`/dev/sda17 189G`，已用 28G、可用 152G（16%）。

### 6.4 缺口/待修清单（供后续部署任务）

1. ~~`Documentation=file:///home/...` 写死家目录~~ 已改仓库 URL。
2. ~~drop-in 排序坑~~ 已改名为 `journal-persist-elden.conf`（排在 `journal-max-retention.conf` 之后）。
3. ~~README §2.2/§3/§6 口径~~ 已按实测修正（不用 `fb_blank` 判屏态；`bat_temp_mc` 实为 0.1°C；journald 根因/现状按 §6.3）。
4. ~~设备闭环：熄屏→亮屏 30 s 内 TSV 出现 `Off`/`bl_power=4`，reboot 后 `boot_id` 变化且旧行保留~~ 已于 2026-12-27 14:17–14:20 CST 实测通过（见 §8）。

### 6.5 清理确认

设备侧 `/tmp/elden-display-state-test.sh`、`/tmp/display-state-test.tsv`、`/tmp/display-rot.tsv*`、
`/tmp/display-nodir` 已全部删除（`ls /tmp | grep display` 空）；`selftest` 自建临时目录由脚本自行删除；
设备 `/var/lib`、`/etc`、`/usr`、systemd 单元均未写入。


## 7. 部署记录（2026-12-27 14:13 CST，已完成）

- 设备现态：`device-ctl who` 在线 Linux，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，host=elden。
- 备份（先备份后写）：`device/backup/display-state-deploy-20261227/` 存有 `/etc/systemd/journald.conf`（sha `995877ef…`）、
  `/etc/systemd/journald.conf.d/journal-max-retention.conf`（sha `fad06ea3…`）与部署前 journal 状态（657.4M，保留 -2..0 boot）。
- 落盘（全部经 `device-ctl put` 两侧 sha 对齐）：
  - `/usr/local/sbin/elden-display-state.sh` 755，sha `fb440075…`
  - `/etc/systemd/system/elden-display-state.service` 644，sha `fd5079e1…`
  - `/etc/systemd/system/elden-display-state.timer` 644，sha `e10fa1a7…`
  - `/etc/systemd/journald.conf.d/journal-persist-elden.conf` 644，sha `35cc3f24…`
- 启用与验收：
  - `systemctl daemon-reload && systemctl enable --now elden-display-state.timer` → `is-enabled=enabled`、`is-active=active`；
  - 立即 `tick` → `/var/lib/elden/display-state.tsv` 表头 + 2 行，所有行 `awk -F'\t' '{print NF}'` = 17；
  - `systemctl restart systemd-journald` 后 `systemd-analyze cat-config systemd/journald.conf` 显示
    `journal-persist-elden.conf` 排在 `journal-max-retention.conf` 之后，生效 `SystemMaxUse=2G/SystemMaxFileSize=32M/SystemMaxFiles=256/MaxRetentionSec=2week`。
- 回滚：`systemctl disable --now elden-display-state.timer && rm -f /etc/systemd/system/elden-display-state.{service,timer} /usr/local/sbin/elden-display-state.sh /etc/systemd/journald.conf.d/journal-persist-elden.conf /var/lib/elden/display-state.tsv && systemctl daemon-reload && systemctl restart systemd-journald`
  （原 `/etc/systemd/journald.conf*` 未改动，仍可回拷 `device/backup/display-state-deploy-20261227/`）。
- 仓内接线：`distro/rootfs/debian/stage.sh` 安装 journald drop-in；`distro/rootfs/debian/units-extra/` 自动装 units 并建
  `timers.target.wants`；`phosh/scripts/deploy-desktop-shell.sh` §28 做 check/fix 与 sha 对齐。


## 8. 上机闭环验收（2026-12-27 14:17–14:20 CST，PASS）

证据：`kernel/power/reports/artifacts/display-state-log-20261227/verification.txt`。

- **熄屏**（ScreenSaver `SetActive(true)`）：实测 `drm_dpms=Off`、`bl_power=4`；下一 30 s 采样行
  `14:17:48 … dpms=Off bl_power=4 brightness=1024` 正常落入 `/var/lib/elden/display-state.tsv`。
- **亮屏**（`SetActive(false)`）：实测回到 `dpms=On`、`bl_power=0`；下一采样行
  `14:18:20 … dpms=On bl_power=0` 正常落入；全程 0 条坏列（每行 17 字段）。
- **reboot 跨重启保留**：重启前 boot_id `c06c5b5c-…`、TSV 13 行；reboot 后 40 s ssh 恢复，
  新 boot_id `d7658960-3b5c-4985-b248-4c4c5b516419`，旧 13 行完好保留，新 `14:19:03` 行带新 boot_id
  与 `uptime_s=30.65` 追加；`elden-display-state.timer` 重启后仍 `enabled` + `active`。
- 测试脚本 `/tmp/display-state-{transition,wake}-test.sh` 已删除（设备 `/tmp` 清理确认）。
- **收尾屏态**（14:28 CST）：按统一验收口径置熄屏并读回 `drm_dpms=Off` / `bl_power=4`，30 s 后采样行 `14:27:51 … dpms=Off bl_power=4` 已落入 TSV；`verification.txt` 记 `teardown=… dpms_after=Off`。
