# stevia !350 重做分支（split 双拇指布局）真机设备测试报告 — 2026-12-26

- 任务：`t-20261226-969362`（device test: stevia!350 rework split layout；设备互斥锁 `device:1`）。
- 被测件：本地分支 `/tmp/stevia-rework-2626` `mr350-rework` = `e2b95db` + `1e2295d`（regular layout + spacer/spring；
  无派生类）。构建件 `/tmp/svbuild/_b3/src/phosh-osk-stevia`（2026-12-26 10:00，aarch64 交叉；
  sha256 `42acc13bd20643d5f5c94ae127582cd183171fb79e05a450c8afc2eeb59a3ff4`，2 307 728 B）。
  （源构建/单测读数见 `phosh/stevia/stevia-350/reports/stevia-350-rework-20261226.md`：meson test 14/14 Ok / 0 warning。）
- 设备：TB322FC（`device-ctl who`：在线 Linux 槽 `_b`；内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；
  boot_id `9adb4b17-0f29-4d36-93df-cac1f387c57f`；横屏 `Transform: 270 / Scale: 3.199219` ⇒ 逻辑 950.23×595.15）。
- 时间窗：2026-12-26 11:22:19–11:34:20 +08:00（租约 `taskboard claim --ttl 4h`，UTC 03:22:19 取得）。
- 证据目录：`phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/`
  （`bin/` 被测件、`backup/` 测前在役件、`screenshots/01..15`、`logs/01..06`、`device-scripts/r350-state.sh`、
  `scripts/measure_geometry.py`、`SHA256SUMS`）。
- 未做上游外发（无 push / 无 MR 改 / 无评论）；未改待发命令与草稿。未写 boot/GPT/分区/固件；未 fastboot/kexec/EDL；
  未在设备编译。

## 0 结论（数字）

| 项 | 状态 | 读数（命令 / 证据） |
|---|---|---|
| 新件上机 + 起 OSK | **已上机** | `put` → `install -m755` → `systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK`：rc=0，`active`，MainPID **27987**，sha=`42acc13b…ff4`，`ps -eo comm \| grep -cx phosh-osk-stevi`=1，`systemctl --failed`=0（`logs/02-deploy.log`） |
| `(Split)` 布局条目出现并可选 | **已上机** | OSK 菜单键（逻辑 150,543）→ 菜单 6 项含 `English (US)`、`English (US) (Split)`、Terminal、Emoji、Word completion、Keyboard Settings；点第 2 项（逻辑 225,342）→ split 生效（`screenshots/06-layout-menu.png`、`07-split-selected.png`） |
| 横屏 split 几何 / 双 thumb / 双 space / 功能键 | **已上机** | 4 行、行距 **55.95 logical**、键距 **55.9 logical**（=950.23/17）；左簇贴左（1.9..275.7）、右簇贴右（672.0..946.8）；中央 spring **1267 px = 396.0 logical（41.7% 逻辑宽）**；row1 两簇各内缩 **0.5u（27.9）**；row3 两 space 各 **2u（106.9）** 且以 spring 对称；shift/backspace 各 1.5u、enter 2u、123/menu 各 1u（`logs/03-geometry.log`） |
| 点击按键流 | **已上机** | 9 键 q,w,y,p,左space,右space,v,m,`.`：`TEXT_BASE=ab` → `TEXT=11 abqwyp  vm.`（逐字一致；`logs/04-input-flows.log`、`screenshots/08-tapflow-result.png`） |
| 功能键 | **已上机** | shift+a → `…vm.A`；backspace → `…vm.`（−1 字符）；shift+z → `…vm.Z`；123→符号层（截图 10：1..5 左 / 6..0 右）→ 点 `1` → `…vm.Z1` → ABC 回层；enter 无换行无崩溃（`logs/04`、截图 `09/10/11`） |
| 滑动按键流 | **已上机** | 跨键 q→w 取消（无输入，`osk-features=['key-indicator']` 未开 KEY_DRAG，符合代码）；t→中央 spring 取消（无输入）；同键内 q 滑 dy=8 → 出 `q`（`TEXT=14 abqwyp  vm.Z1q`；`logs/04`） |
| 中央空档 tap（spacer 不可按） | **已上机** | 逻辑 (475,384)/(500,440)/(475,551) 三处 tap → 无输入；journal `critical`=0、`assertion`=0（旧实现 `g_return_val_if_fail(key != NULL)` 会 critical，新实现静默返回） |
| 进程/服务稳定 | **已上机** | 全程 PID 27987 未重启；`ps -eo comm \| grep -cx phosh-osk-stevi`=1；`failed`=0；`coredumps=0`；journal critical=0 / assertion=0；warning 共 3 条**全为基线** `Glycin running without sandbox`（2322 测前 / 27987 新件 / 41351 恢复后）（`logs/05`、`logs/06`、`screenshots/12`） |
| 恢复测前件 + 校验 | **已上机** | 恢复后 `/usr/bin/phosh-osk-stevia` sha=`13b74d18…c909`（=测前）、md5=`2697b288…`、size=992640；OSK `active` MainPID=41351；布局回常规 `English (US)`（截图 13）；靶子已关（toplevels 仅 `com.appshub.bettbox` = 测前）；`/tmp` 无残留；内核/boot_id/Transform 270/Scale 3.199219 不变（`logs/06-restore.log`） |
| 竖屏 split / 真手指观感 / 长按候选 / KEY_DRAG 开启 | **未上机** | 本轮仅横屏 transform 270、注入触摸；详见 §6 |

## 1 测前现态与备份（写设备前完成）

`logs/01-pre-state.log`：
- 在役 `/usr/bin/phosh-osk-stevia`：sha `13b74d18fac4bbea222f15818aafdfd3e4551ae9e222335d4828acac853fc909`，992 640 B，
  mtime 12-25 02:42；**不是包内原件**（`dpkg -V` 报 `??5?????? /usr/bin/phosh-osk-stevia`，包 md5sums 为
  `907f47ba…`，在役 md5 `2697b288…`；无 dpkg-divert、无 apt hold）。真·包原件在设备
  `/usr/local/src/phosh-osk-stevia.orig-0.59.0`（659 552 B，sha `23b83b5b…2e73`）。**本轮按「测试前在役件」为
  恢复基准**（与任务“恢复 stock/如初”一致，未动包原件）。
- 服务：`failed=0`、`osk_active=active`（MainPID 2322）、`greetd=active`、`phoc=1`、`stevia=1`；
  `input_sources=[('xkb','us')]`、`osk_features=['key-indicator']`；toplevels 仅 Bettbox；
  `/usr/local/bin/elden-osk-flow-target` 不在位、`uinput-touch` 在位。
- 初始画面为锁屏（截图 01）；`device-ctl unlock` 报 already unlocked，改用
  `device-ctl swipe 475 570 475 150 400` 上滑后桌面可见（截图 02）。
- 备份：主机 `backup/phosh-osk-stevia.pre-13b74d18` + 设备 `/root/bak-stevia-pre-r350-20261226`，两侧
  sha 均为 `13b74d18…c909`（`device-ctl get` 与 `cp -a` 后读回）。

## 2 部署（`logs/02-deploy.log`）

1. 被测件源码树 `/tmp/stevia-rework-2626` HEAD `1e2295deb271e39fea6b7b992ce114414aed5c5b`（父 `e2b95db`）；
   交叉构建物 `/tmp/svbuild/_b3/src/phosh-osk-stevia` sha `42acc13b…ff4`（`strings` 含
   `POS_OSK_KEY_USE_SPACER` / `us-split.json` / `%s (Split)` / `insert_xkb_split_layout`）。
2. 拷贝入证据 `bin/phosh-osk-stevia.r350-1e2295d` → `device-ctl put /tmp/stevia-r350 --mode 755` →
   `install -m755 /tmp/stevia-r350 /usr/bin/phosh-osk-stevia` → 读回 sha 一致 → 删 `/tmp/stevia-r350`。
3. `systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK` → rc=0，active，MainPID 27987。
4. 靶子件只放 `/tmp`（不写 `/usr/local`）：`put ... /tmp/elden-osk-flow-target --mode 755`，以用户 1001
   起 `--entry --app-id r350 --text ab --purpose normal --completion never --settle 2`（PID 28728）。

## 3 横屏几何读数（`logs/03-geometry.log`，测自 `screenshots/07-split-selected.png`）

帧 3040×1904、scale 3.199219、逻辑 950.23×595.15；`scripts/measure_geometry.py` 键 fill 段量测：

| 行 | 键（左簇 → 右簇） | 量测（逻辑） |
|---|---|---|
| row0 (y≈384) | q w e r t ❘ spring ❘ y u i o p | 左 1.9..275.7；右 672.0..946.8；**spring 1267 px=396.0（41.7%）**；键宽 50.9..51.3 fill（pitch 55.9） |
| row1 (y≈440) | a s d f g ❘ spring ❘ h j k l | 左 29.1..278.5（内缩 **0.5u=27.9**）；右 725.5..919.0（右留 0.5u）；spring 396.0 |
| row2 (y≈496) | shift ❘ z x c v ❘ spring ❘ b n m ❘ backspace | shift/backspace 各 78.8 fill（**1.5u**）；spring 396.0 |
| row3 (y≈552) | 123 menu `,` ❘ 左space ❘ spring ❘ 右space `.` enter | 左space 106.9 / 右space 107.2（各 **2u**，对称）；enter 2u；spring 396.0 |

- 行距 179 px=**55.95 logical**；键距 55.9=逻辑宽 950.23/17（JSON 声明 `"width": 17`）⇒ 纯 key-unit 网格；
  每行 4 行总高 ≈223.8 logical。双 space 键标签均为 `English (US) (Split)`。
- 对照旧 MR head 自述/r117 真机（53 logical 方键 + 5px gap，中央留白 419 logical / 41.4% @逻辑宽 1013）：
  中缝占比同量级（41.7%），但键宽随逻辑宽等比（无像素常量/无 portrait 特判，符合整改报告 §6 第 1 条）。

## 4 按键流（`logs/04-input-flows.log`）

- 点击流（9 键）：`ab` → `abqwyp  vm.`（左右簇 + 左右 space + `.` 全命中）。
- 功能键：shift `a` → `A`；backspace → 删 1 字符；shift `z` → `Z`；`123` → 符号层（截图 10）→ `1` → ABC 回层
  → `abqwyp  vm.Z1`；enter 无换行/无崩溃（COMMIT_COUNT=0）。
- 滑动：跨键 q→w 取消；t→spring 取消（locate_key=NULL）；同键内 q 滑 dy=8 仍出 q。
- 中央空档三处 tap：无输入；journal critical/assertion 0。
- 截图：`08-tapflow-result.png`、`09-shift-z.png`、`10-symbols-layer.png`、`11-after-symbols-abc.png`、
  `12-split-after-flows.png`。

## 5 恢复与收尾校验（`logs/06-restore.log`；11:34:14 +0800）

| 项 | 读回 | 对账 |
|---|---|---|
| `/usr/bin/phosh-osk-stevia` sha256 | `13b74d18fac4bbea222f15818aafdfd3e4551ae9e222335d4828acac853fc909` | = 测前 |
| md5 / size / mtime | `2697b288…` / 992 640 / 12-26 11:33（install） | = 测前内容 |
| 设备备份 `/root/bak-stevia-pre-r350-20261226` | sha `13b74d18…` | 保留作回滚路径；包原件 `orig-0.59.0` 未动 |
| OSK 服务 | `active` MainPID **41351**；`ps`=1（41351）；`failed`=0；`greetd` active；`phoc`=1 | 读回 |
| 布局 | tap entry 后 OSK Visible=true，截图 13 = 常规全宽 `English (US)` | split 选择未持久化（会话内语义） |
| 靶子/进程/临时件 | `kill 28728 28726` → targets-gone；`/tmp/elden-osk-flow-target`、`/tmp/r350-*`、state/ctl 已删；toplevels 仅 `com.appshub.bettbox` | = 测前 |
| 显示/输入设置 | Transform 270、Scale 3.199219；`input_sources=[('xkb','us')]`、`osk_features=['key-indicator']` | = 测前（未改） |
| journal | critical=0、assertion=0；warning=3（3 个 pid 各一条基线 Glycin sandbox） | 无新告警 |
| core / 内核 / boot_id | 0 个 core；内核 `7.4.0-rc6-debug-vk189-…`；boot_id `9adb4b17-…` | = 测前 |
| `dpkg -V phosh-osk-stevia` | `??5?????? /usr/bin/phosh-osk-stevia` | 与测前一致（在役件本就非包原件） |

**未复原（如实）**：屏幕初始为锁屏，解锁后保持桌面态；`loginctl lock-session` 返回
`Access denied … interactive authentication`（人工门，未绕过）。其余设备状态均回测前。

## 6 未证实 / 未上机 / 未解

1. **未上机**：竖屏（transform 0/90/180）split 几何与拇指可达性；真手指落点手感（本轮为 `uinput-touch`
   注入 + 截图/靶子读数，非人手指）。
2. **未上机**：长按字符候选弹窗（本轮未点长按；整改分支的 spacer 不进 `symbols` 仅由本地单测覆盖，见
   `stevia-350-rework-20261226.md` §4）。
3. **未上机**：`osk-features` 开启 `key-drag` 时的跨键滑动（当前设置 `['key-indicator']`，实测跨键取消符合代码）。
4. **未实现/未上机**：landscape 自动切换宽布局（设计问题未定，§5 第 1 问；本轮验证的是菜单显式选择）。
5. **未解**：设备测前在役 stevia 本身与包不一致（`dpkg -V` mismatch、无 divert/hold），属更早轮次遗留；
   本轮按原样恢复，未替其改回包原件。
6. **未证实**：真实 finger 下双拇指长时间输入的舒适度与 41.7% 中缝的实际可达性。
7. **未做**：上游外发、MR 描述/回帖、CI（按任务边界）。

## 7 零越界与锁

- 只写：本报告、本证据目录、`/tmp/t350.token`（600，内存读取后未打印）。未改待发脚本/草稿/其他主题目录；
  未 `git add/commit`（`git status` 仅新增本报告与 `phosh/stevia/reports/artifacts/` 下本子目录）。
- 运行期：`taskboard claim t-20261226-969362 --ttl 4h` 取得租约（UTC 03:22:19），等待期间（UTC 02:13–03:22）
  未接触设备；租约持有期间每次设备访问经 `device-ctl`（内部 `device-lock`）串行。
- 设备侧脚本 `r350-state.sh` 为 POSIX sh，`put` 到 `/tmp` 后 `sh` 执行；未用 `pgrep -x`；外部命令带 `timeout -k`。

## 8 证据清单 / 复现

- `logs/01-pre-state.log`、`02-deploy.log`、`03-geometry.log`、`04-input-flows.log`、`05-health-post-test.log`、
  `06-restore.log`；`screenshots/01..15-*.png`；`device-scripts/r350-state.sh`；`scripts/measure_geometry.py`；
  `bin/phosh-osk-stevia.r350-1e2295d`；`backup/phosh-osk-stevia.pre-13b74d18`；`SHA256SUMS`。
- 复现键位（逻辑坐标 = 帧像素/3.199219，见 `logs/03-geometry.log`）：
  `q(27,384) w(82,384) y(697,384) p(921,384) a(54,440) v(278,495) m(837,495) shift(41,495) backspace(907,495)
   spaceL(222,551) spaceR(725,551) .(809,551) enter(893,551) 123/menu(27/82,551) 菜单项(Split)(225,342)`。
- 回滚（如需回到测前在役件）：`device-ctl put backup/phosh-osk-stevia.pre-13b74d18 /tmp/stevia-restore --mode 755`
  → `device-ctl ssh 'install -m755 /tmp/stevia-restore /usr/bin/phosh-osk-stevia; systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK'`。
