# T29 U3/U4 缺失半边：`pending_accept` 拐点取到（设备窗 2026-11-30 10:07–10:22 CST）

> 触发：`TASKS/next/T29.md` 2026-11-29 lane F 结论——U3/U4 六项换算值已到手，**唯一没取到的是 `pending_accept`**（上次注入命中的是 quick-settings，不是 OSK 把手）。
> 本报告只补这一项，并把「怎么可靠地摸到 OSK 把手」这件事钉死（11-29 卡了 40 分钟的那一步）。
> 设备实验记录（6 条 `scripts/trial.sh` record）：`reports/trials/20261130T022450Z-t29-u3u4-pending-accept-band40.json`、
> `…022457Z-…band80/band120/band160/fine54-step3px/unfolded-band120.json`（`reports/trials/index.tsv` 尾部 6 行）。
> 状态：**已上机取证（PASS）**；本次设备未重启（`--reset warm`），会话重启 1 次（`greetd`）。
> 需总管收口：本文件尚无领域层引用（T29 行 / `PITFALLS`），按 `.pi/AGENT-OPS.md` §3「报告必须被引用」由总管挂链。

---

## 0. 一句话结论

**`pending_accept` 阈值 = 16 逻辑 px = 48.0 设备 px**（`WLR_RANDR_SCALE=3`），
实测拐点 = 第一个 `|off| ≥ 16.00` 逻辑 px 的 update 触发接受（`pending_accept` 是 **int 截断**，判据是整数 ≥16）；
折叠态与展开态各测一遍，**与源码 `layer-shell-effects.c:22 DRAG_ACCEPT_THRESHOLD_DISTANCE 16` 和 11-29 换算值 48 设备 px 完全一致**。
附带把 **U3（!828 补偿）在设备侧数值验证了**：接受后应用面位移 = `off − accept_off`（无 16 px 跳变）。
11-29 没取到的**根因不是注入不准，而是打到了 OSK 的非把手区**：展开态 OSK 的可拖区是**可见键盘上方那条透明带**（表面顶 274 逻辑 px），见 §4。

---

## 1. 现查环境（与 11-29 记录的三处差异，必须先纠正）

| 项 | 本文实测（2026-11-30 10:07） | 与 11-29 文档的差异 |
|---|---|---|
| 内核 | `7.3.6-debug-vk189-suspend-ga6726a2def8f` | — |
| 面板模式 | `1904x3040 @ 165.000000 Hz`（current） | 一致（11-29 的 165 结论成立） |
| `WLR_RANDR_SCALE` | **3.000000** | 一致 |
| `Transform` | **90**（横屏；布局 = **1013.33 × 634.67 逻辑 px**） | 11-29 未记 transform；**这决定注入坐标映射**，见 §3 |
| **在役 phoc** | `/usr/local/lib/phoc-ime-20261129/phoc`（v0.59.0，8 906 384 B，sha256 `7acff84d046b312ebc574dffb706a96ad77ac8ea937973c84abf20e0d6048415`），经 wrapper `/usr/bin/phoc`（497 B，sha256 `93e9692e…`）以 `LD_LIBRARY_PATH`+`WLR_XWAYLAND` 启动 | **11-29 的 0.46 件 `500e32cd…` 已不在役**（T45/IME lane 换成 0.59 popup 件） |
| 插桩是否在件 | ✅ `strings …/phoc \| grep -c "off %.2f"` = **1**（`%s: off %.2f,%.2f pending_accept %d pending_reject %d state %d`） | 件换了，插桩被 0.59 树重打并保留（含 `!828` 补偿，见 §6） |
| 手势/OSK | `phosh-osk-stevia`（`/usr/local/bin/phosh-osk-stevia --allow-replacement`）、`lisgd-edge-swipe`（system unit）active、`droidloomd` active（`Android is ready`）、`elden-sensorspd`/`iio-sensor-proxy` active、`systemctl --failed` = 0 | — |

> ⚠️ **写 U3/U4 结论时不要再用 11-29 的件的身份字段**：`500e32cd…`/672 456 B 是 0.46 交叉编件，本轮在役件是 0.59 IME 件 `7acff84d…`/8 906 384 B。

## 2. 工具事实修正（0.59 换掉了「开日志」的机制——11-29 的两条结论在 0.59 上不成立）

11-29 报告 §4 写「phoc 没定义 `G_LOG_DOMAIN` ⇒ 必须 `G_MESSAGES_DEBUG=all`，日志不带 `-t phoc`」。本轮实测：

1. **`G_LOG_DOMAIN` 是有的**（`src/layer-shell-effects.c:9 = "phoc-layer-shell-effects"`，`cursor.c:8 = "phoc-cursor"`，`gesture-drag.c:13 = "phoc-gesture-drag"`）。
2. **0.59 多了 `phoc_server_set_log_domains()`**（`src/server.c:928`）→ 调 `g_log_writer_default_set_debug_domains()`；而 `phoc_server_init()`（`server.c:665`）用 **`g_strsplit (getenv("G_MESSAGES_DEBUG"), " ", -1)`**——**按空格切**，不是逗号。
   `debug-control.c:140-148` 把 `log-domains` 属性 `G_BINDING_SYNC_CREATE|BIDIRECTIONAL` 绑到 D-Bus skeleton ⇒ 启动时就把 env 的（空格切好的）值推给 GLib writer，**从此 GLib 自己的 `G_MESSAGES_DEBUG`（逗号分隔、`all`）解析被覆盖**。
   ⇒ 实测：`G_MESSAGES_DEBUG=phoc-layer-shell-effects,phoc-gesture-drag,phoc-cursor`（逗号）在 0.59 上 = **单个不匹配的域 = 0 行日志**；`G_MESSAGES_DEBUG=all` 也无效。
3. **正解 = 运行时 D-Bus 直接设，无需改任何配置文件、无需重开会话**：
   ```
   runuser -u xuqianhui1001 -- env DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus \
     gdbus call --session --dest mobi.phosh.Phoc.DebugControl \
     --object-path /mobi/phosh/Phoc/DebugControl \
     --method org.freedesktop.DBus.Properties.Set mobi.phosh.Phoc.DebugControl \
     LogDomains "<['phoc-layer-shell-effects','phoc-gesture-drag','phoc-cursor']>"
   ```
   属性可在运行时读回（`Properties.Get … LogDomains`），恢复原值同样一条命令。**这是本轮最重要的工具事实**（11-29 为此踩了 40 分钟 + 改 `/etc/profile.d` + 重开会话）。
4. 日志仍进 journal 且**带 `-t phoc`**（`phoc[509672]:`）：`phosh-session` 用 `systemd-cat -t phoc` 起 phoc，`journalctl -b -t phoc` 可直取；`-o cat` 也可（本轮用后者）。
5. 另一个必须打开的调试档（本轮靠它做坐标标定）：`mobi.phosh.Phoc.DebugControl.TouchPoints = true` → phoc 在**注入落点**画标记（`src/touch-point.c:150`），`grim` 截图可直接读出触摸落在哪。用完设回 `false`。

## 3. 注入坐标系标定（transform 90 + scale 3，1 次标定即可复用）

- 面板 native **1904×3040（恒竖）**，`Transform: 90` ⇒ 用户视图是 **3040×1902 设备 px 横屏**，逻辑 1013.33×634.67。
- `tools/uinput-touch` 的 `X Y` 参数 = **面板 raw 轴**（`SW=1904, SH=3042`：`to_x = px*65535/1904`）。**raw 轴与视图轴是交换的**：
  - **raw x（0..1904）↔ 视图竖直**（raw x 小 = 视图上；实测 1700→400 的「上滑」解锁锁屏成功）
  - **raw y（0..3042）↔ 视图水平**（raw y=1520 ≈ 视图 x 中心）
- 换算：**设备 px ÷ 3 = 布局（逻辑）px**；`drag_start` 日志给出的 `(lx, ly)` 可反查映射：
  注入 raw (1885,1520) → `drag_start: 506.855515,627.663483` = `lx≈1520/3`、`ly≈1885/3` ✅（raw y→布局 x，raw x→布局 y）。
- 标定手段（可复用）：`TouchPoints=true` + `long-press` + `grim` → 标记落点 = 注入点（本轮 tp1 实测落点 (1520,1035) 与预期一致）。

## 4. OSK 把手可达性（11-29 失败的根因，也是本轮能取到数的关键）

phoc 侧实测（`phoc-layer-shell-effects` 域日志 + 注入扫描）：

| 事实 | 值 | 来源 |
|---|---|---|
| OSK 层表面几何 | `Geometry changed 0,32 1013x602` | 日志；**表面高 602 逻辑 px（≈1806 设备 px，几乎全屏）**，顶部在设备 y≈98 |
| 折叠 margin | `-587`（`drag_start … margin: -587`）⇒ 折叠时只见表面**顶部 15 逻辑 px = 屏幕底边 45 设备 px** | 日志 |
| drag-mode 枚举 | `full=0 handle=1 none=2`（`protocols/phoc-layer-shell-effects-unstable-v1.xml:239`） | 协议 |
| **折叠态** | `drag-mode=1 (handle)`、`drag-handle=15` ⇒ 只有**屏幕底边那条 45 设备 px 带**可拖 | 日志 `drag-handle …: 15` |
| **展开态** | `drag-mode=1 (handle)`、`drag-handle=274` ⇒ 可拖区 = 表面顶 274 逻辑 px = **设备 y ≲ 920 的「透明带」**（可见键盘上方，视觉上是 foot 终端） | 日志 `drag-handle …: 274` |

**注入扫描（24 设备 px 位移，只够触发 `drag_start` 判据、不足以改变折叠态）**：

| 注入起点（raw x = 视图 y） | 1885 | 110 | 300 | 500 | 800 | 950 | 1015 | 1035 | 1060 | 1300 |
|---|---|---|---|---|---|---|---|---|---|---|
| 出现 `drag_start` 行 | ✅ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |

（该扫描时 OSK 处于**折叠**态 ⇒ 只有底边带命中，其余点属于「σ 在把手外 = 静默 REJECTED，一条日志都不出」。）

⇒ **11-29 的失败解释**：那次在展开态往 `(950,1650)` 附近拖，11-29 日志显示算的是 quick-settings；**即使打中了 OSK，可见键盘区（设备 y≈1019–1902）也不在把手内**：展开态 `sy = y/3 − 32.67`，可见键盘顶 1019 设备 px → `sy≈307 > 274` → `point_is_handle()` 假 → `drag_start` 直接 `REJECTED`（**无任何日志**）。本轮在展开态用 **设备 y=500**（`sy≈134 < 274`）一次命中，`drag_start … margin: 0`。

> 含 UX 含义（留给 U3/U4 的手感结论）：**展开态「下滑收起键盘」只能从键盘上方那条看不见的带子拖起**，可见键盘区拖不动。

## 5. 档位表（每档一次注入；8 设备 px/步；折叠态底边带起手）

起手点固定 `uinput-touch swipe 1885 1520 <1885-N> 1520 <N/8>`（raw：x=1885 底边带内、y=1520 水平中心；向上 = raw x 减小 = `off_y` 负）。
每档前后各一张 `grim`，md5 相同 ⇒ OSK 已回到折叠原位（位移 < `0.3×587` 逻辑 px = 176 逻辑 px 的 unfold 判据，故必回弹）。

| 档位（设备 px） | 步长/步数 | 日志行 | off 序列关键点（逻辑 px） | 状态转移 | 前后 grim md5 | 判定 |
|---|---|---|---|---|---|---|
| **40**（13.3 逻辑） | 8 / 5 | 5 update | −2.67 … **−13.32**（`pending_accept −13`） | 全 **state 1** | 同（`85d403c1…`） | 未跨阈值（阴性对照） |
| **80**（26.7 逻辑） | 8 / 10 | 10 update | … −15.99（`−15`，state 1）→ **−18.65（`−18`）** → −21.31 | 1 →（此处接受）→ **2 DRAGGING** | 同 | **跨阈值** |
| **120**（40 逻辑） | 8 / 15 | 15 update | 同上，逐位一致 | 1 → 2 | 同 | **复现** |
| **160**（53.3 逻辑） | 8 / 20 | 20 update | 同上，到 −53.28 | 1 → 2 | 同 | **复现 + 量到 U3 补偿** |
| **54（3 px/步 = 1.00 逻辑/步）** | 3 / 18 | 18 update | −15.99（`−15`，1）→ **−16.99（`−16`）** → −17.98（`−17`，**2**） | 1 → 2 | 同 | **拐点钉死：16.0 逻辑 px** |
| **展开态 120（向下的正 off）** | 8 / 15 | 15 update | +15.98（`+15`，1）→ **+18.65（`+18`）** → +21.31 | 1 → 2 | — | 展开态同阈值 |

**拐点结论（双单位）**：
- 判据严格边界 = **|off| ≥ 16.0 逻辑 px = 48.0 设备 px**（`pending_accept` 是 `int`：`ABS(int) < 16` 才继续 PENDING ⇒ 触发点是**截断后**的 16）。
- 8 设备 px/步 的观测括号 = `(15.99, 18.65] 逻辑 px` = `(47.97, 55.95] 设备 px`；1.00 逻辑 px/步 的观测括号 = **`(15.99, 16.99] 逻辑 px` = `(47.97, 50.97] 设备 px`** ⇒ 与源码常量 16 一致，残差仅 ±1 逻辑 px（注入量化）。

### 原始 journal 行（`journalctl -b -o short`，逐字）

档位 40（2026-11-30 10:19:17，折叠态底边带）：
```
11月 30 10:19:17 elden phoc[509672]: phoc_draggable_layer_surface_drag_start: 506.855515,627.663483, margin: -587
11月 30 10:19:17 elden phoc[509672]: phoc_draggable_layer_surface_drag_update: off 0.00,-2.67 pending_accept -2 pending_reject 0 state 1
11月 30 10:19:17 elden phoc[509672]: phoc_draggable_layer_surface_drag_update: off 0.00,-5.33 pending_accept -5 pending_reject 0 state 1
11月 30 10:19:17 elden phoc[509672]: phoc_draggable_layer_surface_drag_update: off 0.00,-8.00 pending_accept -8 pending_reject 0 state 1
11月 30 10:19:17 elden phoc[509672]: phoc_draggable_layer_surface_drag_update: off 0.00,-10.66 pending_accept -10 pending_reject 0 state 1
11月 30 10:19:17 elden phoc[509672]: phoc_draggable_layer_surface_drag_update: off 0.00,-13.32 pending_accept -13 pending_reject 0 state 1
```
档位 160 的跨阈值三步（`b160.log`，同一秒内）：
```
phoc_draggable_layer_surface_drag_update: off 0.00,-15.99 pending_accept -15 pending_reject 0 state 1
phoc_draggable_layer_surface_drag_update: off 0.00,-18.65 pending_accept -18 pending_reject 0 state 1   ← |−18|≥16 ⇒ 本行之后 accept_drag()，故本行仍打印接受前的 state 1
phoc_draggable_layer_surface_drag_update: off 0.00,-21.31 pending_accept -21 pending_reject 0 state 2   ← 接受后
```
拐点细档（54 设备 px，10:20:36）：
```
11月 30 10:20:36 elden phoc[509672]: … drag_update: off 0.00,-15.99 pending_accept -15 pending_reject 0 state 1
11月 30 10:20:36 elden phoc[509672]: … drag_update: off 0.00,-16.99 pending_accept -16 pending_reject 0 state 1
11月 30 10:20:36 elden phoc[509672]: … drag_update: off 0.00,-17.98 pending_accept -17 pending_reject 0 state 2
```
展开态（`margin: 0`，起手 raw (500,1520) = 设备 y=500，落在透明带内；向下拖 = `off_y` 正）：
```
phoc_draggable_layer_surface_drag_start: 506.855515,166.481110, margin: 0
phoc_draggable_layer_surface_drag_update: off 0.00,15.98 pending_accept 15 pending_reject 0 state 1
phoc_draggable_layer_surface_drag_update: off 0.00,18.65 pending_accept 18 pending_reject 0 state 1   ← 接受点
phoc_draggable_layer_surface_drag_update: off 0.00,21.31 pending_accept 21 pending_reject 0 state 2
```
展开动作本身（底边带上拖 700 设备 px，10:22:31；步长 35 设备 px = 11.66 逻辑）：
```
phoc_draggable_layer_surface_drag_update: off 0.00,-11.66 pending_accept -11 pending_reject 0 state 1
phoc_draggable_layer_surface_drag_update: off 0.00,-23.31 pending_accept -23 pending_reject 0 state 1
phoc_draggable_layer_surface_drag_update: off 0.00,-34.97 pending_accept -34 pending_reject 0 state 2
```
本 boot 累计（`journalctl -b -o cat | grep -c`）：`pending_accept` **106** 行、`phoc_draggable_layer_surface_drag_start` **8** 行。

## 6. 附带结论：U3（!828 补偿）设备侧数值验证

档位 160 的 `Geometry changed` 与本档 `off` 逐条对齐（折叠态基准几何 y = **619** 逻辑 px）：

| off（逻辑） | `off − accept_off`（`accept_off=−18.65`） | 预期几何 y = 619 + (off−accept_off) | 实测 `Geometry changed` y |
|---|---|---|---|
| −23.98 | −5.33 | 613.67 | **613** |
| −26.64 | −7.99 | 611.01 | **611** |
| −29.30 | −10.65 | 608.35 | **608** |
| −31.97 | −13.32 | 605.68 | **605** |
| −34.63 | −15.98 | 603.02 | **603** |

⇒ 接受后位移**从接受点起算**，没有「16 逻辑 px（48 设备 px）跳变」⇒ **`!828` 补偿在 0.59 在役件里生效**（旧行为在第 1 个接受帧会有 619→600 的 19 逻辑 px 跳）。
`pending_reject` 全程 0（纯竖直注入），`DRAG_REJECT_THRESHOLD_DISTANCE 24` 本轮未专门复测（见 §8）。

## 7. 系统改动与恢复（全部已复验）

| 改动 | 恢复 | 复验 |
|---|---|---|
| `/home/xuqianhui1001/.phoshdebug`（`export G_MESSAGES_DEBUG=phoc-…,phoc-…`，本轮试的 env 路线，事后证明 0.59 无效） | **已删除** | `ls` → No such file |
| phoc `DebugControl.LogDomains`（运行时 D-Bus，非文件） | 设回原值 `['phosh-rotation-manager,phosh-sensor-proxy-manager']` | `Properties.Get` 读回一致；静音复验：注入 1 次触摸后 `pending_accept` 计数 **106 → 106** |
| `DebugControl.TouchPoints` = `true`（坐标标定用） | 设回 `false` | 读回 `false` |
| `gsettings org.gnome.desktop.session idle-delay` 300 → 0（防 5 min 灭屏，见 §8-6） | 设回 **300** | `gsettings get` = `uint32 300` |
| 会话重启 1 次（`systemctl restart greetd`，新 phoc pid 509672；11-29 的 `.phoshdebug` 路线需要它，本轮前期走错） | 无需再重启（环境变量对在役 phoc 无害，下次会话自然消失） | `greetd=active`、`grim` OK、`droidloomctl status` = `Android is ready` |
| `foot` 窗口（造 OSK 用） | `pkill -x foot`（**未** `pkill phosh-osk-stub/stevia`，规避 `PITFALLS #756`） | `foot` 进程数 0，OSK 仍在（pid 509940） |
| 二进制/配置/分区 | **零改动**（`/usr/bin/phoc`、`/etc/profile.d`、greetd drop-in 都没碰；`PITFALLS #756` 与 `#783` 的禁区未触碰） | `sha256sum /usr/bin/phoc` = `93e9692e…`（= 开工前） |

收尾读数（2026-11-30 10:25:27 CST）：`wlr-randr` → `Enabled: yes` / `1904x3040 @165.000000 (current)` / `Transform: 90` / `Scale: 3.000000`；
`greetd, lisgd-edge-swipe, droidloomd, elden-sensorspd, iio-sensor-proxy` 全 active；`systemctl --failed` = **0**；`grim` 出图（md5 `f1c9cfefdfcc…`）；
`phoc 509672` / `phosh 509765` / `phosh-osk-stevia 509940`。

## 8. 未闭环 / 诚实边界

1. **展开态把手「上边界」未逐点扫**：只验证了设备 y=500 命中、y∈{950,1015,1035,1060,1300,1500} 不命中（后者是**折叠态**扫描 + 展开态单点），y≈98–480 未逐点确认；`handle=274` 是从日志读的客户端值，非协议探针验证。
2. `pending_accept` 的**严格边界**是 16.0 逻辑 px，但注入量化到 1.00 逻辑 px/步 ⇒ 无法分辨 16.00 vs 16.9（对 48 设备 px 的结论无影响）。
3. **U4（step = 3 设备 px/步的 margin 量化）本轮没测**：需要 phosh 应用侧（`layer-shell` 的 `set_margins` 输入序列）日志，超出「phoc 注入面」；11-29 的 3 px/步仍是换算式，未上机量化。
4. **错向拒绝 24 逻辑 px（72 设备 px）未复测**（纯竖直/纯水平注入都没有 `pending_reject` 非零样本）。
5. 每档注入都会新建一个 uinput 节点（phoc 每次 `Mapping touch device elden-virtual-touch to DSI-1` + 一次 `Input output mappings changed`）；对本测量无影响，但会刷爆 journal（配合 iio-sensor-proxy 的 20 Hz 日志，本 boot 已 65 万行）。
6. **下一轮设备窗先做**：`gsettings set org.gnome.desktop.session idle-delay 0` —— 5 min idle 后 phoc 报 `Touch event ignored since output 'DSI-1' is disabled.`，注入被整条丢弃（本轮踩了一次，误以为域没开）。
7. 屏上人目视手感（U3 补偿后的主观「不跳」）仍待用户；本报告只给数值。

## 9. 复现（最小）

```bash
# 0) 防灭屏（结束记得设回 300）
runuser -u xuqianhui1001 -- env DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus \
  XDG_RUNTIME_DIR=/run/user/1001 gsettings set org.gnome.desktop.session idle-delay 0
# 1) 打开 phoc 调试域（运行时 D-Bus；不要用 G_MESSAGES_DEBUG，见 §2）
runuser -u xuqianhui1001 -- env DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus \
  gdbus call --session --dest mobi.phosh.Phoc.DebugControl --object-path /mobi/phosh/Phoc/DebugControl \
  --method org.freedesktop.DBus.Properties.Set mobi.phosh.Phoc.DebugControl \
  LogDomains "<['phoc-layer-shell-effects','phoc-gesture-drag','phoc-cursor']>"
# 2) 造 OSK（foot 一开就请求 text-input）
cd /home/xuqianhui1001 && runuser -u xuqianhui1001 -- env HOME=/home/xuqianhui1001 \
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 setsid -f foot
# 3) 折叠态把手 = 屏幕底边 45 设备 px：raw (1885,1520) 向上拖 N 设备 px
N=54; /usr/local/bin/uinput-touch swipe 1885 1520 $((1885-N)) 1520 $((N/3))
# 4) 取数与判读
journalctl -b -o cat --since "-5 s" | grep -E 'drag_start|pending_accept'
```
