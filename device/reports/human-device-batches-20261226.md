# 六个设备批次：机检与实物边界

**6 批均已转机检，人工批次仍按 2026-12-26 决定冻结。** 12 月 27 日起以各夹具的断言为准，实体硬件（HIL）和观感（L4）单列，不计入机检通过率。保留原编号；旧部署命令、固定坐标、账号、镜像和恢复摘要不再使用。重开前核[真机准入](unattended-device-decision-20261231.md)，旧计划不是写入许可。

| 批次 | 机检证据（任务号前缀 `t-20261226-`） | 实物缺口与分界 |
|---|---|---|
| 1 · Phosh !2018 | `ef6b1a` [四方向注入和 inhibit](../../phosh/shell/phosh-2018/reports/phosh-2018-fixture-f5-f6-device-20261227.md)。替身与注入不经过真实传感器及手指；旧环境 `loginctl lock-session` 返回 `Access denied`，不依赖它。 | `t-20261226-824bd9`：核新版身份后分验真旋转、建议与手指点按；不重测旧件。 |
| 2 · Stevia !350 | `ae6c46` [原 T4](../../phosh/stevia/reports/stevia-350-fixture-device-20261227.md) 47 通过、12 不符；[逐键契约复测](../../phosh/stevia/stevia-350/reports/stevia-350-t4-a2-keydrag-20261228.md) 79/79。 | `t-20261226-742db7`：在役 overlay 不是 !350。先核可回退候选，另验实体竖屏、滑键、长按；T3 两个观察项不算通过。 |
| 3 · App 网格 | `02d706` [首滑四臂](../../phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-fixture-20261231.md)：仅 !2007 仍 3/3 不符，#607 单独与组合各 3/3 符合。 | 采集会扰动帧间隔，不能代替人眼。L4 仅可选抽检，不重开两张已取消的观感单。 |
| 4 · GRUB 菜单 | `890034` [QEMU/QMP](../../uefi/reports/uefi-grub-menu-fixture-20261231.md) 6/6。p71 RAM 启动和[重叠复现](../../uefi/reports/pstore-mu-uefi-initrd-overlap-repro-20261231.md)不是写盘形态证明。 | `t-20270102-103104`：真按键、菜单高亮、屏幕和启动令牌须同轮核对。缺夹具、现场救援或专项许可不做，不按旧命令改 ESP、BCB、槽或引导。 |
| 6 · Phoc !838 | `5bdc8c` [多输出](../../phosh/phoc/phoc-838/reports/t136-mr838-multioutput-20261227.md) 0002b S1–S6 6/6，仅软件输出；[!838 转正式](../../phosh/phoc/phoc-838/reports/issue438-reply-and-mr838-ready-20270102.md)不证明现件等同。 | `t-20270102-fdb2d3`：真实双输出与热插拔 H1/H2 未上机。须有 DP、EDID、独立控制和恢复；旋转、撤插至少两次、检查进程及断言，不与 Stevia 混算。 |
| 7 · 耳机 | `d259ed` [HPH/TX3](../../kernel/audio/reports/audio-headset-fixture-20261231.md) 机检 9/9；[宽带 RMS 误判](../../kernel/audio/reports/mute-ctrl-ok-rootcause-20261226.md)另看窄带对照。 | `t-20270102-cc32bc`：实物环回、假麦 0/2，另缺物理插拔。须有保护负载、线材与测量设备，不能拿扬声器或用户态回环代签。 |

[统一夹具](../fixtures/README.md)的恢复读回和屏态断言必须独立核验。每项保留同轮基线、被测件身份、有效刺激、对照、失败和终态；没有匹配实物或静默恢复路径就停。历史批次及其冻结决定可用 `git log --follow -- device/reports/human-device-batches-20261226.md` 追溯。
