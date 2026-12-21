# wayland-nav-device-20261219 — r143 lane A 真机验证脚本（aarch64 phoc v2 + GTK toy + 触摸注入）

本目录只放**设备侧/构建侧脚本副本**（证据与产物在 `out/device-nav-intent-test-20261219/`，
报告在 `reports/device-nav-intent-test-20261219.md`）。r142 的补丁与报告未改。

## 文件

| 文件 | 用途 |
|---|---|
| `build-arm64-clients.sh` | 用 `out/sysroot-sid-arm64` 交叉编 `nav-toy-gtk`、`inject-virtual-swipe`（aarch64） |
| `device-run-headless.sh` | 设备侧 headless phoc + toy + virtual-pointer 边缘滑（不动 `/usr/bin/phoc`） |
| `live-test.sh` | 单脚本版活会话测试（换 phoc + schema → 重启 greetd → toy → uinput 触摸 → 必回滚）；r143 未用（需先解锁锁屏才可见 toy，见下） |
| `stageA-swap-unlock.sh` | 备份/换 phoc + 新 phoc gschema → 重启 greetd → 唤醒 → 真实触摸上滑解锁 → 截图 |
| `stageB-launch-toy.sh` | 以用户 1001 在活会话里 setsid 起 `nav-toy-gtk`（`WAYLAND_DEBUG=1`）并截图 |
| `stageC-swipes.sh` | 三条真实触摸边缘滑（左/右/左）并抓玩具 wire 日志与截图 |
| `stageD-conflict.sh` | 第 4 条：落在既有 edge-swipe 带内（逻辑 x=8）的边缘滑（冲突观察） |
| `stageE-restore.sh` | 杀 toy + 恢复 stock `/usr/bin/phoc` 与 stock phoc gschema + 重启 greetd + 读数 |

## aarch64 phoc 构建配方（在主机，零 root）

```sh
# 源 = r142 已打补丁的树（out/phoc-nav-v2-20261219/phoc-src，phoc 0.59.0 + IME popup + edge-swipe + nav-v2）
# 1) 复制源树 → out/device-nav-intent-test-20261219/phoc-src
# 2) cross 文件 out/device-nav-intent-test-20261219/cross-aarch64-sid.ini（sysroot = out/sysroot-sid-arm64）
export ELDEN_AARCH64_SYSROOT=$PWD/out/sysroot-sid-arm64
export PKG_CONFIG_SYSROOT_DIR=$ELDEN_AARCH64_SYSROOT
export PKG_CONFIG_LIBDIR=$ELDEN_AARCH64_SYSROOT/usr/lib/aarch64-linux-gnu/pkgconfig:$ELDEN_AARCH64_SYSROOT/usr/share/pkgconfig
meson setup out/device-nav-intent-test-20261219/build-arm64 out/device-nav-intent-test-20261219/phoc-src \
  --cross-file out/device-nav-intent-test-20261219/cross-aarch64-sid.ini --wrap-mode=nodownload \
  --buildtype=release -Dembed-wlroots=enabled -Dwlroots:default_library=static \
  -Dwlroots:renderers=gles2 -Dxwayland=disabled -Dtests=false
ninja -C out/device-nav-intent-test-20261219/build-arm64 -j16 src/phoc
```

产物 `7b010f2f…785c`（1,949,608 B，aarch64，静态 wlroots，GLIBC ≤ 2.38，设备 glibc 2.44）。

## 设备侧用法（真机；必须先 `scripts/device-lock.sh -w …` 串行）

1. 打包并 scp 到 `/tmp/navtest-intent/`：`phoc`、`nav-toy-gtk`、`inject-virtual-swipe`、
   `uinput-touch`（`out/tools/uinput-touch`）、`schemas/`（`phoc-src/data/mobi.phosh.phoc.gschema.xml`
   对应的 r142 预编译或现编，**必须含 `hide-cursor-timeout`**）、脚本。
2. `sh /tmp/navtest-intent/stageA-swap-unlock.sh`（备份在设备 `/root/bak-navintent-20261219/`）。
3. `sh /tmp/navtest-intent/stageB-launch-toy.sh` → `stageC-swipes.sh` → 可选 `stageD-conflict.sh`。
4. `sh /tmp/navtest-intent/stageE-restore.sh`（恢复 stock phoc + stock schema + 重启 greetd）。
5. 清理 `/tmp/navtest-intent`、`/tmp/navshot*.png`；备份目录 `/root/bak-navintent-20261219` 可留作回滚点。

## 回滚（设备上 root）

```sh
cp -a /root/bak-navintent-20261219/phoc.stock /usr/bin/phoc.new && chmod 0755 /usr/bin/phoc.new && mv -f /usr/bin/phoc.new /usr/bin/phoc
cp -a /root/bak-navintent-20261219/mobi.phosh.phoc.gschema.xml.stock /usr/share/glib-2.0/schemas/mobi.phosh.phoc.gschema.xml
cp -a /root/bak-navintent-20261219/gschemas.compiled.stock /usr/share/glib-2.0/schemas/gschemas.compiled
systemctl reset-failed greetd && systemctl restart greetd
sha256sum /usr/bin/phoc   # 0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882
```

## 关键发现（详见报告）

- 设备在版 phoc 是 **Debian stock `0.59.0-1`**（无 divert/hold，`/usr/bin/phoc` sha `0f2b6bd8…`），
  其 `mobi.phosh.phoc` gschema 只有 `focus-frame`；r142 源树（`build/phoc-mr-20261128`）多出
  `hide-cursor-timeout` 键 → **直接换二进制会因 schema 缺键启动即退**（第一次活会话尝试实测：greetd
  session opened→closed，已回滚）。要上机必须同时换 phoc gschema（多一个键，兼容）或把补丁
  rebase 到与在版同源的 phoc 树。
- 活会话里 phosh 起在**锁屏**（`向上滑动以解锁`）；不解锁则 toy 窗口在锁屏后面拿不到触摸/焦点。
  解锁用真实触摸上滑（`uinput-touch swipe` 960 2879 → 960 1280）即可。
- 真实触摸（`/dev/uinput` 虚拟触摸屏 → libinput → phoc touch 路径）左/右边缘滑在活会话里完成
  `intent(0)/intent(1)/intent(0)` + `set_availability` 回包；逻辑 x=8（同时落在导航 32px 带与既有
  `PhocGestureEdgeSwipe` 16px 带内）也发了 intent 且未关窗口（本轮未复现冲突，原因未深挖）。
