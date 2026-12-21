# phosh 手势量化主机侧备料 + phoc 交叉编 + T28 P2 决策材料 — 2026-11-29

> **lane 类型**：lane F（主机侧）。**未碰设备**（零 ssh、零 fastboot、零注入）；
> **未投递**任何 MR/issue；未改 `TASKS/`、`INDEX.md` 与任何既有 report/patch 目录。
> **写入面** = 本文件 + `scripts/phosh-gesture-metrics.sh`（新）+
> `patches-userland/phoc-gesture-20261129/`（新，3 文件）+ `build/phoc-baseline-20261129`（git worktree，验证树）+
> `out/phoc-cross-{baseline,gesture}-20261129/`（构建产物）。
> **输入**：`TASKS/NEXT.md` §4.0a T28/T29/T33/T35/T36、`TASKS/dim/D13.md`、
> `archive/20261219-reports-old/phosh-gestures-assessment-20261128.md`（下称 **A**）、
> `archive/20261219-reports-old/phosh-u1-u6-drafts-20261129.md`（下称 **U**）、
> `archive/20261219-reports-old/phosh-ime-popup-research-20261128.md`（下称 **IME**）、
> `archive/20261219-reports-old/gesture-animation-feasibility-20261128.md`（下称 **ANIM**）、
> `patches/upstream/phosh-u{3,4,6}-*-20261129/README.md`、`scripts/build-phoc-cross.sh`、`rootfs/sysroot-trixie.pkgs`。
> 构建槽位：`build-slot take y700-elden:phoc-cross --jobs 6`（id `113044-1218482-y700-elden_phoc-cross`），收尾已 drop（§5）。

---

## 0. 一页结论

| 任务 | 结论 | 判据 |
|---|---|---|
| **① U3/U4/U6a 量化工具化** | **完成主机侧可算一半**：16 条源码常量全部落到 `文件:行号`（§2.1），并算出 1904×3040 下 scale∈{1,2,3} 的预期像素值（§2.2）；**实测侧**交给只读采集脚本 `scripts/phosh-gesture-metrics.sh`（15 个实测键 + 常量速查 + `--json`，桩测试通过）。设备未碰 ⇒ 每条的「实测」栏要么引用 2026-11-27 `device-probe.log` 既有取证、要么标 **BLOCKED（等设备窗）** | §2.3 差异表 |
| **② phoc 交叉编** | **基线 PASS**：pristine 0.46.0（worktree @ `bee85fd`，已 diff 验证 == tarball）交叉编成功，aarch64 / max GLIBC **2.38** ≤ 2.41 / NEEDED 16 条 sysroot 全有缺失 0 / 体积 671 KB（在机件 527 KB stripped，同量级）；并在其上验证 **U3/U4 补丁包**（插桩 + 上游 !828 原样回移）`--fuzz=0` 干净 + 重编 PASS | §3（逐条数字） |
| **③ T28 P2 决策** | **决策：开写（P2，主机侧可独立推进，不占设备窗）**；最小可行形状 = 5 个动点 + 1 个测试用例，全部落在上游 main 线（本仓验证树 `build/phoc-mr-20261128` = v0.59.0-9 已复核 popup 零实现）；**依赖更正：popup 协议 XML 由 phoc 自带（`protocols/input-method-unstable-v2.xml`），不依赖 wayland-protocols 包版本**（sysroot 的 1.44 只有 v1，与本项无关） | §4 |

---

## 1. 源码在哪（任务先问项）

| 树 | 位置 | 身份 |
|---|---|---|
| phoc 0.46.0（设备在版） | `/tmp/ph046/phoc-0.46.0`（tarball 副本）+ `build/phoc046-edge-swipe`（git 树，`bee85fd baseline` + `791b562 edge-swipe`） | 本轮新建 **`build/phoc-baseline-20261129`**（worktree @ `bee85fd`），`diff -r` 对 tarball **零差异**（excl `.git/subprojects/build*`） |
| phosh 0.46.0 | `/tmp/ph046/phosh-0.46.0` | `meson.build:2 version: '0.46.0'` |
| phoc 上游 main（!829 同代） | `build/phoc-mr-20261128`（git，`v0.59.0-9-g4931414`，origin = gitlab.gnome.org/World/Phosh/phoc） | T28 决策的验证树（§4） |

**不需要新 clone**：全部问题都能在上述树回答；`build/phoc-src-20261129` 未建（无 clone 发生）。

## 2. 任务①：源码常量 → 预期像素值 + 采集脚本

### 2.1 源码常量表（全部 `文件:行号` 逐字核实，2026-11-29 本 lane/scout 双读）

**phosh 0.46.0**

| 常量 | 位置 | 逐字原文 | 单位 |
|---|---|---|---|
| `PHOSH_HOME_BAR_HEIGHT` | `src/home.h:16` | `#define PHOSH_HOME_BAR_HEIGHT 15` | 逻辑 px（= U6a 的「可拖区只有 15 px」代码事实） |
| `PHOSH_HOME_DRAG_THRESHOLD` | `src/home.c:31`（用法 `:730`） | `#define PHOSH_HOME_DRAG_THRESHOLD 0.3` | 屏高比例（0..1，喂 layer-shell drag threshold） |
| `PHOSH_TOP_BAR_HEIGHT` | `src/top-panel.h:16` | `#define PHOSH_TOP_BAR_HEIGHT 32` | 逻辑 px |
| 顶栏把手 | `src/top-panel.c:151-170` `update_drag_handle()` | `handle = configured_height − PHOSH_TOP_BAR_HEIGHT; handle -= phosh_settings_get_drag_handle_offset(...)` | 运行时算，非用户键 |
| revealer 时长 | `src/revealer.c:157,194` | `0, G_MAXUINT, 400,` / `self->transition_duration = 400;` | ms（字面量，无 define） |
| app-grid deck 时长 | `src/app-grid.c:781,783` | `hdy_deck_set_transition_duration(..., 0)` → `..., 200);` | ms |

**phoc 0.46.0**

| 常量 | 位置 | 逐字原文 | 单位 |
|---|---|---|---|
| 窗口淡入 | `src/view.c:28`（easing `:1305-1307`） | `#define PHOC_ANIM_DURATION_WINDOW_FADE 150` + `PHOC_EASING_EASE_OUT_QUAD` | ms；**auto-maximize 窗口被门掉**（`view.c:1299-1301`） |
| swipe 捕获窗 | `src/gesture-swipe.c:21` | `#define CAPTURE_THRESHOLD_MS 150` | ms |
| **拖拽接受阈值** | `src/layer-shell-effects.c:22`（判定 `:1489`） | `#define DRAG_ACCEPT_THRESHOLD_DISTANCE 16` | 逻辑 px ⇒ **未补偿 jump_px 的下界** |
| 拖拽拒绝阈值 | `src/layer-shell-effects.c:23`（`:1482`） | `#define DRAG_REJECT_THRESHOLD_DISTANCE 24` | 逻辑 px |
| slide 动画 | `src/layer-shell-effects.c:24` | `#define SLIDE_ANIM_DURATION_MS 300` | ms |
| fling 最小速度 | `src/layer-shell-effects.c:25`（`:1646`） | `#define FLING_V_MIN 1500` | 逻辑 px/s |
| 协议 threshold 夹取 | `src/layer-shell-effects.c:211-227` | `MIN(threshold,1.0)/MAX(threshold,0.0)`；命中判定 `:1525-1561` `max_distance = ABS(folded−unfolded); threshold = max_distance*current.threshold` | 比例 |
| 接受即跳变的机制 | `accept_drag` `:1278+` | `margin = drag_surface->drag.start_margin ± off_y; ... *target = margin;`（int 量化） | jump 来源（ANIM/U3 已定性） |
| shield/cursor 附带 | `src/output-shield.c:21` / `src/cursor.c:36` | `PHOC_ANIM_DURATION_SHIELD_MS 250` / `PHOC_ANIM_DURATION_SUGGEST_STATE_CHANGE 200` | ms |
| 动画框架 | `src/anim/`（`timed-animation.c:297-299` duration 默认 **0**；`phoc-anim-enums.h:31+` 全 easing 枚举） | — | 调用点自给时长（150/200/250/300） |

**设备侧 lisgd 配置**（`packaging/elden-userland/files/usr/local/bin/lisgd-edge-swipe` + `services.tsv:45`）：`-t 60`（px）、`-m 800`（ms）、`-r 45`（度，`ELDEN_SWIPE_LENIENCY` 默认 45）、`-w/-h` 从 DRM modes 读（1904×3040）、手势表 = 左 `DU DLUR LR ULDR` / 右 `DU UD URDL RL DRUL`（45° 档全覆盖，`ELDEN_SWIPE_EDGES` 默认 LR）。

### 2.2 预期像素值表（1904×3040；⚠ Scale 假设的更正）

> **更正**：任务写作「Scale=3.0」，但设备取证是 `org.gnome.desktop.interface scaling-factor = uint32 0`（= **phoc 自动**；A §1.3-D / `device-probe.log`）。**实际 scale 真值未证实**（U §7 R2）——这正是 U4 要采的第一手数。故下表给 scale ∈ {1,2,3} 三档；脚本 `WLR_RANDR_SCALE` 键负责把真值采回来。若设备自动选了 3.0，则读「scale=3」列。
> 换算：**逻辑 px = 设备 px ÷ scale**；源码常量均以逻辑 px 计。

| 量 | 源码常量 | scale=1（设备 px） | scale=2 | scale=3 |
|---|---|---|---|---|
| home bar 可拖区高（U6a 代码事实） | 15 逻辑 px | 15 | 30 | 45 |
| 上滑回桌面判定距离 | 0.3×3040 | 912 | 912（比例不变） | 912 |
| 顶栏高 | 32 逻辑 px | 32 | 64 | 96 |
| **U3 jump_px 下界**（未补偿） | 16 逻辑 px | **≥16** | **≥32** | **≥48** |
| U3 错向拒绝 | 24 逻辑 px | 24 | 48 | 72 |
| U4 step_px（应用侧 margin 量化步长） | int 量化 | 1 设备 px/步 | 2 | 3 |
| fling 判定线 | 1500 逻辑 px/s | 1500 | 3000 | 4500 |

时间量（与 scale 无关）：淡入 150 ms、swipe 捕获 150 ms、slide 300 ms、shield 250 ms、suggest 200 ms、revealer 400 ms、deck 200 ms、lisgd timeout 800 ms。

### 2.3 实测侧：`scripts/phosh-gesture-metrics.sh`（新，只读）

- **形态**：POSIX sh（项目规则），设备侧 `scp → /tmp → sh` 执行；`--json` 追加单行 JSON；`sh -n` 过。
- **只读纪律**：全部命令 = `dpkg -l` / `gsettings get` / `cat /sys/class/drm/*/modes` / 遍历 `/proc/*/cmdline` 找 lisgd / `systemctl is-active` / 可选 `wlr-randr`。零写、零注入、零服务操作。
- **采集键（15 个）**：PHOC_VERSION、PHOSH_VERSION、WLROOTS_VERSION、PANEL_{MODE,WIDTH_PX,HEIGHT_PX,REFRESH_HZ,MODE_FILE}、WLR_RANDR_SCALE、GS_*（8 个 gsettings 键，含 `wm.keybindings close` 是否含 XF86Back）、LISGD_CMDLINE、LISGD_SERVICE；尾部附 §2.1/§2.2 常量速查注释块。
- **桩测试（本机，2026-11-29）**：伪造 `gsettings`/`dpkg` 于 `PATH` 前端跑通，15 键全出、JSON 单行合法；面板检测在本机（无 3040 模式）正确回落 `UNKNOWN`。**设备上未跑**（本轮禁碰设备）——首跑即设备窗第一件事。

### 2.4 预期 / 实测差异表（U3/U4/U6a 三件的正账）

| 量 | 预期（源码） | 实测 | 差异判定 |
|---|---|---|---|
| U3 `jump_px` | ≥16 逻辑 px（未补偿；!828 后 ≈0） | **BLOCKED**：需设备窗（补丁包已备，§3.2；测量程序 = `G_MESSAGES_DEBUG=phoc-layer-shell-effects` 抓 `phoc_draggable_layer_surface_drag_update` 行序列，判定式见补丁包 BUILD.md） | 文案占位符继续挂着（U §0 U3 行），**不发** |
| U4 `step_px` | 应用侧 ≡1 逻辑 px/步（若恒定 ⇒ by design 嫌疑高） | **BLOCKED**：需设备窗 + `WLR_RANDR_SCALE` 真值（脚本已备键） | 同上，U4 排最后 |
| U6a 单手够不到顶部 | 顶栏可拖区 32 逻辑 px、home bar 15 逻辑 px（代码事实已核） | **BLOCKED**：用户一次目视（T36 同窗）；用户 2026-11-28 已裁「手势正常」⇒ 无本机诉求则 U6a 继续压着 | U §6 门结论不变：等上游动 #385 再贴 |
| （旁证）`auto-maximize` | 上游默认 true | 2026-11-27 实测 **false**（A §1.3-A） | 设备偏离上游默认 ⇒ phoc 150 ms 淡入在本机**不被门掉**（`view.c:1299-1301` 门的另一分支），这条预期/实测差已有账 |
| （旁证）`enable-animations` | true（动效总闸开） | 2026-11-27 实测 true | 无差异 |

## 3. 任务②：phoc 交叉编（基线 + U3/U4 补丁包）

### 3.1 基线（不改源码）— **四条判据全过**

树 = `build/phoc-baseline-20261129`（worktree @ `bee85fd` == pristine 0.46.0，diff 验证）；命令 = `scripts/build-phoc-cross.sh`（sysroot = `out/sysroot-trixie-arm64`，chown 已是当前用户，未改脚本未装任何系统包）。

| 判据 | 结果 | 证据 |
|---|---|---|
| 产物 aarch64 | ✅ | `file`：`ELF 64-bit LSB pie executable, ARM aarch64 ... dynamically linked, interpreter /lib/ld-linux-aarch64.so.1` |
| max GLIBC ≤ 2.41 | ✅ **2.38** | 脚本自检输出 `--- max GLIBC: GLIBC_2.38`（`out/phoc-cross-baseline-20261129/meta.txt`） |
| NEEDED 对照 sysroot 缺失 0 | ✅ 16/16 | `libwlroots-0.18.so` 在列；逐条 `find out/sysroot-trixie-arm64/usr/lib/aarch64-linux-gnu -name $lib` 全命中；且脚本判「NEEDED 与 chroot 版（`out/phoc-046-edge-swipe-arm64-20261128/phoc`）一致」 |
| 体积与在机件同量级 | ✅ | 本件 **671,304 B**（未 strip）；在机原件 `out/phoc-deploy-20261128/phoc-dist-0.46.0-1.orig.arm64` = **527,408 B**（stripped）；chroot 版 678,832 B、20261128 cross 版 672,432 B —— 同量级 |

产物：`out/phoc-cross-baseline-20261129/phoc`（sha256 `6d6ddde3…`，meta.txt 在同目录）。

### 3.2 U3/U4 候选补丁包 `patches-userland/phoc-gesture-20261129/`（新）

| 文件 | 内容 |
|---|---|
| `0001-layer-shell-effects-Log-drag-offsets-per-update.patch` | 本 lane 新写：`phoc_draggable_layer_surface_drag_update()` 每次 update 打一条 `g_debug`（off/pending_accept/pending_reject/state）。**零行为变化**，`G_MESSAGES_DEBUG=phoc-layer-shell-effects` 即得 jump_px/step_px 时序 |
| `0002-layer-shell-effects-Compensate-for-offset-when-accepting-drag.patch` | **上游 !828 diff 正文逐字回移**（guidog，head `3e432b38`，milestone 0.60.0，Closes work_items/374）：接受时记 `accept_off_{x,y}`，后续 `accept_drag(off − accept_off)` ⇒ 表面从接受点起跟手，消除 ≥16 逻辑 px 的接受跳变 |
| `BUILD.md` | 应用/交叉编/安装（divert+hold，引 `patches/phoc-046-edge-swipe-20261128/BUILD.md` §3–§4）/设备窗测量程序（U3 before/after + U4 差分判定式）/验收门 |

验证（2026-11-29 本 lane 实测）：

- **dry-run**：对 pristine `/tmp/ph046/phoc-0.46.0` 逐条与序列（1→2）`patch -p1 --dry-run --fuzz=0` 全 CLEAN；
- **重编**：两补丁打入 `build/phoc-baseline-20261129` 后重跑交叉编 → **PASS**（`out/phoc-cross-gesture-20261129/phoc`，sha256 `0b31b242…`，max GLIBC 2.38，NEEDED 与 chroot 版一致，671,304 B）。中途一次失败（`pending_accept` 在 0.46 是 `int` 而非 main 的 `double`，`-Werror=format`）已修（`%d`），是 0.46↔main API 差异的实测样本，已记入 BUILD.md 无需另立项。

**边界**：本包仅供一次设备窗上下机与量化；**不是投递件**（U3 结论 = 只能在 !828 下补数据，U §6 门结论未变）。

## 4. 任务③：T28 P2 决策材料 — phoc `zwp_input_popup_surface_v2` 最小可行形状

### 4.1 决策：**开写**（P2；条件与时机见下）

依据（全部本轮或既有取证，可复核）：
1. **缺口真实且无人在做**：上游 main（本仓 `build/phoc-mr-20261128` = `v0.59.0-9`，!829 同代）`grep -rn new_popup_surface src/` = **0 命中**（本轮复核）；`src/input-method-relay.c:226` 仍是 `/* TODO: pass intent, display popup size */`；phoc **#77** open 自 **2019-09-20、0 notes**（U §3 第 1 条：7 年零动作，2026-11-29 API 现查）——「无人在做」这条现在是 7 年粒度的硬事实。
2. **协议与库都现成**：`zwp_input_popup_surface_v2` 的 XML **phoc 自带**（`protocols/input-method-unstable-v2.xml`，本仓树内 12 处 popup 引用；协议原文要求「合成器应把 popup 放在活跃输入区附近，IM 活跃时必须可见」）；wlroots 0.18（设备在版）与 0.20（上游 main）的 `wlr_input_method_v2.h` 均已提供 `new_popup_surface` 信号与 `wlr_input_popup_surface_v2_send_text_input_rectangle()`（sysroot 头文件 `usr/include/wlroots-0.18/wlr/types/wlr_input_method_v2.h:55,61,129` 逐行核过）。
3. **有参照实现**：sway `sway/input/text_input.c:126-204,506-592`、Hyprland `InputMethodPopup.cpp`（IME §1.6）。
4. **对本栈是储备不是当日 blocker**（IME §0：G1 的正解是 stevia !343 / kimpanel 桥）⇒ 所以排 **P2**，不挤占 U 系列设备窗；但**主机侧可完全独立推进**（不需要设备），建议时机 = **!829/协议层（wayland-devel 线）有结论后立即开写**，或与 **#302**（OSK 提层，同函数族）合并成一个系列。

### 4.2 若开写：最小文件/函数清单（上游 main 线，逐点可验收）

| # | 文件 | 动点 |
|---|---|---|
| 1 | `src/input-method-relay.{c,h}` | relay 结构体加 popup 列表 + 3 个 listener：`new_popup_surface`（构 `PhocInputPopup`）、popup surface `commit`（重算位置）、`destroy`（摘链）。同文件把 `:226` 的 TODO 一半兑现 |
| 2 | 新文件 `src/input-popup.{c,h}`（仿 sway `text_input.c:126-204` 的 `constrain_popup()`） | 位置计算：`text_input->input->current.cursor_rectangle`（IME 已核 phoc 现在不取它）+ 表面 geometry → 输出坐标 → 夹在输出可用区内；暴露「可见 ⇔ IM active」 |
| 3 | `src/input-method-relay.c` | 发送 `wlr_input_popup_surface_v2_send_text_input_rectangle()`（wlroots 0.18/0.20 均有；同时回应 #153 的 cursor rect 缺口） |
| 4 | `src/render.c` | OVERLAY 之后渲染 popup（IME §4 已把「popup 在 OVERLAY 之后」写成设计约束；与 #302 的提层决策解耦） |
| 5 | `src/output.c` | `phoc_output_for_each_surface` 纳入 popup：frame callback / damage |
| 测试 | `tests/test-input-method-relay.c` | 上游 main 树**已有**该文件（本仓 `build/phoc-mr-20261128/tests/`，57 行，含 keyboard-grab 用例）；仿其形状扩一个 popup 用例：建 IM → `new_popup_surface` → 断言 map/位置/`text_input_rectangle` 收到 → IM deactivate 后 popup 不可见 |

**依赖（更正后的准确口径）**：① phoc 自带 `protocols/input-method-unstable-v2.xml` —— **不引入 wayland-protocols 版本要求**（sysroot 的 wayland-protocols 1.44 只含 input-method **v1**，与本项目无关；别在 MR 里写错依赖）；② wlroots ≥ 0.18（0.18/0.20 API 同形，`send_text_input_rectangle` 两代都有）；③ 目标基线 = 上游 main（0.59+），**不做 0.46 backport**（设备收益走发行版升级，本机已有 kimpanel 桥兜底）。

**测试方式**：`meson setup -Dtests=true`（upstream main 默认含 tests）+ `meson test`；CI = 上游 pipeline（参照我们 !829 经验：`check-format`（uncrustify）与 `check-commit-log`（`Signed-off-by`）先自查）。

**风险（含任务点名的 #77 事实）**：
- **#77 自 2019-09-20 open、0 notes** ⇒ 无维护者投入信号；MR 可能长期无人 review（对策：正文按 I2「guidog 要短」口径 + 开头 AI 披露 + 逐条可复现；投递仍按 §7 逐次放行）；
- **与 #302 耦合**：popup 放 OVERLAY 之后 ≠ OSK 提层修好；两件必须分开叙述（IME §4 闸门 3）；
- **不能声称修 fcitx5 候选窗**（G1 因果：fcitx5 waylandim 不消费 popup；IME §3.3）——MR 口径 = 「协议完整性 + 与 sway/Hyprland 对齐 + 关 #77」；
- **锁屏/layer popup 冲突未实测**（IME V5）：用 `tests/test-layer-shell.c` 类 harness 绕行 + 正文写明设计约束。

## 5. 纪律自检 / 槽位 / 未闭环

- **槽位**：`build-slot take y700-elden:phoc-cross --jobs 6`（11:30，id `113044-1218482-y700-elden_phoc-cross`）→ 本节收尾 `build-slot drop` 并 `build-slot list` 复核不在列。
- **设备**：零接触（无 ssh/fastboot/注入；`phosh-gesture-metrics.sh` 未在设备上执行，桩测试在主机）。
- **外发**：零（无 MR/issue/邮件动作）。
- **未闭环（诚实边界）**：
  1. U3/U4/U6a 的「实测」半边仍 **BLOCKED 等一次设备窗**（本 lane 只把工具与判据备齐；测量程序在补丁包 BUILD.md）；
  2. 设备实际 scale 真值未证实（U4-R2；脚本 `WLR_RANDR_SCALE` 键首跑即取）；
  3. 任务「Scale=3.0」假设与设备取证 `scaling-factor=0`（自动）冲突，本报告按三档 scale 给预期（§2.2），不预设 3.0；
  4. T28 决策 = lane 建议，**开写启动时机与投递**仍归父代理/用户（§7 逐次放行不变）。

## 6. 复现命令（主机侧，全部已跑过）

```sh
cd /home/xuqianhui/y700-elden
# ① 基线树与恒等
git -C build/phoc046-edge-swipe worktree add build/phoc-baseline-20261129 bee85fd
diff -r --exclude=.git --exclude=bc-old --exclude=bc-t47 --exclude=build-cross* --exclude=subprojects \
  /tmp/ph046/phoc-0.46.0 build/phoc-baseline-20261129
# ② 基线交叉编（判据在输出里）
OUT=$PWD/out/phoc-cross-baseline-20261129 \
  bash scripts/build-phoc-cross.sh $PWD/build/phoc-baseline-20261129 build-cross-baseline
# ③ 补丁 dry-run + 重编
cd build/phoc-baseline-20261129
for p in ../../patches-userland/phoc-gesture-20261129/000[12]-*.patch; do patch -p1 --dry-run --fuzz=0 < $p; done
# ④ popup 零实现复核（T28）
grep -rn new_popup_surface build/phoc-mr-20261128/src/          # → 0 命中
grep -n "input_popup" out/sysroot-trixie-arm64/usr/include/wlroots-0.18/wlr/types/wlr_input_method_v2.h
# ⑤ 采集脚本桩测
PATH=/tmp/pgm-stub/bin:$PATH sh scripts/phosh-gesture-metrics.sh --json
```
