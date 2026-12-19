# U4 — phoc `#293`：1904×3040 + 自动缩放下「手势/应用步进」的复现数据（T29 U4）

> **来源**：`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §5（P11）、§3（V9）、§6（U4）。
> **状态**：**BLOCKED** —— 文案骨架齐，**缺设备实测的步进量化**（每一「步」多少 px / 多少 Hz）。
> 本 lane 无设备窗 ⇒ **不填任何数值**；`mr-draft.md` 用硬占位符。
> **形态**：`World/Phosh/phoc` **issue 评论（复现数据）**，投在 **#293**，不是新 issue。

## 1. 问题陈述

上游 **phoc #293** `Scaling introduces stepping to gestures and GTK applications`
（opened，created **2023-12-11**，**2 notes**，2026-11-29 本 lane API 现查）。

机制（本仓代码侧可核）：phoc 用分数/自动缩放时，合成器侧的位移量按**输出像素**取整，
手指的（亚像素）连续输入被量化成整数像素 ⇒ 跟手位移出现台阶；GTK 应用侧同理（缩放后指针坐标取整）。
本机 `scaling-factor = 0`（= 自动）且面板 **1904×3040** ⇒ 缩放因子不是 1，正是 #293 的复现面。

## 2. 现状证据（本仓已有 / 尚缺）

| 项 | 现状 |
|---|---|
| 设备/缩放 | **有**：`card0-DSI-1` 1904×3040；`gsettings get org.gnome.desktop.interface scaling-factor` = **`uint32 0`**（自动）；phoc 0.46.0-1 / wlroots 0.18.2-3（`reports/artifacts/phosh-gestures-20261128/device-probe.log`） |
| phoc 侧代表值 | **有**：`phoc.ini` 的 `[output:*] scale` / `scale-filter` 键存在但 `[output:DSI-1]` 段**两行均注释**（走自动）；`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §1.2 + §3-V12 |
| 观感/步进量化 | **无**：报告 §3-V9 只记「上游 #293 open + 本机自动缩放」；§5.1 明确「是否有拖影/撕裂（60 Hz 面板块度未知）」= 需设备窗 |
| 结论 | ⇒ 我们能给上游的**唯一增量** = 「这块面板在自动缩放下的步进量化」，**而它还没测** |

## 3. 拟改文件与函数

**不改我们仓的代码**（评论件）。相关上游落点（供维护者对照，不属我们提交）：
缩放取整发生在合成器输出坐标换算处（phoc `output.c` / `render.c` 的输出变换），
不是手势识别本身（`gesture-swipe.c` 只处理事件时间/位移，不涉缩放）。
⇒ 这条能帮上游定位「是输出变换取整还是手势位移取整」的边界。

## 4. 风险与兼容性

- 纯评论，无代码风险。
- 社交风险：**#293 只有 2 条 note 且 2 年半没动** ⇒ 很可能被当「low priority / by design（整数缩放是设计选择）」。
  所以评论里**不要**提「应该支持分数缩放」这种大命题，只给数据 + 一句「若属 by design 请关单/标 wontfix，我们好在我们侧记录规避」。
- 若日后本机想规避：可用 `phoc.ini` 固定 `[output:DSI-1] scale=2`（整数），但 phoc 配置路径被会话硬编码为
  `-C /usr/share/phosh/phoc.ini`（`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §1.1）⇒ 属下游写操作，**非本项范围**。

## 5. 验收判据（可复核命令）

```sh
# A. 现态（必须带进评论）
ssh elden 'gsettings get org.gnome.desktop.interface scaling-factor; gsettings get org.gnome.desktop.interface text-scaling-factor'
ssh elden 'wlr-randr'      # 看实际 scale 与 mode
ssh elden 'cat /sys/class/drm/card0-DSI-1/modes'

# B. 步进量化（一次设备窗；三条候选，取一条跑通即可）
#   B1 拖拽位移序列：用 tools/uinput-touch.c hold-swipe 产生已知匀速轨迹，
#      同刻读被拖表面的偏移（最小 layer-shell 客户端 / phosh home bar + WAYLAND_DEBUG）
#      ⇒ step_px = 连续两次偏移差的最大值；理论 1 输出 px = 1/scale 逻辑 px
#   B2 指针位移：uinput 相对位移（EV_REL）按固定步长推进，读 wl_pointer 上报坐标
#      ⇒ 判「GTK 应用侧是否也在取整」
#   B3 视觉：60/120 Hz 高速拍摄或屏幕录制逐帧量台阶（最弱，仅作旁证）
#   判定式：若 step_px == 1.0 恒定 ⇒ 整数输出像素量化（by design 可能性高）
#           若 step_px 随速度变化 ⇒ 与事件合并/damage 有关（更值得上游修）
```

**发评论的门**：B1 或 B2 有数（`step_px` + 缩放值 + 轨迹参数）。

## 6. 上游化三问门

### Q1 — 是否重复（同一件事已有 issue/MR？）

**不重复，但已有对应 issue**：#293 自 2023-12-11 open，2 notes，**无 MR**。
（本 lane 2026-11-29 现查：phoc opened MR 前 5 条无缩放取整相关件；`!819` 是层遮挡、`!828` 是拖拽接受偏移、`!788` 是 blur。）
⇒ 正确形态 = **在 #293 下补数据**，不是开新 issue、不是提 MR（我们没修法）。

### Q2 — 是否上游已在做（in-flight）

**没有在做**（2 年半无代码动作，最近更新 = 2023-12-11）。
但**风险是「不是没做，而是不想做」**：整数输出像素量化在 wlroots 合成器里是常见设计取舍（分数缩放 = 模糊/性能代价）。
⇒ 评论必须**先问定性**（feature / by design / wontfix），再给数据；否则容易变成「要求一个大重构」。

### Q3 — 归属层（phosh / phoc / wlroots / 协议）

**phoc 表面上是第一层，但真因有一半在 wlroots**：输出坐标/缩放变换由 wlroots 的 `wlr_output` 变换与
`wlr_box` 整数几何决定；phoc 只是在它上面取整。⇒ 若上游要修，多半是「phoc 在手势位移上保留亚像素累计」这种局部规避，
而**根治属 wlroots**（且 wlroots 侧同类讨论存在，本 lane 未查证具体 issue，标未证实）。
**phosh 侧无关**（它是客户端，被量化的一方）；**协议层无关**。

### 门结论（三问合成 ⇒ 该不该投、按什么顺序）

**优先级最低的一件，建议「有闲再投」**：① 增量只有一个数据点，② 定性可能被判 by design，
③ 本机**没有产品诉求**（`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §5 把它列为「值得上游（提供数据）」，不是我们的缺陷）。
⇒ 若投，顺序放在 U5 之后；且只在**顺手**有设备窗时取 B1/B2 的数再投。

## 7. 残留 / 未证实

| # | 项 | 状态 | 需要什么 |
|---|---|---|---|
| R1 | `step_px` 与缩放实际值 | **BLOCKED** | 设备窗 B1 或 B2 |
| R2 | 本机实际 scale 是 2 还是 1.5/1.75（`scaling-factor=0` 只说明自动） | **未证实** | `wlr-randr` 现查（一条只读命令） |
| R3 | wlroots 侧是否有对应 issue | **未查** | 本 lane 未检索 freedesktop GitLab（口径同 §8） |
| R4 | 「60 Hz 面板块度未知」⇒ 台阶是否被帧率掩盖 | 未证实 | B3 或面板规格书 |
