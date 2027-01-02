# #986 D00 写操作退出 0 不能提前清除待确认标志

2027-01-02，[旧入口的三个反例](../../reports/daily-d00-window-20270102.md#写入回执必须逐字节确认)都在隔离根内实际运行 sensor 后只改变返回字节。空 stage 和截断 remove 虽然被拒，却因先清 `pending` 而删除本次上传并调屏；stage 的 CRLF 被 `read_text()` 规范化为 LF，甚至放行了模拟重启和基线。不同于[本机传输未退场](983-d00-transport-lock.md)，这一次命令均正常返回。

[窗口](../../scripts/launch-daily-d00.py#L537-L562)先保留原始输出，再核命令码、整条字节格式和末 LF，最后才清 `pending`。独立撤销也按[原始文件](../../scripts/launch-daily-d00.py#L623-L636)验 stage。回执不明就保留该次四件上传与隔离，不重发、调屏或发交接票；只允许已核身份的独立 probe 收尾。不能因为观察者看到文件已删除，就替执行器补一张成功回执。

[回归](../../scripts/test-d00-receipt.py)对 stage/remove 各核空、截断、尾加 NUL、CRLF；[实录](../../reports/artifacts/daily-d00-window-20270102/receipts.txt)中 8/8 保留隔离，正常对照 1/1。仅证明本机隔离判据，不能替代同机读回和远端恢复。

**相反方向也要拦。** [模拟准入反例](../../reports/daily-d00-window-20270102.md#轮值独立核封闭与写入顺序)中，槽位查询输出正确后退出 37，`[ "$(…)" = … ]` 却只保留比较结果，`set -e` 不会拦住这个 0，错误创建了 `closed`。现在[准入壳](../../patches/d00-stage-admission/admission.sh#L22-L30)先核命令状态再核单行值；[回归](../../scripts/test-d00-stage-admission.py#L134)要求同一失败不产生决策。[写者随后再查槽](../../reports/daily-d00-window-20270102.md#进入写者后第二次查槽)仍可因 `head` 吞首项错误而尝试建目录；[副本回归](../../scripts/test-d00-sensor-slot.py)用两次查询的不同退出码覆盖这个边界。未改原件，未验真实读槽或远端恢复。
