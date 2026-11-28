# T49 余项收尾：数字键盘布局菜单键（0004）+ `Keypad` 中文标签（0005）

**日期**：2026-11-29 06:05–06:15 · **执行**：有界实现子代理（宿主侧交叉编，**未 ssh 设备**）
**写集**：`patches-userland/zh-ime-rime-20261123/{layout,po}/`（新增 2 枚补丁 + 1 个探针源码 + `BUILD.md` 清单）、本报告
**结论**：**PASS（宿主侧全部判据）**。两枚补丁都对得上干净源树、交叉编通过、产物 sha 已记录、max GLIBC 2.34 ≤ 2.41；
**设备侧动作（装机、本地化生效、手指验证）不在本轮，见 §6**。

## 1. 交付物

| 文件 | 内容 | sha256 |
|---|---|---|
| `patches-userland/zh-ime-rime-20261123/layout/0004-osk-stub-keypad-menu-key.patch` | 数字键盘**自带布局菜单键**（4 文件 / +63 −0） | `168db84f…530604` |
| `patches-userland/zh-ime-rime-20261123/po/0005-osk-stub-zh-CN-translation.patch` | 新增 `po/zh_CN.po` + `LINGUAS` + `POTFILES.in`（3 文件 / 全新增+2 行） | `d754a9ab…11eb81` |
| `patches-userland/zh-ime-rime-20261123/layout/0004-probe-rows.c` | 布局探测程序（§4 的数字出自它，可复跑） | `80afff81…a5a187` |
| `patches-userland/zh-ime-rime-20261123/BUILD.md` | 补丁清单加第 7/8 行、重建循环加两枚（防「漏一枚静默丢功能」重演） | — |

### 0004 做了什么（只加、不改）

| 文件 | 变更 |
|---|---|
| `src/ui/keypad.ui` | grid 末尾加**第 5 行**：`GtkButton#btn_layout_menu`（`relief=none`、`style=sys`、`tooltip-text` 可译 "Keyboard Layout"、图标 `layout-menu-symbolic` 16px），`left-attach 0 / top-attach 4 / width 4`。**既有 16 个键的 attach、属性、信号一个字节没动** |
| `src/pos-keypad.c` | 新信号 `PosKeypad::layout-menu-requested`（无参）+ `on_layout_menu_clicked()` 发射它 + `bind_template_callback`。**按键映射函数（`on_button_clicked`/`on_asterisk_clicked`/`on_hash_clicked`/`on_enter_clicked`/`on_backspace_clicked`/`on_zero_long_pressed`）零改动** |
| `src/ui/input-surface.ui` | `PosKeypad` 元素加一条 `<signal name="layout-menu-requested" handler="on_keypad_layout_menu_requested" …/>` |
| `src/pos-input-surface.c` | 新 `on_keypad_layout_menu_requested()`：在 keypad 自身坐标 `(w/2, h-1)` 激活既有 `win.menu`（`(ii)` 参数，与字母布局的菜单键同一条通路）⇒ 弹的是**同一个**布局菜单，里面含 0003 的 **Keypad** 项 |

即：数字面板 → 底部菜单键 → 选布局（含 `Keypad` 回到数字面板）⇒ 数字/字母**双向往返**；`ABC` 键语义不变。
菜单键对所有 keypad 用途可见（NUMBER/DIGITS/PIN/PHONE），字母布局不受影响。

### 0005 做了什么

`po/zh_CN.po`（11 条**全译**，无空 `msgstr`）：`Keypad`→**小键盘**、`Keyboard Layout`→**键盘布局**、
`Terminal`→终端、`Emoji`→表情符号、`Word completion`→词语补全、`Keyboard Settings`→键盘设置、
`On-screen keyboard`→屏幕键盘、`Hunspell`/`Presage`→保持原名、两条 completer 说明译出。
`po/LINGUAS` +`zh_CN`；`po/POTFILES.in` **补 `src/ui/keypad.ui`**（上游漏列，不补则 tooltip 抽不出 pot）。

## 2. 验收（命令 + 原始输出）

树：`/tmp/osk-t49/base` = 上游 `phosh-osk-stub-0.46.0`（`/tmp/osks/`）**依次打 0001–0003（6 枚）后的干净态**；
`/tmp/osk-t49/src` = 再打 0004/0005。补丁即从这两棵树的差异导出。

```
$ cd /tmp/osk-t49/verify   # 从 base 复制的干净树
$ patch -p1 --fuzz=0 --dry-run < ../0004.diff
checking file src/ui/keypad.ui
checking file src/ui/input-surface.ui
checking file src/pos-keypad.c
checking file src/pos-input-surface.c
$ patch -p1 --fuzz=0 --dry-run < ../0005.diff
checking file po/LINGUAS
checking file po/POTFILES.in
checking file po/zh_CN.po
$ patch -p1 --fuzz=0 < ../0004.diff && patch -p1 --fuzz=0 < ../0005.diff
$ diff -qr . ../src        # 空 = 与实际编译树逐字节一致

$ cd /tmp/osk-t49/gitchk   # base 的 git 初始化副本
$ git apply --check --verbose ../0004.diff   # 正在检查补丁 src/ui/keypad.ui … 4 个文件，无报错
$ git apply --check --verbose ../0005.diff   # 正在检查补丁 po/LINGUAS / POTFILES.in / zh_CN.po，无报错
```

交叉编（`build-slot take y700-elden:osk-t49 --jobs 8` → **实给 -j4**，预算不足；结束已 `drop`）：

```
$ export PKG_CONFIG_LIBDIR=/tmp/trixie-sysroot/root/usr/lib/aarch64-linux-gnu/pkgconfig:/tmp/trixie-sysroot/root/usr/share/pkgconfig
$ export PKG_CONFIG_SYSROOT_DIR=/tmp/trixie-sysroot/root
$ meson setup /tmp/osk-t49/build --cross-file /tmp/trixie-sysroot/cross.txt \
    --cross-file /tmp/cross-hosttools.ini -Drime=true -Dman=false -Dgtk_doc=false -Dtests=false
    Completers / Default : rime        (rime 1.13.1 命中)
$ ninja -j4
[76/81] Building translation po/zh_CN/LC_MESSAGES/phosh-osk-stub-zh_CN.mo
[81/81] Linking target src/phosh-osk-stub
```

| 判据 | 命令 | 值 |
|---|---|---|
| 产物存在 | `ls -la /tmp/osk-t49/build/src/phosh-osk-stub` | 2061720 B, `ELF 64-bit LSB pie … ARM aarch64` |
| 产物 sha256 | `sha256sum …/src/phosh-osk-stub` | **`75e2a1998e6f8174e8c3321cacc60bb91b53225fb5558422dace01a5603b92eb`** |
| 震动钩子没丢 | `strings … \| grep -c ELDEN_OSK_HAPTIC` | **3** |
| RIME 没丢 | `strings … \| grep -c Rime` | **28** |
| 0003 的菜单项在 | `strings … \| grep -c '^Keypad$'` | **1** |
| 0004 的信号在 | `strings … \| grep -c layout-menu-requested` | **2** |
| 链接含 librime | `objdump -p … \| grep NEEDED` | 含 `librime.so.1` |
| **max GLIBC** | `objdump -T … \| grep -o 'GLIBC_[0-9.]*' \| sort -uV \| tail -1` | **`GLIBC_2.34`**（≤ 设备 2.41；无 `GLIBCXX_*`/`CXXABI_*`） |
| 编译告警 | `touch` 两文件后重编 | `pos-keypad.c` / `pos-input-surface.c` **0 warning 0 error** |
| 翻译产物 | `ls build/po/zh_CN/LC_MESSAGES/phosh-osk-stub.mo` | 1014 B, sha256 `bd05106c…f5c251`，`msgunfmt` 内 `msgid "Keypad" → "小键盘"` |
| 翻译语法 | `msgfmt --check --check-format -o /dev/null po/zh_CN.po` | **OK**；`msgfmt --statistics` = **11 条已翻译消息**（0 未译、0 模糊） |
| UI XML | `gtk-builder-tool validate src/ui/{keypad,input-surface}.ui`（xvfb） | 仅报「Invalid object type 'PosKeypadButton'」/「Failed to lookup template parent type PhoshLayerShell」，均为自定义类型不可见（exit 0）⇒ **无结构错误** |

## 3. 交叉编配置的一处偏差（如实记录）

派工单写 sysroot = `out/sysroot-trixie-arm64`，但那个 sysroot **没有 `rime.pc`/`librime`**
（`ls out/sysroot-trixie-arm64/usr/lib/aarch64-linux-gnu/pkgconfig/` 只有 gtk/glib 等），
用它会 `-Drime=true` **静默退化成无 RIME completer**（正是 BUILD.md 开头那类事故）。
故沿用 11-24 起的既有配方：`/tmp/trixie-sysroot/{cross.txt,cross-hosttools.ini}` + `PKG_CONFIG_*` 环境变量
（该 sysroot 同样是 trixie arm64，含 `rime.pc`/`librime.so.1`）。若要改成 repo 内 sysroot，
需先把 librime/rime.pc 补进 `out/sysroot-trixie-arm64`，再在 `rootfs/cross-aarch64-phoc.ini` 里加 `--sysroot`/链接参数。

## 4. 「不破坏既有键位布局」的量化证据

`keypad.ui` 的 grid 是 `row-homogeneous=1`，所以「新行 = 与数字行等高的一行」。为把这句话变成数字，
用 `layout/0004-probe-rows.c`（纯 GTK3、宿主原生编、xvfb 跑，镜像 grid 结构：4 行 vs 5 行）：

```
four rows (upstream): grid preferred height min=136 nat=136
  cell(0,0) pref 36x34      cell(3,3) pref 36x34
five rows (with layout menu key): grid preferred height min=170 nat=170
  cell(0,0) pref 36x34      cell(3,3) pref 36x34      cell(0,4) pref 36x34
```

⇒ **单行自然高 34px 不变（`36x34` 逐格一致）⇒ 既有 16 键尺寸/位置不变**；整块只**多出一行**：
136→170 px = **+25 %**（1× 逻辑像素；设备 `Scale=3.0` 下逻辑增量同为一行，物理约 +102 px）。
复跑：`cc -O0 patches-userland/zh-ime-rime-20261123/layout/0004-probe-rows.c -o /tmp/p $(pkg-config --cflags --libs gtk+-3.0) && xvfb-run -a /tmp/p`
（探针不打项目 CSS，绝对像素与真机不同，**比例与"既有行不变"是结构性的**。）

若要杀掉这 +25 %：把 `keypad.ui` 里新行的按钮改 `visible=0`，或把 grid 的 `row-homogeneous` 关掉后
给各数字行加 `height-request`（都会动到既有布局，故本轮**没做**）。

## 5. 复现（最小，从零）

```sh
P=/home/xuqianhui/y700-elden/patches-userland/zh-ime-rime-20261123
rm -rf /tmp/osk-t49 && mkdir -p /tmp/osk-t49 && cp -a /tmp/osks/phosh-osk-stub-0.46.0 /tmp/osk-t49/src
cd /tmp/osk-t49/src
for p in $P/rime/0003-*.patch $P/rime/0004-*.patch $P/rime/0005-*.patch $P/haptic/0001-*.patch \
         $P/layout/0002-*.patch $P/layout/0003-*.patch $P/layout/0004-*.patch $P/po/0005-*.patch; do
  patch -p1 --fuzz=0 -N < "$p"; done
export PKG_CONFIG_LIBDIR=/tmp/trixie-sysroot/root/usr/lib/aarch64-linux-gnu/pkgconfig:/tmp/trixie-sysroot/root/usr/share/pkgconfig
export PKG_CONFIG_SYSROOT_DIR=/tmp/trixie-sysroot/root
build-slot take y700-elden:osk-t49 --jobs 8
meson setup /tmp/osk-t49/build --cross-file /tmp/trixie-sysroot/cross.txt \
  --cross-file /tmp/cross-hosttools.ini -Drime=true -Dman=false -Dgtk_doc=false -Dtests=false
ninja -C /tmp/osk-t49/build -j4          # 产物 sha 见 §2
build-slot drop <id>
```
（`/tmp/osk-t49/{base,src,verify,gitchk}` 与 `build/` 本轮保留，未清理，便于父代理复核。）

## 6. 交给父代理 / 用户的（本轮**没做**，不伪造）

1. **装机**：件 `75e2a199…`；**另需装翻译** `po/zh_CN/LC_MESSAGES/phosh-osk-stub.mo`
   → `/usr/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stub.mo`（`install -m644`）。
   `.mo` 到位**仍未必显示中文**：GTK 只看进程 `LANG`/`LANGUAGE`，会话 locale 若不是 `zh_CN.UTF-8`
   则仍是英文 `Keypad` —— 装机后先 `ssh elden 'locale; ls -l /usr/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stub.mo'` 再判断。
2. **手指验证**（`PITFALLS #769`：触摸注入在 Scale=3.0 下对 ~70px 小键不可靠，不做盲打）：
   数字输入框 → 底部新菜单键 ⇒ 应弹出与字母布局相同的菜单；再按 `ABC` 去字母 → 菜单 → `Keypad` 回数字面板。
3. **`scripts/ime-single-stack.sh` C1–C9 回归**（本代理不 ssh，未跑）。
4. `TASKS/NEXT.md` T49 行的余项 ②③ 可由你改成「已出补丁待装」；`PITFALLS` 我未动（不在写集）——
   建议登记一条「**新增 po 语言需同时改 `po/LINGUAS`，且 `POTFILES.in` 上游漏列 `keypad.ui`**」。

## 7. 残差 / 风险

- **+1 行高度**（+25 %，见 §4）是有意取舍；若用户觉得占屏，需要再决策（回退方式已写）。
- 菜单键图标 `layout-menu-symbolic` 与上游字母布局的菜单键**同一个图标**（`src/pos-osk-widget.c:366`），无新依赖。
- 菜单键在 PIN 用途也可用 ⇒ 从 PIN 输入框可切到字母布局（本轮视为 desired，未被上游语义禁止）。
- `po/zh_CN.po` 的 `Content-Type`/头部为本地生成（`Last-Translator: Elden local`），非 GNOME 中文团队署名；
  若要上游提 MR，应改走 Damned Lies（上游当前只有 de/fa，没有 zh_CN）。
- 构建日志有一条**既有**告警 `msgfmt: ../src/data/completers/../po/LINGUAS 不存在`（`data/completers` 的 i18n 子域路径问题，
  与本轮改动无关，`rime.completer` 的桌面翻译未合并，功能无影响）。
