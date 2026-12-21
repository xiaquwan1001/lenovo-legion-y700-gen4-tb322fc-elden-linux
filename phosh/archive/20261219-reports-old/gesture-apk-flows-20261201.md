# T36a / T36b / T51 → 机判：判据、判别力、假绿风险（2026-12-01）

代码：`scripts/gesture-apk-flows.sh`（三项流程 + 判据函数）
离线自检：`scripts/gesture-apk-flows-selftest.sh`（101/101 PASS，含 9 条变异测试）
判定真值表：`scripts/gesture-apk-flows-fs-cases.sh`（`fullscreen_state` 30 条，唯一一份）
变异表：`scripts/gesture-apk-flows-mutants.json`
设备事实：`archive/20261219-reports-old/gesture-apk-flows-wlrctl-probe-20261201.md`（wlrctl 版本与可用面 = 判据的地基）

## 0. 一句话

| 项 | 以前 | 现在 |
| --- | --- | --- |
| **T36a** OSK 左缘滑动返回 | 「需真人手势 + 目视」 | `back-swipe-osk`：自建靶子窗（标题含本次唯一 id）→ 注同一条物理左缘内滑 → **该 id 从 `wlrctl toplevel list` 消失 = PASS** |
| **T36b** 全屏 mpv 左缘滑动 | 「需目视看是否退出全屏」 | `back-swipe-fullscreen`：自建全屏靶子（基线必须先测到全屏=是）→ 同一条手势 → **id 消失 或 全屏标志 是→否 = PASS** |
| **T51** APK 装/卸 roundtrip | 「装完目视 + 手动查包」 | `apk-roundtrip`：真装真卸小包 → **包名整行命中 + 包数 ±1 + 卸后回基线 + 残留 0**；GUI 面固定 SKIP 并说明为什么本机判不了 |

退出码：`0` = 无 FAIL（允许 SKIP）/ `1` = 任一 FAIL / `2` = 用法错 / `3` = 前置不满足、设备不可达、装上却卸不掉（BLOCKED，需人工）。

## 1. 判据（逐条，含为什么这样判）

### 1.1 `back-swipe-osk`（T36a）

前置（不满足 ⇒ **SKIP**，不注射手势）：
1. `device-ctl ssh 'ps -eo comm'` 里 `phosh-osk|stevia` 计数 > 0（OSK 在 layer-shell 上，`wlrctl` 看不见 ⇒ 只能查进程；这只证组件在跑，**不证已展开**，计数 0 会打警告并继续）。
2. `device-ctl lock-state`；锁屏则 `device-ctl unlock`（在锁屏上注射手势等于白注入）。
3. `device-ctl grab` 能出帧且 ≥ `GESTURE_APK_FLOWS_FRAME_MIN_BYTES`（默认 20000 B）。出不了帧 = 窗口/像素判据全部作废（`PITFALLS #464`）⇒ SKIP。
4. `wlr-randr` 现读 `transform`/`scale`（注入几何要与 lisgd 口径对得上）。

靶子 = 本脚本**此刻**起的 `foot --title=gaf-<ts>-<pid>`，唯一 id 写进窗口标题。

- **pre**：`device-ctl windows` 里必须逐字含该 id（`windows_has`：空列表一律判未命中）。不在 ⇒ SKIP。
- **动作**：`dsh 'env VS_W=1904 VS_H=3040 /usr/local/bin/uinput-touch hold-swipe 8 1520 408 1520 6000 20'`
  （物理左缘 x=8 → 向内 400 px，y=1520；面板 native 坐标，与 transform 无关；`hold-swipe` 先等 evdev attach 再动，避免 lisgd 认不到新节点）。
- **post**：`device-ctl windows` 里该 id **消失** ⇒ PASS。仍在 ⇒ **FAIL**。
- **旁证（不进 PASS 条件）**：`/var/log/lisgd-edge-swipe.log` 的行数增量。写进 `detail`，读不到就写「旁证不可读」。

为什么不用「窗口总数 −1」当判据：那会把「用户关掉了一个自己的窗」或「靶子自己崩了」读成返回生效。比对**本次唯一 id** 才等价于「我起的那个窗被 pop 掉了」。

### 1.2 `back-swipe-fullscreen`（T36b）

- 只读取证用户 mpv：`ps -eo comm | grep -cx mpv` + `windows` + `grab`。**绝不 kill / pause / 重启**用户的实例。
- 靶子 = 自建全屏件 `GESTURE_APK_FLOWS_MPV_BIN`（默认 `/usr/local/bin/uinput-mpv --force-window --idle --fullscreen --title=<id>`）。设备上没这件 ⇒ **SKIP + 给部署命令**，不自作主张装。
- **基线门**：`fullscreen_state` 必须先测到 `yes`。测不到（`no`/`absent`）⇒ **SKIP 且不注射**——否则等于在一个根本没全屏的面上做「退出全屏」的断言。
- **post**（两条 PASS 路，任一成立）：① 靶子 id 从 `toplevel list` 消失（关窗或被摘全屏）；② id 仍在但全屏标志 **是→否**。
  仍在且仍全屏 ⇒ **FAIL**；状态读不出 ⇒ **FAIL**（判据失效按红处理，不默认成功）。

`fullscreen_state` 的三态与形状自适应（`yes|no|absent`）见 `scripts/gesture-apk-flows-fs-cases.sh` 的 30 条真值表；要点：

- 本机 `wlrctl` 是 **v0.2.2**，**没有** `app_id`/`title` 选择器（`wlrctl toplevel app_id X fullscreen` → `Unknown toplevel action`），所以**全屏面主来源 = `toplevel list` 行尾最后一对括号里的 states**（取证见 `gesture-apk-flows-wlrctl-probe-20261201.md`）。
- `grep -F "$id"` **只用来选行** ⇒ `mpv: fullscreen-test.mp4 (activated)` 这种标题里带 `fullscreen` 的行不会谎报全屏。
- 括号段之外还有裸状态形状（上游 v0.3 才有），但对**无括号文本**先过一道「已知状态词」白名单：`Unknown toplevel action: 'app_id'`、`Assertion 'state.display' failed` 这类 wlrctl 报错文本一律 `absent`，不会被当成状态列表。
- `absent` ≠ `no`：`absent` = 判据失效 ⇒ 调用方 SKIP，绝不把「读不到」当成「没全屏」而误判 PASS。

### 1.3 `apk-roundtrip`（T51）

- 选包：`--apk PATH` → 否则 `/tmp/apk-roundtrip/tiny.apk` → 否则 `out/apk/roundtrip-tiny.apk`；都没有 ⇒ **SKIP**（明确「绝不碰 182 MB / 1.34 GB 的大包」）。
- **尺寸门**：`> GESTURE_APK_FLOWS_APK_MAX_BYTES`（默认 8 MiB）⇒ **FAIL**（把「误指大包」当场拦下，而不是慢到像挂住）。
- 包名不写死：`apk_install.py plan --json` 现读（与安装路径同一个 AXML 真源；≠1 个包 ⇒ 报错）。
- **pre**：`adb shell pm list packages` → `n0`，且必须**查无**该包（已装着 ⇒ SKIP，覆盖装不算 roundtrip）。
- **install**（`apk_install.py install <apk> --ssh … --serial auto --execute`）后：`pm list packages` 逐字命中 `package:<pkg>` **且** `n1 == n0 + 1`。
  ⚠ 不信工具 rc：桩「`rc=0` 但包列表不变」必须判红（自检 B4b 专打这条假绿）。
- **uninstall** 后：查无该包 **且** 包数回 `n0`。卸不掉先重试一次（`adb uninstall`），仍不掉 ⇒ **FAIL + `BLOCKED`**（需人工）。
- **残留 0**（三条同时成立，`residue_ok`）：三方列表 `pm list packages -3` 查无 + `adb shell ls /data/data` 无同名目录 + `n2 == n0`。
- `apk-gui`（装/卸提示窗）**固定 SKIP**：装/卸提示在 cell 内，`wlrctl`（wlr-foreign-toplevel）与 AT-SPI 都只覆盖宿主侧，看不见容器内窗口（`#753` 同源）。要判需要 cell 内 `uiautomator dump`（未做）。这是**诚实的不可判**，不是漏项。

## 2. 判别力（凭什么不会恒 PASS）

自检的 A 段直接 source **生产脚本里的那一份判据函数**（`extract-fn.sh` 抽函数体，不是复制粘贴），每条判据都给正例 + 反例：

| 判据 | 反例（必须判红/判不出） |
| --- | --- |
| `windows_has` | 不存在的 id、空列表、空 id、用户的窗口 |
| `fullscreen_state` | `(activated)`、别的窗口的 `(fullscreen)`、标题里的 `fullscreen`、文件名带括号、wlrctl 报错文本（30 条真值表） |
| `pkgs_has` | 子串陷阱（`package:com.x.extra` 不得命中 `com.x`）、空输入 |
| `pkg_count` | adb 噪声行（`List of devices attached` 等）不计入 |
| `residue_ok` | 包数没回基线、三方列表仍有、`/data/data` 仍有、空包名 |
| `edge_geom` / `visual_left_edge` | 非法 `transform` 被拒；`transform=90 ⇒ 物理 B`（D13 口径）、`0⇒L`、`180⇒R`、`270⇒T` |

流程层（B 段）覆盖：`--dry-run` **不建日志目录、一次都不调桩**；用法错 ⇒ `rc=2`；
五条**必须判红**的路：手势没生效 / `install rc=0` 但包列表不变 / 卸不掉（BLOCKED）/ `/data/data` 残留 / 超尺寸包；
六条**必须 SKIP**的路：无帧、设备不可达、靶子件不存在、靶子窗口不出现、全屏基线不成立、已装着；
并断言 SKIP 路里**没有出现 `hold-swipe`**（不许盲注射手势）。

**变异测试 G-MUT（9 条，`gesture-apk-flows-mutants.json`）**：把生产判据逐条改坏（只改临时副本，锚点必须**恰好出现 1 次**否则当场报错而不是悄悄通过），同一份夹具必须变红；改坏仍判绿 = 该条判据是摆设 = 用例 FAIL。

```
G-MUT1  windows_has 恒真                    G-MUT5  忽略 /data/data 断言
G-MUT2  读不到全屏态当成「是」              G-MUT6  包数统计不过滤前缀
G-MUT2b 不按自己 id 选行                    G-MUT7  关掉裸状态行的状态词白名单
G-MUT2c 状态段改成整行子串                  G-MUT3  包名整行比对改成子串
G-MUT4  忽略包数回基线
```

## 3. 假绿风险与剩余缺口

| 风险 | 现状处置 |
| --- | --- |
| 「命令 rc=0 = 成功」 | install/uninstall 之后一律 `pm list packages` 复查 + 包数比对；自检 B4b 用「rc=0 但不装」的桩验证会红 |
| 关错窗（误杀用户窗口） | 只认本次生成的唯一 id；收尾只按设备 `/tmp/elden-gaf-<id>/pid` 记的 pid 清理，**绝不 `pkill -f` 模式串** |
| 用户 mpv 被动过 | 全屏项对用户 mpv 只读（`ps` 计数 / `windows` / `grab`）；`--restore` 只重启自建靶子 |
| 熄屏时窗口/像素判据作废 | 出帧字节门（≥20000 B）；失败 ⇒ SKIP 且**不注射手势** |
| 标题/文件名里的 `fullscreen` 谎报 | `fullscreen_state` 只取行尾最后一对括号内的 states，整词比对；报错文本走白名单 ⇒ `absent` |
| `wlrctl` 版本差异（v0.2.2 无选择器） | 判据以 `toplevel list` 为主，v0.3 的 `toplevel app_id … fullscreen` 只作补充证据并入同一份文本；升级后无需改判据 |
| OSK 实际没展开 | OSK 在 layer-shell 上不可见 ⇒ 只能查进程并在日志打「osk-ish 进程数」；**这是 T36a 判据的真实边界**（见下） |
| 大包误装 | 8 MiB 尺寸门 + 默认路径白名单；自检断言输出里不出现大包指针 |

**已知边界（不粉饰）**

1. **T36a 只证「左缘内滑能把最上层 toplevel pop 掉」，不证「OSK 当时展开着」**。OSK 是 layer-shell 面，宿主侧 `wlrctl` 与 AT-SPI 都看不见（与 `#753` 同源）。要闭合需要 cell/stevia 侧的可见性探针。因此 PASS 的正确读法是「返回手势在**有 OSK 组件在跑**的会话里对最上层窗生效」。
2. **`lisgd` 日志增量只当旁证**：注一次手势可能因为 evdev attach 时机而不增加行数，把它写进 PASS 条件会造出新的假红/假绿；主判据只看窗口面效果。
3. **apk GUI 面不可判**（cell 内窗），固定 SKIP。
4. **本轮没有上机跑 `--go`**：设备执行按串行安排由主 agent 统跑；本机做的设备侧动作是**只读探测**（`wlrctl -v` / `toplevel list` / `toplevel <action>` 面 / `ps`），未注射手势、未装卸包、未动 mpv。

## 4. 命令（复制即用）

```bash
# 离线（绝不连设备；改判据后先跑这个）
bash scripts/gesture-apk-flows.sh --selftest          # 101/101
bash scripts/gesture-apk-flows-fs-cases.sh            # fullscreen_state 30/30
bash scripts/gesture-apk-flows.sh --dry-run all       # 只打印将执行的调用

# 上机（串行执行；会取 device-ctl 锁）
scripts/gesture-apk-flows.sh --go back-swipe-osk
scripts/gesture-apk-flows.sh --go back-swipe-fullscreen          # 不碰用户 mpv
scripts/gesture-apk-flows.sh --make-apk /tmp/apk-roundtrip/tiny.apk
scripts/gesture-apk-flows.sh --go apk-roundtrip [--keep-apk]
scripts/gesture-apk-flows.sh --go all
```

设备侧实际调用面（全部经 `scripts/device-ctl`，**本脚本无一处裸 ssh**）：

| 用途 | 调用 |
| --- | --- |
| 可达/锁/帧 | `device-ctl wait-ssh N`、`lock-state`、`unlock`、`grab <out.png>` |
| 窗口面 | `device-ctl windows`（= `wlrctl toplevel list`）、`ssh '… wlr-randr'` |
| 注射手势 | `ssh 'env VS_W=1904 VS_H=3040 /usr/local/bin/uinput-touch hold-swipe 8 1520 408 1520 6000 20'` |
| 旁证 | `ssh 'wc -l < /var/log/lisgd-edge-swipe.log'` |
| apk | `tools/apk-install/apk_install.py {plan,install,uninstall} … --execute --json`；`ssh '… adb shell pm list packages[ -3]'`、`ssh '… adb shell ls /data/data'`、`ssh '… adb uninstall <pkg>'`（重试路径） |
| 传包 | `device-ctl put`（`PITFALLS #800`：`ssh 'cat > f'` 会静默写 0 字节） |

## 5. 副作用清单

| 项 | 副作用 | 复原 |
| --- | --- | --- |
| 两条手势项 | 注入触摸（`uinput-touch hold-swipe`，会真的关掉一个窗 = 自建靶子）；可能唤醒屏幕（`ydotool mousemove`）；日志里落 `windows-*.txt` / `fullscreen-*.txt` / `frames/*.png` | 收尾 `kill` 自己记的 pid（`/tmp/elden-gaf-<id>/pid`），并 `rm -rf` 该目录 |
| `back-swipe-fullscreen` | 起一个自建全屏窗 | 收尾关掉；`--restore` 只重启自建靶子；**用户 mpv 全程只读** |
| `apk-roundtrip` | 在 droidloom cell 内真装再真卸一个 ≤8 MiB 小包；平板 `/tmp/apk-install/<apk>` 落一份副本 | 卸载即清；副本收尾 `rm -f`（`--keep-apk` 保留） |
| 全部 | 日志目录 `out/gesture-apk-flows/<ts>/` | 保留（证据），不进 `.gitignore` 之外的地方 |

`--dry-run`（默认）不连设备、不建日志目录、不取锁 —— 自检 B1 直接断言这两点（不建目录 + 桩调用计数不变）。

## 6. 复现自检

```console
$ bash scripts/gesture-apk-flows.sh --selftest
[selftest] A0-extract PASS (8 个判据函数)
… （A 判据层 / B 流程层 / C 变异测试）
[selftest] G-MUT7-fs-errormask-whitelist-off PASS 判据改坏 ⇒ 夹具变红（关掉裸状态行的「已知状态词」白名单 …）
== gesture-apk-flows selftest 101/101 PASS ==
$ echo $?
0
```

连跑 3 次结果一致（无随机性、不依赖网络/设备）；`shellcheck -S warning` 对三个脚本均 0 告警。

## 7. 台账影响

- T36a / T36b / T51 从「需真人/目视」改为**有机判入口**（`scripts/gesture-apk-flows.sh --go …`），余项文案应改成「跑 `--go <项>`，看退出码与 `out/gesture-apk-flows/<ts>/`」。
- 待办（本轮不做，缺的是能力不是代码）：
  1. OSK/cell 内窗口的可见性探针（`#753` 同源），用于闭合 T36a 的「OSK 当时展开」与 T51 的 GUI 面；
  2. 上机串跑三项并把结果并到 `reports/device-regression-*.md` 的同一形状里。

## 12. 新增 `back-swipe-config`（T36c 配置/映射层，2026-12-01 上机 PASS）

口径出处 = `archive/20261219-reports-old/t36-lisgd-automation-eval-20261201.md` §2 路线 B。**只证配置层**（`transform → 物理边/方向档 → 回调`），
**不证**「phoc 把触摸投给谁、窗口真的关不关」——后者在部署实例层不可注入（deployed lisgd 按名字绑物理触摸屏）。

### 12.1 机制

设备侧探针 = `scripts/lisgd-swipe-config-probe.sh`（`device-ctl put` 到 `/tmp/elden-gaf-probe.sh` 后由 `sh` 跑，POSIX sh）：

1. `uinput-touch hold-swipe` 建一个虚拟触摸屏并在 `attach_ms` 窗口里等；
2. 从 `/proc/bus/input/devices` 现读 `elden-virtual-touch` 的 `eventN`（不写死节点）；
3. 起**测试用 lisgd**（就是部署中那份 `lisgd-edge-swipe`）绑到该节点：
   `ELDEN_TOUCH_NODE=<虚拟节点> ELDEN_TRANSFORM=<tr> ELDEN_BACK_CMD_L/R=<探针>`；
4. 探针回调各写一行日志 ⇒ 回报 `PROBE tr=<t> phase=<n> lisgd=ok L=<n> R=<n> geom=…`（每 phase 计数归零）；
5. 收尾只按自己的 pid 文件 `TERM` 测试 lisgd（绝不 `pkill -f`）。

宿主侧判据（纯函数，离线可测）：`swipe_config_plan` 生成期望、`swipe_probe_verdict` 比对。

| 期望形状 | 含义 |
|---|---|
| `1 0` | 正控：该 transform 下的**视觉左缘向内滑** ⇒ L 回调必须触发、R 必须不触发 |
| `0 0` | 阴性对照：设备真机上那条边在这个 transform 下**既不是左缘也不是右缘** ⇒ 两侧都必须静默 |
| `0 1` | 阴性对照的强形态：那条边恰好是**右缘**（transform=270 时物理 B）⇒ 反向回调必须触发 |

### 12.2 上机结果（设备 transform=90，基准边 = 物理 B）

```
transform=0   phase1 geom=B(952,3032→952,2632) want=0/0 got=0/0   phase2 geom=L(8,1520→408,1520) want=1/0 got=1/0
transform=90  phase1 geom=B                     want=1/0 got=1/0
transform=180 phase1 geom=B                     want=0/0 got=0/0   phase2 geom=R(1896,1520→1496,1520) want=1/0 got=1/0
transform=270 phase1 geom=B                     want=0/1 got=0/1   phase2 geom=T(952,8→952,408) want=1/0 got=1/0
[PASS] back-swipe-config  7 个 phase 全过        （单次 ~50 s，out/gesture-apk-flows/20261201-131301/）
```

### 12.3 判别力（三层）

1. **离线变异**（`--selftest` 135/135，其中 `G-MUT8/9/10`）：改坏 `swipe_probe_verdict` 的「该静默」或「该触发」分支、
   或让 `swipe_config_plan` 的阴性对照恒期望触发 ⇒ 夹具必须变红。
2. **上机阴性对照①**（几何改坏）：`GESTURE_APK_FLOWS_EDGE_X=500` 把起点移出边缘带 ⇒ 7 个 phase 里 **5 个变红**（正控全红）。
3. **上机阴性对照②**（transform 换位）：同一段物理 B 边，在 0/180 下必须**零触发**、在 270 下必须**只触发右回调**——
   即「换 transform 后原边不触发」，且反向边仍然有效（这条把「lisgd 根本没起来」这种假阴性也挡住：
   同一次运行里的正控必须绿）。

### 12.4 开关与副作用

- 默认 **SKIP**：必须 `GESTURE_APK_FLOWS_TEST_LISGD=1`（本项会另起一只 lisgd 并投 **7 次真实触摸**，
  合成器也会收到这些触摸——沿面板边向内滑，可能被前台应用看到；跑前先确认设备没人在用）。
- 校准旋钮：`GESTURE_APK_FLOWS_LISGD_ATTACH_MS`(5000) / `_LISGD_STEPS`(20) / `_LISGD_TIMEOUT`(180) / `_EDGE_X`(8) / `_SWIPE_IN`(400)。
- **不改** `back-swipe-osk` / `back-swipe-fullscreen` 的 SKIP 口径（它们是部署层，已判定不可注入）。

### 12.5 本轮抓到的真缺陷：设备侧测试 lisgd 留孤儿（PITFALLS #804）

- **现象**：链路打通后半小时现查 `ps -eo pid,args | grep '[l]isgd'` 看到 **4 个** lisgd —— 部署实例 1 组 + **3 个孤儿**
  （`ppid=1`，绑着早已消失的 `event9`，回调是 `/tmp/elden-gaf-probe/probe-*.sh`）。
  时间戳对得上最早的几次手工试验：那时外层 `scripts/device-ctl ssh` 用默认 `S_TIMEOUT=10`，命令被 10 s 超时杀掉，
  设备侧探针的 `trap … EXIT` 没机会跑。
- **修法**（三层，缺一层都还会漏）：
  1. 每个 phase 的测试 lisgd 套 `setsid timeout -k 2 <PHASE_TTL> …`——`setsid` 让它自成进程组，`timeout` 给硬 TTL
     （`attach_ms/1000 + 25` s 现算，不写死）；本脚本被 SIGKILL 时这一层仍会收掉 supervisor；
  2. 收尾按**进程组**杀：`kill -TERM -- -<组长pid>` → 轮询 `kill -0 -- -<pid>` 3 s → 仍在就 `kill -KILL -- -<pid>` → 核实组消失；
  3. 设备侧回报 `cleanup=ok|failed`，宿主侧把 `failed` 判 **FAIL** 并给清理命令（不是「回调数对了就算过」）。
- **为什么不能只靠 `timeout`**：本机实测 GNU `timeout` **不会**把它收到的 TERM 转发给子进程
  （`timeout -k 2 30 sleep 88` 被 TERM 后 `sleep 88` 仍在）⇒ 必须按组杀。
- **验证（做过）**：`device-ctl ssh "timeout -k 1 -s KILL 4 sh /tmp/elden-gaf-probe.sh …"` ⇒ t+2 s 有残留、**t+45 s 只剩部署实例**。
- 自检加 `B17`（桩回 `cleanup=failed` ⇒ 必须判红），`--selftest` **135 → 137**。
