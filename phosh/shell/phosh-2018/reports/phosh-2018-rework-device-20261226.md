# phosh !2018 重做分支（b92b97a5）真机测试报告（2026-12-26）

**结论（数字）**：重做分支 `rotation-suggestion-rework` head `b92b97a5`（4 commits）在 TB322FC/elden 上**已上机**；自动阶段 **7/7 PASS**（基线 / 传感器建议 hold+expire / 建议接受 / 全屏 inhibit / 关闭恢复 / 进程唯一 / critical=0），脚本 rc=0，`RESULT=PASS`。恢复 stock **8/8 项校验通过**（sha `8f6dc44b…`、pids=1、divert=0、hold=0、debugenv=0、无残留件、greetd active、orientation-lock 复原 true）。**未上机**：物理旋转（人工转机身）与按钮真实触摸 tap；**未证实**：锁屏/overview/竖屏全屏/maximized/SENSOR 档等 inhibit 边界、app 切换瞬间一帧抖动、物理方向滞后。

- 任务：`t-20261226-9ffd1a`（`device:1` 锁；claim 02:44:16Z，done 时释放）
- 设备：TB322FC/elden，Linux b 槽（`device-ctl who`：在线（Linux）），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`
- 被测件：`device/out/phosh-2018-rework-20261226/phosh-2018-rework-b92b97a5`（10,941,608 B，aarch64 ELF，`with debug_info, not stripped`），sha256 `d59c020d0d730da656eb56aaff86f17425aa792afa977411973c0dbe63c0845f`
- 源树：`/tmp/phosh-2018-rework-20261226` head `b92b97a504e9a3e8c273cea70d9cde8636c3abb6`（4 commits：`4f7558e1` guard async、`c372b25d` sensor-suggest、`64bb05f7` rotate-button、`b92b97a5` fullscreen inhibit）
- 测试脚本：`phosh/shell/phosh-2018/scripts/phosh-2018-rework-device-test.sh`（本轮新增；由 `phosh-2018-p1-device-test.sh` 适配，新增 rotate-button 读/接受两步）
- 原始产物：`phosh/reports/artifacts/phosh-2018-rework-device-20261226/`
  - `summary.txt` / `journal.txt`（正式 run3，journal 490 行）/ `run3-console.log`
  - `build-b92b97a5.log`、`restore-verification.txt`
  - 失败排障留档：`run1-*.log`、`run2-*.log`（均为脚本/测试夹具问题，非被侧缺陷，见 §4）
- 全程未 push、未改 MR/issue/评论；未写分区/GPT/boot 槽/固件；未 fastboot/kexec/EDL；未在设备编译。

## 1. 被测件（重建，因为仓库内没有本分支产物）

报告 `phosh-2018-rework-20261226.md` 记的 chroot 目录 `/opt/elden/arm64-sid/build-phosh-fork` 当时实际停留在 commit 3（`64bb05f7`，源码 diff 确认无 `suggestion_inhibited`），不是 head。按仓内既有入口对 `/tmp/phosh-2018-rework-20261226`（head `b92b97a5`）重建：

```
NAME=phosh-2018-rework bash phosh/scripts/build-phosh-fork-tests.sh /tmp/phosh-2018-rework-20261226
```

- 结果：rc=0，ninja **1025/1025**，meson test `rotation-suggestion` OK、`rotate-button-geometry` OK（**Ok 2 / Fail 0**，`RESULT: PASS`）→ `build-b92b97a5.log`
- 一致性：`diff -r --brief` chroot 源树 `src/`、`tests/` 与 `/tmp/phosh-2018-rework-20261226` **零差异**；chroot build 输出 `.../build/src/phosh` sha256 = `d59c020d…`（与部署件一致）
- 符号确认（供 gdb 断言）：`phosh_rotation_manager_set_suggestion_inhibited`、`phosh_rotation_suggestion_should_inhibit`、`PhoshRotateButton button_clicked`、`PhoshRotationManager.{mode,claimed,desired_claim,orientation_locked,suggestion_inhibited,blanked}`、`PhoshShellPrivate.rotate_button` 均在 debug info 中可解析

## 2. 方法（全自动，无人工触屏）

经 `device/scripts/device-lock.sh -w 7200` 包住整轮测试；设备侧脚本均为 POSIX sh，整文件 `scp` 到 `/tmp` 再 `sh`；进程检测用 `ps -eo comm | grep -cx phosh`；外部命令全部 `timeout -k`。

1. 备份/部署：设备原 `/usr/libexec/phosh` = stock sha `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e`；`phosh-install.sh --install` 走 `dpkg-divert --divert /usr/libexec/phosh.dpkg-dist`（stock 件留在设备该路径，字节相同）+ `apt-mark hold phosh`；宿主留档副本 `device/out/phosh-2018-20261224/orig-phosh-stock-8f6dc44b.bin`（sha 同 stock）。
2. `systemctl restart greetd` → 等旧 phosh 退出 + 新 pid 唯一稳定（run3: 旧 `201933` → 新 `209434`），核对 `/proc/<pid>/exe` sha = 被测件、`G_MESSAGES_DEBUG=all` 在 environ。
3. `wtype -k space` 解锁（journal `Removing PHOSH_STATE_LOCKED` / `Shell state changed: 0`）；`gsettings orientation-lock false`；gdb 调 `phosh_rotation_manager_set_mode($rm, 2)`（SENSOR_SUGGEST）；`wlr-randr --output DSI-1 --transform 270`（横屏 3040×1904）。
4. 断言状态用 gdb 附着主线程读 `PhoshRotationManager` + `PhoshShellPrivate.rotate_button`（私有结构经 `PhoshShell_private_offset` 定位）。
5. 传感器建议链路用 gdb 调 `phosh_rotation_suggestion_set_orientation($rm->suggestion, "left-up")` 注入传感器读数（与 `update_rotation_suggestion()` 从 sensor-proxy 取到值后的调用相同）；接受路径直接调用 `rotate-button.c` 的 `button_clicked` 回调（即 GtkButton `clicked` 信号连接的目标）。
6. 全屏 inhibit：设备侧 GTK4 全屏 app（`io.elden.P1FullscreenTest`，`win.fullscreen()`），与 `phosh-2018-p1-device-test.sh` 同一夹具。
7. 恢复：`phosh-install.sh` 的撤法（`rm /usr/libexec/phosh` + `dpkg-divert --rename --remove` + `unlink` hold）+ 删 `.phoshdebug` + `systemctl restart greetd`，随后逐项读回。

## 3. 读数（正式 run3；`summary.txt`、`journal.txt`、`run3-console.log`）

| # | 阶段 | 命令/断言 | 读数 | 判读 |
|---|---|---|---|---|
| 1 | 部署/启动 | `phosh-install.sh --install` + `systemctl restart greetd` | `new_phosh_pid=209434 old=201933 pids=1`；`debug_env=OK`；`/proc/209434/exe` sha=`d59c020d…`；`/usr/libexec/phosh.dpkg-dist`=`8f6dc44b…`（2365464 B） | PASS |
| 2 | 解锁 + 置档 | `wtype -k space`；`gsettings orientation-lock false`；gdb `set_mode(2)`；`wlr-randr --transform 270` | `unlock_via_wtype=1`；journal `Setting mode: 2` + `Rotation manager mode: 2, has-builtin: 1` | PASS |
| 3 | 基线（无全屏 app，横屏） | gdb state | `STATE mode=2 claimed=1 desired=1 lock=0 inhibited=0 blanked=0 shell=0`；`SUGG orient=(null)`；`BUTTON transform=0`；`pids=1` | **baseline=PASS** |
| 4a | 传感器建议 hold（注入 `left-up`） | 注入后 1 s 读 state | `SUGG orient=left-up`；`BUTTON transform=1`（=90°）；`STATE` 其余不变（claimed=1, inhibited=0） | **sugg_on=PASS** |
| 4b | 传感器建议 expire（5 s） | 再等 6 s 读 state | `SUGG orient=(null)`；`BUTTON transform=0` | **sugg_expire=PASS** |
| 5 | 建议接受（真实 `button_clicked` 回调） | 注入 `left-up` → `button_clicked($rb,$rb->button)` | journal `Rotation suggestion 1 accepted` + `Rotating DSI-1 to 1` + `Primary monitor … transform is 1`；`wlr-randr` 读回 `Transform: 90`；`BUTTON transform=0`（接受后隐藏） | **suggestion_accept=PASS** |
| 6a | P1 全屏 inhibit（独占横屏全屏 app 前台） | journal + gdb state | journal `Rotation suggestion inhibited: 1 (landscape: 1)` → `Claiming accelerometer: 0` → `Released accelerometer`；`STATE mode=2 claimed=0 desired=0 lock=0 inhibited=1 …`；`SUGG=(null)`；`BUTTON transform=0` | **fullscreen=PASS**，`inhibit_on_log=SEEN`，`release_log=SEEN` |
| 6b | 关闭全屏 app 后 | journal + gdb state | journal `Rotation suggestion inhibited: 0 (landscape: 1)` → `Claiming accelerometer: 1` → `Claimed accelerometer`；`STATE mode=2 claimed=1 desired=1 lock=0 inhibited=0 …` | **after_close=PASS**，`inhibit_off_log=SEEN` |
| 7 | 进程稳定 / journal | `ps -eo comm \| grep -cx phosh`；journal 计数 | `final_phosh_count=1`；`journal_critical=0 journal_warning=0`；计数 `inhibit_on=1 inhibit_off=1 accepted=1 released=1 failed_claim=0 stale=0` | PASS |
| — | 汇总 | 脚本判定 | `RESULT=PASS`，rc=0 | **7/7 PASS** |

- 关键 journal 行（`journal.txt` 行号）：487 `Setting mode: 2`；621 `Rotation suggestion 1 accepted`；622 `Rotating DSI-1 to 1`；667/668 `inhibited: 1` + `Claiming accelerometer: 0`；674 `Released accelerometer`；701/702 `inhibited: 0` + `Claiming accelerometer: 1`；706 `Claimed accelerometer`。
- 说明：phosh 默认 mode = SENSOR（`rotation-manager.c` 构造时 `set_mode(SENSOR)`），启动时已 claim 传感器；`set_mode(2)` 时 `desired/claimed` 保持 1，故 journal 里没有第二条 `Claiming accelerometer: 1`，基线 `claimed=1` 由 gdb state 读到（`suggestion_enabled` 为真时 `update_rotation_suggestion` 在 `claimed` 为真下工作）。

## 4. 恢复 stock 与读回校验

| 校验项 | 命令 | 读数 |
|---|---|---|
| stock sha | `sha256sum /usr/libexec/phosh` | `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e`（= 测试前读数，`restore=OK`） |
| phosh 进程唯一 | `ps -eo comm \| grep -cx phosh` | `1`（`restore_pids=1`） |
| divert | `dpkg-divert --list \| grep -c elden-phosh-override` | `0`（`restore_divert=0`） |
| hold | `apt-mark showhold \| grep -cx phosh` | `0`（`restore_hold=0`） |
| debug env | `/proc/<phosh pid>/environ` 中 `G_MESSAGES_DEBUG=` 计数 | `0`（`restore_debugenv=none`） |
| 设备残留件 | `ls /tmp/phosh2018-* /tmp/phosh-2018-rework /tmp/p1-fullscreen-test.py /tmp/elden-phosh-2018-rework-test.active /home/xuqianhui1001/.phoshdebug` | 无（`left=`） |
| greetd | `systemctl is-active greetd` | `active` |
| orientation-lock | 会话总线读 `gsettings get … orientation-lock` | `true`（= run1 读到的测试前原值） |
| transform | `wlr-randr --output DSI-1` | `Transform: 270`（与 run1 phosh 启动时 `transform is 3` 相同，测试未改变前态） |

读回原文见 `restore-verification.txt`。**orientation-lock 的坑（已处理）**：脚本 cleanup 用 `runuser -u … -- dbus-run-session -- gsettings set`（另起总线）写回，改不到在线会话的 dconf-service ⇒ run1 的 `orientation-lock=true` 原值没被持久化（run2/run3 读到 `false`、写回 `false`）。收尾后改用实时会话总线（`XDG_RUNTIME_DIR=/run/user/1001` + `DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus`）显式写回 `true` 并读回 `true`。脚本 cleanup 写法是既有脚本沿用的问题，本轮未改脚本的 restore 路径（只记录）。

## 5. 失败轮次说明（非被侧缺陷）

- **run1**（`run1-console.log`/`run1-summary.txt`）：gdb 表达式用了 `((PhoshShell*)…)->priv`（`PhoshShell` 无 `priv` 成员，G_ADD_PRIVATE 私有区在 `PhoshShell_private_offset` 处）⇒ rotate-button 读/接受三步 FAIL；**P1 全屏 inhibit 部分已 PASS**（`fullscreen=PASS`、`after_close=PASS`）。cleanup `restore_pids=0` 是检查过早（greetd 重启后 phosh 需约 15 s，随后读回 pids=1）。
- **run2**（`run2-console.log`/`run2-summary.txt`）：设备侧 ctl 脚本里误用宿主变量 `$priv_ex/$rb_ex`（heredoc 字面量），`sh: priv_ex: not found` ⇒ gdb 读/注入全失效，state 全空。
- **run3**：修掉两处夹具问题后的正式读数（§3/§4）。

## 6. 未证实 / 未解（状态词）

- **未上机（人工门）**：真实物理旋转（机身转 normal/left-up/right-up/bottom-up）与真实触摸点按旋转按钮。本轮传感器输入用 gdb 注入 `phosh_rotation_suggestion_set_orientation`、接受用 `button_clicked` 回调，覆盖了 manager→suggestion→button→set_transform 代码链，但**不等于**传感器/触摸硬件通路证明；物理方向滞后（旧报告 §6.3 偶发）**未证实**。
- **未证实（inhibit 边界）**：锁屏、overview、竖屏全屏、最大化 app、SENSOR 档下 inhibit、非内置显示器等场景本轮**未逐个真机**（只有离线单测 20/20 覆盖）；`suggestion-inhibited` 在 app 切换瞬间是否出现一帧抖动**未证实**。
- **未证实（体验层）**：按钮在 real hardware touch 下是否可点、位置/边距视觉是否正确（`rotate-button-geometry` 仅离线单测）；本轮未用 `grim` 截图判按钮像素。
- **未解**：`check-style` 既有行格式失败、`asan` 失败归因、`upstream-gate dedup` 404 等属于 MR 侧问题，见 `phosh-2018-rework-20261226.md`，与本轮真机结论无关。
- **未解（脚本遗留）**：`phosh-2018-rework-device-test.sh` 的 cleanup 仍用 `dbus-run-session` 写回 orientation-lock（见 §4），复跑时需在收尾用会话总线再核一次；脚本 generate 的 summary 里 `orientation_lock_restored=` 一行以该旧写法为准，不代表最终态。

## 7. 复跑

```
# 宿主侧（需已有任务租约或至少 device-lock 空闲）
device/scripts/device-lock.sh -w 7200 bash -c 'bash phosh/shell/phosh-2018/scripts/phosh-2018-rework-device-test.sh'
# 预期 rc=0，phosh/reports/artifacts/phosh-2018-rework-device-20261226/{summary.txt,journal.txt} 更新
```

脚本内被测件 sha 已钉 `d59c020d…`；换件需同步 `BIN/BIN_SHA`。脚本结束自动恢复 stock（含 divert/hold/debug env/临时件）并读回，`trap … EXIT` 保证中途退出也走恢复。
