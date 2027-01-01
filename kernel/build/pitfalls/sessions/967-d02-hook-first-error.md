# #967 保存了 trace 首错，仍可能被下一条命令的退出码覆盖

[旧健康钩子](../../reports/artifacts/daily-elden-20261231T020934Z/D01/fixture/hooks.sh#L62)在 `trace_read` 失败时设 `rc=76`，随后无条件运行服务检查。脚本开了 `set -e`，第二条命令若也失败，shell 在执行末尾的 `exit "$rc"` 前就按后错退出。仅测单故障看不出区别。

[隔离对照](../../scripts/test-daily-d02-reference.py)只把归档钩子的卡名、目录和轮次改为 D02 单轮。正常、跟踪丢记录、同时丢记录且服务检查报 73，health 依次返回 0、76、**73**。这是桩注入，不是 D01 实机故障。

[D02 包尾](../../scripts/d02-aux.sh)改为先验 trace，失败就不执行服务检查；[主机清理](../../scripts/d02-hooks.sh)分列主错和清理码。[双错回归](../../scripts/test-daily-d02-hooks.py)要求 `aux-first` 无 `runtime_rc` 且状态为 76/0，`aux-both` 为 73/75；两者都不能进 quick。复跑与未覆盖范围见[隔离窗口](../../reports/daily-d02-window-20270101.md#钩子单包与独立恢复)。
