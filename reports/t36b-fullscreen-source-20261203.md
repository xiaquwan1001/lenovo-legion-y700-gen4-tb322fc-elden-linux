# T36b 全屏事实来源：件已出、接线未完成（本轮截断，如实记账）

> 2026-12-03T09:0x–09:3xZ。父代理派 lane 做「`wlrctl v0.2.2` 的 `toplevel list` 不打印 `(states…)` ⇒ 全屏基线读不到」这条修法。
> **状态：未完成**（lane 在设备/Xvfb 自测上超时，父代理按时间盒停掉；产物只到「靶子件 + 判定方向」，`scripts/gesture-apk-flows.sh` 未接线）。

## 1. 已定事实（父代理复核过的部分）

| 项 | 读数 |
|---|---|
| 设备 `wlrctl` | v0.2.2：`toplevel list` 只打 `app_id: 标题`（实测 `foot: foot`）；`toplevel app_id … fullscreen` 回 `Unknown toplevel action` ⇒ **旁证来源在设备上恒 absent** |
| 设备 mpv | **没有** mpv、没有 socat/nc；`/usr/local/bin/uinput-mpv` 是 1151 B 的 **GTK3 python 桩**（只解析 `--title=`/`--fullscreen`，无 IPC）⇒ 「用 mpv IPC 读 fullscreen」这条主来源在当前设备**不可用**，除非换靶子件 |
| 判定方向（已批准） | 主来源 = 靶子自身 IPC；`wlrctl 0.3` 旁证；两者都读不到 ⇒ 诚实 SKIP/FAIL 并点名缺什么（不许猜） |

## 2. 已有产物

- `scripts/gesture-apk-flows-mpv-ipc-target.py`（6 999 B，已落盘、父代理已读）：mpv JSON IPC 子集的**最小全屏靶子** ——
  `--fullscreen --title=<id> --input-ipc-server=<sock>`，`{"command":["get_property","fullscreen"]}` ⇒ `{"data":true|false,"error":"success"}`；
  读不出/参数不认识一律回 `error`（宿主把 `error≠success` 读成 absent，不会把「读不到」当「没全屏」）。协议口径对齐 mpv ⇒ 将来换真 mpv 不改判据。
- **未做**：`scripts/gesture-apk-flows.sh` 的 `cmd_back_swipe_fullscreen` / `fs_query` / `fullscreen_state` 接线、
  `--selftest` 的正反例（伪造 fullscreen true/false、靶子不支持 IPC ⇒ SKIP 且点名）、设备部署与真机 PASS。**本文件不含这些读数，勿引用为已完成。**

## 3. 下一轮的最小动作（按此顺序，≤40 min）

1. 把靶子件 `device-ctl put` 到设备 `/usr/local/bin/`（`--mode 755`），`GESTURE_APK_FLOWS_MPV_BIN` 指它；
2. 脚本侧：`target_launch` 加 `--input-ipc-server=$LOGDIR/ipc.sock`；`fs_query` 改成「宿主 python3 连 unix socket 发一行 JSON」，`fullscreen_state` 只认布尔 `data`，`error`/超时 ⇒ `absent`；
3. `--selftest` 加两例（true/false 夹具各判对；无 IPC 靶子 ⇒ SKIP 且理由点名「靶子不支持 mpv IPC」）；
4. 设备 `--go back-swipe-fullscreen`：判据 = pre 全屏 `yes` → 左缘内滑 → 靶子 id 消失或全屏 `yes→no`。

## 4. 事故与清理（父代理已处理）

- lane 自测泄漏：1 个 `xvfb-run … gesture-apk-flows-mpv-ipc-target.py`（+子进程）与 **4 个常驻 `Xvfb :99–:102`**（违反「禁常驻 Xvfb」），父代理按 pid 全部 `TERM` 清理，现 `leaks=0`。
- 教训：子代理的自测必须自建 `timeout`/`trap` 收尾，且禁止 `xvfb-run` 长驻；父代理在 lane 收尾后要查一次 `ps` 残留（本轮已做）。
