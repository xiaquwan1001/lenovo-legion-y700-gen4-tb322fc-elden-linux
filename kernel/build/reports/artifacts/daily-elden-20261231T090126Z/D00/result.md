# D00 4/4

elden-20261231T090126Z · 1222b49446 · 09:06:29–09:08:29 UTC · 生产 vk212。[窗口基线](window-baseline.tsv) `f134ed9e6d16b30843758b29beab90e43db4f3663edfb56b9482aea5badebbe9`。仅普通重启，没有进入 bootloader 或部署模块。

- [出发](round-1/pre.tsv) a18d819b 即[独立对照第二轮](../../sensor-ready-elden-20261231T084850Z/samples.tsv)撤销条件后的生产系统，不重复计为新启动。b、boot_b d7265948、GRUB 06c23a40、[用户态版本与恢复条件](baseline.tsv)。预检 hapticd 缺件 auto-restart 203，非零故障基线。
- [亮屏](round-1/baseline/pre-quick.txt) On/0，grim 66121 B；[quick](round-1/quick.json) 6 秒，8/0/2，截图 66121 B，windows 无窗口、ui-row 非 quick 跳过。[清点](round-1/baseline/functions.tsv) Adreno 830、Turnip、165 Hz、声卡、FastRPC 监听 1；[SCMI 双簇、蓝牙上电](round-1/baseline/runtime.tsv)。实体观察、双口附件及配对不在本卡。
- 清点后安装临时条件，普通重启到 [a6040037](round-1/post.tsv)，生产 UTS、槽、摘要和根设备均一致。电量 100%，30.5→31.1°C。[返回](round-1/baseline/post-sensor.tsv)确实等待 1 秒，监听 1、拒绝和重启 0，撤销后原进程仍在、drop-in 0、failed 0、蓝牙上电。两次生产启动各有 DSI PLL lock failed 4 条，vblank timeout 和提交 -110 各 0，不代表未装等待条件时也能可靠启动。
- [事件](round-1/events.tsv) rc=0 restore=0，31 对原始输出逐件核过；[清点](round-1/baseline/private.sha256)及[返回](round-1/baseline/post-private.sha256)日志与摘要一致。夹具[熄屏](round-1/screen.txt) Off/4，租约 free=1。仅签收本次带临时条件的可逆对照。
