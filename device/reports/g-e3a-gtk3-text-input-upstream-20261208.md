# G-E3a 定因（研究面）：GTK3 不调 `show_input_panel()`，上游怎么看

> 性质：**只读研究**（lane Q，2026-12-08）。零代码改动、零台账改动、零外发、零设备操作。
> 输入 = 仓库既有取证 `archive/2026-12-21-old-reports/g1-38-osk-autoshow-relay-20261206.md` §2/§7、
> `reports/g138-breakpoint-attribution-20261208.md`、`PITFALLS/sessions/270-OSK不弹是phoc版本门.md`（#615）。
> 本轮取证的源码/协议文件与行号全部现取（URL 见 §6），**行号以 §6 列出的 ref 为准**。
>
> ★ 本轮推翻了仓库既有结论的一处**前提**（§5.1）：2026-12-06 报告 §7 把 `zenity --entry` 称作「GTK3 客户端」，
> 但 **zenity 4.x 是 libadwaita/GTK4**（NEWS 原文见 §6），而**上游 GTK3 把 `zwp_text_input_manager_v3` 硬编码绑在 version 1**，
> 根本发不出 `show_input_panel`。两件事不能同时为真 ⇒ 那次的 v2 客户端样本几乎肯定不是 GTK3。
> 这条改变归属裁定（§5），请连 §5.1 的矛盾清单一并读。

---

## 1. 结论速览

| 问 | 一句话结论 | 证据强度 |
|---|---|---|
| Q1 GTK3 该不该调 `show_input_panel()` | **GTK3 调不了**：`modules/input/imwayland.c` 把 manager 硬绑 **version 1**（`wl_registry_bind(..., 1)`），而 `show_input_panel` 是 `since="2"`；GTK3 的 `GtkIMContextClass` 里也没有 `activate_osk` 虚函数。**GTK4 相反**：绑 `MIN(server,2)`，widget 在按下时调 `gtk_im_context_activate_osk()` → `show_input_panel()`。 | 直接证据（源码+二进制符号） |
| Q2 compositor 是否**必须**发 `activate` | **不必须**。协议里 `show_input_panel` 明写「只是 hint，compositor 可忽略」；`input-method` 的 `activate` 定义是「通知：某 text input 请求激活」，**没有任何 "MUST on enable"** 的规范句。⇒ phoc 的门是**合法裁量**，不是违规。 | 直接证据（协议 XML 原文） |
| Q3 phoc 有没有「收到 enable 就 activate」的路径 | **两条路径都在**：`handle_text_input_enable()`（对 **v1** 客户端 activate）与 `handle_text_input_show_input_panel()`（对 **v2** 客户端）。中间那道 `if (version >= 2) return;` 是上游 commit `832125ad`（2026-09-19，MR !813）加的，**上游 HEAD 仍在**，我们 0.59 rebase 树与之逐字一致。 | 直接证据（file:line + GitLab API） |
| Q4 归属 | **主结论：1) 不成立、2) 成立** ⇒ 面上归 **phoc 的裁量策略**（上游选择，不是 bug）；但**本机可直接用已有 1-hunk 补丁收口**（`patches/phoc-osk-versiongate-20261111/`，2026-11-11 已上机验证）。GTK3 侧**无需也不该指望**上游动作。详见 §5。 | 裁定（基于上面三条） |

---

## 2. Q1：GTK3 是否本就不该/不能调 `show_input_panel()`

### 2.1 GTK3：绑定 version 1，且没有 OSK 请求 API（直接证据）

`GNOME/gtk`，branch **`gtk-3-24`**，HEAD = `11ba24a1f643447d98c09cf71dfe5be305d94733`（2026-11-26），
文件 `modules/input/imwayland.c`（**GTK3 的 Wayland IM 全部在这一个文件里**，不像 GTK4 在 `gtk/gtkimcontextwayland.c`）：

```c
  if (strcmp (interface, "zwp_text_input_manager_v3") == 0)
    {
      global->text_input_manager_wl_id = id;
      global->text_input_manager =
        wl_registry_bind (global->registry, global->text_input_manager_wl_id,
                          &zwp_text_input_manager_v3_interface, 1);   /* ← 硬编码 1 */
```

- 取 `imwayland.c` 全文 `grep -c show_input_panel` = **0**（`grep '_panel'` 亦 0 命中）。
- 同一份源码在 tag **`3.24.41`** 与 **`3.24.49`** 上同样是 `&zwp_text_input_manager_v3_interface, 1);`（imwayland.c:778）⇒ 不是某一版的退化。
- 本机（Debian sid 血统 x86_64，与设备同源）**二进制交叉验证**：`/usr/lib/x86_64-linux-gnu/gtk-3.0/3.0.0/immodules/im-wayland.so`（GTK 3.24.32）
  含字符串 `zwp_text_input_manager_v3` / `zwp_text_input_v3`，但 `show_input_panel` **0 命中**。
- GTK3 的 `GtkIMContextClass`（`gtk/gtkimcontext.h`, ref `gtk-3-24`）**没有** `activate_osk` / `activate_osk_with_event`
  虚函数（`grep` 0 命中）；GTK4 的同名头文件有（`gtk/gtkimcontext.h` ref `main`：`void (* activate_osk)` 行 98、
  `gboolean (* activate_osk_with_event)` 行 99、`gboolean gtk_im_context_activate_osk (...)` 行 176）。

⇒ **GTK3 在协议上就不具备「请合成器弹键盘」的能力**：绑 v1 拿不到 v2 请求，GTK3 API 里也没有对应入口。
它做的全部是 `enable()`/`set_*`/`commit()`/`disable()`（`enable()` 定义见 imwayland.c:586-601）。

### 2.2 有无「GTK3 不调是 by design」的上游表态

**未找到**（搜了 GNOME GitLab issue、Wayland 相关讨论，见 §6「未取到」项）。能找到的最接近的两条只说明现状、不表态：

- GNOME/gtk **#3984**「GTK3 apps on Wayland don't always follow text_input_v3 (race condition)」（2021-05-28，已 close）：
  作者实测「gedit with WAYLAND_DEBUG=1 revealed that it doesn't even try to use the text_input_v3」，最终结论却是
  **「distribution packaging problem」**（Alpine aports 修的是 IM module 打包）⇒ 该 issue 不含 OSK 请求的规范讨论。
- **没有任何 GTK3 侧的 MR 把 bind 版本抬到 2**（3.24.41/3.24.49/gtk-3-24 HEAD 三处同为 1）。

⇒ 判定：这不是一句「by design」的明文决定，而是 **GTK3 停在 text-input-v3 v1 的既成事实**（GTK3 已进入维护期，
新增协议版本请求在这条分支上没人做）。**推断（非引文）**：即便提 MR，也属新功能而非缺陷修复。

### 2.3 GTK4：确实相反（直接证据）

`GNOME/gtk` branch `main`，`gtk/gtkimcontextwayland.c`：

```c
#define TEXT_INPUT_SUPPORTED_PROTOCOL_VERSION 2                       /* 行 34 */
...
        wl_registry_bind (global->registry, global->text_input_manager_wl_id,
                          &zwp_text_input_manager_v3_interface,
                          MIN (version, TEXT_INPUT_SUPPORTED_PROTOCOL_VERSION));   /* 行 1176-1178 */
...
static gboolean
gtk_im_context_wayland_activate_osk_with_event (GtkIMContext *context, GdkEvent *event)
{
  ...
  if (zwp_text_input_v3_get_version (global->text_input) >=
      ZWP_TEXT_INPUT_V3_SHOW_INPUT_PANEL_SINCE_VERSION)
    zwp_text_input_v3_show_input_panel (global->text_input);           /* 行 1390-1392 */
  else
    { zwp_text_input_v3_enable (...); notify_im_change (...); }
```

调用方是 **widget**（不是 IM context 自己）：`gtk/gtktext.c`（ref `main`）行 3070-3074
——按下（`n_press == 1` 且无拖动且无选区且未设 `GTK_INPUT_HINT_INHIBIT_OSK`）时 `gtk_im_context_activate_osk (priv->im_context, event);`；
`gtk_text_activate_osk()` 在行 7344-7352 是同一入口。

**这是 GTK 4.14 起的行为变更**（第三方一手记录，WebKit bug 273640 的补丁说明原文）：

> "Since GTK 4.14 the GTK input method context no longer asks the compositor to show the on-screen keyboard by itself:
> the widget has to call `gtk_im_context_activate_osk()`." — WebKit/WebKit PR #79041 提交说明（bug 273640）

⇒ 于是 GTK4 的语义是「**用户点**文本区 ⇒ show_input_panel ⇒ 弹」；而 `enable()`（聚焦）本身**不再**代表「要键盘」。
这和本机 2026-12-06 观察到的「GTK4 点进文本区后 `show_input_panel` 才 +1」完全吻合。

---

## 3. Q2：`enable()`/`commit()` 之后 compositor 必须发 `activate` 吗？

### 3.1 协议原文（直接证据）

`wayland-protocols`，`main` @ `309f384d88`（2026-11-23），`unstable/text-input/text-input-unstable-v3.xml`：

- `enable`（行 87-107）只规定「焦点每次变化必须重发 enable」「合成器要忽略第二个 enable」等状态机语义，
  **通篇没有一句**要求合成器因此激活 input method / 弹面板。
- `show_input_panel`（行 518-526）原文：

```xml
<request name="show_input_panel" since="2">
  <description summary="show input panel">
	Requests an input panel to be shown (e.g. a on-screen keyboard).

	This request only hints the desired interaction pattern from the
	client side, and its effect may be ignored by compositors given
	other environmental factors. Repeated calls will be ignored.
  </description>
</request>
```

⇒ 「**only hints**」「**may be ignored by compositors**」：连**显式请求**都只是建议，更谈不上 `enable` 之后有强制 `activate`。

### 3.2 input method 侧的 `activate` 定义（直接证据，注意版本变迁）

`activate`/`deactivate` 不在 text-input-v3 里，而在 input-method 协议里。**注意**：在 `main` 上
`unstable/input-method/` 目录**只剩 `input-method-unstable-v1.xml`**（GitLab tree API 实测），v2 已被
`experimental/xx-input-method/xx-input-method-v2.xml` 取代（同仓 `experimental/xx-text-input/xx-text-input-v3.xml` 并存）。
新文本（`xx-input-method-v2.xml` 行 75-96）：

> `<event name="activate">` — "Notification that a text input focused on this seat **requested** the input method to be activated."
> "This event serves the purpose of providing the compositor with an active input method."

⇒ 措辞是「通知/该 text input 请求了」，触发条件留给合成器（"requested" 指客户端侧意图，未定义为 `enable`）。
**没有任何 "compositor MUST" 句式**。同一协议里相反方向的 `deactivate` 也只写「通知无聚焦 text input 需要激活」。
（旁证，非规范：GNOME/mutter #1506「OSK does not come up after first `zwp_text_input_v3.enable`」——同一个
「发几次/发不发」的裁量面在不同合成器上表现不同。）

### 3.3 结论

「compositor 收到 enable 必须给 IM 发 activate」**在协议上不成立**。phoc 的做法（v1 客户端靠 `enable`、
v2 客户端靠 `show_input_panel`）落在裁量范围内；代价是 v2 客户端若从不发 `show_input_panel`，就永远没有键盘
——这正是 GTK4 的「必须点一下」语义，**不是 compositor 违约**。

---

## 4. Q3：phoc 的现状（file:line）

### 4.1 上游 `World/Phosh/phoc`，branch `main`（default，最后活动 2026-11-28）

`src/input-method-relay.c`：

| 行 | 内容 |
|---|---|
| 231-240 | `activate_osk()` = `wlr_input_method_v2_send_activate()` + `relay_send_im_done()` + `elevate_osk()` |
| 243-265 | `handle_text_input_enable()`；**行 258-261**：`if (wl_resource_get_version (text_input->input->resource) >= ZWP_TEXT_INPUT_V3_SHOW_INPUT_PANEL_SINCE_VERSION) return;`（行前注释 `/* TODO: only for osk input-methods */`）；**行 263**：`activate_osk (text_input);` |
| 268-285 | `handle_text_input_show_input_panel()` → 行 284 `activate_osk (text_input);` |
| 426 / 437-438 | 两个 listener 挂接（`enable`、`show_input_panel`） |

⇒ **两条路径都存在**；「收到 enable 就 activate」的路径**在**，只是被 version ≥2 门挡住。

### 4.2 那道门是谁加的（直接证据）

`GET /projects/World%2FPhosh%2Fphoc/repository/commits?path=src/input-method-relay.c` 给出：

- `832125ad` **2026-09-19** `input-method-relay: Add basic text-input-v3 version 2 support`
  — message 全文："For that we backport the text-input-v3 version 2 support / Signed-off-by: Guido Günther / Part-of: MR !813"
- `bb1f7465` 2026-10-26 `input-method-relay: Fix keyboard-grab NULL deref`（= 我方已进上游那条，随 v0.59.0 发布）
  —— 其后**没有**任何改动本文件的 commit ⇒ **HEAD 仍带这道门**。
- 发布面旁证：Phosh 2026-09 开发月报把 "phoc: text-input: Add basic text-input-v3 version 2 support (MR)" 列为当月条目，
  随 **0.58~alpha1 / 0.59** 出厂。

### 4.3 我方在役树

`~/elden-cache/wt/phoc-059-rebase-20261202/src/input-method-relay.c`：
`activate_osk()` 258-266、`handle_text_input_enable()` 270-291（门在 **286-288**，`return` 行 288）、
`handle_text_input_show_input_panel()` 295-313（activate 在 311）。该文件 `git log` 顶部即 `832125a` + `bb1f746`，
与上游同源；**本地 #615 补丁（去门）没有打进这棵树**（`patches/phoc-osk-versiongate-20261111/` 存在于仓库，
`scripts/build-phoc-arm64.sh:88-94` 用 `EXTRA_DIR` 打，但只对 0.58 那条构建链生效）。

### 4.4 版本门的真实触发条件（关键，纠正 #615 的机制描述）

`wlroots-0.20.x/types/wlr_text_input_v3.c`（我方 fork 内嵌树）：

```c
  int version = wl_resource_get_version(resource);                 /* 行 333，resource = manager */
  struct wl_resource *text_input_resource = wl_resource_create(client,
      &zwp_text_input_v3_interface, version, id);                  /* 行 334-335 */
```

⇒ text_input 对象的 version = **客户端 bind manager 时请求的 version**（继承），**不是** phoc 广告的 2。
所以：

- **绑 v1 的客户端（= GTK3）拿到 version 1 ⇒ 门条件 `1 >= 2` 为假 ⇒ `activate_osk()` 会执行**；
- 只有**主动绑 v2** 的客户端（GTK4 / Qt / 其他）才落到「只认 `show_input_panel`」。

⇒ `PITFALLS #615` 里那句「phoc 自己 `PHOC_TEXT_INPUT_VERSION 2` ⇒ **每个客户端都是 v2**」**是错的**（
那是广告版本，不是对象版本）。#615 的**实测结论**（去掉门后 OSK 弹出）并不因此失效，但它只能解释
「v2 客户端」那半边（§5.1）。

---

## 5. Q4：归属裁定

### 5.1 先清一处矛盾（必须先解决，否则裁定无意义）

| 事实 | 出处 | 冲突 |
|---|---|---|
| 2026-12-06 抓包：「GTK3（`zenity --entry`）bind `zwp_text_input_manager_v3` **2**」 | `archive/2026-12-21-old-reports/g1-38-osk-autoshow-relay-20261206.md:109` | 与下一行冲突 |
| 上游 GTK3 **硬编码 bind 1**（3.24.41/3.24.49/gtk-3-24 HEAD 三处一致），且二进制里无 `show_input_panel` | 本文 §2.1 | 同上 |
| **zenity 4.x 是 libadwaita/GTK4**："1st stable release of Zenity based on libadwaita/gtk4"（NEWS 4.0/4.2.0） | §6 | 冲突的可能解释 |

⇒ **最简解释（高置信，推断）**：那次的样本是 **GTK4 的 zenity 4.x**，报告把它标成「GTK3」是**标签错误**；
于是「绑 2 / 不发 `show_input_panel`」完全自洽（GTK4 只在**点击**时发，见 §2.3）。
**证伪/证实只需一条命令**（设备侧，30 s）：
`WAYLAND_DEBUG=1 zenity --entry 2>&1 | grep -m2 text_input_manager_v3` 看 `bind(…, 1|2)`，
外加 `zenity --version`（4.x = GTK4）/ `ldd $(command -v zenity) | grep -c gtk-4`。
若真出现 bind=1 且仍无 activate ⇒ 归属改判 phoc 的焦点判定分支（`text_input_is_focused()`，`input-method-relay.c:214-219`，注释自承 `TODO: when enter happens?`），
则本项变成**上游 phoc 的真缺陷**，需另立一条。

### 5.2 裁定

按任务给的两条判据：

1. **「GTK3 该调 `show_input_panel()`」= 不成立。** GTK3 绑 v1（发不出）、无 API（调不了）。
   ⇒ **本项不归 GTK**（既非缺陷，也不可能指望 GTK3 分支补）。
2. **「compositor 必发 activate」= 也不成立**（§3，协议明写 hint/可忽略）。
   ⇒ 面上**不是 phoc 违规**；但 phoc 的版本门是一种**策略选择**，在「客户端不发 `show_input_panel`」时
   表现为「键盘不来」，属**可讨论的产品策略**而非规范缺陷。

**因此裁定 = 「双端补齐」不成立，改为：策略口径归 phoc + 客户端侧无需动。**

- **phoc（我方主责，~1 行）**：保留 / 重新打上 `patches/phoc-osk-versiongate-20261111/0001-input-method-relay-activate-osk-on-enable.patch`
  —— 删掉 `input-method-relay.c:286-288` 的 `if (version >= 2) return;`，让 v2 客户端在 `enable()` 上**也**走 `activate_osk()`
  （`show_input_panel` 路径保留不动）。代价：焦点变化即弹键盘（本机平板形态可接受，且这正是 2026-11-11 上机验证过的形态：
  `Visible=true` / stevia `handle_activate` / 截图有键盘）。**这条不需要等任何上游。**
- **客户端侧（不建议动）**：若非要「符合 v2 语义」，客户端应发 `show_input_panel`；GTK4 已经做了（点文本区即发）；
  GTK3 做不了。**不要为此向 GTK 提 issue**——会被以「GTK3 绑 v1、按协议由合成器裁量」关掉（推断，但方向明确）。

> 若坚持「双端补齐」的说法，两边各一句是：
> **phoc 侧**：把 `handle_text_input_enable()` 的 v≥2 早退改成可配置（或直接去掉），让 `enable` 也能激活 IM；
> **客户端侧**：GTK3 若要参与，需在 `modules/input/imwayland.c` 把 bind 提到 `MIN(version,2)` 并在 `released_cb()/focus-in` 里调
> `zwp_text_input_v3_show_input_panel()`——属新功能，不是缺陷修复。

### 5.3 顺带纠正台账口径（只写不改）

- `TASKS/UPSTREAM.md:112`（G-E3 GTK3 行）的前提「GTK3 v2 客户端不发 `show_input_panel()`」**应改为**
  「GTK3 只绑 v1，发不出；本机现象属 v2 客户端（GTK4）点按语义 + phoc 版本门」。
- `PITFALLS #615` 的机制句（「每个客户端都是 v2」）应改为「**客户端自己绑几**才是对象版本；门只挡主动绑 v2 的客户端」。
- （本轮按任务要求**未改**任何台账/代码，以上仅供参考。）

---

## 6. 若上游已修，本机只需升哪个包？

| 组件 | 上游是否已改 | 判据 | 结论 |
|---|---|---|---|
| **phoc** | **否** | `main` HEAD（2026-11-28 活动）+ `input-method-relay.c` 最后一次改动 = `bb1f7465`（2026-10-26），版本门仍在（`phoc_main.c:258-261`）；无任何后续 MR 去掉它 | **升 phoc 包不解决**（0.58/0.59 行为一致；#615 已实证）。只能本地打补丁重编 |
| **GTK3** | **否，且不会** | 3.24.41/3.24.49/`gtk-3-24` HEAD 绑 v1 三处一致；无相关 MR/issue 表态 | 升 GTK3 **不可能**解决（无从解决） |
| **GTK4（客户端侧）** | **是**（4.14 起） | `gtk_im_context_activate_osk`（`gtk/gtkimcontext.h:176`）+ `gtktext.c:3070-3074` 按下即发；WebKit bug 273640 说明 "Since GTK 4.14 …" | 「点文本区就弹键盘」只需**应用侧**用到 GTK ≥ 4.14 的 widget；不需要动 phoc |
| **zenity** | —（工具取舍） | zenity 4.x = GTK4 | 要做 **v1 客户端对照样本**，用 **zenity 3.44.x（GTK3）** 或 `gtk3-demo`；要复现「点一下才弹」，用 zenity 4.x |

⇒ 一句话：**本机没有任何「升个包就好」的路径**。要么保留本地 phoc 补丁（推荐，成本 1 行 + 一次重编），
要么把验收样本限定为 GTK4 且接受「先点一下文本区才弹」。

---

## 7. 证据表（URL / file:line 汇总）

| # | 主张 | 来源（现取） | 类型 | 置信 |
|---|---|---|---|---|
| E1 | GTK3 把 text_input manager 绑在 version 1 | `gitlab.gnome.org/GNOME/gtk` `modules/input/imwayland.c` @ `gtk-3-24`(11ba24a1) 行 743-744；tag 3.24.41/3.24.49 同行号 778 | 直接（源码） | high |
| E2 | GTK3 源码/二进制都无 `show_input_panel` | 同上 `grep` = 0；`/usr/lib/x86_64-linux-gnu/gtk-3.0/3.0.0/immodules/im-wayland.so`（3.24.32）符号 `show_input_panel` 0 命中 | 直接（源码+二进制） | high |
| E3 | GTK3 `GtkIMContextClass` 无 `activate_osk` | `gtk/gtkimcontext.h` @gtk-3-24 grep 0；@main 行 98/99/176 有 | 直接 | high |
| E4 | GTK4 绑 `MIN(version,2)` 并发 `show_input_panel` | `gtk/gtkimcontextwayland.c` @main 行 34、1176-1178、1390-1392 | 直接 | high |
| E5 | GTK4 由 widget 点击触发（4.14 起） | `gtk/gtktext.c` @main 行 3070-3074、7344-7352；WebKit bug 273640 说明原文 | 直接 | high |
| E6 | `show_input_panel` 只是 hint、可被忽略 | `wayland-protocols` `unstable/text-input/text-input-unstable-v3.xml` @main(309f384d88) 行 518-526 | 直接（规范） | high |
| E7 | `enable` 无「必须激活 IM」的规范句 | 同上 行 87-107 | 直接（规范） | high |
| E8 | `activate` 定义为「通知某 text input 请求激活」，无 MUST | `experimental/xx-input-method/xx-input-method-v2.xml` @main 行 75-96（`unstable/input-method/` 现只剩 v1） | 直接（规范） | high |
| E9 | phoc 有 enable→activate 路径，但被 v≥2 门挡 | `World/Phosh/phoc` `src/input-method-relay.c` @main 行 243-265（门 258-261，activate 263）、268-285 | 直接 | high |
| E10 | 门由上游 `832125ad`（2026-09-19, MR !813）引入，HEAD 未改 | phoc commits API（path=`src/input-method-relay.c`）+ Phosh 2026-09 月报 | 直接 | high |
| E11 | phoc 的 activate 发往 `zwp_input_method_v2`（stevia 侧即 `handle_activate`） | `activate_osk()` → `wlr_input_method_v2_send_activate()`（`input-method-relay.c:231-240`） | 直接 | high |
| E12 | text_input 对象版本 = 客户端 bind 版本（⇒ 门只挡绑 v2 者） | `wlroots-0.20.x/types/wlr_text_input_v3.c` 行 333-335 | 直接（源码） | high-（未在真机 A/B） |
| E13 | zenity 4.x = GTK4 | `GNOME/zenity` NEWS（4.0/4.2.0）"1st stable release of Zenity based on libadwaita/gtk4"；3.99.91 同类句 | 直接 | high |
| E14 | 2026-12-06 样本「是 GTK3」的说法不成立 | E1/E2/E13 合取 | **推断** | medium-high |

---

## 8. 矛盾 / 未取到的证据

1. **矛盾 A（已给解释，待一条命令闭）**：报告 §7 说 GTK3 绑 v2；上游源码说 GTK3 恒绑 v1（E1）。解释 = 样本其实是
   zenity 4.x（GTK4）。**未在设备上复核**（本轮不碰设备）。
2. **矛盾 B**：`PITFALLS #615` 的机制句「phoc 广告 v2 ⇒ 每个客户端都是 v2」与 wlroots 实现（E12）不符。
   #615 的**实测**（去门后弹）仍可能成立，但它只能来自「样本客户端绑了 v2」。
3. **未取到**：GTK3 侧「不调 `show_input_panel` 是 by design」的**明文上游表态**——没找到，`GNOME/gtk` 无相关 issue/MR
   （#3984 只是打包问题且已 close）。`GitLab 全局代码搜索` 需登录（API 返回 401），未能做全仓搜索。
4. **未取到**：`input-method-unstable-v2.xml` 在 `wayland-protocols` **main 与 tag 1.49 都 404**（tree API 确认
   `unstable/input-method/` 只剩 v1）⇒ v2 原文只能从 `experimental/xx-input-method/` 的新文本引用（E8）。
   即「activate 的规范措辞」引用的是**新版**文本，v2 时代的原文未核（推断两者语义相同）。
5. **未取到**：phoc MR !813 的 review 讨论（是否需要 `show_input_panel` 之外的兜底）——未读 MR 页。

---

## 9. 下一步（真正值得做的两条，均非本轮范围）

1. ~~**设备侧 30 s 消歧**~~ ⇒ **2026-12-08 已做，见 §11**（矛盾 A 关闭；结论方向也改了：受影响的是 **GTK4**，GTK3 一直是好的）。
2. **给 0.59 构建链补 `EXTRA_DIR`**：`~/elden-cache/wt/phoc-059-rebase-20261202` 未带 #615 补丁 —— 这是本机 OSK
   自动弹出的**实际**待办（1 hunk，已有补丁文件，2026-11-11 曾验证过），与上游无关。

---

## 10. 来源清单

**保留**
- `https://gitlab.gnome.org/GNOME/gtk` `modules/input/imwayland.c`（gtk-3-24 / 3.24.49 / 3.24.41）— GTK3 绑 v1、无 `show_input_panel` 的一手源码。
- `https://gitlab.gnome.org/GNOME/gtk` `gtk/gtkimcontextwayland.c` + `gtk/gtktext.c` + `gtk/gtkimcontext.h`（main）— GTK4 的反向行为与 4.14 语义。
- `https://gitlab.freedesktop.org/wayland/wayland-protocols/-/raw/main/unstable/text-input/text-input-unstable-v3.xml` — `show_input_panel`「only hints / may be ignored」原文。
- `https://gitlab.freedesktop.org/wayland/wayland-protocols/-/raw/main/experimental/xx-input-method/xx-input-method-v2.xml` — `activate` 定义原文。
- `https://gitlab.gnome.org/World/Phosh/phoc` `src/input-method-relay.c` @main + commits API（`832125ad`、`bb1f7465`）— 版本门出处与 HEAD 状态。
- `https://phosh.mobi/posts/development-news-2026-09/` — phoc text-input v2 支持随 0.58~alpha1 出厂。
- `https://bugs.webkit.org/show_bug.cgi?id=273640`（含 WebKit PR #79041/#81925/#81955）— 「GTK 4.14 起由 widget 调 `gtk_im_context_activate_osk`」的一手记录。
- `https://gitlab.gnome.org/GNOME/zenity` NEWS（4.0/4.2.0）— zenity 4.x = GTK4。
- `https://discourse.ubuntu.com/t/osk-on-a-phone-text-input-v3-version-2-and-text-input-v2-gaps/89577` — 旁证：GTK 4.24 只在点按时发 `show_input_panel`，Mir 只广告 v1。
- 本仓：`~/elden-cache/wt/phoc-059-rebase-20261202/src/input-method-relay.c`、`wlroots-0.20.x/types/wlr_text_input_v3.c`、`patches/phoc-osk-versiongate-20261111/`、`PITFALLS/sessions/270-OSK不弹是phoc版本门.md`。

**弃用**
- GNOME/gtk **#3984** — 只作「GTK3 当年 text-input-v3 有打包面问题」的旁注，不含 OSK 请求表态，不支撑任何裁定。
- `imputnet/helium-linux` #407 — Chromium 系客户端的个案，与 GTK 无关（其「GTK also binds version 1」一句与 E1 方向一致，仅作旁证）。
- 各类 SEO/发行版 wiki（ArchWiki fcitx5 等）— 无原始引用价值。


---

## 11. 2026-12-08 设备侧实测（矛盾 A 关闭；受影响客户端从 GTK3 改判 GTK4）

设备 = TB322FC，会话 `c1`（`phoc` = T98 件 `82c0c595…`、`phosh-osk-stevia` 在跑），探针 =
`tools/ime-bind-version-probe.py`（GTK3 3.24 客户端，3 s 窗口）；GTK4 对照 = `zenity 4.2.2`。
OSK 可见性不看像素先看事实源：stevia 的 `sm.puri.OSK0` 有 `Visible` 属性 + `SetVisible(bool)`，
每次测量前先 `SetVisible(false)` 做基线。原始日志/截图 = `out/g-e3a-disambig-20261208/`（gitignore）。

| 量 | GTK3（`python3-gi` + Gtk 3.24） | GTK4（`zenity 4.2.2`，`ldd` 里 gtk-4 计数 = 1） |
|---|---|---|
| `zwp_text_input_manager_v3` 的 bind 版本（phoc 广告 2） | **1** | **2** |
| `enable` 后的请求序列 | `enable` → `set_surrounding_text` → `set_text_change_cause` → `set_content_type` → `set_cursor_rectangle` → `commit`（无 `show_input_panel`、无 `activate`） | 同左 + `set_available_actions`（v2 才有）；同样**无** `show_input_panel` |
| phoc 回包 | 2× `done` | **0 个 `done`**（`enable`/`commit` 都被版本门挡掉，等于没处理） |
| `sm.puri.OSK0 Visible`（基线 false） | **true** ⇒ OSK 自动弹出 | **false** ⇒ 不弹；`a11y-click`/tap 一次输入框后 **true** ⇒「点一下才弹」= T98 的按下路径 |

判读：

1. **矛盾 A 关闭**：2026-12-06 那份「GTK3 bind 2」的样本确实是 GTK4 的 `zenity`；真 GTK3 绑 **1**，与上游
   `imwayland.c:743-744` 一致。`PITFALLS #615` 的机制句「phoc 广告 v2 ⇒ 每个客户端都是 v2」同样作废。
2. **方向修正（本轮新结论）**：`handle_text_input_enable()` 的版本门 `version >= SHOW_INPUT_PANEL_SINCE_VERSION(2) ⇒ return`
   只挡 v2 客户端 —— 也就是 **GTK4 / 所有按 v2 绑的客户端**：它们的 `enable` 既不激活 OSK、也拿不到 `done`，
   而 GTK4 只在**点按**时才发 `show_input_panel`（与 §3 的 WebKit/GTK 4.14 记录同向），所以表现为「点一下才弹」。
   GTK3（v1）走的是 enable→`activate_osk` 老路，**本来就是好的**——「GTK3 发不出 show_input_panel ⇒ 是缺口」
   这个立论要撤：GTK3 的请求面残缺属实，但它不构成 OSK 不弹的成因。
3. 因此 `patches/phoc-osk-versiongate-20261111/`（去门，enable 一律 `activate_osk`）仍然是**正解**，而且它要修的
   是 GTK4 这一侧；在役 T98 件**没有**这枚补丁（`archive/20261219-reports-old/t98-ime-deactivate-20261203.md:31` 也记着门还在），
   所以 §9 的第 2 条（给 0.59 构建链补上补丁并上机）才是这条线的实际待办。
4. 未验：装上此后 GTK4 是否**无需点按**即弹（预期是，因为门被删）；也未验 GTK3 与 T98 按下路径叠加后有没有
   双弹/抖动。上机验证判据 = 同一 A/B（`Visible` 属性）+ 三条窗口（GTK3 探针 / zenity / foot）。
