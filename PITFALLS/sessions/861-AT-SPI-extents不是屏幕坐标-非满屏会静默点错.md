## #861 AT-SPI `extents` 不是屏幕坐标：非满屏 surface 上「extents→tap」会静默点到错处且 rc=0

- **何时** 2026-12-06 第三十六轮（T80 两条工具缺口的上机验收）。`scripts/a11y-click.py` 的整个前提
  （T80 报告 `archive/20261219-reports-old/t80-atspi-pilot-20261203.md` §2.3 写的「第三方 app 节点带真实 extents，坐标就是屏幕像素」）
  在**非满屏窗口**上不成立：它按 extents 中心下发 `device-ctl tap`，落点整块偏移，而工具报 `rc=0`（纯静默）。
- **根因** Wayland 客户端**拿不到自己在屏幕上的位置**（协议不提供全局坐标），所以 AT-SPI `Component.GetExtents`
  只能给「相对某个 surface」的矩形；GTK4 的子节点连相对位置都给不出来，x/y **恒为 0**。
  T80 那次 `phosh-mobile-settings` 恰好是**满屏**窗口（`0,0,634,576` = 当时逻辑全屏），于是「相对坐标」与
  「屏幕坐标」碰巧相等 ⇒ 结论被那次巧合定住了。
- **判据（本轮实测三组，能红能绿）**
  | 节点 | AT-SPI 报的 extents | 真实位置（grim 像素 ÷ scale=3，逻辑 1013×634） |
  |---|---|---|
  | `phosh-mobile-settings` / `window '移动设备设置'` | `[0, 0, 800, 576]` | 窗口实际渲染在逻辑 ~`(53..106, 29..35)` 起（居中浮动窗口） |
  | `elden-osk-flow-target` / `text box`（GTK4） | `[0, 0, 868, 34]` | 洋红输入框中心 = 逻辑 `(506, 316)`（宽 863 高 29，位置差整块） |
  | `phosh-osk-stevia` / `frame` | `[0, 0, 1013, 272]` | 贴屏幕底部，逻辑 y ≈ 362 起（不是 0） |
  反过来说：**只有满屏/最大化的 surface 才满足「extents = 屏幕坐标」**（`phosh` 的 `frame 'phosh panel'` 报
  `[0, 0, 1013, 634]`，与屏幕一致 ⇒ 这一档可以传 `--origin 0,0`）。
- **修法** `scripts/a11y-click.py` 新增 `--origin DX,DY`（目标 surface 左上角的逻辑屏幕坐标），
  落点 = `origin + extents 中心`；**缺 `--origin` ⇒ 新增 `rc=7` 拒绝点击，一条 tap 都不发**（旧 rc 表 0/1/2/4/5/6 不变）。
  自检新增 5 条：`origin-missing-rc7`（rc=7 且输出无 `tap `）、`origin-offset-centre`（`--origin 100,50` ⇒
  `tap 417 298`）、`origin-format-rc2` / `origin-negative-rc2`（用法错）、`origin-no-probe`；去掉那道闸后
  自检立刻 **18/19**（`origin-missing-rc7` 红）⇒ 判据有区分力。
- **上机验收（同一晚，CLICKS 计数器当第三方真值）**
  - 满屏：`a11y-click "phosh panel" --app phosh --role frame --origin 0,0 --apply` ⇒ `tap 506 317`，`CLICKS 0→1`，rc=0；
  - 非满屏 + origin：`a11y-click "elden-osk-flow-target" --app python3 --role window --origin 56,206 --apply`
    ⇒ `tap 506 316`（= 洋红输入框真实中心），`CLICKS 1→2→3`，rc=0；
  - 非满屏不给 origin：同一条去掉 `--origin` ⇒ **rc=7**，`CLICKS 3→3`（证明闸真的挡住了盲点）。
  - 附带读数：`elden-osk-flow-target` 窗口 `[0,0,900,220]` 与洋红中心 `(506,316)` ⇒ 反推 origin `(56,206)`，
    与 phoc 居中算出的 `((1013-900)/2, (634-220)/2) = (56.5, 207)` 差 ≤1 px（两路独立读数互证）。
- **教训（可推广）** ① 「几何读数 + 指针事件」这类判据，**先证坐标系再证功能**：坐标系没声明就点，等于把
  「打偏」记成「控件没反应」（同族 #849：`tap` 自身的逻辑→面板换算，也是坐标系错被当成「注入无效」）。
  ② 报告里「extents 就是屏幕坐标」这种**由一次巧合支撑**的结论要写明前提（满屏），否则下一个人照抄会踩空。
  ③ 自检里凡是「拒绝类」闸，都配一条 `forbids=["tap "]`：只判 rc 不判「有没有真发出去」是拦不住回退的。

## 相关

- `PITFALLS #849`（`device-ctl tap` 的坐标系错：`uinput-touch` 只认 `VS_W/VS_H`）、`#799`（GTK4 行无 action）、
  `#755`（注入触摸点不动宿主 OSK —— 同族「先怀疑打偏」）、`#827`（熄屏 `Enabled: no` 时出帧类判据全假阴性）。
- 工具：`scripts/a11y-click.py`、`scripts/device-ctl tap`、`scripts/atspi-probe.sh`；报告
  `reports/t80-a11y-click-r36-20261206.md`。
