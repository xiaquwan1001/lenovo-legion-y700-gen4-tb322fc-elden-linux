# 分栏键盘 D5/D6 上机实验 — r117 lane A（2026-12-16，设备写）

> 授权：用户 2026-12-16「允许上机测试，派子代理实验」。计划 = `.pi/plans/2026-12-16-r117.md` lane A。
> 输入 = `reports/stevia-split-kbd-d5d6-r116-20261216.md`、`patches-userland/stevia-split-kbd-r116-20261216/`（0003/0004/门脚本/README）。
> 设备锁 = `scripts/device-lock.sh -w 3600` 整 turn 持锁（holder pid 2664830，19:22:40 取锁 → 19:44:13 释放；释放后锁被 lane B 持有）。
> 写面仅白名单：`patches-userland/stevia-split-kbd-r117-20261216/**`、`out/stevia-d5d6-device-r117-20261216/**`、本报告、`reports/artifacts/stevia-r117-20261216/**`、`reports/artifacts/r117/STEVIA-D5D6-DEVICE/receipt.md`、`scripts/device-ctl`（仅 D6 补丁）。不 commit/push。

## 0 结论

| 项 | 判词 | 一句话 |
|---|---|---|
| **D5** hint 只画、不做长按候选（真机） | **PASS** | 0003 落到 r117 源树 → aarch64 `ninja` rc=0 → 备份 v3 `fc67b798…a439` → 部署新件 `8b13616a…19ab` + 重启 `mobi.phosh.OSK` → 布局菜单选 `英语（美国）(Split)`：**长按 q 无候选弹窗**（只有键预览 `q`）、**长按 e 候选只剩 `è é ê ë ē`（无 `3`）**、hint `1..0` 仍画在 q 行、逐键 `q e u i o` ⇒ `abqeuio`、横屏几何与 v3 一致（u=53 / pitch 58 / 中央留白 ≈419 logical）。 |
| **D6** 竖屏 Transform 0 标定 + 逐键回放（真机） | **PASS** | 0004 应用到 `scripts/device-ctl`（`--selftest` **100/100 PASS**）→ 旋到 `wlr-randr --transform normal`（实读 `Transform: normal` = t=0）→ TouchPoints 三点标定残差 **2.5 / 3.8 / 3.8 px**（<20）→ 竖屏分栏 5 点逐键回放（`q`+左空格+左`v`+右空格+右`v`）⇒ **`abq v v`**（与 r116 计划逐字一致）→ 中线 tap 无输入、越界 rc=2。**附加发现并修**：`wlr-randr` 对 NORMAL 打印 `normal`，旧 `printf %d` 也把 `flipped*` 静默变 0 ⇒ 0005 增量（只归一 `normal`，`flipped` 原样保留、实机 rc=1 不注入）。 |
| **收尾设备健康** | **PASS** | 在役 stevia = D5 新件 `8b13616a…19ab`（可回滚）；`systemctl --failed`=0、phoc=1、stevia=1、OSK active、greetd active；内核 vk212、`boot_id bccdb0eb…` 不变；朝向恢复 `Transform: 90`、布局回 `英语（美国）`、TouchPoints=false、靶子已关。 |

## 1 上机计划落地顺序（照 lane A 表）

| 步 | 动作 | 读数/证据 |
|---|---|---|
| 0 | 主机侧构建（等锁前完成） | 源树复制 `~/elden-cache/wt/stevia-rebase-20261202` → `out/.../work/stevia-src`；`git apply 0003` rc=0；`check-split-kbd-hint.py --selftest` PASS（15 NEG 全红、旧布局臂 10 FAIL）；`check-split-kbd-geometry.py --selftest` PASS（`u=53 half=285 gap=419 (41.4%)`）；`meson setup` + `ninja -j24` rc=0（唯一 warning = 基线既有 `pos-input-surface.c:1011` 未用函数；`pos-osk-key.c`/`pos-osk-widget.c` 0 warning）；件 sha `8b13616a04ace09d6a803a8e05c21097f11e45b4254874a202df092a3a7319ab`（2 304 944 B）`logs/01,02,03` |
| 1 | 取整 turn 锁 | `out/.../hold-device-lock.sh`（setsid 后台持锁；`--status` = BUSY，holder pid 2664830）`logs/lock-holder.log` |
| 2 | 上机前只读现态 + 备份 | 在役 `fc67b798…a439`（=v3）；divert/hold 在位；failed=0；OSK active；`Transform: 90 / Scale 3`；主机备份 `backup/phosh-osk-stevia.v3-fc67b798`（get 两侧 sha 一致）+ 设备 `/root/bak-stevia-pre-d5-r117-20261216` `logs/04,05` |
| 3 | 部署 + 重启会话 | `device-ctl put ... --mode 755` → `install -m755 /usr/bin/phosh-osk-stevia`（sha 复核一致）→ `systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK`（rc=0、active、新 pid 93145、failed=0）。**最小重启入口 = OSK 用户单元**（与 v3 部署同机制；不比要重启整会话 greetd，会话/终端窗口保持）`logs/05` |
| 4 | D5 真机验证 | 见 §2 `logs/06` + 截图 03–08 |
| 5 | D6 补丁 + 真机标定/回放 | 见 §3 `logs/07,08,09,10` + 截图 09–14 |
| 6 | 收尾复原 + 健康 | 见 §4 `logs/11` + 截图 15 |

**回滚条件与执行**：任一阶段黑屏/会话起不来/OSK 起不来 ⇒ `patches-userland/stevia-split-kbd-r117-20261216/rollback-d5.sh`（换回 `fc67b798…a439` + 重启 OSK + 核健康）；D6 脚本回滚 = `git checkout -- scripts/device-ctl`。**本轮未触发回滚**（全阶段通过）。

## 2 D5 真机读数（2026-12-16 19:24–19:31，横屏 Transform 90）

靶子 = `/usr/local/bin/elden-osk-flow-target --entry --app-id d5r117 --text ab --purpose normal --completion never`。

| 判据 | 命令/读数 | 证据 | 结论 |
|---|---|---|---|
| 选 `English (US) (Split)` | 点菜单键逻辑(150,591) → 菜单（截图 03）→ 点第 2 项逻辑(260,340) → 分栏布局出现（截图 04） | `03-layout-menu.png`、`04-split-selected.png` | ✅ |
| 布局项在竖屏也选中 | 竖屏菜单 `14-portrait-menu.png` 显示 `英语（美国）(Split)` 单选项被选中（橙点） | `14-portrait-menu.png` | ✅ |
| **长按 q 弹窗为空** | `uinput-touch long-press 1233 2925 3000`（q 逻辑 (38,411)）→ 截图只有键预览气泡 `q`，**无候选列表**；抬起后 `TEXT=3 abq` | `05-longpress-q.png`、`logs/06` | ✅（`symbols=[]` 语义） |
| **对照：长按 e 只剩变音** | `long-press 1233 2576 3000`（e 逻辑 (154,411)）→ 弹窗 5 项 `è é ê ë ē`，**无数字 `3`**；抬起不输入（`TEXT` 仍 `abq`） | `06-longpress-e.png`、`logs/06` | ✅ |
| hint `1` 仍画在 q 键 | 截图 04/05/06/08：q 行 10 键右上角 hint = `1 2 3 4 5 6 7 8 9 0`（e 仍显 `3`，u=7 i=8 o=9） | `04/08` 截图 | ✅ |
| 输入 q/e/u/i/o 正常 | 清靶 `--text ab` → `device-ctl tap` 逻辑 (38,411)(154,411)(800,411)(858,411)(916,411) → `TEXT=7 abqeuio` | `08-clean-replay-qeuio.png`、`logs/06` | ✅ |
| 几何不回退 | 静态门 `u=53 half=285 gap=419 (41.4%)` PASS；设备帧像素量测：4 行键 fill 高 146 px、q 行 pitch 174 px（=58 logical = u53+g5）、左簇盒 12..297、右簇 716..1001 → 中央留白 ≈419 logical | `10-geometry-from-screenshots.log` | ✅ |

> 说明：D5 变更只动 `PosOskKey:hint` + `us-split.json` q 行对象式；设备帧与 v3 基线几何逐项一致。

## 3 D6 补丁 + 竖屏标定与逐键回放

### 3.1 脚本改动（`scripts/device-ctl`）

| 改动 | 内容 | 校验 |
|---|---|---|
| r116 `0004` | `touch_native()` 四支（0/90/180/270）+ 逻辑尺寸随 transform；`--selftest` +5 项 | `git apply --check` rc=0；应用后 `--selftest` **100/100 PASS**（含 t0/t90/t180/t270 换算 + 竖屏越界）`logs/07` |
| r117 `0005`（新增增量） | **实机发现**：`wlr-randr` 对 NORMAL 打印 `normal`（不是 `0`），而 `display_geom()` 旧 `printf "%d"` 靠 awk 字符串转 0「碰巧」接受 `normal`，同时把 `flipped*` 也静默转 0（与注释「FLIPPED_* 不猜直接报 1」矛盾）。改：`if (t=="normal") t=0` + `printf "%d %d %s %s"` ⇒ 只归一 normal，`flipped` 原样保留被 `touch_native()` 拒绝 | 实机 `--transform flipped` ⇒ `tap 100 300` rc=1「当前 t=flipped」不注入；复原 normal；`--selftest` 仍 100/100；0005 在 r116 ctlcheck 副本上 apply 后与当前 `scripts/device-ctl` 逐字节一致 |
| 改前留档 | 改前 `scripts/device-ctl` 相对 HEAD 无 diff（sha `28f8efc0…a3a6`）；完整 D6 diff（45+/13−，含 0004+0005）落 `out/.../logs/12-device-ctl-full-d6.diff` 与 `patches-userland/stevia-split-kbd-r117-20261216/device-ctl-full-d6.diff`；改后 sha `a58ac7cfdd2cd0cf5fff4748c104a7d7550497b5f831c51d78b1533b15c98e62` | `logs/00-device-ctl-pre-d6-diff.note` |

### 3.2 竖屏实读与标定

- `wlr-randr --output DSI-1 --transform 0` → `invalid transform: 0`；实际用 `--transform normal`，回读 **`Transform: normal, Scale: 3.000000`**（grim 帧 1904×3042）。
- TouchPoints 三点（`scripts/touch-calib.sh --run`，`DEVICE_LOCK_HELD=1` 嵌套于本轮锁，结束复原 `TouchPoints=false`）：

| 注入面板原生 (X,Y) | 期望 grim 中心（t=0: px=lx·3=X） | 实测色块中心 | 残差 |
|---|---|---|---|
| (50, 50) | (50, 50) | (47.5, 47.5) | 2.5 px |
| (550, 60) | (550, 60) | (548.5, 56.5) | 3.8 px |
| (60, 400) | (60, 400) | (56.5, 398.5)※ | 3.8 px |

※ 第三帧长按落在终端窗口触发粘贴菜单/终端布局切换，整帧差分不再干净；改用 TouchPoints 蓝色色块像素 bbox 直接量测（`p60-400-a.png`）。三点残差均 ≤4 px（<20 阈值；与 r78 t=270 实测 ≤6 px 同量级）⇒ t=0 公式真机成立。

### 3.3 竖屏逐键回放（`device-ctl tap` 逻辑坐标，t=0 真机实算原生）

前置：`wlrctl toplevel focus python3` 置前靶子 → tap 输入框逻辑(315,375) 起 OSK → 竖屏 split（`12-portrait-target-osk.png`，靶子 `ab`）。

| 键 | 逻辑 (lx,ly) | 换算原生 (px,py) | 结果 |
|---|---|---|---|
| `q` | (32, 814) | (96, 2442) | 输入 q |
| 左 `空格` | (212, 970) | (636, 2910) | 输入空格 |
| 左 `v` | (240, 918) | (720, 2754) | 输入 v |
| 右 `空格` | (422, 970) | (1266, 2910) | 输入空格 |
| 右 `v` | (394, 918) | (1182, 2754) | 输入 v |

`elden-osk-flow-target --dump --app-id d5r117`：`TEXT_BASE=ab` → **`TEXT=7<TAB>abq v v`**（与 r116 期望逐字一致；截图 `13-portrait-replay-result.png`）。**PASS**。

阴性对照：
- 中线 tap 逻辑 (317,918)（两簇中缝）⇒ `TEXT` 仍 `abq v v`（无输入；journal 记 `pos_osk_widget_key_press: assertion 'key != NULL' failed`，符合「命中空区」）。
- 越界 tap 逻辑 (700,200)（竖屏逻辑宽 634.67）⇒ rc=2「越界」、未注入。
- `Transform: flipped` ⇒ `tap 100 300` rc=1（不注入），复原 normal。

竖屏几何量测（`13` 帧）：4 行键 fill 高 132 px（键盒 u=48 logical）、pitch 156 px（=52 logical = u48+g4）、左簇盒 x=8..264、右簇 370.7..626.7、a 行错落 12 logical — 与 v3 竖屏分栏几何一致。

## 4 收尾设备健康（2026-12-16 19:43:44 +08:00）

| 项 | 读数 |
|---|---|
| 在役 stevia | `/usr/bin/phosh-osk-stevia` sha256 `8b13616a04ace09d6a803a8e05c21097f11e45b4254874a202df092a3a7319ab`（= D5 新件；2 304 944 B） |
| divert / hold | `elden-stevia-059-override` → `.dpkg-dist` 在位；`apt-mark hold phosh-osk-stevia` 在位 |
| 服务 | `systemctl --failed`=0；`mobi.phosh.OSK` active；greetd active；phoc=1；phosh-osk-stevi=1（pid 93145，19:23:31 起） |
| 内核 / boot | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212）；`boot_id bccdb0eb-d21c-4931-b810-6a37ce1d40da`（均未变） |
| 显示 / 输入复原 | `Transform: 90`、`Scale: 3`；布局选回 `英语（美国）`；`TouchPoints=false`；实验靶子已关（`wlrctl toplevel list` 仅终端） |
| journal warning | 仅 3 条非致命：2 条 `impl_Get*`（a11y-dump 探测） + 1 条 `key != NULL`（中线阴性 tap） |

回滚命令（如后续需要回到 v3 `fc67b798…a439`）：

```sh
scripts/device-lock.sh -w 3600 bash patches-userland/stevia-split-kbd-r117-20261216/rollback-d5.sh
# 或手工：device-ctl put out/stevia-d5d6-device-r117-20261216/backup/phosh-osk-stevia.v3-fc67b798 /tmp/x --mode 755
#         device-ctl ssh 'install -m755 /tmp/x /usr/bin/phosh-osk-stevia; systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK'
# D6 脚本：git checkout -- scripts/device-ctl
```

## 5 未做 / 归人

- **物理按键/插拔/断电**：全程未做（任务边界）；本轮无需（重启会话用 `systemctl --user restart mobi.phosh.OSK` 最小入口）。
- **真手指复核**：本轮用 `uinput-touch` 注入触摸 + 截图/靶子 dump 判据；「手指落点手感/视觉」归人（可选）。
- **其它 transform 真机实测**：t=180 未做真机点按（仅离线 selftest 与公式）；`flipped*` 已证拒绝（rc=1）。
- 未改 TASKS/versions/INDEX/其他 lane 报告；未 commit/push。

## 6 产物与复现

- 补丁/部署记录/回滚：`patches-userland/stevia-split-kbd-r117-20261216/{README.md,0005-*.patch,device-ctl-full-d6.diff,rollback-d5.sh}`
- 原始日志：`out/stevia-d5d6-device-r117-20261216/logs/00..12-*.log`
- 截图：`out/stevia-d5d6-device-r117-20261216/screenshots/01..15-*.png`
- 标定帧：`out/stevia-d5d6-device-r117-20261216/touchcalib-portrait/`
- 新件/备份：`out/.../phosh-osk-stevia.d5-r117`、`out/.../backup/phosh-osk-stevia.v3-fc67b798`
- 索引：`reports/artifacts/stevia-r117-20261216/README.md`；回执：`reports/artifacts/r117/STEVIA-D5D6-DEVICE/receipt.md`
- 复现命令：见 `patches-userland/stevia-split-kbd-r117-20261216/README.md`「复现」节 + 本报告 §2/§3 表内命令。
