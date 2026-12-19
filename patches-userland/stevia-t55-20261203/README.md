# stevia T55 修复（方案 B）：编辑键保留自身 evdev 码

补丁目录 = `patches-userland/stevia-t55-20261203/`（**独立目录**，未动 `stevia-059-rebase-20261202/` 的 01..13）。
根因与方案 B 草案 = `archive/20261219-reports-old/t55-backspace-regression-20261203.md` §0/§2/§6；
落地报告（构建读数 / 上机验收 / 回滚）= `archive/20261219-reports-old/t55-fix-b-stevia-evdev-20261203.md`。

## 0. 三行结论

- **1 枚补丁**：`0001-editing-keys-keep-evdev-codes.patch`（只改 `src/pos-vk-driver.c`，+24/−12 行）。
- **对 810aba7 + 01..13 的树 `git apply --check` 干净**；落上后的树与 worktree 逐字节一致（round-trip）。
- **交叉编件** `out/stevia-t55-20261203/phosh-osk-stevia`，sha256 `bc9f7ed0…`；`preinstall-soname-check.sh` = NEEDED 全部可在设备解析。

## 1. 补丁内容（三处，一个语义）

| 位置 | 改动 |
|---|---|
| `is_valid_for_electron_apps()`（保留表） | 新增 `case KEY_ESC` / `KEY_TAB` / `KEY_ENTER`（`KEY_BACKSPACE` 与四个方向键本来就在表里）⇒ 顺序分配永远不会把这些码发给符号键 |
| `PosKeysym` | 新增 `guint keycode` 字段 |
| `extra_keysyms[]` + 其分配循环 | 6 个编辑键各带自己的 evdev 码（`KEY_ENTER=28`、`KEY_BACKSPACE=14`、`KEY_LEFT=105`、`KEY_RIGHT=106`、`KEY_UP=103`、`KEY_DOWN=108`）；循环用 `extra_keysyms[n].keycode`，不再 `get_next_valid_keycode()` |

`pos_vk_driver_build_keymap()` **一行未改**：`<I%.3d> = 码+8` 与 `key <I%.3d> { [ <keysym> ] }` 照旧，
所以吃键图的客户端（GTK/Electron）拿到的还是同一批 keysym，只是编辑键的序号换成了标准 evdev 号 +8。

## 2. 判据（`verify.sh`）

```console
$ sh patches-userland/stevia-t55-20261203/verify.sh     # rc=0
```

建基树 = `git archive 810aba7` → 落 01..13 → 存 pre 参考树 → 落本补丁 → post 树，然后：

1. **编辑键不再走 `get_next_valid_keycode()`**：结构上（循环体无该调用、6 项都带固定码、码 == 自身 evdev 码、全部在保留表里）
   + 数值上（60 个布局逐个复算：编辑键码与任何符号码都不冲突、最大码 < 256）。
2. **keymap 的 keysym 段逐字未变**：pre vs post 对每个布局逐键对拍 `Uxxxx` / `Return` / `BackSpace` / `Left`…
   60 个布局全等；只有编辑键的码变化（us 布局 `KEY_ENTER 171→28`、`KEY_BACKSPACE 174→14`、方向键 179/180/182/183→105/106/103/108）。
3. **变异测试**（都必须被抓到）：
   - M1 把编辑键改回 `get_next_valid_keycode()` 顺序分配 ⇒ `FAIL extra_keysyms 段仍用 … 顺序分配`；
   - M2 把 `KEY_ENTER` 移出保留表 ⇒ `FAIL 这些码没被 … 保留，符号段可能占用：KEY_ENTER`；
   - M3 把 `BackSpace` 改名 ⇒ `FAIL keysym 段有变化`。
4. **宿主侧 xkbcommon 实测（可选节）**：把复刻出的 keymap 文本交给 `libxkbcommon` 编译 → pre/post 都能解析；
   post 下 `keycode 22 = BackSpace`、`36 = Return`、`111/113/114/116 = Up/Left/Right/Down`（正是标准 evdev 号 +8），
   pre 下 `182 = BackSpace`（= 顺序码 174 +8，就是在役件的坏行为）。

## 3. 落法与编译

```sh
cd ~/elden-cache/wt/stevia-rebase-20261202
git apply --check /home/xuqianhui/y700-elden/patches-userland/stevia-t55-20261203/0001-editing-keys-keep-evdev-codes.patch
git apply        …同路径…
export ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64   # 必须导出
ninja -C _b-059-rebase -j8                                                     # 4/4
```

复现性（本轮实测）：撤掉补丁重编 ⇒ sha `1cff4249…`（= 在役 T98 件，逐字节相同）；
再落补丁重编 ⇒ sha `bc9f7ed0…`。⇒ 两件之间的差异**只**来自本补丁。

## 4. 部署 / 回滚

- 装：`out/stevia-t55-20261203/phosh-osk-stevia` → 设备 `/usr/bin/phosh-osk-stevia`（`scripts/phoc-install.sh` 同面：divert + `apt-mark hold`），**必须换会话**（`PITFALLS #756`：别 pkill OSK）。
- 回滚：`out/stevia-t98-20261203/phosh-osk-stevia`（`1cff4249…`，现役件）或 `/usr/bin/phosh-osk-stevia.dpkg-dist`。
- 陪伴件：`out/phoc-t98-20261203/phoc`（T98 那半，本补丁不动它；其它在役件不变）。
