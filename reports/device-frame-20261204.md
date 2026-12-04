# D5 收尾：设备只读回归 screenshot / topbar-color 两项红的真因 = 屏 DPMS=Off（空闲熄屏），并修掉唤醒助手自身两个缺陷

> 台账条目 = `.pi/pending/ledger.jsonl` 的 `D5`（「设备只读回归截图项红（屏熄屏后不出帧）」）。
> 触发 = 2026-12-04 19:2x 父代理设备窗（用户「可以继续派发待办」）。仓 HEAD `9858551e45`。

## 1. 结论（数字先）

| 项 | 读数 | 判据 / 命令 |
|---|---|---|
| 红之前的设备态 | `dpms=Off`、`bl_power=4`、`phoc`=1、`LockedHint=no` | `ssh root@192.168.7.1 'cat /sys/class/drm/card0-DSI-1/dpms; cat /sys/class/backlight/*/bl_power'` |
| 同刻 `wlr-randr` | `Enabled: no` | `XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlr-randr --output DSI-1` |
| 唤醒后 | `dpms=On`、`bl_power=0`、`grim` **99 852 B** | 同上 + `grim /tmp/g.png` |
| 只看回归门 | **8 PASS / 0 FAIL / 2 SKIP**（`screenshot` 99 278 B、`topbar-color` (2400,20)=(0,0,0) 差值 0） | `bash scripts/device-regression.sh --quick`（`out/device-regression/20261204-193238/`） |
| 唤醒耗时（修好的脚本） | Off → **0.67 s** rc=0；On → 「屏已亮」 rc=0 | `sh /usr/local/bin/elden-wake`（设备侧） |

⇒ **D5 的「红」不是门故障也不是桌面坏**：设备在空闲态把输出 DPMS 关了，`grim` 取不到帧，两项判据自然红。
属 #827 已记的那一档（`Enabled: no`），本轮补上了另一半读数（`dpms=Off`）与脚本侧真因。

## 2. 唤醒路径实测（三条都通，互相可对照）

| 路径 | 命令 | 结果 |
|---|---|---|
| 电源键注入 | `scripts/device-ctl key 116` | `dpms` Off ⇄ On，稳定 |
| 指针注入（手工） | `setpriv --reuid=1001 --regid=1001 --init-groups env … ydotool mousemove -- 520 520` | rc=0，2 s 内 `dpms=On` |
| `wlr-randr --on` | `… wlr-randr --output DSI-1 --on` | #827 记录的并列可用路径，仍然成立 |

## 3. 唤醒助手自身的两个缺陷（真因，已修）

1. **`RUN_DIR` 继承错 ⇒ 恒 rc=3 假阴性**：旧写法 `RUN_DIR=${XDG_RUNTIME_DIR:-/run/user/$UID_TARGET}`；root 的 ssh 会话里
   `XDG_RUNTIME_DIR=/run/user/0` ⇒ `YDOTOOL_SOCKET` 与 `WAYLAND_DISPLAY` 全指到 root 的 runtime 目录：
   注入因 socket 不存在静默失败、`grim` 连不到 `wayland-0` ⇒ 脚本判「唤醒后仍不出帧 ⇒ 不是 idle 熄屏」，把人引向 DPU/合成器。
   `sh -x` 直接可见：`+ as_user ydotool mousemove -- 520 520` 紧跟 `+ true`（命令非 0 被 `|| true` 吞掉），`RUN_DIR=/run/user/0`。
   **这正是台账里「wake-screen.sh 已试无效」的真因**（不是它没有能力，是它拿错了目录）。
2. **`grim` 在 `dpms=Off` 时挂住**：实测两个残留 `grim` 进程 `etime` = 4 min / 2 min 不返回，调用它的一次 ssh 直接 **rc=124**（120 s 超时）。
   脚本原先对 `grim` 没有任何 `timeout` ⇒ 一个「唤醒助手」能把联调卡死。

修法（`scripts/wake-screen.sh`，设备部署件 `/usr/local/bin/elden-wake` 同步，sha `0fb5012b…`）：

| 改动 | 内容 |
|---|---|
| RUN_DIR 解析 | 只认显式 `RUN_DIR` 或继承值恰好 = `/run/user/<UID_TARGET>`，否则固定 `/run/user/<UID_TARGET>` |
| 抓帧超时 | 每次 `grim` 套 `timeout -k 2 ${GRAB_TIMEOUT:-8}`，超时按「不出帧」处理 |
| socket 缺失 | 直接明说「`$RUN_DIR/.ydotool_socket` 不存在（RUN_DIR 指错？本脚本是设备侧脚本）」并 rc=3，不再伪装成「不是 idle 熄屏」 |
| Off 态先注入 | `dpms == Off` 时跳过首帧探针直接注入（省掉 8 s 白等） |

`--selftest` 两条：阳性样本（当前出帧 = 是）+ 空文件必须判不亮，绿色；`--check` 从 root ssh 不带任何 env 跑 = `出帧 = 是`（改前恒为「否」）。

## 4. 台账与文档处置

- `D5` → `state=done`（本报告为 evidence）：红 = 设备空闲熄屏的**设备态**，唤醒后门 8P/0F/2S；唤醒助手缺陷已修并上机验证。
- 新增 PITFALLS **#835**（`PITFALLS/sessions/835-wake-screen的RUN_DIR解析与grim挂住.md`）+ 索引行（`PITFALLS/README.md` 第 465 行）；
  #827 追加 2026-12-04 补记（脚本现在能治这一档，判据看 `dpms` 而不只看 `Enabled`）。
- 部署件 sha 复核：设备 `/usr/local/bin/elden-wake` = `0fb5012b0436dcb522f7057c4cbf43b159e81ae3cd792c060bc0140c8a58c35b`（与仓内 `scripts/wake-screen.sh` 同值）。

## 5. 复跑命令

```sh
cd /home/xuqianhui/y700-elden
bash scripts/device-ctl who
ssh root@192.168.7.1 'cat /sys/class/drm/card0-DSI-1/dpms; cat /sys/class/backlight/*/bl_power'
ssh root@192.168.7.1 'sh /usr/local/bin/elden-wake --check; sh /usr/local/bin/elden-wake --selftest'
bash scripts/device-regression.sh --quick              # 期望 8 PASS / 0 FAIL / 2 SKIP
sha256sum scripts/wake-screen.sh                       # 期望 0fb5012b…
```

## 6. 边界

- 本轮**只读**设备：除屏幕唤醒（本来就会因用户交互发生）外零写盘、零刷写、零重启。
- 未改 `device-regression.sh` 判据；未把「熄屏」降级成 SKIP —— 屏亮态必须 PASS 这个口径不变。
- 残留观察：`out/device-regression/20261204-181518`（D5 台账原始红）与 `20261204-182621` 的日志保留未删，便于对照。
