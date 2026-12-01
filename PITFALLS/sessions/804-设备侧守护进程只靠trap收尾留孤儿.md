## #804 设备侧「测试用守护进程」只靠 `trap` 收尾 ⇒ 外层被 SIGKILL/断链时留孤儿（还会占着已消失的虚拟 evdev 节点）

**现象（2026-12-01，真）**：新写的 `scripts/gesture-apk-flows.sh --go back-swipe-config` 每次跑完自检都 PASS，
半小时后 `ps -eo pid,args | grep '[l]isgd'` 却看到 **4 个** lisgd：部署实例 1 组 + **3 个孤儿**
（`ppid=1`、命令行里绑 `/dev/input/event9`、回调是 `/tmp/elden-gaf-probe/probe-*.sh`）。
时间戳对得上：正是最早几次**手工试验**——那时外层用的是 `scripts/device-ctl ssh`（默认 `S_TIMEOUT=10`），
命令被 10 s 超时杀掉，而设备侧探针脚本的 `trap 'kill_lisgd …' EXIT INT TERM` 根本没机会跑。

**根因（两条叠一起）**：

- **① 设备侧脚本的收尾全押在 `trap` 上**，没有硬截止时间盒 ⇒ 被 `SIGKILL`（`timeout -k`）或 SSH 断链时，
   它起的后台守护进程（本例 = `lisgd-edge-swipe` supervisor + 它 fork 的 `lisgd`）会被 init 收养、继续跑。
- **② 收尾只 `kill` 单个 pid**，没按进程组 → 即使 `trap` 跑了，漏杀 supervisor 里的子进程也可能留下半套。

**判据（一轮跑完立刻查，两条都要空）**：

```bash
scripts/device-ctl ssh "ps -eo pid,args | grep -E '[l]isgd-edge-swipe' | grep -v '^ *1227 ' "  # 除部署实例外应为空
scripts/device-ctl ssh "ps -eo pid,args | grep -c '[l]isgd ' | head -1"                       # 只应有部署那只 child
```

**修法（已落 `scripts/lisgd-swipe-config-probe.sh`，可当模板）**：

- 起后台件时套**两层**：`setsid timeout -k 2 <PHASE_TTL> env … "$EDGE" &`
  `setsid` ⇒ 自成进程组（后面按组杀）；`timeout` ⇒ 硬 TTL（本脚本被 SIGKILL 时**这一层仍会把 supervisor 收掉**）。
  `PHASE_TTL` 由脚本按 attach 窗口现算（`attach_ms/1000 + 25` s），**不写死**。
- 收尾 `kill -TERM -- "-<组长 pid>"`（负号 = 整组），再轮询 `kill -0 -- "-<pid>"` 3 s，
  仍在就 `kill -KILL -- "-<pid>"`，最后**核实组真的消失**并把结果写进输出（`cleanup=ok|failed`）。
- 宿主机侧把 `cleanup=failed` 当 **FAIL**（不是「跑完了就算」），并在报错里给清理命令。
- **反面教材**：`timeout` 包在 shell 前面**不会**把它收到的 TERM 转发给子进程（本机实测：`timeout … sleep 88` 被 TERM 后 `sleep` 仍在），
  所以「用 `timeout` 包一下就安全」是错的 —— 必须**按进程组杀** + 让 `timeout` 管住 supervisor 本身。

**复现/验证（做过，40 s）**：`device-ctl ssh "timeout -k 1 -s KILL 4 sh /tmp/elden-gaf-probe.sh …"`
⇒ t+2 s 能看到残留的测试 supervisor；**t+45 s（TTL=30 s 已过）只剩部署实例** ⇒ TTL 兜底有效。
