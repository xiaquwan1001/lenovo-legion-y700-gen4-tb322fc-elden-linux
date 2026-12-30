# stevia !350 主题夹具草案：split 布局机判 + uinput-touch 多点升级（2026-12-26）

> 性质：**host-only 草案稿**。本轮未碰设备（无 ssh/adb/fastboot/device-ctl）、未改任何既有文件、
> 未 git commit/push。本文件只定义「将来要怎么写/怎么验」，不含任何新上机读数；所有“已具备”读数
> 均引自既有报告（`stevia-350-rework-device-20261226.md`、`human-device-batches-20261226.md` 批次 2）。
> **2026-12-27 用户指示**：T6/L4 真手指压力/手感/舒适度与当前交付无关，**不列为待办**；除非后续有外部明确需求。下文 T6/L4 仅为历史草案存档。
> **2026-12-28 增补（用户裁决 A2，单 t-20261227-9896f4）**：§7 T4 与 §11 第 4 条改按**逐键提交**契约
> （`q→w`=`qw`、`h→j`=`hj`、`q→w→e`=`qwe`、`q→spring`=`qwer`、`y→edge spacer`=`yuik` 等），
> 裁决来源 `phosh/stevia/reports/stevia-350-adjudication-options-20261227.md` §2.0/§2.3；不改 DUT。

> 状态词沿用仓库口径：**已具备 / 需补件 / 需设备窗口 / 仅 L4 人工**；凡未上机的结论不冒充已验证。

## 0. 结论（数字先行）

- 批次 2 的 4 项未上机里，**3 项做完夹具即可机判**：竖屏/各朝向 split 几何（T1）、全键命中矩阵（T2）、
  长按候选弹窗（T3）、`key-drag` 开启后跨键滑动（T4）；**1 项明确留 L4 人工抽检**：真手指压力/手感/
  拇指舒适度（T6），**不写进机判判据**。
- 夹具链 = `uinput-touch`（L1 软件注入，升级多点+脚本化）→ libinput → phoc → stevia → 观察面
  （grim 像素几何 + AT-SPI + 靶子文本读回 + journal）。与真手指走**同一条下游路径**，故可宣称
  “真手指**功能面**等效”，不可宣称“物理触控控制器/压力已验”。
- 三个缺件，均需补件（P0）：
  1. `uinput-touch` 目前**单 slot 硬编码**（`ABS_MT_SLOT=0` / `TRACKING_ID=1`），无并发触点、
     无脚本化轨迹、无法表达“按住 + 多步 move”；且默认 `VS_W=1904 VS_H=3042`（设备实际 3040，差 2 px）。
  2. **键盘几何→按键坐标**目前是手工填坐标（既有报告 §8 的 14 个逻辑坐标）；需按 `us-split.json`
     的 `width=17` 单位网格 + 截图量测 / AT-SPI extents 自动出表。
  3. **场景 DSL / runner** 目前分散：`ux-capture.sh` 只认 `touch tap|swipe`，无 `long-press` / `down-move-up`
     / 几何断言 / 长按候选 / 恢复读回编排。
- 设备窗口：**P0 需 1 个设备窗口（约 90–120 分钟）**，覆盖部署升级件 + T0/T1/T2/T3/T4 + 恢复；
  **P1 需 1 个设备窗口（约 45–60 分钟）**做四点标定回归 / AT-SPI 探针 / 多点碰撞；P2 基本纯 host + 可选。
- 一个必须先纠正的朝向口径：设备面板原生 1904×3040（竖），基线 `Transform: 270`（横）。
  按 `device-ctl touch_native` 的尺寸分支，**Transform 0/180 是竖屏（逻辑 595.15×950.23），
  Transform 90 与 270 一样是横屏（逻辑 950.23×595.15，朝向相反）**。批次 2 写的“竖屏（0/90/180）”
  实际是“0/90/180 三个朝向都要测，其中 90° 仍是横屏”。夹具按每个 transform 的**实际逻辑盒**断言，
  不假设 90° 是竖屏（见 §3/§7 T1）。
- 逐字复算 `us-split.json` 单位网格（与既有横屏读数吻合，残差 ≈0.03u）：**4 行、`width=17`、
  中央 spring 恒 7u（=41.18% 逻辑宽）= 左域 5u + 右域 5u**；行1 两端各 0.5u 缩进；双 space 各 2u 对称；
  shift/backspace 各 1.5u、enter 2u、123/menu 各 1u。完整键位表见 §4.1。

## 1. 范围 / 非目标 / 分层

**纳入（本夹具覆盖）**
- split 布局（`English (US) (Split)`，rework 件）在 Transform 0/90/180/270 的几何断言与可见性。
- 全键命中矩阵（默认层所有键 + shift/backspace/123/enter/双 space/逗号/句点，逐键文本读回）。
- 长按字符候选弹窗：弹窗 bbox（像素） + 候选字形（AT-SPI 或 OCR） + 选中后插入字符（靶子文本）。
- `key-drag` 开启后的按住+多步 move 跨键行为；关闭时（基线）对照。
- 对应的阴性对照（空白点 tap / 未按住拖动 / 错误朝向坐标）。
- 标定与几何来源的自动化（`device-ctl touch_native` 公式 + phoc `TouchPoints` D-Bus 三点复核）。

**非目标（不得在本夹具里悄悄扩）**
- landscape 自动切宽布局（设计问题未定，属产品决策，见既有整改报告 §5 第 1 问）。
- 候选词条（word completion）/ 符号层全矩阵（本草案只要求默认层全键，符号层抽检；见 §7 T2）。
- 物理触控控制器/压力/接触面积/掌拒、拇指舒适度、主观手感（**L4 人工**）。
- 上游外发、MR 评论、CI。

**分层口径（对齐 `fixture-test-platform-plan-20261226.md` §1）**

| 项 | 层 | 说明 |
|---|---|---|
| 触摸注入（uinput） | L1 | 旁路物理触屏控制器，下游 libinput→phoc→GTK→stevia 全链真实 |
| 像素几何/弹窗 bbox | 观察面（像素） | grim 帧 + 宿主 python3/PIL/numpy |
| 键位/候选语义 | 观察面（语义） | AT-SPI extents/name + 靶子文本读回 + 可选 OCR |
| 真手指压力/手感/舒适度 | **不列为待办** | 2026-12-27 用户指示划出；除非后续外部明确需求 |

## 2. 被测件与恢复基线（每次运行重新采集，不沿用旧读数）

- 被测件（固定）：rework 候选 sha256 `42acc13bd20643d5f5c94ae127582cd183171fb79e05a450c8afc2eeb59a3ff4`
  （`1e2295d` = `e2b95db` + split 提交；证据 `phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/bin/phosh-osk-stevia.r350-1e2295d`）。
- 恢复基线 = **测前在役件** sha256 `13b74d18fac4bbea222f15818aafdfd3e4551ae9e222335d4828acac853fc909`
  （设备备份 `/root/bak-stevia-pre-r350-20261226`；宿主备份同证据目录 `backup/phosh-osk-stevia.pre-13b74d18`）。
  注意：该在役件本身与包原件不一致（`dpkg -V` 既有 `??5??????`，无 divert/hold），按原样恢复，不替其改包原件。
- 测前基线（必须现采并落盘，期望值供比对）：
  - `wlr-randr`：`DSI-1` 1904×3040、`Transform: 270`、`Scale: 3.199219`（逻辑 950.23×595.15）。
  - OSK：`mobi.phosh.OSK` active、`ps -eo comm | grep -cx phosh-osk-stevi`=1、`failed=0`。
  - `gsettings get mobi.phosh.osk osk-features` = `['key-indicator']`；
    `gsettings get org.gnome.desktop.input-sources sources` = `[('xkb', 'us')]`；
    记录 `org.gnome.desktop.a11y.applications screen-keyboard-enabled` 原值。
  - phoc `DebugControl TouchPoints` 原值（应 `false`）。
  - toplevels 仅基线（`com.appshub.bettbox`）；`/tmp` 无残留；journal critical=0/assertion=0、
    warning 基线 3 条 `Glycin running without sandbox`。
- 设备锁：全部设备访问经 `device/scripts/device-lock.sh` / `device-ctl`；同一时刻单任务持锁；
  设备侧脚本 POSIX sh、`put /tmp` 再 `sh`；进程判 `ps -eo comm | grep -cx`（禁 `pgrep -x`）。
- 已知人工门：`loginctl lock-session` 返回 `Access denied ... interactive authentication`（不绕过、不依赖）；
  解锁用 `device-ctl unlock` 或 `device-ctl swipe ...`（既有报告记录）。

## 3. 坐标口径与标定（唯一真源，三层不混用）

| 坐标系 | 定义 | 用途 / 换算 |
|---|---|---|
| 逻辑坐标 | wlr 逻辑布局；`wlr-randr` mode/transform/scale 决定，`logical = png_px / scale` | 场景/断言/几何表统一口径；`device-ctl tap/swipe` 入参 |
| 截图 PNG 坐标 | grim 帧（当前朝向的 buffer：横屏 3040×1904、竖屏 1904×3040；RGBA） | 像素几何量测、bbox 断言；`logical = png / scale` |
| 面板原生坐标 | 注入器 `uinput-touch` 的 px 参数（0..mode_w / 0..mode_h，当前 1904×3040） | 只由 `device-ctl touch_native`（逻辑→原生）产生，夹具不手算 |

**唯一换算实现 = `device/scripts/device-ctl` 的 `touch_native()`**（既有报告 r78 E5 三点实测 + r116 D6 补公式）：

| transform | 逻辑盒 LW×LH | 原生 px,py（`lx,ly` 逻辑） |
|---|---|---|
| 0 | `mw/s × mh/s`（竖 595.15×950.23） | `px=lx·s, py=ly·s` |
| 90 | `mh/s × mw/s`（横 950.23×595.15） | `px=ly·s, py=mh−lx·s` |
| 180 | `mw/s × mh/s`（竖 595.15×950.23） | `px=mw−lx·s, py=mh−ly·s` |
| 270 | `mh/s × mw/s`（横 950.23×595.15） | `px=mw−ly·s, py=lx·s` |

- 仅 270 支有真机三点实测（残差 ≤6 px）；0/90/180 是公式推导（r116 D6 补）。**本夹具把“0/90/180
  各做一次真机三点标定”列为 P1 强制项**，不再只信公式。
- 标定手段（复用既有 `device/scripts/touch-calib.sh`）：
  1. `busctl --user set-property mobi.phosh.Phoc.DebugControl /mobi/phosh/Phoc/DebugControl mobi.phosh.Phoc.DebugControl TouchPoints b true`；
  2. `uinput-touch` 在注入坐标 `long-press X Y ~4000ms` 保持按下，同时 grim 连拍；差分取 60×60 色块中心 = 物理落点；
  3. ≥3 个不共线点拟合/验证：阳性残差阈值 `< 20 px`、镜像阴性 `> 1000 px`、判别比 `> 100×`；
  4. 结束 `TouchPoints b false` 复原；读数落盘。
- 标定回归闸：`bash device/scripts/touch-calib.sh --selftest`（离线，须保持 PASS）；P1 扩展为
  `--selftest-orient {0,90,180,270}` 与多点色块（N 个 slot → N 个 60×60 色块）。
- `uinput-touch` 的 `VS_W/VS_H` **必须等于 `wlr-randr` 的当前 mode 尺寸**（由 `touch_native` 输出一并给出
  `mode_w mode_h`，既有 `device-ctl` 已传 `VS_W=$vw VS_H=$vh`）；升级后去掉 3042 默认值或要求必传，
  避免竖屏/横屏切换时残留 2 px 误差。

## 4. 键盘几何模型与按键坐标自动获取

### 4.1 单位网格真源（由 `us-split.json` 声明 `width: 17` + common keys 机械导出）

记 `u = 逻辑宽 / 17`（横屏 950.23/17 ≈ 55.90 logical；竖屏 595.15/17 ≈ 35.01 logical）。
每行 4 行，**每行中央均为 7u 可展开 spacer（spring）**，左域 5u + 右域 5u：

| 行 | 左簇（单位区间） | spring | 右簇（单位区间） |
|---|---|---|---|
| row0 | `q[0,1] w[1,2] e[2,3] r[3,4] t[4,5]` | `[5,12]` | `y[12,13] u[13,14] i[14,15] o[15,16] p[16,17]` |
| row1 | spacer0.5`[0,.5]` `a[.5,1.5] s[1.5,2.5] d[2.5,3.5] f[3.5,4.5] g[4.5,5.5]` | `[5.5,12.5]` | `h[12.5,13.5] j[13.5,14.5] k[14.5,15.5] l[15.5,16.5]` spacer0.5`[16.5,17]` |
| row2 | `shift[0,1.5] z[1.5,2.5] x[2.5,3.5] c[3.5,4.5] v[4.5,5.5]` | `[5.5,12.5]` | `b[12.5,13.5] n[13.5,14.5] m[14.5,15.5] backspace[15.5,17]` |
| row3 | `123[0,1] menu[1,2] ,[2,3] spaceL[3,5]` | `[5,12]` | `spaceR[12,14] .[14,15] enter[15,17]` |

- 与既有横屏实测对账（`logs/03-geometry.log`）：q 中心 x=27（模板 27.95）、a=54（55.9）、shift=41（41.9）、
  v=278（279.5）、m=837（838.5）、backspace=907（908.1）、spaceR=725（726.6）、enter=893（894.4）——**残差 ≤2 logical**；
  因此几何表以模板生成、实测做校验，不靠手填。
- 行高/纵向几何：横屏行距 55.95 logical ≈ u；**竖屏行高不假设等于 u**，由截图/AT-SPI 现量（§4.2）。
- 各层（default/shift/symbols）键集合与符号表直接从 `us-split.json` 解析生成（不手抄），
  长按候选顺序 = `symbols` 列表顺序（`e=["e","è","é","ê","ë","ē"]` 等）。
- 该单位表是**期望值**；被测件若改布局/换布局文件，表由同一解析器重生成，测试不写死坐标数字。

### 4.2 按键坐标自动获取（两路，P0 主路 + P1 交叉验证）

- **主路（P0，布局截图几何）**：`stevia-geometry.py <frame.png> --scale S --transform T --layout us-split.json`
  1. 在 grim 帧下半屏（或整帧）按既有 `measure_geometry.py` 思路找 4 条键 fill 行带与每行键盒；
     **不要沿用绝对阈值常量（`LK=70` 是针对深色主题调试值）**：优先用「键盘出现前/后两帧差分」定位 OSK 区域，
     或灰度阈值改为按帧自适应+配置覆盖；判不过时直接 fail-with-sample，不静默出空表。
  2. 行键数校验：row0=10、row1=9（含左右 0.5u 空位不算键）、row2=9、row3=7；任何一行数不符 ⇒ FAIL。
  3. 每键 fill bbox → 中心逻辑坐标 `((x0+x1)/2/S, (y0+y1)/2/S)`；与 §4.1 模板比对：
     - **水平**：中心 x 与模板差 `≤ 0.20u`；簇边界（row0/2/3）左 `x≈0`（`≤0.25u`）、右 `x≈W`（`≥W−0.25u`）；
       row1 两端缩进 `0.5u ± 0.25u`；spring 实测宽度 `7u ± 0.25u` 且居中；双 space 宽 `2u ± 0.25u` 且关于 `W/2` 对称。
     - **纵向**：4 行 y 带互不重叠、行内键高一致（容差 ±15%）、行序自上而下与布局一致；
       行高由实测给出并记录（横屏期望 ≈u；竖屏只要求 `> 0` 且键盒完整显示）。
  4. 输出 `keymap.json`：`key_id -> {row, units[x0,x1], label, symbols[], logical_center{x,y}, logical_bbox}`，
     供后续 tap/move/断言消费。
- **交叉验证路（P1，AT-SPI extents）**：
  - 用 `phosh/ux/scripts/atspi-probe.py list --app phosh-osk-stevia --json`（现有 wrapper `atspi-probe.sh` 走设备锁）
    取键节点 `name/extents`。**待探（P1 设备窗口一次确认）**：stevia 的 layer-shell OSK 键是否在 AT-SPI 树里
    暴露 extents/name、extents 是否与逻辑坐标同空间（注意 `atspi-probe` 的 GetExtents(SCREEN) 与 wl 逻辑坐标
    可能有 scale/朝向差，需与截图几何对账）。
  - 若可用：`keymap.json` 增加 `a11y_center`，与截图中心差 `≤ 0.2u` 则 dual-source PASS；
    若不可用或为 0：记录 `SKIP（AT-SPI 未暴露键 extents）`，以 P0 截图几何为准，**不阻塞 P0**。
  - AT-SPI 名可用于长按候选节点与布局菜单项（`English (US) (Split)`）的定位；AT-SPI 动作（DoAction）
    不作为触摸等效的替代（既有 PITFALLS #755/#799：注入触摸到不了 layer-shell 键、GTK4 行点不动）。

### 4.3 菜单选中 split 布局的坐标来源

- 菜单键（row3 `menu`，单位 `[1,2]`，横屏逻辑约 (82,551)，既有报告用 (150,543) 是旧测量——以自动表为准）。
- 菜单项 `English (US) (Split)` 位置随朝向变化：优先 `atspi-probe.sh --grep 'English (US) (Split)'` 取 extents；
  否则用菜单帧截图 + OCR/几何模板取项中心（P1 落）；**禁止沿用横屏坐标去点竖屏菜单**（错误朝向阴性对照要抓这个）。

## 5. uinput-touch 升级需求（P0，改既有 `phosh/scripts/tools/uinput-touch.c`）

现状（已读源码）：单 `ABS_MT_SLOT=0`、固定 `TRACKING_ID=1`；`touch_move` 不改 slot；每次进程只做一个动作；
子命令 `tap/long-press/swipe/hold-swipe/hold-arc`；已有 `UI_SET_PROPBIT INPUT_PROP_DIRECT`、
`ABS_MT_SLOT/TRACKING_ID/POSITION_X/Y/ABS_X/Y` 与 `BTN_TOUCH/BTN_TOOL_FINGER`；
创建后等 400 ms、销毁前等 120 ms；默认 `SW=1904 SH=3042`（与真实 3040 差 2 px）。

**升级需求（逐条可判）**

| # | 需求 | 细节 / 验收 |
|---|---|---|
| U1 | 多 slot 协议 B | 支持 `ABS_MT_SLOT 0..9`；每 slot 独立 `ABS_MT_TRACKING_ID`（唯一、0..32767 递增，或按脚本指定）；down = 选 slot + tracking_id + X/Y；move = 选 slot + X/Y；up = 选 slot + tracking_id=-1。每次 slot 切换前先发 `ABS_MT_SLOT`。 |
| U2 | 并发触点与聚合键 | 多 slot 同时 active；`BTN_TOUCH` 在「任一触点活跃」为 1、全部抬起为 0；可发 `BTN_TOOL_DOUBLETAP`/`BTN_TOOL_TRIPLETAP`（或至少保证 libinput 识别为 N 个触点，见 U7）；`ABS_X/Y` 跟随主/最后 slot（单指兼容）。 |
| U3 | 可脚本化轨迹 | 新增 `uinput-touch script <file|->`：每行一条指令，`#` 注释/空行忽略；`down <id> <px> <py>`、`move <id> <px> <py>`、`up <id>`、`sleep <ms>`、`tap <px> <py>`（可选糖）、`drag <x1> <y1> <x2> <y2> <steps> <step_ms>`（可选糖）、可选 `syn`（默认每条指令后发 SYN_REPORT，批量可用 `--batch`）。坐标一律**面板原生 px**（由宿主经 `device-ctl touch_native` 换算，工具不认识 transform/scale/PX 逻辑）。 |
| U4 | 轨迹可控性 | `move` 严格按脚本顺序逐步发（每步最小间隔可配，默认 20 ms，与现有 swipe 一致）；支持按住保持（down 后 sleep）与多步 move（≥8 步）再 up；任意错误（slot 未 down 就 move/up、坐标越界、行语法错）报错退出，**且仍销毁 uinput 设备**（用 atexit/cleanup 或统一收尾路径）。 |
| U5 | 保持 `INPUT_PROP_DIRECT` | `UI_SET_PROPBIT INPUT_PROP_DIRECT` 不得丢（否则 phosh 不把 uinput 当触摸屏，OSK 不展开）；设备名保持 `elden-virtual-touch`、`BUS_VIRTUAL`、0x1/0x2 不变；`UI_DEV_CREATE` 后 400 ms、`UI_DEV_DESTROY` 前 120 ms 保留。 |
| U6 | 坐标尺寸显式化 | `VS_W/VS_H` 仍由 `device-ctl` 从 `wlr-randr` 现取（`touch_native` 输出 `mode_w mode_h`）；**去掉 3042 默认或改成不匹配就拒绝**；新增 `--dry-run`（只解析脚本/打印将发的事件序列，不开 `/dev/uinput`）供宿主离线自检。 |
| U7 | 可观测验证面 | ① `TouchPoints true` 下同时 active N 个 slot 应看到 N 个 60×60 色块（中心经 `touch_native` 校验）；② `libinput debug-events`（设备侧一次）应看到 N 个 tracking id；③ 单 slot 语义与现有 `tap/swipe/long-press/hold-*` 完全兼容（回归）。 |
| U8 | 向后兼容与构建 | 既有 5 个子命令行为不变（既有横屏读数可复现）；`uinput-touch-build.sh` 仍一键交叉编 aarch64 + `--host`；**修正构建产物路径不一致**（`uinput-touch-build.sh` 落在 `phosh/scripts/out/tools/`，而 `device-ctl --install-uinput` 读 `device/out/tools/uinput-touch` —— 现状两者不一致，P0 需二选一并统一，不能靠手工拷贝绕过）。 |

**为何“多点/脚本化”是批次 2 的硬需求**：key-drag 要「按住 + 多步 move + 释放」；阴性对照要「未按住只 move」；
长按/候选要精确 hold 时长；双拇指/两指并发碰撞需要 ≥2 slot。现有单发子命令都无法表达“同一设备会话内
down→多次 move→up 不中断”。

## 6. 场景 DSL 与 runner

### 6.1 DSL（文本行，`#` 注释；先全量校验再执行，坏 DSL 在 `--dry-run` 必红）

沿用 `ux-capture.sh` 的 `setup → baseline → action → settle/capture → assert → negative → restore` 风格，
新增 stevia 语义动词（键名解析为 `keymap.json` 的逻辑中心；坐标类动词一律逻辑坐标，由 `device-ctl` 换算）：

```
# 例：T3 长按候选（片段）
baseline-name t3-longpress
target-reset ""
frame pre-longpress
touch long-press e 900            # 键名或 X Y；时长 ms
sleep 0.3
frame popup-open
assert-popup visible key=e        # 帧差分 bbox + 屏幕内 + 非空
assert-popup-glyphs key=e         # a11y names 或 OCR（见 T3 口径）
touch tap-candidate e 1           # 点第 2 个候选（2 点=位置/bbox 推导或 a11y）
sleep 0.3
assert-text "è"                   # 插入字符 == symbols[1]
frame popup-closed
negative tap-center-spacer        # 空白点：不弹窗、不输入
assert-text "è"
assert-no-log critical assertion
restore-check
```

动词清单（最小集合）：
- 上下文：`target-reset [TEXT]`、`set-orientation T`（`wlr-randr --output DSI-1 --transform T`）、
  `select-layout split|regular`、`enable-keydrag on|off`（改 `osk-features` 并记原值）。
- 触摸：`touch tap KEY|X Y`、`touch long-press KEY|X Y [ms]`、`touch press KEY|X Y`、`touch move KEY|X Y`、
  `touch up [KEY]`、`touch drag KEY_A KEY_B [steps] [step_ms]`、`touch script <uinput脚本>`（原生坐标，由 runner 生成）。
- 观察：`frame NAME`、`sleep SECS`、`grab-a11y [--app phosh-osk-stevia]`、`assert-geometry [--orientation T]`、
  `assert-a11y NAME`、`assert-text EXACT`、`assert-exists / assert-not-exists KEY`、`assert-pid`、`assert-no-log critical assertion`。
- 阴性：`negative tap-center-spacer`、`negative move-without-down`、`negative wrong-orientation-tap KEY`。
- 收尾：`restore-check`（§8 全项读回；缺失任一项 ⇒ rc≠0）。

### 6.2 runner 落点（P0）

- 新脚本 `device/scripts/fixture/fixture-run.sh <scene> --tag N [--allow-input] [--dry-run]`：
  - 取得 `device-lock`；建证据目录 `phosh/stevia/reports/artifacts/stevia-350-fixture-<UTC>/`；
  - 解析度上复用/调用：`device/scripts/device-ctl`（tap/swipe/arc/grab/a11y/assert-color）、
    `phosh/ux/scripts/atspi-probe.sh`、`phosh/ux/scripts/ux-capture.sh diff`（或直接复用其 PIL diff 思路）、
    `device/scripts/touch-calib.sh`（标定回归）；
  - `--dry-run` 不连设备、打印将发命令；`--selftest` 用桩帧/桩几何跑通正/阴/恢复断言（纯 host）。
- 说明：**不把 stevia 专用逻辑塞进 `ux-capture.sh`**（它已 838 行且是通用 UX 采样）；runner 只依赖它做帧 diff。
  但 `ux-capture.sh` 的 `touch` 动词保持可用（可选 P1 加 `long-press`/`drag` 透传）。

## 7. 用例集（每条都带阳性判据 / 阴性对照 / 恢复读回）

> 通用前置（每条用例都跑）：设备锁 + `device-ctl who` 在线 Linux；`sha256sum /usr/bin/phosh-osk-stevia`
> 读回被测件 `42acc13b…`；OSK active pids=1；记录 §2 基线快照。通用收尾：§8 恢复读回全项。
> 帧间注入间隔遵守 `uinput-touch` 约束（创建 400 ms/销毁 120 ms ⇒ 两次注入之间 ≥1.0 s，`--min-gap`）。

### T0 标定与坐标自检（前置，每次设备窗口首跑）
- 步骤：对目标朝向 `T ∈ {0,90,180,270}` 依次：`touch-calib.sh` 三点（或四点）标定；`assert-geometry` 出 `keymap.json`。
- 阳性判据：阳性残差 `< 20 px`、镜像阴性 `> 1000 px`、判别比 `> 100×`；模板中心 vs 实测中心 `≤ 0.2u`；
  `keymap.json` 键数 = 35（默认层：10+9+9+7）。
- 阴性对照：① 用错误朝向（如横屏 270 公式去算当前 0°）的坐标注入 → 落点偏离 > 1u，几何/命中必红；
  ② `keymap.json` 用镜像/错位 1u 模板 → 断言必红（防“怎么都 PASS”）。
- 恢复：TouchPoints 回 false；`wlr-randr` 回 270；临时件清理。

### T1 split 几何断言（Transform 0/90/180 + 基线 270）
- 步骤：每个朝向：`device-ctl unlock`（或既有上滑）→ `select-layout split`（菜单坐标用当前朝向 a11y/几何；
  若菜单难定位，可先横屏选中再切朝向——但**切完朝向必须重新 `assert-geometry`**，不得沿用旧坐标）→ `grab` 整帧 →
  `assert-geometry --orientation T`。
- 阳性判据（每个朝向独立判）：
  - 逻辑盒与 `wlr-randr` 一致：`0/180` 竖 595.15×950.23；`90/270` 横 950.23×595.15（`png/scale` 核对）；
  - 检出 **4 行**，键数 10/9/9/7；**双簇可见**：左簇在左半屏、右簇在右半屏，中央 spring 实测宽 `7u ± 0.25u`；
  - **双 space 可见且可区分**：row3 两枚 2u 键对称分布（左右各一），中心关于 `W/2` 对称（差 `≤ 0.15u`）；
  - 水平单位表校验（§4.1）每键偏差 `≤ 0.20u`；row1 两端 0.5u 缩进在位；
  - **无裁切**：所有键 fill bbox 完全落在屏内（`x0≥0, x1≤W, y0≥0, y1≤H`，含 ≥0 安全余量），
    且完整显示（4 行都在屏内、不被屏幕底/边裁掉）；若被 dock/其他 surface 遮挡，用「键盘出现前后差分」检澄清；
  - **无重叠**：任意两键 bbox 不相交（允许既有 CSS 间距 ≥0）；行带 y 不交叠；行高一致（±15%）。
- 阴性对照：
  1. **空白点**：中央 spring 三点（`W/2` 上/中/下）、row1 两端 0.5u 空白区、行间 gap 点 tap → 无输入、无 critical；
  2. **错误朝向**：在 T 朝向下用另一朝向模板坐标点 `q`/space → 不产生期望字符（且几何断言对错模板必红）；
  3. **裁切对照（离线/合成）**：把已知框帧在宿主裁掉底部 1 行后跑 `assert-geometry` 必红（证明断言有判别力）。
- 恢复：每朝向跑完回 270；`osk-features` 未改；布局回 `English (US)`；参 §8。

### T2 全键命中矩阵
- 步骤：每个朝向（至少 0/180/270；90 与 270 同类可按时间预算选跑，**P0 默认四朝向都跑**）：
  1. 打开靶子（`/tmp/elden-osk-flow-target`，`--entry --app-id fixture --text "" --purpose normal --completion never`，
     仅放 `/tmp` 不写 `/usr/local`）或在普通文本输入框；`device-ctl unlock`、OSK 可见；
  2. 对默认层 **35 键**逐个：`target-reset`/记录当前文本 → tap 键中心（`keymap.json` 逻辑中心）→ 读回文本增量，
     断言等于期望：
     - 字符键（`q w e r t y u i o p a s d f g h j k l z x c v b n m , .`）各插入对应字符；
     - `spaceL`/`spaceR` 各插入一个空格；`shift`+`a` → `A`（再 tap `a` → `a`，验证不粘滞）；
     - `backspace`：先有 ≥1 字符时删 1 字符；
     - `123` → 切符号层（截图/几何或 a11y 断言层变化）→ 点 `1` 插入 `1` → `ABC` 回默认层（再点 `a` → `a`）；
     - `enter`：不崩溃、靶子按既有口径（`COMMIT_COUNT`/换行行为以首次实测记录；不把既有“无换行”硬编码成通用期望）；
  3. 矩阵逐项记 `key -> expected -> actual -> PASS/FAIL`，统计 N/N。
- 阳性判据：35/35 逐字一致（每朝向）；无 `critical`/`assertion`；OSK PID 全程不变、`ps ... grep -cx`=1；
  文本芯片串长度/内容与 `us-split.json` 派生期望表一致（不是手抄字符串）。
- 阴性对照：
  1. **空白点**：中央 spring、row1 边缘 0.5u、键间 gap、键盘上方非键区 → 文本零增量；
  2. **错误朝向坐标**：用 270 坐标表在 0° 下点 `q` → 文本增量 ≠ `q`（且期望序列必红）；
  3. **未按住拖动**（`uinput-touch script` 只发 move 不发 down）→ 文本零增量、无候选/无崩溃。
- 恢复：backspace/enter 不遗留状态；target 关闭并杀进程；布局回常规；参 §8。
- 时间预算：35 键 × 每键 ~1.2–1.6 s（含 min-gap）≈ 1–1.5 min/朝向；四朝向 + 层级切换 ≤ 10 min。

### T3 长按字符候选弹窗（bbox + OCR/a11y + 插入字符）
- 对象键：默认层多符号键，左右簇各取（`e` 左簇、`o` 右簇），至少加测 `a`/`n`/`.`（候选数覆盖 5–9 个符号）。
- 步骤（每键）：
  1. `frame pre`；`touch long-press <key> 900`（按住 900 ms；`uinput-touch` 按下保持再抬起）；
  2. `frame popup`；帧差分得弹窗 bbox（变化连通块合并，排除键自身 pressed 高亮差异：以 pre 帧与 popup 帧
     差分后取键上方/侧翼的新增区域；若弹窗覆盖键本身则取最大新增 bbox）；
  3. 弹窗 bbox 断言：非空、`x0≥0,x1≤W,y0≥0,y1≤H`（**不被屏幕边裁切**）、不与键盘主行 bbox 越界重叠冲突；
     记录 bbox 逻辑坐标与相对键位置。
  4. 字形断言二选一（双轨，能跑则硬判）：
     - **AT-SPI 路（优先）**：`atspi-probe.py list --app phosh-osk-stevia --json` 在弹窗打开期间抓候选节点
       `name`/`extents`；断言候选名集合 == `us-split.json` 该键 `symbols` 前缀（或包含全部候选），且节点 extents 在 bbox 内。
       若探明 stevia 候选弹窗不入 AT-SPI 树 → 记 `SKIP（a11y 未暴露）` 并走 OCR 路；
     - **OCR 路**：宿主 `tesseract`（或设备侧若装）识别弹窗 bbox 裁剪图；带重音字符（è/é/ê/ë）OCR 易错，
       **OCR 只作字形存在/顺序的辅助证据**，硬判交给「选第 k 个候选 → 插入字符 == symbols[k]」。
  5. 选字：点候选第 0 个（基准字符）与第 1/2 个候选位置（位置由 AT-SPI extents 或弹窗 bbox 内均分/像素分割推导）→
     读靶子文本，断言插入字符 == `symbols[k]`；弹窗关闭（`frame closed` 无残留 bbox）；键状态复位。
  6. 左右簇各测；候选弹窗位置在屏幕内不裁切（尤其右簇靠右，长候选串是否溢出右边）。
- 阴性对照：
  1. **短按**同键（<150 ms）：只插入基准字符、无弹窗（popup 帧与 pre 帧除按压高亮外无新增 bbox 或 bbox 面积 < 阈值）；
  2. **空白点**长按中央 spring：不弹窗、无输入、无 critical；
  3. **未按住拖动**：只 move 无候选；
  4. **错误朝向**坐标长按：不弹窗/点不到候选。
- 恢复：弹窗关闭（逃逸键或点外部）；target 清理；无残留 surface；参 §8。

### T4 key-drag（按住 + 多步 move；开启与基线关闭对照）
- **契约口径（2026-12-27 用户裁决 A2；逐键提交）**：依据 `phosh/stevia/reports/stevia-350-adjudication-options-20261227.md`
  §2.0/§2.3 与 `stevia-350-fixture-device-20261227.md` §1.6，T4 按 **DUT 现状 + 上游 `PHOSH_OSK_FEATURE_KEY_DRAG`
  文档**的逐键提交契约判（不改 DUT）：
  - `KEY_DRAG` 开：手指每跨过一个可按键边界，提交刚离开的键（`key-symbol`+`key-up`）并按新键（`key-down`）；
    **释放时提交手指所在键**（不是“只提交落点键”）；
  - 进入非按键区（spacer / 键盘外）：取消当前键（`key-cancelled`，不提交）**并结束本次手势**（本次触摸内不再取得新键）；
    已提交的中间键不撤回（“进入 spacer 取消”只取消落在其上的那个键）；
  - `KEY_DRAG` 关：跨键边界取消（与既有横屏报告一致）。
  - 故 `q→w` 期望 `qw`、`q→w→e` 期望 `qwe`、`h→j` 期望 `hj`、`q→spring` 期望 `qwer`、`t→spring` 期望 ``、
    `y→row1 右 0.5u spacer`（长路径 `y→u→i→k→l→spacer`）期望 `yuik`。若实测与契约不符 ⇒ 记 FAIL 并上报，
    **不得在夹具里改判据去迁就实现**。
- 前置：`gsettings get mobi.phosh.osk osk-features` 记原值（期望 `['key-indicator']`）；用**在线会话总线**
  `setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus gsettings set mobi.phosh.osk osk-features "['key-indicator', 'key-drag']"`，读回确认。
- 步骤（用 `uinput-touch script` 同一设备会话；drag = `down` + 8 步等分 move + hold 100 ms + `up`，坐标取 `keymap.json`）：
  1. **同键微动**：`down q` → 8 步小位移（dy=6 px，总时长 ~160 ms）→ `up` → 期望输出 `q`；
  2. **跨一键 q→w**：`down q` → 8 步到 `w` 中心 → `up` → 期望 `qw`（跨入 `w` 提交 `q`，释放提交 `w`）；
  3. **跨两键 q→w→e**：`down q` → 8 步到 `e` 中心 → `up` → 期望 `qwe`（逐键提交直判）；
  4. 右簇对称：`down h` → 8 步到 `j` 中心 → `up` → 期望 `hj`；
  5. **邻接 spacer 取消（硬判，与语义变体无关）**：`down t` → 中央 spring 中心 → `up` → ``；
     `down a` → row1 左 0.5u spacer（`0.25u`, row1 `cy`）→ `up` → ``；`down v` → row2 中央 spacer → `up` → ``；
  6. **多键后落 spacer**：`down q` → 中央 spring 中心 → `up` → 期望 `qwer`
     （进入 spacer 只取消 `t`，已提交的 `q/w/e/r` 保留）；
  7. **长路径跨多键 + 落 spacer（期望由参考模型派生）**：`down y` → row1 右 0.5u spacer → `up` → 期望 `yuik`
     （路径 `y→u→i→k→l→spacer`：进入 u 提交 y、i 提交 u、k 提交 i、l 提交 k、进入 spacer 取消 l）；
     夹具 `--selftest` 用 keymap + `locate_key` 连续网格模型复算该序列，步数/几何变了期望随之复算；
  8. **进入 spacer 后手势终止**：`down t` → `y` 中心（途中全在中央 spring 内）→ `up` → 期望 ``；
  9. 按住不动基线：`down v` hold 200 ms → `up` → 期望 `v`；
  10. **关闭对照**：恢复 `osk-features` 原值（不带 key-drag）→ 重放同一条 q→w 脚本 → 期望取消（无输入，与既有
     横屏报告一致），证明开关真的 gate 行为而非脚本自成就。
- 阳性判据：①②③④⑤⑥⑦⑧⑨ 输出与期望逐字一致；⑤⑧ 零输入且 journal critical=0/assertion=0（spacer 路径静默返回）；
  ⑩ 关闭时零输入；OSK PID 稳定。
- 阴性对照：**未按住拖动**（只 move 无 down）→ 零输入；**空白点**按住（spring 中心 hold）→ 零输入；
  **错误朝向**坐标 drag → 不产生期望字符。
- 恢复：`osk-features` 回原值并读回；任何临时脚本/状态清理；参 §8。

### T5 多点/并发与边界碰撞（P1，可选但建议）
- 步骤：两 slot 并发：`down 0` 左键（如 `a`）、`down 1` 右键（如 `l`）、各自移动/抬起；另测两指同时按住中央
  spring 与键；`TouchPoints true` 验证 N 色块。
- 阳性判据：不崩溃、不粘连（抬一指另一指仍持有不误触发已抬键）、无 critical/assertion；OSK 对多指行为
  **按首次实测记录**，不预设“多点必须同时出两字符”（stevia 可能单指语义 —— 记观测与产品口径，不冒充需求）。
- 阴性对照：同点双 slot、越界坐标（报错不注入）、slot 未 down 就 move/up（报错且设备销毁）。
- 说明：本项**不阻塞 P0**；主要是给 uinput-touch 多点能力做验收 & 给未来双拇指滚动溢出研究留观测面。

### T6 真手指物理/主观抽检（**L4 人工，非机判**）
- 明确写下：**本题不产出机判 PASS/FAIL，不计入夹具通过率**。仅由人工在设备窗口/抽检时记录：
  压力阈值、指尖接触面积/落点偏移（真实玻璃 vs 注入）、拇指舒适度、41.7% 中缝可达性、长时间输入疲劳、
  误触感、屏幕观感（键大小/字号/候选弹窗可读性）。
- 形式：`summary.txt` 另起 `L4-manual` 段 + 可选手拍照片索引；结论词只允许「可用/不可用 + 具体现象」，
  不改写成机判。若需半自动化压力/机械指属 HIL（P2-2），默认不立项。

## 8. 统一恢复读回清单（每条用例结束都跑；缺项 = FAIL）

按脚本 `restore-check`（设备侧 POSIX sh `/tmp/...`）逐项读回忆，与用例启动前快照对比：

| 项 | 命令 / 字段 | 通过判据 |
|---|---|---|
| 二进制 sha + stat | `sha256sum /usr/bin/phosh-osk-stevia`；`stat -c '%i %s %Y' /usr/bin/phosh-osk-stevia` | sha == `13b74d18…fc909`（测前在役件）；size == 测前；**inode/mtime 因重装 install 可能变化，记录为审计字段、不作失败条件**（既有恢复实测 mtime 变 12-26 11:33）。若恢复方式能保留 mtime（`cp -a`/`install -p`）则一并比对。 |
| `uinput-touch` 部署件 | `sha256sum /usr/local/bin/uinput-touch`（若本轮升级替换） | == 测前 sha（备份在 `/root/` + 宿主）；或按任务策略恢复旧件；同时记 `dpkg -V`/`stat`。 |
| 进程/服务 | `systemctl --user -M xuqianhui1001@.host is-active mobi.phosh.OSK`；`show -p MainPID --value`；`ps -eo comm \| grep -cx phosh-osk-stevi`；`grep -cx phoc`；`systemctl --failed`；`systemctl is-active greetd` | OSK active、pids=1、phoc=1、failed=0、greetd active；MainPID 不必等于测前（重启会变），仅记录。 |
| 几何/显示 | `wlr-randr`（用户会话）| `Transform: 270`、`Scale: 3.199219`、mode 1904×3040；无额外输出。 |
| gsettings 原值 | `org.gnome.desktop.input-sources sources`、`mobi.phosh.osk osk-features`、`org.gnome.desktop.a11y.applications screen-keyboard-enabled` | 逐键 == 测前值（`osk-features` 回 `['key-indicator']`、sources 回 `[('xkb','us')]`）；必须用**在线会话总线** `setpriv ... DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus gsettings get/set`（不用 `dbus-run-session`，既有坑）。 |
| phoc DebugControl | `busctl --user get-property mobi.phosh.Phoc.DebugControl ... TouchPoints`（或 set false） | 回测前值（`false`）。 |
| 布局/界面 | 截图或 AT-SPI 确认 OSK 回 `English (US)` 常规布局；`wlrctl toplevel list` 仅基线 toplevel；靶子已关 | 读回。 |
| 临时件 | `ls /tmp`（`/tmp/stevia-*`、`/tmp/fixture-*`、`/tmp/elden-osk-flow-target`、`/tmp/r350-*`、`/tmp/tcal-*.png`）；`ps ... grep '[e]lden-osk-flow-target'` | 无残留、无靶子进程。 |
| 日志/内核 | `journalctl --user -u mobi.phosh.OSK --since '-2 min'` critical/assertion 计数；coredumps；`uname -r`；`boot_id` | critical=0/assertion=0；无新 core；内核/boot_id 不变；warning 计数 == 基线（3 Glycin）。 |
| `dpkg -V` | `dpkg -V phosh-osk-stevia` | 与测前一致（`??5??????`，因为在役件本就非包原件）。 |

## 9. 任务拆分 P0/P1/P2、设备窗口、脚本落点

### P0 — 夹具最小闭环（host 可先做；末尾 1 个设备窗口）
需设备窗口：**是（仅 P0-5）**；其余 P0-1..4 纯 host。
- **P0-1** `uinput-touch` 升级：多 slot（U1/U2）+ `script`（U3/U4）+ 保留 DIRECT（U5）+ `VS_W/VS_H` 清理 & `--dry-run`（U6）
  + 统一构建产物路径（U8）+ host 离线自检（`--selftest`：脚本解析、事件序列、坏输入必红；`--host` 编译）。
- **P0-2** 按键坐标自动获取：`us-split.json` 解析生成期望键表 + `stevia-geometry.py` 从 grim 帧出 `keymap.json`
  + 断言库（§4.2 / T1 几何判据）；**离线自证**用既有帧 `phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/screenshots/07-split-selected.png`
  出横屏表并与既有 `logs/03-geometry.log` 对账（阳性残差 ≤ 阈值；把帧裁一行/左右镜像作阴性必红）。
- **P0-3** 场景 DSL + `fixture-run.sh`（`--selftest` / `--dry-run`；桩帧/桩设备离线跑通 T1/T2/T3/T4 的正/阴/恢复断言）。
- **P0-4** 设备侧只读/状态快照脚本（POSIX sh，`put /tmp` 执行）+ 证据目录/`summary.txt` 模板 + 恢复读回脚本（§8）。
- **P0-5【需设备窗口，~90–120 min】** 部署升级 `uinput-touch`（备份旧件）+ 跑 T0/T1/T2/T3/T4（四朝向）+ 恢复读回；
  写设备报告 `phosh/stevia/stevia-350/reports/stevia-350-fixture-device-<date>.md`。

### P1 — 补强与交叉验证（1 个设备窗口 ~45–60 min）
- **P1-1【需设备窗口】** 0/90/180 三点 TouchPoints 标定（补真机实测，验证 `touch_native` 四支）；
  `touch-calib.sh` 扩展多 slot 色块与 `--selftest-orient`；表回填报告。
- **P1-2【需设备窗口】** AT-SPI 探针：确认 `phosh-osk-stevia` 键节点 extents/name、长按候选弹窗是否入树、
  布局菜单项 extents；出 `a11y-keymap` 交叉核对；决定主源（默认仍截图几何）。
- **P1-3【可并入 P1-1 窗口】** 多点/碰撞 T5；符号层/shift 层命中矩阵扩充（默认层之外的抽检）；
  长按候选 OCR 工具链落地（确认宿主或设备 tesseract；否则 OCR 仅 SKIP 走插入字符硬判）。
- **P1-4** 菜单选布局自动定位（a11y extents 或菜单几何模板，按四朝向）；`ux-capture.sh` 可选透传 `long-press`/`drag`
  （若 runner 复用需要）。

### P2 — 人工残余 / 可选（默认不阻塞，按需立项）
- **P2-1 L4 人工抽检**（T6）：已按 2026-12-27 用户指示划出待办，不列为待办（除非后续外部明确需求）。
- **P2-2（可选 HIL）** 机械指/压感夹具、双拇指长时间输入疲劳统计；默认不立项。
- **P2-3（设计未定，不在这里决断）** landscape 自动切宽布局；若未来定案再补用例。

### 脚本落点（建议，供后续实现遵循主题分仓）

| 东西 | 路径 | 备注 |
|---|---|---|
| 触摸注入器 | `phosh/scripts/tools/uinput-touch.c` + `uinput-touch-build.sh` | 改既有；设备侧装 `/usr/local/bin/uinput-touch` |
| 逻辑→原生换算 | `device/scripts/device-ctl`（`touch_native`/新增 `touch-native` 子命令 + `--install-uinput` 路径统一） | 唯一真源，不在夹具重复实现公式 |
| 标定 | `device/scripts/touch-calib.sh`（扩展） | 已完成 270 支；P1 扩三朝向+多点 |
| 键盘键表/几何 | `phosh/stevia/stevia-350/scripts/stevia-keymap.py`（JSON→键表）、`stevia-geometry.py`（帧→keymap.json）、`stevia-assert.py`（断言） | 也可归 `phosh/ux/scripts/`；本主题相关放 stevia 目录更易查找 |
| 场景 DSL runner | `device/scripts/fixture/fixture-run.sh`（通用 runner） | 复用 device-ctl/atspi-probe/ux-capture diff/touch-calib |
| 场景文件 | `phosh/stevia/stevia-350/scripts/scenes/t0-calib.scene`、`t1-geometry.scene`、`t2-keymatrix.scene`、`t3-longpress.scene`、`t4-keydrag.scene` | `#` 注释；可 `--dry-run` |
| 状态/恢复脚本 | `device/scripts/fixture/device-state-snapshot.sh`（POSIX sh，`put /tmp` 执行） | 参照既有证据 `device-scripts/r350-state.sh` |
| 证据目录 | `phosh/stevia/reports/artifacts/stevia-350-fixture-<UTC>/`（`frames/`、`logs/`、`keymaps/`、`scenes/`、`summary.txt`、`restore-verification.log`、`SHA256SUMS`） | 不沿用旧读数 |
| 报告 | `phosh/stevia/stevia-350/reports/stevia-350-fixture-device-<date>.md` | 结论数字 + 未上机/L4 边界 |

## 10. 验收命令（分 host 离线 / 设备窗口）

**A. 纯 host 离线（不碰设备；P0-1..3 完成时应全 PASS）**
```sh
# uinput-touch host 编译 + 离线自检（脚本解析/事件序列/坏输入必红；--dry-run 不开 /dev/uinput）
bash phosh/scripts/tools/uinput-touch-build.sh --host
bash phosh/scripts/tools/uinput-touch-selftest.sh            # 新增；或二进制 --selftest

# 既有工具离线自检回归（不得破坏）
bash device/scripts/device-ctl --selftest
bash device/scripts/touch-calib.sh --selftest
bash phosh/ux/scripts/ux-capture.sh --selftest

# 键表/几何/场景断言离线自证（既有横屏帧对账 + 阴性必红）
python3 phosh/stevia/stevia-350/scripts/stevia-keymap.py --selftest
python3 phosh/stevia/stevia-350/scripts/stevia-geometry.py --selftest \
  --frame phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/screenshots/07-split-selected.png
bash device/scripts/fixture/fixture-run.sh --selftest
```

**B. 设备窗口（需 `device-lock` / taskboard 租约；标注为【需设备窗口】）**
```sh
# 0) 只读现态 + 备份
device/scripts/device-lock.sh --status
device/scripts/device-ctl who
device/scripts/device-ctl ssh '<只读基线：sha/pids/wlr-randr/gsettings>'

# 1) 部署升级 uinput-touch（先备份旧件）
device/scripts/device-ctl put device/out/tools/uinput-touch /tmp/uinput-touch --mode 755   # 路径按 U8 统一后
device/scripts/device-ctl ssh 'cp -a /usr/local/bin/uinput-touch /root/bak-uinput-touch-<date> 2>/dev/null; install -m755 /tmp/uinput-touch /usr/local/bin/uinput-touch; sha256sum /usr/local/bin/uinput-touch; rm -f /tmp/uinput-touch'

# 2) 被测件部署（若当前在役件不是 42acc13b…；否则跳过）
device/scripts/device-ctl put phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/bin/phosh-osk-stevia.r350-1e2295d /tmp/stevia-r350 --mode 755
device/scripts/device-ctl ssh 'install -m755 /tmp/stevia-r350 /usr/bin/phosh-osk-stevia; sha256sum /usr/bin/phosh-osk-stevia; rm -f /tmp/stevia-r350; systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK'

# 3) 标定 + 几何 + 用例（T0/T1/T2/T3/T4，四朝向）
bash device/scripts/touch-calib.sh --run          # 当前朝向基线标定（P1 扩多朝向）
bash device/scripts/fixture/fixture-run.sh phosh/stevia/stevia-350/scripts/scenes/t1-geometry.scene --allow-input --tag geomp0
bash device/scripts/fixture/fixture-run.sh phosh/stevia/stevia-350/scripts/scenes/t2-keymatrix.scene --allow-input --tag keysp0
bash device/scripts/fixture/fixture-run.sh phosh/stevia/stevia-350/scripts/scenes/t3-longpress.scene --allow-input --tag lpp0
bash device/scripts/fixture/fixture-run.sh phosh/stevia/stevia-350/scripts/scenes/t4-keydrag.scene --allow-input --tag dragp0

# 4) 恢复测前件 + uinput-touch 旧件，并跑恢复读回（§8）
device/scripts/device-ctl put phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/backup/phosh-osk-stevia.pre-13b74d18 /tmp/stevia-restore --mode 755
device/scripts/device-ctl ssh 'install -m755 /tmp/stevia-restore /usr/bin/phosh-osk-stevia; sha256sum /usr/bin/phosh-osk-stevia; rm -f /tmp/stevia-restore; systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK'
# 复旧 uinput-touch：install -m755 /root/bak-uinput-touch-<date> /usr/local/bin/uinput-touch
bash device/scripts/fixture/fixture-run.sh --restore-only --tag restorep0
```

> 以上命令是**将来执行**的稿；本轮未执行任何一条设备命令。

## 11. 需决策 / 未解 / 风险（如实，不替别人决定）

1. **“竖屏 0/90/180”口径**：按几何公式，0/180 才是竖屏，90 是另一朝向横屏；夹具按 `wlr-randr` 实际逻辑盒
   分别断言四朝向（方案已写死，不需额外决策；若产品要求只测竖屏，把 90 标成“横屏-反向”另列即可）。
2. **`uinput-touch` 构建产物路径不一致**（`phosh/scripts/out/tools/` vs `device-ctl --install-uinput` 读
   `device/out/tools/`）：P0 需统一（建议 `uinput-touch-build.sh` 支持输出到 `device/out/tools` 或 device-ctl
   读新路径）；属实现选择，未在草案中改代码。
3. **长按候选是否入 AT-SPI 树 / OCR 精度**：未探；T3 用「bbox（硬）+ 插入字符（硬）+ a11y/OCR（能跑则硬，
   否则记 SKIP 辅助）」分层，保证不因 OCR 误读把真缺陷判 PASS 或把好实现判 FAIL。
4. **key-drag 语义**（**已裁决，2026-12-27 A2**）：T4 按逐键提交契约硬判（`q→w`=`qw`、`q→w→e`=`qwe`、`h→j`=`hj`、
   `q→spring`=`qwer`、`t→spring`=``、`a→左 spacer`=``、`v→row2 spacer`=``、`y→edge spacer`=`yuik`、
   `t→y` 跨 spring=``、关闭时取消）；依据 `phosh/stevia/reports/stevia-350-adjudication-options-20261227.md`
   §2.0/§2.3。仍属观测项（不硬判）：多指同时键、`GDK_TOUCH_CANCEL` 与 `TOUCH_END` 同路会提交当前键、
   拖出键盘上下边界（A2 不改 DUT，见裁决 §2.1 第 17/19/20/21 行）。
5. **竖屏键高/键宽**：只由实测几何断言（不假设 = u）；若竖屏键过小（u≈35 logical）导致“可见但不可用”，
   属 L4/设计问题，不在机判里冒充几何失败。
6. **AT-SPI extents 坐标空间**（SCREEN vs wl logical、scale/朝向）未验证；与截图几何对账后再决定主源。
7. **恢复 inode/mtime**：`install -m755` 会改 inode/mtime；判据以 sha256+size 为准，stat 仅审计记录
   （若任务要求 inode 严格一致，则恢复应 `install -p`/`cp -a` 并读回 inode —— 需执行方确认策略）。
8. **本草案未创建任何脚本/未改代码**：P0-1..4 是后续实现任务，需另派工；本轮只交付此草案文件。

## 12. 关联件

- 平台方案：`device/reports/fixture-test-platform-plan-20261226.md`（§2 第 2 行、§3.1 输入/观察夹具、§4 P0）
- 批次 2 runbook：`device/reports/human-device-batches-20261226.md` §2（task `t-20261226-51ff96`，slug `stevia-350-portrait`）
- 已上机报告：`phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md`
- 整改报告：`phosh/stevia/stevia-350/reports/stevia-350-rework-20261226.md`（§3 spacer/spring、§6 几何口径、§7 未上机）
- 证据/工具：`phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/`（`screenshots/07-split-selected.png`、
  `scripts/measure_geometry.py`、`device-scripts/r350-state.sh`）
- 注入/标定/探针：`phosh/scripts/tools/uinput-touch.c`、`device/scripts/device-ctl`（`touch_native`）、
  `device/scripts/touch-calib.sh`、`phosh/ux/scripts/atspi-probe.{sh,py}`、`phosh/ux/scripts/ux-capture.sh`
- 布局真源：`phosh/stevia/stevia-350/drafts/stevia-350-rework-20261226/0002-layouts-Add-a-split-two-thumb-layout-for-us.patch`
  （`src/layouts/us-split.json`，`width: 17`）

---

## 附：收尾屏态终态口径（2026-12-27 增补；device/fixtures 统一入口）

- 根因：2026-12-26 夜夹具收尾后显示器留在亮屏（`idle-delay=0` 永不自动熄屏）⇒ 整夜 −0.75A、37 次低电 boot-loop。
- 统一口径（L1/L2 设备侧夹具）：`restore` 之后必须执行 `device/scripts/fixture-screen-teardown.sh --out <证据目录>`
  （内部走 `device/fixtures/adapters/screen.sh` → 会话总线 `org.gnome.ScreenSaver.SetActive(true)` →
  `readback-restore.sh` 读回 → `assert_lib.py display_off`），要求读回 `drm_dpms=Off` 或 `bl_power=4`；
  失败/阻塞不得写 PASS。挂起分支（`--mode suspend`）要求 `suspend_ok_after > suspend_ok_before`（未上机）。
- 无 Linux 面板的场景（host-only / QEMU / nested-headless / 只读探针）显式打印
  `screen_teardown=N/A (<原因>)`；`screen-teardown` DSL 场景必须在 restore 之后写 `screen-teardown blank|suspend|na <原因>`。
- 状态：**host 侧 selftest/validate-only 全绿；设备侧仅单点可逆验证（ScreenSaver.SetActive true → dpms=Off）**；
  本草案涉及的各夹具完整上机重跑：**未上机**。
