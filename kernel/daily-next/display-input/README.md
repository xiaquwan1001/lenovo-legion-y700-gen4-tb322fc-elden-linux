# 日用显示与输入（daily-next/display-input）

## 日用验收

- [生产 Linux 实机清点](reports/d02-production-20270101.md)：4/4 采证工具在 PATH，核过 DSI、背光和 SPI 触摸父链；未运行渲染负载，不计候选成绩。[生产桌面与 Python GI](reports/d02-production-20270101.md#桌面会话与-python-gi)实读 1/1，套接字 2/2、服务 3/3 与 phoc 同 UID；[隔离观察进程](reports/d02-touch-20270101.md#观察进程不连接-wayland)两次各 4/4，零 Wayland 连接，私有桌面 B 6/6。
- [D02 准备：DPMS 参考脚本离线复测](reports/dpms-probe-20270101.md)。旧版 4/4 误报，当前升级后隔离回归 32/32；此前 15/15 仅为旧格式快照。真机只读会话探针 1/1，真实灭亮屏 0/20。
- [D02 窗口预检](reports/d02-window-20270101.md)：冻结入口只接 D00/D01；31/31 离线演练，旧时限 200 秒不足以串行覆盖至少 280 秒负载。[独立候选的隔离演练](../../build/reports/daily-d02-window-20270101.md)238/238（原 55、D02 183），无实机入口。
- [D02 单包钩子与独立恢复](../../build/reports/daily-d02-window-20270101.md#钩子单包与独立恢复)：隔离 15/15，含[双错保首错](../../build/pitfalls/sessions/967-d02-hook-first-error.md)；[四段失联](../../build/reports/daily-d02-window-20270101.md#四段失联与独立恢复)28/28，4 例释放、24 例继续隔离。[首次 Off 后中断](../../display/pitfalls/sessions/972-d02-completion.md)不能只凭 Off/4 重启。工作 2700 秒、回程 900 秒，不是实测时延。
- [D02 二十轮采集与验收](reports/d02-dpms-20270101.md)：采集到验收隔离回归 26/26，独立消费端 67/67（4 正、63 负），D01 历史日志格式 6/6。[H09 接入、取件及恢复](../../build/reports/daily-d02-window-20270101.md#dpms-接入与恢复)隔离 19/19，采集 SSH 单独限 360 秒；后续上机 `t-20270101-acffe4`（0/20）。
- [D02 渲染进程采证](reports/d02-render-20270101.md)：隔离 28/28、证据变体 44/44；宿主两次 llvmpipe 负对照均拒收。[H09 单包复核与清理](../../build/reports/daily-d02-window-20270101.md#渲染单包与异常恢复)隔离 29/29，候选 0/2。
- [D02 三档亮度与原值恢复](../../build/reports/daily-d02-window-20270101.md#三档亮度与原值恢复)：隔离 31/31，候选 0/3。[AW99706 的两列读数](../../display/pitfalls/sessions/965-backlight-echo.md)不能单独证明写入成功或面板亮暗。
- [D02 SPI 触摸、测试面与现场动作单](reports/d02-touch-20270101.md)：H09 隔离 35/35、消费端 44/44；[双指判据](../../display/pitfalls/sessions/966-type-b-slot.md)按同帧重叠核对。另验[同轮提示与键盘](reports/d02-touch-20270101.md#同轮提示与断联关窗)、[分权读回](reports/d02-touch-20270101.md#采证与桌面分权)、[关窗共同限时](reports/d02-touch-20270101.md#关窗共同限时)及[控制器退出与清理](reports/d02-touch-20270101.md#控制器退出与控制目录清理)：H09 私有 GTK B 24/24、双 UID QEMU 两次各 30/30。[仅有窗口结论](../../display/pitfalls/sessions/974-d02-seat-exit.md)不能重启。[请求过期](../../display/pitfalls/sessions/971-d02-seat-clock.md)不重启，[观察中断](../../display/pitfalls/sessions/970-d02-seat-owner.md)不发清理回执，[抢点反例](../../display/pitfalls/sessions/969-d02-cue.md)有触控表仍不开键盘。独立测试含[移焦与靶点反例](../../display/pitfalls/sessions/968-d02-surface.md)；Phoc 空会话启动 6/9 超时。候选实体点按 0/10，双指、滑动、键盘及观感未证实。[操作者回执原始字节](reports/d02-touch-20270101.md#操作者回执原始字节)修复后隔离 17/17，82 次跨 UID 读回均拒；[命令替换会截尾或丢 NUL](../../display/pitfalls/sessions/978-d02-operator-bytes.md)不能用作回执判定。

## 已迁报告

- `kernel/display/reports/gpu-old-account-audit-20261227.md` → [reports/gpu-old-account-audit-20261227.md](reports/gpu-old-account-audit-20261227.md)

## 未迁原位

- [route-plan-20261220-hw.md](../../sensors/reports/route-plan-20261220-hw.md) 仍被 GPU 压力复现任务 `t-20261226-8c761c` 引用，保留原位；映射见[第三批迁移报告](../../upstream/reports/kernel-layout-wave3-20261231.md)。
