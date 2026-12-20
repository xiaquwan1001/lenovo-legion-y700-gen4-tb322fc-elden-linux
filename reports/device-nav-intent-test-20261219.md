# 真机验证：phoc v2 `wp_navigation_intent_v1` 原型在 TB322FC/elden 上（r143 lane A，2026-12-19）

## 结论（先）

- **真机闭环达成（活 phoc 会话 + 真实触摸屏事件路径）**：交叉编出 aarch64 phoc v2（
  `7b010f2f…785c`），临时替 `/usr/bin/phoc` 并补新版 `mobi.phosh.phoc` gschema 后重启 greetd，
  在**真实 phosh 会话**里跑 `nav-toy-gtk`：`wp_navigation_intent_manager_v1` global 出现、toy
  `bound wp_navigation_intent_v1`（`manager=present nav_object=bound`），三条**经 `/dev/uinput`
  虚拟触摸屏 → libinput → phoc touch 路径**的边缘滑拿到
  `intent(0)/intent(1)/intent(0)`，toy 切页并回包 `set_availability(0,1)/(0,0)`（wire 证据在
  `out/device-nav-intent-test-20261219/device-logs/toy-live-page.log`，截图 `shotB/C/D.png`）。
- **设备已完全恢复安全态**：`/usr/bin/phoc` sha 回 `0f2b6bd8…c882`（恢复后与基线逐字节一致），
  phoc gschema/`gschemas.compiled` 均回原 sha，`systemctl --failed`=0，phoc/phosh 各 1 个、无 toy
  残留进程，`divert=0 / hold=0`（与基线一致），`uname -r` 原内核，ssh 在线，P40 未碰。
- **两条真机新发现（写进 §4）**：
  1. 在版 phoc 是 **Debian stock 0.59.0-1**（不是自编件，无 divert/hold）；r142 源树
     （`build/phoc-mr-20261128`）比在版 gschema 多一个 `hide-cursor-timeout` 键 ⇒ **只换二进制
     会因 `Settings schema 'mobi.phosh.phoc' does not contain a key named 'hide-cursor-timeout'`
     启动即退**（第一次活会话尝试实测到此错，已自动回滚）；必须连 phoc gschema 一起换（或把补丁
     rebase 到与在版同源树）—— 这是后续上机/上游化都要背的债。
  2. 活会话启动后 phosh 在**锁屏**（截图 `shot_now.png`：「向上滑动以解锁」）；不解锁时 toy 窗口在
     锁屏后面，拿不到触摸/焦点（第一次 4 次 swipe 零 intent 即此因）。用真实触摸上滑解锁后才通。
- 未闭项：**真手指按玻璃**未做（本轮用 `/dev/uinput` 合成触摸屏，走的是与面板同一 libinput→phoc
  touch 栈，但不是物理面板事件）；patched-GDK client（`nav-gdk-client`）只有 x86 构建，arm64
  未验（本轮用自绑协议的 `nav-toy-gtk`）。用户 2–3 步真手指复核见 §7（可选，不阻塞结论）。

## 1 设备现态（真机，读于本次开工 22:0x，`device-lock` + `device-ctl who`）

```text
timeout -k 5 20 scripts/device-lock.sh -w 120 scripts/device-ctl who
→ 在线（Linux） 内核=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb host=elden
  adb 侧仅 P40pro（他人机，全程零动作）
ssh root@192.168.7.1：/usr/bin/phoc sha256=0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882
  (1,775,992 B，dpkg phoc 0.59.0-1，无 phoc.dpkg-dist / 无 divert / hold=0 / 无 /opt/elden-phoc-059)
  libc=GLIBC 2.44；libgtk-4-1 4.24.1；session 用户 xuqianhui1001；/run/user/1001/wayland-0；
  phoc=1、phosh=1、systemctl --failed=0；面板 1904x3040、Scale 3.199219、Transform normal
  uid1001 会话在锁屏（截图 out/…/device-logs/shot_now.png，解锁前）
```

基线读数存档：`out/device-nav-intent-test-20261219/device-logs/00-baseline.txt`。
全程设备操作在 `scripts/device-lock.sh -w …` 串行下执行；临时件只落 `/tmp/navtest-intent`。

## 2 构建（主机，零 root、零网络）

- 源 = r142 已打补丁树副本 `out/phoc-nav-v2-20261219/phoc-src` → `out/device-nav-intent-test-20261219/phoc-src`
  （未改 r142 任何文件）。cross 文件 `out/device-nav-intent-test-20261219/cross-aarch64-sid.ini`
  （`sysroot=out/sysroot-sid-arm64`，wayland-protocols 1.50、gtk4 4.24.1、glib 2.90）。
- phoc aarch64（`embed-wlroots=enabled` 静态 wlroots 0.20.2 + gles2、xwayland disabled）：
  `meson setup` rc=0，`ninja src/phoc` **528/528**、rc=0（3 条 warning 均为既有
  `input-popup.h`/`input-method-relay.h` redundant declaration，与 nav 新文件无关）。
  产物 `build-arm64/src/phoc` **1,949,608 B、sha256 `7b010f2f63b246e86eaa93d2c8d5d72314d840a0fab478dd1dd356016a58785c`**、
  aarch64、**GLIBC ≤ 2.38**（设备 2.44）、NEEDED 33 项（无 libwlroots，wlroots 已静态链入）、
  `strings | grep -c wp_navigation_intent_manager_v1`=3、`phoc-navigation-intent` / `phoc-gesture-edge-swipe` 均在。
  日志：`out/…/meson-setup.log`、`out/…/ninja-phoc-arm64.log`。
- 客户端：`build-arm64-clients.sh` 交叉编 `arm64/nav-toy-gtk`（`928237228e…78e9`）与
  `arm64/inject-virtual-swipe`（`23edc87f83…dbd1`），均 GLIBC ≤ 2.34。设备无 dev 头/编译链，
  故全部主机交叉编；设备侧只跑二进制。产物清单 `out/…/SHA256SUMS`、`needed-phoc.txt`。
- 注：patched-GDK client（`patches-userland/wayland-nav-gdk-client-20261219`）依赖 x86 主机
  patched GTK build（`out/wayland-nav-gdk-20261219/build-host`，带 rpath 到主机库），没有 arm64
  等价件；本轮真机客户端用**自绑协议**的 `nav-toy-gtk`（plain GTK 4.24，与设备 libgtk-4 同版）。

## 3 真机阶段 1：设备上 headless phoc + toy + 虚拟指针（零 `/usr/bin/phoc` 改动）

命令：`device-run-headless.sh`（`/tmp/navtest-intent`，`WLR_BACKENDS=headless`、独立 socket
`navtest-1`、`GSETTINGS_SCHEMA_DIR=schemas`、`DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/nobus`）。
日志：`out/…/device-logs/07-headless-roundtrip.log`（另见 01/02/06 探测）。

```text
phoc 真机 headless 起在 Adreno GPU：EGL driver name: msm, GL renderer: Adreno (TM) 830, Mesa 26.3.2-2
toy wire：wl_registry#2.global(11, "wp_navigation_intent_manager_v1", 1)
  -> wp_navigation_intent_manager_v1#60.get_navigation_intent(new id wp_navigation_intent_v1#71, wl_surface#32)
  -> wp_navigation_intent_v1#71.set_availability(0,0) / set_availability(1,1)
  ** Message: bound wp_navigation_intent_v1 for window surface / post-start check: manager=present nav_object=bound
  wp_navigation_intent_v1#71.intent(0) → ** Message: intent: back
  wp_navigation_intent_v1#71.intent(1) → ** Message: intent: forward → set_availability(0,1) / (1,1)
  wp_navigation_intent_v1#71.intent(0) → ** Message: intent: back → set_availability(0,0) / (1,1)
phoc 侧（G_MESSAGES_DEBUG=phoc-navigation-intent）：
  navigation gesture started at 8.0,360.0 (direction 0) → ended (client reports unavailable); sending intent
  navigation gesture started at 1272.0,360.0 (direction 1) → ended (available); sending intent
  navigation gesture started at 8.0,360.0 (direction 0) → ended (available); sending intent
```

这一步证明 **arm64 二进制在真机内核/库/GPU 上可跑、协议 global+往返成立**；输入是 wlroots
`zwlr_virtual_pointer_v1`（指针路径，不触真触摸栈）。踩坑记录：设备上 GTK app 若无有效 session
bus，`GApplication` 会停在 D-Bus 自动拉起（toy 零输出仍存活）；置 `DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/nobus`
后正常（06/07 日志对照）。

## 4 真机阶段 2：活 phoc 会话 + 真实触摸屏事件（受控替换 + 回滚）

**备份（设备 `/root/bak-navintent-20261219/`，均先 sha 后动）**

| 件 | 备份路径 | sha256 |
|---|---|---|
| `/usr/bin/phoc`（stock） | `phoc.stock` | `0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882`（1775992 B） |
| `/usr/share/glib-2.0/schemas/mobi.phosh.phoc.gschema.xml` | `mobi.phosh.phoc.gschema.xml.stock` | `5bbd6e52b3574ac208983accec050c636ba3bd84e737ef21b84d2116efeaae7b` |
| `/usr/share/glib-2.0/schemas/gschemas.compiled` | `gschemas.compiled.stock` | `7333a600ce20ee75a011f884f6fbbb3d64612a242959df6df41447cb1348df02` |

**第一次尝试（失败+已回滚，留档 `12-live-run.log`）**：仅换 `/usr/bin/phoc` → greetd session
opened→closed，journal：`Settings schema 'mobi.phosh.phoc' does not contain a key named
'hide-cursor-timeout'`；45 s 未起 phoc/phosh → 脚本 trap 自动恢复，`restored_sha=0f2b6bd8…c882`、
`failed=0 phoc=1 phosh=1 wayland=/run/user/1001/wayland-0`、`uname` 原内核。回滚链实测有效。

**第二次尝试（stageA–E，见 `patches-userland/wayland-nav-device-20261219/`）**：换 phoc +
phoc gschema（只多 `hide-cursor-timeout` 键，`gsettings list-keys` = `focus-frame,hide-cursor-timeout`）
→ `systemctl restart greetd` → 7 s 起会话（`phoc=1 phosh=1 failed=0`）→ `elden-wake` 唤醒 →
`uinput-touch swipe 960 2879 960 1280 20`（逻辑 300,900→300,400）**真实触摸上滑解锁** →
截图 `shotA.png`（phosh 应用网格）→ 用户 1001 `setsid` 起 toy（`WAYLAND_DEBUG=1`，`shotB.png`
显示 toy 窗 `page 0 (back unavailable) back=unavailable forward=available / protocol object bound`，
蓝框=焦点，占据逻辑约 x 102–491 / y 361–606）。

真实触摸事件（`/dev/uinput` 虚拟触摸屏 `VS_W=1904 VS_H=3040`，native = 逻辑×3.199219）与读数
（`23-stageC.log`、`24-stageD.log`、`toy-live-page.log`）：

| # | 逻辑起→止（x,y） | native 起→止 | 落点带 | 结果（toy wire/log） |
|---|---|---|---|---|
| 1 | (20,500)→(400,500) | 64,1600→1280,1600 | 仅 nav back 带(<32)，避开既有 edge-swipe 16px | `22:18:06.375 intent(0)` → `intent: back`（page0 夹紧，无回包） |
| 2 | (575,500)→(200,500) | 1840,1600→640,1600 | 仅 nav forward 带（距右缘 20.1px） | `22:18:09.324 intent(1)` → `intent: forward`；toy page0→1：`set_availability(0,1)`、`set_availability(1,1)` |
| 3 | (20,500)→(400,500) | 64,1600→1280,1600 | 仅 nav back 带 | `22:18:12.276 intent(0)` → `intent: back`；toy page1→0：`set_availability(0,0)`、`set_availability(1,1)` |
| 4 | (8,500)→(400,500) | 26,1600→1280,1600 | nav(<32) 与既有 `PhocGestureEdgeSwipe`(≤16) **重叠** | `22:18:24.841 intent(0)` → `intent: back`；`toy_after=1`，`shotD.png` 窗口仍在（page 0） |

即：**真实触摸的请求-事件-回包双向闭环在真机活 phosh 会话完成**，且第 4 条未观察到
`on_edge_swipe_back` 关窗（本轮未复现冲突；机制未深挖，列未闭项）。phoc debug 行本轮未抓到
（greetd 起的 phoc 无 `G_MESSAGES_DEBUG=phoc-navigation-intent`，未改会话脚本）；intent 证据来自
toy 侧 `WAYLAND_DEBUG=1` 的 wire 行与 g_message，足够定位。

## 5 回滚与收尾恢复（`stageE-restore.sh`，设备 22:18–22:19）

```text
toy_after_kill=0
restored_phoc_sha=0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882
restored_schema_sha=5bbd6e52…eaae7b  /usr/share/glib-2.0/schemas/mobi.phosh.phoc.gschema.xml 7333a600…48df02  /usr/share/glib-2.0/schemas/gschemas.compiled
schema_keys=focus-frame,        （回 stock 单键）
failed=0 phoc=1 phosh=1 wayland=/run/user/1001/wayland-0
uname=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb
divert=0 hold=0
```

清理：`rm -rf /tmp/navtest-intent /tmp/navshot*.png /tmp/toy*.b64 /tmp/navtest-bundle.tgz`；
`/tmp/navtest-intent` 已不存在；`/root/bak-navintent-20261219/`（三件备份）保留作回滚点，可随时按
`patches-userland/wayland-nav-device-20261219/README.md`「回滚」段恢复（逐条命令 + sha 判据）。
收尾再验：`26-final-state.log` 与 `scripts/device-ctl who` → 在线（Linux，原内核），P40 未动。

## 6 产物

- 报告：本文件。
- 证据/产物：`out/device-nav-intent-test-20261219/`（`build-arm64/src/phoc`、`arm64/{nav-toy-gtk,inject-virtual-swipe}`、
  `device-logs/00..26-*.log`、`shotA/B/C/D.png`、`toy-live-page.log`、`screens`、`SHA256SUMS`、`navtest-bundle.tgz`）。
- 脚本副本 + 配方/回滚：`patches-userland/wayland-nav-device-20261219/`。
- 未改 r142 补丁/报告；零外发；未碰 P40；设备单资源串行（device-lock）。

## 7 真手指复核（可选，2–3 步；本轮未做物理手指）

前提：设备在线、当前会话在锁屏；用交付脚本（或 `README.md` 命令）在不破坏在版件下做：
1. 按 `patches-userland/wayland-nav-device-20261219/README.md` 把 bundle 放 `/tmp/navtest-intent/`
   并跑 `stageA-swap-unlock.sh`（备份/换 phoc+gschema → 重启 greetd → 唤醒 → 上滑解锁）。
2. `stageB-launch-toy.sh` 起 toy（屏幕出现 `nav-toy-gtk`「page 0 … protocol object bound」）；
   用**真手指从左边缘（32 逻辑 px ≈ 102 物理 px 内）向右横滑约 1/4 屏宽**：预期 toy 页从
   0→（back 在 page0 夹紧，不翻页）；再从**右边缘**向左滑：预期 toy 跳到 page 1 并日志
   `intent: forward` + `set_availability(0,1)`；再从**左边缘**向右滑：预期回 page 0 + `set_availability(0,0)`。
3. 结束跑 `stageE-restore.sh`（恢复 stock phoc+gschema、重启 greetd），核对
   `sha256sum /usr/bin/phoc` = `0f2b6bd8…c882`、`systemctl --failed`=0。

## 8 风险 / 未闭项（诚实边界）

- 输入为 `/dev/uinput` 虚拟触摸屏（与面板事件同一 libinput→wlroots touch→`PhocGestureSwipe` 路径），
  **不是物理玻璃手指**；物理手指与触摸屏固件/坐标标定（含 edge 32px）未验。
- 活会话 phoc debug 未开（未改 `/usr/local/sbin/elden-session-user`）；phoc 侧 `send_intent` 日志本轮缺，
  证据为 toy wire。真手指复核时可临时加 `G_MESSAGES_DEBUG`（需另走受控改动）。
- 既有 `PhocGestureEdgeSwipe` 与 nav 边缘带重叠（<16 vs <32）本轮实测仍发 intent 且不关窗，但不代表
  其它手势/多指/取消路径；上游化前应明确「由谁消费边缘手势」。
- r142 源树比在版 phoc gschema 多 `hide-cursor-timeout` ⇒ 上机必须同步 phoc gschema（本轮已按
  backup/restore 处理）；若未来要直接部署在版同源件，需把 nav 补丁 rebase 到设备同版本源树。
- `nav-gdk-client` 未 arm64 验（依赖 patched GTK 主机 build）；真机只验了协议层 + 自绑 GTK client。
- 未测 `navigation_intent_exists` 冲突分支、多 surface、IME popup surface、物理触摸 cancel。

## 9 复现（关键命令）

```sh
# 构建（主机；phoc 见 patches-userland/wayland-nav-device-20261219/README.md 配方）
bash out/device-nav-intent-test-20261219/build-arm64-clients.sh
# 设备侧（全部经 device-lock；scp bundle 到 /tmp/navtest-intent 后按序 sh stageA/B/C/D/E）
scripts/device-lock.sh -w 300 bash -c 'scp out/device-nav-intent-test-20261219/navtest-bundle.tgz out/tools/uinput-touch root@192.168.7.1:/tmp/navtest-intent/ && ssh root@192.168.7.1 "sh /tmp/navtest-intent/stageA-swap-unlock.sh"'
# 自检 gate
bash .pi/plans/2026-12-19-r143.gate.sh --lane A
```
