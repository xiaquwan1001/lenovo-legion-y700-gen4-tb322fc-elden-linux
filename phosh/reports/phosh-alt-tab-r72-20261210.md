# phosh T115 二阶：Alt+Tab 展开概览不再聚焦搜索框（第七十二轮 lane K，2026-12-10）

> 范围：**只改 phosh**（不动 T114 的 phoc 补丁、不动 stevia、零外发、未改 `TASKS/`、未动 remote）。
> 补丁 = `patches-userland/phosh-T115-alt-tab-r72/0001-home-focus-app-switcher-not-app-search.patch`（+`README.md`）。
> 产物 = `out/phosh-T115-alt-tab-r72/{phosh,meta.txt,SHA256SUMS,build.log,setup.log}`。
> 设备 = `root@192.168.7.1`（TB322FC / elden），全程 `scripts/device-lock.sh`。

## 0 一句话结论

`focus_app_search` 这个「展开后落焦点」标志只由**键位动作**置位（手势/点击从不置位 ⇒ 键盘路本来就已与手势路分开），
所以不需要新增 GAction / 新 keybinding / 新 schema key：只把键盘路展开后的落焦点从「应用搜索入口」改成
**当前活动窗口那张概览页**（无窗口时才回落到搜索入口）。补丁 **+41−6（3 文件）**、构建 **718/718 rc=0**、
已部署（旧件备份 + sha 计过）、四条部署后自检 **4/4 PASS**；真机人肉验收因**外接键盘不在线**（`Bus=0003` 键盘 0 个）待用户插键。

## 1 改了什么（逐行 + 触发路选择理由）

基线 = `~/elden-cache/build/sync-phosh-20261129`（phosh `0.59.0`，`rel-0.59.0` @ `d587ead`；树里原有 2 个 M =
`src/monitor-manager.c`、`src/rotation-manager.c`，属 reclaim 0001/0002 + report-supported-scale，**本补丁不含**）。

| 文件 | 改动 |
|---|---|
| `src/overview.c` | 新增 `phosh_overview_focus_active_activity()`（+30）：把焦点给 `priv->activity`（= 当前被激活 toplevel 的 `PhoshActivity`，即概览里那张窗口页），无活动 toplevel 返回 `FALSE`。焦点落上后 `on_activity_has_focus_changed()`（`overview.c:446-456`）自己会把 carousel 滚到该页。 |
| `src/overview.h` | 导出该函数（+1）。 |
| `src/home.c` | 字段 `focus_app_search` → `focus_app_switcher`；`toggle_application_view_action()` 展开时置位；`on_drag_state_changed()` 的 `UNFOLDED` 分支先 `phosh_overview_focus_active_activity()`，**仅当它返回 FALSE** 才 `phosh_overview_focus_app_search()`（+16−6）。 |

```c
/* home.c: UNFOLDED */
    if (self->focus_app_switcher) {
      /* Prefer the window switcher over the search entry: focusing the latter
       * unfolds the OSK which defeats switching windows from the keyboard.
       * Only fall back to it when there's nothing to switch to (type-to-search). */
      if (!phosh_overview_focus_active_activity (self->overview))
        phosh_overview_focus_app_search (self->overview);
      self->focus_app_switcher = FALSE;
    }
```

**触发路选择的取证与理由**（任务书列的三条路逐条核过）：

1. **「键盘路 / 手势路本来就已经分开」** —— 这是本轮最关键的取证结果：
   `focus_app_search` 全树只有 3 处（`home.c:72` 声明、`:533` 置位、`:634` 消费），**唯一置位点在
   `toggle_application_view_action()`**，而它是 GAction 回调 ⇒ 只有键位触发。手势/点击走
   `PhoshDragSurface` 的 drag-state，从不置位该标志。⇒ 只需改「键盘路展开后落哪」，不需要新机制。
2. **新增 GAction + 新 keybinding：`org.gnome.shell.keybindings` 加不了 key** ——
   该 schema 归 gsettings-desktop-schemas；同一个 schema id 出现在两个文件里 `glib-compile-schemas` 直接报重复定义。
   现查该 schema 34 个 key 里没有语义对应「应用切换器」的空位（`switch-to-application-N` /
   `open-new-window-application-N` / `toggle-quick-settings` / `shift-overview-up|down` 都被占着，
   见 §6 的 `gsettings list-keys` 读数）。加到 phosh 自己的 `mobi.phosh.shell` **技术上可行**，但要把
   `phosh-common`（schemas）拖进部署面 + 版号 bump ⇒ 对「只换一个二进制」的严闸部署是净增风险，收益为零（理由 1）。
3. **GAction parameter/detail：机制上不成立** —— phosh 的键位机制里 **action 名就是 accelerator 字符串**
   （`src/util.h:40-50` `PHOSH_UTIL_BUILD_KEYBINDING`：`GActionEntry _entry = { .name = _bindings[i], ... }`），
   经 `g_action_map_add_action_entries()` 注册时**没有参数类型**；且 phoc 侧对同一 accelerator 的第二次订阅会
   直接拒（`phoc:src/phosh-private.c:248-254` `ALREADY_SUBSCRIBED`）⇒ 拆分只能靠「不同的键」。本轮不需要拆。
4. **保守路线**（取消 `focus_app_search`，任务书 ③）**采纳并补掉了它的损失**：任务书担心「手势路会损失展开后直接打字搜索」，
   两处取证说明损失很小 / 已规避：
   - 手势/点击路**本来就不聚焦搜索**（理由 1），损失不存在；
   - `Super+a` 在「有窗口」时现在落到窗口页，但 **type-ahead 仍在**：`home.c:476-500`
     `window_key_press_event_cb()` 的 `default:` 分支对任何可打印键调
     `phosh_overview_handle_search()` → `gtk_search_entry_handle_event()` 会把焦点抓进搜索框并吞下该字符
     ⇒ 「展开后直接打字搜索」照旧；
   - 「空桌面（无窗口）展开」保留原行为：回落到搜索入口（`focus_active_activity()` 返回 FALSE）。

**没碰**：键位/加速器订阅（`add_keybindings()` 一行未动，dconf 现值继续有效）、`phosh_app_grid_focus_search()` 本体、
`scroll_to_activity()`/carousel 翻页逻辑、`phosh_overview_refresh()`、`on_page_changed()` 的激活语义。

## 2 构建

```console
$ export ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64   # ← 必须导出，见下
$ meson setup build ~/elden-cache/build/sync-phosh-20261129 -Dtests=false -Dgtk_doc=false -Dman=false \
    -Dtools=false -Dintrospection=false -Dvapi=false -Dbindings-lib=false -Dprefix=/usr \
    --cross-file=/tmp/phosh059-cross.ini          # gnome-desktop-3.0 = 51.0 (.so.21，与 r71 ABI21 同 sysroot)
$ ninja -C build -j8
[718/718] Linking target tools/plugin-prefs      ⇒ rc=0
```

- **配方来源** = `reports/phosh-abi21-rebuild-r71-20261209.md` §1（sysroot `out/sysroot-sid-arm64`、`.so.21`）；
  新开 build 目录 `out/phosh-T115-alt-tab-r72/build`（不复用 r71 的 build 目录，留 r71 产物原样）。
- **踩到的既有坑（现查现记）**：第一次不带 `ELDEN_AARCH64_SYSROOT` 直接 `meson setup + ninja` ⇒
  `libglib-2.0.so: undefined reference to pcre2_*@PCRE2_10.47` / `libgdk_pixbuf-2.0.so: undefined reference to gly_*`
  （= `archive/20261219-reports-old/t98-ime-deactivate-20261203.md:131`、`archive/20261219-reports-old/sysroot-forky-refresh-20261203.md:227` 记录的同一条：
  `cc-aarch64-trixie.sh` 不导出该变量时会回落 trixie sysroot）。导出后 718/718 全绿。
- 编译期 warning：全日志 4 条，**无一条**落在 `home.c` / `overview.c`。
- 产物（`out/phosh-T115-alt-tab-r72/`）：

| 件 | size | sha256 |
|---|---|---|
| `phosh`（`usr/libexec/phosh`） | 10,703,568 B | `261ca8eabd6cf92edd2e9d0c74c4640425fb6be94489611fe040b7ae6ea3465d` |
| `build.log` / `setup.log` | 73,166 / 14,379 B | 见目录 |

- **只换一个文件**：`home.c`/`overview.c` 编进 `src/libphosh-tool.a`（静态）后进 `src/phosh` 可执行件；
  `libphosh-0.45.so.0` **未变**（导出的 39 条 `src/libphosh.syms.in` 里没有 overview 符号）。
  已核：本 build 的 `libphosh-0.45.so.0` 与**设备现装件**的 `nm -D --defined-only` 符号集合**逐条相同**
  （`diff` 空 = 159 个符号名全一致）⇒ 不用跟着换 `.so`，无 ABI 面。
- **补丁可复现性**（与 T114 同口径）：

```console
$ git show HEAD:src/home.c > /tmp/r72-pristine/src/home.c      # 其余两件同
$ cd /tmp/r72-pristine && patch -p1 -s < …/0001-home-focus-app-switcher-not-app-search.patch
$ cmp /tmp/r72-pristine/src/{home.c,overview.c,overview.h} ~/elden-cache/build/sync-phosh-20261129/src/…
REPRODUCES src/home.c / src/overview.c / src/overview.h
$ patch -p1 -R --dry-run -s < …/0001-…patch -d ~/elden-cache/build/sync-phosh-20261129
REVERSE_APPLY_OK
```

## 3 部署（已部署，严闸执行）

备份（部署前）：

```console
$ sha256sum /root/bak-ux-r72/phosh-473d623a-20261210
473d623a44a5367f0c1fad0737cb194aad598696defeb9e5ad88d65549920058   # = 部署前 /usr/libexec/phosh
$ sha256sum /usr/libexec/phosh   # 部署后
261ca8eabd6cf92edd2e9d0c74c4640425fb6be94489611fe040b7ae6ea3465d   # = out/phosh-T115-alt-tab-r72/phosh
```

生效方式：`install -m 0755 /tmp/phosh-r72 /usr/libexec/phosh && systemctl restart greetd`
（phosh 是被 exec 的进程，换文件必须重启会话；本次重启同时清掉了 T123 遗留的那批 stale `gnome-session-*`）。

### 四条部署后自检读数（原始）

| # | 判据 | 读数 | 结论 |
|---|---|---|---|
| 1 | `sm.puri.phosh` 进程在 | `ps -eo comm \| grep -cx phosh` = **1**；`ps -eo pid,etimes,comm` = `307892 185 phosh` | **PASS** |
| 2 | 会话总线名有主 | ⚠️ **任务书这个名在 phosh 0.59 不存在**：`sm.puri.phosh` / `sm.puri.Phosh` 均 `no such name`。phosh 实际占的会话名 = **`org.gnome.Shell`**（`src/gnome-shell-manager.c:31`），`GetNameOwner` = `":1.1033"` = pid 307892 = phosh（`busctl --user list` 同屏可对）；`org.gnome.Shell.{Brightness,Screenshot}` 同 pid | **PASS（按正确名判）** |
| 3 | 无 `symbol lookup error` | `journalctl -b \| grep -ci "symbol lookup error"` = **0** | **PASS** |
| 4 | 会话不重启（≥60 s 看 phoc PID 不变） | 重启后 `phoc_pid_start=307773` → +68 s `phoc_pid_end=307773`；deploy 后 ~3 min 仍 `307773 185 phoc` | **PASS** |

**4/4 PASS**（自检 2 用 phosh 真实总线名判；任务书写的那条名不存在这一点记在 §6，建议父代理顺手改 `TASKS/next/T115.md` 的判据措辞 —— 本轮不动 `TASKS/`）。

### 回滚（一行）

```sh
install -m 0755 /root/bak-ux-r72/phosh-473d623a-20261210 /usr/libexec/phosh && systemctl restart greetd
```

（`/root/bak-ux-r72/phosh-473d623a-20261210` sha = `473d623a…`，与部署前 `/usr/libexec/phosh` 逐字节相同；
phosh/phosh-common 仍是 dpkg 的 `0.59.0-1+b1+elden1` + `apt-mark hold`，本次是**二进制直替**，回滚同样直替。）

## 4 人肉验收（3 步；需外接键盘）

前置：插上键盘后 `ssh root@192.168.7.1 'grep -c "Bus=0003" /proc/bus/input/devices'` 非 0（当前 **0**，键盘不在线 ⇒ 本 lane 到此为止）。
机读口子：`busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible`（以 `xuqianhui1001` 身份 + `XDG_RUNTIME_DIR=/run/user/1001`）。

1. **不弹 OSK**：开 ≥2 个窗口（如 Firefox + 文本编辑器），按 `Alt+Tab` ⇒ 抽屉展开；
   面板上键盘**不应出现**，机读 `Visible` 保持 `b false`。
2. **不聚焦搜索框**：同一时刻看焦点框 —— 应落在**当前窗口那张缩略图**上（不是「搜索应用程序」输入行）；
   直接按 `Return` ⇒ 回到该 app 并收回抽屉（`PhoshActivity` 的 `Return` = 点按钮 = 激活该 toplevel）。
3. **type-ahead 未丢**：再展开后**直接敲字符**（如 `f`）⇒ 焦点才进搜索框、OSK 才弹（这是 `home.c` 的
   `default:` 分支在接键，不是展开时预聚焦）；`Escape` 收回。
   空桌面（关掉所有窗口）再按 `Alt+Tab` ⇒ 焦点**回落到搜索入口**（有意保留的默认）。

> 诚实边界：本轮**没有**实现「反复按 Alt+Tab 逐个切上一个 app」——Alt+Tab 第二次仍是「收回抽屉」。
> 这正是 §5 的下一步。

## 5 「真正能循环窗口」的下一步（工作量估计）

现状：概览里能聚焦的「窗口切换面」= carousel 的 `PhoshActivity` 页。它已具备的语义：
`Return` = 激活当前页 toplevel（`activity.c:574-590`），获得焦点会自动把 carousel 滚到该页
（`overview.c:446-456`），而**翻页本身**只由手势/`hdy_carousel_scroll_to()` 驱动，键盘没有入口。
翻页副作用恰好就是我们想要的切换语义：`on_page_changed()`（`overview.c:679-716`）在概览打开时会
`phosh_toplevel_activate()` 新页的 toplevel 并把 `priv->activity` 换过去。

**方案 A（推荐，最小）**：`phosh_overview_cycle_activity(self, +1/-1)`（新 API，约 25 行：取
`hdy_carousel_get_n_pages()` 与当前 index，环形取下一页，跳过无 toplevel 的页，`hdy_carousel_scroll_to()`）。
`home.c` 里「已展开 且 由键位再次触发」时调它而不是折叠。**卡点**=仍要区分「哪个键」：`<Super>a` 的折叠语义
不能一起改 ⇒ 必须给 Alt+Tab 一个独立键位。可行的两条（都不改 GNOME schema）：
- 复用 `org.gnome.shell.keybindings shift-overview-up`（GNOME 语义 = 切工作区/下一组窗口；phosh 现在**不消费**它，
  `grep -rn "shift-overview" src/` = 0）+ dconf 设 `['<Alt>Tab']` ⇒ 新 GAction 读它；
  需同步改 `scripts/ux-keybindings.sh`（把 Alt+Tab 从 `toggle-application-view` 移到 `shift-overview-up`），
  否则 phoc 会因**同一 accelerator 二次订阅**拒掉后到的那个（`phosh-private.c:248-254`）。
- 或新增 `mobi.phosh.shell` 的 `as` 键（要 `phosh-common` 进部署面 + `glib-compile-schemas` 触发）。
**工作量**：主机侧 1–2 h（含第二次构建 + 补丁/报告），设备侧 1 轮（需外接键盘在线的真人验收）；
风险低（纯 GTK/`hdy_carousel`，不碰协议）。

## 6 诚实边界 / 残留

- **真机行为未人肉验**：外接键盘不在线（`Bus=0003` 键盘 0 个），§4 三步待用户插键执行。已验的只有：构建、部署、
  四条进程/D-Bus/日志自检、静态符号面。
- **`priv->activity` 为空时回落到搜索框**：若出现「有窗口但 `priv->activity` 为 NULL」（理论上只在
  toplevel 从未触发过 `notify::activated`），展开仍会聚焦搜索 ⇒ 该边界下 OSK 仍可能弹。本轮不额外补兜底
  （补了会引入「猜哪一页」的分支）；如真机上真复现，下一步在 `focus_active_activity()` 里回落「carousel 第 0 页」即可（约 5 行）。
- **自检 2 的判据名错**（`sm.puri.phosh` 不存在，应为 `org.gnome.Shell`）—— 任务书原文如此，本轮按真实名判，未改 `TASKS/`。
- `gsettings list-keys org.gnome.shell.keybindings` 现查 34 个 key，无「应用切换器」空位（§1 理由 2 的依据）。
- 状态栏/其它正在被用户使用的会话过程未取证；`apt` 面未动（phosh/phosh-common 仍 `hi 0.59.0-1+b1+elden1` + hold）。
