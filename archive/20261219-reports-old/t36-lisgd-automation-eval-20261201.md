# T36 边缘滑动：能不能自动化？（2026-12-01 评估与裁决）

> 背景：`T80` 要把「只能真手指」的验收改成机器判据。T55/T58/T51 已经改成机器判据并上机 PASS
> （见 `archive/20261219-reports-old/osk-flows-20261201.md` §9–§11、`archive/20261219-reports-old/gesture-apk-flows-wlrctl-probe-20261201.md` 附二）。
> 这一份只回答 T36 剩下的两处边缘滑动。

## 1. 实测事实（不是推断）

| 事实 | 证据 |
|---|---|
| 部署中的 `lisgd-edge-swipe` **按名字绑定物理触摸屏节点**，启动时解析一次：`node=/dev/input/event4` = `NVTCapacitiveTouchScreen` | `/var/log/lisgd-edge-swipe.log` 首行；`packaging/elden-userland/files/usr/local/bin/lisgd-edge-swipe` §3 的 `TOUCH_NAME` 解析 |
| `uinput-touch` 每次注入都**新建**一个 evdev 节点（`elden-virtual-touch`） | `libinput debug-events`：`DEVICE_ADDED elden-virtual-touch … calib` |
| 因此注入的手势到不了部署实例：靶子窗口在、手势命令 `rc=0`、lisgd 日志**零触发行** | 2026-12-01 12:5x 上机，`out/gesture-apk-flows/*/back-swipe-osk.log` |
| lisgd 的手势表**按 transform 选物理边**（本机 transform=90 ⇒ 视觉左缘 = 物理 B，方向 `DU`/`RL`/`DRUL`/`DLUR`） | 同一日志的手势表行；`visual_left_edge()` 同表 |
| 我们自己的 `edge_geom` 曾经**完全忽略 transform**（恒发物理左缘横滑）⇒ 即使注入能被看到也永远不匹配 | 本轮修前/修后 `--selftest` 的 A6a 断言 |

## 2. 两条路线与裁决

**路线 A（部署实例层）＝ 不可自动化。** 要让部署中的 lisgd 看到注入事件，只能把注入写进物理触摸屏节点
（要求真的摸屏）或重启 lisgd 让它改绑虚拟节点（之后日常线就没有手势了）。⇒ **T36 的「窗口真的关了」这一句，
注入永远证不了。**

**路线 B（配置/映射层）＝ 可以自动化，值得做。** `lisgd-edge-swipe` 有两个现成的环境变量钩子：
`ELDEN_TOUCH_NODE`（指定节点）与 `ELDEN_BACK_CMD_L/R`（改回调）。所以可以：
1. 用 `uinput-touch hold-swipe <attach_ms>` 起一次「已知几何 + 已知方向」的注入，**借它建立的那个虚拟节点**；
2. 在 attach 窗口内起一个**测试用 lisgd**：`ELDEN_TOUCH_NODE=/dev/input/eventN ELDEN_BACK_CMD_L=/tmp/probe.sh`；
3. 断言 `/tmp/probe.sh` 被调用（写一行日志），且**方向/边**与 transform 表一致；
4. 反向用例：把 transform 换成 0/180/270 各跑一次，确认物理边随之改变（这就是本轮 `edge_geom` 那个 bug 的回归网）。

**这条路线证的是「手势表 + 方向映射 + 回调」这一层**（我们改的就是这一层），
**不证**「phoc 把触摸投给谁、窗口真的关不关」。所以：
- 它能把 T36 的「配置正确性」变成机器判据；
- 「手感/真的关窗」仍归人工（与 `T36` 现有 1/3 已人工验收那条并列）。

## 3. 落地建议（给下一轮）

- 在 `scripts/gesture-apk-flows.sh` 增一个 `back-swipe-config` 检查（默认 `--dry-run`；`GESTURE_APK_FLOWS_TEST_LISGD=1` 才真跑），
  判据 = 测试 lisgd 的回调日志出现 1 行且边/方向与表一致；阴性对照 = 换 transform 后**不**触发原边。
- 保持 `back-swipe-osk` / `back-swipe-fullscreen` 的 SKIP（现状已写明根因与两条路线），**不要**把它们改成 PASS 判据。
- `TASKS/next/T36.md` 的口径改成：「配置层 = 机器判据（路线 B）；手感 + 真关窗 = 人工」。

## 4. 与「消灭物理操作」总账的关系

| 项 | 结论 |
|---|---|
| T55 ⌫ | ✅ 机器判据（PASS） |
| T58 completion 点击+上屏 | ✅ 机器判据（PASS） |
| T51 apk 装卸 | ✅ 机器判据（PASS；GUI 提示窗归 cell 内，判不了） |
| T49 keypad 回程 | 🟡 待 OSK 注册 AT-SPI（drop-in 已上机，下次登录生效） |
| T36 边缘滑动 | ❌ 部署层不可注入；🟡 配置层可按路线 B 自动化 |
| T28 IME popup 可视层 | ❌ 归人（IM 座位同一时刻只能一个 input_method） |
