# T98 修法：点输入区重新呼出 OSK（phoc+stevia 两件套）· 2026-12-03

> 立项 `TASKS/next/T98.md`（用户反馈 #7 / `archive/20261219-reports-old/osk-user-feedback-20261203.md` §3）。
> 本轮性质：**只写仓内文件 + 交叉编件**；未 commit/push、未外发、未写设备（只读 ssh 取了两条 sha256/路径读数）。
> 槽位：`090242-2252882-y700-elden_t98-phoc-stevia`（申请 -j12，收工已 drop）。
> 交付：`patches-userland/phoc-t98-20261203/`（新目录，README+0001+verify.sh）、`patches-userland/stevia-059-rebase-20261202/13-ime-activate-on-press.patch`、
> `out/phoc-t98-20261203/phoc`、`out/stevia-t98-20261203/phosh-osk-stevia`。

## 0 三行结论

1. 任务书给的**候选①（stevia 隐藏时主动 deactivate 会话）在协议层不可实现**，且按源码推算会「收起后被立刻弹回」：
   `zwp_input_method_v2` 没有 deactivate 请求（只有 compositor→IM 的 activate/deactivate 事件），
   而 IM 唯一能用的替代动作（destroy+rebind）会依次触发 phoc 的 `send_leave` 与 `send_enter` ⇒ foot 立刻重发 `enable`。
   已在开工时上报并取得裁决：**改做 phoc+stevia 两件套**（phoc 在按下「输入法已启用」的 surface 时重发 `activate`，stevia 把它解释为「重新显示」）。
2. 两件已出、静态自检（含 3 条变异测试）全绿：phoc `82c0c595…`（max GLIBC 2.38、NEEDED 17 项全可解析）、
   stevia `1cff4249…`（max GLIBC 2.34、NEEDED 21 项全可解析）。**两件必须同轮上机**。
3. 上机验收 = 收起后「点输入区 ⇒ `Visible` 1 s 内 true」**且**「点非输入区 ⇒ 仍 false」（阴性对照）；回滚见 §5.3。

## 1 判定链（为什么「隐藏时要让客户端重来一次」，以及为什么只能 phoc 做）

> 机制本轮的**机判复现**已完成：`archive/20261219-reports-old/t98-experiment-20261203.md`（父代理上机）——
> `SetVisible false` 后 `tap` foot 输入区 ⇒ `Visible` 仍 `false`（缺陷复现）；overview 里点 foot 缩略图（真焦点变化）⇒ `Visible true`（回来）。
> 本文的判定链是对该读数的源码归因。

### 1.1 现象链（三处源码，行号现查）

| # | 环节 | 读数 |
|---|---|---|
| 1 | 客户端只认「enter」 | foot 1.28.0（`sources.debian.org` 源码）`ime.c:55-81 enter()` → 无条件 `ime_enable()`（`:414-450` 发 `enable()+set_content_type+set_cursor_rectangle+commit()`）；`leave()` → `ime_disable()`。`ime_enable()` 的前置只查 `seat->ime_focus != NULL`（由 enter 设置）与 `term->ime_enabled`（`:1412` 恒 true） ⇒ **焦点不变就永远不会再发 enable** |
| 2 | 指针按下不改输入意图 | foot `input.c` 全文无 ime 相关代码 ⇒ 点输入区对 foot 的 IME 状态机无影响（T98「候选②」正是补这一刀，属上游改法） |
| 3 | compositor 侧入口只有两条 | ① `src/input-method-relay.c:269-292 handle_text_input_enable` → `activate_osk()`，但 `:286-289` 有版本闸：`wl_resource_get_version >= ZWP_TEXT_INPUT_V3_SHOW_INPUT_PANEL_SINCE_VERSION(=2)` 直接 return（给 v2 客户端留 `show_input_panel` 那条路）；**foot 绑的是 v1**（`foot wayland.c:1636` `const uint32_t required = 1`）⇒ foot 走的是这条 enable→activate 路，正是「焦点进入才弹、之后不再弹」的来源；② `:294-315 handle_text_input_show_input_panel`（text-input-v3 接口 v2 的请求，GTK 系客户端可发）。两条都与「按下输入区」无关 |
| 4 | IM 侧无主动权 | `input-method-unstable-v2` 请求只有 grab_keyboard/release/commit_string/set_preedit_string/delete_surrounding_text/commit/get_input_popup_surface/destroy；`activate`/`deactivate` 都是**事件** ⇒ stevia 无法「deactivate 会话」 |

⇒ 用户看到的「下滑收起后再点输入区不回」，根因 = **没有任何实体在「用户又按下输入区」这个时刻发出输入意图**。
真正能发这件事的只有 compositor（`wlr_input_method_v2_send_activate` 是 compositor→IM 的唯一通路）。

### 1.2 为什么不能照候选① 用 destroy+rebind 冒充 deactivate

`phoc:190-210 handle_im_destroy`（`:203` = `wlr_text_input_v3_send_leave`） 确实会对已聚焦 text-input 发 `wlr_text_input_v3_send_leave()`（客户端看到 leave），
但紧接着 `:504-541 relay_handle_new_input_method` 在**新 IM 一绑定**就 `send_enter(pending_focused_surface)`（`:536-539`）（`handle_im_destroy` 已把 focus 存成 pending）。
foot 的 `enter()` 一到就重发 `enable` → phoc `activate_osk` → stevia 又把键盘弹回来。
即：**离开+重进是背靠背的，用户的下滑会被瞬间撤销，而「点输入区」仍然没有任何事件**（`ime_focus` 已被 leave 清空）。
唯一能让它「看起来能收起」的办法是再吞掉那次 activate，可那样点输入区依旧没事件 ⇒ 等于没修，故不采用（裁决记录见本轮 intercom：选项 (c)/(d) 被否）。

### 1.3 采用的修法形状

- **phoc**：在按下路径上，若「按到的 surface 正是输入法已启用的那个 text-input 的 focused surface **且** 它 `current_enabled`」⇒ 重发一次 `activate`（复用现成 `activate_osk()`：`send_activate` + `im_done` + `elevate_osk`）。
- **stevia**：`activate` 到达时，若**已经 active 但 surface 被隐藏**（= 用户下滑/SetVisible(false) 之后的常态），就把 surface 重新显示；
  首次 activate 仍走原来的 `active → surface-visible` 绑定，行为不变。

两侧合起来 = 「点输入区 ⇒ 输入意图刷新 ⇒ 键盘回来」，且这套逻辑对所有客户端成立（不只是 foot；GTK 应用手动收起后同样受益）。

## 2 补丁摘要

### 2.1 `patches-userland/phoc-t98-20261203/0001-input-method-activate-on-press.patch`（123 行，3 文件）

基线 = `~/elden-cache/wt/phoc-059-rebase-20261202` HEAD `0edc953`（= 在役 phoc `9e422d7b…` 的源码树）。

```c
/* src/input-method-relay.c，新函数（插在 is_enabled() 与 im_submit() 之间） */
void
phoc_input_method_relay_im_activate (PhocInputMethodRelay *self, struct wlr_surface *surface)
{
  PhocTextInput *text_input;

  g_return_if_fail (self);
  g_return_if_fail (surface);

  /* Only for surfaces the input method is enabled for: pressing anywhere else
   * (or a surface whose client disabled its text input) must not pop up a
   * keyboard. */
  if (!self->input_method || !phoc_input_method_relay_is_enabled (self, surface))
    return;

  text_input = relay_get_focused_text_input (self);
  if (!text_input)
    return;

  g_debug ("Press on %p: activating the input method", (void *)surface);
  activate_osk (text_input);
}
```

- **阴性对照靠既有谓词**：`phoc_input_method_relay_is_enabled()`（`input-method-relay.c:687-705`）要求
  `wlr_surface_get_root_surface(focused_surface) == wlr_surface_get_root_surface(surface)` **且** `text_input->input->current_enabled`。
  不满足 ⇒ 本函数在 `activate_osk()` 之前返回 ⇒ 按非输入区、按到客户端自己 disable 了 text-input 的区域（视频控制条之类）都不弹键盘。
- 调用点两条（各 1 行，都紧贴既有 `phoc_input_method_relay_im_submit()`）：
  `src/cursor.c:1423-1436`（`phoc_cursor_press_button()`，仅 `state == WLR_BUTTON_PRESSED` **且**没被 shell-reveal 手势吃掉；`phoc_handle_shell_reveal()` 的返回值提成局部变量 `shell_revealed`，对原 `send_pointer_button` 语义不变；覆盖鼠标/触摸板/触控笔/触摸仿真）、
  `src/cursor.c:1639-1644`（`phoc_cursor_handle_touch_down()`，覆盖本机触摸屏）。
- 无状态、无新字段：重复 activate 对「键盘已可见」无害（下方 stevia 侧会因 `visible==TRUE` 直接返回）。

### 2.2 `patches-userland/stevia-059-rebase-20261202/13-ime-activate-on-press.patch`（142 行，2 文件）

- `src/pos-input-method.c`：新增 `PosInputMethod::activate` 信号（gtk-doc 注释随代码），在 `handle_activate()` **早退之前**发出
  ⇒ 「已经 active 的重复 activate」也可见（原来的 `if (self->pending->active == TRUE) return;` 会把它吞掉）。
  只加信号、不改 active 语义 ⇒ `active` 仍严格反映协议 apply 后的状态，其它消费方（含 phosh 镜像）不受影响。
- `src/pos-app.c`：把原来 `set_surface_prop_surface_visible()` 里的三道门控（`screen-keyboard-enabled` / activation-filter / hw-tracker）
  提成 `input_surface_can_show()`（行为等价，`POS_DEBUG_FLAG_FORCE_SHOW` 早退分支保持原样），新增

```c
static void
on_input_method_activate (PosInputMethod *im, PosApp *self)
{
  /* 只有「重复 activate」有意义：已 active 但 surface 被人为隐藏；首次 activate 走 active→surface-visible 绑定 */
  if (!pos_input_method_get_active (im))            return;
  if (pos_input_surface_get_visible (self->input_surface)) return;
  if (!input_surface_can_show (self))               return;
  pos_input_surface_set_visible (self->input_surface, TRUE);
}
```

  并在 `create_input_surface()` 里 `g_signal_connect_object (im, "activate", …)`。
  三道判据缺任一条的后果：少了第 1 条 ⇒ 首次 activate 被劫持（时序改变）；少了第 2 条 ⇒ 键盘可见时的每次点击都白跑一遍动画路径；
  少了第 3 条 ⇒ 屏键被禁用/接了硬件键盘时仍会弹（门控失守）。

## 3 构建读数（全部本机交叉编，未上机）

开编前 `build-slot take y700-elden:t98-phoc-stevia --jobs 12`（预算 26，余量只给了 12），收工 `drop 090242-2252882-y700-elden_t98-phoc-stevia`。

| 件 | 命令 | 结果 | max GLIBC | NEEDED | `preinstall-soname-check.sh` |
|---|---|---|---|---|---|
| `out/phoc-t98-20261203/phoc` | `ELDEN_AARCH64_SYSROOT=…/sysroot-sid-arm64 ninja -C /tmp/phoc059-abi21-build -j12` | 7/7，rc=0（relay+cursor 重编，重链 libphoc.a/.so + 两个可执行） | **2.38** ≤ 设备 2.43 | 17 项，与在役件**逐项相同** | `[ok] NEEDED 17 项全部可在设备解析` |
| `out/stevia-t98-20261203/phosh-osk-stevia` | `ninja -C _b-059-rebase -j12` | 5/5，rc=0 | **2.34** ≤ 设备 2.43 | 21 项，与在役件**逐项相同** | `[ok] NEEDED 21 项全部可在设备解析` |

- sha256：phoc `82c0c5953d964cdc5adf54fb96531c658f22289860e4d42bfcce11c1fdab321d`（839 608 B，RUNPATH `$ORIGIN:/opt/elden-phoc-059`）；
  stevia `1cff42499b0b14e62be2ff88bbda0964da7a9ca70ccce31398d8d5b1637b2e97`（2 277 160 B）。
- 两件都被**增量重链**：**不需要** `-Wl,--allow-shlib-undefined`（sysroot 刷新后确实过了）。
- 新符号取证：`nm out/stevia-t98-20261203/phosh-osk-stevia` = `t input_surface_can_show` / `t on_input_method_activate` / `t handle_activate`
  （在役件同名计数 0）；`strings out/phoc-t98-20261203/phoc | grep -c "activating the input method"` = 1。
- **踩坑（本轮新增，建议进 PITFALLS）**：`build/tools/cc-aarch64-trixie.sh` 的 `--sysroot` 取 `$ELDEN_AARCH64_SYSROOT`，
  **不导出时静默回落到 `out/sysroot-trixie-arm64`** ⇒ 链接期报 `libglib-2.0.so: undefined reference to pcre2_match_8@PCRE2_10.47`、
  `libinput.so: undefined reference to libwacom_stylus_is_generic@LIBWACOM_2.18` 一大片，看起来像「sysroot 又不自洽了」。
  实际只需 `export ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64`，一次过链。
  （`/tmp/phoc059-abi21-build` 的 coredata 未被改动，仍无 `c_link_args`。）

## 4 自检（静态 + 变异测试）

`sh patches-userland/phoc-t98-20261203/verify.sh` → 14 条 OK、rc=0。它钉死的是**阴性对照的结构**：

- `phoc_input_method_relay_im_activate()` 里 `is_enabled(self, surface)` 的 guard 必须**先于** `activate_osk()`；
- `is_enabled()` 必须仍在检查 `current_enabled`；
- `cursor.c` 调用点恰 2 处，pointer 那处在 `state == WLR_BUTTON_PRESSED` 之后；
- `input-method-relay.c` 里 `activate_osk` 引用数恰 4（定义 + enable + show_input_panel + 本函数）⇒ 无人偷偷加无 guard 调用点；
- stevia：信号在早退之前、handler 三条判据齐全、pos-app 已连接。

变异测试（都是我自己造坏再跑，均 FAIL）：

| 变异 | verify.sh 判定 |
|---|---|
| 删掉 `is_enabled` 那道 guard | `FAIL guard 不在 activate_osk 之前（guard= activate=16）⇒ 阴性对照不成立`，rc=1 |
| `cursor.c` 里加一处无 guard 调用 | `FAIL cursor.c 调用点 = 3（期望 2）`，rc=1 |
| 删 stevia 的 `pos_input_method_get_active` 判据 | `FAIL on_input_method_activate 缺判据 pos_input_method_get_active`，rc=1 |

**离线做不到的**：跑真 compositor 看「点哪弹不弹」。phoc 的 `tests/` 需要 native 构建且没有指针注入能力（`testlib.h` 只有 client 侧 helper、
test client 也没有 `zwp_text_input_manager_v3` 绑定），本轮不硬扛 ⇒ 行为判定交 §5 的设备串。

## 5 上机（父代理执行）

### 5.1 安装顺序（两件必须同轮）

1. phoc：把 `out/phoc-t98-20261203/phoc` 与 `out/phoc-059-rebase-20261203/libwlroots-0.20.so`（在役同一件 `49eaa821…`，未变）
   scp 到设备同一目录，`sh phoc-059-rebase-install.sh --install ./phoc ./libwlroots-0.20.so`
   （divert `elden-phoc-059-override` + `apt-mark hold phoc`，两层防护不变）。会话重启生效。
2. stevia：按 `archive/20261219-reports-old/stevia-059-rebase-device-20261203.md` §1 那套装法（`dpkg-divert --package elden-stevia-059-override
   --divert /usr/bin/phosh-osk-stevia.dpkg-dist --rename` + `apt-mark hold phosh-osk-stevia`）装入
   `out/stevia-t98-20261203/phosh-osk-stevia`；`systemctl --user restart mobi.phosh.OSK.service`。
   **注意**：本目录**没有** deploy 脚本（`../stevia-059-20261129/deploy.sh` 是 0.46/`/usr/local` overlay 时代的，
   不适用于现在 `/usr/bin` + divert 的装法），装/卸以该报告 §1/§3 的命令为准。
3. 装完先跑 `scripts/preinstall-soname-check.sh` 两件 + `scripts/ime-single-stack.sh --check`（C1–C9 不应因本改变化）。

### 5.2 验收序列（**P1/P3 两条都要跑**，防「点哪都弹」回归）

命令形状沿用父代理已跑通的 `archive/20261219-reports-old/t98-experiment-20261203.md` §5（`Visible` 只读，隐藏/显示要调 `SetVisible` 方法）：

```sh
GET='busctl --machine=xuqianhui1001@.host --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible'
SET='busctl --machine=xuqianhui1001@.host --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b'
```

| # | 操作 | 期望 | 取数 |
|---|---|---|---|
| P0 | foot 聚焦、键盘可见 | `b true` | `$GET` |
| P1 | **收起**（真手指下滑，或 `$SET false` 等价路径）→ 等 2 s | `b false`，**且不自己弹回** | `$GET`；屏上看键盘没有闪回 |
| P2 | `scripts/device-ctl tap 950 900`（foot 输入区）→ 等 2 s | **`b true`（T98 通过判据）** | `$GET` + 截图 |
| P3 | 再收起 → `scripts/device-ctl tap <foot 非输入区，如窗口顶部空白>` → 等 2 s | **仍 `b false`**（阴性对照） | `$GET` |
| P4 | 打开明确不要键盘的场景（`mpv` 全屏点控制条 / 任一客户端自己 disable 了 text-input 的区域） | 仍 `b false` | `$GET`（验 `current_enabled` 门） |
| P5 | GTK 应用（`gnome-text-editor` 等）：点输入框→收起→再点 | 回来（本改对 GTK 同样生效） | `$GET` |
| P6 | 接硬件键盘（hw-tracker 判有键盘）时点输入区 | **不**弹（stevia 门控仍生效） | `$GET` |

**假 PASS 陷阱（必须 P1 一起判）**：若只跑 P2，候选①「destroy+rebind」那种实现会让键盘在**收起瞬间**就弹回来，P2 也「通过」。
本实现的 P1 必须「收起后 `Visible` 保持 `false`」。

### 5.3 回滚

```sh
# 单回滚 stevia（回到在役 12 枚补丁件）
install -m755 out/stevia-059-rebase-20261202/phosh-osk-stevia /usr/bin/phosh-osk-stevia
systemctl --user restart mobi.phosh.OSK.service
# 单回滚 phoc（回到在役 0.59-rebase 件；或 /usr/bin/phoc.dpkg-dist = Debian 原件）
install -m755 out/phoc-059-rebase-20261203/phoc /usr/bin/phoc && systemctl restart greetd
# 全部撤回（卸 divert/hold，回到发行版件）
sh scripts/phoc-059-rebase-install.sh --uninstall    # 见脚本文档
```

任一单边独自存在都**不产生回归**：只有 phoc 半 ⇒ 每次按输入区多发一次 `activate`（在役 stevia 会忽略）；
只有 stevia 半 ⇒ 没有重复 activate 可收，行为与今天完全一致。所以回滚可以只回一件。

## 6 排障线索（真出问题先看这三条）

1. `journalctl -b -o cat | grep -E "Press on .*activating the input method"` —— phoc 侧 `g_debug`（需开 phoc debug domain）：
   出现 ⇒ 我的调用点被命中；不出现 ⇒ 按下没走 `im_submit` 那条路径（或 surface 不匹配）。
2. stevia 侧 `G_MESSAGES_DEBUG=pos-app,pos-input-method` 看 `handle_activate` / `Showing keyboard: 1`；
3. `Visible` 读回（用父代理实验里跑通的形状，见 §5.2 的 `$GET`）：`busctl --machine=xuqianhui1001@.host --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible`。

## 7 未做 / 风险

- **未上机**：本报告给的判据全部是静态 + 构建面；行为判据在 §5（设备独占，归父代理）。
- **上游化**：stevia 半（`PosInputMethod::activate` 信号 + 重复 activate 重新显示）是干净的可投递形状；
  phoc 半需要先问落点（`phoc_input_method_relay_im_activate` 也可以直接并进 `im_submit()` 的语义）。
  T98 候选②（foot 在 pointer press 里重发 `ime_enable()`）仍是更「客户端该做的事」，两件并行不冲突。按 §7 暂停令本轮**未发任何信/评论**。
- **风险 1**：`activate_osk()` 会顺带 `relay_send_im_done()`（发 surrounding_text/content_type + `done`）。对本改无副作用（重复 done 幂等），
  但如果将来有人给 `im_done` 加副作用，这条路径会每点一次触发一次。
- **风险 2**：`elevate_osk()` 会把 OSK 图层重新抬顶 ⇒ 每次按输入区都抬一次（本来键盘可见时也无害）。
- **风险 3**：触摸屏上「下滑收起」与「点输入区」是同一套坐标路径；收起手势期间不会被误判为 point-press（手势在 stevia 侧 GTK 里识别，
  phoc 只在 `WLR_BUTTON_PRESSED`/touch down 时动作），但**这条需要 P1 的真手指读数来确认**（见 §5 P1 的「不自己弹回」）。
