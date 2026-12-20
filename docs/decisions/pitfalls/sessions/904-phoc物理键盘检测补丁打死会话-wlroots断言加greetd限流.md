# #904 phoc「物理键盘」检测补丁把会话打死：wlroots `device_from_keyboard` 断言 + greetd `start-limit-hit` 双重锁死

- **症状**：给 phoc 打上「uinput 设备不算物理键盘」的补丁（`patches-userland/phoc-extkbd-virtual-kbd-20261211/`）
  重编上机后，`systemctl restart greetd` 起不到 3 秒会话就没了；`journalctl` 只有两条关键行：
  ```
  phoc[289655]: phoc: backend/libinput/keyboard.c:10: device_from_keyboard: Assertion `kb->impl == &libinput_keyboard_impl' failed.
  phoc[289655]: Session terminated: Child process killed by signal 6 (0)
  ```
  再试几次之后**连会话都起不来**了：
  ```
  greetd.service: Scheduled restart job, restart counter is at 5.
  greetd.service: Start request repeated too quickly.  ⇒ start-limit-hit ⇒ Failed to start greetd.service
  ```
  屏上直接没有桌面（不是黑屏转圈，是根本没有 phoc/phosh 进程）。
- **成因（分两段，第二段已证、第一段未证）**：
  1. **崩溃（未证，机制推断）**：补丁把 `phoc_seat_has_hw_keyboard()` 里对每个键盘的判定从
     `phoc_input_device_get_is_keyboard()` 换成 `is_hw_keyboard()`，而后者**第一步**就调
     `is_uinput()` → `libinput_device_get_udev_device (phoc_input_device_get_libinput_device_handle (self))`。
     `self->keyboards` 里**包含 `zwp_virtual_keyboard` 设备**（OSK 自己），这些设备的 libinput handle 是
     `NULL` ⇒ 对 NULL 调 libinput/udev API 属未定义行为；`is_keyboard()` 原本第一关就把它们挡掉了
     （`wlr_input_device_is_libinput()`）。**推断**这步踩坏状态后由 wlroots 的 libinput backend 断言收尾。
     ⇒ 修法（已在补丁里改成）：先 `if (!phoc_input_device_get_is_keyboard (self)) return FALSE;` 再判 uinput，
     让非 libinput 设备永远走不到 udev API。**但改完仍需先在隔离环境验证，不得直接上机**（见下）。
  2. **锁死（已证，与补丁无关）**：短时间内反复 `systemctl restart greetd`（10 s 内 5 次）会触发 systemd 的
     `start-limit-hit`，此后**普通的 restart 也起不来**，必须 `systemctl reset-failed greetd` 再 `start`。
     本轮因为崩溃 → 自动重启，几次就把限流打满，于是「补丁坏」与「服务被限流」叠在一起，看起来像彻底砖了。
- **判据/处置（照这个顺序做，2 分钟内回到可用态）**：
  ```sh
  # 1) 先回滚件（备好的旧 phoc / 旧 stevia）
  cp -a /root/bak-ux-r77/phoc-acfd3d9e-20261211 /usr/bin/phoc.new && mv -f /usr/bin/phoc.new /usr/bin/phoc
  # 2) 清限流、再起（顺序不能反：只 restart 会继续 start-limit-hit）
  systemctl reset-failed greetd && systemctl start greetd
  # 3) 判据：greetd active + ps -eo comm | grep -cx phoc = 1 + phosh-osk-stevi 计数 = 1 + dpkg -V 空
  ```
- **纪律（本轮教训）**：
  - 合成器（phoc）与输入法/会话强耦合：**任何 phoc 改动先在隔离环境跑通再上机**——phoc 支持
    `WLR_BACKENDS=headless`/`WLR_RENDERER=pixman`，可以起一个不进会话的 `--socket` 实例，再把一个
    `zwp_virtual_keyboard` 客户端（OSK/`wtype`）接上去复现这条路；
  - 每次重启会话之间**留 ≥10 s 并先 `reset-failed`**，否则会把「补丁坏」误诊成「整机砖」；
  - 上机脚本必须自带回滚行（本轮靠它 90 秒内恢复）。
- **关联**：`PITFALLS #903`（构建树里躺未部署补丁）、`reports/ux-extkbd-candidate-bar-r77-20261211.md` §3.2
  （该补丁要解决的 `ydotoold` 假键盘问题本身仍然成立）。

## 2026-12-11 16:50 补记：隔离验证读数 + 「件比源旧」这条新坑

- **事故栈已取证（不再是推断）**：instrumented 件打出 `wlr_virtual_keyboard_v1` 的
  `is_libinput=0 / is_keyboard=0`；旧版补丁在这一步之后仍调 `is_uinput()`，于是
  `is_hw_keyboard → is_uinput → wlr_libinput_get_device_handle → device_from_keyboard` 断言。
- **隔离三件套**（`WLR_BACKENDS=headless WLR_RENDERER=pixman` + `wtype`）：
  在役 `acfd3d9e` 不崩 / 旧件 `109518b4` 崩 / 当前源重编件 `a9ea1617` 不崩。
  配方与读数 = `reports/phoc-extkbd-isolation-r77-20261211.md`。
- **新坑（`#903` 的兄弟）**：README 写“已改、已重编”，但出件 mtime `16:00:55` 早于修复提交
  `e685087a47`（`16:09:29`）⇒ 那枚 `109518b4` 里是**没有修复的旧逻辑**，隔离面必崩。
  判据：`[ "$(stat -c %Y <件>)" -gt "$(stat -c %Y <源文件>)" ]`；出件必须同时记「件 mtime + 件 sha + 源 mtime」。
- 上机门仍不变：先隔离通过 → 备份 → 装 → 判据 → 回滚面 `acfd3d9e…`；每次重启会话前先 `reset-failed greetd`。
