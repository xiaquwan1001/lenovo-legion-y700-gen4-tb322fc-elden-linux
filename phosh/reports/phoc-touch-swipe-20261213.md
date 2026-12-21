# phoc 三指下滑截图手势 —— r93 L2 出件 + 双架构编译

- 日期：2026-12-13（进程 16:42 前后被网关重启打断，本轮为**核实 + 补门 + 落报告**，实现沿用上一轮产物）
- 基座：phoc 0.59.0，worktree `/home/xuqianhui/elden-cache/wt/phoc-059-rebase-20261202`（分支 `phoc-059-rebase`，HEAD `0edc953`）
- 规格：`reports/touch-feature-proposal-r91-20261213.md` §3.2；条目：`TASKS/next/T132.md` §P2
- 补丁目录：`patches-userland/phoc-touch-swipe-20261213/`
- **未上机**：零 ssh/adb/fastboot/服务重启，零外发，零 `git commit`

---

## §0 数字结论

| 项 | 值 |
|---|---|
| 补丁 sha256 | `23ae9b723ad0c4cea2eff7ef12231728199c3280ba002c748844f7e6ba4bc0b6` |
| 补丁规模 | **559 insertions(+) / 4 files / 0 deletions** |
| `git apply --check`（干净树 = `git worktree add /tmp/phoc-clean-verify 0edc953`） | **rc=0**（4 个文件全部通过） |
| x86_64 构建 | `meson setup` rc=0 ＋ `NINJA_RC=0`；产物 `ELF 64-bit LSB pie executable, x86-64` |
| aarch64 构建 | `RESULT: PASS` ＋ `CHROOT_RC=0`（`[715/715] Linking target src/phoc`）；产物 `ELF 64-bit LSB pie executable, ARM aarch64` |
| 补丁含别的台账改动 | **不含**（`input-method-relay.{c,h}` / `layer-shell-effects.c` 零行） |
| 上机 | **未做**（部署 + 真手指 C7/C8 留给设备窗） |

产物 sha256：

| 架构 | 路径 | 大小 | sha256 |
|---|---|---|---|
| x86_64 | `out/phoc-touch-swipe/build-x86_64/src/phoc` | 3543448 B | `84da182000215104d15da1d154b9e1a15a1055e21ae030a144bf562b3ba8fc19` |
| aarch64 | `/opt/elden/arm64-sid/build-r93-touch-swipe/build/src/phoc` | 3459896 B | `7f0bc336f26d4a6c223b222962d9d39262afc1c4e4ce507bdc947a0208c66603` |

「产物里确有本补丁」——不靠日志自报，直接在两个 ELF 里查符号/串（两架构读数一致）：

```
$ nm <phoc> | grep -c phoc_gesture_touch_swipe_new          → 1
$ grep -ac 'PhocGestureTouchSwipe'      <phoc>              → 3
$ grep -ac 'org/gnome/Shell/Screenshot' <phoc>              → 1
```

---

## §1 设计与上游对齐（file:line）

行号 = worktree 现状（`/home/xuqianhui/elden-cache/wt/phoc-059-rebase-20261202`）。

### 1.1 新件 `src/gesture-touch-swipe.{c,h}`（393 + 55 行）

| 事实 | 位置 |
|---|---|
| 类声明：继承 `PhocGesture`（**不**继承 `PhocGestureSingle` —— 单指约束在基类里，多指要自己数） | `gesture-touch-swipe.h:20-23`，理由见 `:37-40` 注释 |
| 用基类 `n-points` 属性数触点（对齐 `gesture.c:237-247` 的 `check_impl` 口径） | `gesture-touch-swipe.c:29`（`N_FINGERS 3`）、`:27` 注释、`:387-393`（`phoc_gesture_touch_swipe_new()` 里 `g_object_new(…, "n-points", N_FINGERS, NULL)`） |
| 三指必须 200 ms 内落齐，第四指落指即作废（中途落指 reset） | `:35`（`MAX_START_SPREAD_MS`）、`:276-281`（第四指）、`:290-295`（超时丢弃首指） |
| **输入类型过滤（`PITFALLS #906`）**：`filter_event` 对非 `PHOC_EVENT_TOUCH_*` 返回 `TRUE`（丢弃） | `:95-110` |
| 同口径二次过滤：`handle_event` 对非触摸 `return FALSE` | `:259-268` |
| 阈值：32 px 地板 / 屏高 10% / 横向偏离 ≤30° | `:39`、`:44`、`:50`（取 edge-swipe 的 `MIN_THRESHOLD_PX` 口径，`gesture-edge-swipe.c:25-28`） |
| 起手带 = 上 25%（**与提案偏离，见 §1.3**） | `:52-57`（`START_BAND_FRACTION`）、`:190` 判据 |
| 识别阈值计算 | `:226`（`threshold = MAX (MIN_THRESHOLD_PX, box.height * THRESHOLD_FRACTION)`） |
| 识别后仅发 `screenshot` 信号，**不自己 cancel 触摸**（cancel 留给使用者） | `:367`（`g_signal_new ("screenshot", …)`）、`.h:46-51` 注释 |
| 类里挂 `filter_event` / `handle_event` | `:355-356` |

### 1.2 注册 + 动作出口 `src/cursor.c`（+109 行）

| 事实 | 位置 |
|---|---|
| 头文件 include | `cursor.c:17` |
| 动作出口（推荐 B = GDBus）：`phoc_cursor_take_screenshot()` | `cursor.c:1292` |
| `org.gnome.Shell.Screenshot` 三常量（bus name / object path / interface） | 补丁 `:53-55` |
| **异步**：`g_bus_get` → `g_dbus_connection_call` → `on_screenshot_call_done`（合成器主循环不阻塞） | `cursor.c` 内 `on_screenshot_bus_ready` / `on_screenshot_call_done`（补丁 `:59`、`:106` 命中；任务单点名的这段 D-Bus 调用**已保留在补丁里**） |
| 信号处理器：先 `phoc_gesture_get_sequences()` 拿序列 → `send_touch_cancel()` 撤触摸 → 再截图 | `cursor.c:1299-1318`（`send_touch_cancel` 口径同 `cursor.c:1211-1214`） |
| 注册点（`phoc_cursor_init()`，drag → swipe → edge-swipe → **touch-swipe**） | `cursor.c:1365-1368`（`phoc_gesture_touch_swipe_new()` → `g_signal_connect("screenshot")` → `phoc_cursor_add_gesture()`） |

### 1.3 与 R91 提案的两处偏离（都已写进 README，需设备窗裁决）

1. **起手位置**：提案 §3.2 第 5 条「起手任意位置（安卓习惯）」；实现取「上 25% 带内起手」
   （`gesture-touch-swipe.c:57`）。理由 = 与通知/控制中心下拉的冲突面小；代价 = 与安卓习惯差一点。
   该常量是**唯一**要改的地方（`:52-57` 注释即写明）。
2. **动作出口 B 的代价**：phosh 不在位时手势识别成功但**不出图**（`on_screenshot_call_done` 走 `g_warning`）。
   这是「策略留在 phosh」的必然，不是缺陷。

### 1.4 补丁洁净度（硬要求）

`git apply --stat` 只列 4 个文件。对补丁做 `grep -E '^[ +-].*(input-method-relay|layer-shell-effects)'`
**只命中 2 行，且都是 `#include` 的上下文行**（补丁 `:30-31`，space 前缀 = context，不是 `+`/`-`）：

```
30: #include "input-method-relay.h"
31: #include "layer-shell-effects.h"
```

⇒ 补丁里**零行改动**别台账文件。工作区里 `input-method-relay.{c,h}` / `layer-shell-effects.c`
的存量改动（另有 `src/layer-shell-effects.c.orig` 临时件）**一个字节都没进补丁**，也**未被 revert**。

---

## §2 构建读数原文

### 2.1 「日志是否被网关重启截断」的判定

上一轮 16:42 前后被网关重启打死，因此先判日志完整性。两份日志都用**硬成功行**收尾：

- `out/phoc-touch-swipe/x86_64.log:50-58`：
  ```
  ## 2) ninja（rc=0）
  $ slots run y700-elden:r93-touch-swipe --jobs 8 --mb 4096 -- \
      env PKG_CONFIG_PATH=/tmp/r93-wp-override ninja -C out/phoc-touch-swipe/build-x86_64
  NINJA_RC=0            # 输出里无 FAILED、无 error:
  $ ninja -n
  [1/2] Generating examples/shaders/gles2-cutout-rect.vert with a custom command
  [2/2] Generating examples/shaders/gles2-cutout-rect.frag with a custom command
  ```
- `out/phoc-touch-swipe/aarch64.log:71-79`：
  ```
  [711/715] Compiling C object src/libphoc.so.p/view.c.o
  [712/715] Linking static target src/libphoc.a
  [713/715] Linking target src/libphoc.so
  [714/715] Linking target src/phoc
  [715/715] Linking target tools/phoc-outputs-states
  RESULT: PASS
  CHROOT_RC=0
  ```

⇒ 两份都不是中途中止（aarch64 打到 `715/715` 全部目标完成；x86_64 有 `NINJA_RC=0`），
**未重跑**。追加的第三方证据 = §0 那组 `nm`/`grep` 读数：两个 ELF **当下**都含
`phoc_gesture_touch_swipe_new` 符号与 D-Bus 串，大小/时间戳（16:29 / 16:38）与日志一致。
（重跑只会引入无收益的噪声与 40 min 机时。）

### 2.2 两架构 `file` 原文

```
$ file out/phoc-touch-swipe/build-x86_64/src/phoc
build-x86_64/src/phoc: ELF 64-bit LSB pie executable, x86-64, version 1 (SYSV), dynamically linked,
  interpreter /lib64/ld-linux-x86-64.so.2, BuildID[sha1]=0365f80ad2888ab969e56b212a7128712e2468e1,
  for GNU/Linux 3.2.0, with debug_info, not stripped

$ file /opt/elden/arm64-sid/build-r93-touch-swipe/build/src/phoc
.../src/phoc: ELF 64-bit LSB pie executable, ARM aarch64, version 1 (SYSV), dynamically linked,
  interpreter /lib/ld-linux-aarch64.so.1, BuildID[sha1]=aa9998a75714b73e23ee53e0422c19a571159840,
  for GNU/Linux 3.7.0, with debug_info, not stripped
```

编译单元也在位：`build-x86_64/src/libphoc.so.p/gesture-touch-swipe.c.o`（82392 B，
sha `988dd469c7a23b71c07c7a75486ec685af2955ff21cc75519110c2e34084ee87`）、
`/opt/.../build/src/libphoc.so.p/gesture-touch-swipe.c.o`（102024 B）。

### 2.3 干净树 `git apply --check` 原文

```
$ git -C /home/xuqianhui/elden-cache/wt/phoc-059-rebase-20261202 worktree add --detach /tmp/phoc-clean-verify HEAD
准备工作区（分离头指针 0edc953）                     # WORKTREE_ADD_RC=0
$ cd /tmp/phoc-clean-verify && git status --porcelain   # 空 = 干净
$ git apply --check -v <patch>
正在检查补丁 src/cursor.c...
块 #3 成功应用于 1194（偏移 -27 行）
块 #4 成功应用于 1330（偏移 -27 行）
正在检查补丁 src/meson.build...
正在检查补丁 src/gesture-touch-swipe.c...
正在检查补丁 src/gesture-touch-swipe.h...
APPLY_CHECK_RC=0
$ git -C ... worktree remove --force /tmp/phoc-clean-verify      # REMOVE_RC=0
```

> 偏移 `-27` 的来源：补丁的 `cursor.c` 上下文取自**当前 worktree**（含别台账新增的 ~27 行），
> 干净树里没有 ⇒ 后续块整体前移 27 行。`git apply` 正常吸收，rc=0。

### 2.4 逐文件 sha256：干净树 + 补丁 vs 工作区（**一处不一致，已定性**）

| 文件 | 干净树+补丁 sha256 | 工作区 sha256 | 判定 |
|---|---|---|---|
| `src/meson.build` | `794d97aa5e888b8c48eaf8a2c9783cd05307a14ec97bd9c92b6488c9103f5e59` | 同左 | **IDENTICAL** |
| `src/gesture-touch-swipe.c` | `0b687f552d1d4545239474d228f38ab850b467b23d00211a2b940a2403410887` | 同左 | **IDENTICAL** |
| `src/gesture-touch-swipe.h` | `0f1f3664ca084078f08ba1b9340e0cc545068af4589edce72a860923caa854cf` | 同左 | **IDENTICAL** |
| `src/cursor.c` | `f1a5978eb52a12ea5503f7e5ce96538c7c85fcb272fea3d714d0d13d7b402476` | `f8331245aca341bab4cc3cde31877966b3e113b66140632551956e13af4e0e20` | **DIFF（预期）** |

`cursor.c` 的差异**全部**是别的台账的存量改动，与本功能无关。证明（对两份文件做 `diff -u`，
再筛掉所有含本功能关键词的行）：

```
$ diff -u /tmp/phoc-clean-verify/src/cursor.c <worktree>/src/cursor.c \
    | grep -E '^[+-]' | grep -iE 'touch_swipe|touch-swipe|screenshot|swipe'
（空输出）
$ diff -u ... | grep -E '^@@'
@@ -38,6 +38,13 @@      # PHOC_TAP_MAX_DISTANCE/DURATION（OSK tap 判据，input-method-relay 台账）
@@ -55,6 +62,16 @@      # priv->tap 结构体（同上）
@@ -1049,18 +1066,28 @@  # on_drag_begin 的 t92dbg g_debug（r92 调试残留，别台账）
@@ -1529,11 +1556,19 @@  # shell_reveal 重构 + im_submit（同上）
@@ -1709,6 +1744,8 @@    # priv->tap.pending 复位（tap 台账）
@@ -1739,6 +1776,15 @@  # priv->tap 赋值（tap 台账）
@@ -1750,6 +1796,7 @@   # gboolean tapped（tap 台账）
@@ -1758,6 +1805,18 @@  # tapped 计算（tap 台账）
@@ -1778,7 +1837,13 @@  # phoc_input_method_relay_im_activate（tap 台账）
```

⇒ 结论：**补丁对本功能完整**（本功能相关行零残差）；`cursor.c` 无法做到与工作区逐字节一致，
因为工作区 `cursor.c` 同时载着 `input-method-relay` / `t92dbg` 台账的改动，而**这些改动本来就不该进补丁**
（派工单硬要求 1）。要「逐字节一致」只能把别台账的改动也打进补丁 —— 那才是缺陷。
两个新件与 `meson.build` 逐字节一致（上表）。

---

## §3 部署 / 回退清单（**本轮未执行**，留给一次性设备窗）

完整命令见 `patches-userland/phoc-touch-swipe-20261213/README.md` §3。要点：

1. **先记基线**：`sha256sum /usr/bin/phoc`、`dpkg -l phoc`、`sh scripts/phoc-install.sh --check`
   （回退基座 = `.dpkg-dist` 里的发行版原件，其 sha 必须留下）。
2. **部署**：`scp` aarch64 件 → 校验 `7f0bc336…c66603` → `sh scripts/phoc-install.sh --install /tmp/phoc-r93`
   （内部做 `dpkg-divert --package elden-phoc-override --divert /usr/bin/phoc.dpkg-dist --rename` ＋
   `apt-mark hold phoc` ＋ 写临时名再 `mv -f` 绕开「运行中二进制不可原地覆盖」）。
3. **本补丁专属行为判据**（`phoc-install.sh` 的标记表还没登记本补丁，见具名缺口）：
   `grep -ac 'PhocGestureTouchSwipe' /usr/bin/phoc` 期望 `3`（上游件 = 0）。
4. **设备窗**：`systemctl restart greetd` **一次**（掉当前会话，所有应用重启）→ `is-active greetd`=active、
   `pgrep -c phoc`=1。**这就是唯一需要的设备窗**。
5. **回退**（决策点：手势不出图 / D13 侧滑回归 / 会话不稳）：
   `sh scripts/phoc-install.sh --uninstall`（撤 divert + hold，恢复 `.dpkg-dist`）→ `systemctl restart greetd`
   → `dpkg -V phoc` 无输出 ＋ 与第 1 步基线 sha 比对。
   `.dpkg-dist` 被污染时从 `dpkg-deb -x /var/cache/apt/archives/phoc_*.deb` 重解（`PITFALLS #654` 第二坑）。
6. **`PITFALLS #654` 依据**：只 `install` 不够（2026-11-13 实录：apt 静默换回 0.59~rc1 原件，
   syncobj 全局与 OSK 补丁同时消失而 `greetd` 一切正常、零报错）⇒ divert + hold 两层缺一不可。

### 具名缺口（本轮白名单不覆盖，未改）

`scripts/phoc-install.sh` 的行为判据标记表只有 `linux_drm_syncobj` 与 `phoc-gesture-edge-swipe`；
**本补丁标记未登记** ⇒ 部署后 `--check` 不会因缺本补丁而报警。已写进 README §5，留给主会话安排。

---

## §4 未做 / 未证实

| 项 | 状态 | 原因 |
|---|---|---|
| 部署到设备（divert + hold + 重启 greetd） | **未做** | 本轮零设备动作；需一次性设备窗（一次 `restart greetd`） |
| C7 真手指：三指从顶部下滑 → 出图 + 通知 | **未证实** | `PITFALLS #760`/`#755`：注入触摸**验不了** phoc 手势，只能真手指 |
| C8 阴性对照：单指/双指下滑零变化；单指侧滑仍只关窗（D13 零回归） | **未证实** | 同上（真手指） |
| `START_BAND_FRACTION`（上 25% vs 提案的「任意位置」）手感裁决 | **未证实** | 只能设备窗真手指判；改一个常量即可 |
| x86_64 件作为**运行**产物 | **不适用** | `-Dxwayland=disabled` 是本机缺 `xcb-res`/`xcb-renderutil` 的环境妥协；x86_64 只作「编译通过」证据，真机用 aarch64 件 |
| `-fanalyzer` 告警（`offsets[i++]` NULL 解引用） | **非本轮** | aarch64 日志尾部的这段是分析器对**既有** `layer-shell*.c` 的告警，非 error，且不在本补丁改动面内 |
| 上游化（`protocols/phosh-private.xml` 加 event，提案 §3.2 方案 C） | **未做** | 不在本轮判据内（T132 §P3） |

---

## 指针

- 补丁 + README：`patches-userland/phoc-touch-swipe-20261213/`
- 构建日志与产物：`out/phoc-touch-swipe/{x86_64.log,aarch64.log,build-x86_64/}`
- 规格：`reports/touch-feature-proposal-r91-20261213.md` §3.2；条目：`TASKS/next/T132.md` §P2
- 前人坑：`PITFALLS #654`（divert+hold）、`#906`（手势必须分输入类型）、`#760`/`#755`（注入验不了手势）


## §4 r94 上机（2026-12-13 20:0x–20:1x 设备窗）：**部署成功但会话起不来，已回滚**

- 部署：`scp` aarch64 件（sha `7f0bc336…c66603`）→ `sh scripts/phoc-install.sh --install`（divert 在位 + hold + 三个补丁标记齐）。
- 失败：`restart greetd` 后两次尝试都 `greeter exited without creating a session` / `start-limit-hit`；phoc 走到 `Enabling shell mode` 后**静默退出**，
  phosh 侧 `Error 32 (断开的管道) dispatching to Wayland display`。
- **根因（dmesg 实读）**：`msm_dpu ae01000.display-controller: [drm:recover_worker] *ERROR* 44050000: offending task: phoc (/usr/bin/phoc …)`
  ⇒ 新的 phoc 触发 **DPU 恢复（Q28 同族）**。基座差异：本次件建在 `phoc-059-rebase`（HEAD `0edc953`），
  而在役可用件（sha `acfd3d9e…`，839656 B）来自 `phoc-pointer-drag-r77`（HEAD `28370f6`）。
- **回滚**：`install -m0755 /root/phoc-current-r94 /usr/bin/phoc`（= `acfd3d9e…`）+ `systemctl restart greetd` ⇒ 会话恢复（实测）。
  崩溃现场与旧/新件都在盘：`/root/phoc-current-r94`（在役）、`/root/phoc-dist-orig-r94`（发行版原件，sha `0f2b6bd8…`）、`/tmp/phoc`（新手势件）。
- **下一动作**：把 4 文件补丁 rebase 到 **`phoc-pointer-drag-r77`（28370f6）** 再编再上机；若仍复现 DPU 恢复 ⇒ 判为补丁触发，
  改走 lisgd 3 指过渡或先查 DPU 恢复的触发条件。

---

## §5 r95：rebase 到**在役基座** + 抓到一件「件环境未对齐」（2026-12-13 20:3x–20:5x，零设备写）

### 5.1 为什么要 rebase

r94 的件建在 `phoc-059-rebase`（`0edc953`），在役可用件来自 `phoc-pointer-drag-r77`（`28370f6` + t125）⇒ 基座差 2 个提交 + 1 个补丁。

### 5.2 基座可复现（先证在役件的源状态）

```
git -C ~/elden-cache/wt/phoc-pointer-drag-r77 worktree add --detach /tmp/phoc-r95-base 28370f6
cd /tmp/phoc-r95-base && git apply patches-userland/phoc-pointer-drag-20261211/0001-cursor-feed-relative-pointer-motion-to-gestures.patch
sha256sum src/cursor.c
34b6a076b459b011cdc318cf3251259a8f3e0e8fc2c19e8429438f4f3f72e5a0  src/cursor.c
diff -q src/cursor.c ~/elden-cache/wt/phoc-pointer-drag-r77/src/cursor.c   # 空 ⇒ 逐字节相等
```

⇒ 在役 `acfd3d9e…`（839 656 B）的源码状态 = `28370f6` + t125，可重建。

### 5.3 补丁 rebase

`git apply` 直接 rc=0（无冲突；`cursor.c` 两处上下文偏移 +53 行）。产物补丁 = `patches-userland/phoc-touch-swipe-20261213/0001-on-inservice-base-28370f6-t125.patch`
（4 文件 **640+/10−**，sha256 `0abc0207…31c8`）；`gesture-touch-swipe.{c,h}` 与 `src/meson.build` 与 r93 补丁逐字节相同。两代补丁并存，别删旧的。

### 5.4 构建（aarch64 sid chroot，配方同 §2.2）

| 轮次 | 日志 | 产物 | 读数 |
|---|---|---|---|
| r95a（默认 `buildtype=debug`） | `out/phoc-touch-swipe/aarch64-r95.log` | `/opt/elden/arm64-sid/build-r95-touch-swipe/build/src/phoc`（3 459 056 B） | `RESULT: PASS` / `CHROOT_RC=0`（`[715/715]`） |
| **r95b（`-Dbuildtype=release`，对齐在役件形态）** | `out/phoc-touch-swipe/aarch64-r95b-release.log` | `/opt/elden/arm64-sid/build-r95b-touch-swipe-release/build/src/phoc`（842 664 B，在役件 839 656 B） | `RESULT: PASS` / `CHROOT_RC=0` |

**符号级硬判据**（不看日志自报；r95b）：`nm | grep -c phoc_gesture_touch_swipe_new` = 1、`grep -ac PhocGestureTouchSwipe` = 2
（debug 构建 3 = 多出的 `glib_autoptr_*` 串，release 只留 GType 名 + `_private_offset` ⇒ 判据取 **≥2**，`phoc-install.sh` 只测存在性）、
`grep -ac 'org/gnome/Shell/Screenshot'` = 1、`file` = `ELF 64-bit LSB pie executable, ARM aarch64`、无 `.debug_info`。

### 5.5 ★抓到：r94 上机件的 `RUNPATH` 是**构建树路径**（PITFALLS #923）

| 件 | RUNPATH | 运行时实际加载的 libwlroots |
|---|---|---|
| 在役 `acfd3d9e…` | `$ORIGIN:/opt/elden-phoc-059` | `/opt/elden-phoc-059/libwlroots-0.20.so`（1 737 056 B、sha `49eaa821…`、未 strip、含 vulkan 符号） |
| **r94 上机件 `7f0bc336…`** | `$ORIGIN/../subprojects/wlroots-0.20.x` | 构建树路径在 `/usr/bin` 下不存在 ⇒ 回落 `/usr/lib/aarch64-linux-gnu/libwlroots-0.20.so`（1 448 136 B、sha `0dd5d741…`、发行版 strip 件） |
| r95a/r95b 出件（已 patchelf） | `$ORIGIN:/opt/elden-phoc-059` | 与在役件同一条解析路径 |

- 两份 wlroots 的导出符号：`nm -D --defined-only` 843 行，`diff` 只有 7 行（全是 `wlr_*_vk*` vulkan 符号，`/opt` 多）⇒ 不是 ABI 破坏；
  但 **wlroots 就是 DRM/modeset 层**，换实现足以构成 `msm_dpu recover_worker` 的另一嫌疑。
- ⇒ **r94 那句「补丁触发 DPU 恢复」降级为未证实**；r95 件已把这条变量对齐。
- 设备上没有 `patchelf`（只有 `objdump`/`readelf`）⇒ 必须在**主机侧**打完再 scp；`scripts/phoc-install.sh --check`
  自 r95 起打印 `rpath:` 行，缺 `/opt/elden-phoc-059` 时报 `*** 不含 … ***`。

### 5.6 r95 出件与下一步

| 项 | 值 |
|---|---|
| **待上机件** | `out/phoc-touch-swipe/r95/phoc-r95b-gesture`：**842 664 B、sha256 `591b8d1b78747d7a115251980939ebdf885262b9d6e750ee1868a7051e7c34a1`**、RUNPATH `$ORIGIN:/opt/elden-phoc-059` |
| 对照件 | `out/phoc-touch-swipe/r95/phoc-inservice-acfd3d9e`（在役副本）、`phoc-r95-gesture`（r95a debug 件，sha `02048181…`，不上机）、`libwlroots-opt.so`（`/opt` 那份，供对账） |
| 回滚基座 | `/root/phoc-current-r94`（= 在役 `acfd3d9e…`）、`/root/phoc-dist-orig-r94`（发行版 `0f2b6bd8…`） |
| 上机窗口（**未执行**） | ① 先整机重启修音频（`PITFALLS #922`；当前 `check-doctor` `FAIL=2` = audio-speaker/audio-mic）② `scp` 件 + `scp scripts/phoc-install.sh`（设备上的 `/root/phoc-install.sh` 是旧拷贝，divert 判据会误报缺失）③ `--install` ④ `systemctl stop greetd` → 等 8–10 s（`loginctl list-sessions` 无 1001 会话）→ `start`（**一次**，别让 systemd restart 循环撞 DPU/音频）⑤ 验会话 + `--check` 的 `rpath:` 与 `PhocGestureTouchSwipe` 两行 |
| 判据（需真手指） | C7 三指下滑出图且页面不滚动；C8 单/双指下滑零变化、单指侧滑仍只关窗（D13 零回归） |

### 5.7 上机结果（2026-12-13 20:48–20:49 设备窗）：**会话起来了，零 DPU 恢复**

- 前置：用户 20:35 已整机重启 ⇒ 音频两条门转绿（`wpctl` Sinks = `内置音频 Speaker playback`、Sources = `Internal analog microphone (WCD939x AMIC1)`；`check-doctor` rc=0）。
- 部署：`scp` 件 + **`scp scripts/phoc-install.sh`**（设备上旧的 `/root/phoc-install.sh` 会把 divert 误报缺失）⇒ `--install` ⇒ `/usr/bin/phoc` = **`591b8d1b…`**（842 664 B），
  `ldd` = `libwlroots-0.20.so => /opt/elden-phoc-059/libwlroots-0.20.so`（**RUNPATH 生效**），`grep -ac PhocGestureTouchSwipe` = 2，`dpkg -V phoc` 空。
- 会话窗（**一次**）：`systemctl stop greetd` → 等 20 s（`1001 seat0` 会话消失；`1001 manager` 会话是 user manager、不算）→ `start`。
- 读数：`greetd` active；**`pgrep -c -x phoc` = 1、`pgrep -c -x phosh` = 1**；`journalctl` 有 `phoc[26595]: Enabling shell mode`（20:49:16）；
  **dmesg 零 `recover_worker`/`offending task: phoc`**；音频仍绿（重启 greetd 没再弄坏 codec）。
- `[backend/drm/atomic.c:82] connector DSI-1: Atomic commit failed: Device or resource busy` 确实刷了一批（341 条），但**旧在役件会话里也有 299 条**（20:34–20:44）
  ⇒ 存量启动瞬态，不是本件引入；最后一条止于 20:49:19（会话起完后不再刷）。
- ⇒ **r94 的 DPU 崩溃无法再归因给手势补丁**；剩下的变量 = wlroots 来源（#923）+ 基座（28370f6 vs 0edc953）。
- **仍待真手指**：C7（三指从顶部下滑出图且页面不滚动）、C8（单/双指下滑零变化、单指侧滑仍只关窗）。
  回滚命令：`install -m0755 /root/phoc-current-r94 /usr/bin/phoc` + `systemctl stop greetd` → 等 → `start greetd`。

### 5.8 真手指首测（2026-12-13 21:21）：**手势识别成功，但（a）不出图（b）连划后会话重启**

用户原话：「三指下滑没反应，划多了反而 phosh 重启」。journal 读数（`phoc[26595]`）：

```
21:21:01 / :07 / :11 / :18 / :19 / :19 / :20  Screenshot request was refused by phosh   (×7)
21:21:20  phosh[26711]: Error reading events from display: 连接被对方重置
21:21:20  seatd: Client disconnected → greetd: session closed（phoc 先死，phosh 后感知）
```

⇒ **① 手势路径本身是通的**（每次都触发了截图请求）；两个问题：

1. **`filename=""` 在 phosh 里 = 剪贴板模式，不是「自动文件名」**（phosh `src/screenshot-manager.c:1101,1129`：
   `self->frames->filename = build_dbus_filename (arg_filename)`，
   `self->frames->copy_to_clipboard = !self->frames->filename`）⇒ 即使成功也**一个文件都不写**。
   实测（设备上 `gdbus call … Screenshot false false ""`）= `(true, '')` 且 `~/图片/Screenshots/` 无新文件；
   而传具体路径 = `(true, '/tmp/…png')` 且文件落地。
2. **连划会被拒**：`phosh_screenshot_manager_do_screenshot()` 在 `self->frames != NULL`（已有一次在途）时直接 `return FALSE`
   ⇒ 连划就是「拒绝 + 浪费一次手势」，而不是排队。我们原先每次手势都无节流地发请求。
3. **会话死亡**：phoc 在 21:21:20 先退出（无 dmesg `segfault`/`OOPS`、`core_pattern=core` 且当时未开 core dump）
   ⇒ **根因未定**；重启后单次 swipe 不再致死。本轮已把 core dump 打开（`core_pattern=/var/lib/coredump/core.%e.%p.%t`
   + greetd `LimitCORE=infinity` drop-in），下次复现可直接拿 backtrace。

### 5.9 r95c 修正件（离线出件中）

| 改什么 | 为什么 |
|---|---|
| 传**真文件名** `…/Screenshot from %Y-%m-%d %H:%M:%S.png`（冲突自动加 `(n)`，目录取 `XDG_PICTURES_DIR`） | 空串在 phosh 里是剪贴板模式，不落盘 |
| **一次只允许一个截图请求在途**（`s_screenshot_in_flight`，完成/失败都清） | phosh 在途时直接拒，连划只会刷 `refused` |
| `point->surface` **NULL 守卫** | `send_touch_cancel()` 不检查 surface，避免拿 NULL 进去 |
| 日志打全回复 `(success, target)` | 才能区分「拒绝」与「真写了文件」 |
