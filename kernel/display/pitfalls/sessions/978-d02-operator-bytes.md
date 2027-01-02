# #978 操作者回执不能经 Bash 命令替换搬运

[旧/新对照](../../../daily-next/display-input/reports/artifacts/d02-wire-20270102/wire.txt)：旧 [operator()](../../../build/scripts/d02-dpms-window.sh)用 `reply=$(timeout ... python3 ...)` 读取回执。Bash 丢弃结尾换行、清除 NUL，无法区分原始字节；旧入口仍把尾 LF 截尾、双 LF 和 NUL 变体判为正常，键盘坏回执以 0 完成并模拟普通回程，关窗坏回执仍允许清理后回程。原日志出现 `ignored null byte in input`。

改为把 stdout 直接写私有文件，另生成预期文本，`cmp -s` 精确比较后才记录 operator 日志；非零退出在比较前保留，坏原件留作诊断。新 [QEMU 协议组](../../../display/scripts/test-d02-seat-wire-guest.py)与 [H09 适配器](../../../build/scripts/test-daily-d02-wire.py)隔离 17/17，82 次跨 UID 读回均拒，17 个控制目录均移除。`full` 238/238、既有 QEMU 双 UID 30/30 复核。

仅证明当前沙箱 operator 回执的字节语义；真实 H09 的 SSH、现场操作者时延和本次候选运行均未验证。
