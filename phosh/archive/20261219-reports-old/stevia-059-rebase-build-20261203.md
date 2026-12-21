# stevia 0.59 + 10 枚 rebase 补丁 交叉编（T93「编译」半，2026-12-03）

> 性质：**只编译**。未 `dpkg`/`install` 到本机（宿主 x86），未 ssh 设备、未跑 adb，未改仓库源码，
> 未 `git commit`/`push`，未动 `out/sysroot-*`。补丁只在 worktree 里（index 态，无 commit）。
> 前置：`TASKS/next/T93.md`、`archive/20261219-reports-old/stevia-059-rebase-prep-20261202.md`、
> `patches-userland/stevia-059-rebase-20261202/README.md`。

## 0. 三行数字

- **编译 PASS**：`128/128` 步、`0 warning`、`ninja` rc=0（`-j16`，一次过，未启用 `--jobs 8` 退路）。
- **产物** `out/stevia-059-rebase-20261202/phosh-osk-stevia` = ELF 64-bit **ARM aarch64** pie、**not stripped + debug_info**、
  **max GLIBC_2.34 ≤ 设备 2.43**、NEEDED 22 项对 sysroot **缺失 0**、sha256 `0f310307784f674419a0a3f5bd042971a52a2f6fe35ad054e370a06e39c914f0`。
- **10/10 补丁标记命中**（9 枚 `strings`/符号面命中；`09` 无新增字面量，改用 `objdump -dS` 命中补丁后的源码行 —— 见 §4 逐件表）。

## 1. worktree 与树同一性

| 项 | 值 | 取法 |
|---|---|---|
| worktree | `/home/xuqianhui/elden-cache/wt/stevia-rebase-20261202` | 现成，未重建 |
| commit | `810aba74e86109f08f34af6d32632ac4d6eaaeda`（= tag `v0.59.0`，无本地 commit） | `git rev-parse HEAD` |
| index 树 | `489e990bf1c383407f6907f7ff8feb170df0dc56` | `git write-tree` |
| 工作树态 | 11 项（10 枚补丁落成 M/A，全 staged） | `git status --porcelain \| wc -l` |
| 树同一性 | `489e990b` = 11-29/12-02 已两次构建验证过的旧 lane 树（`533a9b3` 的树） | prep 报告 §0 |

⇒ 本轮编的就是 prep 报告判定「风险面收敛为打包/安装形态」的那棵树，补丁内容零不确定性。

## 2. build-slot 记录

```
$ ~/.local/bin/build-slot take y700-elden:cos-stevia --jobs 16
TAKE id=060417-26452-y700-elden_cos-stevia -j16 owner=y700-elden:cos-stevia（预算 26，剩余 10）
  结束务必：build-slot drop 060417-26452-y700-elden_cos-stevia
```

收工：`build-slot drop 060417-26452-y700-elden_cos-stevia`（见 §7 尾）。

## 3. 编译环境与命令

未新造轮子：cross 文件与 gcc 包装脚本都是 lane 内既有件（11-29 stevia 0.59 首次交叉编时立的），
项目里没有 `scripts/build-userland*.sh` 或 stevia 专用脚本，`scripts/build-phoc-cross.sh` 是 phoc 专用（embed-wlroots 开关不同），
故沿用 11-29 报告的同一套 meson cross + 环境变量（与 `archive/20261219-reports-old/stevia-059-build-20261129.md` 的 `_b-059` 同法）。

| 项 | 值 |
|---|---|
| host | Linux 7.0.0-44-generic x86_64，Ubuntu 26.04.1 LTS |
| 交叉 gcc | `aarch64-linux-gnu-gcc (Ubuntu 15.2.0-16ubuntu1) 15.2.0` |
| meson / ninja | 1.10.1 / 1.13.2 |
| sysroot | `out/sysroot-sid-arm64`（`libc.so.6` = `GNU C Library (Debian GLIBC 2.43-8) … 2.43`） |
| cross file | `build/sync-stevia-20261129/cross-aarch64-stevia.ini`（既有件，未改） |
| cc 包装 | `build/sync-stevia-20261129/cc-aarch64-elden.sh`（`--sysroot=$ELDEN_AARCH64_SYSROOT` + `-I/-L` 重写） |
| build dir | `~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase`（在 worktree 内、非仓库源码） |

```sh
export ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64
cd ~/elden-cache/wt/stevia-rebase-20261202
meson setup _b-059-rebase \
  --cross-file /home/xuqianhui/y700-elden/build/sync-stevia-20261129/cross-aarch64-stevia.ini \
  -Dprefix=/usr --buildtype=debugoptimized -Dtests=false -Dgtk_doc=false -Dman=false
ninja -C _b-059-rebase -j16
DESTDIR=$PWD/_b-059-rebase/_destdir ninja -C _b-059-rebase install
```

- `--buildtype=debugoptimized` / `-Dprefix=/usr`：buildtype 与 11-29 的 `_b-059` 一致（保留符号供判据取用）；
  prefix 按 prep 报告 §4.1 的口径取 `/usr`（设备侧 `dpkg-divert` 装 `/usr/bin/phosh-osk-stevia`）。
- configure 摘要：`phosh-osk-stevia 0.59.0`，Completers `Default: hunspell`、`Hunspell: YES`；libsoup 依赖通过（见 §4 第 10 条）。
- `ninja install` 输出 31 个文件到 `_destdir/usr/…`；末尾 `Skipping custom install script … glib-compile-schemas`（DESTDIR 下的正常跳过）。

### 编译日志（`/tmp/stevia-rebase-ninja.log`，133 行，尾部）

```
[121/128] Compiling C object src/phosh-osk-stevia.p/meson-generated_.._dbus_pos-osk0-dbus.c.o
[122/128] Compiling C object tools/pos-speech-test.p/meson-generated_.._.._src_dbus_pos-osk0-dbus.c.o
[123/128] Compiling C object src/libpos.a.p/contrib_util.c.o
[124/128] Compiling C object tools/pos-speech-test.p/pos-speech-test.c.o
[125/128] Compiling C object src/libpos.a.p/pos-input-surface.c.o
[126/128] Linking static target src/libpos.a
[127/128] Linking target tools/pos-speech-test
[128/128] Linking target src/phosh-osk-stevia
$ grep -ciE 'warning:' /tmp/stevia-rebase-ninja.log   →  0
```

## 4. 判据读数（命令 + 输出）

### 4.1 产品形态 / 版本依赖

```
$ file out/stevia-059-rebase-20261202/phosh-osk-stevia
ELF 64-bit LSB pie executable, ARM aarch64, version 1 (SYSV), dynamically linked,
interpreter /lib/ld-linux-aarch64.so.1, BuildID[sha1]=d2b696ca7f04b66f545d50e2e8e7ee1fddb75f6f,
for GNU/Linux 3.7.0, with debug_info, not stripped          ← 判据：ARM aarch64 ✓

$ readelf -V …/phosh-osk-stevia | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1
GLIBC_2.34                                                   ← 判据：≤ 2.43 ✓
$ objdump -T …/phosh-osk-stevia | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1
GLIBC_2.34                                                   （两法一致）

$ readelf -d …/phosh-osk-stevia | grep -c NEEDED
22
$ # 逐项对 out/sysroot-sid-arm64/{usr/lib,lib}/aarch64-linux-gnu 解析 → 无 MISSING 行（缺失 0）

$ sha256sum …/phosh-osk-stevia
0f310307784f674419a0a3f5bd042971a52a2f6fe35ad054e370a06e39c914f0
$ stat -c%s …                          → 2276032
```

### 4.2 10 枚补丁标记（逐件；标记取自补丁 diff 本体现算）

| # | 补丁 | 标记（diff 里现取） | 命中面 | 命令 | 读数 |
|---|---|---|---|---|---|
| 01 | 0002-terminal-arrows | `KEY_HOME` / `KEY_END`（terminal.json）、`⇱` label | 二进制（gresource 内嵌 terminal.json） | `strings bin \| grep -c KEY_HOME`；`strings -e S bin \| grep -cF '⇱'` | `3` / `2` |
| 02 | 0005-completer-always-active | 函数名 `completer_composes_by_itself` | 二进制（内联 + DWARF） | `strings bin \| grep -cx completer_composes_by_itself` | `1` |
| 03 | 0006-pipe-completes-by-itself.REWRITTEN | 补丁行 `g_strcmp0 (name, "pipe")` | 二进制（`is_completer_active` 的 `-dS` 源码行） | `aarch64-linux-gnu-objdump -dS --disassemble=pos_input_surface_is_completer_active bin \| grep -c 'g_strcmp0 (name, "pipe")'` | `3` |
| 04 | 0003-keypad-menu-return | 函数名 `pos_input_surface_purpose_wants_keypad` | 二进制（内联 + DWARF） | `strings bin \| grep -cx pos_input_surface_purpose_wants_keypad` | `1` |
| 05 | 0004-keypad-menu-key | 符号 `on_keypad_layout_menu_requested` + keypad.ui 的 `btn_layout_menu` | 二进制（符号表 + gresource） | `nm bin \| grep -c on_keypad_layout_menu_requested`；`strings bin \| grep -c btn_layout_menu` | `1` / `1` |
| 06 | 0006-backspace-via-input-method | keypad 退格改走共享提交路径 `pos_input_surface_submit_symbol`（+ `delete_surrounding_text`） | 二进制（`on_keypad_symbol_pressed` 的 `-dS`） | `objdump -dS --disassemble=on_keypad_symbol_pressed bin \| grep -c pos_input_surface_submit_symbol` | `2` |
| 07 | 0005-zh-CN-translation | `小键盘`（zh_CN.po msgstr）+ LINGUAS `zh_CN` | `_destdir/usr/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo` | `strings -e S <mo> \| grep -c '小键盘'`；`msgunfmt <mo> >/dev/null` rc=0 | `1` / rc 0 |
| 08 | 0007-backspace-via-real-key | 环境变量 `POS_BACKSPACE_VIA_IM` = `delete-surrounding`；`if (self->backspace_via_im)` 门 | 二进制（strings + `submit_symbol` 的 `-dS`） | `strings bin \| grep -cx POS_BACKSPACE_VIA_IM`；`… grep -c backspace_via_im` | `1` / `1` |
| 09 | 0007-pipe-empty-stdout | 补丁行 `if (stdout_buf == NULL \|\| *stdout_buf == '\0')`（本件**不新增任何字符串字面量**） | 二进制（`on_communicate_finish` 的 `-dS`） | `objdump -dS --disassemble=on_communicate_finish bin \| grep -c "stdout_buf == NULL \|\| \*stdout_buf =="` | `1` |
| 10 | 0000-build-env-libsoup-floor | `meson.build:133 libsoup_dep = dependency('libsoup-3.0', version: '>= 3.6.5')` | 源码 + configure | `grep -n 'libsoup-3.0' meson.build`；configure rc=0 | `133:… '>= 3.6.5'` / rc 0 |

口径说明（避免误读）：
- 01/05/07 是**数据件**（terminal.json / keypad.ui / zh_CN.po）：前两者的数据被 gresource 编进二进制（故 binaries 命中），
  `07` 的产物是 `.mo`（不在二进制里，命中面写的是 `_destdir` 里的 mo）。`layouts.json` 只是 xkb 布局索引，**不含** terminal/keypad 数据，别拿它当判据。
- 02/04 在 `-O2` 下被内联（`nm` 无独立符号），`strings` 命中的是 DWARF 里的函数 DIE —— 同时证明「补丁源码被编进本 ELF」。
- 09 的 diff 只改一处判断、无新字面量，故无法用 `strings` 判；用 `objdump -dS` 的**源码行交错**读出补丁后的第 312 行，等价证据强度。
- 06 与 08 改的是同一批代码位置，**08 覆盖 06 的两处实现**（prep 报告 §2.1/§2.2 已记，`!344` 亦被 06+08 吸收）；故 06 的存活签名取「keypad 退格走 `pos_input_surface_submit_symbol`」，
  08 的签名取 env 门。两者都命中 ⇒ 该路径最终形态 = 06+08 合并后的树。

## 5. 产物与台账

`out/stevia-059-rebase-20261202/`：

```
phosh-osk-stevia   2276032 B, 0755, sha256 0f310307…c914f0
SHA256SUMS         0f310307784f674419a0a3f5bd042971a52a2f6fe35ad054e370a06e39c914f0  phosh-osk-stevia
meta.txt           版本 / worktree commit+树 / 补丁清单（含每件 sha256）/ 编译环境 / max GLIBC / NEEDED / BuildID
```

同轮还编出 `tools/pos-speech-test`（sha256 `d6dc19137c189fe2f8bacd9c4cae84237385ca3cd811d21f09d840fba46f9954`），按任务只收二进制，未入产物目录。

`_destdir`（`~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase/_destdir`，31 个文件，`prefix=/usr`）作为安装形态证据保留：
`usr/bin/phosh-osk-stevia`、`usr/share/phosh-osk-stevia/{layouts.json,completers/hunspell.completer}`、
`usr/share/locale/{…,zh_CN}/LC_MESSAGES/phosh-osk-stevia.mo`、`usr/share/glib-2.0/schemas/mobi.phosh.osk.{gschema,enums}.xml`、
`usr/lib/systemd/user/mobi.phosh.OSK.service`、`usr/share/applications/sm.puri.OSK0.desktop`、`usr/share/metainfo/mobi.phosh.Stevia.metainfo.xml`。

## 6. 与 11-29 基线件的关系（差异归因）

| 项 | 11-29 `_b-059`（7 件补丁） | 本轮（10 件补丁） | 归因 |
|---|---|---|---|
| sha256 | `baa34fe2…` | `0f310307…` | prefix `/usr/local` → `/usr`（路径字面量进 ELF）+ 新增 3 枚补丁；**非**环境漂移 |
| max GLIBC | 2.34 | 2.34 | 一致 |
| NEEDED | 22 | 22 | 一致 |
| buildtype | debugoptimized | debugoptimized | 一致 |

## 7. 边界、残余风险

1. **未上机**：所有运行时判据（完成条可见性、keypad 第 5 行、退格 IM/真键语义、zh_CN 菜单名、pipe 空输出无断言）仍是 prep 报告 §3 的设备侧命令，属 T93 后半。
2. **数据面未随件分发**：产物目录只有二进制；`_destdir` 里的 `/usr/share` 数据件本轮**不**下发（prep §4.4 未裁决）。
   二进制按 `prefix=/usr` 会读**设备上发行版包**的 `/usr/share/phosh-osk-stevia/{layouts.json,completers/}`，与 0.59 的期望存在版本差
   （且 `_destdir` 里只有 `hunspell.completer`，本机 pipe 后端 `/usr/local/bin/elden-pinyin-completer` 是部署件、不由 meson 提供）——
   上机轮必须先核设备 `/usr/share/phosh-osk-stevia/completers/` 的 `pipe` 配置是否在，否则 `02/03` 的完成条判据会假阴性（`PITFALLS #818` 同类的进程/数据混判风险）。
3. **件未 strip**（2.27 MB，带 debug_info）：与 11-29 基线同形态，设备体积无碍；若后续走 deb 打包再决定 strip。
4. **补丁 10 本轮非承重**：sysroot 的 libsoup 已是 3.8.1，`>= 3.6.5` 与 `>= 3.6.6` 都能过 configure ⇒ 该件的「命中」只是源码行 + configure rc，不构成充分判别；真承重场景仍是 trixie 3.6.5 sysroot。
5. `_destdir` 的 gschema 未编译（DESTDIR 下 meson 主动跳过 custom install script）：上机若走整目录下发，需设备侧 `glib-compile-schemas`（prep §4.4 一并处理）。
6. 工作区：只在 worktree 编（`_b-059-rebase/`、`_b-059-rebase/_destdir/`），主仓源码零改动；未 `git commit`/`push`；未 `dpkg`/`install` 到宿主。

## 8. 收工

```
$ ~/.local/bin/build-slot drop 060417-26452-y700-elden_cos-stevia
```

（drop 结果见本轮会话尾；失败即会在收工回报里写明。）

## Verify（复现命令）

```sh
cd ~/elden-cache/wt/stevia-rebase-20261202
git rev-parse HEAD; git write-tree                      # 810aba7… / 489e990b…
ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64 \
  meson setup _b-059-rebase --cross-file /home/xuqianhui/y700-elden/build/sync-stevia-20261129/cross-aarch64-stevia.ini \
  -Dprefix=/usr --buildtype=debugoptimized -Dtests=false -Dgtk_doc=false -Dman=false
ninja -C _b-059-rebase -j16                             # 128/128, 0 warning, rc=0
file _b-059-rebase/src/phosh-osk-stevia                 # aarch64
readelf -V _b-059-rebase/src/phosh-osk-stevia | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1   # GLIBC_2.34
sha256sum _b-059-rebase/src/phosh-osk-stevia            # 0f310307…c914f0
aarch64-linux-gnu-objdump -dS --no-show-raw-insn --disassemble=on_communicate_finish \
  _b-059-rebase/src/phosh-osk-stevia | grep -n "stdout_buf == NULL"     # 补丁 09 的源码行
```
