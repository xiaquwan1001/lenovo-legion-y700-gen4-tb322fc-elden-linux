# T55 退格根治 —— 方案 B（stevia 编辑键保留自身 evdev 码）：补丁 + 交叉编件（2026-12-03）

> 性质：**主机侧实现**。已出补丁、静态自检、交叉编件，**没有写设备**、没有 commit/push、没有外发；
> 设备侧本轮**一条命令都没跑**（读数全部引用 `archive/20261219-reports-old/t55-backspace-regression-20261203.md` §0/§1）。
> 输入：根因裁定与方案 B 草案 = `archive/20261219-reports-old/t55-backspace-regression-20261203.md` §0/§2/§6 B。
> 上机验收由**父代理**执行（§5）。

## 0. 结论（一句话 + 三行数字）

OSK ⌫ 之所以在 Android 里"一个事件都没落地"，是**我们发的码不是它认的码**（顺序分配的 us 布局 = **174**，
Android `android_keycode()` 表只覆盖 1–126/139/158/159）。本补丁不改任何调用点、不改键图语义，
只让 **Enter / BackSpace / 四个方向键用自己的 evdev 码**（14/28/103/105/106/108）——吃 raw 码的 droidloom 与吃键图的 GTK 同时正确。

- **补丁 = 1 枚**（`patches-userland/stevia-t55-20261203/0001-editing-keys-keep-evdev-codes.patch`），只改 `src/pos-vk-driver.c`，+24/−12 行。
- **us 布局：`KEY_BACKSPACE` 174 → 14、`KEY_ENTER` 171 → 28**；键图的 keysym 文本对 60 个布局**逐字未变**。
- **件 = `out/stevia-t55-20261203/phosh-osk-stevia`**，sha256 `bc9f7ed0…`、max GLIBC 2.34、`NEEDED` 与在役 T98 件**逐行相同**。

## 1. 改动清单（三处，一个语义）

```console
$ git apply --stat patches-userland/stevia-t55-20261203/0001-editing-keys-keep-evdev-codes.patch
 src/pos-vk-driver.c |   36 ++++++++++++++++++++++++------------
 1 file changed, 24 insertions(+), 12 deletions(-)
```

| # | 位置 | 改动 | 为什么必须 |
|---|---|---|---|
| 1 | `is_valid_for_electron_apps()`（`src/pos-vk-driver.c:253` 保留表） | 加 `case KEY_ESC` / `KEY_TAB` / `KEY_ENTER`（`KEY_BACKSPACE`、`KEY_LEFT/RIGHT/UP/DOWN` 本来就在表里） | 这张表就是"顺序分配不许碰的码"清单；编辑键要拿到固定码，就必须让符号段**永远轮不到**这些码，否则一个符号会被分到 28/14，按键图按下 `a` 会变成 Return |
| 2 | `typedef struct _PosKeysym`（`:346`） | 加 `guint keycode`（"这个键以哪个码发出，键图里也用哪个码命名"） | `extra_keysyms[]` 是这张表的唯一数据源，码必须跟着键走 |
| 3 | `pos_vk_driver_set_keymap_symbols()` 的 `extra_keysyms[]`（`:692`）与其分配循环（`:735`） | 6 项各带自己的 evdev 码；循环 `pos_keycode->keycode = extra_keysyms[n].keycode;`，删掉 `get_next_valid_keycode()` 与 `keycode++` | 就是根因所在：原来这 6 个键排在符号段后面**接续分配**，us 布局 ⇒ 171/174/179/180/182/183 |

**没改的（有意的）**：`pos_vk_driver_build_keymap()` 一行未动 —— `<I%.3d> = 码+8;`、`key <I%.3d> { [ Uxxxx ] }`、
`key <I%.3d> { [ Return ] }` 的生成规则照旧（GTK/Electron 侧语义不变）；`pos_vk_driver_set_overlay_keymap()`
（长按重音浮层）本就不加 extra 键，只随保留表平移，未改；`keycodes_common`/`keycodes_terminal`（终端布局）未改。

## 2. 为什么对 GTK 与 raw-code 客户端**同时**正确

两条读者读的是**同一份键图里的不同字段**，本补丁只动了一个字段：

| 客户端类型 | 它读什么 | 补丁前（us） | 补丁后（us） |
|---|---|---|---|
| 吃键图的（GTK/Electron/Pango 系） | 合成器下发的 xkb keymap：`key <Ixxx> { [ BackSpace ] }`，把 **raw 码+8** 当 keycode 查表 | raw 174 → `<I182>` → `BackSpace` ✅ | raw 14 → `<I022>` → `BackSpace` ✅ |
| 吃 raw 码的（droidloom→Android inputflinger） | 只把 **raw 码**原样塞进 `android_keycode()`（Linux input code 表） | 174 无表项 ⇒ 整条 sample 被拒 + `state.reset()` ❌ | 14 = `KEY_BACKSPACE` → `AKEYCODE_DEL` ✅ |

补丁后两条路**收敛到同一组数字**：14/28/103/105/106/108 正是标准 evdev 码，键图里 `<I022>/<I036>/<I111>/<I113>/<I114>/<I116>`
也正是 `include "pc+us"` 本来给 BackSpace/Return/Up/Left/Right/Down 用的号（宿主侧 xkbcommon 实测，§3 第 5 节）——
所以这不是"给某个客户端打特例补丁"，而是**把键的码改回它本来的值**。
（`is_valid_for_electron_apps()` 的既有注释意图 = "Electron 会直接拿 raw 码，别把键图符号放这些码上"，
本补丁只是把这条意图补齐到编辑键上。）

Android 侧对应关系（`libinputflinger` 的 `android_keycode()` 表）：`14→AKEYCODE_DEL(67)`、`28→AKEYCODE_ENTER(66)`、
`15→AKEYCODE_TAB(61)`、`1→AKEYCODE_ESCAPE(111)`、方向键 103/105/106/108 → DPAD_UP/LEFT/RIGHT/DOWN。全在表内。

## 3. 静态自检（`verify.sh`，rc=0）

```console
$ sh patches-userland/stevia-t55-20261203/verify.sh
== 1. 在 v0.59.0(810aba7) + 01..13 的树上 apply --check
OK   基树 = 810aba7 + 01..13（13 件）
OK   T55 补丁 git apply --check 干净
OK   T55 补丁落上（post 树）
== 2. 编辑键不再走 get_next_valid_keycode（固定 evdev 码 + 保留表无碰撞）
OK   extra_keysyms 段用 extra_keysyms[n].keycode（不再顺序分配）
OK   6 个编辑键都带固定 evdev 码：KEY_ENTER=28, KEY_BACKSPACE=14, KEY_LEFT=105, KEY_RIGHT=106, KEY_UP=103, KEY_DOWN=108
OK   每个编辑键的码 == 自己的 evdev 码
OK   编辑键的码全部在 is_valid_for_electron_apps() 保留表里（顺序分配不会撞）
OK   全部 60 个布局：编辑键码与任何符号码都不冲突
OK   全部布局最大码 < 256（在 keymap maximum 内）
== 3. keymap 的 keysym 段逐字未变（pre 参考树 vs post 树，全布局）
OK   全部 60 个布局：每个键的 keysym 文本逐字未变（U%04X / Return / BackSpace / Left…）
OK   us 布局编辑键码变化：KEY_ENTER 171→28, KEY_BACKSPACE 174→14, KEY_LEFT 179→105, KEY_RIGHT 180→106, KEY_UP 182→103, KEY_DOWN 183→108
== 4. 变异测试（把行为改回旧样子 ⇒ 上面必须有 FAIL）
OK   变异 M1（改回 get_next_valid_keycode 顺序分配）⇒ FAIL extra_keysyms 段仍用 get_next_valid_keycode() 顺序分配
OK   变异 M2（KEY_ENTER 移出保留表）⇒ FAIL 这些码没被 is_valid_for_electron_apps() 保留，符号段可能占用：KEY_ENTER
OK   变异 M3（BackSpace 改名）⇒ FAIL keysym 段有变化
== 5. keymap 文本能被 libxkbcommon 解析，且编辑键落在标准 evdev 码上（宿主侧）
OK   pre keymap（us 布局）xkbcommon 解析通过（156 个键有 keysym）
OK   post keymap（us 布局）xkbcommon 解析通过（152 个键有 keysym）
OK   post：keycode 22=BackSpace、36=Return（= 标准 evdev 号 +8，GTK 侧按老样子读键图）
OK   post：方向键 111/113/114/116 = Up/Left/Right/Down
OK   pre：BackSpace 还在 182（= 顺序码 174 +8，就是在役件的坏行为）
```

判法（不是"读一遍代码"）：现场 `git archive 810aba7` → 落 01..13 → 存 **pre 参考树** → 落本补丁 → **post 树**，
再用把 `get_next_valid_keycode()` 分配算法与 `build_keymap()` 复刻一遍的脚本对 60 个布局逐个复算、逐键对拍。
第 5 节的可选件用宿主 `libxkbcommon` 编译复刻出的 keymap 文本，`xkb_state_key_get_one_sym()` 取键值 ⇒ 证明"改完的号不会让键图编译失败"。

**诚实边界**：复刻器不是真跑 stevia（真跑要 Wayland + 虚拟键盘对象）。它与 C 的等价性靠三点兜住：
① 逐行照抄 `build_keymap()` 的三段格式；② 保留表与 extra 表都是**从源码解析**出来的（含 `case 84 /* unused */:` 这种带注释项——
漏它是本节第一版的 bug，会把 174 算成 171，现已修正并与报告 §7 手算对齐）；③ pre 树复算出的 174/171 与设备实测口径一致。
真正的行为判据仍然是上机（§5）。

## 4. 构建读数

```console
$ cd ~/elden-cache/wt/stevia-rebase-20261202
$ build-slot take y700-elden:t55-stevia --jobs 8     # 100113-3402341-y700-elden_t55-stevia
$ export ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64   # 必须导出
$ ninja -C _b-059-rebase -j8
[1/4] Compiling C object src/libpos.a.p/pos-vk-driver.c.o
[2/4] Linking static target src/libpos.a
[3/4] Linking target tools/pos-speech-test
[4/4] Linking target src/phosh-osk-stevia
$ build-slot drop …
```

| 读数 | 值 |
|---|---|
| 产物 | `out/stevia-t55-20261203/phosh-osk-stevia` 2 276 728 B（not stripped，带 debug_info） |
| sha256 | **`bc9f7ed0844f9d30dedace27545432152e684a4a05c9b200a7a0ea440f3139e8`** |
| max GLIBC | **2.34**（设备 2.43） |
| `NEEDED` | 22 行，与在役件 `out/stevia-t98-20261203/…`（`1cff4249…`）**逐行相同**（`diff` 为空） |
| `scripts/preinstall-soname-check.sh` | `NEEDED 21 项全部可在设备解析` ⇒ 全部可上机 |
| 编环境 | 未用 `-Wl,--allow-shlib-undefined`；cross file 未改 |

**复现性（本轮两次独立读数，用来证明"差异只来自本补丁"）**

| 动作 | 得到的 sha |
|---|---|
| 撤掉补丁 + `ninja` | `1cff4249…` = **与在役 T98 件逐字节相同** |
| 再 `git apply` 补丁 + `ninja` | `bc9f7ed0…` = 本件 |

**代码级取证**（交叉编出的 `pos-vk-driver.c.o`，`<pos_vk_driver_set_keymap_symbols>` 里直接看到了固定码）：

```
fd8:  mov w0, #0x1c   // 28   (KEY_ENTER)
ffc:  mov w0, #0xe    // 14   (KEY_BACKSPACE)
101c: mov w0, #0x69   // 105  (KEY_LEFT)
1040: mov w0, #0x6a   // 106  (KEY_RIGHT)
1060: mov w0, #0x67   // 103  (KEY_UP)
1084: mov w0, #0x6c   // 108  (KEY_DOWN)
```

> 工作树清理：编译用的 `src/pos-vk-driver.c` 已 `git checkout --` 还原，worktree 的 `git status --porcelain`
> 与开工时**逐行相同**（`pos-vk-driver.c` 回到 `M ` 的 01..13 状态）；`_b-059-rebase` 也重编回 `1cff4249…`，
> 源码树与增量构建目录保持自洽。补丁的唯一副本 = `patches-userland/stevia-t55-20261203/`。

## 5. 上机验收序列（**父代理执行**；本轮未写设备）

判据要**逐条**看，别把"忘了换会话"当成补丁无效（`PITFALLS #756`：换件必须换会话，别 pkill OSK）。

```console
# 0) 记现态 + 备份
$ ssh root@192.168.7.1 'sha256sum /usr/bin/phosh-osk-stevia'        # 期望 1cff4249…（T98）
$ scp out/stevia-t55-20261203/phosh-osk-stevia root@192.168.7.1:/tmp/
$ ssh root@192.168.7.1 'sha256sum /tmp/phosh-osk-stevia'            # 期望 bc9f7ed0…

# 1) 装（divert + apt-mark hold 面：scripts/phoc-install.sh，见 PITFALLS #654；只换 stevia 一个件）
$ sh scripts/phoc-install.sh --install …/phosh-osk-stevia           # 按脚本实际参数用法
$ ssh root@192.168.7.1 'sha256sum /usr/bin/phosh-osk-stevia'        # 期望 bc9f7ed0…

# 2) 换会话（必须；否则跑的还是在役件）
$ ssh root@192.168.7.1 'sudo systemctl restart greetd'
$ ssh root@192.168.7.1 'systemctl --user start droidloom.service'   # 需要的面照旧
```

逐条判据（顺序固定，一条不删）：

| # | 动作 | 期望 | 失败说明什么 |
|---|---|---|---|
| **P1** 主机侧对照 | `ydotool key 14:1 14:0` 与 `ydotool key 174:1 174:0` 各打一次 | 14 **删**、174 **不删**（与 12-03 的父代理机判一致；**补丁不改变这条**，它证明的是 Android 表只认 14） | 若 14 也不删 ⇒ 链路在 droidloom/Android 更下游，方案 B 不是全部 |
| **P2** Android OSK ⌫（核心） | Settings 搜索框里先输入 `hello`，再用**手指**按 OSK ⌫ | 每按一次删一个字符 | 不删 ⇒ 看 §7 的"要看什么" |
| **P3** 桌面 GTK 回归（核心） | gedit / foot / 任意 GTK 客户端输入文字后按 OSK ⌫ | 仍然逐字删（= 12-02 修好的行为不许退回） | 退不回 ⇒ keysym 段被破坏（`verify.sh` 第 3 节本该拦住，如实报回来） |
| **P4** Android Enter | Android 搜索框里按 OSK Enter | **生效**（搜索/提交/换行，取决于应用；不再是"没反应"） | 与 P2 同因（28 出表 ⇒ 6 原来一起被拒） |
| **P5** 桌面方向键 | 原生客户端（foot/gtk 文本区）用 OSK 方向键 | 光标仍需正确移动（键图侧不变） | 说明 xkb 别名冲突（§3 第 5 节已预演，理论上不会） |
| **P6** 长按重音浮层 | us 布局长按 `e` 选 `è` | 仍插入 `è`（overlay keymap 随保留表平移） | 只在符号码平移相关时才会坏，理论上不受影响 |
| **P7** 终端布局 | 切到 terminal 布局打 `ls -l`、方向键、Ctrl-C | 与现状相同（`keycodes_common` 路径未改） | 说明 `is_valid_for_electron_apps()` 的扩表误伤终端（不该发生：终端不走顺序分配） |

> 提醒：P1 与 P2 的关系要按"补丁前/后"讲 —— **补丁前** OSK ⌫ 发的就是 174（所以 P1 里 174 不删正好复现故障）；
> **补丁后** OSK ⌫ 发的是 14（所以 P2 能删）。不要拿"174 仍不删"当成补丁失败。

## 6. 回滚

| 面 | 件 | sha |
|---|---|---|
| 回滚到在役（第一选择） | `out/stevia-t98-20261203/phosh-osk-stevia` | `1cff4249…`（13 枚补丁，含 08） |
| 回滚到发行版原件 | 设备 `/usr/bin/phosh-osk-stevia.dpkg-dist` | Debian forky `0.59.0-1` |
| 配套 | `out/phoc-t98-20261203/phoc`（T98 那半，本补丁**不动**） | 已在役 |

回滚后**必须再换会话**（`systemctl restart greetd`）。另外：`systemctl --user unset-environment POS_BACKSPACE_VIA_IM`
只在用过方案 A 时才有意义；本补丁与 `POS_BACKSPACE_VIA_IM` 无交互（未设时走真键事件 = 本补丁修好的那条路）。

## 7. 风险、遗留与"下一步"

**风险（按要看到的症状写，便于上机判）**

1. **符号码平移**：把 ESC(1)/TAB(15)/ENTER(28) 加进保留表后，符号段的码向上最多平移 2（us 布局 111 个不同符号里 99 个的码变了，
   全部是 +1/+2 平移；60 个布局合计 3467 个"布局×键"受影响）。码本来就是任意的、键图与码**同轮重建**，功能无关；
   唯一理论风险是"码 ≥ 256 越界"——已验证最大 218（th 布局）。P2/P3 若出现"打字串位"才是这个。
2. **`<I022>`/`<I036>` 与 `include "pc+us"` 的别名共存**：键图里同一 keycode 有多个名字（旧行为对所有符号键已经如此），
   xkbcommon 实测能编译且取到正确 keysym；P3/P5 是它的行为判据。
3. **键图缓存**：换会话后 phoc 会重新收 keymap；不换会话时**新旧件混跑**会看着像"补丁无效"。
4. **只修了 stevia 这一侧**：其它把私有码当 raw 码转发的客户端同样受益（这是方案 B 相对方案 C 的好处），
   但 droidloom 上游 issue #75 的真修（按 keysym 翻译）仍应做——别家 vk 客户端同样会发私有码。

**遗留（本轮不动，留给父代理裁决）**

- `src/pos-input-surface.c:354-356`（补丁 08 引入的注释）现在半过时：它说"只有转发 raw 码的客户端才需要 IM 侧删除"。
  本补丁之后这句话对 **BackSpace** 不再成立（raw 码也能通了）。改它要动 `pos-input-surface.c`（= 01..13 的地盘），
  超出本轮"只落一枚 `pos-vk-driver.c` 补丁"的范围，故**故意未改**。要改建议单独一枚 `0002` 并在同一轮重编。
- 上游素材：本补丁形状干净（一处语义、通用代码、无平台特例），可作为 stevia MR 的候选；与已开的 !344 不冲突。
  按 `AGENTS.md` 外发策略，投递前必须 `scripts/send-approval.sh --request` 给用户二次核对。
- `TASKS/` / `INDEX.md` / `PITFALLS` 的同步**本轮未做**（父代理收尾时按需登记：这枚补丁推翻 `PITFALLS #774`
  对"raw 码只能靠 IM 删除绕"的结论，值得一条新条目）。

## 8. 复跑命令

```console
$ sh patches-userland/stevia-t55-20261203/verify.sh                       # 静态自检 + 3 条变异 + xkbcommon，rc=0
$ cd ~/elden-cache/wt/stevia-rebase-20261202 && \
  git apply --check /home/xuqianhui/y700-elden/patches-userland/stevia-t55-20261203/0001-editing-keys-keep-evdev-codes.patch
$ export ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64 && ninja -C _b-059-rebase -j8
$ sha256sum _b-059-rebase/src/phosh-osk-stevia                            # 落补丁后期望 bc9f7ed0…
$ scripts/preinstall-soname-check.sh out/stevia-t55-20261203/phosh-osk-stevia
```
