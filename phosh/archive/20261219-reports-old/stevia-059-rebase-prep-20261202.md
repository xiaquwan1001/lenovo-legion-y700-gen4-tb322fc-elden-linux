# stevia 0.59 本机补丁集 rebase + 设备侧待测准备（2026-12-02，lane G）

> 性质：只读源码树 + worktree 补丁重放 + 文档。**未编译**（未跑 meson/ninja）、未 ssh 设备、未跑 adb、
> 未 commit（rebase 用 `git write-tree`/`git diff-tree`，只在对象库存树，无任何提交）、未改 SSOT、未动 `out/sysroot-*`。
> worktree = `/home/xuqianhui/elden-cache/wt/stevia-rebase-20261202`（分支 `stevia-rebase-20261202` @ v0.59.0；
> `build/sync-stevia-20261129` 实为 symlink → `~/elden-cache/build/...`，故 worktree 落在 elden-cache/wt/ 下）。
> 产物目录 = `patches-userland/stevia-059-rebase-20261202/`（10 枚补丁 + README；旧目录只读未动）。

## 0. 三行数字

- **补丁总数 = 11**（TSV 行 21–31：layout 5 + rime 3 + po 1 + 编环境 libsoup 1 + !344 keypad-backspace 1）
- **rebase 净成功 = 10**：对 pristine `v0.59.0` 逐件 `git apply --check` + apply 全绿；round-trip 最终树
  `489e990b` 与旧 lane HEAD `533a9b3` **逐字节一致**（`git diff` 空）——即 rebase 结果就是 11-29/12-02 已两次
  构建验证过的那棵树，风险面收敛为「打包/安装形态」而非补丁内容。
- **需重写 = 1**：`rime/0006-pipe-completes-by-itself` 原文件 **hunk 损坏**（少一行尾部上下文，git apply
  报「补丁在第 24 行损坏」），按 1 行语义重生成 hunk；**已吸收/跳过 = 1**：`!344`（见 §2.2）。

## 1. rebase 逐件结果（详表 = rebase 目录 README §1）

| # | 补丁 | 结果 | 说明 |
|---|---|---|---|
| 01 | layout/0002-terminal-arrows | 干净 | terminal.json 方向/Home/End + pos-vk-driver 键码 |
| 02 | rime/0005-completer-always-active | 干净 | 0.59 无 `completer_composes_by_itself`，整件新增 |
| 03 | rime/0006-pipe-completes-by-itself | **重写后干净** | 完成条可见性：名字表 `"Rime" \|\| "pipe"`；重写件 = `03-…REWRITTEN.patch` |
| 04 | layout/0003-keypad-menu-return | 干净 | T49 回程（Keypad 菜单项） |
| 05 | layout/0004-keypad-menu-key | 干净 | keypad.ui 第 5 行布局菜单键（0.60 行数变更需重排） |
| 06 | layout/0006-backspace-via-input-method | 干净 | 依赖 05 之后（顺序依赖，非冲突） |
| 07 | po/0005-zh-CN-translation | 干净 | LINGUAS/POTFILES/zh_CN.po |
| 08 | layout/0007-backspace-via-real-key | 干净 | 依赖 06 之后；默认真 KEY_BACKSPACE，`POS_BACKSPACE_VIA_IM=delete-surrounding` 才走 IM |
| 09 | rime/0007-pipe-empty-stdout | 干净 | pipe 空输出越界修（:315） |
| 10 | 0000-build-env-libsoup-floor | 干净 | 编环境 delta（TSV 行 30 obsolete-drop），随件保留备编译，上游/纯 /usr 打包不用 |
| — | !344 keypad-backspace（TSV 行 31） | **已吸收，跳过** | 见 §2.2 |

上游现状取证（`git -C build/sync-stevia-20261129 grep/show … v0.59.0`，全部复核成立，与 TSV 行 21–31 一致）：
terminal.json 无方向/导航键、无 `btn_layout_menu`/`BACKSPACE_VIA_IM`/`composes_by_itself`、LINGUAS 无 zh_CN、
`pos-completer-pipe.c:315` 仍 `&stdout_buf[strlen(stdout_buf)-1]`、`ls-remote refs/merge-requests/344/head`
= `32d3f31…`（!344 仍 open、未进 v0.59.0）。无「不可核」项。

## 2. 两处裁决细节

### 2.1 rime/0006 是文件坏，不是内容冲突

hunk 头 `@@ -2650,7 +2650,7 @@` 声称 7 行旧内容，实际只给了 6 行（结尾 `}` 后的空行缺失）。
2026-11-29 该补丁从未被 `git apply` 验证过（当时是手工 sed 落树）。重写件语义不变，仅 hunk 重生成。

### 2.2 !344 已被 layout/0006+0007 吸收（不冲突、是冗余）

`git apply --check !344/0001` 失败于 `src/pos-input-surface.c:827 补丁未应用`；核查工作树
`on_keypad_symbol_pressed()`：IM 活跃时 `KEY_BACKSPACE` 已改走 `pos_input_surface_submit_symbol()`
（`src/pos-input-surface.c:865`，layout/0007 落的），与 !344「keypad 退格不提交字面量」语义逐字等价。
⇒ 本机集不再需要独立 apply；上游 MR !344 仍 open，**投递仍从 `stevia-keypad-backspace-20261129/` 原件取**。

## 3. 上机后逐件 PASS 判据（机判优先；表 = 交付物 2）

前置（一次做完）：`ssh root@192.168.7.1` 后 gsettings 一律以用户身份读
（`setpriv --reuid=1001 … DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus`，PITFALLS/报告 §7.2 口径）；
OSK 重启**只走杀进程**（`kill <pid of phosh-osk-stevia>`，systemd 重拉），**禁** `systemctl --user start
mobi.phosh.OSK.service`（双启动者撞名 → 会话重启，PITFALLS #818）；进程名 grep 用 `comm` 截断名
`phosh-osk-stev`（15 字符坑，#818 同源）。a11y 机判前置：`STEVIA_A11Y=enabled` + GTK_A11Y drop-in 已在役（T49 实证）。

| # | 补丁 | 机判命令（设备侧） | PASS 判据 | 兜底 |
|---|---|---|---|---|
| 01 | terminal-arrows | `python3 -c "import json;d=json.load(open('/usr/share/phosh-osk-stevia/layouts.json'));import sys;print(json.dumps(d).count('KEY_HOME'))"`（0.59 数据路径以实际安装前缀为准） | ≥2（HOME/END 在表） | 按键出字符需真手指/atspi |
| 02+03 | completer-always-active + pipe-composes（完成条可见） | Firefox 地址栏聚焦出键盘 → `STEVIA_A11Y=enabled scripts/osk-flows.sh` 或 `device-ctl a11y-dump --app phosh-osk-stevia`，grep completion-bar 节点（粘贴/麦克风/模式键）且 `extents` ≠ INT_MIN | 完成条 4 控件在 a11y 树可见 | 无（这就是机判） |
| 04 | keypad-menu-return（T49 回程） | `STEVIA_A11Y=enabled bash scripts/osk-flows.sh --go keypad` | `[PASS] pre=10 → ABC 后 0 → 菜单含'小键盘' → post==pre`（2026-12-01 已验过的现成判据） | 真手指顺手度（#769） |
| 05 | keypad-menu-key | `device-ctl a11y-dump` 里 keypad 第 5 行出现无名+可点节点（`--path` 定位，T49 §技术点 2） | 该节点存在且 DoAction 后菜单 popover 节点出现 | 无 |
| 06+08 | backspace（IM 语义 + 真键默认） | 焦点 GTK 文本框（atspi text 接口）预置「你好」，keypad 退格一次后 `atspi` 读回 =「你」且 journalctl 无字面量 `KEY_BACKSPACE` 提交；droidloom 面：`POS_BACKSPACE_VIA_IM=delete-surrounding` 下重复同测 | 读回差一个字符、无字面量串 | 若文本接口不可用 → 需真手指 |
| 07 | zh_CN po | `setpriv --reuid=1001 … env LANGUAGE=zh_CN.UTF-8` 重启 OSK → a11y dump 布局菜单项 name 含「小键盘」；伴证 `msgfmt --check /usr/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo` 前置 `ls -la` 该 .mo 存在 | name 命中「小键盘」 | 无 |
| 09 | pipe-empty-stdout | `echo -n '' \| /usr/local/bin/elden-pinyin-completer`（现部署路径）复现空输出 → 键盘内删空 preedit → `journalctl -b _PID=<osk pid> \| grep -ciE ' assertion\|Gtk-\(W\|E\)'` | 0 条新断言/警告（修复前是越界读，行为不定） | 行为面需真手指 |
| 10 | libsoup-floor | 无运行时判据（编环境件）；编译轮 PASS = meson configure 不再因 3.6.6 报缺 | N/A（本轮不编译） | — |
| — | !344（已吸收） | 并入 06+08 同测 | 同上 | — |

**需真手指的只剩两处**：小键位误触/顺手（#769，Scale 3.0 坐标注入不可靠）、以及 06 的 IM 语义在
droidloom 按事件码转发路径下的实测（环境变量门）。

## 4. 设备侧安装/回滚草案（交付物 3；**不写 /usr/local**，T91 已清）

口径 = `dpkg-divert --divert /usr/bin/phosh-osk-stevia.dpkg-dist` + `apt-mark hold`
（参考 `scripts/phoc-install.sh`、PITFALLS #654、doctor §43 判据 B6）。**草案未执行**。

### 4.1 安装

```sh
# 编译轮产物 = meson -Dprefix=/usr 的 usr/bin/phosh-osk-stevia（数据随 prefix 落 /usr/share，
#   与 dpkg 包同前缀 —— 二进制走 divert，数据文件见 4.4 的注意）
BIN=/usr/bin/phosh-osk-stevia; DIST=$BIN.dpkg-divert; PKG=elden-stevia-override
dpkg-divert --package $PKG --divert $DIST --rename $BIN   # 包内原件挪到 .dpkg-dist（--rename 首次即成）
install -m 0755 <新件> $BIN
apt-mark hold phosh-osk-stevia
sha256sum $BIN | tee /var/lib/elden/stevia-override.sha256   # 钉值，供 doctor 门比对
# 生效：kill <旧 OSK pid>（禁 systemctl start，PITFALLS #818）
```

### 4.2 回滚

```sh
apt-mark unhold phosh-osk-stevia
dpkg-divert --package $PKG --rename --remove /usr/bin/phosh-osk-stevia   # .dpkg-dist 原件挪回
apt install --reinstall phosh-osk-stevia   # 可选：确保原件在
kill <OSK pid>
```

### 4.3 对 `dpkg -V` 与 alternatives 的影响（问题 3 的正面回答）

- **`dpkg -V phosh-osk-stevia`：不受影响（仍应空输出）**。divert 登记在 `/var/lib/dpkg/diversions` 后，
  `/usr/bin/phosh-osk-stevia` 不再计入包的校验面（原件完好在 `.dpkg-dist`）。前提：divert 建在改文件**之前**
  （`--rename` 顺序如上）；若先覆盖再建 divert，`--rename` 会把我们的件挪去 `.dpkg-dist`，需手工换回。
- **alternatives（`Phosh-OSK` prio 30 + slave）：不受影响**。link 组指向的是
  `/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop` 与 slave `.service`（都是**数据文件，不在 divert 面**）；
  `.service` 的 `ExecStart=/usr/bin/phosh-osk-stevia` 路径不变，只是内容换成了我们的件。prio 30 无需重登记。
- **会受影响的是 doctor §43 门 B6**：现判据 =「本地 divert 只有 T89 的两件 mesa（不触及 stevia）」+「hold 只含
  mesa 两包」。本草案落地后该门必然转红 ⇒ **需要父代理裁决**：把 `elden-stevia-override` divert/hold 与
  sha 钉值按 T89 mesa 的同款「门内常量 + 任务行」双登记口径加进 `scripts/doctor/43-desktop-baseline.py` 白名单。

### 4.4 数据文件注意（本轮不装，只登记）

- 二进制 divert 只解决 `/usr/bin` 一个文件；`/usr/share/phosh-osk-stevia/{layouts.json,completers/}`、
  gschema、locale 是包内文件，**覆盖它们同样需要逐文件 divert**（或打包成 deb 走正常 ownership）。
- 现存 `/usr/local/share/phosh-osk-stevia` 遗留 4 类件在 doctor 白名单 WARN（到期 2026-12-16），
  TSV 行 21–27 的 layout 件最终形态 = P4 口径 `packaging/elden-userland` deb/divert；本草案先解决二进制，
  数据面待编译轮按 prefix 决定，不在此拍板。

## 5. 边界与残余

- 未编译：所有「机判」均为上机后命令，本轮零设备操作。
- worktree `stevia-rebase-20261202` 留在分支 v0.59.0 + 未提交的工作树态（最终树 `489e990b`），可随时
  `git -C build/sync-stevia-20261129 worktree remove` 回收；无 commit 产生。
- 编译/上机需与 lane F 协调 sysroot 槽位（`build-slot take`），以及 §4.3 的 doctor 门登记裁决。
