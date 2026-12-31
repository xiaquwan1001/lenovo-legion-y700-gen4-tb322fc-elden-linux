# 日用挂起与唤醒（daily-next/suspend）

- 已迁报告：[低电量下两次启动的挂起取证](reports/suspend-fail-20261218.md)。上一轮关机和下一轮 `-EBUSY` 分属不同的 `boot_id`。
- 真机验收：[D08 真挂起与唤醒](../../build/drafts/vk214-daily-acceptance.md#d08-真挂起与唤醒)要求 5/5 轮真实进出 s2idle，每轮至少 60 秒，唤醒后 180 秒内复核功能。熄屏不算挂起。
- 原位保留：[挂起资源采样脚本](../../power/scripts/suspend-resource-sample.sh)和[显示与电源状态日志](../../power/reports/persistent-display-log-20261227.md)。
