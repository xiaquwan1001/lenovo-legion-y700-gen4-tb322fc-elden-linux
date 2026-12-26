# 全仓上机实验进度梳理（跨主题索引，2026-12-24）

> 主题细化见对应仓：`phosh/reports/experiments-review-20261224.md`（待分工）、`kernel/sensors/reports/experiments-review-20261224.md`、`kernel/audio/reports/experiments-review-20261224.md`。本文只保留当前待办/证据指针。

## 0. 一页结论（按状态）

| 路线 | 状态 | 关键数字/读数 | 下一步（谁做） |
|---|---|---|---|
| kexec 暖启新核 panic（iris/PAS） | **已上机定位**（残留源已证实；底层保护层级未证实） | 触发 uevent=`aa00000.video-codec` add；`modprobe qcom_iris` 单因复现；panic 栈 `__pi_memset_generic ← iris_fw_load ← iris_core_init ← iris_open ← v4l2_open`；对照 a/b 后暖启存活 5 s 无 abort | 退出链 quiesce 方案调研（researcher，t-20261224-756996）；未证实项：`rmmod` 只走 `qcom_pas_shutdown` 为何足够、TZ/XPU vs PAS/IOMMU 层级、一次 `rmmod` 卡 D 态原因 |
| DTS/binding 审计（elden 0019） | **已上机（fastboot boot 零写盘）** | schema 诊断 1→0；5 个 binding 5/5 rc=0；iris 板级 `firmware-name` 生效（h264/hevc 各 24 帧 framemd5 MATCH）；wl2868c 5/5 supplies；BT `hci0 UP RUNNING`；触觉两路 FF_RUMBLE rc=0；运行 >379 s，failed=0 | 未刷 boot_b；`kexec-boot.sh` 假绿判据/`serial-fanout` 旧路径等债另修 |
| pstore ping-08 rebase（initrd 重叠 zone） | **真机守卫行为 PASS；原 UEFI/GRUB 路径未复现** | QEMU 4/4 + ramoops A/B PASS；真机守卫三段重叠 zone 被 ignore 并继续启动；生产恢复 `_b` 核；msg-style **RED**（继承 v1） | 原 Mu UEFI/GRUB 路径未证实；发前处理 msg-style |
| battmgr ping-01 v4 rebase（SDP power_now on） | **真机 A/B PASS** | base `power_now=111077708`；v4 `power_now` 不存在且其余属性/充控不变；+27/-2；checkpatch 0E/0W/0C；msg-style **RED**（继承 v3） | 发前处理 msg-style |
| ATL 真机/上游线（!379 / !383） | 已投 MR（!383 Draft，CI success）；设备运行时证据在 `atl/reports/` | !379 +124/−1 CI success；!383 +6/−0 CI success | 持有等评审 |
| phosh / sensors / audio | 见对应主题报告 | 见 `phosh/reports/experiments-review-20261224.md` 等 | 子代理调研/真机重测/上游 review 跟进 |

## 1. 待下一轮测试 / 子代理调研 / 外发（跨主题汇总）

1. **真机重测已完成**：pstore/battmgr rebase（t-20261224-b84322 done）；pstore 原 UEFI/GRUB 路径未复现/未证实。
2. **调研已完成（待上游/后续实施）**：kexec 退出链 quiesce 方案（t-20261224-756996）；iio 25 s 超时归因已定位（t-20261224-b570a3）；libssc Message 130 解码与上游化建议（t-20261224-5b1709）。
3. **上游待裁**：默认锁屏策略（留给 guido；本仓只列设想方案 `phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/lockscreen-policy-options.md`，t-20261224-a5be76）。
4. **外发已清零（2026-12-24）**：phosh !2018 描述、hexagonrpc PR #31 comment、iio #378 固件补充已发并回读落账（`device/versions/upstream-gate/records.tsv`）；aw88461 v4 增量此前已发。
5. **未上机 / 未证实**：hexagonrpc B variant（判定不上机）、kexec `rmmod` D 态、pstore 原 UEFI/GRUB 路径；listener 畸形 RPC（23/23 PASS）与 App 网格单枚隔离已完成（见 topic 报告），未证实的仅人眼/录屏与最终因果。

## 2. 证据指针

- kexec：`forensic/reports/kexec-warm-boot-panic-test-20261222.md`（§6–§8.5）。
- DTS：`kernel/dts/reports/dts-hardware-audit-20261222.md`（§4 上机读数）。
- pstore：`kernel/general/drafts/pstore-ram-initrd-overlap-rebase-20261224/README.md`。
- battmgr：`kernel/power/drafts/battmgr-sdp-20261129-v17-rebase-20261224/`（README + 两枚补丁）。
- 上游清单：`upstream/versions/upstream-watch.tsv`、`device/versions/upstream-gate/records.tsv`、`device/reports/upstream-followup-20261223.md`。
