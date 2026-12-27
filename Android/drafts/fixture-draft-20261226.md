# Android ZUXOS 首启 / 开机向导 夹具草案（2026-12-26）

> 性质：**host-only 主题夹具草案**。本轮未碰设备（无 ssh/adb/fastboot/device-ctl）、未新建/未修改任何脚本、
> 未改既有报告、未 git commit/push。
> 状态口径（全文标签只允许这五个）：**已具备**（既有入口可直接复用）/ **需补件**（要写脚本）/ **需设备窗口**（脚本 host-only 可先写，执行要开机+拿锁）/
> **需 HIL**（要额外硬件）/ **未解**。
> 未执行标签：本草案**描述的所有夹具动作均为 `[未上机/未执行]`**，不存在已验证读数；任何通过判据在首次实机上跑通前不得写「已通过」。
> 对应人工批次：`device/reports/human-device-batches-20261226.md` **§5**（task `t-20261226-1fedf7`，slug `android-zuxos-firstboot`，p2）。
> 平台方案上位件：`device/reports/fixture-test-platform-plan-20261226.md` §2 第 5 行、§3.1（Android/QEMU 适配器）、§4 P1 第 6 条。

---

## 0. 结论（数字先行）

- 批次 5 的「界面流程」面可下沉为 **L0（ADB/UIAutomator 协议层注入）** 夹具：逐屏 `uiautomator dump` + `input tap/text/keyevent`
  驱动、`screencap` 留证、`logcat`/`dumpsys`/`getprop`/`settings` 断言，阴性与恢复齐全。**不需要 root、不需要写盘、不需要新增设备端二进制**（已具备的只有 `adb`/`device-ctl`/`slot-switch.sh`；夹具本体需补件）。
- 夹具**不碰槽位写**：`fastboot --set-active` 仍由既有 `device/scripts/slot-switch.sh`（单发+读回）负责，夹具只做
  三段只读/只读+注入的相位（`pre` 基线 / `run` 向导 / `post` 读回）。⇒ 夹具本身不含任何写分区/GPT 能力（关键决策 D1）。
- 首启早期 adb 不可用窗口（logo ~72 s 正常、E-H 实测 +42 s 才出 `adb device`、进 recovery 时 +69~74 s 出 `adb ... recovery`）
  **不由夹具盲操**：等待交给 `slot-switch.sh a --reboot` 的 `wait_adb`（预算 300 s，`device/scripts/slot-switch.sh:77`）；
  OTG/USB HID 兜底只做 P2 HIL、且**硬禁在 recovery 画面自动导航**（失败停手阈值要求不 Try again / 不 wipe）。
- 外部相机 + OCR 判 logo~72 s / 黑屏 / 「data may be corrupt」= **可选 P2 HIL**，全程标「未执行」；未备相机时该判据 `SKIP` 且不阻塞 L0 判据。
- 3 个硬缺口（未解，落 §13）：① 首启各屏**锚点文本（中文/英文、原厂 setupwizard 包名与 activity 名）未实机采样**，需 `--collect`
  首轮采集后回填；② 主机侧 `scrcpy` / `tesseract` 是否在机**未确认**；③ `linux17 未写` 的只读核对命令在批次 5 runbook 里只有结论没有命令口径，本草案给「pre/post 快照比对」设计，待首次执行确认。

---

## 1. 关键决策（本草案的契约部分）

| # | 决策 | 依据 / 代价 |
|---|---|---|
| D1 | 夹具**不做切槽写**；`pre`/`run`/`post` 三相位 + 外部 `slot-switch.sh a|b --reboot` 串联 | 批次 5 runbook「切槽 = agent 单发 + 读回」；`--set-active` 历史两次砖（`Android/scripts/README.md` §0.3、redeploy §2.1/§4.5）。夹具不持写权限就不可能误切槽 |
| D2 | 输入/观察层**如实标 L0**，不冒充 L1/L0→硬件 | ADB `input`/`uiautomator` 走 InputManager 语义层，**不经 evdev/触摸控制器**（平台方案 §1 表：L0 不能证明「内核驱动/物理通路」）。⇒ 批次 5 的「触摸/旋转」只能算 L0 语义 + screencap，真手指/真旋转仍留 L4/未上机 |
| D3 | 所有 adb 命令**强制 `-s "$ELDEN_SERIAL"`**（默认 `HA2EXB0E`），断言 shell 层不许出现裸 `adb` | `AGENTS.md` + Android/README 第 1 条：`adb` 非空 ≠ 本机在 Android（本机总线曾唯一设备是别人手机，`slot-switch.sh:30-37` PITFALLS #371） |
| D4 | `devices` 状态为 `recovery` 或 `offline`/`unauthorized` ⇒ **立即 STOP**（rc=7），不发任何 `input` | 批次 5 失败停手阈值：recovery「不自行 Try again/Factory reset」；且 user build recovery `adb shell` 本身不可用（`shell_service.cpp:380` SIGABRT，redeploy §3.5） |
| D5 | Wi-Fi 屏**默认跳过**（不输口令、不改网络配置） | 批次 5 runbook 已写「连接或跳过」；输入校园网口令涉凭证与不可复现网络状态 ⇒ 夹具只保留「跳过」动作，连接留给人工 |
| D6 | 首启早期「盲键导航」一律关闭；HID/OTG 仅在**有相机 OCR 闭环**的 P2 HIL 里允许 | 盲按在 recovery 上可能触发 Factory reset；`AGENTS.md`「不得用降级通道绕过人工门」 |
| D7 | 断言失败 = **停手并落盘**，不自动重试 >1 屏；每屏仅允许 3 次 uiautomator-dump 重试（应对 `could not get idle state`） | 批次 5「开发人员选项仍崩 → 停手，不继续点」；避免反复点把向导点成未知状态 |
| D8 | 设置项只读：夹具不开启/不关闭 `development_settings_enabled`、`adb_enabled`；需要 `am start` 前先记录原值，结束比对 | 恢复读回要求（平台方案 §5 第 4 条） |

---

## 2. 范围与非目标

**覆盖（=任务要求逐项）**：
1. ADB 在线后 `uiautomator dump` + `input tap/text/keyevent` 逐屏驱动；`screencap` 留证；`logcat`/`dumpsys` 断言；可选 `scrcpy` 录屏。
2. 逐屏检查点：语言 → Wi-Fi/跳过 → 协议同意 → 跳过登录 → 桌面 `sys.boot_completed=1` → 关于本机指纹 → 开发人员选项无 `RuntimeException`/crash → 桌面 app 启动与触摸操作。
3. 设备归属门禁（`device-ctl who`、`-s` 显式串号、他机标注）。
4. 阴性对照（错误项/不点击/等待超时）+ 恢复读回（当前槽/系统、分区 sha、设置项原值、无残留脚本）+ 证据目录。
5. OTG/USB HID 兜底首启早期 adb 不可用窗口（限 P2 且带 OCR 闭环）。
6. 外部相机 OCR 辅助 logo~72 s / 黑屏 / recovery 判断（可选 HIL，标未执行）。
7. 任务拆分 P0/P1/P2、脚本落点、验收命令、需设备窗口/需 HIL 标注。

**非目标（本夹具不做）**：
- 不切槽、不写任何分区/GPT/super、不跑 `fastboot -w`/原厂线刷、不写 `misc`/BCB（批次 5 与 AGENTS 硬断言禁区）。
- 不装/不卸 APK，不改 `settings put`，不改 `system`/`vendor` 属性；不启用 KSU root（`[未证实]` 线，见 `android-native-consolidated-20261225.md` §6/§8）。
- 不判「观感好看」（L4 人工残余），不判真触摸控制器物理通路（L1 未做，见 D2）。
- 不覆盖 batch 5 之外的 Android 面（vendor_a 3 个 debug 块回写 = 单列写盘批次，见 `human-device-batches-20261226.md` §末尾「未纳入本 runbook」表）。

---

## 3. 前置门禁（phase 0，全部只读）

按顺序执行，任一不符即停：

1. 设备锁：`device/scripts/device-lock.sh --status` 必须 `free`；三相位各自 `device-lock.sh` 持锁（与 `slot-switch.sh` 互斥）。
2. 现态判据：`device/scripts/device-ctl who`
   - 期望（`run` 相位）：`状态: **SSH 不通**` + adb 侧出现 `HA2EXB0E  device  = 本机平板串号（ELDEN_SERIAL 指定…）`。
   - 其他 `adb devices` 串号（如 `MDX5T20730009849` P40pro、`emulator-*`）**只打印不触碰**；出现未知串号 ⇒ STOP（rc=5）并回报。
   - 若 `who` 显示 `状态: 在线（Linux）` 且 active 槽 `_b` ⇒ `run` 相位拒绝启动（rc=6，提示先走外部切槽）。
   - 若 `who` 显示 fastboot 在线 ⇒ 不发任何 adb，直接 STOP（rc=6）。
3. 串号环境：`ELDEN_SERIAL=${ELDEN_SERIAL:-HA2EXB0E}`；`--serial <SN>` 可覆盖，但**不允许为空**（空 ⇒ rc=2 用法错）。
4. 身份断言（`run` 相位开工前，见 §6.2 断言组 A）：`ro.build.fingerprint` 含 `ZUXOS_1.5.10.259_260611_PRC`、`ro.boot.slot_suffix=_a`。
5. 设备侧写权限面自检：**默认零 push**（只用 `adb shell` 与 `exec-out`）；需要临时文件（`uiautomator dump` 的 XML）只写 `/sdcard/window_dump.xml`，结束删除并读回确认不存在。

**venue 与既有入口**：
- 槽位：`device/scripts/slot-switch.sh status`（快照 active 槽/槽属性）；切槽只由外部单发 `SER=HA2EXB0E device/scripts/slot-switch.sh a --reboot` / `... b --reboot`。
- 早窗口等待：复用 `slot-switch.sh:77 wait_adb`（300 s 预算）+ `lib-wait.sh`；**不要**新写第二个等待实现。
- 备份/恢复基线口径：批次 5 runbook §「设备锁与恢复基线」；`boot_b` sha `d7265948…e46b41`、`misc` 头 4K `ad7facb2…`、`uname -r` vk212/`g0c176e8fd5eb`。

---

## 4. 三相位生命周期与命令序列

| 相位 | 所在系统 | 读写面 | 做什么 | 状态 |
|---|---|---|---|---|
| `pre` | Linux b | 只读 | 基线快照：`who`、`slot-switch.sh status`、`qbootctl -a`、`uname -r`、`boot_b`/`misc`/`linux17` 头部 sha、`slot-attr` 只读 | 需补件 + **需设备窗口** |
| （外部） | fastboot→Android | 写槽（既有入口） | `SER=HA2EXB0E device/scripts/slot-switch.sh a --reboot`（内部单发 `--set-active` + 读回 + `wait_adb` 300 s） | 已具备 |
| `run` | Android a | 只读 + `input` 注入 + `/sdcard/window_dump.xml` | 归属门禁 → 断言组 A → 逐屏向导 → 桌面/设置/开发人员选项 → 屏幕留证 → 证据落盘 → 设备侧残留清理读回 | 需补件 + **需设备窗口** |
| （外部） | fastboot→Linux | 写槽（既有入口） | `SER=HA2EXB0E device/scripts/slot-switch.sh b --reboot`（回 b 自动 `fix-ab-mark-successful --mark-once`） | 已具备 |
| `post` | Linux b | 只读 | 恢复读回：`who`、`slot-switch.sh status`、`qbootctl -a=_b`、`uname -r` vk212、`boot_b`/`misc`/`linux17` sha 与 `pre` 逐项比对（不符 ⇒ FAIL 且上报） | 需补件 + **需设备窗口** |

命令形态（草案稿，脚本落点见 §11）：

```sh
# 0) pre（Linux b，只读）
EV=Android/reports/artifacts/android-zuxos-firstboot-fixture-$(date -u +%Y%m%dT%H%M%SZ)
ELDEN_SERIAL=HA2EXB0E device/scripts/fixture/fixture-run.sh android-firstboot pre  --evidence-dir "$EV" --yes
# 1) 外部切槽（单发+读回；不属夹具）
SER=HA2EXB0E device/scripts/slot-switch.sh a --reboot
# 2) run（Android a；L0 注入 + 断言 + 留证）
ELDEN_SERIAL=HA2EXB0E device/scripts/fixture/fixture-run.sh android-firstboot run  --evidence-dir "$EV" --yes
# 3) 外部回 b 槽
SER=HA2EXB0E device/scripts/slot-switch.sh b --reboot
# 4) post（Linux b，只读比对）
ELDEN_SERIAL=HA2EXB0E device/scripts/fixture/fixture-run.sh android-firstboot post --evidence-dir "$EV" --yes
```

---

## 5. 原语与坐标口径（L0）

| 原语 | 具体命令（一律 `-s "$S"`，外层 `timeout -k`） | 说明 |
|---|---|---|
| 控件树 | `adb -s $S shell 'uiautomator dump /sdcard/window_dump.xml'` + `adb -s $S exec-out cat /sdcard/window_dump.xml` | 不用 `exec-out uiautomator dump /dev/tty`（stdout 会先打 `UI hierchary dumped to:` 污染 XML）；`could not get idle state` 重试 ≤3 次（D7） |
| 解析 | 宿主 `python3` + `xml.etree`：按 `text`/`content-desc`/`resource-id` 取节点，`bounds="[x1,y1][x2,y2]"` 取中心 | 空锚点/无命中 → 该屏 FAIL，不盲点 |
| 点按/滑动 | `adb -s $S shell input tap X Y` / `input swipe X1 Y1 X2 Y2 DUR` | **坐标口径 = 显示像素**（uiautomator bounds 与 `input tap` 同坐标系）⇒ **不要**套 Linux 侧 `device-ctl tap` 的 logical→panel 换算（PITFALLS #849 那套只属 phosh 侧） |
| 文本/按键 | `adb -s $S shell input text '<ascii>'`（中文不可用，见下）/ `input keyevent KEYCODE_*` | 夹具默认**不输文本**（跳过登录/跳过 Wi-Fi，D5）；仅阴性对照可能需要，且只 ASCII |
| 截屏 | `adb -s $S exec-out screencap -p > "$EV/screens/NN-<name>.png"` | 每屏 1 帧 + 每步后 1 帧；`sha256`/字节记入 `MANIFEST.tsv` |
| 语义断言 | `dumpsys window windows`（`mCurrentFocus`/`mFocusedApp`）、`dumpsys activity activities`（`mResumedActivity`）、`getprop`、`settings get`、`pm list packages`、`pidof` | `grep -E` 取行落盘原文（不只看 rc） |
| 日志断言 | `logcat -d -b crash -v threadtime`、`logcat -d -b main -v threadtime`、`logcat -d -b events -v threadtime` | `crash` 缓冲是主判据；`main` 只查 `ANR in`/FATAL，且过白名单（§7.2） |
| 录屏（可选） | 宿主 `scrcpy --serial $S --no-playback --record "$EV/video/firstboot.mp4"` | **主机是否装 `scrcpy` 未确认**；缺件 ⇒ `SKIP` 且不阻塞（a11y/XML 是主判据）；`状态：未解` |
| 输入投递证据 | `logcat -d -b events | grep -E "am_|input_"` + 下一帧 XML/截图变化 | 如实说明：ADB `input` 在 InputManager 层注入，**没有内核 evdev 事件**可读（= L0 证据，不是 L1） |

---

## 6. 逐屏检查点

### 6.1 通用单屏驱动循环（场景文件驱动，锚点可配）

```
step NAME:
  1. dump 控件树（重试 ≤3）→ 存 ui/NN-NAME.xml
  2. 按「锚点正则集」匹配候选节点；命中 ⇒ 取中心 (x,y)，未命中 ⇒ 尝试 keyevent 提示键（DPAD_DOWN/ENTER/TAB，最多 1 次）后重 dump
  3. screencap 前帧 → input tap (x,y) → 静置 settle(默认 1.5 s) → dump + screencap 后帧
  4. 断言：进入下一屏的「下一屏锚点」出现，或 dumpsys mCurrentFocus 变化符合预期
  5. 全部落盘：ui/*.xml、screens/*.png、logs/step-NAME.log
```

### 6.2 检查点表（`[未上机/未执行]`；锚点为**候选**，须首轮 `--collect` 校准）

| # | 屏 / 检查点 | 锚点候选（中文 / 英文回退） | 动作 | 阳性判据（机判） | 失败停手 |
|---|---|---|---|---|---|
| A | **身份断言组**（`run` 开工前） | — | 只读 | `sys.boot_completed=1`；`ro.boot.slot_suffix=_a`；`ro.build.fingerprint`=`Lenovo/TB322FC_PRC/TB322FC:16/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys`；`ro.debuggable=0`；`ro.force.debuggable=0`；`ro.adb.secure=1`；`ro.boot.veritymode=disabled`；`getenforce`=`Enforcing`；`adb` 侧 uid=`shell` | rc=4 STOP（读数与 12-25 基线不符，禁止继续点） |
| S1 | 首启欢迎 / 语言选择 | `欢迎` / `Welcome` / `开始` / `Start` / `简体中文` / `English` / `选择语言` | 选「简体中文」（已有默认则只确认），点「开始/下一步」 | 下一屏锚点出现 | 3 次重试失败 → STOP + 截图 |
| S2 | Wi-Fi 连接 / 跳过（**默认跳过**，D5） | `选择 WLAN` / `Wi‑Fi` / `跳过` / `Skip` / `暂不连接` / `下一步` | 点「跳过」（不输口令、不改网络配置） | 进入协议屏；`dumpsys window` 焦点变化 | 无「跳过」节点且无「下一步」⇒ STOP（回报人工） |
| S3 | 用户协议 / 隐私条款（可能 2 屏） | `同意` / `接受` / `Agree` / `Accept` / `继续` / `Next` | 按顺序点「同意」/「继续」直至下一屏 | 下一屏锚点出现 | STOP |
| S4 | 登录 / 账号（跳过） | `跳过` / `Skip` / `暂不登录` / `以后再说` | 点「跳过」 | 进入完成/进桌面 | 出现强制登录（无跳过）⇒ STOP + 截图（`未解`：是否原厂强制） |
| S5 | 完成设置 → 桌面 | `完成` / `Finish` / `进入桌面` / `开始使用` | 点「完成」；`input keyevent KEYCODE_HOME` | `dumpsys activity activities` 的 `mResumedActivity` 含 launcher；`settings get global device_provisioned`=`1`、`settings get secure user_setup_complete`=`1`；无 crash 新增 | STOP |
| S6 | 桌面存活 | — | 只读 + 一次 `input swipe`（桌面翻页） | `sys.boot_completed=1`；launcher 进程在（`pidof <launcher>` 非空，包名首轮采集）；`logcat -b main` 无 `ANR in`；swipe 前后 screencap diff ratio 过阈（阈值首轮标定） | STOP |
| S7 | 桌面 app 启动 + 触摸操作 | `设置` / `Settings`；`图库` / `Gallery`；`浏览器` / `Browser` | 点桌面「设置」（锚点或 `am start -a android.settings.SETTINGS` 二选一，优先 UI 点按）；进入后点一个设置项再返回 | app 前台焦点出现（`mCurrentFocus` 含包名）；页面有非空节点集合；无 crash 新增；返回后仍桌面 | STOP |
| S8 | 设置 → 关于本机 / 关于平板 | `关于平板` / `关于本机` / `About` / `设备名称` | 点「关于平板」（或 `am start -a android.settings.DEVICE_INFO_SETTINGS`） | XML 文本含 `ZUXOS_1.5.10.259_260611_PRC`（与 `getprop ro.build.fingerprint` 一致）；screencap 落盘 | STOP |
| S9 | 设置 → 开发人员选项（12-25 修复回归项） | `开发人员选项` / `Developer options` | `am start -a android.settings.APPLICATION_DEVELOPMENT_SETTINGS`（或 UI 进入）；静置 ≥5 s 后复查 | ① `dumpsys window` 焦点仍在 Settings（`SubSettings`/开发人员选项页）；② `pidof com.android.settings` 非空（进程未死）；③ `logcat -d -b crash` **无** `RuntimeException`/`FATAL EXCEPTION` 新增；④ 无 `Process: com.android.settings`；⑤ 按 `KEYCODE_BACK`/`KEYCODE_HOME` 能返回 | 出现 12-25 崩溃签名 ⇒ **立即 STOP**、`logcat -b crash` 落盘、不再操作（batch 5 失败阈值） |

> S1–S5 具体屏序/屏数/锚点**未实证**：原厂 ZUXOS setupwizard 包名与各屏文案在仓内无逐屏留档（`android-aslot-redeploy-20261225.md`、`android-native-consolidated-20261225.md` §7 只给「已进桌面一次」）。
> 夹具提供 `--collect` 模式：**只 dump 不点**，把每屏 XML/截图/`pm list packages | grep -i -E "setup|wizard|zui"`/焦点行落盘，供人工回填 `scene.tsv` 锚点。`状态：未解（需首轮实机校准）`。

---

## 7. 断言集合（机判口径）

### 7.1 属性 / 设置基线（对照 12-25 实测，`android-aslot-redeploy-20261225.md` §1）
`sys.boot_completed=1`、`ro.boot.slot_suffix=_a`、`ro.build.fingerprint=…ZUXOS_1.5.10.259_260611_PRC:user/release-keys`、
`ro.debuggable=0`、`ro.force.debuggable=0`、`ro.adb.secure=1`、`ro.boot.veritymode=disabled`、`getenforce=Enforcing`。

### 7.2 `logcat` crash 断言与**已知噪声白名单**（避免假红）
- 主断言：`logcat -d -b crash` 中不得出现 `FATAL EXCEPTION` / `RuntimeException: failed to set system property` / `Process: com.android.settings` 的**新增**条目（与开工前快照 `diff` 增量比对，而非只看「有没有」）。
- 12-25 崩溃签名（必须**不存在**）：
  `RuntimeException: failed to set system property "persist.logd.logpersistd.buffer" to ""` ← `AbstractLogpersistPreferenceController.setLogpersistOff` ← `onLogdSizeSettingUpdate`（redeploy §3.6）。
- **已知既有噪声（白名单，不判失败，但记录下来）**：`vendor.qti.qvirt-service_rs` 找不到 `liblogger.dylib.so` 的周期性 linker 错误；`vendor.qti.frameworks.utils` 一次 seapp context 报错。两项「是否原厂既有、是否影响功能」**未解**（redeploy §6.3、consolidated §8）。
- `logcat -b main` 只判 `ANR in`（launcher / com.android.settings / setupwizard）与 `FATAL EXCEPTION`，其余不判。

### 7.3 `dumpsys` 断言
- `dumpsys window windows | grep -E "mCurrentFocus|mFocusedApp"` 逐屏留档 + 断言包含预期包/activity 关键字。
- `dumpsys activity activities | grep -E "mResumedActivity|ResumedActivity"` 判桌面/设置前台。
- `pidof com.android.settings`（Android toybox 有；Linux 侧 `pgrep -x` 禁令不适用于 Android，但**设备侧 Linux 脚本仍守 `ps -eo comm | grep -cx`**）。

---

## 8. 首启早期 adb 不可用窗口 + OTG/USB HID 兜底

**已知窗口数据（历史上机观测，非基线）**：
- E-H 轮：`fastboot reboot` 后 **+42 s** 出现 `adb HA2EXB0E:device`（当时卡 ZUXOS 动画，`init.svc.zygote=restarting`，无 `system_server`）⇒ **adb 上线 ≠ 可用**，必须再等 `sys.boot_completed=1`（redeploy §3.1）。
- 修复后：**+54 s** `sys.boot_completed=1`（redeploy §3.6）。
- 异常路径：**+69~74 s** 进 Android recovery，`adb devices` = `HA2EXB0E recovery`（`shell_service.cpp:380` SIGABRT ⇒ `adb shell` 不可用）（redeploy §3.5）。
- runbook 口径：**Lenovo logo 停留 ~72 s 属正常，不要打断**；中断会扣 slot retry（7 次自标 UNBOOTABLE）；主机等待预算 **≥180 s**。

**夹具处理**：
1. `run` 相位**不早于** `sys.boot_completed=1`：进入前轮询 `adb -s $S get-state` → `getprop sys.boot_completed`（总预算 ≥180 s，建议 240 s；`slot-switch.sh wait_adb` 300 s 已覆盖 adb 上线）。超时 ⇒ rc=6 BLOCKED + 落 `logs/wait-boot.log`。
2. 状态门（D4）：轮询里若见 `adb devices` 该串号为 `recovery`/`unauthorized`/`offline` ⇒ 立即 STOP（rc=7），**不发送任何 `input`**，只落盘现场（`adb devices` 原文、`screencap` 不可用时留空并记原因）。
3. 首启早期（adb 未上线）与 recovery 画面 = **纯 HIL 面**：
   - **P2 HIL 件 1**：USB HID 键盘（OTG / 树莓派 Pico HID）替代「Tab/Enter/方向键」人工输入。
   - **硬规则（D6）**：HID 自动化**必须**与相机 OCR 闭环（§10）—— OCR 确认当前屏后再发键，未确认不发键；recovery OCR 命中 ⇒ 一律停手。
   - **无 HIL 硬件时**：该窗口保持人工（看屏等 72 s、异常拍照），夹具在 `summary.txt` 写 `hil:unexecuted`。
   `状态：需 HIL（未执行）`。

---

## 9. 阴性对照（每条都要有，避免「恒绿」）

| # | 对照 | 做法 | 期望 |
|---|---|---|---|
| N1 | 错误项断言 | 断言一个不存在的锚点 `__fixture_missing_none__` | 必须 FAIL（rc=非0）；证明断言不是恒真 |
| N2 | 点空白点 | 从当屏 XML 取一个 `clickable="false"` 且 `text=""` 的节点中心作为「空白点」，`input tap` 后静置 1.5 s | 当前屏锚点集合与 `mCurrentFocus` **不变**、screencap diff 低于阈值（若某屏本身会自动前进 ⇒ 记为「允许现象」，待首轮实机校准；`未解`） |
| N3 | 不点击等待 | 在 S2 停留 **≥15 s** 零输入 | 仍停在同一屏（无人值守不会误过门）；若自动跳过 ⇒ 同 N2 处理口径 |
| N4 | 等待超时 | 用 `--step-deadline 1`（不足以完成一次 dump+tap）跑一步 | 夹具必须返回 **TIMEOUT**（约定 rc=8）而不是 PASS；证明超时路径有效 |
| N5 | 归属阴性（离线可跑） | `fixture-selftest.sh` 用 fake `adb` 桩：`adb devices` 返回 `HA2EXB0E device` + `MDX5T20730009849 device` 两台 | 夹具 argv 日志中**每条** adb 都带 `-s HA2EXB0E`；`--dry-run` 打印无裸 `adb `; 对 `MDX5T301…` 零调用 |
| N6 | recovery 停手门（离线可跑） | fake `adb` 桩返回 `HA2EXB0E recovery` | 立即 rc=7，命令日志中**零** `input ` 行、零 `screencap` 之外的写动作 |
| N7 | 崩溃断言灵敏性（离线可跑） | fake `logcat -b crash` 注入 12-25 的 `RuntimeException: failed to set system property` | S9 断言必须 FAIL 并 STOP；注入白名单噪声（`liblogger.dylib.so`）必须仍 PASS |

---

## 10. 证据目录与 `summary.txt`

```
Android/reports/artifacts/android-zuxos-firstboot-fixture-<UTC>/     # 沿用 batch 5 evidence 路径口径
  summary.txt              # 结论(PASS/FAIL/SKIP/BLOCKED + 类型 L0/L3/L4 + 未执行标签)、逐项判据、rc
  MANIFEST.tsv             # 序号/相位/步骤/动作/时间/耗时/file/sha256/bytes
  logs/
    who.log                # device-ctl who 原文（归属门禁）
    precheck.log           # 门禁 + 身份断言组 A 原文
    slot-status.log        # slot-switch.sh status 读数
    dumpsys-focus.log      # 逐屏 mCurrentFocus/mFocusedApp/mResumedActivity
    logcat-{crash,main,events}.log
    settings.txt           # 关键 settings get 原值/终值
    wait-boot.log          # 早窗口轮询
    restore-{pre,post}.txt # 分区 sha / 槽 / uname / settings delta / 残留
  ui/NN-<screen>.xml       # 逐屏控件树（含 anchor 命中行）
  screens/NN-<screen>.png  # 逐屏 screencap（before/after 各一）
  video/                   # 可选 scrcpy mp4（缺件 ⇒ 空 + SKIP 记录）
  hil/                     # 可选：相机帧 + OCR 文本（未被 HIL 执行时只有 README 说明 + hil:unexecuted）
  cmd.log                  # 实际下发的每条 adb/宿主命令（dry-run 与自检的审计面）
```

`summary.txt` 必含行：`phase=pre|run|post`、`layer=L0`、`hil:unexecuted`（未做 HIL 时）、`screens_passed=n/m`、`assert:<name>=PASS/FAIL`、`negative:<id>=PASS`、`restore=ok|diff`、`stop_reason=`、`unresolved=…`。

---

## 11. 恢复读回（夹具自己记，不靠旧报告）

**`pre`（Linux b 只读快照，落 `restore-pre.txt`）**：
```
device-ctl who
device-ctl ssh 'uname -r; qbootctl -a; sha256sum /dev/disk/by-partlabel/boot_b;
  dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 2>/dev/null | sha256sum;
  dd if=/dev/disk/by-partlabel/linux17 bs=1M count=16 2>/dev/null | sha256sum'
```
（`linux17` 用「头 16 MiB sha」作未写判据 —— **本草案设计**，批次 5 runbook 只写「`linux17` 未写」未给命令口径，`未解`；首轮执行后确认并回填。归档 `.img` 不跑 `fsck.f2fs -l`。）

**`run` 结束（Android 侧只读清理读回，落 `restore-run.txt`）**：
- 删除 `/sdcard/window_dump.xml` 并 `adb shell 'ls /sdcard/window_dump.xml'` 读回「不存在」。
- 无 push 残留：`adb shell 'ls -la /data/local/tmp/'` 与开工快照 diff 为空（夹具默认零 push，D5/§3.5）。
- settings 关键项终值 = 原值（`development_settings_enabled`、`adb_enabled` 等；**预期的合法变化**只有 `device_provisioned 0→1`、`user_setup_complete 0→1` 及 setupwizard 自身项，其它任何 delta ⇒ FAIL）。
- 属性组 A 复读仍满足（除向导改变的 `device_provisioned` 类）。

**`post`（Linux b，落 `restore-post.txt`）**：与 `pre` 逐项比对，期望：
`qbootctl -a`=`_b`、`uname -r`=vk212/`g0c176e8fd5eb`、`boot_b` sha `d7265948…e46b41`、`misc` 头 4K `ad7facb2…`、`linux17` 头 sha 与 `pre` 相同、`device-ctl who` 显示 Linux 在线且 active `_b`。
任一不符 ⇒ `restore=diff` + 停手上报（batch 5 失败阈值：`boot_b` sha 变化/`misc` 非预期/`linux17` 被破坏迹象 ⇒ 立即停并上报，不得继续写）。

---

## 12. 外部相机 + OCR 辅助（可选 P2 HIL，标未执行）

用途：补 L0 拿不到的两段物理观测量 —— **boot 期看屏**（logo 时长/黑屏/动画）与 **recovery 判读**。

- 装置（**需 HIL**）：USB 摄像头（v4l2 `/dev/video*`）对准平板屏 + 宿主采集脚本：每 ~5 s 抓帧存 `hil/watch-NN.jpg`，记录 host 时间戳与（若可得）`adb` 上线时刻。
- 机判（`需 HIL`，阈值待标定，`未解`）：
  1. **logo 停留**：OCR/模板命中 `Lenovo`；持续 ≤72 s 视为正常（runbook），**>180 s 无变化** ⇒ FAIL/STOP。
  2. **黑屏**：连续帧平均亮度 < 阈值且持续 > X s ⇒ 记 FAIL 候选（X 待标定）。
  3. **recovery 文本**：OCR 命中 `Can't load Android system` / `data may be corrupt` / `Try again` / `Factory data reset` ⇒ **立即 STOP**（rc=7），不自动点、不 wipe，保留帧与 OCR 文本回报（batch 5 停手阈值）。
  4. 作为 D6 的前提：HID 发键前必须由本条 OCR 确认当前屏。
- 依赖：主机 `tesseract` / OpenCV 是否在机 **未确认**（`未解`）；缺件 ⇒ 本段整体 `SKIP` 并写 `hil:unexecuted`，**不影响** §6/§7 的 L0 判据。
- 声明：本条只判「屏上出现了什么」，不判观感/手感（L4 人工残余）。

---

## 13. 任务拆分、脚本落点与验收

### P0（脚本 host-only 可先写；执行**需设备窗口**）
| # | 交付件（落点） | 内容 | 状态 |
|---|---|---|---|
| P0-1 | `device/scripts/fixture/fixture-run.sh` | runner 骨架：`<scene> <phase>`、`--evidence-dir`、`--dry-run`、`--serial`、device-lock 获取、`summary.txt`/`MANIFEST.tsv`、统一退出码（0 ok / 1 FAIL / 2 用法 / 5 归属不符 / 6 前置不符/超时 BLOCKED / 7 STOP(recovery/崩溃) / 8 TIMEOUT） | 需补件 |
| P0-2 | `device/scripts/fixture/lib-android-adb.sh` | `adbd()` 统一 `adb -s "$S"` + `timeout -k` + 落 `cmd.log`；`who` 解析（复用 `device-ctl who` 输出，不重写判定）；recovery/unauthorized/offline 停手门；`devices` 多机时只允许白名单串号 | 需补件 |
| P0-3 | `device/scripts/fixture/android-firstboot-scene.tsv` | §6.2 检查点表（锚点正则可回填、`--collect` 产出的模板）；动作/断言语义化，避免逻辑埋进文本 | 需补件 |
| P0-4 | `device/scripts/fixture/android-firstboot.sh` | 逐屏驱动循环（§6.1）+ 断言组（§6.2/§7）+ 阴性对照片段 + 清理读回；`--collect` 只读模式 | 需补件 |
| P0-5 | `device/scripts/fixture/fixture-selftest.sh` | 离线自证（fake `adb`/`ssh` 桩）：N1–N7 全绿 + 反例必红（缺 `-s`、裸 `adb`、未清 `window_dump.xml`、logcat 白名单误杀、recovery 发 input） | 需补件（host-only，**不需设备**） |
| P0-6 | 证据目录规范 + `pre`/`post` 快照实现（同 P0-1 子命令） | §10/§11 | 需补件 + 需设备窗口 |

### P1（补齐/校准，**需设备窗口**）
| # | 交付件 | 内容 | 状态 |
|---|---|---|---|
| P1-1 | 锚点回填（`android-firstboot-scene.tsv`） | 首个 `--collect` 实机 run 后，回填中文/英文文案、setupwizard 包名/activity、launcher 包名、空白点与 diff 阈值 | 需设备窗口（未解） |
| P1-2 | `scrcpy --record` 集成（`--record` 开关） | 主机缺件时 SKIP；录屏与 `MANIFEST.tsv` 对齐时间戳 | 需补件 + 需设备窗口（主机件未确认） |
| P1-3 | `--allow-slot-switch`（**默认关**） | 若要一体化：只允许「调 `slot-switch.sh a|b --reboot`」而不自己发 `fastboot`；需用户裁定是否要（D1 默认不做） | **未解（需用户裁定）** |
| P1-4 | `linux17` 头部 sha 判据口径确认 | 首轮 `pre`/`post` 后确认「头 16 MiB sha」足够表达「未写」，回填 runbook 侧口径 | 未解 |

### P2（HIL，**需 HIL**）
| # | 交付件 | 内容 | 状态 |
|---|---|---|---|
| P2-1 | `device/scripts/fixture/hil/camera-ocr-watch.sh` | 相机抓帧 + OCR：logo 停留 ≤72 s/>180 s、黑屏、recovery 文本 STOP；输出 `hil/*.jpg` + `hil/ocr.tsv`（全程 `hil:unexecuted` 标注） | **需 HIL（未执行）** |
| P2-2 | `device/scripts/fixture/hil/hid-keys.sh` | USB HID（Pico HID/OTG 键盘）发键适配器；**只允许被 P2-1 OCR 确认后调用**；recovery 命中一律拒绝发键 | **需 HIL（未执行）** |
| P2-3 | 真触摸 / 旋转物理面残留 | 仍归 L4 人工抽检或后续 `uinput`/传感器夹具主题（`device/reports/fixture-test-platform-plan-20261226.md` §2 #1/#2），不在本夹具 | **未上机** |

### 验收命令（全部先 host-only，再设备窗口）
```sh
# 离线验收（不碰设备；必须全绿）
device/scripts/fixture/fixture-selftest.sh
# dry-run 走查（不碰设备：打印将下发的每条 adb，校验 -s 与无裸 adb）
ELDEN_SERIAL=HA2EXB0E device/scripts/fixture/fixture-run.sh android-firstboot run --dry-run
# 设备窗口（需 lock free）：
device/scripts/device-lock.sh --status
EV=Android/reports/artifacts/android-zuxos-firstboot-fixture-$(date -u +%Y%m%dT%H%M%SZ)
ELDEN_SERIAL=HA2EXB0E device/scripts/fixture/fixture-run.sh android-firstboot pre  --evidence-dir "$EV" --yes
SER=HA2EXB0E device/scripts/slot-switch.sh a --reboot      # 外部（既有入口，单发+读回）
ELDEN_SERIAL=HA2EXB0E device/scripts/fixture/fixture-run.sh android-firstboot run  --evidence-dir "$EV" --yes
SER=HA2EXB0E device/scripts/slot-switch.sh b --reboot      # 外部
ELDEN_SERIAL=HA2EXB0E device/scripts/fixture/fixture-run.sh android-firstboot post --evidence-dir "$EV" --yes
# 判据：summary.txt 里 screens/assert/negative/restore 全 PASS 且 hil 行标未执行即可宣称「L0 通过」
```

---

## 14. 关联件

- 人工批次与本草案的母件：`device/reports/human-device-batches-20261226.md` §通用纪律 / §5（通过判据、失败停手阈值、证据落盘路径）
- 平台方案：`device/reports/fixture-test-platform-plan-20261226.md` §2 #5、§3.1、§4 P1-6、§5
- Android 现状与 12-25 基线：`Android/android-aslot-redeploy-20261225.md` §1/§3.1/§3.5/§3.6/§4/§6；`Android/reports/android-native-consolidated-20261225.md` §6/§7/§8
- 入口与纪律：`Android/README.md`「先看这几条」、`Android/scripts/README.md` §0、`device/scripts/device-ctl`（`who`/`--help`）、`device/scripts/slot-switch.sh`
- 既有同型风格参考（本草案沿其风格：场景 DSL + MANIFEST + SUMMARY + `--selftest`）：`phosh/ux/scripts/ux-capture.sh`
- 容器侧与原生 Android 的判据区分（**别混用**）：PITFALLS #753（droidloom 图形 IME 不投影 ⇒ `adb screencap` 验键盘假绿）、#761（`adb input tap` 不给宿主键盘焦点 ⇒ 假阴性）—— 两条是 **waydroid/droidloom 容器** 结论；本夹具打的是**原生 Android a 槽**真显示，`input`/`screencap` 判据有效，但**仍只是 L0 语义证据**（D2）。

---

## 15. 未解 / 未证实 / 需用户裁定

1. **`未解` 首启逐屏锚点与包名**：原厂 ZUXOS setupwizard 包/activity/文案在仓内无留档；需首轮 `--collect` 实机采样回填。在此之前 S1–S5 的锚点只是候选。
2. **`未解` 主机侧工具**：`scrcpy`、`tesseract`(OCR)、`python3`+PIL（不需要，仅 XML 解析用标准库）是否在机未确认；缺件走 SKIP。
3. **`未解` N2/N3 的「自动前进」现象**：某些 ZUXOS 向导屏可能在无输入时自动推进（或超时回退），首轮要看清楚；若确实自动推进，N2/N3 的期望要改成「不比首轮基线更快」。
4. **`未解` `linux17 未写` 的机判口径**：草案用「头 16 MiB sha 与 `pre` 一致」，需首次执行确认足够。
5. **`未解` 是否允许夹具吃 `--allow-slot-switch` 一体化**（D1/P1-3）：默认不做；要一体化须用户裁定。
6. **`未证实` KSU root / vendor_a 3 个 debug 块回写 / GPT canonical 漂移 / §7.2 白名单两项噪声是否原厂既有**：沿用 `android-native-consolidated-20261225.md` §8 的未解清单，本夹具不覆盖也不改结论。
7. **`未上机`**：本草案全部判据（含阴性对照的实机阈值）**未执行**；`summary.txt` 在首次真跑前不存在。
8. **索引缺口**：`Android/README.md` 与 `Android/reports/README.md` 目前未登记 `Android/drafts/`（本轮禁改既有文件）⇒ 建议父代理另行决定是否加一行指针（本草案不改）。

---

## 附：收尾屏态终态口径（2026-12-27 增补；device/fixtures 统一入口）

- 根因：2026-12-26 夜夹具收尾后显示器留在亮屏（`idle-delay=0` 永不自动熄屏）⇒ 整夜 −0.75A、37 次低电 boot-loop。
- 已落地（`Android/scripts/fixture/android-firstboot.sh`）：
  - `run` 相位（Android a 槽）结束时显式熄屏：读 `dumpsys power` 的 `mWakefulness/mScreenOn`，亮则 `input keyevent KEYCODE_POWER`（再试 `KEYCODE_SLEEP`）并复核；`dumpsys power` 不可用时 summary 记 `screen_teardown=N/A` + 原因，不假装已熄屏；
  - `post` 相位（回到 Linux b 槽）在 `restore_post=PASS` 后调 `device/scripts/fixture-screen-teardown.sh --out <EV>` 熄屏并读回 `drm_dpms=Off`，失败 ⇒ `rc=1`；
  - `pre/post` 快照读回增 `drm_dpms` / `bl_power` / `actual_brightness` / `idle_delay`，`drm_dpms`/`idle_delay` 非空时要求 pre==post。
- 验证：`fixture-selftest.sh` 离线全绿（68/68，含 run/post 屏态断言）；**真机未上机**。
