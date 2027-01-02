# 设备专题报告

这里收录本目录的顶层报告。实验附件见[证据目录](artifacts/)，上机流水见[试验记录](trials/)。历史读数不代表设备现态。提交前可运行[索引与附件检查](../scripts/test-report-links.py)。

## 操作边界与工作树

- [真机派发与无人值守上机边界](unattended-device-decision-20261231.md) · [六批机检与实物边界](human-device-batches-20261226.md)
- [仓库精简、保留决策与工作树整合](repo-slim-audit-20261230.md) · [主题拆分依据](reorg-topic-split-coarse-20261226.md) · [重构后门禁与路径核对](local-gates-reorg-20261226.md)
- [项目进度与派单顺序：五分钟轮值、持锁上机、离线准备](experiments-review-20261224.md)
- [空窗调度：预约、串行消费与批量收验](hw-scheduler-decision-20270102.md)（冻结占窗，[模拟三锁核原件](hw-scheduler-decision-20270102.md#私有锁必须核原件)，限定首读仅验补丁副本，外层中断留证不签收，生产首窗 0/1）

## 夹具、上机与上游核对

- [夹具平台方案](fixture-test-platform-plan-20261226.md) · [首轮设备验证](fixture-platform-device-20261226.md) · [功能注册表](feature-registry-20261219.md)
- [Android 与 UEFI/GRUB 只读预检](device-batch-android-uefi-20261226.md) · [D1 写盘尝试与切回 Android](device-d1-ondevice-20261226.md)
- [ATL !383、GTK !10837 与 droid-juicer !46 设备核对](device-tests-atl-gtk-misc-20261226.md) · [droid-juicer !46 源码语义](droid-juicer-46-source-audit-20261226.md)
- [12 月 23 日上游跟进](upstream-followup-20261223.md)

## 恢复与故障调查

- [状态检查与恢复尝试](device-state-check-restore-20261219.md) · [平板开发环境恢复](tablet-devenv-restore-20261219.md) · [VPU 固件恢复](fw-vpu35-p4-restore-20261220.md)
- [Linux 根重建方案](linux-rebuild-plan-20261218.md) · [Mobian 根重建事故](incident-20261219-mobian-rootfs-mistake.md) · [网络自测间歇失败](selftest-flake-investigation-20261219.md)
- 硬复位：[初查](reboot-investigation-20261215.md) · [增量调查](reboot-investigation-20261215-b.md) · [平板侧 hub 线索](reboot-investigation-hub-20261215.md) · [供电时序对账](reboot-r108-correlation-20261215.md) · [现场取证](reboot-r108-instrument-20261215.md) · [fstrim 对照](t134-fstrim-20261216.md)
