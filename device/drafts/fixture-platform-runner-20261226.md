# 夹具平台共享草案：统一 runner / 适配器 / 设备隔离与恢复 / HIL 套件

> 性质：**host-only 设计草案（只读调研产出）**。本轮未碰设备（无 ssh/adb/fastboot/device-ctl）、
> 未改任何既有脚本/报告、未 git commit/push。落点是**新建**草案文件本身；
> 文中所有「已具备 / 需补件 / 需设备 / HIL 未执行」按现状标注，不把 L0–L2 写成硬件通路已验证。
>
> 上游依据：`device/reports/fixture-test-platform-plan-20261226.md`（下称「方案稿」）。
> 关联纪律：`AGENTS.md`（设备串行锁、POSIX sh 设备侧脚本、`ps -eo comm | grep -cx` 禁 `pgrep -x`、不硬编码）。

## 0. 结论（数字先行）

- 方案稿的 5 个适配器 + 统一 runner 在现有仓库里**都有可复用的骨料**：
  `device-ctl`（tap/swipe/arc、grab、a11y、assert-color/window、put/get、who、ps、锁与日志）、
  `phosh/ux/scripts/ux-capture.sh`（场景 DSL 风格、帧 MANIFEST、像素 diff）、
  `phosh/ux/scripts/atspi-probe.sh`（AT-SPI→JSON/文本、自带锁与 timeout 包装）、
  `phosh/scripts/tools/uinput-touch.c`（单触点 uinput）、
  `kernel/audio/scripts/audio-metrics.py`（裸 PCM→可判指标）、
  `device/scripts/qemu-full-chain-smoke.sh`（AAVMF→GRUB→EFI-stub→内核串口全链）。
- **缺口集中在 5 处**：① 没有统一入口把「场景→断言→总结→恢复读回」串成可机判 PASS/FAIL；
  ② `device-ctl` 的 a11y 默认路径在 `phosh/` 目录重整后已陈旧（指向不存在的 `phosh/scripts/atspi-probe.sh`
  与 `phosh/scripts/a11y-click.py`，实际在 `phosh/ux/scripts/`）；③ `uinput-touch` 只有 slot 0 单指；
  ④ 没有传感器假源、没有 QMP 交互（`qemu-full-chain-smoke.sh` 只开了 HMP `-monitor` 未用）；
  ⑤ 没有音频环回/VDD 阈值与 HIL 夹具状态机。
- **边界不变**：设备串行 `device-lock`、证据只落新目录 `device/reports/artifacts/<fixture>-<UTC>/`、
  不外发、不改旧报告；L3/HIL 与 L4 人工项保留标签，绝不冒充已验证。

## 1. 定位与边界

### 1.1 定位

fixture runner 是**宿主机（host-only）侧的测试编排器**：吃一份声明式场景，按阶段调适配器投输入、
采观察面、跑断言、做阴性对照、恢复并读回，最后把「结论 + 证据」落盘。它不是新设备控制栈，
而是把现有碎片（`device-ctl`/`ux-capture`/`atspi-probe`/`qemu-full-chain-smoke`/`audio-metrics`）
以**统一契约**串起来的上层薄壳。

### 1.2 硬边界（违反即不予验收）

| 边界 | 判据 | 落点 |
|---|---|---|
| **host-only** | runner 本体不内联 ssh/scp/adb/fastboot；所有设备访问经被调脚本/适配器转发 | runner 只做编排与本地证据 |
| **设备串行** | 一次运行全程持 `device/scripts/lib-device-lock.sh` 的锁（fd 9）；子进程继承 `DEVICE_LOCK_HELD=1` 避免自锁等满 `LOCK_WAIT` | 见 §3.5 |
| **证据落盘** | 每次运行一个新目录 `device/reports/artifacts/<fixture>-<UTC>/`（UTC `YYYYMMDDTHHMMSSZ`），不覆盖、不引用旧读数 | 见 §3.4 |
| **不外发/不改旧报告** | 不写 `reports/*.md` 既有报告、不发信、不 push；证据目录内 `SHA256SUMS.txt` 自证 | 人工门（§7） |
| **不硬编码** | 路径从 `$(dirname "$0")`/仓根派生；可覆盖环境变量 `TAB`、`DEVICE_LOCK`、`LOCK_WAIT`、`FIXTURE_OUT`、`DEV_UID`、`WAYLAND_DISP`、`ANDROID_SERIAL` 等 | 全脚本 |
| **设备侧脚本** | 只写 POSIX sh；整文件 `device-ctl put` 到 `/tmp/<fixture>-*.sh` 再 `sh` 执行；禁 `ssh 'cat >'`（#800） | §3.6 |
| **进程判定** | 设备侧一律 `ps -eo comm | grep -cx <comm>`（禁 `pgrep -x`/`pkill -x`；模式写字符组 + `grep -vw $$`） | §3.6 |
| **不冒充已验证** | summary 强制带 `layer=` 与 `physical_residual=`/`hil=` 标签；L0–L2 不得写「硬件通路已验证」 | §3.4/§8 |
| **写设备先确认** | 任何注入/写设备动作无 `--allow-input`/`--yes` 时 rc=3 且在任何设备访问之前拒 | §3.3 |

## 2. 目录与文件落点建议

遵循 `AGENTS.md` 主题布局（`device/` 只放「怎么和设备打交道」，目录内 `scripts/`/`drafts/`/`reports/`/`pitfalls/`）。
`device/fixtures` 与 `device/scripts/fixture` 目前都不存在。建议**单一主题根 `device/fixtures/`** 承载夹具资产，
`device/scripts/` 只放一个薄入口壳（对齐 AGENTS.md「通用设备脚本 = device/scripts/」）：

```
device/
  scripts/
    fixture-run.sh                   # 薄入口（bash）：取 device-lock → 建证据目录 → 转 device/fixtures/runner
  fixtures/
    README.md                        # 目录口径/五件套/退出码/标签（人读入口）
    runner/
      fixture_runner.py              # python3 标准库：场景解析、阶段机、断言调度、summary/SHA 落盘
      stop-rules.md                  # （可并入 README）停手阈值表
    adapters/
      touch.sh                       # 包装 uinput-touch + device-ctl/触控标定
      key-input.sh                   # uhid/uinput 键盘 + 电源键（KEY_POWER）
      sensor.sh                      # SensorProxy 替身 / IIO 假源
      audio.sh                       # pw-loopback/snd-aloop（L0/L1），HIL 分支（L3）
      android.sh                     # adb + uiautomator dump/input/screencap
      qemu.sh                        # QMP send-key/screendump + 串口判据（包装 qemu-full-chain-smoke）
      observe.sh                     # grim/帧、journal/dmesg/logcat、wlr-randr、gsettings、dumpsys
    asserts/
      assert_lib.py                  # screen_bbox/a11y/prop/no_log/audio_metrics/transform/exit_restore…
    device/                          # 仅 POSIX sh；经 device-ctl put 到 /tmp 再 sh
      screen-geom.sh                 # 取 wlr-randr 几何/输出列表（只读）
      log-window.sh                  # 抓 journal/dmesg 时间窗（只读）
      readback-restore.sh            # 恢复读回（ps comm/sha/wlr-randr/mixer 只读快照）
      sensor-stub.py / sensor-stub.sh（设备侧假源，待补）
      touch-multitouch.c（待补，升级 uinput-touch）
    scenes/
      <fixture>/<case>.scene         # 声明式场景（见 §3.2）
    hw/                              # HIL 夹具清单与状态机契约（不含二进制）
      hil-inventory.md
      hil-state-machine.md
    reports/                         # 设计/阶段报告（草稿面；本轮不写）
    pitfalls/                        # 夹具专有踩坑（追加）
```

要点：

- **证据目录**不放 `device/fixtures/`，统一放 `device/reports/artifacts/<fixture>-<UTC>/`
  （`FIXTURE_OUT` 可覆盖；utc 由 `date -u +%Y%m%dT%H%M%SZ` 派生，禁用本地时区）。
- **设备侧脚本整文件存放**在 `device/fixtures/device/*.sh`（或 `.py`），由适配器 `device-ctl put`
  上传到 `/tmp/fixture-<name>.sh` 后 `sh`；不写设备上的常驻路径。
- **路径派生**：`ROOT=$(cd "$(dirname "$0")/../.." && pwd)`；`FIXTURE_ROOT=${FIXTURE_ROOT:-$ROOT/device/fixtures}`；
  `OUT=${FIXTURE_OUT:-$ROOT/device/reports/artifacts/<fixture>-<UTC>}`。不写个人家目录/固定序列号。
- `device/fixtures/` 属于设备主题子目录，不新增顶层主题；已存在的 `device/reports/` 只读不改。

## 3. Runner 最小骨架

### 3.1 架构

```
device/scripts/fixture-run.sh <scene> [--tag T] [--allow-input] [--yes] [--dry-run] [--layer L0..L4]
  1. 解析参数 → --allow-input 门（场景含输入动作且未给 ⇒ rc=3，零设备访问）
  2. device_lock_acquire（. lib-device-lock.sh；export DEVICE_LOCK_HELD=1）
  3. mkdir -p "$OUT"/{inputs,effects,negative,restore,logs}
  4. 调 python3 device/fixtures/runner/fixture_runner.py <scene> --out "$OUT"
  5. 写 summary.txt / SHA256SUMS.txt；退出码透传
```

runner 本体（Python 标准库）负责：**场景解析 → 阶段机 → 适配器调用（subprocess）→ 断言 → 阴性对照 → 恢复读回 → summary/标签**。
适配器与观察面仍是独立脚本（可单独 `--help`/`--selftest`），runner 不重复实现坐标换算、a11y、锁或取帧。

### 3.2 场景 DSL

延续 `ux-capture.sh` 的行式、`#` 注释、空行忽略、动词+参数风格（无需 YAML/pytest 依赖，避免新增宿主依赖）。
每行一个动词；**阶段顺序固定**，runner 校验阶段单调（乱序/缺阶段报 DSL 错 rc=2）：

```
# 例：stevia 键盘命中（L1）
fixture stevia-oshit
layer L1
setup   device-ctl wait-ssh 30
setup   device-ctl who
baseline frame pre
baseline a11y-dump --grep 设置
action  touch tap 512 420          # 逻辑坐标（经 device-ctl touch_native）
settle  1.2
capture frame after
capture log-window 5
assert  screen_bbox --region 0,0,1013,634 --diff-ratio>=0.02
assert  a11y --grep 设置
negative-control touch tap 5 5     # 空白点，效果应≈0
assert  screen_bbox --diff-ratio<0.005 --tag neg
assert  no_log --win 30 --re CRITICAL|assertion|Timeout --source journal --comm phoc
assert  prop --key wlr-randr.transform --eq 270
restore restore-baseline           # 自动填 pre 的几何/进程/控件/分区读数
assert  exit_restore
```

动词表（最小集）：

| 动词 | 参数摘要 | 作用 |
|---|---|---|
| `fixture` / `layer` | 名称 / `L0|L1|L2|L3|L4` | 用例身份与**最高输入层**；缺省 `layer` 拒跑 |
| `setup` | 任意适配器/`device-ctl` 子命令 | 前置准备；失败 ⇒ BLOCKED（不产生 FAIL） |
| `baseline` | `frame NAME` / `a11y-dump` / `capture <k>` / `readback` | 采测前基线（进 `restore` 对照与证据） |
| `action` | `touch|key|sensor|audio|android|qemu …` | **输入投递**（必产投递证据；无 `--allow-input` 拒） |
| `settle` | `秒`（可小数） | 等待稳定；在 `summary` 记录实际耗时 |
| `capture` | `frame NAME` / `log-window SECS` / `screencap` / `record WAV` | 效果面采样 |
| `assert` | 断言原语（§4.1） | 阳性判据；失败计入 FAIL |
| `negative-control` | 动作 + 紧随其后的 `assert … --tag neg` | 阴性对照段；缺阴性对照 ⇒ 五件套门判红 |
| `restore` | `restore-baseline` / `<适配器> teardown` | 恢复测前件（停假源、移虚拟输入、释 loopback） |
| `assert exit_restore` | 无参数 | 恢复读回比对基线（sha/进程/几何/控件/分区） |

注：`negative-control` 在其作用域内把后续 `assert --tag neg` 的期望取**反向/零效应**，runner 在 summary 单列
`negative_control=PASS|FAIL|MISSING`。DSL 解析器拒绝未知动词、阶段乱序、0 断言场景、0 阴性对照场景（除非显式
`layer L4` 人工声明——人工项同样不判 PASS）。

### 3.3 退出码

| 码 | 含义 | summary 状态 |
|---|---|---|
| 0 | 全部断言通过且五件套齐、恢复读回一致 | `PASS` |
| 1 | 任一断言红 / 动作执行失败 / 恢复读回不一致（`RESTORE_FAIL`） | `FAIL` |
| 2 | 用法或 DSL 错误（未知动词、阶段乱序、0 断言、缺 layer） | `FAIL`（无执行） |
| 3 | 需要确认：含输入/写设备动作但未给 `--allow-input`/`--yes`（**零设备访问**） | `BLOCKED` |
| 4 | BLOCKED：设备不可达、锁等待超时、缺适配器前置/工具/包、设备当前不在预期状态 | `BLOCKED` |
| 5 | SKIP：显式跳过条件成立（如该用例要求外设而环境中不存在，且场景标为可跳过） | `SKIP` |

`exit_restore` 失败/恢复不一致**单独记 `FAIL(RESTORE_FAIL)`** 并以 rc=1 退出，不因前面断言绿而吞掉。

### 3.4 summary.txt 格式与标签

每次运行固定落 `$OUT/summary.txt`（人读 KEY=VALUE + 段），另写 `$OUT/MANIFEST.tsv`（证据文件表：序号/类别/名称/时间/耗时/sha256/字节）与 `$OUT/SHA256SUMS.txt`。

```
fixture=stevia-oshit
utc=2026-12-26T08:30:00Z
tag=stevia-oshit
status=FAIL
layer=L1
layers_observed=L1
physical_residual=unverified
hil=not-executed
exit_code=1
asserts_total=7
asserts_pass=5
asserts_fail=1
asserts_skip=1
negative_control=PASS
five_pieces=inputs:ok effects:ok negative:ok restore:ok evidence_dir:ok
restore=BASELINE_MATCH|RESTORE_FAIL(in-one-day)
stop_reason=FAIL:assert_screen_bbox(neg)
evidence_dir=device/reports/artifacts/stevia-oshit-20261226T083000Z
# 断言明细（每行一条）
assert\t1\tscreen_bbox\tPASS\tratio=0.041\tregion=0,0,1013,634
assert\t2\ta11y\tFAIL\tgrep=设置 matched=0
assert\t3\tno_log\tSKIP\tjournal_window=30s source_absent
assert\t4\texit_restore\tPASS\tgeom=1904x3040/270/3.0 ps_phoc=1
# 残余/人工项
residual=物理触摸控制器/真实压力: HIL 未执行 (L3)
residual=传感器 SSC 硬件通路: 未上机 (L1 假源不覆盖)
```

标签纪律（**强制**，缺 `layer`/`physical_residual`/`hil` 字段时 runner 拒写 summary 并 rc=2）：

- `layer=` 只写**实际用到的最高输入层**（L0 协议/语义、L1 设备软件注入、L2 全链虚拟化、L3 HIL、L4 人工）；
  一条 L1 用例**不得**把 `physical_residual` 写成 `verified`。
- `physical_residual=unverified|hil-not-executed|human-only` 与 `hil=not-executed|executed(设备+时间)` 二选一必写。
- `no_log` 类断言若因日志源缺失而没跑，只能记 `SKIP`（并在 summary 注明 `source_absent`），不得记 `PASS`。

### 3.5 失败停手阈值

- **FAIL 即停**（默认 `FIXTURE_MAX_FAIL=1`）：出现第 1 个断言 FAIL 即中止后续动作，**仍执行 restore + 读回**并落盘；
  可按用例放宽（`--max-fail N`），但恢复失败永远立即停。
- **动作失败即停**：任一 `action` 投递失败（rc≠0/超时）⇒ 该场景中止，状态 `FAIL`（若属前置缺失则 `BLOCKED`）。
- **BLOCKED 零执行**：前置 `setup` 失败或 `device-ctl who` 不在预期系统（如用例要 Linux 而设备在 Android）⇒ 直接 BLOCKED，
  不注入任何输入、不写任何设备文件。
- **超时**：单动作默认 15 s、单断言 30 s、整场景默认 300 s（env `FIXTURE_ACT_TIMEOUT`/`FIXTURE_ASSERT_TIMEOUT`/`FIXTURE_SCENE_TIMEOUT` 可覆盖）；
  超时等同 FAIL 并按停手阈值处理。
- **恢复必做**：即便断言全绿，`exit_restore` 未跑或读回不一致仍判 FAIL（`RESTORE_FAIL`），不许当成成功。
- **锁等待**：`LOCK_WAIT` 默认 300 s；等锁失败 rc=4 BLOCKED，不重试、不绕锁。
- **dry-run**：`--dry-run` 不连设备、不建证据目录以外产物、不注入；输出将执行的命令 + rc=0；只用于核命令。

### 3.6 设备隔离与恢复

- **锁**：入口 `device/scripts/fixture-run.sh` 持 `device-lock.sh`/`lib-device-lock.sh` 的锁（fd 9）；
  `export DEVICE_LOCK_HELD=1` 让被调的 `device-ctl`/`atspi-probe.sh`（它们内部也调 `device_lock_acquire`）
  **继承同一把锁**而不自锁等满 `LOCK_WAIT`（`lib-device-lock.sh` 已显式支持该 env）。锁路径只由 `device_lock_path()` 算。
- **设备侧 POSIX sh 整文件 put**：场景需要的设备侧逻辑写成 `device/fixtures/device/*.sh`（POSIX sh），
  经 `device-ctl put <本地> /tmp/fixture-<name>.sh --mode 755`（scp + 两侧 sha256 + 原子 mv）上传，
  再 `sh /tmp/fixture-<name>.sh <args>`；**禁止 `ssh 'cat > 文件'`**（PITFALLS #800）。
- **进程判定**：设备侧只许 `ps -eo comm | grep -cx <comm>`（不用 `pgrep -x`/`pkill -x`；前者 busybox 语义相反，
  后者 comm 截断 15 字符）；需要模式匹配时字符组 `[t]tyACM` + `grep -vw $$`；杀进程用 `device-ctl kill-by-name <COMM> --yes`。
- **恢复清单**（每条用例在 `restore-baseline` 里自动比对）：
  - 输入夹具：删除/销毁虚拟 uinput/uhid 设备（`UI_DEV_DESTROY`），确认 `libinput`/`ps -eo comm | grep -cx` 无残留；
  - 传感器：停替身、重启/恢复 `iio-sensor-proxy` 服务并读回属性；
  - 音频：删 `pw-loopback`/`snd-aloop` 虚拟节点，读回 mixer numid/mute 与卡控件数；
  - 显示/进程：`wlr-randr` transform/输出列表、phoc/phosh 进程数、`ps` 快照、必要 sha256（tplg/分区）；
  - Android：无残留输入、飞行/网络状态读回、`sys.boot_completed` 等关键 prop 原值；
  - QEMU：杀进程、清 `/tmp/qfc` 工作区（除非 `--keep`）。
- **恢复失败**：`exit_restore` 失败 ⇒ 写 `restore=RESTORE_FAIL` 并 FAIL；把恢复读回原始输出存 `$OUT/restore/`。
- **HIL 夹具**（继电器/舵机/USB HID/切换器）后续（P2）纳入**同一把设备锁**与同一 `restore` 阶段：夹具状态机
  `idle→ready→actuated→restored`，掉电/断链视为 BLOCKED，不与人抢设备。

## 4. 断言原语与必需五件套

### 4.1 断言原语清单（宿主侧 `asserts/assert_lib.py`）

统一契约：`assert_<name> --args…` 返回 `0=通过 / 1=不通过 / 4=BLOCKED（依赖/前置缺失）/ 5=SKIP`，
stdout 输出 `KEY=VALUE` 读数，原始证据写入 `$OUT/effects|negative|restore/`。

| 原语 | 观察面 | 数据来源（复用/待补） | 判据示例 | 适用层 |
|---|---|---|---|---|
| `screen_bbox` | 像素/几何 | `device-ctl grab`（grim 整帧）+ 复用 ux-capture diff（差异 bbox/ratio） | 区域像素变化 `ratio>=T` 且 bbox 落预期区域；`--tag neg` 期望 `ratio<T0` | L0–L3 |
| `screen_has_text`（OCR） | 像素→文本 | 可选外部 OCR（L3 相机/截图 OCR） | 关键字命中；无 OCR 时 SKIP（`source_absent`） | L3/L4 |
| `a11y` | 语义 | `atspi-probe.sh --json`（注意 §6 路径缺口，用 `ATSPI_PROBE=` 显式指到 `phosh/ux/scripts/atspi-probe.sh`） | `--grep NAME` 命中 / `--path` 存在 / `--apply` 后属性变 | L0–L1 |
| `prop` | 属性/读回 | `wlr-randr`、`gsettings`、`dumpsys`、`getprop`、D-Bus 属性、mixer numid（设备侧只读脚本） | `--key wlr-randr.transform --eq 270`；`sys.boot_completed --eq 1` | L0–L2 |
| `no_log` | 日志 | 设备侧 `log-window.sh` 抓 `journalctl`/`dmesg`/`logcat` 时间窗（按用例 `--win` 秒） | 窗口内无 `CRITICAL`/`assertion`/`Timeout`/`UAF`/`hangcheck`（正则参数化；只判本窗口，不扫历史） | L0–L2 |
| `audio_metrics` | 音频 | `kernel/audio/scripts/audio-metrics.py <raw> --rate/--channels/--freq` | `band_frac>=0.90`、`rms_dbfs>=-30`、`clip_frac==0`；阈值按基线校准，含静音阴性对照 | L0–L3 |
| `transform` | 显示变换 | `device-ctl` 的 `wlr-randr` 读数（宿主 parse） | `--eq 90|180|270` 或输出列表 `--contains DSI-1` / 多输出 `--count >=2`（L2） | L0–L2 |
| `exit_restore` | 恢复读回 | 基线 vs 结束 `readback-restore.sh`（sha/ps comm/几何/控件数/分区/prop） | 全字段一致；不一致列出 diff 并 `RESTORE_FAIL` | 全层 |
| `process` | 进程 | 设备侧 `ps -eo comm | grep -cx <comm>`（经 device-ctl ps） | `--exists phoc --count 1`（禁 `pgrep -x`） | L0–L2 |
| `qmp_serial` | 串口/交互 | QMP 转写 + `/tmp/qfc/serial.log` 令牌 | `Linux version`/`efi: EFI v`/`Run /init`/唯一 cmdline 令牌 | L2 |
| `uia` | Android 控件树 | `adb shell uiautomator dump` XML + `screencap` | 文本/资源 id/bounds 命中；`--tag neg` 不命中 | L0 |
| `screen_px` | 单点像素 | `device-ctl assert-color X Y R G B tol`（grab PNG 像素空间） | 颜色容差内命中 | L0–L1 |

约定：`no_log` 的扫描窗口以「最后一个 action 之前 N 秒」时间戳起算，避免把既有历史告警错算到本用例；
断言读到的**原始输出**一律进证据目录，不只在 stdout。

### 4.2 必需五件套（缺件门）

每条用例硬性要求，runner 在写 summary 前做门检查（缺任一件 ⇒ 不得 PASS，按 `--missing-policy` 记 FAIL 或 BLOCKED，默认 FAIL）：

1. **输入投递证据**（`$OUT/inputs/`）：证明动作确实到达下游路径——`libinput debug-events`/`uinput-touch` 设备创建日志、
   `TouchPoints` 标定读数、PipeWire/ALSA 图或播放/录音日志、D-Bus SensorProxy 属性回读、QMP 命令转写、`adb shell input` 回执。
2. **效果面证据**（`$OUT/effects/`）：语义/像素/音频指标/日志/几何/控件树等实际观察读数。
3. **阴性对照**（`$OUT/negative/`）：空白点/不旋转/不插拔/错项/静音下**效应≈0**（或反向）的证据，证否「假阳性」。
   （对照 PITFALLS #893/#895：画面没变 ≠ 输入没送；必须有投递面证据佐证阴性结论。）
4. **恢复读回**（`$OUT/restore/`）：用例结束后的基线比对（sha/进程数/几何/控件/分区/prop），并给出 `BASELINE_MATCH`/`RESTORE_FAIL`。
5. **证据目录**（`$OUT/`）：`summary.txt` + `MANIFEST.tsv` + `SHA256SUMS.txt` + 原始证据文件，路径 UTC 命名、每次全新。

## 5. 共享适配器接口

### 5.0 通用契约

每个适配器是宿主脚本 `device/fixtures/adapters/<name>.sh`，统一三种动词 + 统一 env：
`probe`（前置自检，不改设备状态）、`act`（投递输入，产 `inputs/` 证据）、`read`（观察面，产 `effects/` 读数）、
`teardown`（恢复）。退出码沿用 runner 约定（0/1/2/3/4/5）。env 约定：`TAB`、`FIXTURE_OUT`、`DEV_UID`、`WAYLAND_DISP`、
`ALLOW_INPUT`；**不自己取锁**（继承 runner 的锁），只读设备命令走 `device-ctl` 或 `lib-ssh.sh` 的 `S`。

### 5.1 触摸夹具（uinput-touch 多点）

- **职责**：把场景声明的逻辑坐标（tap/swipe/long-press/多点/按键轨迹）经 `uinput-touch` 注入 `/dev/uinput`，
  走 libinput→phoc→GTK 下游全链；坐标换算唯一实现仍走 `device-ctl touch_native`（PITFALLS #849）。
- **输入/输出**：
  输入 `act tap X Y`、`act long-press X Y [ms]`、`act swipe X1 Y1 X2 Y2 [ms]`、`act multi …`（多点：多 `ABS_MT_SLOT`/`TRACKING_ID` 并发 down/move/up）；
  输出 `inputs/touch-<n>.json`（逻辑坐标→面板坐标、uinput 创建/销毁日志、可选 `libinput debug-events` 片段）、
  设备创建后按 `uinput-touch` 既有节奏等待（建 400 ms + 毁前 120 ms；动作间隔 ≥1 s，`ux-capture` `--min-gap` 已有结论）。
- **前置**：设备在 Linux+phoc 会话；`/dev/uinput` 可写；`uinput-touch` 已部署（`device-ctl --install-uinput` 手动门，不自动装）；
  `device-ctl who` 确认现态。
- **待补件**：① `uinput-touch.c` 多点支持（当前只 slot 0 单指）；② `TouchPoints` D-Bus 自动标定/回归脚本（非人眼）；
  ③ 「键盘几何→按键坐标」自动驱动（AT-SPI extents 或截图布局几何）；④ 注入投递观测（libinput debug-events）接入。

### 5.2 键盘/电源键夹具（uhid/uinput）

- **职责**：注入硬件键语义的按键（UEFI/Android/锁屏/OSK 抑制边界）：`uhid` 假 HID 键盘（贴近硬件键盘语义）或
  仅带 `KEY_POWER` 的 uinput 设备（锁屏/亮灭屏，替代被拒的 `loginctl lock`）；指针走 `wlrctl`（不产 evdev）。
- **输入/输出**：`act key <name|code>`、`act combo ctrl+a`、`act power [hold_ms]`、`probe`；
  输出 `inputs/key-<n>.json`（keycode、设备类型 uhid/uinput、内核事件回读）。
- **前置**：`/dev/uinput`、`/dev/uhid` 可写；会话环境（`setpriv` 前缀同 `device-ctl`）。
- **待补件**：① `uhid` 键盘小工具（C，自编或复用）；② 电源键 uinput 工具（当前 `uinput-touch` 只带 BTN_TOUCH，需独立 KEY_POWER 设备）；
  ③ 键码表/组合键解析；④ 电源键长按关机等破坏性动作需 `--yes` 门 + 恢复读回。

### 5.3 传感器夹具（SensorProxy 替身或 IIO 假源）

- **职责**：在**传感器边界**注入四方向（± 抖动/延时/静默参数），驱动 iio-sensor-proxy/phosh 旋转与 inhibit 边界；
  方案 A（优先）`net.hadess.SensorProxy` 测试替身（D-Bus 对象 `net.hadess.SensorProxy`，`AccelerometerOrientation` 属性 +
  `ClaimAccelerometer`/`ReleaseAccelerometer`/`PropertiesChanged`），需先停真 `iio-sensor-proxy` 并在 teardown 重启恢复；
  方案 B 内核 `iio_dummy`/`iio_simple_dummy`（需目标内核 `CONFIG_IIO_SIMPLE_DUMMY` 与 `iio-poll-accel` 规则）；
  方案 C phosh 回调白盒仅作单测，**不作等效输入门**。
- **输入/输出**：`act orientation normal|left-up|right-up|bottom-up`、`act jitter ±deg`、`act delay ms`、`act silence on|off`；
  输出 `inputs/sensor-<n>.json`（D-Bus 属性回读、Claim/Release 时序、替身日志）。
- **前置**：设备侧 python3+D-Bus 或 `gdbus`；root 权限停/起服务；`systemctl`/bus 名称冲突处理；不干扰真 SSC 硬件状态。
- **待补件**：① SensorProxy 替身实现（设备侧脚本 + 开机/恢复）；② 与 `sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`
  契约对齐（Claim 25 s 超时/采样率/Message 130）；③ IIO 假源可行性确认（内核配置与 udev 规则）；④ 硬件 SSC 通路明确标未上机。

### 5.4 音频夹具（loopback/环回）

- **职责**：先用户态（`pw-loopback`/`snd-aloop`）验路由/mute/录音链路，后 HIL（L3）3.5 mm TRRS 环回 + USB 声卡做真 codec 输出到输入客观测量。
- **输入/输出**：`act tone --freq 1000 --dur 3`（`pw-play`/`aplay`）、`act record --dur 3 --out raw`（`pw-record`/`arecord`）、
  `act loopback setup|teardown`、`act mute on|off`；输出 `inputs/audio-<n>.json`（播放/录音命令、设备节点、mixer 只读前后值）+
  `effects/audio-<n>.raw` 经 `audio-metrics.py` 算出的 `band_frac/rms_dbfs/peak/clip_frac/headroom_db`。
- **前置**：设备 PipeWire/ALSA 正常；有可用 sink/source；`kernel/audio/scripts/audio-metrics.py`（numpy）；
  HIL 分支需硬件：3.5 mm TRRS 环回线/假负载 + USB 声卡/line-in、外部信号源（假麦头）——**未执行前标 `hil=not-executed`**。
- **待补件**：① loopback 配置/清理脚本与节点读回；② 各用例阈值基线（纯音 band_frac/静音底噪/串音/左右分离）；
  ③ HIL 夹具清单与接线后单次标定；④ `snd-aloop` 模块加载与恢复（teardown 卸载）。

### 5.5 Android 夹具（ADB + UIAutomator）

- **职责**：Android 侧（ZUXOS 首启/向导/设置）逐屏驱动与断言：`adb shell input tap/text/keyevent` 投输入、
  `uiautomator dump` 取控件树定位与断言、`screencap` 留证、`logcat`/`dumpsys`/`getprop` 断言。
- **输入/输出**：`probe`（`adb get-state`、`sys.boot_completed`、确认归属串号）；`act tap x y|text|keyevent|swipe`；
  `read dump|screencap|getprop|logcat`；输出 `inputs/android-<n>.json`（adb 回执/序列号/时间戳）、
  `effects/ui-<n>.xml`、`effects/screen-<n>.png`、`effects/logcat-<n>.txt`。
- **前置**：设备在 Android 且 USB 授权（`device-ctl who` 判现态；**adb 非空 ≠ 本机在 Android，需确认归属，禁碰其他手机**）+
  显式 `ANDROID_SERIAL`/归属校验；首启早期 adb 在线窗口需先实测；本夹具不碰 fastboot/槽位写操作。
- **待补件**：① 归属守卫（序列号白名单 env，非本机平板直接 BLOCKED）；② 首启/向导场景脚本与各阶段 adb 可用窗口实测；
  ③ 早期 adb 不可用时的 OTG/USB HID 兜底（与 §5.2 共享）；④ 真机 logo 等待/黑屏判断留外接相机 OCR（L3，未执行）。

### 5.6 QEMU 夹具（QMP send-key / screendump）

- **职责**：全链虚拟化（L2）预演：AAVMF→GRUB 菜单交互→EFI-stub→内核→initramfs 串口判据与屏幕留证；
  作为真机 UEFI 前的必过门；复用 `qemu-full-chain-smoke.sh` 的 GRUB standalone/真 FAT32 ESP/QEMU 启动配方。
- **输入/输出**：`act send-key up|down|ret`（QMP `send-key`）、`act input-send-event …`（必要时）、
  `read screendump out.ppm|png`（QMP `screendump`）、`read serial`；输出 `inputs/qmp-<n>.jsonl`（QMP 请求/响应转写）、
  `effects/screen-<n>.png`、`effects/serial.log`、`logs/qemu-*.txt`。
- **前置**：host 有 `qemu-system-aarch64`、`/usr/share/qemu-efi-aarch64/QEMU_EFI.fd`、`mkfs.vfat`、`pyfatfs`；
  `Image`/`initrd` 产物存在；QEMU 场景**纯 host**、不占设备锁（可与设备用例并行，但默认同 lock 串行以免主机资源争用）。
- **待补件**：① 现脚本只开了 HMP `-monitor unix:$W/mon.sock` 且未交互、无 QMP socket ⇒ 需加 `-qmp unix:…,server=on,wait=off`
  与宿主 python3 标准库 QMP 客户端（socket+JSON，无第三方依赖）；② 菜单场景（`send-key` 高亮移动、选中 Linux 项、串口令牌断言）；
  ③ 输出目录改落 `FIXTURE_OUT` 而非固定 `/tmp/qfc`（保留 `--keep` 调试口）；④ 真机 Mu UEFI 不可仿真，明确留 HIL/人工。

### 5.7 观察面适配器（`observe.sh`，配套）

- **职责**：统一 `frame`（`device-ctl grab`→grim 整帧，复用 ux-capture 的帧命名/MANIFEST/diff 逻辑）、`log-window`（设备侧只读 `log-window.sh`）、
  `screencap`（Android）、`record`（音频）。不重复实现 `grab_frame`/像素 diff 算法，优先复用 `device-ctl`/`ux-capture.sh` 的既有实现。

## 6. 与现有 `device-ctl` / `ux-capture` / `atspi-probe` 的复用关系与缺口

| 现有件 | 直接复用（不造轮子） | 缺口 / 需要收敛 |
|---|---|---|
| `device/scripts/device-ctl` | `tap/swipe/arc`（坐标换算唯一实现 `touch_native`）、`grab`、`assert-color`、`windows/assert-window`、`a11y-*` 透传、`assert-a11y`、`put/get`（#800 写盘唯一口）、`who`（现态判据）、`ps`（`ps -eo comm | grep -cx`）、`kill-by-name`、`--dry-run`、锁与 `cmd.log`、`--selftest` 离线接缝（`DEVICE_CTL_GEOM`/`DEVICE_CTL_PX_PNG`） | ① **陈旧默认路径**：`ATSPI_PROBE` 默认 `$ROOT/phosh/scripts/atspi-probe.sh`、`A11Y_CLICK` 默认 `$ROOT/phosh/scripts/a11y-click.py`，实际文件已迁到 `phosh/ux/scripts/`（`ls` 证实 `phosh/scripts/` 下不存在）⇒ 夹具需用 env 显式指向新路径，或后续单独立项修 device-ctl（本轮不改既有文件）；② 输出是文本非结构化 JSON，断言需再解析；③ 无多点触控、无 `long-press` 子命令（uinput-touch 已有但 device-ctl 未暴露）；④ 无场景/断言/五件套概念；⑤ 一次一子命令，多次往返（fixture 可合并设备侧只读脚本减少往返） |
| `phosh/ux/scripts/ux-capture.sh` | 行式场景 DSL 风格、`frame` 命名/MANIFEST/`SUMMARY.md`、像素 `diff`（bbox/ratio，含 `--threshold`/`--tol` 与 `--selftest`）、`--allow-input` 门、`--min-gap`（≥1 s）、全静止告警（PITFALLS #893 提示） | ① 产物落 `device/out/ux-capture-*`，与夹具证据规范 `device/reports/artifacts/<fixture>-<UTC>/` 不同；② 只覆盖 mouse/touch/frame，无断言/阴性对照/恢复读回；③ 自己取锁（与 runner 锁组合时靠 `DEVICE_LOCK_HELD` 继承，需确认 `ux-capture` 路径同样走 `device_lock_acquire`）；④ `grim` 单帧 ~0.5 s，瞬态抖动需高帧率采集器（P1 待补）；⑤ 没有结构化 `summary.txt`/退出码状态面（无 SKIP/BLOCKED 区分） |
| `phosh/ux/scripts/atspi-probe.sh` | 设备侧 python3+D-Bus 探针包装（scp `.py` 到 `/tmp` 再 `timeout` 跑、自带锁）、`--json` 输出、`--apply` 白名单（仅 phosh 点击类）、`ATSPI_PROBE`/`OUT_ROOT` env 可覆盖、退出码 0/2/3/4/5/6 语义清晰 | ① `device-ctl` 的默认路径过期（见上），夹具应显式 `ATSPI_PROBE=$ROOT/phosh/ux/scripts/atspi-probe.sh`；② 产物落 `device/out/atspi-probe/`，需把 `OUT_ROOT` 指到 `FIXTURE_OUT/inputs|effects`；③ `--apply` 只放行 phosh 应用点击动作，键盘/第三方 app 场景需走 `a11y-click.py`（extents→tap）而非 `--apply`；④ GTK4 行无 action（PITFALLS #799）需用例设计规避 |
| `phosh/scripts/tools/uinput-touch.c` | 虚拟多点触控屏（`INPUT_PROP_DIRECT`、`ABS_MT_SLOT/TRACKING_ID` 已 set bit 但仍只用 slot 0）、`tap/long-press/swipe/hold-swipe/hold-arc` 轨迹、`VS_W/VS_H` 覆盖、400/120 ms 建毁节奏 | 缺真多点并发 slot、缺「按键几何→坐标」自动生成、缺 `KEY_POWER` 设备（需独立小工具） |
| `kernel/audio/scripts/audio-metrics.py` | 裸 PCM→`rms_dbfs/band_frac/clip_frac/headroom_db`、`--selftest` 合成夹具、退出码 0/2/3、把「听感」转可判指标 | 本身**不做判读**（注释明示交调用方）⇒ 阈值由夹具场景给、按基线校准；缺 loopback 配置/采集链路脚本 |
| `device/scripts/qemu-full-chain-smoke.sh` | GRUB standalone 构建、真 FAT32 ESP（`mkfs.vfat`+pyfatfs，踩过 vvfat 坑）、`-M virt,acpi=off`/ramfb/串口启动配方、4 判据串口令牌、`--keep` | 只开 HMP `-monitor` 未交互（无 QMP `send-key`/`screendump`）；工作区固定 `/tmp/qfc` 不在证据目录；无 menu 场景/阴性对照/退出码分层 |
| `device/scripts/lib-device-lock.sh` / `device-lock.sh` | 唯一锁路径口径（#834）、`DEVICE_LOCK_HELD` 继承语义、`--status`、`-w` 等待 | 无 |

## 7. 落地任务拆分（P0 / P1 / P2）

标注：**H** = 仅 host 可做可验收（离线/干跑）；**D** = 需设备窗口（必须 `device-lock`）；**M** = 需人工门（确认/物理件/外设）。

### P0（1–2 天，先把骨架与最便宜的等效输入跑通）

| # | 任务 | 类型 | 验收命令（示例） | 产物路径 |
|---|---|---|---|---|
| P0-1 | 建 `device/scripts/fixture-run.sh` 薄入口 + `device/fixtures/runner/fixture_runner.py`（DSL 解析/阶段机/退出码/summary 标签/五件套门/停手阈值/锁继承/`--dry-run`/`--allow-input`）+ `README.md`；含**纯 host 自测**（桩适配器 + 合成证据） | H | `bash device/scripts/fixture-run.sh --selftest`（离线自测：0 断言/阶段乱序=rc2、无 `--allow-input`=rc3、缺 layer=rc2、桩场景=rc0/1） | `device/scripts/fixture-run.sh`、`device/fixtures/`、`device/reports/artifacts/fixture-selftest-<UTC>/` |
| P0-2 | 收敛 a11y 路径缺口：`adapters/observe.sh` 强制 `ATSPI_PROBE=$ROOT/phosh/ux/scripts/atspi-probe.sh`、`A11Y_CLICK=$ROOT/phosh/ux/scripts/a11y-click.py`；写一条 `a11y` 断言包装（JSON 解析） | H（解析/干跑）；D（真跑窗） | `ATSPI_PROBE=$PWD/phosh/ux/scripts/atspi-probe.sh ... device-ctl --dry-run a11y-dump --grep 设置`（H）；`bash device/fixtures/adapters/observe.sh probe`（D） | `device/fixtures/adapters/observe.sh`、`device/fixtures/asserts/assert_lib.py` |
| P0-3 | 触摸适配器（单指复用 `device-ctl tap/swipe/arc` + 新暴露 `long-press`）+ 触摸多点 `uinput-touch.c` 升级（多 `ABS_MT_SLOT`/并发 down/move/up，保持 `INPUT_PROP_DIRECT`）+ `TouchPoints` 自动标定脚本草案 | D（标定/注入）；H（编译/`--help`/DSL 干跑） | `bash device/scripts/fixture-run.sh device/fixtures/scenes/touch-smoke.scene --dry-run`（H）；上机：`--allow-input` 跑 tap/long-press/multi 场景，查 `inputs/touch-*.json` + `effects/*.png` + `exit_restore` | `device/fixtures/adapters/touch.sh`、`phosh/scripts/tools/uinput-touch.c`（P0 阶段改，另立任务）、`device/reports/artifacts/touch-smoke-<UTC>/` |
| P0-4 | 传感器假源适配器（优先 D-Bus `SensorProxy` 替身 + teardown 恢复真 `iio-sensor-proxy`；含停/起服务、`AccelerometerOrientation` 四方向/抖动/延时/静默） | D（需 root 服务操作；D-Bus 替身可先 host 自测 stub） | `bash device/fixtures/adapters/sensor.sh probe`（D）；跑 `device/fixtures/scenes/rotate-4dir.scene --allow-input`，验 `effects` journal `orientation changed`/`wlr-randr` transform + `no_log` + `exit_restore` | `device/fixtures/adapters/sensor.sh`、`device/fixtures/device/sensor-stub.*`、`device/reports/artifacts/rotate-4dir-<UTC>/` |
| P0-5 | 场景样例 3 条（触摸命中/旋转四向/inhibit 边界，锁屏用 uinput `KEY_POWER` 备件需 P1 键夹具或先手插一次） | H（DSL 校验）；D（执行） | `python3 device/fixtures/runner/fixture_runner.py --validate-only device/fixtures/scenes/*.scene` | `device/fixtures/scenes/` |

### P1（3–7 天，补采集/音频/Android/QEMU）

| # | 任务 | 类型 | 验收命令（示例） | 产物路径 |
|---|---|---|---|---|
| P1-1 | 键盘/电源键适配器（`uhid` 键盘 + 仅 `KEY_POWER` 的 uinput 工具）；用于锁屏/OSK 抑制/UEFI/Android 兜底 | H（编译/自测）/D（注入） | `bash device/fixtures/adapters/key-input.sh probe`（D）；电源键场景 re-开屏 + `exit_restore` | `device/fixtures/adapters/key-input.sh`、tools（新） |
| P1-2 | 高帧率屏幕采集器（`ext-image-copy-capture` 优先，带时间戳）替代 grim 单帧；帧时间戳/`max_frame_gap`/质心位移指标；封装进 `observe.sh record` | H（分析器自测）；D（采集） | `python3 device/fixtures/asserts/assert_lib.py --selftest`；设备采集场景产物 `effects/frames.tsv` + `metrics.txt` | `device/fixtures/adapters/observe.sh`、`assert_lib.py` |
| P1-3 | 音频适配器（`pw-loopback`/`snd-aloop` 用户态先验，接 `audio-metrics.py` + 阈值配置）+ 阴性静音对照；HIL 分支（3.5 mm 环回/USB 声卡）清单与未执行标签 | H（loopback 配置 dry/离线分析）；D（设备 audio）；**M**（买/借 HIL 件 + 单次接线标定） | `bash device/fixtures/adapters/audio.sh probe`；`kernel/audio/scripts/audio-metrics.py --selftest`；设备跑 `audio-tone.scene` 出 `rms_dbfs/band_frac/clip_frac` + 静音 neg | `device/fixtures/adapters/audio.sh`、`device/fixtures/hw/hil-inventory.md`、`device/reports/artifacts/audio-*` |
| P1-4 | Android 适配器 + 首启/向导 UIAutomator 场景（先实测首启各阶段 adb 可用窗口；归属守卫 `ANDROID_SERIAL`）；早期 adb 不可用留 OTG HID 兜底 | H（适配器 dry/selftest）；D（Android 态窗；`device-ctl who` 先确认归属）；**M**（切 Android 槽需人工确认/既有槽位流程） | `bash device/fixtures/adapters/android.sh probe`（D，只读）；`device/fixtures/scenes/android-*` 跑后出 `effects/ui-*.xml`/`screen-*.png` | `device/fixtures/adapters/android.sh`、`device/fixtures/scenes/android-*/` |
| P1-5 | QEMU 夹具：给 `qemu-full-chain-smoke.sh` 加 QMP socket（`-qmp`）+ 宿主 python3 QMP 客户端（`send-key`/`screendump`）+ GRUB 菜单场景 + 串口令牌断言 + 输出入证据目录 | H（纯 host，QEMU 已装） | `bash device/scripts/fixture-run.sh device/fixtures/scenes/qemu-grub-menu.scene`（≈40 s，纯 host）；产物 `effects/screen-*.png`/`effects/serial.log`/`inputs/qmp-*.jsonl` | `device/fixtures/adapters/qemu.sh`、`device/fixtures/scenes/qemu-*/`、`device/reports/artifacts/qemu-*-<UTC>/` |

### P2（HIL/按需）

| # | 任务 | 类型 | 验收命令（示例） | 产物路径 |
|---|---|---|---|---|
| P2-1 | 多输出/热插拔夹具：wlroots headless 多输出（`WLR_BACKENDS=headless` + 或测试夹具 add/remove output）验证 !838 逻辑/事务隔离；真 USB-C/DP 热插拔留 HIL | H（headless，若 host 可起合成器）或 **D**（设备 headless 窗）；**M**（外接屏/切换器） | `wlr-randr` 多输出场景 + `no_log` + `exit_restore` | `device/fixtures/adapters/observe.sh`（多输出分支）、`device/reports/artifacts/multiout-*` |
| P2-2 | 真机 UEFI 菜单 HIL：Pico HID/继电器按音量/电源 + USB 摄像头 OCR；Android 录屏/相机夹具；3.5 mm 继电器插拔夹具 | **M**（硬件、接线、人工门）+ **D** | `hil=executed(<date>)` 前的用例一律 `hil=not-executed`/BLOCKED；执行后落 `reports/artifacts/hil-*` | `device/fixtures/hw/`、`device/reports/artifacts/hil-*` |
| P2-3 | 人工残余（L4）台账：手感/观感/听感主观抽检，只在报告中单列抽检记录，不作为机判门 | **M** | 人工抽检表 | `device/reports/`（后续报告，本轮不改） |

## 8. 残余标签与证据纪律（不可妥协）

- **L0/L1/L2 与物理通路分开写**：软件注入（uinput/uhid/假 IIO/loopback/QMP）只证明「下游软件链路」；
  真触摸控制器、SSC 加速度计硬件通路、真 codec HPH/TX3 模拟电路、Mu UEFI/ABL 显示与真按键、USB-C DP 真热插拔、
  压力/手感/观感/主观听感一律保留 `physical_residual=unverified`（或 `human-only`），HIL 未跑一律 `hil=not-executed`。
- **不引用旧报告/旧产物读数**：每次运行重新采集并写新 UTC 目录；旧 `reports/`、`archive/` 只读不改。
- **不写假绿**：`no_log` 在日志源缺失时只能 SKIP；五件套缺件不得 PASS；`exit_restore` 不一致一律 FAIL(`RESTORE_FAIL`)；
  全帧静止必须打告警并检查投递面（PITFALLS #893/#895）。
- **不外发、不 commit/push**：本轮及夹具日常运行只落本地证据目录；发信/上报/提交由人工门另行决定。
- **既有文件不动**：本轮只**新建**本草案；任何对 `device-ctl`/`ux-capture.sh`/`qemu-full-chain-smoke.sh`/`uinput-touch.c`
  的改动都按 §7 单独立项、走各自主题与人工确认，不在本草案内顺手改。

## 9. 未解 / 需设备项（草案自曝）

1. **device-ctl a11y 默认路径陈旧**（`phosh/scripts/{atspi-probe.sh,a11y-click.py}` 不存在，实际在 `phosh/ux/scripts/`）——
   夹具靠 env 覆盖可先用；是否修 `device-ctl` 默认值需另立任务（本轮不改既有文件）。
2. **`uinput-touch.c` 多点**未实现（只有 slot 0），stevia 多点/键盘矩阵场景需先补 C 工具并 `--install-uinput`（人工门/设备窗）。
3. **SensorProxy 替身**需设备 root 停/起 `iio-sensor-proxy`（bus 名冲突）与 Claim 生命周期契约复核；IIO dummy 需确认内核配置；**SSC 硬件通路不覆盖**。
4. **首启 Android adb 可用窗口**需设备实测；真机 Mu UEFI 不可仿真（QEMU 只验配置/逻辑）。
5. **高帧率采集器**选型（`ext-image-copy-capture` vs `wl-screenrec`/`wf-recorder`）需设备上可用性确认；
   grim 单帧 ~0.5 s 抓不到瞬态。
6. **音频阈值/HIL 件**（3.5 mm 环回线、USB 声卡、假麦头）需采购/借用与单次接线标定；loopback 只验用户态路由，不验 codec。
7. **多输出 headless** 在设备 wlroots 0.20 的可控方式（`WLR_HEADLESS_OUTPUTS`/动态 add/remove）需验证；真 DP 热插拔需 HIL。
8. **锁组合**：runner 持锁后靠 `DEVICE_LOCK_HELD=1` 让 `device-ctl`/`atspi-probe.sh` 继承；需在 P0-1 自测里验证
   「嵌套调用不自锁」与「子进程未逃锁」两条（可用 `device-lock.sh --status` 观察）。
9. **人工门清单**：`--allow-input`/`--yes` 注入确认、`--install-uinput` 部署、切 Android 槽/重启类动作、写设备文件/备份、
   HIL 接线与发信——均需人工确认后才执行。
