# phosh-osk-stub 0.46：数字键盘「ABC」切走后回不去（T49）—— 定因 + 补丁 0003 上机

**日期**：2026-11-28 22:30–22:50 · **执行**：父代理（串行）· **设备**：U2（`ssh elden`，用户 `xuqianhui1001`）
**产物**：`patches-userland/zh-ime-rime-20261123/layout/0003-osk-stub-keypad-menu-return.patch`（第 6 枚本地补丁）
**结论**：**机制查清 + 补丁已编已装**（`/usr/bin/phosh-osk-stub` sha256 `361e393b…de71d`，`ime-single-stack.sh` C1–C9 全绿）；
**「按 Keypad 回数字面板」这一按的真实手指验证仍未做完**（触摸注入在 `scale=3.0` 下对小按键不可靠，见 §3）⇒ **待用户手动确认一次**。

## 1. 定因（源码级，phosh-osk-stub 0.46.0 上游树）

| 现象 | 机制 | 位置 |
|---|---|---|
| 数字/电话输入框唤出的是**数字键盘**（`PosKeypad`） | `on_im_purpose_changed()` 按 `POS_INPUT_METHOD_PURPOSE_{NUMBER,DIGITS,PIN,PHONE}` 把 deck 的可见 child 切成 `self->keypad`，并按用途设 `letters-visible`/`symbols-visible`/`decimal_separator` | `src/pos-input-surface.c:1103-1170` |
| 键盘右下角那个 **ABC** 键 | `keypad.ui` 里的普通按钮，`clicked` → `on_done_clicked` → `PosKeypad::done` → `on_keypad_done()` → **`hdy_deck_set_visible_child(self->deck, self->last_layout)`**（切回字母布局） | `src/ui/keypad.ui:184-203`、`src/pos-input-surface.c:617-620` |
| **回不去**数字键盘 | 字母布局唯一的「123」键只是 `PosOskWidget` 的**层**切换（NORMAL↔SYMBOLS↔SYMBOLS2，`add_common_keys_pre()`/`switch_layer()`），不会切回 `self->keypad`；而 `on_im_purpose_changed()` 只在**用途变化**时才会把 deck 切回 keypad，用途没变 ⇒ 整场会话都回不去 | `src/pos-osk-widget.c:326-395, 745-790` |
| 唯一「例外」 | 字母布局的布局菜单里只有 `English (US)`/`Terminal`/`Emoji`/`Word completion`/`Keyboard Settings`；`select-layout` 也只认命名 osk + `terminal` + `emoji` | `src/pos-input-surface.c:663-760` |

**上游 `main` 同样没有这条路径**（金标核对：`glab api --hostname gitlab.gnome.org
'projects/guidog%2Fphosh-osk-stub/repository/files/src%2Fpos-input-surface.c/raw?ref=main'`，项目已改名
`World/Phosh/stevia`，2660 行，`grep -n "keypad"` 只有用途切换与 `on_keypad_done`，无回程入口）⇒ 不是我方配置问题。

补充：数字键盘布局里**没有布局菜单键**（`keypad.ui` 的 grid 只到 `*`/`0`/`#`/`ABC`/⌫/↵），所以「从数字键盘开菜单」
这条路本来就不存在 —— 回程入口必须放在**字母布局**的菜单里。

## 2. 补丁 `0003`（只改 `src/pos-input-surface.c`，+66/−2）

1. 新增 `pos_input_surface_purpose_wants_keypad()`：`NUMBER/DIGITS/PIN/PHONE` 为真（与 `on_im_purpose_changed` 口径一致）。
2. `select-layout` 支持 `"keypad"`：用途需要数字键盘时把 deck 切到 `self->keypad`（沿用 emoji/terminal 的既有写法）。
3. 布局菜单在该用途下多一项 **`Keypad`**（`_("Keypad")`，走同一个 `win.select-layout` action）。
4. 顺带修一个潜在类型误用：`menu_activated()` 原来无条件 `POS_OSK_WIDGET (visible_child)`，
   而可见 child 可能是 `PosKeypad`/emoji picker（非 `PosOskWidget`）⇒ 现在按类型取名字（`keypad`/`terminal`）。

行为：数字用途 → 数字键盘 → 按 ABC 去字母 → 布局菜单 → **Keypad** → 回到数字键盘（用途没变也能回）。
字母布局自身的「123」数字层保持不变（照旧可打符号）。

## 3. 上机与验证（哪条验了、哪条没验，逐条列出）

装：`sudo -n install -m755 phosh-osk-stub /usr/bin/phosh-osk-stub` + `pkill -x phosh-osk-stub`（phosh 按需重拉）。

| 判据 | 结果 |
|---|---|
| 二进制含全部钩子（漏一枚会静默丢功能） | ✅ `strings … \| grep -c ELDEN_OSK_HAPTIC` = **3**、`Rime` = 28、`NEEDED` 含 `librime.so.1`、max GLIBC 2.34 |
| 桌面栈没被搞坏 | ✅ `scripts/ime-single-stack.sh` **C1–C9 全 OK（FAIL=0）** |
| 数字用途仍唤出数字键盘 | ✅ 自建 GTK3 测试窗（`Gtk.Entry` + `InputPurpose.PHONE`）点进去即出数字键盘、`2`/`*` 能落字（截图 `keypad`） |
| 菜单在数字用途下出现 **Keypad** | ⚠️ **未验**（见下） |
| 按 Keypad 真的回到数字键盘 | ⚠️ **未验** |
| 字母用途下菜单**不**出现 Keypad | ✅ 侧证：Settings 搜索框（NORMAL 用途）打开布局菜单，看到 `English (US)/Terminal/Emoji/Word completion/Keyboard Settings`，**无 Keypad**（符合设计） |

**为什么没验**：本机 DSI-1 `Scale: 3.000000`（`wlr-randr`），而 `tools/uinput-touch` 的 `VS_W/VS_H` 默认
1904×3042（物理像素）。实测同一坐标能命中的目标尺寸忽大忽小：`tap 1655 2380`（按截图应为数字键盘的 ABC 键）
两次都落成 `*`（左下角键），`VS_W=634 VS_H=1013` + 逻辑坐标 `238 839` 落成 `2`（上一行键）
⇒ **虚拟绝对坐标与 phoc 的 scale/transform 换算不可靠**，小按键（OSK 单键 ≈ 70×70 逻辑像素）无法盲打。
已登记 `PITFALLS #769`（含判据与安全用法：只对 ≥200px 的目标、或先做比例标定）。

**待用户手验（一次，30 秒）**：解锁 → 点一个电话/数字输入框（自建测试窗或任何带数字 field 的应用）→ 按键盘右上
`ABC` → 按左下**布局菜单**（`123` 右边那个图标）→ 列表里应出现 **Keypad** → 点它应回到数字键盘。

## 4. 残差

- `Keypad` 这一项目前是**英文标签**（`_("Keypad")`），i18n 走 `po/`，本机语言是 `zh_CN` 时显示英文属预期；要中文标签需加 `po/zh_CN.po` 条目（未做）。
- 数字键盘本身仍**没有**布局菜单键（上游设计如此），所以入口只能从字母布局进；如果用户希望「从数字键盘一键回字母再一键回数字」，
  下一步应当是给 `keypad.ui` 加一个菜单键，而不是只靠菜单项 —— 这需要用户先确认当前 UX 够用。
- 上游可行性：改动小、只碰 `pos-input-surface.c`、与既有 `terminal`/`emoji` 分支同构 ⇒ 可提 MR；
  但上游对「布局菜单里加用途相关项」的取舍未验证，先留本地。

## 5. 复现（最小）

```sh
P=/home/xuqianhui/y700-elden/patches-userland/zh-ime-rime-20261123
cd /tmp/osk46/phosh-osk-stub-0.46.0      # 上游 0.46.0 原树
patch -p1 --dry-run < $P/layout/0003-osk-stub-keypad-menu-return.patch   # offset -14（对已打前 5 枚的树出），内容一致
strings /usr/bin/phosh-osk-stub | grep -c Keypad                         # 45（含 UI 字符串）
ssh elden 'sha256sum /usr/bin/phosh-osk-stub'                            # 361e393b…de71d
```
