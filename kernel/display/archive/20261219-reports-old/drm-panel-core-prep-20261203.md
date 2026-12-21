# drm/panel core 侧「prepare 失败」状态 · 备料报告（2026-12-03）

> **性质**：纯本地备料，**未外发**（零 `git send-email` / push / MR；`SEND.sh` 硬编码 `exit 99`）。
> **改动边界**：只新增 `patches/upstream/drm-panel-failed-state-20261203/`（补丁 + README + SEND.sh）与本报告；
> 未改 `drivers/**` 工作树、未碰 `patches/upstream/` 其它系列、未碰 `TASKS/**`、零设备操作。
> **取数时刻**：2026-12-03T14:5xZ（= 22:5x CST）。

## §0 任务来源与承诺

panel v3 4/4 已撤回（MID `<179630866361.3175134.11453698336357849006@mail.ustc.edu.cn>`，2026-12-03T14:5xZ），
撤回信承诺「另开一个针对 drm-misc-next 的 core 侧改动，先走查 in-tree 调用点」。本报告 + 补丁即该承诺的备料。

## §1 基线（现取，两树都核）

| 树 | ref | commit | `drivers/gpu/drm/drm_panel.c` blob | 行数 | prepare/unprepare/enable/disable 起始行 |
|---|---|---|---|---|---|
| **drm-misc-next（补丁基线）** | `refs/heads/drm-misc-next` | `22277c925f6a727dd4c551bfaa1752986f2d11a4` | `26d9378563f5ceae851d953fe07052c2127f8f13` | 1234 | 576 / 622 / 678 / 728 |
| mainline master（对照） | `refs/heads/master` | `d06ce6f1eb5eeffd4ebcfde345dc34a98131d106` | `c00529bfb706badd12ea6708849aa55c21845ea7` | 1320 | 661 / 707 / 763 / 813 |

`include/drm/drm_panel.h`：next = `d9059a9606fcf818ca060d90ffa0f6679de048f2`，mainline = `58113ea7d63a070158db7ae3df903e4bf67a960c`。
两树 86 行差 = next 已删 `drm_panel_bridge_add_typed()` / `devm_drm_panel_bridge_add*()` / `drmm_of_get_bridge()`
等导出项；**本补丁要改的四个函数体逐字一致**，只是行号不同 ⇒ 补丁按 next 生成，对 mainline `apply --check` 也 `rc=0`。

## §2 in-tree 调用点走查（基线 = mainline v7.4.0 只读树 `wt/eas-capacity-20261202`，`c00529b`；next 只多删了 ssd2825 的直调）

`drm_panel_enable()` / `drm_panel_prepare()` 均为 **void** ⇒ 「是否检查返回值」对全部调用点都是 **否（语言上不可能）**，
这正是缺陷的根：prepare 失败无法上报，enable 链照跑。

| # | 调用者（文件:行） | 阶段 | prepare 先行？ | prepare 失败后仍会 enable？ | 说明 |
|---|---|---|---|---|---|
| 1 | `drivers/gpu/drm/drm_panel.c:160`（next :144）`panel_bridge_atomic_enable` | atomic enable | 是（`atomic_pre_enable` → :141/:576） | **是** | 通用 panel-bridge 路径，**本补丁主修对象** |
| 2 | `bridge/analogix/analogix-anx6345.c:591` | `anx6345_bridge_enable` | 顺序倒置：enable 先；prepare 在 `anx6345_start()→poweron()`，且 probe 时已 poweron 一次 | 视 `powered` 状态 | **最需注意**（见下） |
| 3 | `exynos/exynos_drm_dpi.c:129` | encoder enable | 是（:128） | 是 | 同函数紧邻 |
| 4 | `logicvc/logicvc_interface.c:48` | encoder enable | 是（:47） | 是 | 同函数紧邻 |
| 5 | `panel/panel-sitronix-st7703.c:916` | debugfs 测试 | 是（:915） | 是 | 同函数紧邻 |
| 6 | `rockchip/rockchip_lvds.c:316` | rk3288 encoder enable | 是（:293） | 是 | 中间失败会 `unprepare()` 后 return，不 enable |
| 7 | `rockchip/rockchip_lvds.c:417` | px30 encoder enable | 是（:394） | 是 | 同上 |
| 8 | `sti/sti_dvo.c:268` | `sti_dvo_pre_enable` | **否：全驱动无 `drm_panel_prepare()`** | 是（一直如此） | **最危险的契约违例**，但本补丁不改其行为（见 §3） |
| 9 | `stm/lvds.c:1015` | atomic enable | 是（:1014） | 是 | 同函数紧邻 |
| 10 | `sun4i/sun4i_lvds.c:81` | encoder enable | 是（:80） | 是 | 同函数紧邻 |
| 11 | `sun4i/sun4i_rgb.c:172` | encoder enable | 是（:171） | 是 | 同函数紧邻 |
| 12 | `sun4i/sun6i_mipi_dsi.c:788` | encoder enable | 是（:773） | 是 | 中间隔 DCS 注释块 |
| 13 | `tegra/dsi.c:974` | encoder enable | 是（:959） | 是 | 同函数 |
| 14 | `tegra/sor.c:2963` | `tegra_sor_dp_enable` | 是（:2781） | 是 | 同函数（2732–2964） |

统计：`drivers/` 内 `drm_panel_enable(` 直调 **13** 处 + `drm_panel.c` 内部 panel-bridge 1 处 = **14** 条 enable 路径；
`drm_panel_prepare(` 实调 **13** 处（i915 仅在已 enabled 面板上补 prepare，无对应 enable 直调，单列不计入上表）。
next 相对 v7.4 的调用点变化：`bridge/ssd2825.c` 已改成纯 bridge 链、不再直调 `drm_panel_enable()`。

## §3 最小方案与理由

**方案 A（本件）**：`struct drm_panel` 增 `bool prepare_failed`；`drm_panel_prepare()` 在
`funcs->prepare()` 返回 `<0` 时置位（并在每次 prepare 入口清零，保证重试可恢复）；`drm_panel_enable()`
在置位时 `dev_warn` 并返回，不调 `funcs->enable()`、不置 `enabled`、不点 backlight、不通知 follower；
`drm_panel_unprepare()` 清位并静默返回；`drm_panel_disable()` 静默返回。

**为什么不用 `!panel->prepared` 直接判**：`prepared==false` 无法区分「prepare 失败」与「调用者从未 prepare」。
上表 #8 `sti_dvo` 就从不调 `prepare()`；面板驱动不实现 `prepare` 回调时核心也会置 `prepared=true`，但若桥链跳过 prepare
则 `prepared` 仍为 false。若 enable 改判 `!prepared`，这些**正常**路径会被误伤。显式记「失败」才精确。

**为什么 disable/unprepare 也要动**：失败后 `prepared/enabled` 都是 false，原代码会在 disable/unprepare 各打一条
「already disabled/unprepared」的假告警；且 unprepare 若不清位，失败状态会泄漏到下一轮。两处静默返回使失败路径对称、
可重试，且不调用任何 panel 回调/follower（它们从未被通知）。

## §4 为什么不改 `funcs->prepare/enable` 的返回类型（方案 B 代价）

把 `void drm_panel_prepare()` / `drm_panel_enable()` 改成 `int` 是「正确上报」的彻底解法，但代价：

1. **全树 ABI/API 扩散**：`drm_panel_funcs.prepare/enable` 与 `drm_bridge_funcs.atomic_pre_enable/atomic_enable`
   的 void 契约绑定，改返回类型要同步改 `struct drm_bridge_funcs`、`drm_atomic_bridge_chain_*` 以及每个 bridge 驱动；
   面板/桥驱动数百处回调签名与错误处理。
2. **调用链上无法优雅失败**：atomic 的 pre_enable/enable 阶段内核没有回滚语义，返回错误只能 log；
   「返回 int」并不自动带来正确的失败处理，仍需每个调用者写回滚。
3. **与上游方向冲突**：核心文档明确写 prepare/enable「cannot fail (called from pre_enable/enable chain)」，
   单独把返回类型改成 int 等于重定义契约，必须整体设计（atomic rollback），远超一个 core 小修。

因此本件只做**状态记录 + 跳过**，不改任何回调签名；方案 B 仅作为 Neil 若坚持「必须上报」时的讨论备选，
本目录**只交最小方案**。

## §5 门禁原始输出（本轮实跑）

```text
# G1 apply vs drm-misc-next 基线
$ git apply --check 0001-drm-panel-skip-enable-after-a-failed-prepare.patch   # in next worktree 22277c9
apply-check-next rc=0
 drivers/gpu/drm/drm_panel.c | 24 +++++++++++++++++++++++-
 include/drm/drm_panel.h     |  8 ++++++++
 2 files changed, 31 insertions(+), 1 deletion(-)

# G2 checkpatch
$ perl build/daily/scripts/checkpatch.pl --strict --no-tree --no-signoff 0001-…patch
total: 0 errors, 0 warnings, 0 checks, 65 lines checked
0001-…patch has no obvious style problems and is ready for submission.
checkpatch rc=0

# G3 msg-style
$ python3 scripts/msg-style-check.py 0001-…patch
   subject: drm/panel: skip enable after a failed prepare
   长度: 正文 10 行(不含 3 行 trailer) / 最长行 72 列 / 2 段
   OK
VERDICT: GREEN
msg-style rc=0

# G4 编译（mainline v7.4.0 树 + 本补丁；x86_64_defconfig + CONFIG_DRM=y/DRM_PANEL=y）
$ make O=/tmp/drmpanel/build-x86 -j6 drivers/gpu/drm/
  CC      drivers/gpu/drm/drm_panel.o
make rc=0
real 0m32.082s   # -j6；日志无 warning/error（仅文件名含 error 的 i915_gpu_error.o 等）
```

- build-slot：`take y700-elden:drmpanel --jobs 20` 实际只拿到 **-j6**（余量 6，另一项目占 -j20），
  用 -j6 编完并 **`build-slot drop 225414-3344367-y700-elden_drmpanel` 已执行**。
- 编译树 = `wt/eas-capacity-20261202` HEAD `c00529b` 的 `git archive`（v7.4.0）；该树 `drm_panel.c`
  与我们基线 next 的四个函数体逐字一致，只差行号，故编译对 next 语义有效。

## §6 若 Neil 追问的 3 条预备回答

1. **「为什么不直接判 `panel->prepared`？」** —— `prepared==false` 也覆盖「从未调用 prepare」，例如
   `drivers/gpu/drm/sti/sti_dvo.c` 只在 `pre_enable` 里 `drm_panel_enable()`、全驱动没有 `drm_panel_prepare()`；
   另有些面板无 `prepare` 回调。直接判 `prepared` 会跳过这些正常路径。显式 `prepare_failed` 只标记真正的失败。
2. **「prepare 失败后 disable/unprepare 还会被调用，怎么办？」** —— 已在 core 处理：unprepare 清位并静默返回，
   disable 静默返回；两者都不触碰 panel 回调、backlight 或 follower，因为 prepare 失败时这些从未被通知，天然对称。
3. **「为什么不改返回类型，让上层知道失败？」** —— 见 §4：`funcs->prepare/enable` 与 bridge atomic 回调都是 void 契约，
   改 int 会波及全树且 atomic 阶段无回滚语义；那是另一个量级的重构，本件只做最小状态记录，不重定义契约。

## §7 已知局限（诚实列）

1. **调用点走查树 = v7.4.0 mainline**，非 drm-misc-next 全树（本地无 next 全树，只逐文件现取）。
   next 相对 v7.4 的已知差异（`ssd2825` 不再直调）已并入表；若 next 在 12-03 后又新增 enable 直调点，本表需重跑。
2. **anx6345 的顺序倒置本补丁不修**：`anx6345_bridge_enable()` 先 `drm_panel_enable()`、后 `anx6345_start()→poweron()`
   （后者才 prepare），且 `get_modes()` 会 poweron/poweroff。core 的 `prepare_failed` 只能在「失败已发生之后」拦截
   后续 enable，盖不住同一次调用内的倒置。属上游独立缺陷，本件不扩大范围。
3. **`sti_dvo` 从不 prepare** 是既有契约违例；本补丁对它是 no-op（标志恒 false），不修、不回归。
4. **未跑真实面板硬件**：门禁只到编译 + apply + 风格；无上机验证（备料件，不发）。
5. **编译用 x86_64**：arm64 未跑（补丁不涉架构代码，x86 足够暴露语法/接口错误）。

## §8 下一步（需用户/父会话裁决，非本 lane 自决）

- 若按承诺真发：先 `get_maintainer.pl` 现查收件人 → `send-preflight.sh` → `send-approval.sh --request` → 人工二次核对；
  `SEND.sh` 目前 `exit 99`，放行前不得改。
- 若 Neil 要「必须上报失败」，再评估方案 B（§4）；本文档已备好代价分析。
