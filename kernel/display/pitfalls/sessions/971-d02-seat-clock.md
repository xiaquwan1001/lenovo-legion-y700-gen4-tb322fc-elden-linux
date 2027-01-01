# #971 单步都在 3 秒内，关窗仍可能超过 5 秒

[旧版对照](../../../daily-next/display-input/reports/artifacts/d02-surface-20270102/close.txt#L8-L13)让界面收到 EOF 后等 2.55 秒，观察者在最后一次读回前也等 2.55 秒。各自没有碰到 3 秒上限，合起来却超过 [H09 关面命令](../../../build/scripts/d02-dpms-window.sh#L56)的 5 秒。[来宾](../../scripts/test-d02-seat-guest.py)从发起取消到收回控制器退出码用了 5.257 秒，仍看到 final 和 65。这个计时不是 final 写入时刻，也不说明主机接受了它。

[另一次取消](../../../daily-next/display-input/reports/artifacts/d02-surface-20270102/close.txt#L152-L161)只用了 0.532 秒，控制器报 keyboard cancelled，界面末事件却是 stop-bus。旧判据接受任意 stop- 前缀，独立读回正常就写 stopped，模拟回程 255/0。不能把总线异常解读成界面看到了断管。现在异常退场须由窗口返回 65 且末事件恰为 stop-eof；来宾 bus-error 专门检查这层区别。

- [控制器](../../scripts/d02-seat.py)给退场各步同一个单调时钟截止点。取消可能在检查键盘时到达，要把已花的时间算进去。错轮、过期或未来时刻也要断管；仅等待窗口退出会漏掉管道末尾的 stop-eof，必须在异常继续抛出前读完。记录退场事件不等于可以发 final。
- [请求方](../../../build/scripts/test-daily-d02-seat.py)自己核送达和读回。控制器可能早已因设备头错误退出，留下同轮正确的 stopped，无法替请求方拒绝迟到的取消。用 preexpired 区分“回执内容正确”和“请求按时送达”，用 late、hung 区分读回后迟答和外层超时。核事件表里的首错、恢复码、待清理标记及重启次数，不拿夹具所期望的返回码当实测。

[共同限时及隔离复跑](../../../daily-next/display-input/reports/d02-touch-20270101.md#关窗共同限时)只使用同机时间差。不能把两台机器的单调时钟相减，也不能用超时推定远端已经退出。
