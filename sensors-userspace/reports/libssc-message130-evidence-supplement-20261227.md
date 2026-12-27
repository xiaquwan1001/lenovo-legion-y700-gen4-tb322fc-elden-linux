# libssc Message 130 投递包 §5 未证实项证据补充（2026-12-27）

- 日期：2026-12-27（CST）
- 目标：补 `sensors-userspace/drafts/libssc-upstream-20261224/POLISH.md` §5 里两个可查项：
  ① `0802` 错误码的原始日志；② accel attributes 的完整 rate 列表。
- 边界：只读/证据补充。**未改 PR/issue 草稿、未外发、未 commit/push**；未写设备 `/usr`、未装包、未改服务/配置；
  设备访问全程经 `device/scripts/device-ctl`（内部 `lib-device-lock.sh` 持锁），未在平板上编译。
- 设备现态（`device/scripts/device-ctl who`，2026-12-27 12:11 CST）：TB322FC/elden 在线（Linux），
  内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；`iio-sensor-proxy` 与 `ssc-udp-relay` 均 active。
- 设备锁：`device/scripts/device-lock.sh --status` 每次操作前均 `free (/tmp/elden-device-root_192_168_7_1.lock)`。

## 结论摘要

| 项 | 结论 | 一句话证据 |
|---|---|---|
| ① `0802` 原始日志 | **仍无法证实**（已扩充检索范围仍无原始日志） | 12-24 实验 artifacts 与全部可检索范围只有 `onchange-payload.log:64` 的 `0803`；`08 02` 仅出现在报告/草稿正文 |
| ② accel attributes 完整 rate 列表 | **已证实** | 真机只读 `GET_ATTRIBUTES` 全量 dump：`attr 6 (SAMPLE_RATE) = 25, 50, 100, 200, 400 Hz` |

---

## 1. `0802` 原始日志 —— 仍无法证实

前序表述来源：`sensors-userspace/reports/libssc-firmware-rate-device-test-20261224.md:38,50`（正文写「payload `0803`（另一次运行还出现 `0802`）」），
`libssc-message130-research-20261224.md:46-49` 已标未证实。本轮扩大范围复查，**仍未找到 payload `0802` 的原始日志**。

| 检索范围 | 命令（工作目录 `/home/xuqianhui/y700-elden`） | 结果 |
|---|---|---|
| 12-24 实验 artifacts（12 个日志） | `grep -rn -e "08 02" -e "0802" -e "payload" phosh/reports/artifacts/libssc-firmware-rate-20261224/` | 仅 `onchange-payload.log:64: Message 130 payload (2 bytes): 0803`；`0802` 无（其余命中为 `t_ms=…0802…` / `pid=1600802` 噪声） |
| 仓内定向目录 | `grep -rn "Message 130" device/logs device/runs device/reports kernel/sensors sensors-userspace phosh/reports` 与 `grep -rn "payload (2 bytes)" …` | `payload (2 bytes)` 仅命中 `onchange-payload.log:64` 与报告正文；无第二个 payload 日志 |
| git 历史 | `git log --all -S"08 02" -- sensors-userspace phosh/reports kernel/sensors device/reports` | 4 个 commit（`62e004fdae`、`995ed7f3e8`、`db783f6900`、`6da9cb41b2`）全部是报告/草稿正文入库或重排，**从未有过含 0802 的日志文件** |
| 宿主 `/tmp` | `grep -rIl -e "Message 130" /tmp`、`grep -rn "0802" /tmp/*ssc* /tmp/*rate*` | 无 0802 payload；`/tmp/libssc-message130{,-devtest}` 只有构建产物/测试日志 |
| pi 会话缓存（含 12-24 的 bash 落盘） | `grep -rIn "08 02" /home/xuqianhui/.cache/pi-tmp`、12-24 `pi-bash-*.log` 里 `Message 130` 上下文 | 只有报告/草稿正文那一句；`payload (2 bytes)` 无命中 |
| 设备 journal | `device-ctl ssh 'journalctl --list-boots; journalctl --no-pager -o short-iso \| grep -i -e "Message 130" -e "payload (2 bytes)" -e "0802"'` | 无 `Message 130`/`payload` 行；当前保留的 boot 都是 2026-12-27（12-24 的 boot 已不在 journal 内），0802 命中均为时间戳/数值噪声 |
| 设备 `/tmp` | `device-ctl ssh 'ls /tmp'` | 12-24 临时实验目录（`/tmp/ssc-rate-exp`）已随重启清空，无遗留日志 |

**判据口径**：
- `sns_std_error` 枚举 `2 = NOT_SUPPORTED` 仍是 proto 层事实（`sns_std_type.proto`，见 `libssc-message130-research-20261224.md:33`），**但「本机固件确实回过 `0802`」这一观测仍无原始日志支撑**。
- 因此 `POLISH.md` §5 第 1 条应维持「未证实」，PR/issue #141 正文不引用 `0802`（现有草稿确实未引用，见 `issue-141-reply-draft.md` / `pr-141-description.md`，仅用 `0803`）。
- 记录（不外发、不回改）：已发出的 GitLab iio-sensor-proxy issue #378 note `3876521`（`issue-378-firmware-followup.md:5`）里有 "once 08 02" 字样，属既成事实；本轮不追加评论、不修改草稿。

## 2. accel attributes 完整 rate 列表 —— 已证实

### 2.1 方法（只读 GET_ATTRIBUTES，不 enable）

1. 宿主 `/tmp` 复制 libssc 源码副本（`main` 61d3f467 + 仓内 message130 补丁，与 `sensors-userspace/patches/libssc-message130-20261227/` 同源），
   在 `src/libssc-sensor.c` 的 attributes 分支开头加一段临时 `g_debug("ATTRPROBE id=%d n=%zu <values>")`，遍历 `attr_msg->attr[i]` 与 `value_array->v[j]` 打印全部值。
   补丁后源码留档：`sensors-userspace/reports/artifacts/libssc-attr-probe-20261227/libssc-sensor.c.attrprobe-patched`（未入库，本地留档）。
2. 交叉编译（`aarch64-linux-gnu-gcc`，cross file `/tmp/b34-fix/sscbuild/cross.ini`，`PATH` 补 `/tmp/b34-fix/hostbin/usr/bin` 以取 `protoc-gen-c`）得到 `libssc.so.2`
   （sha256 `aed375677c0163f75ed71a01eef620b9eae0b9f669e8183d212e136c6af372a3`）。
3. 写一个最小 probe（`probe-attrs.c`）：只调 `ssc_sensor_accelerometer_new_sync()`（= SUID + `SSC_MSG_REQUEST_GET_ATTRIBUTES`，
   **不发 513/514、不 open**，见 `libssc-sensor.c:521-616`），打印属性后退出（交叉编出的 `probe-attrs` 二进制 sha256 `778022b6b6f734b7c214c2bac44bef4afca7163185e5cb1e3b16597865d8725d`；源件 `probe-attrs.c` 见 artifacts）。
4. `device-ctl put` 上传到设备 `/tmp/ssc-attr-probe-exp/`，在 `device-lock` 下 `timeout -k 2 20 probe-attrs`（`G_MESSAGES_DEBUG=all`）。
   执行脚本：`…/artifacts/libssc-attr-probe-20261227/device-run.sh`；完整日志：`…/artifacts/libssc-attr-probe-20261227/device-attrprobe.log`（sha256 `68d7834f856ef9c45129bc4fba1f146403476ecbea2de2619c3628c2f7d2fd22`）。

### 2.2 真机读数（2026-12-27T12:12:03+08:00，`device-attrprobe.log:53-87`）

- 日志无 `Enabling sensor` 行（`grep -c "Enabling sensor" = 0`），即**只有 GET_ATTRIBUTES，传感器未启用**；`Probe RC=0`。

关键 attributes（libssc 常量见 `src/libssc-common-private.h:55-79`）：

| attr id | 常量 | 值 |
|---|---|---|
| 6 | `SSC_ATTRIBUTE_SAMPLE_RATE` | **n=5：`25, 50, 100, 200, 400` Hz** |
| 16 | `SSC_ATTRIBUTE_STREAM_TYPE` | `i:0`（continuous） |
| 12 | `SSC_ATTRIBUTE_OPERATING_MODES` | `LPM, NORMAL, HIGH_PERF` |
| 25 | `SSC_ATTRIBUTE_LOW_LATENCY_RATES` | `f:800` |
| 7 | `SSC_ATTRIBUTE_SAMPLE_RESOLUTIONS` | 5 档：`0.000299275 / 0.00059855 / 0.0011971 / 0.0023942 / 0.0047884` |
| 23 | `SSC_ATTRIBUTE_SELECTED_RESULTION` | `f:0.0047884` |
| 0/1/2/3/5 | name/vendor/type/available/api | `icm4x6xa` / `TDK-Invensense` / `accel` / `b:1` / `sns_accel.proto` |

（完整 25 行 dump 见 artifact：id 4=`514`、8=`100`、9=`50,240,240`、10=`6`、11 n=5、13=`b:1`、14=`b:0`、15=`16`、17=`b:0`、
18=`0`、19=`0`、21=`b:1`、22=`3,2,1`、24 n=1。）

### 2.3 结论与局限

- **已证实**：本机 `icm4x6xa` accel 固件 attributes 的 rate 列表是 **5 档 `[25, 50, 100, 200, 400] Hz`**，**最低 25 Hz**。
  这也解释了 12-24 的实证：请求 5 Hz / 1 Hz 不在列表内 ⇒ 固件忽略（仍 ≈25 Hz，见 `libssc-firmware-rate-device-test-20261224.md:37-38`）；
  libssc「只取第一个正值」读到的正是 `25.000000 Hz`，与列表首值一致，**不是 libssc 截断错误**。
- 未证实项收窄：`POLISH.md` §5 第 2 条「未拿到 accel attributes 的完整 rate 列表」**可更新为已证实**（完整列表见上）；
  「不宣称可降频」的结论不变（列表最低 25 Hz，仍在列表内的更低档不存在）。
- 局限（如实记）：
  1. `id=11 AVAILABLE_RANGES`（n=5）与 `id=24 SELECTED_RANGE`（n=1）的值是**嵌套数组**（`SscAttrValue.a`），本次 probe 未递归展开，
     只打印出 `n` 未打印子值 ⇒ 这两项**仍未解码**；不影响 rate 结论（id=6 是权威 rate 列表）。
  2. probe 的 `g_print` 行把 `stream-type/sample-rate/available` 打成 `(null)`，原因是这三个 GObject 属性不是字符串类型而我用了 `gchar **`
     取值（`GLib-GObject-CRITICAL: G_VALUE_HOLDS_UINT/FLOAT/BOOLEAN` 三行）；**以 libssc 自身 `g_debug` 行（`stream-type: continuous` / `sample-rate: 25.000000 Hz` / `available: yes`）为准**，
     数据本身已正确解析。
  3. 本次只测 accel；ALS/proximity 的 rate 列表未取（与 §5 项无关）。

---

## 3. 设备访问、状态与清理记录（如实记）

- **是否动过设备**：动过（只读查询）。命令：`device-ctl who`、`device-ctl ssh 'mkdir -p …'`、3× `device-ctl put`、
  `device-ctl ssh 'sh /tmp/ssc-attr-probe-exp/run.sh'`、`device-ctl ssh 'rm -rf …; ls; ps; systemctl is-active'`。
- 设备侧写入：仅 `/tmp/ssc-attr-probe-exp/{libssc.so.2,probe-attrs,run.sh}`（tmpfs，未落盘到 `/usr` 或持久分区）。
  **已清理**：`rm -rf /tmp/ssc-attr-probe-exp` 后复查 `ls: 无法访问 '/tmp/ssc-attr-probe-exp'`；
  `ps -eo comm | grep -c probe-attrs = 0`。
- 设备状态未变：`systemctl is-active iio-sensor-proxy.service ssc-udp-relay.service` 运行前后均 `active active`；
  日志无 `Enabling sensor`（未 enable/disable 任何传感器）；未装包、未改 `/usr`、未改服务/配置、未重启。
- 设备锁：每次访问前 `device-lock.sh --status` = `free`；`device-ctl` 每条 ssh/put 内部自持锁（输出 `[lock] acquired（1 pid=…）`），未抢锁、未长时间持有。
- 宿主 `/tmp` 残留：本轮创建的 `/tmp/ssc-attr-probe-tree`、`/tmp/ssc-attr-stage`、`/tmp/ssc-attr-probe-*.log` 已删除；
  证据已落到 `sensors-userspace/reports/artifacts/libssc-attr-probe-20261227/`（`.gitignore:190 **/reports/artifacts/**` 忽略，不入库，与 12-24 artifacts 同口径）。
- 未改动任何既有草稿/补丁：`sensors-userspace/drafts/…`、`sensors-userspace/patches/…` 本轮零编辑。

## 4. 对 POLISH.md §5 的建议改法（建议，未改文件）

1. `0802`：维持未证实，可加一句「已扩充检索（artifacts/仓内定向目录/git 历史/宿主 /tmp/pi 缓存/设备 journal）仍无原始日志」。
2. accel attributes rate：可改为「已证实 attrs 列 `25/50/100/200/400 Hz`（最低 25 Hz）；仍不宣称可降频」。
3. 其余（无功耗实测、on-change 仅本机固件行为）：不变。
