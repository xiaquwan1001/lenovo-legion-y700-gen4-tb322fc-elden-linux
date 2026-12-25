# H53 / T132 三指下滑“失败无反应”定因 + r96 修正件（2026-12-15 r112）

> 设备：U 本机 `HA2EXB0E`（Linux b 槽，boot_id `b6eabae0…`）。全程只读排查 + 一次已授权的部署/会话重启（`device-lock.sh`）。
> 结论先行：**手势没坏、图也出了**；用户看到“无反应”是因为文件落到 `~/图片/` 根目录（不在 `~/图片/Screenshots/`）且**没有通知**。

## §0 数字结论

| 项 | 读数 | 来源 |
|---|---|---|
| 在役 phoc sha（排查时） | `72bd283c6c87e07f939ae463606f9f613dcc7dafea42a49b71e7d5c4f993b756` = r95c | `sha256sum /usr/bin/phoc` |
| 补丁在位 | `grep -ac PhocGestureTouchSwipe` = 2；`nm | grep -c phoc_gesture_touch_swipe_new` = 1 | 设备只读 |
| journal（19:00–19:35） | 零 `Screenshot request…` warning；仅 19:33:41 modesetting / 19:34:11 off+on | `journalctl` |
| **实际产出** | `/home/xuqianhui1001/图片/Screenshot from 2026-12-15 19:33:45.png`，260177 B，PNG 3042×1904，sha256 `923de31d…`，mtime 2026-12-15 19:33:45.66 +0800 | `find/ls/stat/sha256sum/file` |
| `~/图片/Screenshots/` | 只有 12-13 两张（C1 磁贴图），**无 12-15 新图** | `ls -la` |
| 旁证 | `~/图片/Screenshot from 2026-12-13 22:29:50.png`（r95c 装后另一张手势图） | `ls` |

## §1 根因（两处 UX 缺陷 + 一处真 bug）

1. **目录错**：r95c 的 `phoc_cursor_screenshot_filename()` 取 `g_get_user_special_dir(G_USER_DIRECTORY_PICTURES)`（= `~/图片`）直接拼 `Screenshot from …png`；phosh 自己的截图落在 `~/图片/Screenshots/`（C1/台面判据也看这个子目录）⇒ 用户看 `Screenshots/` 空。
2. **无通知**：phosh 的 `org.gnome.Shell.Screenshot.Screenshot()` 这条路不产生通知；r95c 代码注释误以为它会发 ⇒ 手势成功也没有任何视觉反馈。
3. **在途闸泄漏（真 bug）**：`on_screenshot_call_done()` 在 `!reply`（D-Bus 调用失败）分支直接 `return`，没清 `s_screenshot_in_flight` ⇒ 一次失败后所有后续手势静默忽略。

## §2 r96 修正件（已上机）

- 补丁：`patches-userland/phoc-touch-swipe-20261213/r96/0001-cursor-screenshot-dir-notify-r96.patch`（相对 r95c，仅 `src/cursor.c`）。
- 改动：① 目录 = `<PICTURES>/Screenshots`（无 PICTURES 时 `~/Pictures/Screenshots`）+ `g_mkdir_with_parents`；② 成功后 `org.freedesktop.Notifications.Notify` → 「Screenshot saved / <target>」；③ 失败分支也清在途闸；④ 注释改正。
- 构建：`elden-chroot-build /tmp/r96-phoc-src --name r96-touch-swipe-release --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled` ⇒ **RESULT: PASS**（log `out/phoc-touch-swipe/aarch64-r96.log`）。
- 出件：`out/phoc-touch-swipe/r96/phoc-r96-gesture`，843160 B，sha256 **`ac514cf35644baa4b86edd0bb0b0517cd2891a8484590903db736665aeefa78c`**，RUNPATH `$ORIGIN:/opt/elden-phoc-059`，符号/串判据通过（1 / 2 / `Screenshots` 1）。
- 上机：`phoc-install.sh --install` ⇒ `/usr/bin/phoc` = `ac514cf3…`（divert+hold 在位、三枚补丁标记在）；一次 `stop greetd → start greetd` ⇒ `phoc=1 phosh=1`、`greetd active`、`dmesg recover_worker` = 0。
- **待用户真手指确认**（注入验不了手势，PITFALLS #760/#755）：三指下滑后 `~/图片/Screenshots/` 应新增 PNG + 出现通知；C8 阴性对照同旧。回滚：`scp out/phoc-touch-swipe/r95/phoc-r95c-gesture root@192.168.7.1:/tmp/ && ssh … 'sh /root/phoc-install.sh --install /tmp/phoc-r95c-gesture; systemctl stop greetd; sleep 10; systemctl start greetd'`。


## §3 追加（2026-12-15 晚用户反馈）

- 用户 2026-12-15 **21:00 复测仍始终不成功**（r96 已上机后；≠ 我们查到的 19:33:45 那张图）。
- 用户裁定：**H53 优先级下调**（音效、动画等都缺失，需要后续补全）；**怀疑与自动旋转有关**——类似之前侧边边缘滑动返回，需要方向判定，**前置条件没有清晰定义**。
- 下一步（低优先）：先只读/复现核对「旋转态 × 手势方向/坐标」映射与起手带前置（r96 件在机 `ac514cf3…`，日志现在会发通知/可看 `journalctl _COMM=phoc`）；补齐音效/动画等交互反馈后再请用户测。
