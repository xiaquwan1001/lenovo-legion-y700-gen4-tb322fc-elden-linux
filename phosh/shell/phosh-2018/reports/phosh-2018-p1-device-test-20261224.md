# phosh !2018 P1 真机验证（2026-12-24）

- 状态：**真机核心路径 PASS**（横屏全屏 app 前台置 `suggestion-inhibited=TRUE` 并释放传感器/清建议；离开恢复；mode 不变）。
- 源树 commit：`7da0e3d7a5358367fba1fb758541858823c55b98`（父 `563876e6`，fork 分支 `rotation-suggestion`）；**已 push 到 `origin/rotation-suggestion`（`git ls-remote` 命中 `7da0e3d7…`，MR !2018 head 已更新）**。
- 被测二进制：`device/out/phosh-2018-20261224/phosh-2018-p1-7da0e3d7`，sha256 `b1b9a8f01fef673ec3380d348dd20a5010ad523019794462b440e3b2205a58a3`（10,913,496 B）。
- 测试脚本：`phosh/shell/phosh-2018/scripts/phosh-2018-p1-device-test.sh`（可复跑；自动部署/断言/恢复 stock）。
- 原始产物：`phosh/reports/artifacts/phosh-2018-p1-device-test-20261224T071312Z/{journal.txt 369 行, summary.txt}`。
- 设备/环境：TB322FC/elden，kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；`phosh-install.sh --install` 走 dpkg-divert + apt-mark hold；`.phoshdebug` 开 `G_MESSAGES_DEBUG=all`；未写 boot/GPT/分区。

## 1. 方法（自动化，无人工触屏）

1. 部署 P1 件并重启 greetd；等待**旧 phosh 退出且新 phosh pid 唯一稳定**（避免抢到旧 pid）。
2. `wtype -k space` 解锁（`require-unlock=false`；`log` 出现 `Removing PHOSH_STATE_LOCKED`；没有用 gdb 直调解锁——实测会引起 `gtk_cairo_should_draw_window` assertion 导致 phosh 退出）。
3. `gsettings` 置 `orientation-lock=false`；gdb 调 `phosh_rotation_manager_set_mode($rm, 2)` 置 `SENSOR_SUGGEST`（仅注入 mode；不注入 `suggestion-inhibited`，由 P1 shell 计算）。
4. `wlr-randr --output DSI-1 --transform 270` 置横屏（主屏原生 1904×3040，tilted 后可见 3040×1904；journal `Primary monitor ... transform is 3`）。
5. 启动独占全屏 app：设备侧 GTK4 `Gtk.ApplicationWindow.fullscreen()`（app_id `io.elden.P1FullscreenTest`，窗口标题 `P1 fullscreen test`；phosh 日志 `Got toplevel ...` + `has state 2/3`）。
6. 关闭 app；每一步用 gdb 读 `PhoshRotationManager` 字段 + journal debug 断言；结束后恢复 stock phosh/divert/hold/debug env/orientation-lock。

## 2. 读数（`summary.txt` / `journal.txt`）

| 阶段 | shell 日志 | gdb state | 判读 |
|---|---|---|---|
| 基线（无全屏 app，横屏） | （初始无 inhibit 日志） | `STATE mode=2 claimed=1 desired=1 lock=0 inhibited=0 blanked=0 shell=0` | 基线 PASS：mode SENSOR_SUGGEST、已 claim、inhibited=0 |
| 全屏 app 前台 | `15:13:54.050624 Rotation suggestion inhibited: 1 (landscape: 1)`; `15:13:54.050633 Claiming accelerometer: 0`; `15:13:54.058374 Released accelerometer` | `STATE mode=2 claimed=0 desired=0 lock=0 inhibited=1 blanked=0 shell=0` | **fullscreen=PASS**：shell 计算 inhibited=1、释放传感器、mode 仍 2 |
| 关闭全屏 app 后 | `15:13:56.554837 Rotation suggestion inhibited: 0 (landscape: 1)`; `15:13:56.554845 Claiming accelerometer: 1`; `15:13:56.570573 Claimed accelerometer`; `15:13:56.870706 Rotation suggestion: right-up` | `STATE mode=2 claimed=1 desired=1 lock=0 inhibited=0 blanked=0 shell=0` | **after_close=PASS**：inhibited 归 0、重新 claim、建议恢复；mode 仍 2 |

- 计数：`inhibit_on=1 inhibit_off=1 released=1 failed_claim=0 stale=0 accepted=0`。
- 汇总判定：`baseline PASS / fullscreen PASS / after_close PASS / RESULT=PASS`（脚本 rc=0）。
- 恢复核验：`restore=OK stock_sha=8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e`；`dpkg-divert --list` 计数 0、`apt-mark showhold` phosh 计数 0；`orientation_lock_restored=false`；设备侧临时件已清。

## 3. 未覆盖 / 残项

- 真机只跑了核心正向链路（无全屏基线 → 横屏全屏 app 抑制+释放 → 关闭恢复）；非全屏/竖屏/锁屏/overview 等由离线单测覆盖（`rotation-suggestion` TAP 20/20），未逐个真机场景验证。
- 全量 meson test 已补跑（见 §4）：标准 dispatcher 环境 **28/50**（22 项为缺 DISPLAY/XDG_RUNTIME_DIR 与 xmlstarlet）；临时夹具加 `DISPLAY=127.0.0.1:99`（host Xvfb）+ `XDG_RUNTIME_DIR=/tmp/phosh-rt` 后 **46/50**，余 4 项在基线 P0 `563876e6` 上同样 4/4 失败（环境既有：camera-manager PipeWire client.conf 缺失、search-provider chroot 无 uid1000 passwd 记录、util bwrap/glycin 在 chroot 失败、check-deprecated-ui-props 缺 xmlstarlet）⇒ **P1 相关测试（rotation-suggestion/rotate-button-geometry 等）均通过，未见 P1 回归**。
- `7da0e3d7` 已 push 到 fork branch `origin/rotation-suggestion`；MR !2018 描述仍待用户批准后更新（外发草稿 `phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/mr-description.md` 需补 P1 口径）。
- 首轮/中间 3 次尝试未纳入正式读数（原因分别为：测试期间外部触屏/快速设置导致失焦、等待 phosh 重启抢到旧 pid、gdb 直调解锁触发 phosh assertion 退出）；脚本已修：稳定新 pid 检测、`wtype space` 解锁、状态断言、结束时恢复原锁与临时件清理。

## 4. 全量 meson test（2026-12-24，chroot / qemu-aarch64）

| 运行 | 环境 | 结果 | 原始日志 |
|---|---|---|---|
| 标准 dispatcher（`env -i`，无 DISPLAY/XDG_RUNTIME_DIR） | `elden-chroot-build` 50 个 test | **Ok 28 / Fail 22**：21 个 GTK 测试 `cannot open display`（`Gdk-DEBUG: XDG_RUNTIME_DIR is invalid or not set` + `Gtk-WARNING cannot open display`），1 个 `check-deprecated-ui-props` 缺 `xmlstarlet` | `artifacts/phosh-2018-p1-full-meson-20261224/full-meson-standard-env.log` |
| 临时测试夹具（仅改 `/tmp` 副本 `tests/meson.build` 注入 `DISPLAY=127.0.0.1:99` + `XDG_RUNTIME_DIR=/tmp/phosh-rt`；host 起 Xvfb :99） | 同上 50 个 test | **Ok 46 / Fail 4**：`camera-manager`（PipeWire `client.conf` 缺失）、`search-provider`（dbus-daemon 查 uid1000 失败）、`util`（glycin bwrap `--unshare-all` 在 chroot 失败）、`check-deprecated-ui-props`（缺 `xmlstarlet`） | `.../full-meson-xvfb-env.log`、`.../testlog-xvfb-env.txt` |
| 基线对照（P0 `563876e6` 同夹具，只跑上述 4 项） | 同 env | **Ok 0 / Fail 4**（与 P1 完全相同四项失败） | `.../baseline-563876e6-4tests.log` |

- 结论：P1 改动的 `rotation-suggestion` 20/20 TAP 全 ok、`rotate-button-geometry` OK，全量其余可运行测试均通过；4 项失败为 chroot 环境缺口且在 P0 基线复现，不是 P1 回归，需补 chroot 包/用户记录/嵌套 bwrap 权限后才能全绿。
