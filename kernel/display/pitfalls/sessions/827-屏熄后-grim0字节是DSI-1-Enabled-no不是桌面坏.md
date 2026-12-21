## #827 屏熄后 `grim` 取帧 0 字节 = `DSI-1 Enabled: no`，不是桌面坏；`--on` 才恢复

- 事实（2026-12-03 12:1x，T82/T92 收尾跑 `device-regression --quick` 撞到）：
  空闲后两项 FAIL —— `screenshot: grab rc=1 bytes=0` 与 `topbar-color: 远端 grim 取帧失败`，同刻 `session/failed-units/audio/a11y` 全 PASS。
  根因读数：`wlr-randr` 显示 **`Enabled: no`**（Transform 仍 normal、Scale 3），phoc 没有出帧 ⇒ 两个判据都只是「没画面」。
- `scripts/wake-screen.sh` **治不了这一档**：它的结论是「唤醒后仍不出帧 ⇒ 不是 idle 熄屏」，容易把人引向 DPU/合成器误判。
  实测有效的一条：
  ```console
  runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
    wlr-randr --output DSI-1 --on
  # 之后 Enabled: yes / grim 出 81 KB / device-regression --quick = 8 PASS 0 FAIL
  ```
- 判据（三态，别把二态当结论）：① `wlr-randr | grep Enabled` = `yes` 且 `grim` 字节数 ≥ 20000 ⇒ 画面在；
  ② `Enabled: no` ⇒ 先 `--on`，再重跑；③ `--on` 后仍 `no` 或 `grim` 0 字节 ⇒ 才按「原子提交/DPU」那一类（brief 里的 `Atomic commit failed: Device or resource busy`）处理会话重启。
- 一般化：**出帧类判据（screenshot/topbar-color/assert-color）失败先读 output `Enabled`**；`Enabled: no` 时任何「桌面坏了/壁纸换了」的推断都不成立。
- **2026-12-04 补记（脚本已能治这一档，但要看 `dpms` 而不只是 `Enabled`）**：同态（`wlr-randr` = `Enabled: no`）的另一半读数是
  `/sys/class/drm/card0-DSI-1/dpms = Off` + `bl_power = 4`。`scripts/wake-screen.sh` 修掉 `RUN_DIR` 解析与 `grim` 无 timeout 两个缺陷后
  （见 #835），Off → 唤醒 **0.67 s** rc=0、On → 幂等「屏已亮」，不再恒报「不是 idle 熄屏」；`wlr-randr --on` 仍是并列可用的一条（对 `Enabled: no` 直接生效）。
