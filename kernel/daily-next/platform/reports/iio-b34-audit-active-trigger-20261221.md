# B34 复核 + 主动触发：旧结论勘误、确定性忙等触发、S2 嵌套栈、S1 路径真实 SEGV core（2026-12-21 14:19–14:47 CST）

> 结论先行：**「P0 自然 SEGV coredump 仍未捕获」不是误判**（12-20 那次确为自然 SEGV，但当时无 coredump 通道；13:57 那枚 iio core 是 `kill -SEGV` 受控注入，`si_code=SI_USER`）。
> 但旧报告有 **4 处分析/实验口径错误**（§1）；本轮改为主动触发，得到：确定性忙等触发（§2）、S2 嵌套栈实证（§3）、以及**经故障注入诱发的一枚真实 SIGSEGV/SIGSEGV_MAPERR core**（§4，**非** 12-20 自然崩复现，明确分层）。

## 0. 数字结论

| 项 | 实测 | 出处 |
|---|---|---|
| 12-20 自然 SEGV（原始 systemctl status） | `Process: 888 ... (code=killed, signal=SEGV)`；`Active: failed (Result: signal) since 18:56:34`；`Duration 3h24min52.838s`；`CPU 3h24min25.853s`（99.76%） | 12-20 会话 `2026-12-20T11-57-31-704Z_2a187f4e…jsonl:280`（原样 toolResult；非二手报告） |
| 12-20 无 core 的机制 | 12:51 现场 `kernel.core_pattern=core`、`systemd-coredump=absent`、`coredumpctl=absent`；忙等实例 12:50 快照 `proc-limits` 显示 `Max core file size 0`（drop-in 12:52 才写） | `device/out/iio-b34/check-20261221-125021.log`；`collect-20261221-125133/.../proc-limits` |
| 13:57 iio core 性质 | session `33abe472…jsonl:93-94` 明写 `kill -SEGV $pid`（pid=1110，13:57:16）；`coredumpctl info 3e56…` = `Signal: 11 si_code: SI_USER` | 同上；设备 `coredumpctl info`（本轮 14:37 复核） |
| 确定性忙等触发 | 空闲 iio 上由 D-Bus 客户端 `ClaimProximity` ⇒ 进程 100% 单核（pid 126378 `ticks2s=200`；pid 133788 `ticks2s=201`），栈 `ppoll ← g_main_context_iteration ← libssc+0x8314 ← ssc_sensor_proximity_open_sync+0x5c ← iio+0xd8a4` | `device/out/iio-b34/claim-release-20261221-1431.log`、`...1437.log`；`strace-fd-20261221-1450.log`；设备 pid126378 gdb bt |
| 邻近传感器 enable 永不返回 | 独立 `ssccli --sensor proximity --timeout 5` rc=124、无输出 ⇒ iio 的 `ssc_sensor_proximity_open_sync` 永久自旋可复现 | 设备 14:39/14:29 实测 |
| S2 嵌套栈实证 | 同一持留 sender 做 Claim/Release 循环 310 次/110 s：`[stack]` VMA **135,168 → 249,856 B**（随后 **380,928 B**）；gdb `bt 25` 见连续重复帧 `g_main_context_iteration ← libssc+0x8314 ← ssc_sensor_proximity_open_sync ← iio+0xd8a4` | `device/out/iio-b34/nested-spin-20261221-1442.log`；设备 14:44 gdb |
| S2 为何不崩 | `systemctl show iio-sensor-proxy -p LimitSTACK` = **infinity**；栈顶 `0xffffec1a2000` 与下方 vvar/vdso（`0xff0513e4e000`）间仍有 ≈4.2 GB ⇒ 实际跑批不会触栈溢出 SEGV | 设备 maps / systemctl show（14:44） |
| S1 路径 SEGV core（故障注入） | 14:45:08 pid **157079**：gdb `close(19)`（QRTR 传感器 fd）后 `ClaimLight` → `failed`/`Result=core-dump`/`ExecMainStatus=11`；core `b39aa66d…`，**Signal 11 SEGV_MAPERR**，1.2M，fault addr `0xda55caea32d5b480`（垃圾指针） | 设备 `coredumpctl info 157079`；宿主 `collect-20261221-144556/bundle/core.iio-sensor-prox…157079…zst` |
| S1 core 栈 | `#3 __vasprintf_chk ← #7 g_log ← #8 libssc+0x9744`（反汇编 `g_log` 调用点，格式串 rodata `0xfe40` = **`"Sensor enable request failed: %s"`**，参数 `error->message`）`← g_simple_async_result_complete/libqmi ← g_main_context_iteration ← libssc+0x8314 ← ssc_sensor_light_open_sync ← iio+0xdc30 (ssc_light_set_polling)` | core bt（设备 gdb 18.1）；反汇编 `libssc.so.2` |
| 设备恢复态 | `iio-sensor-proxy` active pid **160703**，三属性 `true/true/true`，`systemctl --failed` 空；monitor timer 仍 active（armed，LimitCORE=infinity 仍在） | 本轮 14:46 设备复核 |

## 1. 旧结论复核（哪些对 / 哪些要改）

**成立（不是误判）：**
1. 12-20 18:56:34 是**真实自然 SEGV**：原始 `systemctl status` 输出（非二手摘要）为 `signal=SEGV`、`Result: signal`、CPU 3h24m25.853s / wall 3h24m52.838s；外围会话无任何 kill 动作（18:56 CST ≈ 10:56Z，当时会话只在做 GitLab 外发）。
2. **当时不可能留 core**：`core_pattern=core` + `systemd-coredump absent` + `LimitCORE` 默认 0；P0 口径要求 core/`bt full`，因此「P0 未捕获」是事实，不是分析错误。
3. 13:57 那枚 `core.iio-sensor-prox…1110` 确为**受控注入**（`kill -SEGV 1110`；`si_code=SI_USER`），不能当自然崩证据。

**旧报告需勘误 4 处：**
- **E1（历史调研 §4「12-20 从启动就满载」）**：口径过强。`CPU 3h24m25.853s / wall 3h24m52.938s` 只说明**总空闲 ≤27.09 s**，即自旋在启动后约 27 s 内开始（与「启动/名字上总线后首个 proximity claim」相容），不能据此断言 `t=0`，也不能裁决 discovery vs claim 入口。
- **E2（历史调研「S2 可用 claim 压测逼栈」/ 首轮 E3 失效）**：`Claim/Release` 按 D-Bus **unique name 引用计数**；临时 `busctl` sender 加压时，若已有 sender 持 claim，`Claim` 走「size>1 立即返回」分支、`Release` 只删自己，**不触发 open/close**。另外 `ssc_proximity_set_polling(TRUE)` 首行 `if (drv_data->measurement_id) return;` ⇒ 只重复 Claim 不会嵌套。必须**同一持留 sender 先 Release（清 measurement_id）再 Claim** 才会逐层嵌套（本轮已实证，见 §2）。
- **E3（历史调研「S1 只能等 SSC 不应答 / 必须 reboot」）**：偏悲观。S1 的实际缺陷在 libssc v0.4.4 错误路径（`open/close` 失败时 wrapper 丢 error，或 `g_debug("...%s", error->message)` 使用无效 message）；无需停 `elden-sensorspd`/reboot，只要让某个 libssc client 的 QRTR send 失败即可在 `ClaimLight` 上稳定命中（本轮故障注入实证，见 §4）。
- **E4（首轮 E2 报告「早期 claim 未送达、触发源未知」）**：已澄清——`busctl ClaimProximity` 在服务已上总线后本身就能触发自旋（`claim` 调用会因首读数永不返回而超时，但服务器端已进 `open_sync`）；服务刚启动尚未注册总线名时才会 `name not provided`。

## 2. 主动触发 A：确定性忙等（不必干等）

- 空闲 iio（三属性 true）上直接 `busctl call --timeout=… ClaimProximity`：
  - 14:28:19 pid 126378 `before ticks2s=0` → `ClaimProximity` timeout → `after ticks2s=200`；
  - 14:37 前后 pid 133788 同样 `ClaimProximity timeout` → `ticks2s=201`；栈与 12-21 首轮/12-20 同形。
- 独立 libssc 客户端 `ssccli --sensor proximity --timeout 5` 也 **rc=124 无输出** ⇒ 本机 proximity 的 SSC enable 回复/首测量永远不来；这解释了「任何客户端 ClaimProximity 都自旋」与 12-21 两个实例。
- 自旋后同一持留 sender 调 `ReleaseProximity` 返回 ok，但进程继续自旋（`close_sync` 仅异步发出 disable 即返回 True；外层 open_sync 仍等）。

## 3. 主动触发 B：S2 嵌套栈（实证存在，但非现实崩因）

- 脚本：`/tmp/b34-nested-spin.py`（设备侧；同一 D-Bus connection 循环 `ClaimProximity(350ms 超时) → ReleaseProximity`）。
- 310 次/110 s：`[stack]` **135,168 → 249,856 B**（线性增长 ~370–650 B/cycle），停止后继续扩到 **380,928 B**；gdb `bt 25` 看到连续重复的 `g_main_context_iteration → libssc+0x8314 → ssc_sensor_proximity_open_sync+0x5c → iio+0xd8a4 → iio+0x742c → gio → glib`（每层约 4 帧）。
- 结论：`Claim→Release→Claim` 的**重入嵌套**是真实内存/栈泄漏缺陷（与 #441 族），但 `LimitSTACK=infinity` 且栈下有 ~4.2 GB 空洞 ⇒ **不能用它在合理时间逼出 SEGV**；12-21 忙等快照 `[stack]` 一直 132 KiB 也说明自然运行未触发此形态。

## 4. 主动触发 C：S1 路径真实 SEGV core（故障注入，分层标注）

> **性质声明**：这是**主动故障注入**（`gdb` 关闭 iio 的 libssc QRTR fd 迫使 send 失败）诱发的**真实 SIGSEGV**（非 `kill` 注入、`si_code=SEGV_MAPERR`），用于验证 S1 崩溃路径与 coredump 链路；**不等于** 12-20 自然崩根因已证实。

步骤与读数：
1. 重启 iio 得干净实例 pid 157079；strace 确认 `sendto(19, …, sa_family=AF_QIPCRTR, sq_node=5, sq_port=0x15)` 是该实例的 libssc 传感器通道（`strace-fd-20261221-1450.log`）。
2. `gdb -batch -p 157079 -ex 'call (int) close(19)'`（返回 `$1=0`；gdb detach 后 fd 号被其它 socket 复用为 331241，但旧 QRTR fd 已关）。
3. `busctl call --timeout=3 … ClaimLight` → `Call failed: Message recipient disconnected…`；服务 `failed`、`Result=core-dump`、`ExecMainStatus=11`。
4. `coredumpctl info 157079`：`Signal: 11 (SEGV) si_code: SEGV_MAPERR`；1.2 MiB；栈顶 `__vasprintf_chk ← g_log ← libssc+0x9744`，反汇编该点正是 `g_debug("Sensor enable request failed: %s", error->message)`（rodata 0xfe40），fault addr `0xda55caea32d5b480`（无效 message 指针）；调用链经 `libssc ssc_sensor_light_open_sync ← iio+0xdc30 (ssc_light_set_polling)`。
5. 故 **S1 类路径确实可产出 core**：libssc v0.4.4 在 `send_finish` 失败时 `error->message` 为无效指针/未正确初始化，`g_log` 内爆 SEGV_MAPERR；与 `#129`（propagate GError）缺失同族。

证据：宿主 `device/out/iio-b34/collect-20261221-144556/`（含新 core zst + 旧 1110 core + 全部事件）、`device/out/iio-b34/{dbusmon-claimant-…,claim-release-…,fresh-claim-release-…,nested-spin-…,strace-fd-…}.log`；设备事件 `20261221-144512-crash-157079/`（DONE；注：该 crash 快照的 `coredump-info.txt` 写 `No coredumps found`，是快照抓取时机/过滤口径 bug，core 本体已在 `/var/lib/systemd/coredump` 并随 collect 拉回）。

## 5. 设备现态 / 回滚

- 已恢复生产运行：`iio-sensor-proxy` active pid **160703**（reset-failed+start，三属性 true×3、`--failed`=0）。
- B34 取证件保持 armed：`elden-iio-b34-monitor.timer` active；`10-b34-core.conf`（LimitCORE=infinity）仍在；`core_pattern=systemd-coredump`。
- 回滚命令不变：`kernel/sensors/scripts/iio-b34.sh disarm --yes`（保留 `/var/lib/iio-b34`）；drop-in/core_pattern 回滚见设备 `/var/lib/iio-b34/ARMED.txt`。
- 本轮未停/未重启 `elden-sensorspd`（未触碰 DSP attach 面 / #692）；未改内核/DT/槽位。

## 6. 仍未解 / 下一步（不再干等）

- **12-20 自然 SEGV 的精确触发**仍未复现：最可能入口 = 正常运行时某客户端 `ClaimProximity` → open_sync 永久自旋（已可确定性触发），随后发生**某次 SSC 错误/close** 走 §4 同族错误路径或报告回调 UAF；没有当时 core/栈仍不能唯一归因。
- 若要继续逼近自然路径：① 在自旋实例上做 proximity 物理近/远触发或 SSC 链路瞬断（需上机/需受控实验，避免停 sensorspd）；② 给 iio 部署带 `-g` 符号/`#129` 类修复做 A/B（本轮未做、未改设备二进制）。
- 上游落账草稿仍在本仓 `kernel/sensors/patches/iio-sensor-proxy-20261128/`，未投。
