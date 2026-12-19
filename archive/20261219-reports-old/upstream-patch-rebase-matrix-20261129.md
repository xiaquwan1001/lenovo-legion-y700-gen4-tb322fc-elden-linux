# 用户态补丁 × 上游 v0.59.0/0.7.5 rebase 实测矩阵 与「落后是否阻碍上游化」量化

> 日期 2026-11-29 ｜ lane L ｜ 形态 = **只读 + 浅克隆**（`build/sync-{phosh,phoc,stevia}-20261129` = v0.59.0；`build/sync-gmobile-20261129` = v0.7.5）。
> **不投递、不改 `TASKS/` `INDEX.md` `patches/`**；本文件只写结论。
> 双命令口径：每条补丁都同时跑 `git apply --check -v <绝对路径>` **和** `patch -p1 -N --dry-run --fuzz=0`（拒绝模糊匹配，避免「靠 3 行 fuzz 混过去」）。
> 每个 A/B/C 结论都附「该判据的复现命令」；§8 = 命令总表。

---

## 0. 结论先行（四句）

1. **22 个逻辑件（25 个文件）= A 12 / B 8 / C 2**；另有 **1 条本次新立项**（§6.4 上游 0.59 现存 keypad 字面量 bug）= A。A 类**今天就投**、零改动；C 类直接删；B 类 8 件里 1 件只差空白（0 行代码）、6 件 ≤15 行、只有 `rime/0003`（597 行、8 文件）是中–大件。
2. **「落后 19.5 个月」这个口径本身要修**（§1）：它成立的是 **Debian trixie 包版本**（0.46.0 / 0.3.1），不成立**我们实际编译/投递的树**——设备在版 phoc 是**自编 0.58.0**（`scripts/build-phoc-arm64.sh:14` 原话 2026-11-11 实测「phoc 0.58.0 + phosh 0.59~alpha1」），在飞草案 `patches-userland/upstream/` 本来就是对 **main** 写的。
3. **阻碍是可量化的、且集中在一处**：把 22 件都对 **0.59** 落地，只有 stevia 的 9 件和 phoc syncobj 1 件不干净；把 22 件都对 **0.46** 落地，反倒有 **4 个逻辑件**（honor-any-mode、report-scale、versiongate、syncobj）根本打不进去——前三个修的 bug 在 0.46 里**不存在**（`phoc_output_config_head_to_output_config()` 在 v0.46.0 整个函数都不存在，见 §6.1）。
4. **捷径存在**：「补丁写对 main / 本机用旧树回移」这条线我们已经无意中走了 6 件（§6/§7 的 B1）；剩下 11 件 stevia IME 是唯一必须动版本对齐的（且只有 `rime/0003` 真吃工作量）。

---

## 1. 先修口径：基线不是一个数，是四个数（含实测判据）

| 仓 | Debian trixie 包（设备在版参考） | 我方**实际编译/bin 基线** | 上游最新 | 「落后」真值 |
|---|---|---|---|---|
| phosh | `0.46.0-3+deb13u1` | Debian 0.46.0 源包重编 + reclaim（`phosh_0.46.0-3+deb13u1+elden3_arm64.deb`，`build-evidence.txt:13` `Version: 0.46.0-3+deb13u1+elden1`） | `v0.59.0` | **13 个小版本** |
| phoc | `0.46.0-1` | **自编 0.58.0**（`scripts/build-phoc-arm64.sh:14`：「设备在版 = phoc 0.58.0 + phosh 0.59~alpha1（2026-11-11 实测）」；产物名 `phoc-0.58.0-syncobj`；`packaging/elden-userland/overrides.tsv:21` = syncobj+versiongate 两枚） | `v0.59.0` | **1 个小版本** |
| stevia（旧名 `phosh-osk-stub`） | `0.46.0-1` | **0.46.0 原树 + 9 枚补丁**（`zh-ime-rime-20261123/BUILD.md` §1；原树 `/tmp/osks/phosh-osk-stub-0.46.0`） | `v0.59.0` | **13 个小版本** |
| gmobile | `0.3.1-1` | 0.3.1（`libgmobile0`） | `v0.7.5` | **9 个 tag** |

判据：
```sh
scripts/build-phoc-arm64.sh:14          # 「设备在版 = phoc 0.58.0 + phosh 0.59~alpha1（2026-11-11 实测）」
grep -n "patch=" packaging/elden-userland/overrides.tsv   # :21 phoc ← syncobj-20261111 + osk-versiongate-20261111
grep -n "version:" build/phoc-baseline-20261129/meson.build  # 0.46.0（那是 lane H 为对照新建的 0.46 基线树，非在版）
```

**含义**：说「我们落后 19.5 个月」只在**发行版包**意义上成立；用来推「所以上游化被版本卡住」会得出**方向相反的结论**（见 §6.1：按 0.46 投这三件必被 NACK）。

---

## 2. 补丁清单（22 逻辑件 / 25 文件）与每条的上游状态

「上游状态」列 = 在 **v0.59.0 / v0.7.5** 树里实测「该 bug 还在不在」，不是猜。

### 2.1 phosh（5 逻辑件 / 6 文件）

| # | 文件 | 基线 | 上游 0.59 状态 | 判据 |
|---|---|---|---|---|
| P1 | `phosh-reclaim-20261128/0001-…reclaim….patch`（首版，`notify::g-name-owner`） | 0.46 | **未修**（0.59 `rotation-manager.c` 无任何 name-owner/reclaim） | `grep -n 'g-name-owner\|g_bus_watch_name\|NameOwnerChanged' build/sync-phosh-20261129/src/rotation-manager.c` → **0 行** |
| P2 | `phosh-reclaim-20261128/0002-…reclaim….patch`（终版） | 0.46 | 同上，**未修** | 同上 |
| P3 | `phosh-reclaim-20261128/upstream-main/0001-…-main.diff`（给上游 main 的端口版） | main | 同上，**未修** | 同上 |
| P4 | `patches-userland/0002-phosh-report-supported-scale.patch` + `upstream/phosh-report-supported-scale.patch`（同一逻辑件两形态） | main（hunk 上下文含 `build_mode()`，0.46 无此函数） | **未修** | `grep -n 'head->scale' build/sync-phosh-20261129/src/monitor-manager.c` → `:522  (double)head->scale` 仍是原始上报；`git show v0.46.0:src/monitor-manager.c \| grep -c build_mode` → **0** |
| P5 | `upstream/0001-monitor-Keep-power-save-state-consistent-when-output.patch`（= 在飞 **MR !2005** 第二版） | main | **未修** | 0.59 `src/monitor/monitor.c:265-273` `wlr_output_power_handle_failed()` 仍只 `g_warning`；`:628` `g_return_if_fail (self->wlr_output_power)` 仍在（fail 后 proxy 失效即死） |

### 2.2 phoc（5 逻辑件 / 6 文件，含 `patches/` 下两枚在版件）

| # | 文件 | 基线 | 上游 0.59 状态 | 判据 |
|---|---|---|---|---|
| C1 | `phoc-gesture-20261129/0001-…Log-drag-offsets….patch`（纯 `g_debug`） | 0.46 | 不适用（我方诊断件） | — |
| C2 | `phoc-gesture-20261129/0002-…Compensate-for-offset….patch`（= 上游 **!828 逐字回移**，milestone 0.60.0，Closes work_items/374） | 0.46 | **未含**（0.59 无补偿） | `grep -n 'accept_drag\|accept_off' build/sync-phoc-20261129/src/layer-shell-effects.c` → `:1282 / :1416 / :1522` 三处 `accept_drag`，`accept_off` **0** 命中；`:1522` 仍是 `accept_drag (drag_surface, off_x, off_y);` |
| C3 | `0001-phoc-honor-any-mode.patch` + `upstream/phoc-output-honor-any-mode.patch`（同一逻辑件两形态） | **0.55.1**（非 0.46，见 §6.1） | **未修** | `grep -n 'head->state.mode && head->state.mode->preferred' build/sync-phoc-20261129/src/output.c` → `:1946` 原样 |
| C4 | `patches/phoc-syncobj-20261111/0001-desktop-advertise-linux-drm-syncobj-v1.patch`（在版件） | 0.58.0 | **未上** | `grep -rn syncobj build/sync-phoc-20261129/src/ \| wc -l` → **0** |
| C5 | `patches/phoc-osk-versiongate-20261111/0001-input-method-relay-activate-osk-on-enable.patch`（在版件） | 0.58.0 | **未修**（版本门仍在） | `sed -n '256,258p' build/sync-phoc-20261129/src/input-method-relay.c` → `if (wl_resource_get_version (…) >= ZWP_TEXT_INPUT_V3_SHOW_INPUT_PANEL_SINCE_VERSION) return;` |

### 2.3 stevia（11 件，`zh-ime-rime-20261123/`；BUILD.md §1 固定顺序 9 枚 + 2 枚非装机件）

| # | 文件 | 基线 | 上游 0.59 状态 | 判据 |
|---|---|---|---|---|
| S1 | `rime/0003-…rime-completer-wiring.patch`（597 行 / 8 文件） | 0.46 | **未做**（无 Rime completer；新增 pipe completer 为替代路线） | `ls build/sync-stevia-20261129/src/completers/` → 无 rime；有 `pos-completer-pipe.c`、`pos-completer-uim.c` |
| S2 | `rime/0004-…rime-userdir-fallback.patch` | 0.46（叠 0003） | 未做 | `ls src/completers/pos-completer-rime.c` → 不存在 |
| S3 | `rime/0005-…rime-completer-always-active.patch` | 0.46 | 未做（依赖 0003） | 同上 |
| S4 | `rime/0006-…completion-bar-paging.patch` | 0.46（叠 0003） | **部分**：滚动已吸收，翻页未吸收 | `grep -n 'GtkScrolledWindow' src/pos-completion-bar.c src/ui/completion-bar.ui` → `:48`/`:34` 命中；`grep -n 'page_prev\|page_next'` → **0** |
| S5 | `haptic/0001-…keypress-haptic-hook.patch` | 0.46 | **功能已吸收**（lfb 每键事件） | `grep -c pos_input_surface_trigger_feedback src/pos-input-surface.c` → **6**（:214 定义，:267/:416/:556/:799/:834 调用）；`KEY_PRESS_EVENT "key-pressed"` @`:45`；`grep -rn 'ELDEN_OSK\|ffrumble' src data` → **0** |
| S6 | `layout/0002-…terminal-arrows.patch` | 0.46 | 未做 | terminal.json 无方向键；`pos-vk-driver.c` 名字表是上游原有代码 |
| S7 | `layout/0003-…keypad-menu-return.patch`（T49 ①） | 0.46 | **未做** | `grep -n 'purpose_wants_keypad\|menu_add_keypad\|"keypad"' src/pos-input-surface.c` → **0** |
| S8 | `layout/0004-…keypad-menu-key.patch`（T49 ③） | 0.46 | **未做** | `grep -n 'layout-menu\|layout_menu' src/ui/keypad.ui src/pos-keypad.c src/ui/input-surface.ui` → **0** |
| S9 | `layout/0006-…backspace-via-input-method.patch`（PITFALLS #774） | 0.46 | **未吸收**（IM 活跃时单字符退格仍走 vk） | 0.59 `src/pos-input-surface.c:330-331` 仍 `pos_vk_driver_key_down/up (…, "KEY_BACKSPACE", …)`；`delete_surrounding_text` 只在 `:257`（删整词 `MAX(1,len)`）/`:512`/`:526` |
| S10 | `po/0005-…zh-CN-translation.patch` | 0.46 | 未做 | `grep -n zh build/sync-stevia-20261129/po/LINGUAS` → **0** |
| S11 | `sound/0002-…keypress-sound-hook.patch`（非装机件） | 0.46 | **功能已吸收**（lfb `button-pressed`/`key-pressed`） | 同 S5；`grep -rn 'osk-keysound' src data` → **0** |

### 2.4 gmobile（1 逻辑件 / 2 文件）

| # | 文件 | 基线 | 上游 0.7.5 状态 |
|---|---|---|---|
| G1 | `gmobile-elden-20261128/{lenovo,elden.json, lenovo,elden.upstream.json}`（= 在飞 **!131**，sha `4865aa8`） | 0.3.1 | **未含**：`grep -rn -i 'elden\|TB322FC' build/sync-gmobile-20261129/src build/sync-gmobile-20261129/data \| wc -l` → **0**；两个 json 的 key 全在 0.7.5 解析器内（`src/gm-display-panel.c:172/180/301/313/324/335/348/360/371/382`），`corner-radii` 形态已是 `grep -c "display-panels/" data/gmobile.gresources.xml` = 38 条同类登记 |

---

## 3. rebase 实测矩阵（对 v0.59.0 / 0.7.5）

`git apply --check -v` 与 `patch -p1 --dry-run --fuzz=0` **结论一致**（22/22 同判），下表「失败点」取 `patch` 的 hunk 行号（更细）。

| # | 补丁 | git apply | patch --fuzz=0 | 失败 hunk（行号） | 类别 |
|---|---|---|---|---|---|
| P1 | phosh reclaim 0001 | 0 | 0 | —（偏移 +10/+7/+7） | **A** |
| P2 | phosh reclaim 0002 | 1 | 1（单独）→ **0（先打 0001）** | 单独：hunk2@380、hunk3@547 | **A**（带前置） |
| P3 | phosh reclaim main.diff | 0 | 0 | —（零偏移） | **A** |
| P4 | report-supported-scale ×2 | 0 | 0 | — | **A** |
| P5 | monitor power-save（!2005） | 0 | 0 | —（hunk3/4 偏移 −2） | **A** |
| C1 | phoc gesture 0001（日志） | 0 | 0 | —（+4 → `:1482`） | **A** |
| C2 | phoc gesture 0002（!828） | 0 | 0 | — | **A** |
| C3 | phoc honor-any-mode ×2 | 0 | 0 | — | **A** |
| C4 | phoc syncobj | 1 | 1 | hunk3@98（+hunk1/2/4 偏移 3/−1/−21） | **B（0 行代码）** |
| C5 | phoc osk-versiongate | 0 | 0 | —（+1 → `:255`） | **A** |
| S1 | rime/0003 | 1 | 1 | `meson.build`@134、@165；`src/completers/meson.build`@118、@132、@141；`src/pos-completer-manager.c`@22；另有 2 个目标文件**不存在**（gschema 改名、`meson_options.txt`→`meson.options`） | **B（中–大）** |
| S2 | rime/0004 | 1 | 1 | 两个目标文件均不存在（gschema 改名 / 依赖 0003） | **B（小，叠 0003）** |
| S3 | rime/0005 | 0 | 0 | — | **A**（apply 层面；语义上依赖 S1 先落） |
| S4 | rime/0006 | 1 | 1 | `completion-bar.ui`@31；`pos-completion-bar.c`@28、@48、@100；`pos-completer-rime.c` 不存在 | **B（滚动半边 C）** |
| S5 | haptic/0001 | 1 | 1 | hunk1@386 | **C** |
| S6 | layout/0002 | 0 | 0 | —（−24 ×3） | **A** |
| S7 | layout/0003 | 1 | 1 | hunk4@760、hunk5@798（hunk1-3 通过，+208/+215） | **B（小–中）** |
| S8 | layout/0004 | 1 | 1 | `input-surface.ui`@58；`pos-input-surface.c`@665、@1593（`keypad.ui` +9、`pos-keypad.c` +3 均通过） | **B（小）** |
| S9 | layout/0006 | 1 | 1 | hunk1@423（hunk2 +208 通过） | **B（小）** |
| S10 | po/0005 | 1 | 1 | `po/LINGUAS`@1、`po/POTFILES.in`@3（`po/zh_CN.po` 新建文件本身 OK） | **B（极小）** |
| S11 | sound/0002 | 1 | 1 | hunk1@239 | **C** |
| G1 | gmobile elden json | n/a（新增文件） | n/a | —（需在 `data/gmobile.gresources.xml` 加 1 行登记，现有 38 条同类） | **A** |

**计数：A = 12（P1,P2,P3,P4,P5,C1,C2,C3,C5,S3,S6,G1）、B = 8（C4,S1,S2,S4,S7,S8,S9,S10）、C = 2（S5,S11）。**

---

## 4. 失败点逐条定位：是「上下文搬家」还是「接口重写」

### 4.1 B 类 8 件的失败类型与改法要点

| 件 | 0.59 目标位置现在长什么样 | 失败类型 | 改 N 行 / 改法要点 |
|---|---|---|---|
| **C4 syncobj** | `src/desktop.c:92-96` 结构体块内容**同序同字段**，只是对齐空格从 5 个变 8 个（`struct wl_listener        gamma_control_set_gamma;`） | **纯空白（0 语义）** | **0 行代码**：`patch -p1` 后手工落 1 行插入，或 `git apply --recount`/重生成上下文。附判据：`sed -n '95p' build/sync-phoc-20261129/src/desktop.c \| cat -A` 显示 8 空格，而补丁上下文是 5 空格 |
| **S1 rime/0003** | ① `data/sm.puri.phosh.osk.gschema.xml` → **`data/mobi.phosh.osk.gschema.xml`**（schema path `/mobi/phosh/osk/`）② `meson_options.txt` → **`meson.options`** ③ `src/completers/meson.build` 的 sources/libs 段重写（新增 `pos-completer-pipe/uim`）④ `src/pos-completer-manager.c:22` 的 `#ifdef POS_HAVE_VARNAM` 块前多了 pipe/uim include 段 | **文件改名 + 接口重写** | **5 处接线点重放**：gschema 换文件名后改 `Completers.Rime` 键；`meson.options` 加 `rime` feature；`completers/meson.build` 按新列表加 `pos_completer_rime_sources/libs`；manager 按新 `#ifdef` 段加注册。598 行里 `pos-completer-rime.{c,h}` 的**本体可原样搬**（它只依赖 `rime_api.h`），改的是外围 5 处 |
| **S2 rime/0004** | 同 ① + `pos-completer-rime.c` 需 0003 先落 | 文件改名（依赖） | **~5 行**：改 `+++` 路径 + key 名；逻辑 24 行原样 |
| **S4 rime/0006** | `pos-completion-bar.c` 把候选搬进新组件 `PosCompletionsBox`（`ui/completion-bar.ui:37-41` + `pos-completions-box.c:202-222`），`scrolled_window` 上游自带 `:34/:48/:290` | **接口重写**（候选容器抽成独立 widget） | **~60 行**：page_prev/next 两个按钮要重做成 `pos-completions-box` 的方法（或直接丢——滚动可达已由上游 `GtkScrolledWindow` 吸收，只剩页码按钮是我们要的） |
| **S7 layout/0003** | `menu_activated` 在 0.59 **一函数拆二**：`menu_add_layout()`(`:870-884`) + `menu_add_emoji_picker()`(`:887-897`) 建项；`menu_activated()`(`:902-940`) 只做弹窗定位；布局切换另在 `select_layout_change_state()`(`:956-994`)，`"emoji"` 分支在 `:982` | **接口重写（函数拆分/改名）** | **~15 行**：补丁 hunk4 的 `menu_add_keypad(self)` 落 `menu_add_layout(osk_terminal)`(`:928`) 之后；hunk5 的 `"keypad"` 分支落 `select_layout_change_state()` 的 `"emoji"` 分支（`:982`）之后。逻辑原样 |
| **S8 layout/0004** | `input-surface.ui:61-64` PosKeypad 只有 `done`/`key`，且 key 的 handler 已改名 **`on_keypad_key_symbol`**（补丁写的是 `on_osk_key_symbol`）；`pos-input-surface.c` 的 `gtk_widget_class_bind_template_callback` 段到 `:876-889` | **上下文搬家 + 1 个符号改名** | **~6 行**：ui 里加 `layout-menu-requested`（handler 名照补丁新名）；`pos-keypad.c` 的 4 个 hunk 全过（+3），只需在 `pos-input-surface.c` 重放 2 个新增块 |
| **S9 layout/0006** | `pos_input_surface_submit_symbol()`(`:585-636`) 拆出来了：退格走 `pos_input_surface_handle_backsapce()`(`:318-332`)，非词模式仍 `KEY_BACKSPACE` vk(`:330-331`)；keypad 路径 `on_keypad_symbol_pressed()`(`:821-835`) 仍 `send_string` | **接口重写（函数拆分）** | **~10 行**：在 `handle_backsapce()` 里加 `if (im_active) pos_input_method_delete_surrounding_text(...,1,0,TRUE)`；keypad 路径同样在 `on_keypad_symbol_pressed()` 加分支 |
| **S10 po/0005** | `po/LINGUAS` 已重排（含 20 条新增语言）；`po/POTFILES.in:3` 段变了（新增 `data/completers/*.desktop.in`） | **上下文搬家** | **2 行**：`zh_CN` 插到 LINGUAS 字母序位；`src/ui/keypad.ui` 插到 POTFILES 对应段。翻译本体 68 行原样 |

### 4.2 C 类 2 件（上游语义已废）

- **S5 haptic/0001**：0.59 已有 `pos_input_surface_trigger_feedback()`（`:214-224`）且 5 处按键路径都触发 `KEY_PRESS_EVENT`；`grep -rn 'ELDEN_OSK\|ffrumble' src data` = **0**。结论 = **上游 lfb 已覆盖「每键震动」这一语义，本补丁作废**（保留唯一理由：坚持走 `/dev/input/event2` 自驱 ffrumble，且不接受 lfb 主题链——非必要）。
- **S11 sound/0002**：目标函数 `pos_input_surface_notify_key_press()` 在 0.59 **已不存在**（被 `trigger_feedback(self, event_name)` 取代），补丁的 `/usr/local/bin/osk-keysound` 自驱链上游无对应。同上：默认作废；若要保留自定义音效链，则降级为「挂到 `trigger_feedback` 的 B 类小改」。

### 4.3 一处必须修正 lane H 的结论（重要）

lane H 的报告（`archive/20261219-reports-old/upstream-sync-phosh-20261129.md` §3.1）把 **phosh reclaim 0002 判为「中 0.5–2 h：hunk2 的 173 行新增块要按 0.59 行号重排」**。实测不是：

```
$ cd build/sync-phosh-20261129 && git apply --check P2     → FAIL（hunk2@380 / hunk3@547）
$ cp src/rotation-manager.c /tmp/rmcheck/src/ && cd /tmp/rmcheck
$ patch -p1 -N --fuzz=0 < …/0001-…reclaim….patch           → 3 hunks OK（+10/+7/+7）
$ patch -p1 -N --dry-run --fuzz=0 < …/0002-…reclaim….patch → 4 hunks OK（+10/+7/+7）   ← 全绿
```

原因：**0002 是 0001 的下一枚提交**（hunk3 删掉的正 `notify::g-name-owner` 连接是 0001 加的），所以单独打必然失败，叠打零手工。同一结论在 0.46 基线上复现（`/tmp/rm046` 同样全绿）⇒ **P2 的成本从「0.5–2 h」修正为「0」**，只是投递时必须两枚一起（或直接用 P3 `main.diff` 单枚）。

---

## 5. 阻碍量化（核心）

### 5.1 三条分母不同的数字

| 口径 | 数 | 说明 |
|---|---|---|
| 我方补丁/MR 逻辑件 | **22**（25 文件 − 3 对重复形态） | 另加 6 条**文本件**（issue/MR 评论草案 `patches/upstream/phosh-u1..u6`，非代码，不参与 apply 判定，见 §5.4）；另加 1 条**本次新立项**（§6.4 keypad 字面量，不属存量） |
| 对 **0.59 / 0.7.5** 落地：A / B / C | **12 / 8 / 2** | A=55%、B=36%、C=9% |
| 对 **0.46 / 0.3.1** 落地：apply 干净 | **14 / 22** 单独干净 + **3 件叠打后干净**（= 17/22）；4 件打不进；1 件 n/a | 见 §5.2 交叉表 |

### 5.2 同一批补丁 × 两个基线的交叉表（这就是「落后」的价格标签）

| | 只对 **0.46** 干净 | 两边都干净 | 只对 **0.59** 干净 | 两边都不干净 | n/a |
|---|---|---|---|---|---|
| 件数 | **11**（stevia 全部 11 件；其中 rime/0004、rime/0006 需叠在 rime/0003 上才干净） | **6**（reclaim 0001/0002、main.diff、monitor power-save、gesture 0001/0002） | **3**（honor-any-mode、report-scale、versiongate） | **1**（syncobj） | 1（gmobile） |
| 含义 | 这 11 件是「按 0.46 写的」⇒ 对 0.59 要重写 9 件 | 版本无关（上下文稳定） | **它们修的 bug 在 0.46 里不存在** ⇒ 按 0.46 投必被 NACK | 作者基线与两版都不同（0.55/0.58） | 新增文件无基线 |

**读法（这就是答案）**：
- 「落后 19.5 个月」**不阻碍** 12/22（A 类），也**不阻碍** 3 件「只对 0.59 干净」的（它们本来就该对 main 投）。
- 真正被落后卡住的是 **stevia 11 件**：其中 **9 件**对 0.59 打不进，**2 件作废**。
- 反向代价更值得记：如果为了「和发行版对齐」而把 4 件 main 口径的补丁（honor-any-mode ×2、report-scale ×2）改写成 0.46 口径，**等于重写一个不存在的 bug 的修复**（§6.1 有实测判据）。

### 5.3 工作量账（B 类 8 件合计）

| 件 | 需改行数（估） | 依据 |
|---|---|---|
| C4 syncobj | 0 行代码（1 行上下文） | 空白对齐，§4.1 |
| S10 po/0005 | 2 | 2 个插入点 |
| S2 rime/0004 | ~5 | 路径/key 名 |
| S8 layout/0004 | ~6 | 3 个新增块重放 |
| S9 layout/0006 | ~10 | 1 个新增块重放 |
| S7 layout/0003 | ~15 | 2 个新增块落 `menu_add_layout`/`select_layout_change_state` |
| S4 rime/0006 | ~60 | 候选容器已抽成 `PosCompletionsBox` |
| S1 rime/0003 | ~250–350（外围 5 处接线；`pos-completer-rime.{c,h}` 本体 ~500 行可原样搬） | §4.1 |
| **合计** | **≈350–450 行手工改动，`rime/0003` 占 2/3 以上** | |

### 5.4 6 条文本件（不进 apply 矩阵，但属「上游化清单」）

| 件 | 形态 | 状态（README 原话） |
|---|---|---|
| u1 | gmobile **!131**（已提交） | 「**已提交（不是待投件）**…`opened` / `draft=false`，sha `4865aa8`，2 notes」 |
| u2 | phosh issue 草案 | 「草案齐…但**优先级被用户裁决降级**」；`grep -rn 'home-drag-threshold\|animation-speed' build/sync-phosh-20261129` = 0 命中 ⇒ 0.59 未做 |
| u3 | phoc **!828** 评论 | 「**BLOCKED** —— 缺一份设备实测数据」；0.59 `accept_off` 0 命中 |
| u4 | phoc **#293** 评论 | 「**BLOCKED** —— 缺设备实测的步进量化」 |
| u5 | phoc **#125** 评论 | 「文案齐（READY），但**建议 HOLD**」 |
| u6 | phoc **#385/#376** 评论 | 「**BLOCKED** —— 两件的『诉求真实性』都要用户/人手裁决」 |

⇒ 上游化清单的真实形状：**6 条代码 MR 体（1 条已投、其余待投）+ 5 条非代码文本件（4 条 BLOCKED/HOLD）**，不是「6 个 MR」。这条也解释为什么「投递顺序」问题在代码侧只有 4 个候选（phoc honor-any-mode、phosh report-scale、phosh MR !2005、gmobile !131 已在飞）。

---

## 6. 「按 0.46 投」vs「按 0.59 投」：两个候选的差异清单

### 6.1 候选 A：phoc `output: Honor any requested mode`（1 行，最可能先发）

| 维度 | 按 **0.46** 投 | 按 **0.59** 投 |
|---|---|---|
| 目标函数 | **不存在**：v0.46.0 全树无 `phoc_output_config_head_to_output_config()`；0.46 的 config 应用路径是 `output_manager_apply_config()`（`v0.46.0:src/output.c:1763`），直接 `wlr_output_state_set_mode (&pending, config_head->state.mode)` 当 `config_head->state.mode != NULL`（`:1806-1808`） | `src/output.c:1938` `phoc_output_config_head_to_output_config()`，谓词在 `:1946` |
| 结构体字段 | 0.46 无 `PhocOutputConfig` 的 head→config 转换（`PhocOutputConfig` 只在 `state_set_mode`/`phoc_config_get_output` 出现，3 处） | `oc->mode.{width,height,refresh_rate}`（`:1947-1949`）→ `phoc_output_fill_state()` `:810-821` 用 `set_custom_mode` + mode 匹配 |
| 补丁能否 apply | **不能**：`patch --fuzz=0` → `Hunk #1 FAILED at 1943`（0.46 的 output.c 2394 行里没有这段） | **能，零偏移**（§3 C3） |
| reviewer 会看到什么 | 「你改的代码在 main 不存在」→ 直接 NACK；而且这个 bug 是 **0.46 之后**由 `47099669 ("output: Actually handle preferred mode")` 引入的**回归** | 「修的是 main 上的回归」→ 正常 review |
| 结论 | **这条路不存在**（`patches-userland/README.md` 自己写的是「phoc 0.55.1」基线，不是 0.46） | **正确路线**：对 main 提交，本机回移基是 **0.55.1**（不是 0.46） |

### 6.2 候选 B：stevia T49「数字键盘按 ABC 后回不到数字面板」（`layout/0003`）

| 维度 | 按 **0.46** 投 | 按 **0.59** 投 |
|---|---|---|
| 目标文件 | `src/pos-input-surface.c`（0.46 版 1 个函数里同时建菜单项 + 切布局：`menu_activated`） | 同文件，但 **+747/−184** 重写（`git diff --numstat v0.46.0 v0.59.0 -- src/pos-input-surface.c`） |
| 函数名 | `menu_activated`（建项 + 切换 + 弹窗定位都在里面） | **一拆三**：`menu_add_layout()`(`:869`)、`menu_add_emoji_picker()`(`:887`)、`menu_activated()`(`:902`，只剩弹窗) + `select_layout_change_state()`(`:955`，布局切换，`"emoji"` 分支 `:982`) |
| 结构体/枚举 | `PosKeypad` 只有 `KEY`/`DONE` 两信号；`self->keypad` 成员同名 | 同（`pos-keypad.c:39-43` 仍 `KEY, DONE`）⇒ **接口没变，函数拆了** |
| 补丁 | 0.46 上 5 hunk 全绿（−14 偏移） | 1-3 绿（+208/+215），4/5 FAIL |
| 工作量差 | 0（现值） | ~15 行重放（两个新增块） |
| reviewer 会看到什么 | 对 0.46 分支的补丁：上游没有 0.46 分支（只维护 main），**等同废弃** | 一个 15 行的干净补丁：菜单多一项 `Keypad` + 布局切换多一个分支 |

### 6.3 候选 C（对照）：phosh T53 reclaim —— 落后**不影响**的例子

| 维度 | 0.46 | 0.59 |
|---|---|---|
| `src/rotation-manager.c` 两版差异 | — | **仅 39 行**（`git diff --stat v0.46.0 v0.59.0 -- src/rotation-manager.c` → `39 +++/---`）：新增 `is_phone()` helper（`:66`）、`match_orientation()` 的锁定判断改写（`:112`）、`fixup_lockscreen_orientation()` 去重（把 `is_phone()` 提出来）、`g_settings_bind` 折行 |
| 我们补丁碰的函数 | `claim_or_release_accelerometer`（:207/:213）、`constructed`（:470，信号连接 :500/:506）、`dispose`（:514） | 同名同签名（`:294`、`:470`（:500/:506）、`:514`）⇒ **API 零变化** |
| apply | 叠打全绿（+10/+7/+7） | 叠打全绿（+10/+7/+7，位置 :390/:681/:699） |
| 结论 | 两版都能落；**语义差异 0** | 同上 → 这件的「落后成本 = 3 个 hunk 的行号偏移」 |

### 6.4 候选 D（本次新发现，**最应该第一个投**）：上游 0.59 **现存** bug —— keypad 退格把 `"KEY_BACKSPACE"` 当字面量提交

`src/pos-keypad.c:109` 把键**名**当**符号**传出去：
```c
static void on_backspace_clicked (PosKeypad *self)      /* 0.59 :107-110，0.46 :104-107 完全相同 */
{  symbol_clicked (self, "KEY_BACKSPACE");  }
```
而 `src/pos-input-surface.c:822-835` 的 `on_keypad_symbol_pressed()` 在 **IM 活跃**时走 `pos_input_method_send_string (self->input_method, symbol, TRUE)`（`:827`）⇒ **字符串 `"KEY_BACKSPACE"` 被当正文提交进输入框**；只有 IM 不活跃时才走 vk 驱动（`:830-831`）。

| 维度 | 实测 |
|---|---|
| 0.59.0 是否仍有 | **是**：`grep -n 'KEY_BACKSPACE' build/sync-stevia-20261129/src/pos-keypad.c` → `:109` |
| 0.46.0 是否也有 | **是**：`git show v0.46.0:src/pos-keypad.c \| grep -n KEY_BACKSPACE` → `:106`；`on_keypad_symbol_pressed()` 两版**逐字相同** |
| 触发条件 | 任意输入法活跃 + 数字键盘退格 ⇒ 输入框里出现 `KEY_BACKSPACE` 字样 |
| 是否需要版本对齐 | **不需要**。两版同代码 ⇒ 按 main 投、本机任意旧树回移都成立 |
| 最小修法 | `on_keypad_symbol_pressed()` 里 `KEY_*` 前缀先走 vk 路径（3–5 行），或 `pos-keypad.c` 改用信号而非字符串（更大，属设计选择） |
| 我方是否已有代码 | 有：`layout/0006`（S9）的 keypad 半边就是修这个，但它把「主布局退格改走 IM」与「keypad 退格别交字面量」**捆在一个补丁**里 ⇒ **建议拆出一个 3–5 行的独立 MR**（这是本次盘点里唯一「我们比上游多知道一个真 bug + 有现成代码 + 零版本依赖」的项） |

> 台账口径：此项**不属存量 22 件**（它是新立项）；计入后上游化清单 = **23 条代码项**（A 13 / B 8 / C 2）。


---

## 7. 可行性建议（5 条 + 捷径）

**B1（捷径，最优先）「对 main 写、本机对旧树回移」已然可行，不必等版本对齐。**
证据：6 件两边都干净 + 3 件只对 0.59 干净 = **9/22 与版本无关**；`patches-userland/upstream/` 两件与 `phosh-reclaim/upstream-main/` 一件本来就是 main 口径。**本机回移基要按仓写清**：phoc = 0.55.1/0.58.0（`build-phoc-arm64.sh:14`），phosh reclaim = 0.46.0 源包，stevia = 0.46.0 原树。**不要**为了「和 Debian 包对齐」把 main 口径补丁改写成 0.46 口径（§6.1：会重写一个不存在的 bug）。

**B2 投递顺序（按「零风险 + 先易后难」，每步是否先升版本一栏写清）**
0. **（新立项）stevia `pos-input-surface: Don't submit "KEY_BACKSPACE" as text from the keypad`**（§6.4，3–5 行）→ **不需升版本**（0.46/0.59 同代码）。理由：唯一「真 bug + 现成代码 + 零版本依赖」的件，审核通过概率最高，且不牵连我们其他补丁的口径。
1. **phoc `output: Honor any requested mode`**（1 行，对 0.59 零偏移）→ **不需升版本**；本机回移基 0.55.1。先开 issue 再提 MR（`patches-userland/upstream/README.md` §1 已备好文案，但需把「phoc 0.55.1 tested」改成「main / 0.59.0 tested」）。
2. **phosh `monitor-manager: Report a scale in the advertised list`**（对 0.59 零偏移）→ **不需升版本**。注意 0.59 把 `build_mode()` 抽出来了，我们的 hunk1 正好插在它后面（`:423` 上下文），说明这份草案天然是 main 口径，可直接用。
3. **phosh MR !2005（power-save）第 3 轮**：对 0.59 只需 hunk3/4 偏移 −2；**不升版本**即可 force-push 到现有 MR 分支。
4. **gmobile !131**：已在飞，只需把 `lenovo,elden.json` 换成 `corner-radii` 形态（`lenovo,elden.upstream.json` 已是）→ **不需升版本**。
5. **stevia `rime/0003`（+ 0004/0005/0006）**：**唯一需要先做版本决策的一件**。两条路：(a) 先评估上游新的 **pipe completer**（`mobi.phosh.osk.Completers.Pipe command`，`data/mobi.phosh.osk.gschema.xml:122`）能否直接顶上 RIME 前端进程 → 若能，`rime/0003` 从 597 行降到「一个 pipe 后端脚本 + 一条 gsettings」，**不用碰 pos-input-surface.c**；(b) 若必须 in-tree completer，则按 §4.1 的 5 处接线点重放（~250–350 行），此时才需要把本机 stevia 升到 0.59 才能验证。**建议先做 (a) 的可行性实验再决定是否升版本。**

**B3 T49 两枚（`layout/0003`+`0004`）与 `layout/0006`、`po/0005` 走「本机留 0.46 版、上游投 0.59 版」双轨**：合计 ~33 行重放，比重写小两个数量级；它们 100% 未吸收（§2.3 grep 0 命中），投递价值最高（用户可感知：数字键盘回不去 = 真实 bug）。

**B4 立刻清理两件 C**：`haptic/0001`、`sound/0002` 从「装机必打 9 枚」清单里摘掉（上游 lfb 已覆盖），同步改 `scripts/ime-single-stack.sh` 的 C8 判据（现判 `strings | grep -c ELDEN_OSK_HAPTIC`，换 0.59 后该判据语义失效）。**这两个动作与版本无关，今天就能做。**

**B5 「落后」在判据层还有一个隐性成本（与补丁无关）**：schema 从 `sm.puri.phosh*` 迁到 `mobi.phosh*`（0.59 `data/` 只剩 `mobi.phosh.shell.gschema.xml`；stevia 是 `mobi.phosh.osk.gschema.xml`）。仓内引用旧名的文件：`grep -rl 'sm\.puri\.phosh' --include='*.sh' --include='*.md' --include='*.py' --include='*.patch' scripts/ patches-userland/ rootfs/ packaging/` = **15 个**，其中 `.osk` 相关 **10 个**；这些脚本/判据在升 0.59 后会**静默变空串**（`gsettings get` 报 schema 不存在 + `2>/dev/null` 吞错）。升版本当天必须同批改。

**没有「不升版本也能推进上游化」以外的第二条捷径**：A 类 12 件全部可「对 main 提交 + 本机旧树回移」双轨运行，这就是捷径本身；唯一吃版本的是 stevia 的 8 件 B + 2 件 C，而其中 4 件（po/0005、layout/0003、layout/0004、layout/0006）的重放**不需要编译 0.59 才能写**，只需要能编 0.59 才能验——所以「写」可以现在做，「验」要等版本。

---

## 8. 命令总表（可逐条复现）

```sh
R=/home/xuqianhui/y700-elden
# 双命令判定（在对应 sync 树内，补丁必须绝对路径 —— build/ 是符号链接）
cd $R/build/sync-phosh-20261129   && git apply --check -v $R/patches-userland/<p> ; patch -p1 -N --dry-run --fuzz=0 < $R/patches-userland/<p>
cd $R/build/sync-phoc-20261129    && …   # C1,C2,C3,C4(syncobj),C5(versiongate)
cd $R/build/sync-stevia-20261129  && …   # S1..S11
# 叠打验证（P2 / S2 / S4 这类「系列第二枚」）
cp build/sync-phosh-20261129/src/rotation-manager.c /tmp/rmcheck/src/ && cd /tmp/rmcheck \
  && patch -p1 -N --fuzz=0 < …/0001-*.patch && patch -p1 -N --dry-run --fuzz=0 < …/0002-*.patch   # 4/4 hunks OK
# 0.46 对照基线（v0.46.0 / v0.3.1 已浅取 tag）
git -C build/sync-phosh-20261129 archive v0.46.0 | tar -x -C /tmp/base/phosh
git -C build/sync-phoc-20261129  archive v0.46.0 | tar -x -C /tmp/base/phoc
git -C build/sync-gmobile-20261129 archive v0.3.1 | tar -x -C /tmp/base/gmobile   # stevia 0.46 原树 = /tmp/osks/phosh-osk-stub-0.46.0
# 版本差（跨大版本的真实 delta）
git -C build/sync-phosh-20261129 diff --stat v0.46.0 v0.59.0 -- src/rotation-manager.c src/monitor-manager.c src/monitor/monitor.c
git -C build/sync-phoc-20261129  diff --stat v0.46.0 v0.59.0 -- src/layer-shell-effects.c src/output.c src/desktop.c src/input-method-relay.c
git -C build/sync-stevia-20261129 diff --numstat v0.46.0 v0.59.0 -- src/pos-input-surface.c src/pos-completion-bar.c
```

---

## 9. 边界与残差（诚实清单）

0. **本 lane 的工作区足迹**：只新增本文件（`?? archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md`）。仓根 ` M INDEX.md` / ` M TASKS/NEXT.md` 是**其它 lane（父代理 round-4 摘要）所为**，不是本 lane；`build/sync-phoc-20261129` 的 14 条未跟踪项（`subprojects/`、`xorg-server-21.1.18/`、`libXfont2-2.0.7/` 等交叉构产物）与 `build/phoc-baseline-20261129` 的 ` M src/layer-shell-effects.c` 均为**本 lane 动手前已存在**（本 lane 从未在该树执行过非 `--check`/非 `--dry-run` 的 apply）。判据：`git -C build/sync-{phosh,stevia,gmobile}-20261129 status --porcelain \| wc -l` → **0/0/0**（这三棵本 lane 跑过全部 stevia/phosh 判定的树干净）。

1. **只读边界**：未 apply 到任何工作树（全部 `--check` / `--dry-run`）；未改 `TASKS/` `INDEX.md` `patches/`；未投递、未联网发帖。
   对 `build/sync-*` 浅克隆**新增了 4 个 tag 的深度 1 fetch**（`v0.46.0` ×3、`v0.3.1` ×1）用于跨版本 diff —— 只加 git 对象，未动工作树；`/tmp/base/*`、`/tmp/rmcheck`、`/tmp/rm046`、`/tmp/osk046s` 为临时对照树。
2. **未编译验证**：本报告只判「apply 与语义是否对上 0.59」，**A 类「可直接用」指补丁落位干净 + 调用 API 在 0.59 仍存在**；不等于「编过 / 跑过」。逐条已核 API 存在性的只有 P2/P3（`phosh_dbus_sensor_proxy_call_claim/release_accelerometer` 0.59 `:207/:213`）、C4（`phoc_renderer_get_wlr_renderer`/`render-private.h` 0.59 在），其余 A 类需在编译门补。
3. **B 类行数是估算**（按失败 hunk 数 + 目标结构），不是实测改完 diff；`rime/0003` 的 250–350 行区间上界取决于是否改走 pipe 路线（本方未决策，属产品判断）。
4. **未核 !828 / #293 等上游 issue 的最新 note**（无 token、本轮不做网络取证）；「0.59 未含」是**代码层实测**，不等于「上游没人在做」——`!828` 的 milestone 0.60.0 写在补丁头注里（`phoc-gesture-20261129/0002:3-5`）。
5. **lane H 结论修正一处**（§4.3，P2 成本 0.5–2 h → 0）；lane H 其余数字（phosh 0001 PASS、phoc 4 件、stevia 2 PASS）与本次实测一致，未发现其它冲突。
6. **`build/phoc-baseline-20261129` 是 0.46 对照树（`meson.build:2 version: '0.46.0'`），不是设备在版**——设备在版 phoc 是自编 0.58.0（§1）。这是本报告与 lane H 报告在「基线」上的唯一实质分歧点，判据已列。

## 9. 父代理复核（2026-11-29 13:0x CST）

1. **复核确认（采信）**：stevia 0.59 的 keypad 字面量 bug 确实仍在，逐行核过 `build/sync-stevia-20261129/src/pos-keypad.c:105-109`
   （`on_backspace_clicked` → `symbol_clicked (self, "KEY_BACKSPACE")`）与 `src/pos-input-surface.c:826-830`
   （IM 活跃时 `pos_input_method_send_string (self->input_method, symbol, TRUE)`）⇒ **`KEY_BACKSPACE` 作为正文串提交**。
   与 lane H 的独立判断一致（两 lane 双证），可作为**零版本依赖的第一件上游 MR**。
2. **纠正（不采信）**：§2 的「设备在版 phoc 0.58.0，落后 1 个小版本」**不成立** —— 该结论引用了
   `scripts/build-phoc-arm64.sh:8` 的 **2026-11-11 旧注释**。2026-11-29 实测（`dpkg-query -W phoc` = `0.46.0-1`、
   `scripts/phosh-gesture-metrics.sh` 的 `WLROOTS_VERSION=0.18.2-3`、在役件 `500e32cd…` 由 0.46 源树编出）
   ⇒ 设备 phoc = **0.46.0**，与上游 0.59 是 **13 个小版本**跨度；`phosh 0.46.0-3+deb13u1`、`phosh-osk-stub 0.46.0`、`libgmobile 0.3.1`。
   **影响**：A/B/C 分类与逐条 rebase 结论**不受影响**（它们只依赖补丁与上游源码），但「落后 19.5 个月只成立于 Debian 包版本」这句要改成
   「落后是真实的（0.46→0.59），只是**卡点只有 stevia 9 件**（约 350–450 行）」。旧脚本注释已在同轮修正。
3. **未复核**：B 类的行数估算、`rime/0003` 上界（产品决策）；A 类未编译/未上机（与本报告 §8 的诚实边界一致）。
