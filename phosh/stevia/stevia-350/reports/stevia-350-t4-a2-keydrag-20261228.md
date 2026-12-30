# stevia !350 T4 key-drag A2 收口：逐键提交契约 + 设备窗口重跑 — 2026-12-28

- 任务：`t-20261228-b47705`（board `y700-elden-bfe91ed6`；主工作区 `/home/xuqianhui/y700-elden`，分支 `main`，未 commit）。
- 裁决来源：**用户 2026-12-27 裁决 A2**（单 `t-20261227-9896f4`）——
  依据 `phosh/stevia/reports/stevia-350-adjudication-options-20261227.md` §2.0/§2.3；
  旧上机报告 `phosh/stevia/reports/stevia-350-fixture-device-20261227.md` §1.6（12 FAIL 归因）。
- 范围：改**草案 + 夹具脚本**（不改 DUT 代码），设备窗口（device-lock 内）重跑 T4 四朝向，恢复读回 + 屏态终态。
- 状态词只用：**已实证 / 未上机 / 未证实 / 未解 / 未部署**。

## 0. 数字结论（先数字）

| 项 | 状态 | 读数 |
|---|---|---|
| 草案 §7 T4 契约 | 已改 | 逐键提交（`q→w`=`qw`、`h→j`=`hj`、`q→w→e`=`qwe`、`q→spring`=`qwer`、`y→edge spacer`=`yuik` 等 9 条 + 同键/关对照/阴性）；§11 第 4 条同步；头部加 2026-12-28 A2 增补行 |
| 夹具 `phase_t4()` | 已改 | 用例表 `t4_cases()` 与 `--selftest` 共用；每朝向 19 项（原 14 项）|
| 脚本 host 语法 | PASS | `python3 -m py_compile` rc=0 |
| 脚本 host `--selftest` | **PASS 40/40**（四朝向 × 10） | 参考模型（`locate_key` 连续网格 + `KEY_DRAG` 逐键提交状态机）复算 == 期望字面量；对 2026-12-27 **旧 keymap** 与本次**新 keymap** 均 40/40 |
| 设备窗口 T4 重跑 | **PASS 79/79，0 FAIL，0 SKIP** | 四朝向 × 19 + 3 全局项；`logs/checks-T4.tsv` |
| 关键实测（四朝向一致） | 已实证 | `drag-q-to-w`→`qw`、`drag-q-to-w-to-e`→`qwe`、`drag-h-to-j`→`hj`、`drag-t-to-spring`→``、`drag-q-to-spring`→`qwer`、`drag-y-to-edge-spacer`→`yuik`、`drag-a-to-left-spacer`→``、`drag-v-to-spring-row2`→``、`drag-t-to-y-across-spring`→`` |
| 对照/阴性 | 已实证 | 同键微动→`q`；`v` 按住 200 ms→`v`；key-drag 关重放 `q→w`→``；未按住 move rc=2 零增量；spring 按住零增量；错误朝向 drag 不产生 `w`；OSK MainPID 全程 2843248 不变 |
| journal（T4 窗口 20:00:00–20:04:00） | 已实证 | total=1 行；critical=0；assertion=0（含 a11y 探针 0）；`POS_IS_OSK_KEY`=0 |
| 恢复读回 | **PASS**（14/14 字段） | 在役件 sha `13b74d18…`(992640 B)、旧 `uinput-touch` sha `f1f874e8…`(777120 B)、OSK active/running pids=1、`osk-features=['key-indicator']`、`input-sources=[('xkb','us')]`、Transform 270/Scale 3.199219/1904×3040、TouchPoints `b false`、toplevels 仅 Console、`/tmp` 零夹具残留、`dpkg -V` 同测前 |
| 屏态 teardown | **PASS** | `fixture-screen-teardown.sh --out <EV>` → `screen_teardown=PASS`；`drm_dpms=Off` / `bl_power=4` / `fb_blank=4` / `screen_off=1` |
| boot_id | 未变 | `d7658960-3b5c-4985-b248-4c4c5b516419`（测前/测后一致，无重启） |
| 外发 / commit | 无 | 零外发、零 `git add/commit/push`、未改 DUT/他单产物/历史证据 |

## 1. 裁决 A2 的落地（host 侧改动）

### 1.1 契约文字（写入草案 §7 T4）
依据裁决 §2.3 + 上游 `PHOSH_OSK_FEATURE_KEY_DRAG` 文档（`src/phosh-osk-enums.h:31-37`）：
`KEY_DRAG` 开时**逐键提交**——每跨过一个可按键边界，提交刚离开的键（`key-symbol`+`key-up`）并按新键
（`key-down`）；**释放时提交手指所在键**；进入非按键区（spacer/键盘外）**取消当前键并结束本次手势**
（已提交的中间键不撤回）；`KEY_DRAG` 关时跨边界取消。

改动点：`phosh/stevia/stevia-350/drafts/fixture-draft-20261226.md`
- 头部增补行（2026-12-28 A2 裁决 + 来源指针）；
- §7 T4 全节改写（契约口径 + 10 步步骤 + 阳性判据 + 阴性 + 恢复）；
- §11 第 4 条改写（已裁决；列明仍为观测项的 4 条边界：多指、`GDK_TOUCH_CANCEL`、拖出上下界）。

### 1.2 夹具脚本（`phosh/stevia/stevia-350/scripts/stevia-fixture-device.py`）
- `t4_cases(km)`：**单一真源**的 T4 逐键提交用例表（name / expected / 起点 / 终点 / 步数 / 注释），
  由 `keymap.json` 派生坐标；`phase_t4()` 与 `--selftest` 共用，防止期望与设备用例漂移。
- `phase_t4()`：删除旧的 3 条错期望用例（`q→w`=`w`、`h→j`=`j`、`y→edge`=``），改为遍历 `t4_cases()`；
  保留同键微动、`v` 按住、key-drag 关闭对照、三条阴性、PID 稳定、journal 判据与 `keydrag-restore`。
- 新增 host-only `--selftest`（`--keymaps DIR` 可指向任一 keymap 目录；**不碰设备**，只经 `device-ctl --dry-run` 做坐标换算）：
  - `km_locate_model()`：复算 DUT `pos_osk_widget_locate_key()`（`pos-osk-widget.c:955-986`）——
    行网格（`off_y`=首行 `y0`、`key_height`=行距）+ 列 `units` 区间 + 间隙/行首尾 spacer 格；
    命中 spacer/出界 → `None`（= DUT 返回 NULL）；
  - `simulate_t4()`：复算 `touch_event`/`motion_notify_event` 的逐键提交状态机（`accept = KEY_DRAG && key != NULL`
    → `release_action(current)` + `press(key)`；否则 `cancel_press` 且 `current=NULL` 后余下 move 不再取得键；
    `TOUCH_END` 提交 `current`），坐标走 `native()` + `touch_native` 反函数，与设备注入的取整一致；
  - `drag_points()` 抽出自 `drag_lines()`（输出与原实现逐字节一致）。
- 用例表（9 条，四朝向同表）：

| # | name | 期望 | 语义 |
|---|---|---|---|
| 1 | `drag-q-to-w` | `qw` | 跨入 w 提交 q，释放提交 w |
| 2 | `drag-q-to-w-to-e` | `qwe` | 跨 w 提交 q、跨 e 提交 w，释放提交 e |
| 3 | `drag-h-to-j` | `hj` | 右簇对称 |
| 4 | `drag-t-to-spring` | `` | 邻接进入中央 spring：取消 t |
| 5 | `drag-q-to-spring` | `qwer` | 多键后落 spacer：已提交的 q/w/e/r 保留，只取消 t |
| 6 | `drag-y-to-edge-spacer` | `yuik` | 长路径 `y→u→i→k→l→spacer`（进入 spacer 取消 l）；期望由参考模型复算 |
| 7 | `drag-a-to-left-spacer` | `` | 邻接左 0.5u spacer（无中间键），与语义变体无关的硬判 |
| 8 | `drag-v-to-spring-row2` | `` | row2 邻接中央 spacer |
| 9 | `drag-t-to-y-across-spring` | `` | 进入 spacer 即终止，余下 move 不再取得键（现 `if (!current) return` 早退） |

### 1.3 host 门读数
```
$ python3 -m py_compile phosh/stevia/stevia-350/scripts/stevia-fixture-device.py     -> rc=0
$ python3 .../stevia-fixture-device.py --selftest                                    -> 40/40 符合期望（fails=0）
$ python3 .../stevia-fixture-device.py --selftest --keymaps <本单 EV>/keymaps        -> 40/40 符合期望（fails=0）
```
参考模型对 2026-12-27 的**四个实测值**（未改夹具前的 actual：`qw`/`hj`/`yuik`/``）逐一吻合，
即 12 FAIL 的 3 条用例在 A2 契约下自然 PASS，无需改 DUT。

## 2. 设备窗口（2026-12-28 19:52–20:06 +08:00；外层 `device-lock.sh -w 300/900`）

### 2.1 现态与被测件
- `device-ctl who`：本机平板在线 **Linux 槽 `_b`**；内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；
  boot_id `d7658960-3b5c-4985-b248-4c4c5b516419`（见 `logs/01-baseline.log`）。adb 侧 P40pro 标注为他机，未触。
- 测前在役件（已恢复）：`phosh-osk-stevia` `13b74d18…`、`uinput-touch` `f1f874e8…`；
  测前屏已由上次夹具收尾熄灭（`wlr-randr` `Enabled: no`），本次用**可逆**的 `ScreenSaver.SetActive(false)` 唤醒
  （`dpms=On`/`bl_power=0`），测后由 `fixture-screen-teardown.sh` 重新熄屏。
- 部署（`logs/02-deploy.log`；均先备份+写后 sha 读回）：
  - `/usr/bin/phosh-osk-stevia` ← `artifacts/stevia-350-rework-device-20261226/bin/phosh-osk-stevia.r350-1e2295d`
    sha `42acc13b…`（2307728 B）；设备备份 `/root/bak-stevia-pre-t4a2-20261228`；
  - `/usr/local/bin/uinput-touch` ← 宿主现编 `bash phosh/scripts/tools/uinput-touch-build.sh`
    sha `57f30078…`（782072 B，**与 2026-12-27 上机件逐字节同 sha**）；设备备份 `/root/bak-uinput-touch-pre-t4a2-20261228`；
  - `/tmp/elden-osk-flow-target` ← `distro/packaging/elden-userland/files/usr/local/bin/elden-osk-flow-target`
    sha `19a6ce5a…`（17966 B，只放 `/tmp`）。
  - OSK 重启后 `ActiveState=active`、`ps -eo comm|grep -cx phosh-osk-stevi`=1、MainPID=2843248。

### 2.2 首跑失败与根因（如实记录，失败件落盘）
首次 `--phase t4` 四朝向全在 `osk-session` 失败（`archive-pre-split-failed-checks-T4.tsv`）：
- 实测 `geometry` 行键数 **10/9/9/6**，期望 split 模板 10/9/9/7。
- 根因：OSK 重启后布局回默认 **English (US)（全宽）**（12-27 报告 §3 亦记录恢复后为全宽），
  split 变体需在 OSK 布局菜单里选；上次窗口是**同一 OSK 进程内**选的布局，本次进程重启后丢失。
- 处理（可逆、不改配置）：`ScreenSaver.SetActive(false)` 唤醒 → 点目标输入框唤出 OSK →
  点布局菜单键（全宽 us 布局 row3 第 2 键，`1.5u`/row3 `cy` = 逻辑 `(142.5, 552.0)`）→ 弹层选
  **English (US) (Split)**（弹层逻辑 `(250, 345)`；`frames/split-menu-T270.png`、`frames/split-selected-T270-focus.png`）。
  布局选择不入 gsettings/dconf（`mobi.phosh.osk` 无 layout 键），只随进程存续。
- 之后 `--phase t4` 重跑：四朝向 `osk-session` 全 PASS，几何 4 行 / 35 键 / 10-9-9-7 / spring 7u。

### 2.3 T4 读数（79/79 PASS）
`logs/checks-T4.tsv`（列：PHASE / T / name / status / expected / actual / note）、`logs/phase-t4.log`：
每朝向 19 项 = `osk-session`、`keydrag-on`、`same-key-micro-move`、9 条 `drag-*`、`hold-v`、`keydrag-off`、
`keydrag-off-q-to-w-cancel`、`negative-move-without-down`、`negative-hold-spring`、
`negative-wrong-orientation-drag`、`pid-stable`；外加 3 项全局（`keydrag-restore`、`journal-no-critical`、
`journal-no-touch-assertion`）= **76 + 3 = 79 PASS / 0 FAIL / 0 SKIP**。

关键 actual（四朝向一致，均 `rc=0`）：
```
T=270/90/0/180  drag-q-to-w            expected 'qw'   text='qw'
                drag-q-to-w-to-e       expected 'qwe'  text='qwe'
                drag-h-to-j            expected 'hj'   text='hj'
                drag-t-to-spring       expected ''     text=''
                drag-q-to-spring       expected 'qwer' text='qwer'
                drag-y-to-edge-spacer  expected 'yuik' text='yuik'
                drag-a-to-left-spacer  expected ''     text=''
                drag-v-to-spring-row2  expected ''     text=''
                drag-t-to-y-across-spring expected ''  text=''
```
阴性/对照：`same-key-micro-move`→`q`；`hold-v`→`v`；`keydrag-off-q-to-w-cancel`→``；
`negative-move-without-down` rc=2 且``；`negative-hold-spring`→``；
`negative-wrong-orientation-drag` 不产生 `w`（T=0/180 时 `native=None` 越界，T=270/90 落在非键区→``）；
`pid-stable` 2843248→2843248。

journal（`--user -u mobi.phosh.OSK --since 20:00:00 --until 20:04:00`）：total=1、critical=0、assertion=0、
a11y `impl_Get`=0、`POS_IS_OSK_KEY`=0。T4 阶段自检 `journal-no-critical`/`journal-no-touch-assertion` 亦为 0。

## 3. 恢复读回与屏态终态
- 恢复命令与读回见 `logs/04-restore.log` 与 `restore/restore-verification.log`（14 字段逐项 PASS）。
- **如实记录一次失败**：直接 `cp -a /root/bak-stevia-pre-t4a2-20261228 /usr/bin/phosh-osk-stevia` 报
  `文本文件忙`（OSK 进程仍映射该二进制，ETXTBSY）⇒ 先 `systemctl --user -M xuqianhui1001@.host stop mobi.phosh.OSK`
  再 `cp -a` 两件，再 `start`；读回 sha/size 与测前逐字节一致，`active/running`、pids=1。
- 临时件：`cleanup-fixture.sh` 已清靶子与 `/tmp/t4-T*.ui`、`/tmp/*.sh`；`rm` 后 `ls /tmp/*.sh /tmp/*.ui /tmp/elden*
  /tmp/fixture-* /tmp/t4*` 全部「没有那个文件或目录」（含 teardown 适配器上传的 `/tmp/fixture-*.sh`）。
- 朝向回 `Transform: 270` / `Scale: 3.199219` / `1904x3040 current`；`TouchPoints` 读回 `b false`。
- 屏态终态：`device/scripts/fixture-screen-teardown.sh --out <EV>` →
  `screen_teardown=PASS`（`restore/screen-teardown.txt`：`method=screensaver blanked=1 drm_dpms=Off bl_power=4
  fb_blank=4 screen_off=1 verdict=PASS`）。
- boot_id 测前/测后 `d7658960-3b5c-4985-b248-4c4c5b516419`（无重启）。
- 回滚路径：设备 `/root/bak-stevia-pre-t4a2-20261228`、`/root/bak-uinput-touch-pre-t4a2-20261228`；
  宿主 `<EV>/backup/phosh-osk-stevia.pre-13b74d18`、`<EV>/backup/uinput-touch.pre-f1f874e8`。

## 4. 未上机 / 未证实 / 未解（边界）
| 项 | 状态 | 说明 |
|---|---|---|
| T4 之外阶段（T0/T1/T2/T3）本单 | **未上机** | 本单只重跑 T4；沿用 2026-12-27 报告读数（同一被测件 `42acc13b…`、同一升级 `uinput-touch`） |
| 其它 A2 边界（多指、`GDK_TOUCH_CANCEL` 提交当前键、拖出键盘上下界、`q→w→spring` 等） | **未上机做硬判** | 属裁决 §2.1 第 17/19/20/21 行与 A1/A3c 讨论范围；本单按 A2 只硬判逐键提交 + spacer 取消契约 |
| 长路径期望稳健性 | 已缓解（未穷尽） | `y→edge spacer` 的 `yuik` 由 8 步路径决定；已由 `--selftest` 参考模型复算，换步数/换几何可复算核对；但参考模型用的是 keymap 行距近似 DUT `key_height`，属**未证实**与 DUT 内部值逐位一致（偏差 ≤1.56 logical px：T=0/180 row3 `y0` 处），本轮 4/4 朝向预测与实测一致 |
| 产品语义（iOS 式“只出落点键”） | **未解**（按裁决另议） | A2 保留 `qw` “多打一字母”行为；若要 A1 需另开设计 issue/MR（裁决 §2.2/§4.3） |
| L4 真手指（压力/手感/舒适度/观感） | 不列为待办 | 按用户 2026-12-27 指示划出 |
| 布局选择（split）的可重复性 | 观察项 | split 布局不入 gsettings/dconf，只随 OSK 进程状态；设备重启/OSK 重启后需在布局菜单重选（本单记录了可复现的点击坐标与帧） |

## 5. 证据清单
`phosh/stevia/reports/artifacts/stevia-350-t4a2-20261228T115219Z/`：
- `logs/01-baseline.log`（测前现态）、`logs/02-deploy.log`（备份+部署+读回）、`logs/03-*` 无（运行输出即 `phase-t4.log`）、
  `logs/04-restore.log`（恢复与清理）、`logs/archive-pre-split-failed-*`（首跑失败件）、
  `logs/checks-T4.tsv`（79 行逐项 PASS）、`logs/phase-t4.log`、`logs/screen-teardown*.out|stderr`、`logs/screen-readback.stderr`
- `restore/screen-teardown.txt`、`restore/restore-verification.log`
- `keymaps/keymap-T{270,90,0,180}.json`（本次 split 几何，四朝向 35 键 10/9/9/7）、
  `scenes/t4-T*-*.ui`（四朝向 uinput 脚本）、`frames/`（split 菜单/选中/首跑全宽/恢复态帧）
- `device-scripts/*.sh`（POSIX sh，整文件 put 到 /tmp 后 `sh`）、`backup/`（测前在役件副本）
- `summary.txt`、`SHA256SUMS`（本目录证据校验和）
