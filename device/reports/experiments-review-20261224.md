# 全仓上机实验进度梳理（跨主题索引，2026-12-24）

> 主题细化见对应仓：`phosh/reports/experiments-review-20261224.md`、`kernel/sensors/reports/experiments-review-20261224.md`、`kernel/audio/reports/experiments-review-20261224.md`。本文汇总 device/kernel(DTS/kexec/pstore/power) 与跨主题外发门。

## 0. 一页结论（按状态）

| 路线 | 状态 | 关键数字/读数 | 下一步（谁做） |
|---|---|---|---|
| kexec 暖启新核 panic（iris/PAS） | **已上机定位**（残留源已证实；底层保护层级未证实） | 触发 uevent=`aa00000.video-codec` add；`modprobe qcom_iris` 单因复现；panic 栈 `__pi_memset_generic ← iris_fw_load ← iris_core_init ← iris_open ← v4l2_open`（`v4l_id`，写 `video@9c300000` 8 MiB）；对照 a（旧核 `rmmod qcom_iris`）/b（旧核启动 blacklist）后暖启 `modprobe`/open 均成功存活 5 s，无 abort | 代码线：把 `rmmod`/PAS shutdown 等价 quiesce 接入 kexec 退出链（或 iris kexec notifier）；未证实项：`rmmod` 只走 `qcom_pas_shutdown` 为何足够、TZ/XPU vs PAS/IOMMU 层级、一次 `rmmod` 卡 D 态原因 |
| DTS/binding 审计（elden 0019） | **已上机（fastboot boot 零写盘）** | schema 诊断 1→0；5 个 binding 5/5 rc=0；iris 板级 `firmware-name` 生效（h264/hevc 各 24 帧 framemd5 MATCH）；wl2868c 5/5 supplies；BT `hci0 UP RUNNING`；触觉两路 FF_RUMBLE rc=0；运行 >379 s，failed=0 | 未刷 boot_b；`kexec-boot.sh` 假绿判据/`serial-fanout` 旧路径等债另修 |
| pstore ping-08 rebase（initrd 重叠 zone） | **未上机**（只做 rebase + 静态/编译门） | `git apply/am --3way` 2/2 rc=0；W=1 0 warning；msg-style **RED**（继承 v1） | taskboard `t-20261224-b84322`：先跑 QEMU 全链对照，再按原验证路径上机并落原始读数；先决定是否压缩 msg 满足 style |
| battmgr ping-01 v4 rebase（SDP power_now on） | **未上机**（只做三树 rebase + 静态/编译门） | for-next/linux-next/master 三树 apply/am rc=0；+27/-2 与 v3 逐行一致；checkpatch 0E/0W/0C；W=1 0 warning；msg-style **RED**（继承 v3） | 同上 taskboard `t-20261224-b84322`；QEMU/设备复测 + 发前确认 |
| ATL 真机/上游线（!379 / !383） | 已投 MR（!383 Draft，CI success）；设备运行时证据在 `atl/reports/` | !379 +124/−1 CI success；!383 +6/−0 CI success | 持有等评审；无下一轮上机阻塞项 |
| phosh / sensors / audio | 见对应主题报告 | 见 `phosh/reports/experiments-review-20261224.md` 等 | 人工门/外发批准/子代理调研见下节 |

## 1. 待下一轮测试 / 子代理调研 / 外发批准（跨主题汇总）

1. **需上机重测（无人工门）**：pstore rebase、battmgr v4 rebase（taskboard `t-20261224-b84322`）；先 QEMU full-chain smoke，再设备验证并落读数。两者 `msg-style-check` 仍 RED，发前需处理文本。
2. **需子代理调研**：kexec 退出链 quiesce 实现方案（iris/PAS shutdown 接入点、TCM/XPU 是否需要 SCM unprotect）；iio 3.9-1 快速 Claim+Release 25 s 超时归因（taskboard `t-20261224-b570a3`）；libssc Message 130 `0803`/`0802` 语义。
3. **需人工门（产品/物理动作）**：phosh !2018 物理旋转 + tap（`t-20261224-3ffa1c`）、锁屏默认策略裁定（`t-20261224-a5be76`）。
4. **外发需批准**：
   - phosh !2018 MR 描述更新（`phosh/drafts/phosh-2018-intent-20261224/mr-description.md`；上次门禁 rc=1，41 行 > 22 行硬线，需压缩重跑；taskboard `t-20261224-15f26f`）；
   - hexagonrpc PR #31 review/PR comment（`kernel/sensors/drafts/hexagonrpc-pr31-refactor-review-20261224.md`，已回填真机证据，未发）；
   - aw88461 v4 增量 1 枚（`kernel/audio/drafts/aw88461-v4-delta-20261224/`，窗口已到但未发；taskboard `t-20261223-0d4d3f`）；
   - iio #378 是否追加固件实测（当前未发，需重新 upstream-gate）。
5. **未上机 / 未证实（不要写成已解决）**：hexagonrpc B variant（已派子代理评估）；listener 畸形 RPC；App 网格单枚补丁归因；kexec `rmmod` D 态；pstore/battmgr 真机行为。无 RSTN 板 audio 路线按用户 2026-12-24 裁定整条删除、不计为待办。

## 2. 证据指针

- kexec：`device/reports/kexec-warm-boot-panic-test-20261222.md`（§6–§8.5，artifacts `device/reports/artifacts/kexec-warm-test-20261222/`）。
- DTS：`kernel/dts/reports/dts-hardware-audit-20261222.md`（§4 上机读数）。
- pstore：`kernel/general/drafts/pstore-ram-initrd-overlap-rebase-20261224/README.md`。
- battmgr：`kernel/power/drafts/battmgr-sdp-20261129-v17-rebase-20261224/`（README + 两枚补丁）。
- 上游清单：`device/versions/upstream-watch.tsv`、`device/versions/upstream-gate/records.tsv`、`device/reports/upstream-followup-20261223.md`。
