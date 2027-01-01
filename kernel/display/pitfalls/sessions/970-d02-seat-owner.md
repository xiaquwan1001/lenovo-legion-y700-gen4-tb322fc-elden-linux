# #970 中途换了桌面服务，末次读回正常也不能确认清理

[双 UID 来宾](../../scripts/test-d02-seat-guest.py)的 owners 用例只把键盘开启前一条回复中的 SessionManager 和 ScreenSaver 唯一名从 :1.4 换成 :1.8，下一条仍报原值。初版把换名当成普通触摸失败：断管关窗后再看当前值，返回 65 而不是 75，写出了 stopped。调用端会把这份回执当作可以继续清理并普通重启的依据。这个反例模拟的是**已经观察到**的短暂变化，不是推断两次采样之间发生过换名。

[控制器](../../scripts/d02-seat.py)将观察进程断联、错请求、换服务和换套接字单列为 SessionLost。仍要断管、等子进程退场，但不再签发 final；恢复检查单独失败，不能改动主机已经保存的首错。即使有末次回复，观察进程也必须正常退出。[两次 QEMU](../../../daily-next/display-input/reports/artifacts/d02-surface-20270102/uid.txt#L25)中 owners、old-reply、observer-lost、post-error 均为 75，final=0。

[独立桌面反例](../../../daily-next/display-input/reports/d02-touch-20270101.md#采证与桌面分权)只让观察进程在释放之后读回报错。窗口自己的释放与回读仍正常，桩还能记录读请求。只看调用日志或窗口退出码会漏掉此错。H09 的 bad-head 对照仍为 17/0；blind 为 17/75，保留隔离，未发重启。均非上机结果。
