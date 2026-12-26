# osk-stub 重编配方（**必须全部打上**，漏一枚会静默丢功能）

> 2026-11-24 实测事故：做「RIME 候选条常显」时只乘了 `rime/0003`、`0004`、`0005`，
> **漏了 `haptic/0001` 与 `layout/0002`** ⇒ 装上去的件里 `strings … | grep -c ELDEN_OSK_HAPTIC` = 0、
> 每键震动**悄无声息地没了**（用户先发现「震动之前已经做了」）。这正是 `scripts/ime-single-stack.sh`
> C8 这条判据的由来：**装机件里必须能 grep 到钩子字符串**，只看"进程在跑/键盘能弹"是查不出来的。

## 补丁清单（顺序固定，后面叠前面）

| # | 文件 | 作用 |
|---|---|---|
| 1 | `rime/0003-osk-stub-rime-completer-wiring.patch` | B 案 RIME completer 接线（manager/meson/gschema/gresource + completer 本体） |
| 2 | `rime/0004-osk-stub-rime-userdir-fallback.patch` | 空 `Completers.Rime user-data` ⇒ 退化到 `$XDG_DATA_HOME/rime` 并自建（PITFALLS #713） |
| 3 | `rime/0005-osk-stub-rime-completer-always-active.patch` | 自组词 completer（name=`rime`）恒活跃 ⇒ 候选条常显（`PITFALLS #709` 的 11-24 更新） |
| 4 | `haptic/0001-osk-stub-keypress-haptic-hook.patch` | 每键 `ffrumble`（`ELDEN_OSK_HAPTIC_DEV` 未设 = 上游行为） |
| 5 | `layout/0002-osk-stub-terminal-arrows.patch` | terminal 布局方向键 + Home/End |
| 6 | `layout/0003-osk-stub-keypad-menu-return.patch` | 数字键盘「ABC」切到字母后**回不到数字面板**（T49）：布局菜单在数字用途下多一项 **Keypad**，`select-layout "keypad"` 把 deck 切回 `self->keypad`；顺带修 `menu_activated` 在可见 child 不是 `PosOskWidget` 时的类型误用。见 `archive/20261219-reports-old/osk-stub-keypad-return-20261128.md` |
| 7 | `layout/0004-osk-stub-keypad-menu-key.patch` | 数字键盘**自带布局菜单键**（T49 余项 ③）：`keypad.ui` 多一行图标键（`layout-menu-symbolic`，跨 4 列），`PosKeypad::layout-menu-requested` → `PosInputSurface` 在 keypad 坐标 `(w/2, h-1)` 激活 `win.menu`；不改动任何既有键的 `attach` 与 `pos-keypad.c` 按键映射。见 `archive/20261219-reports-old/osk-t49-keypad-menu-20261129.md` |
| 8 | `po/0005-osk-stub-zh-CN-translation.patch` | 新增 `po/zh_CN.po`（11 条全译，`Keypad`→**小键盘**、`Keyboard Layout`→**键盘布局**）+ `po/LINGUAS` 加 `zh_CN` + `po/POTFILES.in` 补 `src/ui/keypad.ui`（否则 tooltip 不抽取）。**与其它补丁无先后依赖**，可单独丢弃 |
| 9 | `layout/0006-osk-stub-backspace-via-input-method.patch` | **退格改走输入法**（`PITFALLS #774`）：IM 活跃时 `KEY_BACKSPACE` 不再走虚拟键盘/字符串，而是 `pos_input_method_delete_surrounding_text(1, 0, TRUE)`；keypad（`on_keypad_symbol_pressed`，原本把 `KEY_BACKSPACE` 当**字符串**提交）与主布局（`on_osk_key_symbol`）两条路径都改，其它 `KEY_*` 仍走 vk。长度单位=字节 ⇒ 只可靠删单字节字符。见 `archive/20261219-reports-old/droidloom-osk-backspace-20261129.md` |
`0004`/`0003` 都能 `git apply`/`patch -p1`；`haptic`/`layout` 若报
`Reversed (or previously applied)` = 树里已有，**不是失败**（用 `--dry-run` 先看）。

## 构建（宿主 aarch64 交叉；本机 sysroot 现成）

```sh
P=/home/xuqianhui/y700-elden/patches-userland/zh-ime-rime-20261123
SRC=/tmp/osks/phosh-osk-stub-0.46.0           # 上游 0.46.0 原树
W=/tmp/osk-src; B=/tmp/osk-build
rm -rf "$W" "$B"; cp -a "$SRC" "$W"; cd "$W"
for p in $P/rime/0003-*.patch $P/rime/0004-*.patch $P/rime/0005-*.patch \
         $P/haptic/0001-*.patch $P/layout/0002-*.patch $P/layout/0003-*.patch \
         $P/layout/0004-*.patch $P/po/0005-*.patch $P/layout/0006-*.patch; do
  patch -p1 -N < "$p" || echo "!! 检查 $p（Reversed = 已打过）"
done
export PKG_CONFIG_LIBDIR=~/elden-cache/sysroot/trixie/root/usr/lib/aarch64-linux-gnu/pkgconfig:~/elden-cache/sysroot/trixie/root/usr/share/pkgconfig
export PKG_CONFIG_SYSROOT_DIR=~/elden-cache/sysroot/trixie/root
build-slot take y700-elden:osk --jobs 8
meson setup "$B" --cross-file ~/elden-cache/sysroot/trixie/cross.txt -Drime=true -Dman=false -Dgtk_doc=false -Dtests=false
ninja -C "$B"
build-slot drop <id>
```

## 出厂自检（**装之前**跑，别等用户发现）

```sh
strings "$B/src/phosh-osk-stub" | grep -c ELDEN_OSK_HAPTIC        # 必须 = 3
strings "$B/src/phosh-osk-stub" | grep -c -E 'Rime|librime'       # >0
ldd "$B/src/phosh-osk-stub" | grep -c librime                     # >=1
```

## 部署（divert 已在位；PITFALLS #654）

```sh
scp "$B/src/phosh-osk-stub" root@192.168.7.1:/tmp/osk-new
ssh root@192.168.7.1 'install -m755 /tmp/osk-new /usr/bin/phosh-osk-stub && pkill -x phosh-osk-stub'
# phosh 会按需重拉；或手动 su -l xuqianhui1001 -c '… /usr/bin/phosh-osk-stub &'
scripts/ime-single-stack.sh        # C1–C8 全绿；C8 = 震动在位
```

回退件：`/root/osk-stub-backup-20261124`（sha256 `cde21b9c…`，2026-11-24 之前的在机件）。

## 2026-11-28 追加：`0003`（数字键盘回不去）—— 重编与验证

```sh
# 顺序同 §1，末尾多一枚 0003；0003 是对「已打前 5 枚」的树出的，直接套 pristine 会 offset -14（内容一致）
cd /tmp/osk-src && patch -p1 -N < $P/layout/0003-osk-stub-keypad-menu-return.patch
export PKG_CONFIG_LIBDIR=~/elden-cache/sysroot/trixie/root/usr/lib/aarch64-linux-gnu/pkgconfig:~/elden-cache/sysroot/trixie/root/usr/share/pkgconfig
export PKG_CONFIG_SYSROOT_DIR=~/elden-cache/sysroot/trixie/root
ninja -C /tmp/osk-build          # 增量 15 步
```

出厂自检（实测）：

| 判据 | 值 |
|---|---|
| `sha256sum /tmp/osk-build/src/phosh-osk-stub` | `361e393b8f4c649a37be81a6e083dfd3bd7ab69568f8fcb11af226e10a4de71d`（设备现装件同 sha） |
| `strings … \| grep -c ELDEN_OSK_HAPTIC` | **3**（震动钩子没丢，`PITFALLS #654/#682` 的判据） |
| `strings … \| grep -c Rime` | 28（RIME completer 在） |
| `objdump -p \| grep NEEDED` | 含 `librime.so.1`（设备有该库） |
| max GLIBC | `GLIBC_2.34` ≤ 设备 2.41 |
| `scripts/ime-single-stack.sh` | **C1–C9 全 OK（FAIL=0）** |

部署/回滚：`sudo -n install -m755 … /usr/bin/phosh-osk-stub` + `sudo -n pkill -x phosh-osk-stub`（phosh 会按需重拉）；
回滚件 `/root/osk-stub-backup-20261128/phosh-osk-stub`（sha256 `b374154f…c509b4`，本枚之前那件）。
**注意**：`/usr/bin/phosh-osk-stub` 有 divert + `apt-mark hold`，但 `.dpkg-dist` 当前不在位（原件从未落回），
回滚若要走发行版件只能 `apt-get install --reinstall phosh-osk-stub`（`PITFALLS #654`）。
