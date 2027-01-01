# #966 不能靠 evtest 的 SLOT 行数或两个 tracking ID 判双指

[B01 vk218](../../../build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv#L3) 的输入驱动与 HEAD `5cedc06ef711` 一致。核对该树的 `drivers/input/input.c:156–204`：选槽只改当前槽，待不同槽有变化才向用户态插入 ABS_MT_SLOT；同一槽没变的轴也不发。该槽前一次释放时没有把 X、Y 归零。触控驱动 `touchscreen/novatek-nvt36xxx-spi.c:661–690` 每帧按 ID 选槽，报位置后才同步；`input-mt.c:195–259` 还会合成最早手指的 ABS_X/Y。一次拖动可能只有一个轴更新，连续两次单指也能有两个不同 ID。

[消费端](../../scripts/d02-touch.py)从设备头取当前槽，每槽单独保留本次打开后确实见过的坐标；没有基准的首帧拒收。仅在 SYN_REPORT 比对存活槽，双指须有共同前后帧，两只都在同一帧间移动。不能拿指针模拟轴补缺、数 TRACKING_ID 或拿两帧交替移动当同帧。SYN_DROPPED 后本次序列不连续，不能从下一行继续计数。

[隔离反例](../../scripts/test-d02-touch.py)覆盖从槽 2 开始、首帧不带 SLOT、复用同槽只改一轴、仅指针轴、丢帧、静止和交替双指。独立[真实 evtest 格式对照](../../scripts/test-d02-evtest.py)的输入也全是合成文本，不是设备触点。实体归属、OSK 和观察另见[采证边界](../../../daily-next/display-input/reports/d02-touch-20270101.md)。
