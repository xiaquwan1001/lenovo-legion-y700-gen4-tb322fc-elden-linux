# T118(4b)「隐藏 OSK 键盘区、只保留候选栏」· 第七十二轮 lane I（重派）· 2026-12-10

> 源码树 `~/elden-cache/wt/stevia-rebase-20261202`（v0.59.0 `810aba7` + 已暂存补丁集 01–13 + 工作树 T116/T117 两件）。
> 定因 = `reports/ux-ime-line-r72-20261210.md` §②4b，本轮**逐行重核**，行号以本文件为准。
> **只出件 + 构建 + 自检，未部署**；零外发（未投上游、未动 remote）；仓内只写
> `patches-userland/stevia-T118-candidate-only-r72/`、`out/stevia-T118-candidate-only-r72/`、本文件；**未碰 `TASKS/`**。

## 0. 四个数字

| 项 | 值 |
|---|---|
| 补丁行数 | **2 枚 / 54 增 1 删**（16 号 schema = 12+/0−，17 号 C = 42+/1−） |
| 构建 rc | **0**（`ninja -j12` 4/4，槽位授予值 12；唯一警告是存量） |
| 新增 setting 数 | **1**（`mobi.phosh.osk candidate-bar-only`，`b`，**默认 `false`**） |
| 需上机判据条数 | **5**（§5） |

产物 `out/stevia-T118-candidate-only-r72/phosh-osk-stevia` =
`db19015f7bf8822ad6f66db85c883f7da85f9296fc0c6f419164f7c62c013279`，**2279576 B**，aarch64 pie（非 stripped）。
基线（T116/T117 件）= `733828df…`，2278216 B ⇒ 本件 +1360 B。

## 1. setting 名与理由

```xml
<key name="candidate-bar-only" type='b'>
  <default>false</default>
  <summary>Only show the completion bar instead of the whole keyboard</summary>
  …
</key>
```

**为什么叫 `candidate-bar-only`（而不是 `hide-keyboard` / `mini` / `osk-height`）**：
1. **默认值方向**：`false` 就是「键盘照常显示」= 现行为，与 schema 里现有 `ignore-*` 三条同一方向（缺省即不干预）。
   若叫 `show-keyboard`（默认 `true`）则默认值是「开」，与同 schema 其余键的「缺省不干预」口径相反，且 `false` 时要表达「隐藏键盘」的多义性更大。
2. **名字描述结果而不是机制**：用户看到的是「只剩候选栏」，不是「deck 被隐藏」（deck 是实现细节）；也避开 `hide`（用户可能理解为整块 OSK 消失，而本键恰好**不**收起表面）。
3. **不与既有键撞语义**：`org.gnome.desktop.a11y.applications screen-keyboard-enabled`（已在 `pos-input-surface.c:2592` 绑定）管「整块屏幕键盘开/关」，本键管「键盘本体 vs 候选条」，两者正交；叫 `keyboard-enabled` 会撞。
4. **不用高度类键**（`mini-height` 之类）：高度是**派生量**（= 候选条自身高度，随字号/缩放变），做成像素键就要再维护一套默认/缩放口径，且与 `scaling` 标志打架。布尔键只表达「要不要键盘本体」，高度交给 GTK 的 preferred size。

## 2. 改动（17 号补丁，6 个 hunk）

### 2.1 隐藏 `deck`

```c
static void
pos_input_surface_set_candidate_bar_only (PosInputSurface *self, gboolean candidate_bar_only)
{
  if (self->candidate_bar_only == candidate_bar_only)
    return;

  self->candidate_bar_only = candidate_bar_only;
  g_debug ("Candidate bar only: %d", candidate_bar_only);

  gtk_widget_set_visible (GTK_WIDGET (self->deck), !candidate_bar_only);
}
```
（`src/pos-input-surface.c:1445-1454`；`deck` = `HdyDeck`，内含 terminal/emoji/keypad，`src/ui/input-surface.ui:32`）
`gtk_widget_set_visible()` 会自动 `queue_resize` ⇒ 立刻进 `check_resize`，无需额外调用。
`PosCompletionBar`（`input-surface.ui:17-21`，可见性绑 `completer-active`）与 deck 是兄弟，**代码一行不用改**——候选条本来就与键盘可见性无关。

### 2.2 高度：不再用键盘 `min-height` 当地板

`check_resize` 原来唯一的高度来源是 `min.height = MAX (min.height, self->min_height)`（`self->min_height` = size-manager 算的**键盘**目标高，经 `pos-app.c:339` 绑进来）。改成：

```c
/* The keyboard's minimum height doesn't apply when only the completion bar is shown:
   the surface then shrinks to the bar's own height so it doesn't cover other content */
static int
surface_height (int preferred, guint min_height, gboolean candidate_bar_only)
{
  if (candidate_bar_only)
    return preferred;

  return MAX (preferred, (int) min_height);
}
```
调用点 `:2004`。`preferred` = `gtk_widget_get_preferred_size()` 的结果（deck 隐藏后 = 候选条 + clamp 的 margin）。

**exclusive-zone 不用单独改**：`check_resize` 紧跟着 `phosh_layer_surface_set_exclusive_zone (…, min.height)`（`:2011`），`pos_input_surface_move()` 的 unfold/fold 两条（`:1266`/`:1269`）也都读 `configured-height` ⇒ 三者自动跟着新高度走。这正是定因里「exclusive-zone 跟 `height` 走」那条的用法，没有新增语义。
另加一行 `g_debug ("Surface height: %d", min.height)` 在「高度发生变化」分支（`:2007`）—— 只为上机取证（§5 第 3 条），不进逻辑。

### 2.3 接 GSettings

`on_candidate_bar_only_changed()`（`:2431`）+ `_init` 里 `changed::candidate-bar-only` 连接与一次初值同步（`:2603-2606`，紧跟 `completion-mode` 那对，写法照抄）。
**手动开关**：不接 `PosHwTracker`（`ignore-hw-keyboards` 所在那套自动判定），不接 IM hint —— 与任务书第 2 条一致：本机先给确定性行为，自动判定的触发条件留待用户实测后再议（理由见 §6.2）。

## 3. 自检

### 3.1 `gsettings` 新键可读写（离线，keyfile 后端）

```console
$ cp data/mobi.phosh.osk.gschema.xml <mkenums 生成的>mobi.phosh.osk.enums.xml → out/…/schema/
$ glib-compile-schemas --strict out/stevia-T118-candidate-only-r72/schema
COMPILE_STRICT_OK
$ GSETTINGS_SCHEMA_DIR=out/…/schema GSETTINGS_BACKEND=keyfile XDG_CONFIG_HOME=/tmp/t118-gs/config gsettings …
mobi.phosh.osk 键表 = candidate-bar-only completion-mode ignore-activation ignore-hw-keyboards
                     osk-features scaling schema-migration          # 6 → 7，正好 +1
default false → set true → get true → set false → get false          # 双向可写
writable = true ；range/type = `type b`
```
（宿主没装本仓 schema 的正式副本，所以用 keyfile 后端 + 临时 `XDG_CONFIG_HOME`，不碰设备/不碰用户 dconf。）

### 3.2 「deck 隐藏时 height = 候选条高」——代码级可验的那一段，已在宿主跑通

把源码里的 `surface_height()` **原样抽出来**（`out/…/extract.sh` 直接从源树 awk 取，`diff` 证明与测试件里的那份 `VERBATIM-IDENTICAL`），宿主 x86_64 + glib 编译：

```console
$ out/stevia-T118-candidate-only-r72/t118-height-logic-test-x86_64
off key shown, pref<min                  expect=  504 got=  504 OK
off key shown, pref==min                 expect=  504 got=  504 OK
off key shown, pref>min (taller row)     expect=  620 got=  620 OK
off key shown, min=0 (no size mgr)       expect=   48 got=   48 OK
on bar only, pref<<min                   expect=   48 got=   48 OK
on bar only, pref==min                   expect=  504 got=  504 OK
on bar only, no candidates (pref=0)      expect=    0 got=    0 OK
on bar only, min=0                       expect=   48 got=   48 OK
FAILURES=0        (rc=0)
```
**这条覆盖的是「高度规则」变量**（`off` 四例 = 现行为不回归；`on` 四例 = 键盘地板被摘掉，包含「没有候选 ⇒ 高度 0」这个边界）。
**覆盖不到的是 GTK 真实 preferred-size 与 layer-surface 的 configure 交互**（要 Wayland 会话）⇒ 见 §5。

### 3.3 为什么 3 条判据里 2 条只能上机

- 「deck 真的不画了」「surface 真的只有候选条那么高」发生在 `HdyDeck` 布局 + `zwlr_layer_surface_v1.configure` 之后，宿主没有 phoc/合成器；用 Xvfb 也拿不到 layer-shell。
- 逻辑自检能证明的是**输入→高度**的算术，不能证明 GL 输出与合成器的 exclusive-zone 应用 ⇒ 这两件必须真机，判据写在 §5（可一眼判 + 可 `journalctl` 取证）。

## 4. 与 T116/T117 的 diff 重叠度 = 0

| 判据 | 结果 |
|---|---|
| 17 号补丁里 `completion_wants_trailing_space` / `completer_only_fills_completion_bar` 出现次数 | **0 / 0**（`grep -c`） |
| 改动符号集 | 本轮 = {`candidate_bar_only` 字段, `pos_input_surface_set_candidate_bar_only`, `surface_height`, `check_resize` 的高度一行 + `g_debug`, `on_candidate_bar_only_changed`, `_init` 两行};  T116/T117 = {`completion_wants_trailing_space`, `on_completion_selected` 的分支, `completer_composes_by_itself`, `completer_only_fills_completion_bar`, `is_completer_active` 的门控} ⇒ **交集 = ∅** |
| 改动行区间交集（新文件坐标） | 本轮 hunk 新侧 = `{(134,141),(1442,1460),(1977,1994),(2001,2007),(2427,2441),(2599,2608)}`；14/15 新侧 = `{(471,498),(507,516),(2710,2733),(2746,2754)}` ⇒ **交集 0 行**（最小间距 ≈ 333 行） |
| round-trip | 16+17 按序 apply 到「T116/T117 之后」的树 → 与工作树**逐字节相同**（`ROUNDTRIP-IDENTICAL`） |

## 5. 需上机判据（5 条，逐条一眼可判）

前置：`gsettings set mobi.phosh.osk candidate-bar-only true|false`（本件未部署，需先按 §7 装件）。

| # | 判据 | 怎么判 | 期望 |
|---|---|---|---|
| 1 | **默认=现行为**（回归） | `gsettings get mobi.phosh.osk candidate-bar-only`；插/拔外接键盘、点输入框 | `false`；键盘完整显示，键高/布局/候选条与 T116/T117 件一致 |
| 2 | **deck 隐藏** | 置 `true` 后点输入框 | 屏底**只剩一条候选条**，键位区（9 行键）**不出现**；`journalctl --user -u mobi.phosh.OSK \| grep -c "Candidate bar only: 1"` ≥ 1（证明设置真的进了进程） |
| 3 | **height = 候选条高** | 打 `nihao` 出候选时：`journalctl --user -u mobi.phosh.OSK -o cat \| grep "Surface height"` 与同会话 `grep "Target OSK height"` 比 | `Surface height` ≈ 候选条高（约 40–60 px 量级，随缩放），**远小于** `Target OSK height`（现行为 ≈ 500 量级）；两值不再相等 |
| 4 | **exclusive-zone 归到候选条**（不挡下方内容） | ①目视：候选条与屏底之间无黑/空条，候选条下方就是应用内容；②点一下「原来键盘盖住的那块区域」里的按钮 | ②该按钮收到点击（说明该区域不再被 surface 的 exclusive-zone 顶走） |
| 5 | **运行时切换不残留** | 表面可见时来回 `gsettings set … true/false` 两次（不重启服务） | 每次切换键盘区出现/消失、候选条不闪、无 `Surface height` 抖动循环（`journalctl` 里该行条数 ≤ 切换次数×2），无 `Journal` 报错 |

补充判据（可选、更硬）：在终端里聚焦输入区并让 OSK 处于候选条模式，`tput lines`（或 `stty size`）应等于「无 OSK 时」的行数；
若 exclusive-zone 仍是键盘高，行数会少 10 行左右。

## 6. 边界与风险（写清，未做的不含糊）

### 6.1 本补丁**只**处理 deck；两处相邻面故意不动

- **`shortcuts_bar`**（`input-surface.ui:24-29`，deck 的兄弟）：它只在 **terminal 布局 + 有快捷键**时可见（`pos_input_surface_toggle_shortcuts_bar()`，`:422`）。
  候选条模式下若当前是 terminal 布局，它会与候选条并排出现 ⇒ 高度 = 候选条 + 快捷键条（仍远小于键盘）。这是有意的：它是给外接键盘用的修饰键条，不属于「键盘本体」。
- **IM 取消激活时整张表面收起**（定因 §②4b 提的第二件缺口）：本轮未做。候选条模式下没打字时表面会随 IM 收/展照旧；`surface_visible` 语义未改，少一层状态。

### 6.2 为什么不接自动判定（任务书第 2 条要求的可行性说明）

要自动，唯一现成信号是 `PosHwTracker`（`src/pos-hw-tracker.c`，`ignore-hw-keyboards` 用）——但它回答的是「需不需要弹 OSK」，
**不回答**「有外接键盘时用户还想不想要候选条」；而 4a（外接键盘的键进不了 IM，stevia #120）**尚未解决** ⇒ 现在「外接键盘 + 候选条」这个组合本身拿不到中文候选（键不进 pipe 补全器）。
所以「有硬件键盘就自动只留候选条」在今天等于「把中文候选一起关掉」。结论：**手动开关**是当前唯一不产生反效果的选择；
自动判定的触发条件应等 #120 落地后再定（那时信号 = `zwp_input_method_keyboard_grab_v2` 真的拿到键 + hw keyboard present）。

### 6.3 残留风险

1. **高度 0 的表面**：无候选时 preferred height = 0 ⇒ `phosh_layer_surface_set_size(-1, 0)`。wlr-layer-shell 里 `0` = 「让客户端自己定」，
   但 phoc 0.59 的实际行为未实测 ⇒ §5 第 5 条要顺带看「没打字时表面是否安静（无尺寸抖动、无残留黑条）」。
2. **`bottom-dead-zone` 缩放标志**：若用户把 `mobi.phosh.osk scaling` 加上 `bottom-dead-zone`，`dead-zone` 会经 `.ui` 的 `margin-bottom` 绑定
   加到候选条下面 ⇒ 候选条会被抬高 `dead-zone` px、exclusive-zone 也多那一截（视觉上候选条下方空一条）。
   **设备现值不含该 flag**（默认 `['auto-portrait','auto-landscape']`，`pos-size-manager.c:80-125` 里只有该 flag 才给 dead-zone 赋值（`set_dead_zone` 唯一赋值点））⇒ 默认 0，本轮不处理；
   要彻底处理就需把 `.ui` 那条绑定改成派生属性（多一处改动），留作后续。
3. **keypad/emoji 不可达**：deck 隐藏后 special layout 无处显示（外接键盘场景可接受）。

## 7. 部署方式（本轮**未执行**，留档）

```sh
ssh root@192.168.7.1 'sha256sum /usr/bin/phosh-osk-stevia'      # 现应为 T116/T117 件 733828df…
scripts/device-ctl put out/stevia-T118-candidate-only-r72/phosh-osk-stevia /tmp/stevia-r72b --mode 755
ssh root@192.168.7.1 'cp -a /usr/bin/phosh-osk-stevia /usr/bin/phosh-osk-stevia.r72b-bak &&
  install -m 0755 /tmp/stevia-r72b /usr/bin/phosh-osk-stevia &&
  systemctl --machine=xuqianhui1001@.host --user restart mobi.phosh.OSK.service'
```
⚠ 装件后再装 **schema** 才会出现新键（divert 面在 `phosh-osk-stevia` 二进制上，schema 是 `mobi.phosh.osk.gschema.xml`，属 `phosh-osk-stevia` 包 + `glib-compile-schemas`）：
```sh
scripts/device-ctl put <schema> /tmp/… && ssh root@… 'install -m 644 /tmp/mobi.phosh.osk.gschema.xml /usr/share/glib-2.0/schemas/ &&
  glib-compile-schemas /usr/share/glib-2.0/schemas/ && gsettings list-keys mobi.phosh.osk | grep -c candidate-bar-only'
```
回滚 = `install -m 0755 /usr/bin/phosh-osk-stevia.r72b-bak /usr/bin/phosh-osk-stevia` + 重启服务（schema 多一个未用键无害，也可一并回滚）。

## 8. 外部动作（非本 lane 所为，记账用）

本轮**没有** `git add`/`git commit`。开工时 `src/pos-input-surface.c` 已有 T116/T117 的未提交改动（沿用，未动）。
10:37 左右另有 lane/hook 把本目录两枚 `.patch` 扫进了 commit `b0732abe93`（`git show --stat` 可见 `17-0016-…patch | 9 +++---`），
盘上文件与该 commit 内容一致（`git show HEAD:<path> | diff -` = 相同）；`README.md` 与本报告仍是 untracked。
—— 不影响本轮结论（补丁内容在盘上可复核），但「本轮写面谁入库」的归属需主代理在轮收尾时确认。
