# 上机回归 lane（2026-12-07 第三十九轮 lane b）

> 边界：**只读 + 截图 + 注入一次微小指针移动唤醒屏幕**；不改 boot/槽位/系统件、不改网络真实配置、不重启。
> 全部经 `scripts/device-ctl`（统一设备锁 + `timeout -k`）与 `scripts/device-regression.sh`，无裸 ssh。
> 设备现态：`scripts/device-ctl who` = 在线 Linux，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`，host `elden`。

## 0. 结论

| 项 | 读数 | 判据 |
|---|---|---|
| `device-regression.sh`（quick，10 项） | **9 PASS / 0 FAIL / 1 SKIP**，`rc=0` | 允许 SKIP；FAIL 必须 0 |
| 首跑（屏幕 DPMS Off） | 7 PASS / **2 FAIL** / 1 SKIP，`rc=1` | 见 §2：FAIL 全部由「屏已熄」引起，非桌面故障 |
| 唤醒后复跑 | **9 PASS / 0 FAIL / 1 SKIP**，`rc=0` | 同上，判据转绿 |
| G1-39 持久化面（只读） | `tcp_mtu_probing=1`、`wlan0 mtu 1400`、`/etc/sysctl.d/99-elden-mtu-probing.conf` 在位、`/etc/NetworkManager/dispatcher.d/50-net-selfheal` 在位、`net-selfheal.sh --check` **problems=0 / rc=0** | 2026-12-06 落地的两条持久化面在 boot 后仍生效 |
| droidloom | `cell u1001 is running from /etc/droidloom/cell.json; **Android is ready**` | 61 代次仍 ready |
| 原始 JSON | `out/device-regression/20261207-060536/`（首跑，红）、`…-060x`（复跑，绿） | 每项原始输出 + grab.png 落同目录 |

## 1. 复跑命令

```bash
cd /home/xuqianhui/y700-elden
scripts/device-ctl who                                    # 设备在 Linux
scripts/device-ctl ssh 'timeout -k 5 30 /usr/local/bin/elden-wake; echo wake_rc=$?'   # 屏熄时唤醒（幂等）
timeout -k 15 600 scripts/device-regression.sh --json      # 期望 {"pass":9,"fail":0,"skip":1} / rc=0
```

复跑实跑输出（`--json`）：

```
{'pass': 9, 'fail': 0, 'skip': 1}
PASS ssh          ssh up（0s，root@192.168.7.1）
PASS session      phoc=1 phosh=1 phosh-osk-stevia=1
PASS failed-units systemctl --failed = 0
PASS windows      1 个 toplevel: audio-share-gui: Audio Share
PASS screenshot   grab.png 100078 B > 20000
PASS topbar-color (2400,20) 标定 (0,0,0) tol=16（横屏 3040x1902 · 有窗口态）
PASS a11y         phosh 动作节点 177 个 ≥ 5
PASS audio        Sink 含 Speaker: 59. 内置音频 Speaker playback [vol: 0.64]
PASS lock-state   state=yes
SKIP ui-row       未跑（--ui 才跑）
```

## 2. 首跑两条 FAIL 的定因（不是桌面坏了）

首跑 `20261207-060536`：`screenshot` rc=1 bytes=0、`topbar-color` 两个标定态都不符 ⇒ 同一条根因：
**屏幕处于 DPMS Off**（`device-ctl` 的错误原话：「远端 grim 取帧失败（屏可能已熄：#464 DPMS Off；先 scripts/wake-screen.sh 或 device-ctl grab 唤醒）」）。
唤醒（设备侧部署件 `/usr/local/bin/elden-wake`，一次微小指针移动，`wake_rc=0`）后复跑即 9/0/1。
⇒ 这条不是回归，是「熄屏时抓不到帧」的既定边界（脚本注释已写明 screenshot 只证「合成器能出帧」）。

## 3. 同 lane 修掉的一处脚本缺陷（`scripts/device-regression.sh`）

**现象**：首跑 stderr 多出一行 `scripts/device-regression.sh: 行 250: …/grab.png: 没有那个文件或目录`，
看起来像脚本崩了（实际退出码仍按判据给 1）。

**根因**：`c_screenshot()` 用 `bytes=$(wc -c <"$shot" 2>/dev/null || echo 0)`。grab 失败时 `$shot` 根本没生成，
而**重定向失败发生在 `wc` 启动之前**，`2>/dev/null` 关的是 `wc` 的 stderr 而不是**外层 shell 的重定向错误**，`|| echo 0` 也接不住
⇒ 错误照样打到脚本 stderr。

**修法**：先判存在再量（`if [ -f "$shot" ]; then bytes=$(wc -c <"$shot"); else bytes=0; fi`）。行为不变（仍是 FAIL + bytes=0），只是不再喷误导性的 shell 错误。
判据 = `scripts/device-regression.sh --selftest` rc=0（桩替掉 `device-ctl` 与行探针，离线跑）。
