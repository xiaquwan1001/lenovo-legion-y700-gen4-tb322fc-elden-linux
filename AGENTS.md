# Y700 / elden · 主线 Linux

[踩坑索引](device/pitfalls/PITFALLS-INDEX.md) · `device/scripts/pitfall query <关键词> --all`

- [无人值守上机](device/reports/unattended-device-decision-20261231.md)：常规真机任务可派发；先过 QEMU，持租约和桥锁用 `device/scripts/device-ctl who` 核机。缺权限不绕过。待测项用 taskboard `[需后续上机]`、`device:y700`。不为 Android 开机向导重置设备。
- fastboot 优先于 EDL；RAM 启动只走 b 槽 `device-ctl fb-boot`（a 槽 dtbo 会卡启动）。写分区、槽、固件或 GPT 前备份覆盖区与 GPT 双表，留回滚路径，写后读回。本机不支持 `fastboot fetch`，GPT 不跨容量，归档镜像不原地改写。
- 宿主交叉编译：[内核](kernel/build/scripts/build-kernel.sh)（裸 make 会改坏配置）、[Phosh/Phoc](phosh/scripts/build-phosh-fork-tests.sh)。新核配整套同版模块；kexec 前卸载 `qcom_iris`，否则新核访问视频寄存器可能异常。
- [上游发信](kernel/upstream/scripts/send-gate.sh)须用户核对定稿和收件人；普通原线程回信同版确认一次即可。内核 DCO 核署名来源，不代签，不代发须本人报送的发现。
