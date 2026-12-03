# T36b 全屏事实来源：已接线（靶子 IPC 主来源 + 离线正反例）

> 2026-12-03T09:0x–10:0xZ。承接同日半程件（`scripts/gesture-apk-flows-mpv-ipc-target.py` 已落盘、脚本未接线）。
> **本轮状态：接线完成、离线全绿；真机 PASS 仍未做**（不改设备、不写设备，见 §5 待验清单）。

## 1. 改动（只碰 `scripts/gesture-apk-flows*` 与本文）

| 位置 | 改动 |
|---|---|
| `scripts/gesture-apk-flows.sh` `target_launch mpv` | 起靶子时传 `--input-ipc-server=<target_dir>/ipc.sock`（`target_dir = /tmp/elden-gaf-<id>`，与 `target_kill` 删同一目录）。`$LOGDIR` 是**宿主**日志路径（`out/gesture-apk-flows/<ts>`），设备上不存在；因此 socket 用设备侧同归属约定的 `/tmp/elden-gaf-<id>/ipc.sock`，一次跑一个目录、收尾随目录删掉 |
| `scripts/gesture-apk-flows.sh` `fs_query` | 不再查 `wlrctl toplevel app_id … fullscreen`（v0.2.2 恒报 `Unknown toplevel action`）。改成：`device-ctl put` 设备侧客户端 `scripts/gesture-apk-flows-fs-ipc.py` → `/tmp/elden-gaf-fs-ipc.py`，再经 `device-ctl ssh` 执行 `python3 … <sock> <timeout>`，把**原样应答行**写 stdout、状态写 `$LOGDIR/fs-ipc-state.txt` |
| `scripts/gesture-apk-flows.sh` `fullscreen_state` | 新增形状 ⓪：mpv JSON IPC 应答。**只认布尔 `data` 且 `error=success`**：`data:true → yes`、`data:false → no`；`error≠success` / `data` 非布尔 / 缺 `data` / 非 JSON ⇒ `absent`。原有 wlrctl 两形状保留作旁证/兼容（fs-cases 30 条仍全绿） |
| `scripts/gesture-apk-flows.sh` `cmd_back_swipe_fullscreen` | 全屏基线/post 只用 `fs_query` 的 IPC 应答判（`win_pre`/`win_post` 仍落盘作 wlrctl 旁证，不参与判定）；IPC 读不出时 SKIP/FAIL **逐字点名原因** |
| `scripts/gesture-apk-flows.sh` 新增纯函数 | `fs_ipc_absent_reason`（noipc/timeout/badreply/error → SKIP 理由）、`target_ipc_sock`、`fs_ipc_deploy`、`fs_ipc_state_file/load`（`fs_query` 在 `$(…)` 子 shell 里跑，状态经文件回传） |
| `scripts/gesture-apk-flows-mpv-ipc-target.py` | **修了一个真 bug**：原实现用 `GLib.IOChannel.read(4096)` 按二元组解包，PyGObject 实际回三元组 ⇒ 回调抛 `ValueError`、accept 成功但永不应答（宿主客户端全超时）。同时 `GLib.IOChannel` 路径在 IN 事件上 `read()` 恒回 `b''`；把 IPC server 改为 `GLibUnix.fd_add_full` + 裸 `os.read`/`socket.sendall`（协议/应答形状不变） |
| `scripts/gesture-apk-flows-fs-cases.sh` | 补 8 条 IPC 真值：true/false/request_id/error/非布尔/缺 data/null（38/38） |
| `scripts/gesture-apk-flows-selftest.sh` | 补 A2l–A2s（IPC 正反例 + SKIP 理由）、B23/B24（流程级 noipc / error ⇒ SKIP 且点名、不注射）、G-MUT13；`device-ctl-win` 桩新增 `fs-ipc.py` 应答（按 `WIN_SEEN` 相位给 pre/post） |

**硬约束保持**：`back-swipe-fullscreen` 仍然只读用户 mpv（`ps` 计数 / `windows` / `grab`），不 kill/pause/重启；
`--restore` 只重启自建靶子；靶子 socket 在自建靶子目录内，收尾随 `target_kill` 删除。

## 2. 判据（最终口径）

1. **pre**：靶子窗口出现后，`fs_query` 的 IPC 应答必须 `data=true`（`fullscreen_state=yes`）；否则 **SKIP 且不注射手势**：
   - 连不上（rc=4）⇒ `靶子不支持 mpv IPC（socket 连不上：…）`
   - 无应答（rc=3）⇒ `靶子 mpv IPC 无应答（超时：…）`
   - 应答非布尔 / error ⇒ `靶子 mpv IPC 应答不是布尔 data（…）`
2. **手势后**：靶子 id 从窗口列表消失 ⇒ PASS；仍在但 IPC `data=false` ⇒ PASS（退出全屏）；
   仍在且仍 `data=true` ⇒ FAIL；窗口在但 IPC 读不出 ⇒ FAIL（判据失效，注明原因）。
3. **绝不猜**：任何读不出都是 `absent`，不会被当成「没全屏」判 PASS。

## 3. 离线读数（本轮实测）

```console
$ bash scripts/gesture-apk-flows.sh --selftest
== gesture-apk-flows selftest 177/177 PASS ==

$ bash scripts/gesture-apk-flows-fs-cases.sh
== fullscreen_state 夹具 38/38 ==
```

宿主端到端（`xvfb-run` + `timeout` 临时起靶子，跑完收进程组；事后 `ps` 无 `Xvfb`/靶子残留）：

```console
full rc=0 raw={"data": true, "error": "success"}  state=yes
off  rc=0 raw={"data": false, "error": "success"} state=no
err_prop_raw={"data": null, "error": "property unavailable"}   # → fullscreen_state=absent
```

`--dry-run back-swipe-fullscreen` 已打印实际参数：
`... uinput-mpv --force-window --idle --fullscreen --input-ipc-server=/tmp/elden-gaf-<id>/ipc.sock --title=<id>`。

## 4. 判别力

- `G-MUT13`：把 IPC `data=false` 分支改坏 ⇒ FS3 夹具变红（不把「非全屏」退化成 absent）。
- `B23`（noipc）/`B24`（error 应答）：流程必须 SKIP、理由逐字命中，且 **不许出现 `hold-swipe`**。
- `B8`（pre=false）：非全屏基线 ⇒ SKIP；`B10`（pre=true→post=false）⇒ PASS；`B11`（pre/post 都 true）⇒ FAIL。

## 5. 还需设备验什么（本轮未上机）

1. 部署靶子件（**不改设备本轮**，给父代理/下一轮执行）：
   `scripts/device-ctl put scripts/gesture-apk-flows-mpv-ipc-target.py /usr/local/bin/elden-gaf-mpv-ipc-target --mode 755`
   然后 `GESTURE_APK_FLOWS_MPV_BIN=/usr/local/bin/elden-gaf-mpv-ipc-target`。
   （不覆盖现役 `/usr/local/bin/uinput-mpv` GTK 桩；旧桩不建 socket ⇒ 会正确落在「靶子不支持 mpv IPC」。）
2. 真机跑：
   `GESTURE_APK_FLOWS_MPV_BIN=/usr/local/bin/elden-gaf-mpv-ipc-target \
    GESTURE_APK_FLOWS_TEST_LISGD=1 \
    bash scripts/gesture-apk-flows.sh --go back-swipe-fullscreen --restore`
   预期读数：`fullscreen-pre.txt` 的 IPC 行 `data=true` → 手势 → `id 消失` 或 `data=false` ⇒ PASS。
3. 设备侧专有未知（QEMU 判不了）：phoc 下 GTK 窗 `fullscreen()` 是否真进全屏、mpv/靶子 `--input-ipc-server`
   在 `/tmp` 的权限（`setpriv` 用户 1001 建 socket，`chmod 600` 属主=1001；宿主 root ssh 可读）；
   以及 route ① 的测试 lisgd 是否把 KEY_BACK 送到全屏窗。
4. 若第 2 步仍 SKIP：先看 `out/gesture-apk-flows/<ts>/fullscreen-pre.txt` 与 `fs-ipc-state.txt`；
   `noipc` = 靶子没建 socket（件不对/没重部署），`timeout/badreply` = 靶子端问题。

## 6. 事故与清理（上一轮遗留）

上一轮 lane 泄漏的 1 个靶子进程 + 4 个 `Xvfb :99–:102` 已由父代理清理；本轮所有自测都用
`setsid timeout -k …` 包住，结束实测 `ps` 无 `Xvfb` / `gesture-apk-flows-mpv-ipc-target` 残留。
