# D00 4/4

elden-20261230T152154Z · 2026-12-31 00:08–00:10 UTC。只用生产 vk212（g0c176e8fd5eb），未进 BL，未部署模块。[生产身份](window-baseline.tsv) SHA-256 3386d0a75083575e246bcf9ee82ca473ac2ba658d31b2e300a2da2047e3a1387。

- [前检](round-1/pre.tsv) 与 [恢复](round-1/post.tsv)：boot_id f1dac1ba → e3a75e4b，系统普通重启，原 UTS、b 槽、boot_b d7265948、GRUB 06c23a40、失败单元 0、根 /dev/sda17 一致。回程 100%、31.9°C，熄屏读回；[事件](round-1/events.tsv) rc=0 restore=0，租约释放。
- [quick](round-1/quick.json) 8/0/2，windows 无前台窗口、ui-row 非 quick 项，不能计通过；[清点](round-1/baseline/functions.tsv) Adreno 830 EGL/Turnip、ALSA Lenovo-Y700-Gen4、FastRPC 0660、监听进程 1、权限拒绝 0、Wi-Fi 已关联。设备完整日志与 cmdline 只留本地，见[哈希](round-1/baseline/private.sha256)。
- [只读探针](round-1/baseline/runtime.tsv) rc=0，policy0/6 分别 SCMI 0–5/6–7，BlueZ 控制器上电。本次未接外设，实体屏幕、声学、蓝牙传输、换口、挂起等按各卡另测。
