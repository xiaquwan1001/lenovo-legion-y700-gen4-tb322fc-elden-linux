# T55 退格回归（Android 里 OSK ⌫ 不删）——根因裁定、最小判据、修法草案（2026-12-03）

> 性质：**只读审计 + 主机侧代码链裁定**。设备侧只跑了读命令（`ssh` 读文件/sha/环境/strings），
> 没有写设备、没有改 `patches/`、没有 commit/push、没有外发。
> 输入（父代理已取，本文直接引用不重复）：Settings 搜索框里 host `ydotool` 打 `hello` 成功；
> `device-ctl key 14`（KEY_BACKSPACE）**能删**；真手指按 OSK ⌫ **不删**；uinput 点 OSK 层不生效（`PITFALLS #753`）。

## 0. 结论（一句话 + 三行数字）

**OSK 的退格不是走不通，而是走了一条 droidloom 读不懂的编码**：12-02 的 `08-0007-backspace-via-real-key` 把 stevia 默认从
「IM 编辑（`delete_surrounding_text`）」翻回「真 `KEY_BACKSPACE` 键事件」，而这条键事件走 **vk 私有 keymap 的顺序分配码**，
字母表的 us 布局算出来是 **174**；droidloom（宿主件是 54 源自编件，sha `ab19b24b…`）把 raw code 原样当 Android evdev，
Android 侧 `android_keycode()` 表只覆盖 1–126/139/158/159，**174 无表项 ⇒ 整条 sample 被拒并 `state.reset()`**。
所以：文字走 `commit_string`（文本通道）能进、物理键 14 能删、OSK ⌫ 一个事件都没落地。

- 在役 OSK 件 = `/usr/bin/phosh-osk-stevia` sha **`1cff4249…`** = `out/stevia-t98-20261203`（补丁 01..13，**含 08**），
  `strings | grep -c POS_BACKSPACE_VIA_IM` = **1**，`systemctl --user show-environment` **没有**该变量 ⇒ 运行中走**真键事件**分支。
- us 布局符号数 **120** ⇒ `KEY_BACKSPACE` 私有码 = **174**、`KEY_ENTER` = **171**，两者都**不在** `android_keycode()` 表内。
- 宿主件 `/usr/bin/droidloom-wayland` sha **`ab19b24b…`**（= `build/droidloom-54-src` 自编，可审计）；Android 侧
  `libinputflinger.so` 属 55 runtime（**无源码**，见 §5）。

## 1. 在役状态取证（本轮只读命令与读数）

```console
$ ssh root@192.168.7.1 'readlink -f /proc/40209/exe; sha256sum $(readlink -f /proc/40209/exe)'
/usr/bin/phosh-osk-stevia
1cff42499b0b14e62be2ff88bbda0964da7a9ca70ccce31398d8d5b1637b2e97   # = out/stevia-t98-20261203/meta.txt
$ ssh … 'strings -a /usr/bin/phosh-osk-stevia | grep -c POS_BACKSPACE_VIA_IM'    → 1
$ ssh … 'systemctl --user show-environment | grep -i backspace'                  → (无输出)
$ ssh … 'gsettings list-recursively mobi.phosh.osk.Completers'
mobi.phosh.osk.Completers auto-space true
mobi.phosh.osk.Completers default ''                    # 没有完成器 ⇒ 完成器不参与（见候选 4）
mobi.phosh.osk.Completers sources ['emoji', 'keyword']
$ ssh … 'gsettings get org.gnome.desktop.input-sources sources'   → @a(ss) []   # 空 ⇒ stevia 回落 base_layout "us"
$ ssh … 'sha256sum /usr/bin/droidloom-wayland'  → ab19b24b21cf1b6538edeb29ae6ad92eeb1450586f4cc21cb4374a4418b37b63
$ ssh … 'grep -o "\"release\": [0-9]*" /usr/share/droidloom/package.json'  → "release": 55
```

源码树（全部只读）：

| 面 | 树 | 说明 |
|---|---|---|
| stevia | `~/elden-cache/wt/stevia-rebase-20261202`（v0.59.0 `810aba7` + 01..13） | 与在役件同源同补丁集（T98 meta 记 `out/stevia-t98-20261203` 由该树增量编） |
| phoc | `~/elden-cache/wt/phoc-059-rebase-20261202`（0.59.x）+ `wlroots-0.20.x` 子项目 | 设备 T98 会话件同源 |
| droidloom 宿主件 | `build/droidloom-54-src` | 设备 sha 与 54 自编件一致 ⇒ **可审计** |
| droidloom Android 侧 | **缺 55 源**，只有 `build/droidloom-54-src` | 见 §5 缺口与替代取证 |

## 2. 逐环节审计

### (a) stevia：两枚补丁语义差异 + 在役的是哪一条

| 补丁 | `pos_input_surface_handle_backsapce()` | keypad ⌫ | 交互 |
|---|---|---|---|
| `06-0006-backspace-via-input-method.patch`（11-29） | **无条件**改成 `pos_input_method_delete_surrounding_text(1, 0, TRUE)` | IM 活跃时也改走同一 IM 删除 | 为绕开 droidloom「只转 raw code」（`PITFALLS #774`） |
| `08-0007-backspace-via-real-key.patch`（12-02） | **默认翻回真键事件** `pos_vk_driver_key_down/up("KEY_BACKSPACE")`；只有 `POS_BACKSPACE_VIA_IM=delete-surrounding` 时才走 IM 删除，且长度改用末个 UTF-8 字符字节数 | 改走共用 `pos_input_surface_submit_symbol()`（先喂完成器，继承长按整词删） | 为修 12-02 的「原生客户端一个动静都没有」（`archive/20261219-reports-old/stevia-backspace-fix-20261202.md` §0/§1） |

**在役 = 08 生效（不是 06）**：`1cff4249…` 是 01..13 全量件；08 在 06 之后重写了同一函数，语义以 08 为准
（worktree `src/pos-input-surface.c:347-365`）；`POS_BACKSPACE_VIA_IM` 设备未设 ⇒ **默认分支 = 真键事件**。

真键事件这条链的取值推导（关键）：

1. `pos_input_surface_submit_symbol()`（`:624`）→ `is_bs` → `pos_input_surface_handle_backsapce()`（`:338`）
2. 完成器不参与（`is_completion_mode()` 为假：无完成器）→ `POS_BACKSPACE_VIA_IM` 未设 → `:364-365`
   发 `pos_vk_driver_key_down/up("KEY_BACKSPACE")`
3. `pos_vk_driver_set_keymap_symbols()`（`pos-vk-driver.c:685`）**从 `KEY_1`=2 起顺序分配**私有码，
   逐码 `get_next_valid_keycode()` 跳过 Electron 保留码（`:333`，保留表 `:245`，其中 `case KEY_BACKSPACE` 在 `:262`）
4. 符号用完后才轮到 `extra_keysyms[] = {KEY_ENTER, KEY_BACKSPACE, KEY_LEFT, RIGHT, UP, DOWN}`（`:691-698`、`:721-728`）
   ⇒ **编辑键也拿顺序码，而不是自己的 evdev 码**
5. `pos-virtual-keyboard.c:146` 把该码**原样**发给合成器（不 +8、不翻译）

按 us 布局（120 个符号，`src/layouts/us.json` 四层全展开）逐码复算（复现脚本见 §6）：

```
KEY_BACKSPACE → 174        KEY_ENTER → 171
（符号段 2..169 共 120 个，跳过 14/56/58/59…；ENTER 跳过 170 取 171，BACKSPACE 跳过 172/173 取 174）
```

### (b) phoc 中继：`delete_surrounding_text` 是原样转发的（这条链没坏）

- `src/input-method-relay.c:86 handle_im_commit()`：`preedit`（`:91-95`）、`commit_text`（`:96-99`）、
  **`delete.before_length || delete.after_length`（`:100-110`）**逐个原样投给**当前聚焦的** text input，
  最后统一 `wlr_text_input_v3_send_done()`（`:111`）。⇒ IM 删除只要发出来就会被转发，长度单位（字节）不减损。
- 键事件侧：`wlroots-0.20.x/types/wlr_virtual_keyboard_v1.c:91-95`
  `event.keycode = key; wlr_keyboard_notify_key(...)` ⇒ **vk 客户端给什么码就往下发什么码，不改写**。
  即第 (a) 步算出的 174 原封不动到达 droidloom。

### (c) droidloom：`delete_surrounding_text` 通；**raw keycode 翻译不通**

- IM 删除链（**通**，前提是 stevia 真的发 IM 删除）：
  `text_input.rs:440-445` `DeleteSurroundingText{before,after}` → `edit.before/after` →
  `done()`（`:314`，早退条件 `:320`；`serial`/`enabled` 不匹配则丢弃）→ `queue_edit()`（`:346`）
  → Android `HostInputMethod.apply()` `:176-188`：`ByteOffsets.utf16Length(getTextBeforeCursor(4096…), beforeBytes, true)`
  → `connection.deleteSurroundingText(before, after)`（字节→UTF-16 的换算是做过的，不是 1 字节原样）。
- 键事件链（**不通**）：`main.rs:3242/3270/3298` 一律 `keycode: event.raw_code` → 宿主件把原始码打进原生输入协议
  → Android 侧 `droidloom-window-policy/src/input.rs:321` `android_keycode(sample.code).ok_or("unsupported evdev key")?`
  → `input_keys.rs:2-92` 表（`14 => 67 // DEL`、`28 => 66 // ENTER`，`_ => return None`）
  → `input_ffi.rs:568-573`：**`eprintln!("Droidloom native input sample rejected: {error}")` + `state.reset()`**
  （一次非法码还会清掉该 cell 的按键/手势状态）。
- 174 / 171 **不在表内**（表最大 159，且中间有洞）⇒ 每次 OSK ⌫ 都是「一条被拒的 sample」，Android 侧什么都没收到。
  这也是为什么 `device-ctl key 14`（真 evdev 14 → `14 => 67`）能删。

## 3. ① 能区分「哪一环丢了删除」的最小判据

按「要不要真手指 / 要不要改会话」排序，P1 是首选（**一条命令、零仪器、零设备写**）。

**P1（零手指、零仪器；把 stevia 从变量里摘出去）**
在 Android Settings 搜索框里先造出文本（`ydotool type "hello"` 已经会），然后：

```console
$ ssh root@192.168.7.1 'ydotool key 14:1 14:0'    # 对照：真 evdev 14 → 会删（已知）
$ ssh root@192.168.7.1 'ydotool key 174:1 174:0'  # 174 = KEY_EXIT 的真实 evdev 码，= OSK ⌫ 算出的值
```

- **14 删、174 不删** ⇒ 丢失点在「raw code → Android keycode」这一跳（=`(c)` 的翻译层），与 OSK、与 IM 都无关；
  配合 §2(a) 的 174 推导，整条裁定闭合。
- **174 也删** ⇒ 我的数值推导错（那就要回到 (a)，用 P4 抓真实码）。

> 为什么等价：`ydotool` 走 uinput→libinput→phoc，phoc 对真键盘与 vk 键盘**都只转 raw code**（§2(b)），
> droidloom 也只看 `raw_code` ⇒ 「evdev 174」和「vk 私有码 174」在 droidloom 眼里是同一件事。

**P2（真手指；判 stevia 本身发得对不对）**
同一会话里对一个**原生 GTK** 输入框（如 `gnome-text-editor`，用 `ydotool click` 聚焦即可）按 OSK ⌫：

- **能删** ⇒ stevia 发的是「本客户端 keymap 可解析」的合法键事件（vk keymap 里 `<I182>` = `BackSpace`），
  丢在后面 ⇒ 与 P1 结论一致；
- **不删** ⇒ 丢在 stevia 侧（那就查完成器/preedit，或 vk 驱动是否真的触发了 `handle_backsapce`）。

**P3（零仪器旁证，可让用户顺手做）**
OSK 的 **Enter/Return** 在 Android 里是否同样无效？`KEY_ENTER` 算出 171，同样出表 ⇒ **应同样无效**。
「字母能进、⌫ 和 Enter 都不动」这个组合本身就把问题钉在「编辑键 raw 码」上；若 Enter 反而是好的，则我的推导要重查。

**P4（要数值直证时的两条，需改会话环境，故只作后备）**
- `WAYLAND_DEBUG=1` 加到 droidloom-wayland 的 user 环境 → 按 ⌫ 看 `wl_keyboard.key(..., 174, 1)`；
- 或给 OSK 加 `G_MESSAGES_DEBUG=all` → 抓 `pos-vk-driver.c:438` 的 `keymap:` 全文日志（能直接读出 `<I182>` 与私有码表）。

## 4. ② 候选根因（按证据强弱排序）

| # | 候选 | 源码证据 | 判定 |
|---|---|---|---|
| 1 | **stevia 08 把默认翻回真键事件 + vk 私有码 174 出 Android 表 ⇒ sample 被整条拒**（主因） | stevia `pos-input-surface.c:347-365`、`pos-vk-driver.c:688/711-728`、`pos-virtual-keyboard.c:146`；wlroots `wlr_virtual_keyboard_v1.c:91-95`；droidloom `main.rs:3242/3270/3298`、`input_keys.rs:91`、`input.rs:321`、`input_ffi.rs:571-573` | **成立**（静态闭合；P1/P3 可一次实测确认） |
| 2 | **11-29 的绕行手段（IM 删除）已退役且设备没重新开启** —— 不是独立 bug，而是「没有兜底」 | vs `archive/20261219-reports-old/droidloom-osk-backspace-20261129.md` §3；设备 `show-environment` 无 `POS_BACKSPACE_VIA_IM`；IM 链本身完好（phoc `:100-111` / `text_input.rs:440` / `HostInputMethod.java:176-188`） | **成立**（解释为什么没有第二条路顶上） |
| 3 | **Android 侧 55 runtime 与 54 源不同**（本仓无 55 源） | 只能间接取证：`libinputflinger.so` 内 `unsupported evdev key` ×1、`Droidloom native input sample rejected: ` 存在、**无 `keysym`/`xkb` 字符串**（§5） | **未被排除的缺口**，但方向一致（仍是 raw-evdev 表驱动、无 keysym 路径） |
| 4 | 完成器吞退格（`pos-input-surface.c:649-651` + `pos-completer-pipe.c:331-372`） | `pos_completer_add_preedit()` 在 preedit 非空时把 `KEY_BACKSPACE` 消进 preedit 并返回 FALSE/TRUE | **当前不命中**：`mobi.phosh.osk.Completers default ''`（无完成器）。若哪天启用且 preedit 非空，会复现「原生客户端也删不掉」，与本次症状不同 |
| 5 | 键路由跑偏（`key_target()` = `focused.or(text_input.entered)`；触摸不更新焦点） | `main.rs:2436` | **已排除**：`device-ctl key 14` 能删 ⇒ 目标正确 |

**顺带发现的既有文档失准**（不建议本轮改，交父代理裁决）：`PITFALLS #774` 的「修 = droidloom `0004` + osk-stub `0006`」在
12-02 之后**只对 `POS_BACKSPACE_VIA_IM=delete-surrounding` 成立**；默认路径已回到 ② 描述的坏状态。

## 5. 缺口与替代取证（诚实标注）

- **拿不到 55 的 Android 侧源码**（本仓只有 `build/droidloom-54-src`）。本轮用它替代取证，得到两条与版本无关的事实：
  1. 设备在跑的 Android 输入合流件 = `/usr/lib/droidloom/runtime/lib64/libinputflinger.so`（5730952 B），
     内含字符串 `unsupported evdev key`（1 处）、`Droidloom native input sample rejected: `，**不含** `keysym` / `xkb`；
  2. 宿主 `droidloom-wayland` 的 sha = 54 源自编件 `ab19b24b…` ⇒ **协议发送端就是只发 raw evdev 的那一版**。
- 仍需一次实测才能把 54→55 的「表项是否逐项相同」变成读数（P1/P3 即可；若 P3 的 Enter 也无效，表项差异就与我们无关了）。
- `input_keys.rs:17 (14=>67)` 这类表项在 55 里是否被加过（比如补了 174）无法从源码证明 —— **但即使补过，也改变不了「借私有码当 Android keycode」这个设计缺陷**，只会让某些布局/符号数下表现成「按退格却输入了别的键」。

## 6. ③ 修法草案（哪一侧 / 改什么 / 怎么回滚）

> 三选一或组合；都不动 `patches/` 现有件，新补丁落在独立目录。

### A. 设备侧即时恢复（0 行代码，先止血；**有代价**）

在 droidloom 会话里把 11-29 的绕行开关打开，让退格重新走 IM 删除（这条链 §2(c) 已证通）：

```console
$ ssh root@192.168.7.1 'systemctl --user set-environment POS_BACKSPACE_VIA_IM=delete-surrounding \
    && sudo systemctl restart greetd \
    && systemctl --user start droidloom.service'   # 必须换会话（PITFALLS #756：别 pkill OSK）
```

- 预期：Android 搜索框 OSK ⌫ 可删（1 字节字符稳；CJK 因 08 已改成「末个 UTF-8 字符字节数」也能整字删）。
- **代价**：同一个 OSK 对**原生 GTK 客户端**会退回 12-02 的坏行为（`delete_surrounding_text` 在很多客户端是空操作）
  ⇒ 这条只能是临时手段。
- 回滚：`systemctl --user unset-environment POS_BACKSPACE_VIA_IM` + 再换会话。

### B. stevia 侧根治（**推荐**，改动小、形状上游友好）

**改什么**：让**编辑键保留自己的 evdev 码**，不再被顺序分配。两处小改（新增目录
`patches-userland/stevia-t55-20261203/`，不要动 01..13）：

```diff
--- a/src/pos-vk-driver.c   (在役树 src/pos-vk-driver.c:245 保留表)
+++ b/src/pos-vk-driver.c
@@ is_valid_for_electron_apps()
   switch (eventcode) {
+    /* Editing keys keep their evdev codes so clients that forward the raw
+     * code (not just those reading the keymap) see the right key. */
+  case KEY_ESC:
   case KEY_BACKSPACE:
+  case KEY_TAB:
+  case KEY_ENTER:
     /* 50 */
   case KEY_LEFTALT:
@@ get_next_valid_keycode 之后 / set_keymap_symbols 的 extra 段（:721-728）
-  for (int n = 0; extra_keysyms[n].key; n++, keycode++) {
-    PosKeycode *pos_keycode = g_new0 (PosKeycode, 1);
-    keycode = get_next_valid_keycode (keycode);
-    pos_keycode->keycode = keycode;
-    g_hash_table_insert (self->keycodes, g_strdup (extra_keysyms[n].key), pos_keycode);
-  }
+  for (int n = 0; extra_keysyms[n].key; n++) {
+    PosKeycode *pos_keycode = g_new0 (PosKeycode, 1);
+    pos_keycode->keycode = extra_keysyms[n].keycode;   /* evdev 码，不再顺序分配 */
+    g_hash_table_insert (self->keycodes, g_strdup (extra_keysyms[n].key), pos_keycode);
+  }
```

（`PosKeysym` 加 `guint keycode` 字段，`{ "KEY_BACKSPACE", "BackSpace", KEY_BACKSPACE }` 之类；
`build_keymap()` 已经按键值 +8 生成 `<I%.3d>` 与 `key <I%.3d> { [ %s ] }`，所以 GTK/Electron 侧语义不变。）

- **效果**：`KEY_BACKSPACE`→14、`KEY_ENTER`→28 对**所有**客户端成立（吃 raw 码的 droidloom 与吃 keymap 的 GTK 同时正确），
  A 方案的两难消失；`is_valid_for_electron_apps()` 的既有注释意图（「给 Electron 留出 raw 码」）也被补齐到编辑键上。
- **验证顺序**：`git apply --check` → 交叉编（`build-slot take`）→ `diff -rq` 只差一枚文件 → 上机前先按 `P1`
  （`ydotool key 14` 与 `174` 的对照会随本补丁一起改变：补丁后 OSK ⌫ 发的就是 14）→ 再真手指。
- **回滚**：装回 `out/stevia-t98-20261203/phosh-osk-stevia`（`1cff4249…`）+ 换会话。
- **风险**：把 1/15/28 加进保留表后符号段的连续码会多处几个空洞（不影响功能，只是位移）；terminal 布局不受影响
  （它本来就用 `keycodes_common` 的 evdev 码，`pos-vk-driver.c:445-455`）。

### C. droidloom 侧根治（上游 issue #75 的真修；改动更大）

`press_key/repeat_key/release_key` 改成按 **keysym** 翻译而不是 `raw_code`：SCTK 已经从合成器下发的 keymap
（含 stevia 的私有 keymap）解析出 `KeyEvent::keysym`，把 `BackSpace→14 / Return→28 / …` 映射成 evdev 再进协议即可，
Android 侧（55 `libinputflinger.so` 只吃 evdev）不用动。

- 代价：要重建宿主件并保持与 55 runtime 的同代关系（`PITFALLS #776`）；且 55 一旦覆盖安装会抹掉自编件（`PITFALLS #768`）。
- 回滚：还原 `/usr/bin/droidloom-wayland` 备份件 + `droidloomctl restart`。
- 建议：**先做 B**（一处根因、所有 raw-code 客户端受益），把 C 作为上游素材与「将来 55 源可得时」的正解。

### D. 上游动作（不阻塞本地）

- stevia：B 的形状可以提 MR（编辑键用固定 evdev 码 + `is_valid_for_electron_apps()` 补齐）；与已开的 !344 不冲突。
- droidloom：issue #74/#75 已开，B 落地后 #75 在**本机**不再是阻断项，但上游仍应修（别家 vk 客户端同样私有码）。
- 按项目 `AGENTS.md` 外发策略：新补丁/信件必须先 `scripts/send-approval.sh --request` 给用户二次核对。

## 7. 复跑命令（数值推导可复现）

```console
$ cd ~/elden-cache/wt/stevia-rebase-20261202 && python3 - <<'EOF'
import json
invalid={14,56,58,59,60,61,62,63,64,65,66,67,68,84,87,88,95,97,100,101,102,103,105,106,
         107,108,111,112,127,130,138,139,141,142,144,145,147,148,149,151,153,154,156,
         157,158,159,160,161,170,172,173,175,176,177,178,181}   # src/pos-vk-driver.c:245
nx=lambda k: next(x for x in range(k,k+400) if x not in invalid)
d=json.load(open('src/layouts/us.json')); seq=[k[0] if isinstance(k,list) else k.get('symbol')
    for lv in d['levels'] for row in lv['rows'] for k in row]
code=2
for s in seq: code=nx(code); code+=1
m={}
for name in ("KEY_ENTER","KEY_BACKSPACE","KEY_LEFT","KEY_RIGHT","KEY_UP","KEY_DOWN"):
    code=nx(code); m[name]=code; code+=1
print(len(seq), m)
EOF
120 {'KEY_ENTER': 171, 'KEY_BACKSPACE': 174, 'KEY_LEFT': 179, 'KEY_RIGHT': 180, 'KEY_UP': 182, 'KEY_DOWN': 183}
```

> 布局相关的诚实说明：174 是**当前设备口径**（`input-sources` 空 ⇒ `base_layout "us"`，`pos-input-surface.c:2330`）算出的；
> 换布局/符号数不同则该值平移，但**只要 ≥ 160 就依旧出表**；即使某布局恰好落到表内，也会打成**别的 Android 键**
> （例如 106→DPAD_RIGHT：光标乱跑而非删除）——两种都是「退格不删」。
