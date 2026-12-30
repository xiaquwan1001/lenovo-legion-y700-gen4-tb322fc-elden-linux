# 内核邮件恢复与定时预演 · 2026-12-29

**3/3 既有批准匹配，2/2 系列预检与模拟投递通过，1/1 回信通过原信对照和模拟投递。本次实发 0 封。** [排期表](../versions/send-schedule.tsv)按 UTC 日处理；`mail-schedule.timer` 已启用，12-29 回读下一次 12-30 09:07:59 北京时间，日常触发窗口 09:07–09:09。当天会重跑检查，最终以 SMTP 和[实发账](../versions/send-log.tsv)为准。没有手工发信、改件、代批、补写生产台账或启动真实投递单元。

| UTC 日 | 件 | 12-27 原批准指纹前缀 | 12-29 systemd 用户环境预演 |
|---|---|---|---|
| 12-30 | [pstore/ram v2](../../general/drafts/pstore-ram-initrd-overlap-v2-20261226/README.md)，保留原日 | `62c37ac35f74` | [预检](../../../device/reports/artifacts/send-gate/pstore-ram-initrd-overlap-v2-20261226-20261229T093558Z.txt) rc=0、rate=0；[模拟 3 封](../../../device/reports/artifacts/send-gate/logs/pstore-ram-initrd-overlap-v2-20261226-dry-run-20261229T093600Z.txt)，每封 9 人 |
| 12-31 | [Elden boot](../../dts/drafts/elden-dts-boot-draft-20261216/README.md)，从 12-29 顺延 | `41def58200ad` | [预检](../../../device/reports/artifacts/send-gate/elden-dts-boot-draft-20261216-20261229T093600Z.txt) rc=0、rate=0；[模拟 2 封](../../../device/reports/artifacts/send-gate/logs/elden-dts-boot-draft-20261216-dry-run-20261229T093601Z.txt)，每封 9 人 |
| 12-31 | [回复 Konrad](../../dts/drafts/elden-dts-boot-draft-20261216/reply.txt)，**仅在当天上述系列成功记账后** | `f30c29a999d4` | [批准、样式、原信、收件人、频率和预演](artifacts/mail-schedule-20261229/konrad-check.txt)：10 人，每地址 0/3 |

## 查证与边界

- 12-29 01:07 UTC [旧任务失败](../../../device/reports/artifacts/send-gate/elden-dts-boot-draft-20261216-20261229T010748Z.txt)：默认 `geekidos-linux` 无法解析基线，回信的输出目录也缺失。03:29 UTC DWC3 v19 已占当日共用列表及 `kernel.org` 日键，12-30 同键留给 pstore，故 12-31 再发 DTS。`--date` 预估日键，不模拟将来的新增投递；间隔和滚动窗口按实际运行时钟计算。定时器不跨日补投。
- [批准表](../versions/send-approvals.tsv)按目录名核验；DTS 实发/频率名是 `elden-dts-boot-20261216`。`approval.sh --status` 从批准行列出的文件重算，不依赖 `SEND-REPLY.sh`。从受管的 `reply.txt` 恢复到原批准路径后逐字节比对；不新建批准。另用 `--fingerprint` 对照当前系列 glob，避免原文件不变却夹入新件。前后批准表与实发账 SHA-256 前缀分别保持 `33922120dbf8`、`c1bf905cea1c`。
- pstore：从本机浅仓克隆到 `kernel/cache/src/mail-schedule-linux`，无 alternates，不依赖 `/tmp`，HEAD [8e6c3adc3a61](https://kernel.googlesource.com/pub/scm/linux/kernel/git/torvalds/linux/+/8e6c3adc3a617e5bc13163945af4cbece30ee0f3)。[三个 pre-image](../../general/drafts/pstore-ram-initrd-overlap-v2-20261226/BASELINE.tsv)与当日 torvalds/master 的三个 blob 完全一致；[完整预检](artifacts/mail-schedule-20261229/pstore-ram-initrd-overlap-v2-20261226-20261229T093558Z.txt)。
- DTS：从 kernel.googlesource.com 的 torvalds/linux 按 [ca0eb21c2777](https://kernel.googlesource.com/pub/scm/linux/kernel/git/torvalds/linux/+/ca0eb21c27772d08352fa34281a7991ab1aaa898) 取深度 1、`blob:none`，在 `kernel/cache/src/mail-schedule-dts` 检出 `scripts`、`arch/arm64/boot/dts/qcom` 和 `include/dt-bindings`。旧板 DTS blob `73f4452f4612026b547cd3d4318510d15c5c397f` 与当日 [qcom/for-next](https://kernel.googlesource.com/pub/scm/linux/kernel/git/qcom/linux/+/refs/heads/for-next/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts) 和 torvalds/master 一致；[完整预检](artifacts/mail-schedule-20261229/elden-dts-boot-draft-20261216-20261229T093600Z.txt)。两树 `git fsck --connectivity-only --no-dangling` 成功，累积 apply 各 2 枚后均回到干净 HEAD；本轮不涉及设备或重新构建内核。
- 两系列 G10 和发送端回执复验通过。G8 内层无法从 shim 解析收件人，外层使用 `SEND.conf` 对实际名单判频，rc=0；G9 有测试描述/回退说明提示；G11 无维护者树映射，**未完成全网查重**，以上 blob 和 lore 对照不能替代全网查重。G4 实时 RCPT 探针未开，三份名单黑名单命中 0。systemd 用户环境下两个发送器均可非交互取得凭据，只检查可用性，未做 SMTP 登录或真投。`Result: OK` 是模拟结果，不是 `Result: 250`。
- [Konrad 线程](https://lore.kernel.org/all/ca8e1fe0-b849-4301-8363-66d4b528f2c2@oss.qualcomm.com/T/) 6 封，未见我方后续答复。[Guilherme 线程](https://lore.kernel.org/all/3e4fd991-3342-a389-9d09-62b456f614a9@igalia.com/T/) 7 封，有两条分别针对 1/2 和 2/2 的评审；12-25 05:11 UTC 催询在 16:29 与 16:52 两条评审之前。Sent Items 与 lore 均未见后续单独回复。v2 cover 明列两处更改、直接 To Guilherme，不另寄“已发 v2”的草稿。

## 定时器防误投与复验

[排期脚本](../scripts/mail-schedule-run.sh)现在指定树并验证 HEAD、启用当前仓内 cpg、检查批准与实际件集、禁止真实发送覆盖日期、拒绝未知参数。仅当日已记账的系列可解锁回信，预演仅接受同次先通过的模拟系列或当日实发。回信按完整邮件头限频；原实现仅导入 `email.policy` 后访问 `email.parser`，可在 SMTP 后抛异常、漏记账却打印成功。现先解析、再投，要求发送器成功和 Message-ID，复用 `rate.py` 表格式。并发受锁保护；若 `device/out/mail-schedule/<name>.inflight` 留存，先查 SMTP 日志、Sent Items、lore 和实发账，不能盲目重跑或直接清标记。

[离线回归](../scripts/mail-schedule-test.py)使用临时 git 根、临时 HOME、假门禁及假发送器，覆盖前置失败、记账缺失、批准失效、额外补丁、限频、折行、幂等和日期隔离等，[10/10](artifacts/mail-schedule-20261229/offline.txt)。`bash -n`、`shellcheck` 通过。12-28 已发项跳过，12-29 无排期。以下仅预演，不启动生产 service：

```bash
python3 kernel/upstream/scripts/mail-schedule-test.py -v
for day in 2026-12-30 2026-12-31; do
  systemd-run --user --pipe --wait --collect --quiet --working-directory="$PWD" \
    --setenv="MAIL_SCHEDULE_DATE=$day" \
    --setenv="SEND_PREFLIGHT_RECEIPT_DIR=$PWD/device/out/mail-schedule/preflight" \
    /bin/bash "$PWD/kernel/upstream/scripts/mail-schedule-run.sh" --dry-run || break
done
```
