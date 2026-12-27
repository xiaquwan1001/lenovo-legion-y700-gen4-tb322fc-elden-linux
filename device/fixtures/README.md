# device/fixtures — 夹具平台（统一 runner / 适配器 / 断言 / 设备侧只读快照）

> 性质：**host-only 编排器**。runner 本体不内联 ssh/scp/adb/fastboot；设备访问全部经
> `device/fixtures/adapters/*.sh` → `device/scripts/device-ctl` / `phosh/ux/scripts/atspi-probe.sh`
> 转发。本轮（P0）未上机：所有用例默认 `physical_residual=unverified`、`hil=not-executed`。
>
> 设计草案：`device/drafts/fixture-platform-runner-20261226.md`
> （方案稿：`device/reports/fixture-test-platform-plan-20261226.md`）。

## 快速开始

```sh
# 离线自测（不碰设备；含负例：阶段乱序/缺 layer/缺 --allow-input/五件套缺件/恢复不一致）
device/scripts/fixture-run.sh --selftest
python3 device/fixtures/asserts/assert_lib.py --selftest

# DSL 校验（所有场景）
python3 device/fixtures/runner/fixture_runner.py --validate-only device/fixtures/scenes/*.scene

# 看将执行的命令（不取锁、不建目录、不执行、不连设备）
device/scripts/fixture-run.sh device/fixtures/scenes/touch-smoke.scene --dry-run

# 真跑（会拿 device-lock + 注入输入，必须给 --allow-input；默认落新 UTC 证据目录）
device/scripts/fixture-run.sh device/fixtures/scenes/touch-smoke.scene --allow-input --layer L1
```

证据目录固定落 `device/reports/artifacts/<fixture>-<UTC>/`（`FIXTURE_OUT` 可覆盖），每次全新：
`scene.txt` / `summary.txt` / `MANIFEST.tsv` / `SHA256SUMS.txt` / `inputs/` / `effects/` /
`negative/` / `restore/` / `logs/`。不覆盖旧目录、不改 `reports/*.md`。

## 目录

```
device/scripts/fixture-run.sh       薄入口：DSL 预校验 → device-lock → 建证据目录 → runner
device/fixtures/
  runner/fixture_runner.py          python3 标准库：DSL 解析/阶段机/退出码/摘要/五件套门/停手阈值
  asserts/assert_lib.py             断言原语 + --selftest（只读证据目录，不连设备）
  adapters/observe.sh               帧/日志窗/a11y/读回/截屏/录音薄封装（强制 phosh/ux 路径）
  adapters/screen.sh                屏态终态统一适配器：熄屏/挂起 + 读回（收尾必用）
  adapters/touch.sh                 touch tap/swipe/arc（device-ctl 薄封装）
  adapters/key-input.sh             key（device-ctl key）；KEY_POWER/uhid 待 P1-1
  adapters/sensor.sh                SensorProxy 替身骨架（待 P0-4；当前真实执行 BLOCKED）
  adapters/audio.sh                 loopback/采集骨架（待 P1-3；当前真实执行 BLOCKED）
  adapters/android.sh               adb/uiautomator 骨架（归属守卫 ANDROID_SERIAL/ELDEN_SERIAL）
  adapters/qemu.sh                  QEMU/QMP 骨架（probe 查 host 依赖；QMP 待 P1-5）
  adapters/_common.sh               适配器共用路径/证据落盘小工具
  device/screen-geom.sh             设备侧只读：wlr-randr 输出列表/几何/transform/scale（POSIX sh）
  device/log-window.sh              设备侧只读：最近 N 秒 journal/dmesg 时间窗（POSIX sh）
  device/readback-restore.sh        设备侧只读：uname/几何/ps comm 计数/设备节点 + 屏态字段
                                    （drm_dpms/bl_power/actual_brightness/fb_blank/idle_delay/
                                     lock_enabled/sleep_inactive_*_type；无值写 na，不含时间戳）
  device/screen-teardown.sh         设备侧屏态终态：probe/blank/suspend/status（POSIX sh）
  scenes/*.scene                    样例场景（touch-smoke / rotate-4dir / inhibit-boundary）
  hw/hil-inventory.md               HIL 夹具清单与未执行标签
```

设备侧脚本一律 **POSIX sh**，由适配器经 `device-ctl put <本地> /tmp/fixture-<name>.sh --mode 755`
整文件上传后再 `sh` 执行（禁用 `ssh 'cat >'`，#800）；进程判定只用
`ps -eo comm | grep -cx <comm>`（禁 `pgrep -x`/`pkill -x`）。路径不硬编码个人家目录/序列号。

## 场景 DSL（行式；`#` 注释、空行忽略）

阶段顺序固定：`setup → baseline → action → settle/capture → assert → negative-control → restore → assert exit_restore → screen-teardown`。
runner 校验阶段单调（乱序/未知动词/0 断言/缺 layer/缺 negative-control/缺 screen-teardown ⇒ rc=2，不执行）。

```
fixture <name>                       # 必填；身份
layer L0|L1|L2|L3|L4                 # 必填；最高输入层（缺 layer 拒跑 rc=2）
setup   device-ctl wait-ssh 30       # 前置准备；失败 ⇒ BLOCKED（rc=4，零输入）
setup   observe probe
baseline frame pre | a11y-dump [args] | readback [NAME]
action  touch tap 512 420            # 输入投递（必产 inputs/ 证据；无 --allow-input ⇒ rc=3）
settle  1.2                          # 等待稳定（记录实际耗时）
capture frame after | log-window SECS | readback [NAME] | screencap | record WAV
assert  screen_bbox --base pre --frame after --region 0,0,1013,634 --diff-ratio>=0.02
negative-control touch tap 5 5       # 阴性对照段；后续动作落 negative/，断言记 neg
assert  screen_bbox --base after --frame neg-after --diff-ratio<0.005 --tag neg
restore restore-baseline             # 或 restore <adapter> teardown
assert  exit_restore                 # 基线 vs 恢复读回；不一致 RESTORE_FAIL
screen-teardown blank                # 收尾统一屏态终态（必填，在 restore 之后）：熄屏 + display_off 读回断言
# 可选：screen-teardown suspend（挂起 + suspend_stats 成功增量断言）
# 无 Linux 面板（host/QEMU/nested/Android）：screen-teardown na <原因> ⇒ summary screen_teardown=N/A
```

说明：
- `negative-control` 之后到 `restore` 之前的 `action/settle/capture/assert` 都属阴性对照段；
  `assert … --tag neg` 的判据**按字面求值**（用于表达「效应≈0/反向」），tag 只做分段标注。
- `action` 与 `settle/capture` 在进入 assert 之前允许交替（多方向旋转/多点采样）；
  一旦进入 `assert` 就不再接受输入。
- `capture readback NAME` 是 baseline `readback` 的对偶，供多步 `assert transform --file …` 读各自快照。
- `baseline capture` 兼容写成 readback 口径。
- **收尾屏态终态（`screen-teardown`）**：每个场景必须且只能写一次，位置限定在 `restore` 之后；
  `blank`（默认，会话总线 `org.gnome.ScreenSaver.SetActive true`，失败 rc=4 不假装熄灭）会呼
  `adapters/screen.sh blank` → 读回 `restore/screen-teardown.txt` → `assert display_off`；
  `suspend` 为可选分支（要求 `suspend_ok_after > suspend_ok_before`）；`na <原因>` 仅用于无 Linux 面板
  的场景（host/QEMU/nested/Android），summary 写 `screen_teardown=N/A` + `screen_teardown_reason=<原因>`。
  `blank`/`suspend` 属写设备动作，同样受 `--allow-input` 门；assert 失败时仍会执行（不能把屏留在亮态）。
  背景：2026-12-26 夜 fixture-run 收尾后亮屏过夜（idle-delay=0 永不自动熄屏）⇒ 掉电 boot-loop。

## 退出码 / 状态 / 标签

| 码 | 含义 | summary `status` |
|---|---|---|
| 0 | 断言全过 + 五件套齐 + 恢复读回一致 + 阴性对照 PASS | `PASS` |
| 1 | 断言红 / 动作失败 / 五件套缺件 / 恢复不一致 | `FAIL` |
| 2 | 用法或 DSL 错误（未知动词、阶段乱序、0 断言、缺 layer、缺 negative-control、缺 screen-teardown） | 不写 summary（标签不足拒写） |
| 3 | 场景含输入/写设备动作但未给 `--allow-input`/`--yes`（零设备访问） | `BLOCKED` |
| 4 | BLOCKED：setup 失败、设备不可达、缺依赖、锁等待超时 | `BLOCKED` |
| 5 | SKIP：全部断言显式 SKIP（如 `no_log` 日志源缺失） | `SKIP` |

`summary.txt` 必带标签（缺 layer 时 runner 拒写）：`layer=`、`layers_observed=`、
`physical_residual=unverified|hil-not-executed|human-only`、`hil=not-executed`（本轮无 HIL 执行）
与 `screen_teardown=PASS|FAIL|BLOCKED|N/A|NOT_RUN`（N/A 时另带 `screen_teardown_reason=`）。
L0–L2 只证明下游软件链路，**不得**写成物理通路已验证。

## 断言原语（`asserts/assert_lib.py`）

统一契约：`0=PASS / 1=FAIL / 4=BLOCKED（依赖/证据缺失）/ 5=SKIP`，stdout 为 `KEY=VALUE`。
原语：`screen_bbox`（区域像素 diff，PIL 口径同 ux-capture changed/ratio/bbox）、`screen_px`、
`a11y`（AT-SPI JSON/文本 grep/path）、`prop`（`wlr-randr.transform` 等别名 + Android prop）、
`no_log`（时间窗正则；源缺失只 SKIP）、`audio_metrics`（调 `kernel/audio/scripts/audio-metrics.py`）、
`transform`（`--eq/--contains/--count`）、
`display_off`（屏态终态读回：`drm_dpms=Off` 或 `bl_power=4`；dpms/bl 双双缺失时才退 `fb_blank=4`，
  因 `fb_blank` 恒 4 不能单独判屏灭；`--mode suspend` 要求 `suspend_ok_after > suspend_ok_before`）、
`exit_restore`、`process`（`ps_<comm>=`，comm 截断 15 字符）、
`qmp_serial`、`uia`（uiautomator XML）、`screen_has_text`（无 OCR 源时 SKIP）。

## 五件套门（缺任一件不得 PASS）

1. `inputs/`：输入投递证据（适配器写 `inputs/<adapter>-N.json`，含命令/rc/投递路径）。
2. `effects/`：观察面证据（帧/日志窗/a11y/读回/断言读数）。
3. `negative/`：阴性对照证据（必须含 negative-control 动作投递文件，`assert-*.txt` 不算）。
4. `restore/`：基线快照 `baseline-*.txt` + 恢复读回 `restore-*.txt`。
5. `evidence_dir`：`scene.txt` + `summary.txt` + `MANIFEST.tsv` + `SHA256SUMS.txt` + 原始证据。

缺件时若其余为 PASS ⇒ 降级 `FAIL`（`stop_reason=FIVE_PIECES_MISSING(...)`）。`negative_control`
状态单列为 `PASS|FAIL|MISSING`。

## 失败停手阈值（stop rules）

- **FAIL 即停**（默认 `FIXTURE_MAX_FAIL=1`；`--max-fail N` 可放宽）：第 1 个断言 FAIL 后停止后续
  动作/断言，**仍执行 restore + `assert exit_restore`** 并落盘。恢复失败永远立即停。
- **动作失败即停**：`action`/`capture` 失败 ⇒ FAIL；`rc=4/3`（前置缺失）⇒ BLOCKED。
- **setup 失败即 BLOCKED（零输入）**：不注入、不写设备文件、不跑 restore。
- **超时**：单动作 `FIXTURE_ACT_TIMEOUT=15s`、单断言 `FIXTURE_ASSERT_TIMEOUT=30s`、
  整场景 `FIXTURE_SCENE_TIMEOUT=300s`；超时等同 FAIL。
- **恢复必做**：非 L4 场景缺 `assert exit_restore` 或读回不一致 ⇒ `FAIL(RESTORE_FAIL)` rc=1。
  **屏态终态必做**：非 N/A 场景 `screen-teardown` 未达 PASS（或 adapter rc=4/未执行）⇒ 不得 PASS。
  **亮屏即事故**：`screen-teardown` 不受 FAIL 停手阈值影响，断言失败/超时后仍会执行。
- **锁等待**：`LOCK_WAIT` 默认 300s；等锁失败 rc=4 BLOCKED（写 BLOCKED summary），不重试不绕锁。
- **dry-run**：不取锁、不建证据目录、不注入、不连设备；只打印命令，rc=0（不加 `--allow-input` 也可）。

## 锁与隔离

入口 `device/scripts/fixture-run.sh` 用 `device/scripts/lib-device-lock.sh` 的 `device_lock_path()`
作为唯一锁路径口径，取锁后 `export DEVICE_LOCK_HELD=1`（fd 9 持锁到进程退出），被调
`device-ctl` / `atspi-probe.sh` 见该 env 继承同一把锁而不自锁。`--selftest` 里已验证：
子进程见 `DEVICE_LOCK_HELD=1`、运行中锁被外层持有、嵌套 `device_lock_acquire` 立即返回 0。

## 真机首轮接入（2026-12-26；L1）

报告：`device/reports/fixture-platform-device-20261226.md`

- **touch-smoke = PASS（6/6 断言）**：`device/reports/artifacts/touch-smoke-20261226T131543Z/`
  （app 网格点按 `设置` 图标 → AT-SPI `设置` 命中 → 空白点阴性对照 diff=0.00011 → 杀 `gnome-control-c` 回网格，15 字段读回一致）。
- **rotate-4dir = BLOCKED（显式原因）**：`device/reports/artifacts/rotate-4dir-20261226T131841Z/`
  —— SensorProxy 替身 up/emit 成功（`emit=OK ... claimers=0`），但当前会话 phosh 未 `ClaimAccelerometer`，
  无下游消费者；替身 teardown 恢复 `iio-sensor-proxy active / HasAccelerometer=b true`，读回一致。
- **inhibit-boundary = BLOCKED（显式原因）**：`device/reports/artifacts/inhibit-boundary-20261226T131928Z/`
  —— `key-input act power` 属 P1-1（独立 KEY_POWER uinput 工具未接线），关窗+读回恢复通过。

## 状态（P0 host-only；真机首轮见上）

- 已实现可离线验收：runner/入口/断言库/适配器薄封装/设备侧只读脚本/3 条样例场景/自测。
- **收尾屏态终态（2026-12-27，host-only 验收 + 单点设备可逆验证）**：
  `readback-restore.sh` 增屏态字段（selftest PASS）；`screen-teardown.sh`（probe/blank/suspend/status，
  selftest PASS；`blank` 在在线设备实测 dpms=Off/bl_power=4，可 SetActive false 唤醒）；
  `adapters/screen.sh` + DSL `screen-teardown` + `assert display_off` + summary `screen_teardown=`；
  touch-smoke/rotate-4dir/inhibit-boundary 三场景已加 `screen-teardown blank`。
  **未上机**：suspend 分支未在设备实跑（只做 host selftest 断言逻辑）；三场景完整重跑未做。
  `screen-teardown` 后仍为 L1 语义（不构成 HIL 已验证）。
- 真实执行能力：`observe`（frame/log-window/a11y/readback）、`touch`（tap/swipe/arc）、
  `key-input`（key）走既有工具；`sensor`（P0-4）、`audio`（P1-3）、`qemu` QMP（P1-5）、
  `key-input` 的 power/combo（P1-1）、`android` 场景窗口（P1-4）为骨架，真实执行时诚实返回
  rc=4 BLOCKED，不伪造证据。
- `device-ctl` 的 a11y 默认路径陈旧：`observe.sh` 已强制
  `ATSPI_PROBE=$ROOT/phosh/ux/scripts/atspi-probe.sh`、`A11Y_CLICK=$ROOT/phosh/ux/scripts/a11y-click.py`
  并导出（不改既有 `device-ctl`）。
