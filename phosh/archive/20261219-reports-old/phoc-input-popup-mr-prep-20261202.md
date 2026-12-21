# phoc `zwp_input_popup_surface_v2` —— MR 备料（rebase + 门禁 + 描述，未投递）

日期：2026-12-02 · 材料：`patches-userland/phoc-ime-popup-20261129/`（三枚补丁 + `TESTPLAN.md` + `mr-draft.md` + `probe/`）
验证树：`/tmp/phoc-rb-5180895`（`build/phoc-mr-20261128` 的 worktree @ 上游 `main`），构建目录 `_b-popup` / `_b-test` / `_b-qemu`
边界：**不 push、不开 MR、不发信、不 commit 主仓、不碰设备、不在用户 `:0` 开窗**（测试在 `xvfb-run` 里跑）。

## 0. 结论

| 项 | 结果 |
|---|---|
| 上游 `main` 最新 commit | **`51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9`**（2026-11-27 16:34:16 +0000，`Merge branch 'hide-cursor' into 'main'`，`v0.59.0-8-g5180895`） |
| 三枚补丁重放 | **3/3 `git am` rc=0，零冲突**（旧基线 `4931414` 比上游多一枚**本地** edge-swipe commit，不碰本系列文件） |
| 交叉编 `ninja src/phoc` | **rc=0**（wlroots 0.20.2 静态嵌入） |
| 产物 | ELF **aarch64** pie，8,766,928 B，`sha256=a8522b26…a86227`，最高 GLIBC **2.38** |
| NEEDED | **39 项，sysroot-trixie-arm64 缺 0**；无 `libwlroots*.so`（静态嵌入 ✓） |
| `meson test`（qemu-aarch64 + xvfb） | **23/24 OK**，唯一 FAIL = `phoc:xwayland`（环境缺 aarch64 Xwayland，非本补丁） |
| 上游 CI 会拦的项 | **`check-commit-log` 要 `Signed-off-by`（现缺）**；`check-format`（allow_failure）会改写新增对齐 |
| 两条客户端事实 | ① 0 宽 rect → **不崩，已隐式兜底**；② surface 局部/含滚动偏移坐标 → **未处理，进缺口清单（G1/G2）** |
| MR 描述 | 1191 字符 / 11 行，含 `Closes: #77`（全文见 §5，**未发送**） |

## 1. 基线：`4931414` → `5180895`

取证命令（默认代理、`timeout -k` 包裹）：

```
$ timeout -k 5 90 git ls-remote https://gitlab.gnome.org/World/Phosh/phoc.git refs/heads/main
51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9	refs/heads/main

$ rm -rf /tmp/phoc-main-clone && timeout -k 5 180 git clone --depth 5 --single-branch \
    --branch main https://gitlab.gnome.org/World/Phosh/phoc.git /tmp/phoc-main-clone
正克隆到 'phoc-main-clone'...
$ git -C /tmp/phoc-main-clone log --oneline -1
5180895 Merge branch 'hide-cursor' into 'main'
```

（API/网页未被 WAF 挡，直接 `git ls-remote` + shallow clone 即得真值，未启用 `web_fetch` browser 兜底。）

**旧基线是什么**：`patches-userland/phoc-ime-popup-20261129/README.md` 写的 `v0.59.0-9-g4931414`
中的 `4931414`（`cursor: Add an edge swipe back gesture`, 2026-11-28）**不是上游 commit**，是本地
`wip/edge-swipe-back` 分支上未上游化的一枚：

```
$ git diff --stat 5180895 4931414
 src/cursor.c             |  38 ++++++
 src/gesture-edge-swipe.c | 331 +++++++++++++++++++++++++++++++++++++++++++++++
 src/gesture-edge-swipe.h |  57 +++++++++++
 src/meson.build          |   2 +
 4 files changed, 428 insertions(+)
```

它与本系列只在 `src/meson.build` 上重叠（不同 hunk），所以重放零冲突；但**基线口径必须改成
`5180895`**，否则 MR 的 diff 会夹带一枚与 #77 无关的本地手势 commit。

**rebase 做法与结果**：`git worktree add --detach /tmp/phoc-rb-5180895 5180895`，然后逐枚 `git am`：

```
### git am 0001-input-method-Add-support-for-input-popup-surfaces.patch
应用：input-method: Add support for input popup surfaces
rc=0
### git am 0002-output-render-Render-input-popup-surfaces.patch
应用：output/render: Render input popup surfaces
rc=0
### git am 0003-output-Include-input-popups-in-the-generic-surface-i.patch
应用：output: Include input popups in the generic surface iteration
rc=0
```

- **零冲突 ⇒ 无需"保留上游新写法"的逐处理由**（任务书要求的冲突理由表为空表）。
- 唯一机械变化：`src/meson.build` 的 hunk 行号因 edge-swipe 那 2 行而位移；`index`/`From:` 行随基线变。
- 补丁正文（hunk 内容）**与 11-29 版逐字节相同**；文件已按新基线 `git format-patch` 重生成
  （同名覆盖，`From:` 行 = `17a8d1d` / `61e0f35` / `6704573`），README 已加"rebase 到 5180895"注记。
- 上游仍缺该能力（复核）：`git grep -c new_popup_surface 5180895 -- src/` = **0 文件**；
  `input-method-relay.c:226` 仍挂 `/* TODO: pass intent, display popup size */`。

## 2. 门禁原始输出

### 2.1 编译（lane 交叉编，wlroots 0.20.2 静态嵌入）

```
$ build-slot take y700-elden:phoc-mr --jobs 8
TAKE id=182514-361032-y700-elden_phoc-mr -j8 owner=y700-elden:phoc-mr（预算 26，剩余 18）

$ meson setup _b-popup --cross-file build/sync-phoc-20261129/_cross-aarch64-phoc-lane.ini \
    -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
  Build
    wlroots version      : 0.20.2
    wlroots as subproject: YES
    Xwayland             : YES
    Tests                : NO
SETUP_RC=0

$ ninja -C _b-popup src/phoc
[555/559] Compiling C object src/libphoc.so.p/output.c.o
In file included from ../src/output.c:10:
../src/input-popup.h:45:18: warning: redundant redeclaration of ‘phoc_input_popup_create’ [-Wredundant-decls]
   45 | PhocInputPopup  *phoc_input_popup_create (PhocInputMethodRelay              *relay,
      |                  ^~~~~~~~~~~~~~~~~~~~~~~
In file included from ../src/seat.h:12,
                 from ../src/cursor.h:12,
                 from ../src/output.c:8:
../src/input-method-relay.h:63:17: note: previous declaration of ‘phoc_input_popup_create’ with type ‘PhocInputPopup *(PhocInputMethodRelay *, struct wlr_input_popup_surface_v2 *)’ …
[556/559] Compiling C object src/phoc.p/.._subprojects_gvdb_gvdb_gvdb-builder.c.o
[558/559] Linking static target src/libphoc.a
[559/559] Linking target src/phoc
NINJA_RC=0
```

（这条 `-Wredundant-decls` 是本系列自身的问题，见 §4 G4；上游 CI 的 clang 构建不吃该警告，gcc 构建未开 `--werror`。）

### 2.2 产物

```
$ file _b-popup/src/phoc
_b-popup/src/phoc: ELF 64-bit LSB pie executable, ARM aarch64, version 1 (SYSV),
dynamically linked, interpreter /lib/ld-linux-aarch64.so.1,
BuildID[sha1]=c3c5275adf85ecd801ece4e12c7885a5f3ef11db, for GNU/Linux 3.7.0,
with debug_info, not stripped
$ ls -l _b-popup/src/phoc
-rwxrwxr-x 1 xuqianhui xuqianhui 8766928 Dec  2 18:25 _b-popup/src/phoc
$ sha256sum _b-popup/src/phoc
a8522b263dae4c45b638817d929da1e4e0fb1af4fe98bc5fb09b03d6c1a86227  _b-popup/src/phoc
$ objdump -T _b-popup/src/phoc | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1
GLIBC_2.38
$ readelf -d _b-popup/src/phoc | grep -c NEEDED
39
$ readelf -d _b-popup/src/phoc | grep -c wlroots
0
```

`readelf -d` 的 39 项 NEEDED 逐项对 `out/sysroot-trixie-arm64`（trixie = 在机发行版档位）核对：

```
  ok  libinput.so.10 / libdrm.so.2 / libgio-2.0.so.0 / libgobject-2.0.so.0 / libglib-2.0.so.0
  ok  libGLESv2.so.2 / libjson-glib-1.0.so.0 / libm.so.6 / libgnome-desktop-3.so.20
  ok  libpangocairo-1.0.so.0 / libpango-1.0.so.0 / libcairo.so.2 / libpixman-1.so.0
  ok  libudev.so.1 / libwayland-server.so.0 / libxkbcommon.so.0 / libEGL.so.1 / libgbm.so.1
  ok  libvulkan.so.1 / liblcms2.so.2 / libseat.so.1 / libdisplay-info.so.2 / libliftoff.so.0
  ok  libxcb{,-dri3,-present,-render,-render-util,-shm,-xfixes,-xinput,-composite,-ewmh,-icccm,-res,-errors}.so.*
  ok  libwayland-client.so.0 / libc.so.6 / ld-linux-aarch64.so.1
缺失数 = 0（39/39）
```

动态解析复核（qemu 里跑 loader 的 `--list`，等价 `ldd`）：

```
$ qemu-aarch64 -L out/sysroot-trixie-arm64 out/sysroot-trixie-arm64/lib/ld-linux-aarch64.so.1 \
    --list _b-popup/src/phoc
_b-popup/src/phoc: /lib/aarch64-linux-gnu/libm.so.6: version `GLIBC_2.43' not found
        (required by build/sync-phoc-20261129/_opt/pixman/lib/libpixman-1.so.0)
        …40 行全部 => 命中文件（无 "not found" 的 obj）…
RC=0
```

那条 `GLIBC_2.43` 来自 **lane 自建的 pixman 0.46**（按 sid glibc 编的），不是 phoc 的符号需求；
设备侧由 bundle 提供同件。属 lane 既有事实，不是本补丁引入（`objdump -T` 对 phoc 本体的最高需求仍是 2.38）。

### 2.3 `meson test`（CI 同款开关：`WLR_RENDERER=pixman` + `WLR_BACKENDS=x11` + xvfb）

交叉编出来的测试是 aarch64，不能直跑；用一个只对 aarch64 ELF 转发到 qemu 的 wrapper
（`/tmp/qemu-wrap.sh`）写进 cross file 的 `exe_wrapper`，`xvfb-run` 提供 X：

```
$ xvfb-run -a -s "-noreset -screen 0 1280x1024x24" meson test -C _b-qemu
 1/24 phoc:Validate schema file  OK      0.04s      13/24 phoc:toplevel-pidfd      OK   0.68s
 2/24 phoc:Validate desktop file OK      0.04s      14/24 phoc:xdg-decoration      OK   0.82s
 3/24 phoc:check-indent          OK      0.01s      15/24 phoc:client              OK   0.87s
 4/24 phoc:property-easer        OK      0.09s      16/24 phoc:xwayland            FAIL 0.85s  killed by signal 6 SIGABRT
 5/24 phoc:settings              OK      0.10s      17/24 phoc:server              OK   0.87s
 6/24 phoc:keybindings           OK      0.11s      18/24 phoc:run                 OK   0.99s
 7/24 phoc:timed-animation       OK      0.10s      19/24 phoc:layer-shell         OK   1.47s
 8/24 phoc:utils                 OK      0.11s      20/24 phoc:workspace-manager   OK   1.53s
 9/24 phoc:outputs-states        OK      0.17s      21/24 phoc:layer-shell-effects OK   1.60s
10/24 phoc:color-rect            OK      0.27s      22/24 phoc:xdg-shell           OK   1.72s
11/24 phoc:input-method-relay    OK      0.65s      23/24 phoc:phosh-private       OK   1.82s
12/24 phoc:toplevel-identifier   OK      0.67s      24/24 phoc:xx-cutouts           OK   1.89s

Ok: 23   Fail: 1   Skipped: 0
```

`phoc:xwayland` 的失败原因是环境，不是补丁：

```
not ok /phoc/xwayland/simple - ERROR:../tests/test-xwayland.c:126:test_client_xwayland_simple:
  assertion failed: (xcb_fd >= 0)
qemu-aarch64: Could not open '/lib/ld-linux-aarch64.so.1': No such file or directory
00:00:00.529 [ERROR] [xwayland/server.c:281] Xwayland startup failed, not setting up xwm
```

即：phoc 在 qemu 里起 `Xwayland`（宿主 x86_64 件）失败。**`phoc:input-method-relay` 全绿**
（本补丁主要触点），`check-indent` 也绿。

> 直接 `meson test`（不带 `exe_wrapper`）在交叉构建里会把 21 个测试判成 `exit status 77`（SKIP），
> 这是 meson 对"需要 exe wrapper 但没有"的处理，**不是测试没过**；用 `--wrapper` 也不覆盖，
> 必须在 cross file 里给 `exe_wrapper`。

### 2.4 格式 / 许可（按上游 CI 口径）

```
$ python3 .gitlab-ci/check-style.py --dry-run --sha 5180895
Traceback … TypeError: BooleanOptionalAction.__init__() got an unexpected keyword argument 'type'
```

本机只有 Python 3.14，上游脚本（`type=bool` + `BooleanOptionalAction`）在 3.14 上直接崩；
用等价的本机补丁版跑到结果（uncrustify 0.78.1_f，与 CI 镜像里的版本不一定同版）：

```
$ python3 /tmp/check-style-py314.py --dry-run --sha 5180895
--- src/input-method-relay.h    (原型/参数对齐)
--- src/input-popup.h           (结构体成员对齐、原型对齐)
--- src/output.c  ×3            (@@476 上游既有 if 花括号；@@1591 struct 成员对齐；@@1623 函数参数对齐)
--- src/output.h                (原型对齐)
--- src/render.c                (@@682 上游既有 compound literal 缩进)
Issue the following commands … $ ./.gitlab-ci/check-style.py -r
STYLE_RC=1
```

其中 `@@476`（output.c）与 `@@682`（render.c）两段**本系列没碰过**（是上游既有代码），
说明本机 uncrustify 与 CI 版本不同版、结论不能全信；但**新增文件的成员/参数对齐确实是
uncrustify 要改的形状**（把 `PhocInputMethodRelay              *relay;` 收成 `PhocInputMethodRelay *relay;`）。
CI 里 `check-format` 是 `allow_failure: true`，不阻断，但 reviewer 会看 —— 列入 §4 G6。

`reuse lint`（`check-license`）本机无 `reuse` 命令未跑；静态核对：新增 `src/input-popup.{c,h}`
均带 `SPDX-License-Identifier: GPL-3.0-or-later` + `Copyright (C) 2026 The Phosh Developers`，
`.reuse/dep5` 无需新增条目。

`tools/doc-check`（`build-gtkdoc` job）未跑：`sysroot-trixie-arm64` 无
`gobject-introspection-1.0`（`meson setup -Dgtk_doc=true` → `ERROR: Dependency "gobject-introspection-1.0" not found`）。

## 3. 与上游 CI 口径的核对（`.gitlab-ci.yml` @ 5180895）

`include` 两部分：`World/Phosh/meta-phosh` 的 `ci/phosh-common-jobs.yml` 与 freedesktop `ci-fairy.yml`。
本系列落到的 job 与判据：

| stage | job | 是否影响本 MR | 我们这边 |
|---|---|---|---|
| build | `build-with-xwayland-debian-forky` | 是（gcc，`-Dembed-wlroots=enabled -Dxwayland=enabled -Db_coverage=true`，**未开 `--werror`**） | 等价通过（见 §2.1；我们多一个 gcc 警告） |
| build | `build-with-xwayland-debian-forky-clang` | 是（clang + **`--werror`**） | 未跑（本机无 clang 交叉链）；`-Wredundant-decls` 是 GCC 专有，clang 不报 |
| build | `build-with{,out}-xwayland-alpinelinux-edge` | 否（`allow_failure: true`） | 未跑 |
| test+docs | `unit-test-with-xwayland-debian-forky` | 是（`WLR_RENDERER=pixman xvfb-run meson test --print-errorlogs`） | 等价跑过：23/24，唯一 FAIL 是环境缺 aarch64 Xwayland（§2.3） |
| test+docs | `asan-test-native-debian-forky` | 否（`allow_failure`，native + ASAN） | 未跑 |
| test+docs | `scan-build-native-debian-forky` | 是（`tools/scan-build`） | 未跑（缺 clang analyzer 交叉链） |
| test+docs | `build-gtkdoc` / `tools/doc-check` | 是（gi-docgen 警告即失败） | 未跑（sysroot 无 gobject-introspection） |
| test+docs | `check-po` / `check-consistency` / `check-dist` | 是（dist 里必须含新文件；`po/` 无变化） | 未跑（需 meta-phosh 脚本）；静态判断：`src/meson.build` 已列 `input-popup.{c,h}`，故 dist 会含 |
| style | `check-format`（uncrustify，`allow_failure`） | 是（不阻断） | 等价结果 = 有改写建议（§2.4） |
| style | **`check-commit-log`**（`ci-fairy check-commits --signed-off-by`） | **是，且会 FAIL** | 三枚 commit **都没有 `Signed-off-by`**（见 §4 G5） |
| style | `check-license`（`reuse lint`） | 是 | 静态核对通过（SPDX 齐） |
| style | `check-markdown` / `check-consistency` | 是（仅本次改动 md 才相关；MR 不含 md） | 不涉及 |
| style | `check-g-style`（禁 `gchar gfloat gdouble gint`） | 是 | 通过：新增代码只用 `gboolean/g_new0/g_debug/g_assert` |
| style | `check-meson` | 是 | 未跑；改动仅 2 行 `sources = files(...)` 新增条目，形状与既有条目一致 |
| package | `package-deb-debian-forky:arm64` | 否（`when: manual`） | 不涉及 |

结论：**唯一会硬 FAIL 的是 `check-commit-log`（缺 `Signed-off-by`）**；`check-format` 只是
`allow_failure` 的噪音，但如果要一次过，建议在 CI 版 uncrustify 下 `-r` 一遍。

## 4. 待补缺口（按任务书要求：只列，不改代码行为）

两条来自 `archive/20261219-reports-old/ime-text-input-capture-20261202.md` 附录 A 的真机实测（foot 1.21.0 `+ime`）：

```
[2907881.103] -> zwp_text_input_v3#54.set_cursor_rectangle(12, 65, 0, 19)
[3152258.297] -> zwp_text_input_v3#54.set_cursor_rectangle(607, 4551, 0, 19)
```

### G1（真缺口）cursor rect 未按 focused surface 收敛 ⇒ 坐标可越屏

- 事实：foot 的 x/y 是 **surface 局部 + 滚动偏移**，`(607, 4551)` 超出该屏 1904×3040。
- 现码（`src/input-popup.c:105-110`）：
  ```c
  cursor = text_input->current.cursor_rectangle;
  ax = view->box.x + cursor.x;
  ay = view->box.y + cursor.y;
  ```
  直接把 surface 局部值当 view/layout 偏移用，**没有**对 focused surface 尺寸做交集，也没做
  surface→view 的偏移/scale 换算 ⇒ `ay` 可达 4551（屏高 3040）。
- 最小改法（不动语义、只是加一次夹取；sway `sway/input/text_input.c` 同形）：
  ```c
  struct wlr_box surface_box = {
    .width = focused->current.width, .height = focused->current.height,
  };
  if (!wlr_box_intersection (&cursor, &cursor, &surface_box))
    return;   /* caret 完全在 surface 外 ⇒ 无处可锚 */
  ```
  放在 `cursor = …` 之后、`ax/ay` 之前。

### G2（真缺口）翻转后没有再夹 bottom

- 现码（`src/input-popup.c:135-138`）：
  ```c
  if (self->y + height > output_box.y + output_box.height)
    self->y = ay - height;          /* flip above */
  if (self->y < output_box.y)
    self->y = output_box.y;         /* 只夹了上边 */
  ```
  翻转值本身仍可能 > 输出底（正是 G1 那种大 `ay` 的情形），此时 popup 落在屏外且不报错。
- 最小改法：翻转分支后补一次底边夹取
  ```c
  if (self->y + height > output_box.y + output_box.height)
    self->y = output_box.y + output_box.height - height;
  ```
  （x 侧已有两侧夹取，无需改。）

### G3（已隐式兜底，建议加注释）宽恒 0 的 rect

- 事实：`set_cursor_rectangle(x, y, 0, 19)`，**w 恒为 0**，没有水平中点可用。
- 现码：`cursor.width` 只被 (a) 原样回发给 IM（`rect.width = cursor.width` ⇒ 0，符合协议事实）、
  (b) 未参与任何除法/居中 ⇒ **不会崩、不会 NaN**；水平锚点退化为"caret 左边缘"，
  越界时靠 x 两侧夹取兜住。
- 结论：**不需要改行为**。建议在 `ax = …` 上方补一行注释说明"caret rect 可能 0 宽，故横向以左边缘为锚"，
  免得 reviewer 当成漏算。

### G4（构建告警）`phoc_input_popup_create` 双声明

- `-Wredundant-decls`：`src/input-method-relay.h:63` 与 `src/input-popup.h:45` 各声明一次。
- 最小改法：删 `src/input-popup.h` 里那一行声明（`relay.h` 里那份被 `input-method-relay.c` 直接用），
  或反向删 relay.h 那行并在 `input-method-relay.c` include `input-popup.h`。**纯声明整理，无行为变化。**

### G5（MR 机制，必须处理）`Signed-off-by` + 0003 的 `Fixes:` 失效

- 三枚 commit 都只有 `Assisted-by:`，**无 `Signed-off-by`** ⇒ 上游 `check-commit-log`
  （`ci-fairy check-commits --signed-off-by`）必 FAIL。作者身份/签字由用户核对后补（本轮不代填）。
- `0003` 的 `Fixes: f2ad238` 指向旧基线里的 commit，重放后该 sha 已不存在（新为 `61e0f35`），
  而 push 后又会再变。上游惯例：**同一 MR 内修自己前一枚 commit 应 squash**（001+0003 合并或 0003→0002 的 fixup），
  或改成 `Fixes:` 指向 push 后稳定 sha。属产品/流程决定，本轮不动补丁。

### G6（格式，allow_failure）`check-format` 会改写新增对齐

- 见 §2.4。最小改法：在 CI 镜像（Python < 3.14）里 `./.gitlab-ci/check-style.py -r` 后 `git rebase --autosquash`，
  改写范围仅 `input-method-relay.h` / `input-popup.h` / `output.c` / `output.h` 的**对齐**。

## 5. 最终 MR 描述全文（1191 字符 / 11 行；**未发送**）

```text
Closes: #77

phoc never consumes `zwp_input_popup_surface_v2`, so input methods cannot show candidates or long-press menus.

The relay now tracks the surfaces it gets via `new_popup_surface`, places each at the focused text input's cursor rectangle (below it, flipped above and clamped when it does not fit) and answers with `wlr_input_popup_surface_v2_send_text_input_rectangle()`. Popups are rendered with the rest and are part of `phoc_output_for_each_surface()`, so they get frame callbacks and damage; fullscreen scanout is skipped while one is mapped. Placing and compositing another client's surface is the compositor's job — the missing half of the `/* TODO: pass intent, display popup size */` in `input-method-relay.c`.

Shape and lifetime follow `drag-icon.c`: one `PhocInputPopup` per surface, damaged on map/unmap/destroy.

Built with `-Dembed-wlroots=enabled`, `meson test` green except `xwayland`, which needs a real Xwayland. A probe input method shows the global, the popup, a `text_input_rectangle` per commit and destroy on deactivate.

Known gap: only clamped to the output, so caret rectangles outside the surface (terminal scroll offsets) can push popups off screen.
```

结构对账（任务书要求）：① 一句话问题 = 第 3 行；② 一句实现要点 = 第 5 行前半；
③ 复用了什么 = `drag-icon.c` 形状 / `wlr_input_popup_surface_v2_send_text_input_rectangle()` /
`phoc_output_for_each_surface()`（第 5–7 行）；④ 测试方式 = 第 9 行；⑤ "为什么在 phoc" =
第 5 行末"Placing and compositing another client's surface is the compositor's job — the missing half of
the `/* TODO: pass intent, display popup size */`" + 顶部 `Closes: #77`。
第 11 行的 "Known gap" 是**如实披露 G1/G2**；若父代理决定先补 G1/G2，此行必须同步删掉，否则描述与代码不符。

## 6. 复现命令（本报告全部数字）

```sh
cd /home/xuqianhui/y700-elden
git -C build/phoc-mr-20261128 worktree add --detach /tmp/phoc-rb-5180895 5180895
cd /tmp/phoc-rb-5180895 && git config user.name "elden lane" && git config user.email "lane@invalid"
for p in /home/xuqianhui/y700-elden/patches-userland/phoc-ime-popup-20261129/000{1,2,3}-*.patch; do
  git am "$p" || break
done
# wlroots 子项目从既有 lane 树带过来（tar 复制，避免 cp -a 的 .git 权限问题）
tar -C /home/xuqianhui/y700-elden/build/phoc-mr-20261128 -cf - subprojects | tar -C . -xf -

build-slot take y700-elden:phoc-mr --jobs 8
meson setup _b-popup --cross-file /home/xuqianhui/y700-elden/build/sync-phoc-20261129/_cross-aarch64-phoc-lane.ini \
  -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
ninja -C _b-popup src/phoc
build-slot drop 182514-361032-y700-elden_phoc-mr

# 测试（cross file 里加 exe_wrapper = '/tmp/qemu-wrap.sh'，脚本见下）
xvfb-run -a -s "-noreset -screen 0 1280x1024x24" meson test -C _b-qemu --print-errorlogs
```

`/tmp/qemu-wrap.sh`：

```sh
#!/bin/sh
SYS=/home/xuqianhui/y700-elden/out/sysroot-trixie-arm64
if file -b "$1" 2>/dev/null | grep -q 'ARM aarch64'; then
  exec qemu-aarch64 -L "$SYS" -E LD_LIBRARY_PATH=/usr/lib/aarch64-linux-gnu:/lib/aarch64-linux-gnu "$@"
fi
exec "$@"
```

## 7. 本轮未做（边界）

- 未改任何代码行为 ⇒ G1/G2 只有描述与最小改法，**没有落补丁**（按任务书"不要擅自改代码行为"）。
- 未上机、未开用户 `:0` 窗口；TESTPLAN 的 T0–T8 仍是设备窗待办。
- 未 push / 未开 MR / 未发信 / 未 commit 主仓。
- `check-format` / `check-commit-log` / `scan-build` / `asan` / `doc-check` 是"本机不可复现"而非"跑过又绿"，
  逐项原因见 §2.4 / §3。

## 7. 父代理复核后的四处改动（2026-12-02 18:4x CST，补丁已重出）

1. **基线**：`4931414` 是本地未上游化的 `cursor: Add an edge swipe back gesture`，已改到真上游 **`5180895`**（`git ls-remote` 现查），三枚重放 `git am` 3/3 rc=0，代码树与 worker 编过的树**逐字节相同**（`diff -r --brief src` 空）。
2. **作者/签署**：三枚原为 `From: elden lane <lane@invalid>` 且**无 `Signed-off-by`**（上游 CI `ci-fairy check-commits --signed-off-by` 会硬失败）⇒ 改为 `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>` + 每枚加 `Signed-off-by`。
3. **删 `Fixes: f2ad238`**：那是指向 MR 内部 commit 的引用，rebase 后 sha 已变，上游也不认这种引用。
4. **格式门不追**：本地 `uncrustify 0.78.1_f` 会把**未改动的上游文件**也判 DIRTY（pristine `src/render.c`/`output.c`/`output.h` 三份全 DIRTY）⇒ 本地工具/config 与 CI 不一致，**不据此改格式**；等 MR 流水线给真判据（`.gitlab-ci.yml` 的 `check-format` 用 Debian 版 uncrustify）。
   一并记下：`./.gitlab-ci/check-style.py` 在本机 Python 3.14 下直接崩（`BooleanOptionalAction` 不接受 `type` 参数），不能在本地当格式门用。

重出后的件 = `patches-userland/phoc-ime-popup-20261129/000{1,2,3}-*.patch`（新 sha 链 `8c437b0`/`5441177`/`b28828e`）。
