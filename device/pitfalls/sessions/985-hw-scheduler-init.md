# #985 模拟队列中断建表，空回执不等于正常空队列

2027-01-02，`a7c9dfaf13` 的离线回归被外层 45 秒时限中断。留下的私有 SQLite 库 `integrity_check=ok`、`jobs` 0 行，只有 `control` 和 `jobs`，缺 `events`。旧 `status`、`inbox`、`inbox --if-pending` 均返回 0，最后一条 stdout 为 0 字节。检查数据库页结构无法判定应用需要的表是否齐全，静默轮询也没访问事件表。

[初始化](../../scripts/hw-scheduler.py#L100-L128)原先逐条提交建表。独立对照只在临时目录运行：为子进程的 SQLite 连接挂 `set_trace_callback`，在执行 `CREATE TABLE events` 前给子进程自身发 SIGKILL，退出码均为 −9。旧版留两表，`status`、`inbox --if-pending`、`tick` 均返回 0；将建表和唯一控制行放入同一事务后，重新打开只见 0 张表。新入口对两种残库的三条命令均返回 1，明确报告初始化不完整。这里的原子性只指建表事务，不包括目录、锁文件的创建。

[三项回归](../../scripts/test-hw-scheduler.py#L104-L132)覆盖建表出错回滚、旧库缺事件表、控制行 0 或 2。遇拒绝保留原目录，不能重建空账抵消未核实的预约或回执。仅验证[独立宿主模拟](../../reports/hw-scheduler-decision-20270102.md#中断初始化不能报空)，非真机或真实任务板。
