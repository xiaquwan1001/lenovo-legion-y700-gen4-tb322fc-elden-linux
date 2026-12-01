## #805 宿主侧脚本 `bash scripts/wake-screen.sh` 恒静默 no-op（它是**设备侧**脚本，且失败被 `|| true` 吞掉）

**现象（2026-12-01，真）**：新写的 `scripts/cc-page-switch-visual.sh --go` 每次都在前置打印
「警告：wake-screen 失败（继续；抓帧门会判）」，可设备屏幕明明亮着、`device-ctl grab` 正常出图。
单独在宿主机跑同一条命令：`bash scripts/wake-screen.sh --quiet` ⇒ **rc=3**。

**根因（三层）**：

- **1)** `scripts/wake-screen.sh` 的判据是**设备侧**的：读 `/sys/class/drm/card0-DSI-1/dpms`、背光 `bl_power`、
   用**设备上**的 `ydotool` 注入、`grim` 出帧。宿主机上这些全都不存在 ⇒ `framebuffer_ok()` 恒假 ⇒ rc=3（「唤醒后仍不出帧」）。
- **2)** 三个宿主侧脚本都这么调：`cc-panel-open-time.sh`、`cc-page-switch-visual.sh`、`osk-flows.sh`（源件唯一，装机件是
   `/usr/local/bin/elden-wake`，`deploy-desktop-shell.sh` §18 ④ 按 sha 比对）⇒ 三处一起错。
- **3)** **失败被 `|| true` / `|| diag` 吞掉**，所以从来没有人在日志里注意到「唤醒这一步一直是空转」——
   只有写新脚本时把 rc 打出来才暴露。

**正确写法（已修三处）**：远程跑设备上的部署件，并**显式给会话环境**（`device-ctl ssh` 继承的是
`XDG_RUNTIME_DIR=/run/user/0`，grim 会找不到合成器 ⇒ 仍是假阴性）：

```bash
dsh "XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 sh /usr/local/bin/elden-wake --quiet"   # rc=0
dsh "XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 sh /usr/local/bin/elden-wake --check"   # 出帧 = 是（屏已亮）
```

对照读数：不设 `XDG_RUNTIME_DIR` 时 `--check` 打 `ydotool socket = /run/user/0/.ydotool_socket` + `出帧 = 否`（假阴性）。

**判据（下次别再踩）**：

- 仓内 `scripts/*.sh` 里凡出现 `bash "$ROOT/scripts/wake-screen.sh"` 的都是 bug：
  `grep -rn 'bash "$ROOT/scripts/wake-screen.sh"' scripts/` 必须为空。
- 远端 `--check` 的 `出帧` 必须与同刻 `device-ctl grab` 能否出图一致；不一致就是环境没给对。
- 不要用 `|| true` 吞「前置」类命令的 rc —— 要么把 rc 打进日志并显式判红/判 SKIP，要么就在前置段直接退出。

**同族**：#783（grim 失败先查 output 是否 enabled）、#785（lisgd 静默失效）。
