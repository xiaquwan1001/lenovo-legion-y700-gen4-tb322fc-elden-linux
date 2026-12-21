# T133 — phosh-mobile-settings：把「标记为自适应」做进 UI（issue #26）

> **状态（2026-12-13 收口）**：代码写完、chroot 构建 PASS（含新单测 8 条全过）、自编件已 divert+hold 上机，
> **C1–C6 全部 PASS**：C3（UI 开关写 gsettings）有真手指与诊断钩子两路读数，C4（adaptive 过滤的 app grid 出现/消失）
> 有改前/改后截图对账，C5（关开关 / Reset 撤回）读数与改前**逐字相等**——全部实测见 §10 与
> `out/t133-pms/c3-c5-c4-readings.txt`。下一步只剩上游 #26 的评论（先报形态、等一句认可再开 MR）。
> 上游 #26 的形态要求已从讨论里取到（guido 2026-11-30：**新面板 + 每 app 一个子页 + reset**），本实现照此做。
> 源码树：`~/src/pms-133-adaptive`（分支 `applications-panel-26`，提交 `53eff94`，基于 `main` @ `193e5e1`）；
> 补丁：`patches-userland/pms-applications-panel-26/`；产物/截图：`out/t133-pms/`（`SHA256SUMS` 为真源）。

## 1 上游形态（来自 #26 讨论，判据 = GitLab API notes）

| 时间 | 作者 | 内容（要点） |
|---|---|---|
| 2023-07-27 | guidog | 「an "Applications" panel (listing all applications) that allows to toggle the adaptiveness setting」；之后把 per-app feedback 也搬来 |
| 2023-07-27 | guidog | 「instead of just a toggle button I'd do a small popover … configure per application settings」（参考 g-c-c 的 notifications 面板） |
| 2026-11-30 | guidog | 「**We want a new panel there**, having `unmark` is ofc fine too as is a button to reset to the defaults (compare to how we do that for the keyboard shortcuts)」+「a **separate page per app** once opened」+「later add the notification functionality too」 |
| 2026-12-12 | guidog | 「Thanks for looking into this!」 |

⇒ 与 `TASKS/next/T133.md` §3 的 A 选项一致（最小实现 = 新面板 + 写 `mobi.phosh.shell.force-adaptive`），
但**形态按 guido 的裁定**：一页 app 列表，点某 app 进它的子页；子页里一个「Treat as Adaptive」开关 + 「Reset to Default」。
未开 MR（T133 §5 第 7 步要求先评论报形态并等一句认可）。

## 2 改动面（相对上游 `main`）

| 文件 | 内容 |
|---|---|
| `src/ms-applications-panel.{c,h}` 新增 | 「Applications」面板：`g_app_info_get_all()` → 过滤 `should_show()`、按名排序，每行 = 图标 + 名 + desktop id，行尾对勾表示当前是否自适应 |
| `src/ui/ms-applications-panel.ui` 新增 | `AdwPreferencesPage` + `AdwPreferencesGroup`「Adaptive Applications」+ `GtkListBox(boxed-list)`；`row-activated` → 打开子页 |
| `src/ms-application-dialog.{c,h}` 新增 | per-app 子页（`AdwDialog`，移动端即整屏）：`GtkSwitch`「Treat as Adaptive」+ `AdwActionRow`「Reset to Default」；桌面文件本身已声明 mobile/handset 时开关置灰（标记它没有意义） |
| `src/ui/ms-application-dialog.ui` 新增 | 上述子页模板 |
| `src/ms-util.c/h` | 新增 `ms_app_info_is_adaptive()`（读 `X-Purism-FormFactor=mobile` / `X-KDE-FormFactor=handset`）与 **`ms_force_adaptive_strv()`**（纯函数：增/删/去重/保序/幂等） |
| `tests/test-force-adaptive.c` 新增 | 8 条单测覆盖 add / append 保序 / 幂等 / remove / remove 缺项 / 去重 / 空表 / NULL 表 |
| `src/ms-main.c` | `g_type_ensure (MS_TYPE_APPLICATIONS_PANEL)`（模板里 `new MsApplicationsPanel` 必须先注册 GType，否则整窗模板构造失败 → 启动崩） |
| `src/ui/ms-window.ui` | 新 stack page「Applications」（`applications-symbolic`，关键词 Adaptive/Apps/Applications），排在 Overview 之后 |
| `src/meson.build`、`src/mobile-settings.gresource.xml`、`tests/meson.build` | 登记新源文件 / 模板 / 单测 |

设计取值（写进 MR 描述）：**只写既有 key**（`mobi.phosh.shell force-adaptive`，phosh 的 `app-grid.c` 已经 `changed::force-adaptive` 跟着刷新），
不新增 schema、不加 polkit 规则、不需要重启 shell；`unmark` = 从列表里删 id；列表其余条目与顺序原样保留。

## 3 构建（本机 chroot；这一步以前没有成文配方）

`elden-chroot-build` 的 arm64-sid chroot **缺 pms 的 8 个 -dev**（accountsservice / gsound / libportal(-gtk4) /
gnome-desktop-4 / yaml / libcellbroadcast / mobile-broadband-provider-info / libsensors），而且 phosh 在 chroot 里只有
「源码树 + 构建产物」没有 install。可行配方（全部零 root，除 `elden-chroot-build` 本身）：

1. `SYSROOT=~/src/pms-133-adaptive/_deps-sid LOCK=/tmp/pms-deps.lock SUITE=sid MIRROR=https://mirrors.ustc.edu.cn/debian \
   bash scripts/sysroot-add.sh --add libaccountsservice-dev libgsound-dev libportal-dev libportal-gtk4-dev \
   libgnome-desktop-4-dev libyaml-dev mobile-broadband-provider-info libsensors-dev`
   （闭包 ~390 个 deb，解到源树下 `_deps-sid/`；`fix-deps-prefix.py` 把 `.pc` 的 `prefix=/usr` 改写成 chroot 内路径）
2. `subprojects/` 预置 `gvc`（挪自 `build-phosh-fork`）、`gmobile`（挪自 `build-phoc-main-tap`）、
   `libcellbroadcast`（clone `cellbroadcastd` v0.0.2）+ 它的 `subprojects/gvdb`
3. `_buildenv/native-pms.ini`：`pkg_config_path` 依次 = 自造 `phosh-pc/`（补 `phosh-settings` 的 `Cflags`
   与 `phosh-plugins` 的 `lockscreen_*_dir` 变量——`/build-phosh-t120` 生成的 uninstalled .pc 缺这些）、
   `_deps-sid/usr/lib/aarch64-linux-gnu/pkgconfig`、`_deps-sid/usr/share/pkgconfig`、
   `/build-phosh-t120/build/meson-uninstalled`；`c_link_args` 带 `-L`/`-rpath-link` 指向 `_deps-sid`
4. 构建命令：`sudo -n /usr/local/sbin/elden-chroot-build ~/src/pms-133-adaptive --name pms-133 \
   --test force-adaptive -- --native-file /build-pms-133/src/_buildenv/native-pms.ini -Dintrospection=false -Dman=false`

判据：日志末行 `RESULT: PASS`；新单测 `force-adaptive` OK。**坑**：`elden-chroot-build` 只回传 ninja 的最后 20 行，
并行编译时错误行会被挤掉 ⇒ `_buildenv/cc-log`（`[binaries] c` 包装）把失败编译的完整 stderr 落到
`_buildenv/cc-fail.log`，否则只能盲改。

## 4 上机（自编件替换口径 = PITFALLS #654）

```
scp out/t133-pms/phosh-mobile-settings root@192.168.7.1:/tmp/phosh-mobile-settings.new
ssh root@192.168.7.1 'sh /tmp/t133-install.sh <sha256>'      # dpkg-divert + install + apt-mark hold
```
实测读数：

| 项 | 值 |
|---|---|
| 发行版原件（divert 到 `.dpkg-dist`） | sha256 `765a0acfe356be9d66ed6e93ae25fc46b2191ebe151bcab70c26ca499d2a7a77`（789608 B） |
| 自编件（`/usr/bin/phosh-mobile-settings`） | sha256 `7a9cf838b114db8808a6adebf1a373ffba9f849f65ed3939db29782dcbf8e3c6`（2215 KB） |
| `dpkg-divert --list` | `本地转移 /usr/bin/phosh-mobile-settings 到 /usr/bin/phosh-mobile-settings.dpkg-dist` |
| `apt-mark showhold` | `phosh-mobile-settings` |
| 依赖件 | 复用设备已装的 `libpms-1.0-0 0.59.0-1`（本次没改 libpms，没换它） |

**回退**：`apt-mark unhold phosh-mobile-settings && dpkg-divert --rename --remove /usr/bin/phosh-mobile-settings && \
apt-get install --reinstall -y phosh-mobile-settings`。

## 5 判据进展

| # | 判据 | 结果 | 证据 |
|---|---|---|---|
| C1 | 自编件能起且版本可辨、无崩溃 | **PASS** | 进程存活 + `~/Pictures` 外截图（`out/t133-pms/shot-t133-cage-apps.png`）；journal 无 abort（早前一次 abort 是自造的三条 bug，见 §7） |
| C2 | 新页列出 app grid 应用（含未标记自适应的具体样本） | **PASS** | 截图：面板「Applications」列出 `apk-manager.desktop` / `nm-connection-editor.desktop` / `elden-screencast.desktop` 等（均为桌面文件未声明 mobile 的样本） |
| C3 | 开开关后 `force-adaptive` 真被写入 | **PASS**（真手指 + 钩子两路） | 用户真机点 apk-manager / MiniNCM → 应用日志 `Marking application '…' as adaptive` + gsettings 追加该 id；钩子版逐行读数见 §10 与 `out/t133-pms/c3-c5-c4-readings.txt`；截图 `shot-real-subpage-minincom-on.png` |
| C4 | 行为级：重开会话后该 app 在 mobile app grid 出现 | **PASS**（live 生效，无需重启） | `app-filter-mode=['adaptive']`；`nm-connection-editor.desktop` 未标记 → 过滤后 9 个 app 无「高级网络配置」；加入后 2 s 内变 10 个且出现（`shot-c4-grid-before.png` / `shot-c4-grid-after.png`）。**前提坑见 §10**（ydotoold 的 pointer 会把 tablet 判成 docked ⇒ 过滤不生效） |
| C5 | 关开关能撤回（幂等、不重复追加、不留空串） | **PASS** | 钩子读数：after-switch-off 与 before **逐字相等**；Reset 按钮同样回到 before 且开关 `active=0`（§10）；单测另覆盖 add-is-idempotent / remove / remove-missing / drops-duplicates |
| C6 | 在役 phosh/phoc/stevia 件未被本条目改动 | **PASS** | `dpkg -V phosh phoc phosh-osk-stevia` 无输出；本条目只新增一条已登记 divert（`versions/local-bins.tsv`） |

## 6 卡点：真机会话在锁屏，screencopy 拍不到（这不是本补丁的问题）

- `busctl --user` `org.gnome.ScreenSaver.GetActive` → `(true,)`；`/sys/class/backlight/aw99706-backlight/bl_power` = **4**（FB_BLANK_POWERDOWN）。
- 因此 `org.gnome.Shell.Screenshot` 返回 `(false, …)`，`journalctl -t phosh` 明写 `Failed to copy output 'DSI-1'`；`grim` 在本机直接挂死（rc=124）。
- 绕法（本轮实际用的取证路径）：**headless `cage`**（`WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman`）
  起 pms，`grim` 走它的 screencopy 出图；`wtype` 可在里面发键（键盘焦点可用）。
  两个坑：① cage 必须给**独立 `XDG_RUNTIME_DIR`**（否则 socket 抢 `wayland-0` 失败）；② pms 是 `GtkApplication` 单实例，
  真机会话里还有一份在跑时新实例会立刻转发退出 ⇒ **先 `pkill -x phosh-mobile-se`**。
- 但 headless cage 的 wlroots 只开 headless 后端（无 libinput seat），**没有指针** ⇒ 打不开 per-app 子页、点不了开关。
  GTK4 的 `GtkListBox` **不响应 Enter 激活行**（GNOME Discourse 2024 已确认），所以键盘也走不通。
- 用户随后解锁了（本轮确实赶上了：`bl_power=0`、`ScreenSaver.GetActive=false`），真机截图见
  `out/t133-pms/shot-real-launch.png`（面板 + 列表）与 `shot-real-panel.png`（Applications 面板）。
  **C1/C2 因此有真机证据**，不再只靠 cage。
- **指针注入三条路都不稳**（本轮实测，别再从头试）：
  ① `ydotool mousemove --absolute` 本机退化**相对移动**、`ydotool click` 不发 POINTER_BUTTON（脚本 `scripts/gtk4-row-probe.sh` 头注释早有结论）；
  ② 自建带 `ABS_X/ABS_Y` 的 uinput 设备（`out/t133-pms/uiclickabs.c`）能把**侧栏行点准**（截图 `shot-real-composer-proof.png`：
     点了侧栏 Composer 面板真的切过去），但**点列表行时 `row-activated` 始终不触发**（应用日志里连 `Opening per application page` 都没有 ⇒ 事件没进到行）；
  ③ headless cage 无 libinput seat，GTK4 `GtkListBox` 又不响应 Enter（GNOME Discourse 2024 已确认）。
  ⇒ 「点列表行 → 子页」这一步本轮**没有取证**，留真手指一次（判据仍按 C3/C5 读 gsettings、C4 读 app grid）。



## 7 本轮修掉的三个自造 bug（留给后来人）

1. **`g_type_ensure` 漏了** ⇒ 模板里的 `<object class="MsApplicationsPanel">` 构造失败，`gtk_widget_init_template` 静默失败，
   全窗子件为 NULL，`ms_panel_switcher_set_active_panel_name` 断言 abort。症状看起来像「资源没注册」，实际是 GType 没注册。
2. **模板 `row-activated` 回调签名**：`swapped=yes` 时 GTK 先传 user_data，再传**全部**信号参数 ⇒ 必须写
   `(MsApplicationsPanel *self, GtkListBox *box, GtkListBoxRow *row)`；写少一个参数时点行会把 `GtkListBox*` 当 row。
3. **`g_autoptr (GList)` + `g_list_free_full()` 双释放**：`GList` 的 autoptr 清理器只 `g_list_free`（放节点），
   再手工 `g_list_free_full` ⇒ `double free or corruption (!prev)`；要么手工管，要么用 `g_autolist` 只放节点。

## 8 指针

- 源码树：`~/src/pms-133-adaptive`（`git diff main` 即本轮全部改动）
- 产物/脚本：`out/t133-pms/`（`phosh-mobile-settings`、`t133-install.sh`、`t133-cage.sh`、`t133-keys.sh`、`t133-shot.sh`、`SHA256SUMS`）
- 上游讨论：#26 notes（`projects/21486/issues/26/notes`），旧草案 `!78`（2023，只加了空列表，已 closed）
- 关联：`TASKS/next/T133.md`（§5 第 7 步「先评论再开 MR」）、`PITFALLS #654`（divert/hold/登记）

## 9 用户实测崩溃 → 根因与修复（2026-12-13 15:0x）

**症状**：真机点 Applications 任一行，「直接退出到桌面」。

**根因（journal 实证，不是猜测）**：

```
mobi.phosh.MobileSettings[226543]: ms-applications-panel:ERROR:../src/src/ms-applications-panel.c:60:
  on_row_activated: assertion failed: (GTK_IS_LIST_BOX_ROW (row))
Bail out!
```

GTK 4 的 `GtkListBox::row-activated` 回调**只带一个参数**（`GtkListBoxRow *row`），
不是 GTK3 的 `(box, row)`；本实现按 3 参数写 ⇒ 第三个形参拿到垃圾值 ⇒ `g_assert` 自杀。
（这也解释了此前「headless cage 里点行没反应」：cage 里根本没点到行，handler 从未跑过。）

**修复**：handler 改回 `on_row_activated (MsApplicationsPanel *self, GtkListBoxRow *row)`（一行）。
验证（`/tmp/pms-emit`，同一份源码 + 一个只发射信号的诊断钩子）：`g_signal_emit_by_name (listbox, "row-activated", row)`
→ 日志 `Opening per application page for 'apk-manager.desktop'`、子页面正常弹出、无断言；
设备已装修复版 `/usr/bin/phosh-mobile-settings` = `77b869fcabbbd601aa6dd4445653dfb774f631f5f307d373052b8d141e6dcf5d`。

**C3/C5 诊断钩子的读数（已补齐，见 §10）**：上一版钩子读不到，原因是它从窗口树里直接抓第一个 `GtkSwitch`/
`GtkButton`，抓到的不是子页里那两个（AdwDialog 挂在 AdwDialogHost 下）。改正 = 先遍历到 `MS_TYPE_APPLICATION_DIALOG`
节点再在其中取 `GTK_TYPE_SWITCH` / `GTK_TYPE_BUTTON`；读数与真手指两路一致，**不是产品代码的问题**。

## 10 C3/C4/C5 上机读数（2026-12-13 15:16–15:40）

**真源**：`out/t133-pms/c3-c5-c4-readings.txt`（逐行读数 + 命令）、截图 `shot-real-subpage-*.png` / `shot-c4-grid-*.png`。

- **C3**：两路互相印证。① 用户真手指：点 `apk-manager.desktop` / `io.github.xiaquwan1001.MiniNCM.desktop` 的子页开关，
  应用日志 `Marking application '<id>' as adaptive`，`gsettings get mobi.phosh.shell force-adaptive` 随即追加该 id；
  ② 诊断钩子（env 开关、临时、源码 diff 存 `out/t133-pms/diag-toggle-hook.patch`、**不在补丁里**）：
  遍历到 `MS_TYPE_APPLICATION_DIALOG` 再取其中的 `GTK_TYPE_SWITCH` 后 `gtk_switch_set_active()`，
  读数 `before → +nm-connection-editor.desktop`。
- **C5**：同一钩子三次读数 `after-switch-off` / `after-reset-button` 都与 `before` **逐字相等**，
  且 Reset 后开关 `active=0`；Reset 按钮 `label='Reset'` 是从子页里取到的那个（不是别处的按钮）。
- **C4（有一个必须先满足的坑，已立 `PITFALLS #916`）**：phosh 的 `app-grid` `filter-adaptive` 绑在 `docked_manager.enabled` 的**反**值上，
  而 docked 判定看 seat 有没有 POINTER。本机 `ydotoold virtual device`（`mouse1`）一直在 ⇒ wl_caps 有 POINTER
  ⇒ tablet 被判成 desktop mimicry ⇒ **docked ⇒ 过滤不生效**（这解释了此前 app grid 里什么 app 都在）。
  `systemctl --user stop ydotool.service` 后设备消失、mimicry 回到 tablet、过滤生效：
  `app-filter-mode=['adaptive']` 下 grid 只剩 9 个自适应 app（无「高级网络配置」）；把 `nm-connection-editor.desktop`
  加进 `force-adaptive` 后 **2 s 内**（live，`changed::force-adaptive`）变 10 个并出现。取证完已复位
  （force-adaptive 回到用户那 4 项、`ydotool.service` 重新 active）。
- **C6 复检**：`dpkg -V phosh phoc phosh-osk-stevia` 仍无输出；divert/hold 仍在位，`/usr/bin/phosh-mobile-settings`
  sha256 = `77b869f…`，`.dpkg-dist` = `765a0acf…`。

## 11 上游 #26：形态评论已发（2026-12-13 15:41）

- `POST /projects/21486/issues/26/notes` → HTTP 201，note id **2964821**
  <https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/26#note_2964821>；
  正文 `out/t133-pms/issue26-comment-draft.md`，外发登记 `out/t133-pms/SENT.md`。
- 内容 = 形态说明 + C3/C4/C5 实测读数（含 before/after 两张 app grid 与子页截图）+ 一条「dock 判定吃掉过滤」的旁证 +
  「准备按 main 发 MR（只加 UI）」的意向；AI 辅助披露在末段。
- **MR 未开**（按 T133 §5 第 7 步等 guido 一句认可）；条目状态 = 阶段性达标（C1–C6 全 PASS，MR 待开）。
