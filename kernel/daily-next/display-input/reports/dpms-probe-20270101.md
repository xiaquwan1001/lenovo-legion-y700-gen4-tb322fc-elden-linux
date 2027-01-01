# vk218 后续 D02：DPMS 参考脚本离线复测（2027-01-01）

**新版 32/32 符合预期（含 2 个只读会话正例和 13 个会话/参数负例），旧版 4/4 复现误报。真实灭亮仍为 0/20；真机只读会话探针 1/1，未部署。** 只核[参考脚本](../../../display/scripts/g1-22-dpms-test.sh)的取样、判定和返回值，不签收 [D02](../../../build/drafts/vk214-daily-acceptance.md#d02-gpu内屏触控和桌面)。

## 仓根复跑

```sh
sh -n kernel/display/scripts/g1-22-dpms-test.sh
shellcheck -s sh kernel/display/scripts/g1-22-dpms-test.sh
python3 -IB kernel/display/scripts/test-g1-22-dpms.py
python3 -IB kernel/display/scripts/test-g1-22-dpms.py --legacy
```

四条各 rc=0。默认只需当前两个脚本；`--legacy` 另用本地 Git blob `85c53451297fdee3afbf155bababcf8839ea3b0b` 作旧对照。[回归桩](../../../display/scripts/test-g1-22-dpms.py)逐例创建并清理临时目录，仅执行把 `/proc/`、`/run/`、`/sys/` 映射到相对目录的副本。子进程不继承会话环境，PATH 只有文本工具，`pidof`、`dmesg`、`uname`、`sleep`、`timeout … gdbus` 均为函数桩。核对请求参数、调用顺序、关键行和进程退出码；无真实总线、设备、显示或 QEMU 调用。

当前 32/32 中，正常/延迟唤醒和只读 `--check-session` 正例放行；唯一 phoc、非 root uid/gid、`wayland-0`、真实 ScreenSaver 唯一名和 `GetActive` 形状任一不满足即 fail-closed，负例不发 `SetActive`。旧版和本版的首个请求错误均保留，不被收尾请求覆盖。

## 触发与收尾

旧版 `ss false` 后才取 `sleep 3` 的状态，且循环读 glob 首项，不一定是选中的 DSI；收尾任一量成立就报 PASS，最后 `echo DONE` 返回 0。新版选最后一个 `connected` DSI 和首个背光目录，记录完整节点名，全程固定路径。缺基线直接转收尾，不猜 DSI-1。每轮 `SetActive(true)`、`SetActive(false)` 各立即存 rc，分别等 5、3 秒后记录同轮 DPMS 和 bl_power；要求请求成功且 Off/4、On/0。失败采完本对，不再开下一轮。

收尾仍只请求一次 `true`，立即采样，至多再等 20 次（0.25 秒，不支持时 1 秒）。参照[夹具双量轮询](../../../../device/fixtures/device/screen-teardown.sh)，本探针要求请求 rc=0 且同次 Off/4，缺项不降级。`SCREEN_TEARDOWN` **只描述收尾**；进程返回首个错误（请求原码，读回不符为 1），不能只看 PASS 或 DONE。

| 合成输入 | 旧对照 | 新版实测（退出码；收尾） |
|---|---|---|
| 正常两轮、同名跨卡、背光延后一步 | — | 各 0；Off/4 PASS。两轮 5 次请求，其余各 3 次 |
| `false` 返回 17，仍读 On/0 | `ON_RC=0`，退出 0 | `ON_RC=17`，17；PASS。指定两轮仅 `true false true` |
| 最终仅 DPMS 或仅背光成立 | Off/0、On/4 均 PASS，退出 0 | 各 1；FAIL |
| card0 断开但显示 Off，目标 card1 仍 On | `OFF_DPMS=Off`，退出 0 | `OFF_DPMS=On OFF_BL_POWER=4`，1；PASS |
| 首次 `true` 返回 23，仍读 Off/4 | — | 23；PASS |
| 轮中 On/4 或 Off/na | — | 各 1；PASS |
| DSI 无 status；最终 DPMS 或背光为空 | — | 各 1；FAIL。无 status 时仅收尾 1 次 |
| 收尾请求 19 但 Off/4；前序另有 17 | — | 分别 19、17；均 `FINAL_OFF_RC=19`、FAIL |

## 追加：读日志失败和信号中断

在上一版（Git blob `a49ac29ad8`）隔离副本中，让探针内每次 `dmesg` 都返回 9，独立快照无新增错误，仍得 41 次请求、退出 0、消费端 20/20。原因是管道只取末端 `grep -c` 的输出，读不到日志也打印 0。另在首次唤醒后的等待注入 TERM，子进程返回 -15，仅 `true false`，未执行收尾。

现版先核内核读取返回码和非空正文，按每个采样点同一份快照计三项。BASE 失败时不发首次请求；AFTER 失败也执行收尾。收到 HUP / INT / TERM 时记首错，停止后续轮次，尽力用原会话收尾；强杀、断线后不能依赖 trap。D02 专用路径还要求唯一 connected DSI 和唯一背光、同启动和同核、GetActive 为 false、首轮前双读数 On/0。详见[采集与验收回归](d02-dpms-20270101.md#从采集到验收)。通用轮数和只读接口保留。首次 ShellCheck 提示 trap 调用的函数未使用，改为直接记录中断，当前两份设备脚本语法和 ShellCheck 均 rc=0。真实灭亮、实体触摸和现场观感仍未证实。
