# 跨主题进度与待测顺序（2027-01-01）

**原批重新派发 7 项均已交付并复核；本轮追加收尾 S2、B14、D02 证据和 3 次真机只读操作（D02 生产清点、D02 会话探针、P10 生产根复核）。** 日用核 vk218 的必需前置签收 **15/22**；H2-C1 真机连续健康配对 **0 对**；Stevia 候选 **3/7** 次布局事务超时。任务交付只代表拿到了约定的测试、反例或设计，不代表设备通过。

## 下一轮先做什么

1. **日用核：D02 入口仍未开放。** [本批签收表](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/accepted.tsv)到 [D00 生产基线 4/4](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D00/result.md) 和 [D01 独立 RAM 启动并回生产 3/3](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D01/result.md)。后者依赖临时用户态条件，不与[早一批 2/3](../../kernel/build/reports/artifacts/daily-elden-20261231T050528Z/D01/result.md)拼样本；vk218 未常驻。复算 [B01 制品](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) 7/7、[H09 输入](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/H09/inputs.sha256) 33/33 摘要相符，但[启动器](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/H09/launch.sh.txt#L11)只接 D00、D01；本轮真机只读清点和会话探针不改变签收。
2. **同机串行，不把依赖满足当作上机许可。** [日用验收表](../../kernel/build/drafts/vk214-daily-acceptance.md#d02-gpu内屏触控和桌面)列出 D02–D07 六项。先审执行、失败恢复和同包 QEMU 对照，再逐项测显示与实体触控、声学与触觉、无线、供电与双口、相机与硬解、传感器与存储等。六项全过再做 D08 五轮真挂起，最后 R00 独立复核；D09 性能另计。本轮没有改签收或扩大启动范围。
3. **H2-C1：不重开健康轮。** [真机 C0](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-c-device-20270101.md)恢复读回 4/4、严格 LINE 2/4、全项仅 1/4；C1 在探针前回退，另一次诊断到 SSH 不计合格。复位来源未证实，按 [C2 复核](../../kernel/usb/reports/dwc3-v19-h2-c1-a3-dispatch-20261231.md#2027-01-01-第二批取证与-c2-复核)不复用 STOP。[B7.HW](../../forensic/reports/h2-c1-early-file-20270101.md#b7hw-后续上机) `t-20270101-906553` 仅立项：还需专用观察器、同根归属、无观察器／只采／采写三臂扰动预算和独立救援。A4.F `t-20261231-11a02e` 仍依赖 A4.C `t-20270101-393d8e` 及 pulse 专项许可与现场救援 `t-20270101-ad4e83`；不派注入、`timeout1` 或换路。

## 七项派单与复核

| 任务板编号 | 本批证据 | 仍要区分或补测 |
|---|---|---|
| `t-20270101-680b57` | [D02 探针](../../kernel/daily-next/display-input/reports/dpms-probe-20270101.md)：旧版 4/4 误报；保留请求首错、固定连接器并核 DPMS 与背光，新版隔离回归 32/32（含只读会话模型）；[真机只读会话探针](../../kernel/daily-next/display-input/reports/d02-dpms-20270101.md) 1/1 | 真机灭亮屏 0/20，未验面板观感与实体触控 |
| `t-20270101-ca310e` | [B12 防重发](../../forensic/reports/h2-c1-early-ledger-20270101.md)：11/11；5 处进程中断、16 次读回后均拒绝再领 | 仅可信单机账至多一次，空槽不准补发，非断电留存证明 |
| `t-20270101-5bc091` | [B13 两段切根](../../forensic/reports/h2-c1-early-handoff-20270101.md)：无盘 QEMU 直接移交 `/run` 有回执 2/2，额外挂载覆盖后 0/2；离线回放 6/6 | 真机挂载交接未证实，不能补作回退轮证据 |
| `t-20270101-db3644` | [S1 撤屏与失名](../../phosh/stevia/reports/stevia-replug-20270101.md)：10/10 命中时序，原版两次断言；候选 7/7 正常退出，恢复输入 4/4 见协议转发 | 3 次超时均在末次 ack 后、同面 commit 前销毁；查 Phoc 未完成事务。零输出后重插未证实 |
| `t-20270101-5e6421` | [W1 无线供电](../../kernel/mainline-next/wireless/reports/wcn7861-reentry-20270101.md)：16/16 组失败重进对照；1,023 个非空子集都返回 0，217 个发齐 8 项，仅 16 个与全量逐字相同 | 硬件是否保留旧请求、是否需全量重投未证实 |
| `t-20270101-cb4b2c` | [T1 校时](../../hostnet/reports/time-baseline-offline-20270101.md)：14/14 离线回放；302 与 200 同样触发设时，失败仍记 step，120 秒不是硬上限 | [现场仅 1 次 DNS 通、NTP 不通](../../hostnet/reports/time-baseline-captive-portal-investigation-20261219.md)；强制门户、完全离线冷启仍未上机 |
| `t-20270101-558dc5` | [N5 外接键盘](../../ime/reports/stevia-120-decision-20270101.md)：本地 0.59.0 Phoc 能分发，Stevia 源中抓键请求 0 命中 | 五组验收未上机，先验证不丢键、不跨焦点回送，暂不投稿 |


### 本批追加收尾（不改变签收）

- **S2 / B14**： [Stevia S2 逐行复核](../../phosh/stevia/reports/stevia-pending-20270101.md)保留 3/10 超时及归属未证实；[H2-C1 B14](../../forensic/reports/h2-c1-early-file-20270101.md)真机可归属组为 0，未上机、未部署。
- **D02 真机只读前置**：[生产清点](../../kernel/daily-next/display-input/reports/d02-production-20270101.md)为 4/4 工具、1 render、1 DSI、1 背光、1 SPI 触摸，前后同 boot Off/4；[会话探针](../../kernel/daily-next/display-input/reports/d02-dpms-20270101.md) `--check-session` 1/1，未发 `SetActive`。两者均不改变 D02 日用签收，20 轮灭亮仍 0/20。另做[采集到验收隔离回归](../../kernel/daily-next/display-input/reports/d02-dpms-20270101.md#从采集到验收) 26/26、消费端 67/67；H09 仍用桩，单次 SSH 时限 90 秒短于 160 秒固定等待。
- **P10 真机只读复核**：[逐包与 OSK 报告](../../phosh/shell/reports/phosh-packages-device-20270101.md)为 41 项中 29 项在机、9 项有候选、3 项无本地 policy；Stevia 单进程在役但文件校验与包清单不符，无 divert/hold，升级覆盖风险未解；未安装、卸载、升级或调屏。



首批归档前快照：任务板 **242 → 249**，交付数 **185 → 192**。收单时在途和可直接领取各 0；35 张草稿（P1/P2/P3 = 3/16/16）、1 张受阻、1 张等前置、2 条历史失败、18 条取消。草稿数不是待派数。本轮只更新以下 7 张 `t-20261226-` 草稿的标题和验收，不改依赖或历史结果。

- **2 张不重派**：`3b39a0` [Mu p71 已真机复现 initrd 覆盖 4 MiB ramoops](../../uefi/reports/pstore-mu-uefi-initrd-overlap-repro-20261231.md)，不为此改 GPT；`7b3f9a` [iio #442 已报](../../sensors-userspace/reports/outbound-20261227.md)，[!421 集成回归](../../sensors-userspace/reports/iio-421-integration-20261230.md)与[连续三对驱动重入](../../sensors-userspace/reports/iio-442-reentrancy-20261229.md)分开计。
- **1 张转交、4 张缩小范围**：`383f8b` 转 N5，`311adf` 只留 T1 两种现场冷启。`824bd9` [Phosh !2018 夹具](../../phosh/shell/phosh-2018/reports/phosh-2018-fixture-f5-f6-device-20261227.md)覆盖 inhibit，仍缺实体旋转与手指；`742db7` [Stevia !350 T4](../../phosh/stevia/stevia-350/reports/stevia-350-t4-a2-keydrag-20261228.md) 79/79 是注入，另核在役件、真手指与长按；`c48902` [ATL !383](../../atl/reports/atl-dialog-click-closure-gap-20261229.md)先区分按钮 `onClick` 与随后的 dismiss。旧失败的 !350 与 [PMS !418 后继复测 6/6](../../phosh/pms/pms-418/reports/pms-418-rework-device-20261226.md)均不按旧单重跑。
- [耳机夹具](../../kernel/audio/reports/audio-headset-fixture-20261231.md)机检 9/9，耳机环回、假麦注入还缺实物。[主线基线](../../kernel/mainline-next/baseline/reports/repin-decision-20270101.md) 26 项为 1 撤、2 替换、23 原样，不据此切日用。[内核回信](../../kernel/upstream/reports/mail-reply-gate-decision-20270101.md#实际投递)两封请求暂缓合入和一封 AW99706 本人回复均有回读，不重发。

---

## 2026-12-24 历史快照

> 下列 §0–§2 保留当时的读数和任务编号，不作当前派单依据。分主题快照：[Phosh](../../phosh/reports/experiments-review-20261224.md) · [传感器](../../kernel/sensors/reports/experiments-review-20261224.md) · [音频](../../kernel/audio/reports/experiments-review-20261224.md)。

## 0. 一页结论（按状态）

| 路线 | 状态 | 关键数字/读数 | 下一步（谁做） |
|---|---|---|---|
| kexec 暖启新核 panic（iris/PAS） | **已上机定位**（残留源已证实；底层保护层级未证实） | 触发 uevent=`aa00000.video-codec` add；`modprobe qcom_iris` 单因复现；panic 栈 `__pi_memset_generic ← iris_fw_load ← iris_core_init ← iris_open ← v4l2_open`；对照 a/b 后暖启存活 5 s 无 abort | 退出链 quiesce 方案调研（researcher，t-20261224-756996）；未证实项：`rmmod` 只走 `qcom_pas_shutdown` 为何足够、TZ/XPU vs PAS/IOMMU 层级、一次 `rmmod` 卡 D 态原因 |
| DTS/binding 审计（elden 0019） | **已上机（fastboot boot 零写盘）** | schema 诊断 1→0；5 个 binding 5/5 rc=0；iris 板级 `firmware-name` 生效（h264/hevc 各 24 帧 framemd5 MATCH）；wl2868c 5/5 supplies；BT `hci0 UP RUNNING`；触觉两路 FF_RUMBLE rc=0；运行 >379 s，failed=0 | 未刷 boot_b；`kexec-boot.sh` 假绿判据/`serial-fanout` 旧路径等债另修 |
| pstore ping-08 rebase（initrd 重叠 zone） | **真机守卫行为 PASS；原 UEFI/GRUB 路径未复现** | QEMU 4/4 + ramoops A/B PASS；真机守卫三段重叠 zone 被 ignore 并继续启动；生产恢复 `_b` 核；msg-style **RED**（继承 v1） | 原 Mu UEFI/GRUB 路径未证实；发前处理 msg-style |
| battmgr ping-01 v4 rebase（SDP power_now on） | **真机 A/B PASS** | base `power_now=111077708`；v4 `power_now` 不存在且其余属性/充控不变；+27/-2；checkpatch 0E/0W/0C；msg-style **RED**（继承 v3） | 发前处理 msg-style |
| ATL 真机/上游线（!379 / !383） | 已投 MR（!383 Draft，CI success）；设备运行时证据在 `atl/reports/` | !379 +124/−1 CI success；!383 +6/−0 CI success | 持有等评审 |
| phosh / sensors / audio | 见本节开头三份主题快照 | 各主题分列 | 子代理调研/真机重测/上游 review 跟进 |

## 1. 待下一轮测试 / 子代理调研 / 外发（跨主题汇总）

1. **真机重测已完成**：pstore/battmgr rebase（t-20261224-b84322 done）；pstore 原 UEFI/GRUB 路径未复现/未证实。
2. **调研已完成（待上游/后续实施）**：kexec 退出链 quiesce 方案（t-20261224-756996）；iio 25 s 超时归因已定位（t-20261224-b570a3）；libssc Message 130 解码与上游化建议（t-20261224-5b1709）。
3. **默认锁屏策略**：留给 guido；本仓只列[设想方案](../../phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/lockscreen-policy-options.md)，t-20261224-a5be76。
4. **当日外发（2026-12-24）**：phosh !2018 描述、hexagonrpc PR #31 comment、iio #378 固件补充已发并回读落账；aw88461 v4 增量此前已发。
5. **未上机 / 未证实**：hexagonrpc B variant（判定不上机）、kexec `rmmod` D 态、pstore 原 UEFI/GRUB 路径；listener 畸形 RPC（23/23 PASS）与 App 网格单枚隔离已完成（见 topic 报告），未证实的仅人眼/录屏与最终因果。

## 2. 证据指针

- [kexec 暖启 §6–§8.5](../../forensic/reports/kexec-warm-boot-panic-test-20261222.md) · [DTS §4 上机读数](../../kernel/dts/reports/dts-hardware-audit-20261222.md)。
- [pstore rebase](../../kernel/general/drafts/pstore-ram-initrd-overlap-rebase-20261224/README.md) · [battmgr rebase](../../kernel/power/drafts/battmgr-sdp-20261129-v17-rebase-20261224/README.md)。
- [上游清单](../../upstream/versions/upstream-watch.tsv) · [12 月 23 日跟进](upstream-followup-20261223.md)。
