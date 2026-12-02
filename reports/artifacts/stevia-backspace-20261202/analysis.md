# stevia 0.59（自编 + rime/0006）「退格键不生效」定位与补丁草案（2026-12-02）

- 设备：TB322FC/elden，OSK = `/usr/local/bin/phosh-osk-stevia`（pid 93917，sha256 `9d1991ee…`，2026-12-02 15:10 重编上机）
- completer = `pipe` → `/usr/local/bin/elden-pinyin-completer`；`mobi.phosh.osk completion-mode = ['hint','manual']`
- 源码基线：`build/sync-stevia-20261129`（HEAD `82e042b` + 未提交的 `completer_composes_by_itself()` 一行 = rime/0006）
- 本轮**零设备写操作**（只 ssh 读进程/日志/gsettings/dconf/包文件；未重启、未改任何文件、未截图、未按键）

---

## 0. 结论（先看这段）

| 问题 | 结论 |
|---|---|
| 退格为什么「完全没反应」 | **`rime/0006` 让 completer 恒 active ⇒ 每个键先走 completer；pipe 把 preedit 吃掉的退格返回 TRUE（宿主一个字都不动），preedit 为空时落到 `handle_backsapce()` —— 而本地 `layout/0006` 把这个函数从「发真 BackSpace 键」改成了「`delete_surrounding_text(1,0)`」。这条 IM 编辑请求在客户端侧经常是 **空操作**（相对它上报的 surrounding text、长度以字节计、终端类客户端根本不适用）⇒ 按下去既没有键事件也没有编辑 ⇒ **完全无反应**。这是唯一能造成「一点动静都没有」的代码路径。 |
| 最小修法 | **把 `handle_backsapce()` 恢复成上游 0.59 的「发真 `KEY_BACKSPACE` 键事件」**（本机 0.46 已实证对 native 客户端有效，`PITFALLS #774`），IM 编辑路径改成 `POS_BACKSPACE_VIA_IM=delete-surrounding` 开关保留给 droidloom；同时 keypad 分支改走共用 `submit_symbol()`（= 上游 MR !344 v2 形状），另带一枚「字节 → 整 UTF-8 字符」与 pipe 空 stdout 的健壮性修。见 §4，`git apply --check` 已绿。 |
| 双删假设 | **pipe 下不成立**（源码可证：preedit 变了 ⇒ pipe 返回 TRUE ⇒ 调用方提前 return）；只有「feed_symbol 改了 preedit 却返回 FALSE」的 completer 才会双删，属潜在 API 陷阱，不是本次现象。 |
| pipe 吞退格 | **成立但是设计使然**：它只改自己的 preedit 并返回 TRUE，宿主收不到 BackSpace。因此 preedit 非空时退格=删 preedit（可见、有效）；**preedit 为空时才是本次出问题的分支**。 |
| `is_completion_mode()` 恒真的副作用 | 成立：全部键入（含 URL 栏、密码框、数字键盘输入前）都变成「先喂 completer」，宿主里只留下已提交文本 ⇒ 用户想删的几乎总是「已提交文本」⇒ 正好落到坏掉的那条分支。0006 把「完成条不显示」这个外观问题变成了「退格失效」这个功能问题。 |
| 字符按字节删 | **源码事实**，且本机补丁注释自己写了。GTK3/GTK4 恰好会向上取整（`g_utf8_pointer_to_offset` 从 continuation byte 起步返回 1）⇒ GTK 里 CJK 通常仍删 1 字；但 keypad 与「客户端忠实地按字节删/夹取」的情形会删 0 或删半个字符。 |
| 是否 0.59 上游 bug | 有 3 条可投递素材（keypad 字面量 = 已发 #127/!344；`delete_surrounding_text` 无 UTF-8 对齐助手；pipe `on_communicate_finish` 对空 stdout 越界读）。**本次「退格无反应」本身是本机补丁 `layout/0006` 造成的，不是上游 bug。** |

---

## 1. 路径：一次 `⌫` 到底走哪条线（源码事实，带行号）

### 1.1 入口

| 步 | 代码 | 说明 |
|---|---|---|
| 1 | `src/pos-osk-widget.c:1082`（`POS_OSK_KEY_USE_DELETE`/`USE_KEY` 释放）| 主布局退格键 `symbol="KEY_BACKSPACE"`（`add_common_keys_post()` `:421`）→ `key-symbol` 信号 |
| 2 | `src/ui/input-surface.ui:45` / `src/pos-input-surface.c:2174` | `key-symbol` → `on_osk_key_symbol()`（`:584`） |
| 3 | `src/pos-input-surface.c:592-635` | `pos_input_surface_submit_symbol()`：`is_bs`（`:599`）→ latched 修饰键（`:602`）→ IM 未 active 走 vk 键（`:612`） |
| 4 | `src/pos-input-surface.c:618-622` | **`is_completion_mode()` 为真就先喂 completer**；返回 TRUE 则 **直接 return**（不做任何宿主操作） |
| 5a | `src/pos-input-surface.c:624-625` | 未被吃 ⇒ `pos_input_surface_handle_backsapce()` |
| 5b | 同 `:626-628` | 其它 `KEY_*` ⇒ vk 键事件 |

### 1.2 pipe completer 对 `KEY_BACKSPACE` 的两种结局

`src/completers/pos-completer-pipe.c:299-345` + `src/pos-completer.c:453-470`：

- **preedit 非空**：`pos_completer_add_preedit()` 截掉 preedit 末个 UTF-8 字符并返回 FALSE（`pos-completer.c:460-466`）；
  随后 pipe 的「preedit 变了吗」判定（`pos-completer-pipe.c:322-325`）发现**变了** ⇒ 通知 `preedit` ⇒ 再 spawn 一次脚本 ⇒ **返回 TRUE**。
  ⇒ 调用方在 `:620` return：宿主**一个字节都没动**，只有 preedit 变短。
- **preedit 为空**：`add_preedit()` 走 `KEY_` 前缀分支返回 FALSE（`pos-completer.c:469-470`）⇒ pipe 判定「没变」⇒ **返回 FALSE**
  ⇒ 落到 `handle_backsapce()`。

> 推论（本轮取证的关键工具）：**pipe 每次被喂键都会 spawn 脚本并写一行日志**
> （`/usr/local/bin/elden-pinyin-completer:log_invocation()`，空 stdin 也会写）。所以该日志是「⌫ 是否进了 completer」的**逐键示踪器**。

### 1.3 `handle_backsapce()`：本地补丁把它改成了 IM 编辑

`src/pos-input-surface.c:317-335`（当前树）：

```c
  if (self->bs_mode == POS_BACKSPACE_MODE_WORD)
    handled = pos_input_surface_delete_last_word (self);
  if (handled) return;
  /* … Length unit is bytes ⇒ only reliably deletes single-byte characters. */
  pos_input_method_delete_surrounding_text (self->input_method, 1, 0, TRUE);
```

`patches-userland/stevia-059-20261129/layout/0006-backspace-via-input-method.patch` 的原文显示：**上游 0.59 这里本来是**

```c
-  pos_vk_driver_key_down (self->keyboard_driver, "KEY_BACKSPACE", POS_KEYCODE_MODIFIER_NONE);
-  pos_vk_driver_key_up (self->keyboard_driver, "KEY_BACKSPACE");
```

即「发真 BackSpace 键」。本地补丁为了 droidloom（`PITFALLS #774` 第 ②层）换成了 IM 编辑。**这是本次现象的唯一来源。**

### 1.4 下游链路（IM 编辑是否会被客户端应用）

| 段 | 代码 | 结论 |
|---|---|---|
| stevia → 合成器 | `src/pos-input-method.c:558-566`（`zwp_input_method_v2_delete_surrounding_text` + `commit(serial)`，serial 每次 `done` 自增，`:192`）| 与 wlroots 的 `current_serial` 同速自增（`wlroots-0.20.x/types/wlr_input_method_v2.c:88-103`、`:500-508`）⇒ **serial 不会错配**，请求会被接受 |
| wlroots | 同上 `:141-151`（`pending.delete`）| 无过滤 |
| phoc relay | `build/sync-phoc-20261129/src/input-method-relay.c:105-110`（`if (delete.before_length\|\|after) wlr_text_input_v3_send_delete_surrounding_text(...)`）；`:105` 前是 `relay_get_focused_text_input()`（`:69-79`）| 只要焦点 text-input 在就会转发；若焦点丢失则**连 preedit/commit 一起丢**，与「打字正常」矛盾 |
| 客户端 GTK3 | `im-wayland.so`（设备上 `/usr/lib/aarch64-linux-gnu/gtk-3.0/3.0.0/immodules/im-wayland.so`，含 `zwp_text_input_v3`+`delete_surrounding_text` 串）；逻辑 = `modules/input/imwayland.c:233-282`（GTK 3.24.49）| **有实现**；但 `text_input_delete_surrounding_text()` 直接用 `context->surrounding.text`，**无 NULL 检查**；`before_length` 字节 → 字符用 `g_utf8_pointer_to_offset(cursor-before, cursor)`；`_apply()` 里 **`len==0` 就整段不发**（`:269-278`）⇒ surrounding 缺失/为 0 时是**静默空操作** |
| 客户端 GTK4 | 设备 `/usr/lib/aarch64-linux-gnu/libgtk-4.so.1` 含 `delete_surrounding_text`；`gtk/gtkimcontextwayland.c:244-269`（4.18.6）逻辑与 GTK3 逐字相同 | 同上 |
| 客户端 Firefox | `widget/gtk/IMContextWrapper.cpp:434-435` 连接 `"delete_surrounding"` → `OnDeleteSurroundingCallback`（`/usr/lib/firefox/libxul.so` 里能查到 `delete_surrounding` 串）| **有实现**，但同样依赖客户端上报的 surrounding text；URL 栏能否提供 surrounding 未验证 |

⇒ **没有一个环节是「协议不支持」，但「客户端把这条编辑当成空操作」是现实可能**（GTK 的 `len==0` 早退、surrounding 缺失、某些 widget 不实现 retrieve-surrounding），而且**误删/删半个字符**的风险也来自这里。

---

## 2. 设备只读取证（命令 + 原始结果）

```console
$ ssh root@192.168.7.1 'ps -eo pid,comm,args | grep -E "phosh-osk|phoc|vosk"'
   1360 python3   /usr/local/bin/elden-vosk-bridge
   1382 phoc      /usr/local/lib/phoc-ime-20261129/phoc -v -S -C /usr/share/phosh/phoc.ini -E gnome-session --session=phosh
  93917 phosh-osk-stevi /usr/local/bin/phosh-osk-stevia --allow-replacement
$ sha256sum /usr/local/bin/phosh-osk-stevia
9d1991ee2454c0b34df8cdd0c023711eba98cf97fa41a5a16fdd4c8e7355626b   # = 0006 之后的件
```

```console
# ⚠ 读 dconf 必须给 HOME + DBUS + XDG_RUNTIME_DIR，并且用用户身份（否则读到 root 的库 = 全默认值）
$ setpriv --reuid=1001 --regid=1001 --clear-groups env HOME=/home/xuqianhui1001 \
    XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus \
    dconf dump /mobi/
[phosh/osk]
completion-mode=['hint', 'manual']
schema-migration=uint32 1
[phosh/osk/completers]
default='pipe'
[phosh/osk/completers/pipe]
command='/usr/local/bin/elden-pinyin-completer'
```

```console
# pipe completer 的逐键日志：部署（15:10）以来只有 1 行
$ ls -l /run/user/1001/elden-pinyin-calls.log   → 70 字节, mtime 12月2日 15:48
$ cat  /run/user/1001/elden-pinyin-calls.log
15:48:33	3ms	warm	preedit='e'	out=['鄂', '阿', '俄', '哦', '恶']
```

```console
$ journalctl -b _PID=93917 -o cat | tail
Animation did not finish in time: 0.000000          # 只有 1 行；无 GTK 警告/断言
$ journalctl -b _PID=1382 -o cat | sed -n '1,5p'    # phoc -v
[backend/drm/atomic.c:82] connector DSI-1: Atomic commit failed: …
# 全程无 input-method / text-input 相关调试行（phoc 的 relay 没有 g_debug 覆盖 commit 路径）

# 环境：只开了两个 debug 域 ⇒ stevia/pos-* 的 g_debug 完全没进日志
$ tr '\0' '\n' < /proc/93917/environ | grep G_MESSAGES_DEBUG
G_MESSAGES_DEBUG=phosh-rotation-manager,phosh-sensor-proxy-manager

# unit：Type=dbus，无 Environment=，Restart=on-failure
$ cat /usr/lib/systemd/user/mobi.phosh.OSK.service
ExecStart=/usr/local/bin/phosh-osk-stevia --allow-replacement
```

**日志说明**（§1.2 示踪器）：

- 只有 1 条 `preedit='e'`。这是一次正常键入（或手工 `echo e | elden-pinyin-completer` 的冒烟测试），两种解释都成立，**无法单凭它定案**。
- 但只要「preedit 非空时按 ⌫」，pipe **必然**再写一行（`preedit=''` 或更短串）。日志里没有 ⇒ 那次 ⌫ **没有进到 completer 的截断分支**（或用户根本没在 preedit 非空时按过）。
- 因此本次「无反应」落在 §1.3 的 **preedit 为空 → IM 编辑** 分支上，或键事件根本没到 OSK（后者会被「其它键正常」否定）。

---

## 3. 根因判断（逐条判定）

| # | 假设 | 判定 | 依据 |
|---|---|---|---|
| H1 | **`delete_surrounding_text` 未被客户端应用 ⇒ 一键无反应**（与 `handle_backsapce` 被本地补丁改成 IM 编辑叠加） | **主因（唯一能产生「完全无反应」）** | §1.3 + §1.4；GTK 的 `len==0` 早退 / surrounding 缺失是静默 no-op；终端必须收键而不是编辑；上游 0.59 本来就是发键 |
| H2 | 双删（preedit 删 1 + 宿主删 1 字节） | **不成立（pipe 下）**，属潜在陷阱 | `pos-completer-pipe.c:322-325` 会在 preedit 变化时返回 TRUE；`submit_symbol:620` 直接 return。只有「改了 preedit 却 return FALSE」的 completer 才双删（当前树没有） |
| H3 | pipe completer 吃掉退格 | **成立、且是设计**；只在 preedit 非空时发生 | §1.2；此时可见效果=preedit 变短（因此「吃掉」本身不构成 bug，但它把「宿主退格」全部挤到了空的 preedit 分支） |
| H4 | `is_completion_mode()` 恒真的副作用 | **成立**（本次的功能放大器） | `pos-input-surface.c:618-622` + `:2644-2656` + `:2661-2690`：pipe 名进「自组词」表 ⇒ completer-active 恒真 ⇒ 键盘模式恒 completion ⇒ 每个键先喂 completer；宿主里只剩已提交文本 |
| H5 | 按字节删 ⇒ 多字节无效 | **源码成立**；GTK 里通常「侥幸正确」 | `pos-input-surface.c:332-334` 注释 + `imwayland.c:248-257`（从 continuation byte 起步算 1 个字符）；keypad 分支 `:834-835` 是同一个坑 |
| H6 | phoc 侧丢弃（serial/焦点） | **不成立** | serial 双向同步（§1.4）；焦点丢失会连 preedit/commit 一起丢，与「打字/候选正常」矛盾 |

**根因一句话**：`rime/0006` 把「所有键先进 completer」变成常态，而 `layout/0006` 又把「completer 没吃掉的退格」从「真 BackSpace 键」换成了「一条客户端经常当空操作的 IM 编辑」⇒ 用户按 ⌫ 时既没有键事件也没有任何编辑 ⇒ 表现为完全无反应。

---

## 4. 修复方案与 diff 草案

文件：`/tmp/0007-backspace-via-real-key.patch`（对 `build/sync-stevia-20261129` 当前树，`git apply --check` **rc=0**，未落盘）

设计要点：

1. **默认发真 `KEY_BACKSPACE` 键事件**（回到上游 0.59 语义）。私有 keymap 已把 `KEY_BACKSPACE→BackSpace` 编进去（`src/pos-vk-driver.c:693` `extra_keysyms`，并避开了 electron 危险码 `:250-260`）⇒ 不依赖任何客户端的 text-input 能力；终端/GTK3/GTK4/Firefox 都按普通键盘处理。
2. **IM 编辑路径保留为开关** `POS_BACKSPACE_VIA_IM=delete-surrounding`（OSK 启动时读一次）⇒ 0.46 给 droidloom 的既有行为**不丢**，只是变成显式选择（Android 场景 `systemctl --user set-environment` 后重启 OSK 即可）。同时把它从「1 字节」改成「末个 UTF-8 字符的字节数」（`surround_before` 可用时）。
3. **keypad 分支改走共用 `pos_input_surface_submit_symbol()`**（= 上游 MR !344 v2 的形状）：① 先让 completer 吃；② 没吃就走 handle_backsapce（继承长按整词删除 + 上面的键/编辑选择）；③ 不再重复实现一份「1 字节删」。
4. **可分离的健壮性修**：pipe `on_communicate_finish()` 对空 stdout 做 `stdout_buf[strlen-1]` 越界读（`pos-completer-pipe.c:311-313`）。修后不影响任何现有行为。

```diff
--- a/src/pos-input-surface.c
+++ b/src/pos-input-surface.c
@@ -171,6 +171,8 @@
   /* Backspace handling */
   guint                       bs_repeat_id;
   PosBackspaceMode            bs_mode;
+  /* Delete host text through text-input-v3 instead of a BackSpace key event */
+  gboolean                    backspace_via_im;
   char                       *surround_before;
   /* layout-override */
   gboolean                    layout_overriden;
@@ -314,6 +316,24 @@
 }
 
 
+/* Number of bytes of the last UTF-8 character in the surrounding text */
+static guint
+pos_input_surface_last_char_len (PosInputSurface *self)
+{
+  const char *end, *prev;
+
+  if (gm_str_is_null_or_empty (self->surround_before))
+    return 1;
+
+  end = self->surround_before + strlen (self->surround_before);
+  prev = g_utf8_find_prev_char (self->surround_before, end);
+  if (prev == NULL)
+    return 1;
+
+  return MAX (1, (int) (end - prev));
+}
+
+
 static void
 pos_input_surface_handle_backsapce (PosInputSurface *self)
 {
@@ -327,11 +347,22 @@
   if (handled)
     return;
 
-  /* Delete through the input method so the compositor forwards an edit instead
-   * of a keystroke whose code only the virtual keyboard's private keymap
-   * explains (PITFALLS #774).  Length unit is bytes ⇒ only reliably deletes
-   * single-byte characters. */
-  pos_input_method_delete_surrounding_text (self->input_method, 1, 0, TRUE);
+  /* A text-input-v3 edit is relative to the surrounding text the client
+   * reported and its length unit is bytes, so clients disagree on what it
+   * deletes and some apply it as a no-op (a terminal even needs the key, not
+   * an edit).  Send a real BackSpace key event instead: the keymap built by
+   * pos-vk-driver maps `KEY_BACKSPACE` to the `BackSpace` keysym.  Only clients
+   * that forward keys by raw event code (droidloom, PITFALLS #774) need the
+   * IM-side edit, which `POS_BACKSPACE_VIA_IM=delete-surrounding` restores. */
+  if (self->backspace_via_im) {
+    pos_input_method_delete_surrounding_text (self->input_method,
+                                              pos_input_surface_last_char_len (self),
+                                              0, TRUE);
+    return;
+  }
+
+  pos_vk_driver_key_down (self->keyboard_driver, "KEY_BACKSPACE", POS_KEYCODE_MODIFIER_NONE);
+  pos_vk_driver_key_up (self->keyboard_driver, "KEY_BACKSPACE");
 }
 
 
@@ -827,17 +858,20 @@
   g_assert (POS_IS_KEYPAD (keypad));
 
   if (pos_input_method_get_active (self->input_method)) {
-    pos_input_surface_submit_current_preedit (self);
     /* Editing keys are not text: sending their name as a string types the
-     * literal "KEY_BACKSPACE"/"KEY_ENTER".  Backspace is deleted through the
-     * input method; other editing keys stay keystrokes. */
+     * literal "KEY_BACKSPACE"/"KEY_ENTER".  Backspace goes through the shared
+     * submit path so the completer gets to consume it first and so it inherits
+     * the long-press word delete; other editing keys stay keystrokes. */
     if (g_strcmp0 (symbol, "KEY_BACKSPACE") == 0) {
-      pos_input_method_delete_surrounding_text (self->input_method, 1, 0, TRUE);
-    } else if (g_str_has_prefix (symbol, "KEY_")) {
-      pos_vk_driver_key_down (self->keyboard_driver, symbol, POS_KEYCODE_MODIFIER_NONE);
-      pos_vk_driver_key_up (self->keyboard_driver, symbol);
+      pos_input_surface_submit_symbol (self, symbol);
     } else {
-      pos_input_method_send_string (self->input_method, symbol, TRUE);
+      pos_input_surface_submit_current_preedit (self);
+      if (g_str_has_prefix (symbol, "KEY_")) {
+        pos_vk_driver_key_down (self->keyboard_driver, symbol, POS_KEYCODE_MODIFIER_NONE);
+        pos_vk_driver_key_up (self->keyboard_driver, symbol);
+      } else {
+        pos_input_method_send_string (self->input_method, symbol, TRUE);
+      }
     }
   } else {
     pos_vk_driver_key_down (self->keyboard_driver, symbol, POS_KEYCODE_MODIFIER_NONE);
@@ -2473,6 +2507,8 @@
   gtk_widget_init_template (GTK_WIDGET (self));
 
   self->bs_mode = POS_BACKSPACE_MODE_CHAR;
+  self->backspace_via_im =
+    g_strcmp0 (g_getenv ("POS_BACKSPACE_VIA_IM"), "delete-surrounding") == 0;
   self->style_manager = pos_style_manager_new ();
   self->action_map = g_simple_action_group_new ();
   g_action_map_add_action_entries (G_ACTION_MAP (self->action_map),
--- a/src/completers/pos-completer-pipe.c
+++ b/src/completers/pos-completer-pipe.c
@@ -308,7 +308,8 @@
     goto out;
   }
 
-  if (stdout_buf == NULL)
+  /* Empty output is normal (e.g. after the preedit was deleted down to '') */
+  if (stdout_buf == NULL || *stdout_buf == '\0')
     goto out;
 
   /* Avoid empty string ('') at end of list */
```

**与 0.46 的兼容性**

| 0.46 既有行为 | 本方案 |
|---|---|
| native 客户端退格（上游发 vk 键） | **恢复**（默认路径） |
| droidloom 退格（`patches-userland/zh-ime-rime-20261123/layout/0006` 的 IM 编辑） | 用 `POS_BACKSPACE_VIA_IM=delete-surrounding` 显式打开；且长度从 1 字节变整字符（更好） |
| keypad 退格不再打 `KEY_BACKSPACE` 字面量 | 保持（并改为走共用路径，与上游 MR !344 v2 一致） |
| 长按整词删 | 不变（`handle_backsapce` 的 WORD 分支原样保留） |

**仓库配套动作（需父代理决定，本轮未做）**：`patches-userland/stevia-059-20261129/layout/0006-backspace-via-input-method.patch` 必须**重生成**（建议整件改写成上面的形状，而不是再叠 0007），否则该目录的「7 件补丁 round-trip 逐字一致」门禁会红（README §2）。另：`0006` 若被吸收，§4/§5 表里的描述也要同步。

---

## 5. 需要改设备状态的步骤（清单，**未执行**）

| # | 目的 | 命令 | 代价 / 回退 |
|---|---|---|---|
| S1 | **零成本示踪**：判定 ⌫ 是否进 completer | `ssh root@192.168.7.1 tail -f /run/user/1001/elden-pinyin-calls.log`，然后人在 OSK 上敲 `n i h a o ⌫ ⌫ x` | 只读，不改状态；回退 = Ctrl-C。预期：`n/nh…` 若看到 `preedit='niha'` 后紧接 `preedit='nih'` ⇒ completer 路径有效；若 ⌫ 后无任何新行且下一次键入的 preedit 仍带着被删字符 ⇒ ⌫ 离开了 completer 分支 |
| S2 | 判定「IM 编辑有没有到达客户端」 | 另起一个**带 `WAYLAND_DEBUG=1` 的测试客户端**（不动 OSK、不动会话）：<br>`WAYLAND_DEBUG=1 zenity --entry`（GTK3）/ `WAYLAND_DEBUG=1 gnome-text-editor`（GTK4）/ `WAYLAND_DEBUG=1 foot`（终端）| 新窗口 = 状态变化但完全可逆（关窗即可）；**建议父代理批准后由人按键**。看有没有 `zwp_text_input_v3@…delete_surrounding_text(before_length=1, after_length=0)` 与随后的 `done` |
| S3 | 看 stevia 自己走了哪个分支 | `systemctl --user set-environment G_MESSAGES_DEBUG=all`（或 `+pos-input-surface,+pos-completer,+pos-completer-pipe`）+ `systemctl --user restart mobi.phosh.OSK` | **OSK 重启**（~2 s，清 completer preedit/候选，不动会话）；日志里应有 `Key: 'KEY_BACKSPACE' symbol`、`Looking up string ''`（pipe 路径）或什么都没有（不可达分支）。回退：`systemctl --user unset-environment G_MESSAGES_DEBUG` + 再 restart。注意：`deploy.sh` 的 `pkill -x phosh-osk-stevia` 无效（comm 截断），要用 `systemctl --user restart` 或 `kill <pid>` |
| S4 | 看协议层完整请求序列 | 同 S3，但用 `WAYLAND_DEBUG=1` 代替 `G_MESSAGES_DEBUG` | 同上（日志量大，只看 `zwp_input_method_v2` 行） |
| S5 | 上机验证修复件 | 重编 → `DESTDIR` 打包 → `patches-userland/stevia-059-20261129/deploy.sh --apply root@192.168.7.1` | 已有流程；回退 `deploy.sh --rollback` 或解 `/tmp/stevia-059-overlay.prev.tar` |
| S6 | Android/droidloom 场景保留旧行为 | `systemctl --user set-environment POS_BACKSPACE_VIA_IM=delete-surrounding` + 重启 OSK | 会话级开关，随时 unset |
| S7 | 本机无可用内省工具 | `bpftrace`/`perf`/`gdb` **均不在设备上**（只有 `strace`/`wtype`/`ydotool`/`grim`）；`nm` 读不到 stevia 符号（已 strip）⇒ uprobe 方案不可行，别浪费时间 | — |

---

## 6. 验证判据（修复件上机后）

前置：`Completers default='pipe'`、`elden-vosk-bridge` 在跑、`completion-mode` 含 manual/hint（现状）。

| # | 场景 | 期望（修后） | 怎么读 |
|---|---|---|---|
| V1 | **Firefox 地址栏**：先输入 `abc`（随手按空格提交），再按 3 次 ⌫ | 每次少 1 个字符，**框内内容真的变短**；不再出现「按了没反应」 | 目视 + `tail -f /run/user/1001/elden-pinyin-calls.log`：preedit 为空时 ⌫ **不新增**日志行，但框里少字 ⇒ 走的是键路径（正是本次的判据） |
| V2 | **gnome-control-center 搜索框**（GTK4）| 同上；另外 `journalctl -b _PID=<osk> -o cat` 不得新增 CRITICAL/断言 | 目视 + journal |
| V3 | **terminal 布局**（`foot` 或已有终端）| ⌫ 必须产生真正退格（删字符 / 在 shell 行编辑里删字）；**这条只有键路径能通过**，若修前在此处也无反应即直接坐实 H1 | 目视；`foot` + `WAYLAND_DEBUG=1` 里应看到 `wl_keyboard.key`（keycode 对应 BackSpace），而不是 `delete_surrounding_text` |
| V4 | **中文 preedit**：敲 `nihao` → 候选（你好…）→ ⌫ | preedit 变 `niha`（**一次删一个音节字符**），候选随之刷新；连按 5 次到空 ⇒ 候选清空；再按 ⌫ ⇒ 删宿主已提交的字符（不再吞掉、不再删半个） | 目视 + pipe 日志须出现 `preedit='niha'`、`preedit='nih'`… 最后一条 `preedit=''` |
| V5 | **中文已提交**：选词「你好」提交后按 ⌫ | 删掉完整一个汉字（不是半个、不是不动）。修后走键路径 ⇒ 确定成立；若临时用 `POS_BACKSPACE_VIA_IM=delete-surrounding`，则看 `before_length` 是否 = 3（由 `pos_input_surface_last_char_len()` 给出） | 目视 + GTK 客户端 `WAYLAND_DEBUG` 里的 `delete_surrounding_text(3, 0)` |
| V6 | **数字键盘 ⌫** | 不退化成字面量、不吞；CJK/ASCII 都删整字符（走共用路径） | 目视 |
| V7 | 长按 ⌫ | 1 s 后整词删除（`BS_KEY_REPEAT_DELAY=700`、WORD 间隔 150 ms），行为与修前一致 | 目视 |
| V8 | pipe 空 stdout | 删到空 preedit 时候选区不应出现乱码候选（对应 hunk 3 的越界读） | 目视 |

---

## 7. 若判定为「上游 0.59 自身 bug」：issue 要点（**不发布**）

1. **`PosCompleterPipe::on_communicate_finish()` 空 stdout 越界读** — `src/completers/pos-completer-pipe.c:311-313`：`stdout_buf == NULL` 有判，但 `""` 时 `&stdout_buf[strlen-1]` = `buf[-1]`；触发条件 = 任何「喂进去的 preedit 变空」的编辑（如把最后一字符退格掉），此时 completer 无输出。修 = 判空串。**纯上游 bug，与本机补丁无关，可独立提。**
2. **`delete_surrounding_text` 缺少 UTF-8 对齐助手** — `src/pos-input-method.c:549-566` 直接把字节数透传；`pos-input-surface.c` 的调用点（本地件）只能猜 1 字节。建议上游提供 `pos_input_method_delete_last_char()`（用 `pos_completer`/IM 的 surrounding text 算末字符字节数），或在 `pos-input-surface` 里同一处收口。理由：协议长度是字节，客户端行为不一致（GTK3/GTK4 会向上取整、部分客户端夹取为 0 或删半个）。
3. **keypad 退格把键名当文本** — 已发 `World/Phosh/stevia` issue **#127** / MR **!344**（本机 `patches-userland/stevia-keypad-backspace-20261129/`）；本方案采用其 **v2 形状**（走共用 `submit_symbol()`），若 MR 被合入则本机 keypad hunk 可整件撤。
4. **（可选）`feed_symbol()` 的 handled 契约** — `pos-completer.c:434-470` 的 `add_preedit()` 对 `KEY_BACKSPACE` 会**改 preedit 却 return FALSE**，因此「是否被消费」只能由各 completer 自己再判「preedit 变没变」（pipe 在 `:322-325` 做了，别的 completer 不一定）。建议文档化或改返回值语义，否则第三方 completer 很容易双删。

---

## 8. 未做 / 风险

- **未执行任何设备写操作/重启/按键**（§5 的 S2–S6 全部待批准）。因此「IM 编辑是否被客户端应用」这一环仍属**推证**：链条上没有硬阻断，而 GTK/Firefox 的实现里都有「静默空操作」的早退条件（`imwayland.c:269-278` 的 `len==0`、surrounding 缺失）。要把它钉死需要 S2 或 S3。
- **补丁未编译**（只做了 `git apply --check`，rc=0）。没有 `ninja`，避免与项目「先抢 build-slot」规则冲突；父代理落补丁时请按 `patches-userland/stevia-059-20261129/README.md §2` 走 `ninja -C _b-059`。
- **`layout/0006` 补丁文件必须重生成**，否则补丁系列 round-trip 门禁会红（§4 末）。
- `POS_BACKSPACE_VIA_IM` 是**会话级**开关（OSK 启动时读一次），droidloom 与 native 应用共用一个 OSK 进程，无法按客户端区分；长期正解在 droidloom 侧（把 keysym 翻成 Android keycode，已记录为 droidloom #75）。
- 边角情形（沿用上游 MR !344 v2 的代价）：若 completer「active 但非 completion mode」（光标模式）且 preedit 非空，keypad ⌫ 现在会走键事件而不是清 preedit（修前是提交 preedit 再删）；概率极低，与上游一致。
- 设备上 `bpftrace`/`perf`/`gdb` 都没有，`nm` 也读不到符号（已 strip）⇒ 想无重启做指令级取证只能靠 `strace`（看不出 Wayland 语义）或 §5 的重启类手段。
