# r108 lane B · RESET-INSTRUMENT — 下一次硬复位的「死前现场」可观测化（2026-12-15）

> 角色：worker（设备写，带备份/回滚）。设备 `root@192.168.7.1`（elden / TB322FC，内核
> `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`）。全程 `device/scripts/device-lock.sh -w 900` 持锁。
> 上位：`.pi/plans/2026-12-15-r108.md` lane B、`TASKS/next/T134.md`、`reports/reboot-investigation-20261215.md` §4.1/§4.3、
> `reports/reboot-investigation-hub-20261215.md` §4.2/§4.3、`reports/pstore-blk-console-storm-20261214.md`、`PITFALLS #928`。
> 边界：未改内核/槽位/引导、未开 PMIC 硬看门狗、未在设备编译；物理动作归人；未碰非本机 adb 设备。

## §0 一页结论（PASS）

1. **设备侧心跳已落地并跨一次计划内 `systemctl reboot` 实测归档绿**：
   - 新 unit `elden-hb.service`（`/usr/local/sbin/elden-hb.sh`，每 10 s 向 `/dev/kmsg` 写一行
     `<6>elden-hb up=<uptime> load=<load1> proc=<n> freq=<MHz>;`），`is-enabled=enabled`、`is-active=active`。
   - 重启后 `/var/log/pstore/20261215-133148-console-pstore_blk-0`（294 214 B）里 **grep -a 到 8 条 `elden-hb` 行**，
     首条 `up=13856`、末条 `up=13926`、间隔 10.004–10.006 s；最后 3 条 console 是 `systemd-shutdown`
     （证明这次是**计划内干净重启**，不是硬复位；真正硬复位时末条心跳即「死前最后 10 s」现场）。
   - ABL 新件留存：`/var/log/elden-abl/1797312697-49f3360c.img`（8 388 608 B）+ `.meta`，`*.img` 计数 20→20，
     最旧被裁（`1797298742-c298aa27` 之前的一份）；`boot_id` `c298aa27…` → `49f3360c…`；基线 unit sha 全部未变。
   - 无 console 风暴/不自激：10 s 窗口 `dmesg` 仅 +1~2 行（= 心跳 + healthd），`load1` 0.2–0.5，
     journal 增量 +109/10 s 经归因为既有 `iio-sensor-proxy`（100 条/10 s），与心跳无关；`printk` 仍 `1 4 1 7`。
2. **平板 hub 侧只读 tick 已落地**：user 1001 的 `hub-tick.timer`（`OnCalendar=*-*-* *:*:00`，60 s）→
   `hub-tick.service` 每 60 s 追加 `<ISO时间> <load1> <pi rpc 进程数>` 到 `~xuqianhui1001/.pi/hub-tick.log`；
   重启前后都持续出线（日志 6 行）；未改 pi-hub 源码。
3. 回滚命令与「下次硬复位后怎么读」一条命令见 §4/§5。

## §1 设计与防风暴判据（前置对照 `reports/pstore-blk-console-storm-20261214.md` / `PITFALLS #928`）

| 风险 | 本轮设计 |
|---|---|
| `#928`：pstore 写路径里 printk 自激成 boot 循环 | 心跳在**用户态**写 `/dev/kmsg`，不触碰内核 pstore 写路径、不加任何内核诊断 printk；内核/槽位/引导未改 |
| console 风暴（行率失控） | 每 `HB_INTERVAL=10 s` **只写 1 条 <6> 级单行**；写失败静默（`2>/dev/null || true`），脚本内无循环打印；unit 带 `Nice=10`、`IOSchedulingClass=idle`、`MemoryMax=32M`、`RestartSec=5` |
| 级别是否会被 console 过滤 | 设备 cmdline 含 `ignore_loglevel`（`printk: debug: ignoring loglevel setting.`），console_loglevel 仍 `1 4 1 7`；实测用户态 `/dev/kmsg` 行（与 `healthd` 同路径）被 pstore/blk console 前端逐字归档 |
| 采样时机 | `After=pstore-catch.service`（pstore/blk 在 ~9.7 s attach 于 multi-user），心跳首条在 `up=10` 落 console 区 |
| 开销 | `/bin/sh` 单进程，每 10 s 读 3 个 /proc/sysfs 小文件 + 一次 `/proc/[0-9]*` glob 计数（~520 项）；无 fork（除 `sleep`） |

心跳源文本（staging 与设备同 sha）：
`out/reboot-r108-instrument/staging/elden-hb.sh`、`…/elden-hb.service`、`…/hub-tick.sh`、`…/hub-tick.service`、`…/hub-tick.timer`。

## §2 部署清单、sha 与写前备份

设备侧只新增以下件（部署前 6 个目标路径均 `ABSENT`，见 `out/reboot-r108-instrument/backup/pre-state.txt`；
基线件 `elden-probe.service`/`pstore-catch.service`/`abl-dump.service`/`pstore-catch.sh` 部署前后 sha 逐字相同）：

| 设备路径 | sha256 | 状态 |
|---|---|---|
| `/usr/local/sbin/elden-hb.sh` | `cc28729061f55840b4995dce4113b3ffd0ced08390e4a3ab59c2cc96c0012385` | 0755 |
| `/etc/systemd/system/elden-hb.service` | `eb63c00346f37325dd02c746244bcfcf8d8246e09854c634fb23741a39a0b04a` | 0644，enabled（`multi-user.target.wants` 软链） |
| `/home/xuqianhui1001/.local/bin/hub-tick.sh` | `789f452a5910f25c93cc819ce8ddbf5726e36b78565731a56dc142ced3b9d206` | 0755，属主 1001 |
| `/home/xuqianhui1001/.config/systemd/user/hub-tick.service` | `6ce31aa95f87775589824dcd8a0dc0b5725768ef5d3aba7344f9526ff9d93319` | 0644 |
| `/home/xuqianhui1001/.config/systemd/user/hub-tick.timer` | `881f9d7a8df04e22d3d6b662647cae15dd24a91db19b2f90ea8b039042fc9684` | 0644，enabled（`timers.target.wants` 软链） |
| `/home/xuqianhui1001/.pi/hub-tick.log` | 运行时生成 | 运行时追加 |

`elden-hb.service` 文本：

```ini
[Unit]
Description=elden-hb: per-10s uptime/load/proc/freq heartbeat to /dev/kmsg (pstore/blk console archive, T134)
After=pstore-catch.service
Requires=local-fs.target

[Service]
Type=simple
ExecStart=/usr/local/sbin/elden-hb.sh
Restart=always
RestartSec=5
Nice=10
MemoryMax=32M
IOSchedulingClass=idle

[Install]
WantedBy=multi-user.target
```

`hub-tick.timer` 文本：

```ini
[Unit]
Description=hub-tick every 60s (read-only load1/session counter)

[Timer]
OnCalendar=*-*-* *:*:00
AccuracySec=1s
Unit=hub-tick.service

[Install]
WantedBy=timers.target
```

## §3 验证读数（全部设备实测）

### 3.1 部署后（boot `c298aa27…`，重启前）

- `systemctl is-enabled elden-hb.service` = `enabled`，`is-active` = `active`；`systemctl --failed` = 空；`journalctl -u elden-hb` 有 `Started elden-hb.service`。
- `dmesg | grep elden-hb`（原文，8 条，格式检查 8/8 匹配 `^elden-hb up=[0-9]+ load=[0-9.]+ proc=[0-9]+ freq=[0-9]+;$`）：

```
[13856.540055] [ T262614] elden-hb up=13856 load=0.48 proc=519 freq=3532;
[13866.543895] [ T262614] elden-hb up=13866 load=0.40 proc=517 freq=556;
[13876.549879] [ T262614] elden-hb up=13876 load=0.34 proc=517 freq=556;
[13886.554820] [ T262614] elden-hb up=13886 load=0.29 proc=518 freq=556;
[13896.559898] [ T262614] elden-hb up=13896 load=0.32 proc=518 freq=556;
[13906.566197] [ T262614] elden-hb up=13906 load=0.27 proc=518 freq=556;
[13916.571191] [ T262614] elden-hb up=13916 load=0.23 proc=518 freq=556;
[13926.575972] [ T262614] elden-hb up=13926 load=0.27 proc=522 freq=556;
```

- 间隔：10.00384 / 10.00598 / 10.00494 / 10.00508 / 10.00630 / 10.00499 / 10.00478 s（均值 **10.005 s**，漂移 <10 ms 级）。
- 无风暴（10 s 窗口两次）：`dmesg_lines 2818 -> 2819 (+1 in 10s)`；`load1 0.23 -> 0.33`；`printk 1 4 1 7`。
  后续复核：`dmesg_delta=+2 in 10s`；`journal_delta=+109~232 in 10s` 归因 = 既有 `iio-sensor-proxy`（100 条/10 s）+ `tailscaled/chrony` 等，与心跳无关（心跳只贡献 kmsg 1 条/10 s）。
- `freq` 读 `cpu0 scaling_cur_freq`：空闲 556 MHz、短时 3532 MHz（随 cpufreq 波动的正常值；如要按 cluster 取值可在下次迭代扩展）。
- hub tick：`timer-enabled=enabled`、`timer-active=active`；日志前 2 行
  `2026-12-15T13:30:32+0800 0.48 0`、`2026-12-15T13:31:00+0800 0.29 0`（间隔 28 s 因 13:30:32 手工首跑 + 下一个整分触发；之后整分 60 s）。

### 3.2 计划内重启 + 跨重启归档验证

- 持 `device-lock` 独占（脚本内确认锁已获取，`who` 仅本 ssh + 本机 seat/tty 会话），`sync; systemctl --no-block reboot`；
  `boot_id` `c298aa27-9ff3-4fb8-9177-b9b0c7ccf45e` → `49f3360c-428c-4b45-8cc9-e7d0d1c10fb2`（约 47 s 回来）。
- 重启后：`elden-hb.service` `enabled`+`active`；`systemctl --failed` 空；`dmesg` 心跳行
  `[   10.652050] … elden-hb up=10 load=2.77 proc=368 freq=3532;`、`[   20.655241] … up=20 …`（启动后即续跑；到 13:34 已 11 条，间隔仍 ~10.006 s）。
- **pstore 归档**：新件 `/var/log/pstore/20261215-133148-console-pstore_blk-0`（294 214 B）；
  `grep -ac 'elden-hb up='` = **8**；首末行与间隔同上 §3.1；末尾 3 行：

```
[13948.990400][    T1] systemd-shutdown[1]: Sending SIGTERM to remaining processes...
[13948.999000][  T549] systemd-journald[549]: Received SIGTERM from PID 1 (systemd-shutdow).
[13949.056154][    T1] systemd-shutdown[1]: Sending SIGKILL to remaining processes...
```

  ⇒ 这次是**干净重启**（末尾是 shutdown 序列）；真正硬复位时这里应为「末条 elden-hb + 末条 console」，即死前现场。
- **ABL 新件留存**：新增 `/var/log/elden-abl/1797312697-49f3360c.img`（8 388 608 B）+ `1797312697-49f3360c.meta`（820 B），
  `*.img` 计数 20（部署前 20；重启前为 `1797298742-c298aa27.img`）；新件留存、只裁最旧（T134/`PITFALLS #935` 修复继续有效）。
- **hub tick 跨重启**：`hub-tick.timer` `enabled`+`active`；重启后日志续写到 6 行（含 `13:32:00 … 3.47 0`、`13:33:08 … 2.54 0`、`13:34:00 … 1.10 0`）。
- 基线 unit sha 部署前后逐字相同（`elden-probe`、`pstore-catch`、`abl-dump`、`pstore-catch.sh`）。

## §4 回滚（设备 root@192.168.7.1，持 `device-lock`）

```sh
# 1) 设备心跳
systemctl disable --now elden-hb.service
rm -f /etc/systemd/system/elden-hb.service /usr/local/sbin/elden-hb.sh
systemctl daemon-reload

# 2) hub tick（用户 1001）
su -s /bin/sh xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user disable --now hub-tick.timer'
rm -f /home/xuqianhui1001/.config/systemd/user/hub-tick.service \
      /home/xuqianhui1001/.config/systemd/user/hub-tick.timer \
      /home/xuqianhui1001/.local/bin/hub-tick.sh \
      /home/xuqianhui1001/.pi/hub-tick.log
su -s /bin/sh xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user daemon-reload'
```

（只停不删：`systemctl disable --now elden-hb.service` / `systemctl --user disable --now hub-tick.timer`。）

## §5 下次硬复位后怎么读（一条命令）

```sh
f=$(ls -1t /var/log/pstore/*-console-pstore_blk-0 | head -1); grep -a 'elden-hb' "$f" | tail -10; echo '--- console tail ---'; tail -5 "$f"
```

- 末条 `elden-hb up=… load=… proc=… freq=…;` 与它后面 console 末行的时间差 = 死前最后采样点到熄火的间隔（≤10 s）；
  若末行是 panic/Oops 则同文件可见；若末行就是心跳/healthd 然后直接断 ⇒ 与 12-15 00:10 同族硬复位（APSS 无遗言）。
- hub 侧对齐：`tail -20 /home/xuqianhui1001/.pi/hub-tick.log`（`ts load1 pi 进程数`；count>0 时与设备 `load/proc` 互校）。
- ABL：`ls -1t /var/log/elden-abl/*.img | head -1`（应出现新 `<btime>-<新bootid8>.img`）。
- 本次 `elden-hb` 心跳行落在 pstore console 件而不是 pmsg（`PITFALLS #927` 已证 ramoops pmsg 跨复位不可用）。

## §6 边界 / 未取证

- **真实硬复位下的归档只在计划内重启验证过**（pstore console 跨一次冷启动逐字读回 8 条心跳 + ABL 新件）；下一次真实的未计划硬复位仍需按 §5 复核（含「死前最后 10 s」的 `load/proc/freq` 读数）。
- `freq` 取 `cpu0` 单核；`proc` 含全部进程（~520 空闲、~870 开机后）；`load1` 来自 `/proc/loadavg`。
- 未改任何内核/槽位/引导/`TASKS/**`/`versions/**`/`patches/**`；未 `git commit`。

## §7 原件指针

- `out/reboot-r108-instrument/run.sh`（阶段 1–9 编排；首次在 stage 5 因 `timeout` 不能执行 shell 函数中止，随后 `run2.sh` 续跑 5–9；两脚本均已修入 `trssh` 包装）
- `out/reboot-r108-instrument/run2.sh`、`staging/*`、`logs/*`、`backup/{pre-state.txt,bootids.txt,hubtick-lines-before.txt}`
- `reports/artifacts/reboot-r108-instrument/manifest.txt`、`reports/artifacts/r108/RESET-INSTRUMENT/receipt.md`
