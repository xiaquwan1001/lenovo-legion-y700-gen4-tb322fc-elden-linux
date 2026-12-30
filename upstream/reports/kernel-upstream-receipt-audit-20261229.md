# 上游测试补报索引与内核投递核账（2026-12-29）

**这是外发前快照，不是当前待发队列。** 后续：[3 项内核邮件的预检与排期](../../kernel/upstream/reports/mail-schedule-recovery-20261229.md)；[Phoc / Stevia 两项描述更正、新 Draft !353 及代签审计](../../phosh/reports/outbound-20261229-D.md)；[ATL 两项描述更正](../../atl/api-impl/drafts/atl-dialog-click-closure-20261229/SENT-20261229.md)。[iio #442](../../sensors-userspace/drafts/iio-442-mr-20261229/README.md) 和 [libssc](../../sensors-userspace/reports/libssc-disable-pr-main-20261229.md) 仍需本人处理。下文保留当时的失败证据和候选方案，不据此重复发评论或重投。

## 本批分工与补报顺序

| 路线 | 已有事实 | 下一步与直接入口 |
|---|---|---|
| A · 活动清单 | [watch 表](../versions/upstream-watch.tsv)按回执区分投递与实测。#442 已开，libssc #143 已合入；GTK !10837 [1174630 仍失败](../../phosh/gtk/gtk-10837/reports/fork-ci-tuning-pipeline-1174630-20261228.md)，单 job 通过不算整条通过。 | 以投递时点和回读日期为准；不改历史回执、其他人的 README 或任务板。 |
| B · iio | [12-27 回执](../../sensors-userspace/drafts/iio-sensor-proxy-upstream-20261224/SENT.md)已有 #442，未含 12-29 单对设备对照。 | 优先评审 [#442 评论](../../sensors-userspace/drafts/iio-442-followup-20261229/issue-442-followup-comment.md)：4elden 在 1500 ms 仍未回，5elden 在 20.08 ms 拒绝。[驱动稳健性](../../sensors-userspace/drafts/iio-442-followup-20261229/issue-reentrancy-new-issue.md)另案，先查重，不混入 #442。 |
| C · libssc | [#143 追问复测](../../sensors-userspace/reports/libssc-pr143-close-followup-20261228.md)：先前的样本在额外请求**之前**，不能称之后持续出样。 | [唯一旧线程备稿](../../sensors-userspace/drafts/libssc-upstream-20261224/pr-143-close-followup-20261228.md)由本人判断是否仍需更正，不重复询问已有邀请。另拆 [disable PR](../../sensors-userspace/drafts/libssc-followup-plan-20261229/pr-disable-response-status.md)、[重复 close 议题](../../sensors-userspace/drafts/libssc-followup-plan-20261229/issue-duplicate-close.md)、[忙等议题](../../sensors-userspace/drafts/libssc-followup-plan-20261229/issue-sync-wait-busy-spin.md)。真机 60 条 disable 状态全零；重复关闭 72/72 符合预期；ppoll 93,526→156 次/3 s 为整包比较，不是功耗。 |
| D · Stevia / Phoc | [12-27 外发记录](../../phosh/reports/outbound-20261227.md)没有后续完整矩阵。OSK 二次 configure 已 ack，但未 commit。 | 优先 [!838 归因更正](../../phosh/stevia/drafts/stevia-osk-ack-commit-20261228/phoc-838-correction.md)及 [!350 四朝向更新](../../phosh/stevia/stevia-350/drafts/stevia-350-four-orientation-20261228/four-orientation-contract.md)，保留 2 跳过和 20 条长按断言。Stevia [issue](../../phosh/stevia/drafts/stevia-osk-ack-commit-20261228/issue-draft.md) / [MR](../../phosh/stevia/drafts/stevia-osk-ack-commit-20261228/MR-DESCRIPTION.md) 独立准备。[多输出 482 项](../../phosh/phoc/drafts/phoc-838-multioutput-20261227/MR-evidence-boundary.md)含对照，主测 0001+0002b，非纯 !838 或物理 DP。 |
| E · ATL | [!379 / !383 快照对照](../../atl/reports/atl-dialog-click-closure-gap-20261229.md)确认旧描述没有 D4 结果。 | [两条 MR 的增量稿](../../atl/api-impl/drafts/atl-dialog-click-closure-20261229/MR-UPDATE-DRAFT.md)：!379 按钮回值，!383 无按钮关闭；保留 Draft，不另开单。 |
| F · 投递核账 | 下表逐项区分已报、未报、排期与未上机。 | 优先处理基线、投递目录及改期审批，不重写已发正文，不自行补发。 |

## 邮件：正文与排期分开核验

依据：[实发台账](../../kernel/upstream/versions/send-log.tsv)、[排期](../../kernel/upstream/versions/send-schedule.tsv)、[批准指纹](../../kernel/upstream/versions/send-approvals.tsv)。approved 不等于 sent，SMTP 接收也不等于归档。下述 raw 对照按 MIME 解码、换行归一、移除末尾空白后比正文，不是邮件头或整封原始字节相等。

| 项目 | 实发及覆盖范围 | 缺口与处置 |
|---|---|---|
| [DWC3 v19](../../kernel/dwc3/usb/drafts/dwc3-v19-20261229/SENT.md) | 12-29 03:29 UTC，[SMTP](../../device/reports/artifacts/send-gate/logs/dwc3-v19-20261229-sent-20261229T032908Z.txt) 4/4 返回 250；本机留存的四封 lore 正文均与对应补丁相符。[cover](../../kernel/dwc3/usb/drafts/dwc3-v19-20261229/v19-0000-cover-letter.patch) 已含两口 NCM high speed、同盘 host 速率差、三次同角色换口无重初始化/软复位（C1/C2/C7）。 | [设备报告](../../kernel/usb/reports/dwc3-v19-hwtest-result-20261229.md)另有 C3–C6/C8 的 GPIO、boot、诊断、路径和恢复细节，不必为未列全数据重复投递。仅单机，显示栈有 WARN。 |
| [DWC3 v18 给 Rob 的回复](../../kernel/dwc3/usb/drafts/dwc3-v18-review-robh-20261228/SENT.md) | 12-29 00:14 UTC 实发。F 回读 6846 B，归档正文与[回复](../../kernel/dwc3/usb/drafts/dwc3-v18-review-robh-20261228/reply.txt)去掉邮件头后一致，补足投递时尚未查到归档的记录。 | 回复说采用 `mux-states`，后发的 v19 实际用 port `reg`。有时序差异，是否在线程解释由本人裁定。 |
| [Elden DTS v14](../../kernel/dts/drafts/elden-dts-v14-20261221/SENT.md) | 12-28 00:00 UTC，一封；lore raw 6067 B，[补丁](../../kernel/dts/drafts/elden-dts-v14-20261221/v14-0001-arm64-dts-qcom-sm8750-lenovo-elden-enable-iris-video.patch)正文相符。 | Patchwork 和机器人结果未证实。不再发相同补丁。 |
| [DTS boot 系列](../../kernel/dts/drafts/elden-dts-boot-draft-20261216/README.md) | 12-29 的[预检记录](../../device/reports/artifacts/send-gate/elden-dts-boot-draft-20261216-20261229T010748Z.txt)为失败；默认源树找不到 `ca0eb21c2777`，未投递。 | [预检脚本](../../kernel/upstream/scripts/send/preflight.sh)引用的 `geekidos-linux` 在核账时不在位。恢复可解析基线后重跑预检；本次未操作源树。 |
| [给 Konrad 的回复稿](../../kernel/dts/drafts/elden-dts-boot-draft-20261216/reply.txt) | 12-29 日志 `FAIL reply approval not approved`。批准表有历史记录，但排期所指 `device/out/mail-20261216/reply-konrad-elden-dts/` 不在位，无法按现件核对批准。 | 仅有正文不能视为已恢复获批投递件。须核对投递目录、脚本和指纹，再与系列一起安排；未发送。 |
| [pstore v2](../../kernel/general/drafts/pstore-ram-initrd-overlap-v2-20261226/README.md) | 批准表有记录，排期 12-30，核账时实发台账没有该系列。 | 排期不保证成功；届时查回执。给 Guilherme 的[另稿](../../kernel/general/drafts/pstore-ram-initrd-overlap-v2-20261226/reply-to-guilherme.draft.txt)不随系列自动获批。 |

[排期脚本](../../kernel/upstream/scripts/mail-schedule-run.sh)只处理匹配当日的记录，**不会跨日自动补投**。12-29 尚未结束，但当天 DWC3 已使用重叠日键，12-30 又与 pstore 有重叠；不得据日期推定可发。改期、重新核对指纹和限频、二次批准后方可投递。未更改定时器、排期、批准或回执。

## 其他已发布项

- **libssc**：[原回执](../../sensors-userspace/drafts/libssc-upstream-20261224/SENT.md)记录 12-27 发布时的状态。12-29 05:36 UTC，F 回读 [#143](https://codeberg.org/DylanVanAssche/libssc/pulls/143) 为 `closed, merged=true, merged_at=2026-12-28T15:55:38+01:00`，即 14:55:38 UTC；[#141](https://codeberg.org/DylanVanAssche/libssc/issues/141) closed。不能从普通评论数推断评审线程无回复。原 main `61d3f467` 只是试验基线，投前重新查重、在当前 main 验证，按维护者要求由本人撰写与测试。
- **AudioReach #99**：[正文与评论 8114595419](../../kernel/audio/drafts/audioreach-topology-99-rework-20261226/SENT.md)已报 `8237a665` 的变更、2 PCM / 129 控件、裸 ALSA 6/6、音量差异和 initramfs 限制。[设备报告](../../kernel/audio/reports/audioreach-topology-99-device-20261226.md)不能证明 boot 镜像持久加载；耳机/TX3 未复测。Builds 为 `action_required`。
- **hexagonrpc**：[PR #31 正文与回帖](../../kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-rework-20261226/SENT.md)已报 attach、491/491 恢复、主机回归并更正早期说法。[12-27 核验](../../kernel/sensors/reports/hexagonrpc-outbound-20261227.md)本身不是新设备测试。#35 与 #33 单列，#35 最新正文未收进该 SENT，未上机；两 PR 的 Build+test 均 `action_required`。不重复投稿。
- **Droidloom #206**：[补丁评论](../../droidloom/camera/drafts/droidloom-74-optional-rate-20261228/patch-comment.md)已明确每颗镜头各 6 次预览和 JPEG 拍摄解码，[回执](../../droidloom/camera/drafts/droidloom-74-optional-rate-20261228/SENT.md)含评论 8155106451。12/12 不重报。

## 核验边界

本批仅授权准备。原会话 F 超出只读本地约束，曾访问 lore、Codeberg 和 GitHub（GitHub 使用本机既有凭据做 GET）。未见远端写入或对外发布；本次接手仅按已存回读、报告及本地文件复核，未重新联网、访问凭据、上机或重跑设备测试。F 的在线结果是当时快照，不代表此刻现态；临时 raw 不纳入仓库。补报前按[上游规范](../etiquette/SKILL.md)查重并核对当前正文，保留 AI 披露，须本人审阅及用户二次确认。
