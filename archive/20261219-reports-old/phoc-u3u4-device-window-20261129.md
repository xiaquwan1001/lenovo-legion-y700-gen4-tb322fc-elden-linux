# phoc U3/U4 设备窗（2026-11-29 12:2x–12:3x CST）：件已上机，数值判据未取到

> 触发：用户「全部允许」⇒ 接着 lane F 的主机侧交付，在设备上装「含 U3/U4 + 上游 `!828` 回移」的 phoc 件并采 U3/U4 真值。
> 结论先行：**件在机且运行正常（桌面/cell/手势/传感器全绿），但 U3/U4 的数值判据没取到**——拖拽注入命中了 quick-settings 而不是 OSK 把手；同时把「如何打开 phoc debug 日志」这条工具事实彻底搞清（下次设备窗 5 分钟可补完）。

## 1. 上机的件与可回滚性

| 项 | 值 |
|---|---|
| 源码树 | `build/phoc046-edge-swipe`（`791b562 cursor: Add an edge swipe back gesture` = D13/T35 的 phoc 手势补丁）**+ U3/U4 两条补丁** |
| 补丁 | `patches-userland/phoc-gesture-20261129/0001-*.patch`（插桩）、`0002-*.patch`（上游 `!828` 原样回移）；在 791b562 上 `--fuzz=0` 干净（0002 有 2/4 行偏移） |
| 产物 | `out/phoc-cross-u3u4-20261129/phoc`，sha256 `500e32cd3724837b23747b1e70860d5ac04f5e6ba786501093883c56ac8def98`，**672 456 B**，GLIBC_2.38，NEEDED 与 chroot 版逐项一致（含 `libwlroots-0.18.so`） |
| 在役原值 | `5a68963c…`（672 432 B，= T45 phoc 0.46 交叉编件）⇒ 备份 `/root/phoc-backup-20261129/phoc-5a68963c` |
| 发行版原件 | `/usr/bin/phoc.dpkg-dist`（527 408 B，divert `elden-phoc-override` 在位） |
| 回滚 | `sudo install -m755 -o root -g root /root/phoc-backup-20261129/phoc-5a68963c /usr/bin/phoc && sudo systemctl restart greetd` |

**为什么不直接用 lane F 的 pristine 件**：pristine 树（`bee85fd`）不含 `791b562` 的 edge-swipe 补丁，直接装会丢掉 D13 的边缘手势（用户 11-28 已确认手感正常）⇒ 必须在现役 commit 上叠加 U3/U4 再编。这一点是父代理复核时发现的，lane F 的 pristine 件只适合当度量基线。

## 2. 上机验收（实测）

| 判据 | 结果 |
|---|---|
| 会话起来 | `restart greetd` 后 30 s 内 phosh 锁屏出现（`grim` 1904×3042 截图，非黑屏），`pgrep -x phoc` 有新 PID |
| phoc 在役 sha | `/usr/bin/phoc` = `500e32cd…`（新件） |
| 插桩确实在件里 | `strings /usr/bin/phoc \| grep -c pending_accept` = **1** |
| 桌面/应用网格 | 注入上滑解锁 ⇒ 应用网格正常渲染（25 个图标、顶栏、通知） |
| 边缘手势 | `lisgd-edge-swipe`（**system** unit，`/etc/systemd/system/`）`active`、进程 cmdline `-r 45` 双侧 45° 档在位 |
| Android cell | `droidloomctl status` = `Android is ready`；`droidloom.service` `running/NRestarts=0/Result=success` |
| 传感器 | `elden-sensorspd` `running/NRestarts=0` |
| 会话切换噪音 | journal 有 `Droidloom Denial event loop fatal:` 与 `droidloom-wayland: Broken pipe` —— 时间戳逐条对应每次 greetd 重启（10:23/10:29/10:31/11:20/12:22/12:24），**既有行为**（上一 boot 计数 0 是因为那时未重启过会话），非新回归 |

## 3. U3/U4 量化：采到的真值（这次设备窗的核心产出）

`scripts/phosh-gesture-metrics.sh`（父代理本轮修了两个采集 bug：`dpkg -l` 取列 → `dpkg-query`；刷新率从 modes 文件里硬抠 → 改读 `wlr-randr`）实测：

| 键 | 实测 | 与预测对照 |
|---|---|---|
| `WLR_RANDR_SCALE` | **3.000000** | 之前「Scale=3.0 未证实」的疑点**结清：真值就是 3** |
| `PANEL_REFRESH_HZ` | **165.000000** | 报告里「60（未知）」**是错的** ⇒ 面板块度 = **165 Hz** |
| `PANEL_MODE` | `1904x3040`（`card0-DSI-1/modes`） | 一致 |
| `GS_…ENABLE_ANIMATIONS` | `true` | 动效总闸开（phosh `animation.c:223`） |
| `GS_…SCALING_FACTOR` | `uint32 0`（自动） | 与 scale=3 自洽 |
| `GS_SM_PURI_PHOC_AUTO_MAXIMIZE` | **`false`** | 上游默认 `true` ⇒ 设备偏离，`view.c:1299` 淡入被门掉（U3 观测必须知道这条） |
| `GS_SM_PURI_PHOSH_SHELL_LAYOUT` | `'device'` | 圆角避让生效前提 |
| `GS_WM_KEYBINDINGS_CLOSE` | `['<Alt>F4', 'XF86Back']` | D13 链路在位 |
| `LISGD_CMDLINE` | `-d /dev/input/event4 -w 1904 -h 3040 -r 45 -t 60 -m 800` + 左 4 手势 / 右 5 手势 | 45° 档全覆盖 |
| `PHOC_VERSION` / `PHOSH_VERSION` | `0.46.0-1` / `0.46.0-3+deb13u1` | — |
| `WLROOTS_VERSION` | `0.18.2-3` | — |

**按 scale=3 换算的 U3/U4 量化值（设备像素）**：

| 量 | 逻辑值（源码） | 设备 px（scale=3） |
|---|---|---|
| U3 jump 下界（未补偿） | 16 逻辑 px（`layer-shell-effects.c:22`） | **48 px** |
| U3 错向拒绝 | 24 逻辑 px（`:23`） | **72 px** |
| U3 补偿后目标 | ≈0 | **≈0** |
| U4 step_px（应用侧 margin 量化） | 1 逻辑 px/步 | **3 px/步** |
| home bar 高度 | 15（`home.h:16`） | **45 px** |
| top bar 高度 | 32（`top-panel.h:16`） | **96 px** |
| home 拖拽阈值 | 0.3×屏高（`home.c:31`） | **912 px** |

## 4. 工具事实（下次设备窗直接用，本轮踩了 40 分钟）

1. **phoc 没定义 `G_LOG_DOMAIN`** ⇒ `G_MESSAGES_DEBUG=phoc-layer-shell-effects` **无效**（域根本不匹配），必须 **`G_MESSAGES_DEBUG=all`**。
2. phoc 的 debug 行进 journal 但**不带 `-t phoc` 标识**（`journalctl -t phoc` 只有 `Running compositor on wayland display 'wayland-0'`）⇒ 只能 `journalctl -b -o cat | grep -E 'Draggable Layer|pending_accept'`。
3. `/etc/profile.d/99-phosh-debug.sh` 会**覆盖** greetd drop-in 的 `Environment=`（登录 shell 后生效）⇒ 要改就改这个文件（本轮改完已恢复原值）。
4. 插桩点位只在 `phoc_draggable_layer_surface_drag_update` ⇒ **必须真拖到「可拖拽 layer surface」把手**。本轮注入 `(950,1650) → (950,1250)` 命中的是 **quick-settings**（日志 `Calculating drag offset: on quick-settings` / `QS_y = 80, QS_height = 132`），不是 OSK，所以 `pending_accept` 行一条都没产生。
5. 打开 OSK 的可靠办法：`setsid foot`（foot 自动请求 text-input ⇒ OSK 弹出，截图已在 `reports/artifacts/` 之外的本机 /tmp，未入库）；OSK 顶部把手在 1904×3042 下约 **y≈1650 且必须在 OSK 已展开后重新截图定位**（本轮 foot 的 OSK 顶边在 y≈1640，但注入时 OSK 可能被 quick-settings 抢占）。

## 5. 系统改动与恢复（全部已还原并复验）

| 改动 | 恢复 |
|---|---|
| `/etc/profile.d/99-phosh-debug.sh` 改成 `G_MESSAGES_DEBUG=all` | 已 `cp -a /root/99-phosh-debug.sh.bak-20261129` 还原为 `phosh-rotation-manager,phosh-sensor-proxy-manager` ✅ |
| `/usr/local/sbin/elden-session-user` 末尾 `exec phosh-session` 加 stderr 重定向 | 已 `cp -a /root/elden-session-user.bak-20261129` 还原（`tail -1` = `exec /usr/bin/phosh-session`）✅ |
| `/etc/systemd/system/greetd.service.d/zz-phoc-debug.conf` | 已删除 + `daemon-reload` ✅ |
| `/tmp/phosh-session.log` | 已删除 ✅ |
| phoc 件 | **保留新件**（`500e32cd…`，用户裁决「全部允许」= 允许上机）；回滚命令见 §1 |

恢复后复验：`sha256sum /usr/bin/phoc` = `500e32cd…`、`pgrep -x phoc` 在、`lisgd-edge-swipe` active、`droidloomctl status` = `Android is ready`、`elden-sensorspd` `running/NRestarts=0`、`systemctl --failed` 空。

## 6. 未闭环 / 诚实边界

1. **U3/U4 的数值没取到**（只取到换算式所需的全部真值：scale=3、165 Hz、各阈值常量）。补完只需：开 `G_MESSAGES_DEBUG=all` → 开 foot → 截图定位 OSK 把手 → 拖 → `journalctl -b -o cat | grep pending_accept`。预计 5 分钟。
2. **U6a（单手够不到顶部）** 只能人手指，本轮不做。
3. 未验证 !828 补偿的**主观手感**（需用户）。
4. `PANEL_REFRESH_HZ = 165` 与 lane F 报告 §2 的「60」冲突 —— **以本轮实测 165 为准**（报告该处待 lane H/F 下次修订）。
