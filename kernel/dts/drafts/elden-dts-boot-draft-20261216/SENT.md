# SENT — elden-dts-boot-draft-20261216（2 枚 DTS 系列 + Konrad reply，2026-12-31 UTC）

## 2026-12-31T01:07:13Z 系列实发（`mail-schedule.timer` → `kernel/upstream/scripts/mail-schedule-run.sh`）

- **Sender gate**：`check --series kernel/dts/drafts/elden-dts-boot-draft-20261216 --base ca0eb21c27772d08352fa34281a7991ab1aaa898 --tree kernel/cache/src/mail-schedule-dts --cross-gate --date 2026-12-31`
  ⇒ `PREFLIGHT_OK`，receipt `device/reports/artifacts/send-gate/elden-dts-boot-draft-20261216-20261231T010712Z.txt`（指纹 `41def58200ad5b8e8f690fd34f00b6a5724e2845192694d7e1c167539ed499e6`，paired preflight/crossgate 20261231T010712Z）。
- **Approval**：`41def582…` 行对应系列 `elden-dts-boot-draft-20261216`（`SERIES_NAME=elden-dts-boot-20261216`），`status: approved`，指纹一致；`send --yes` 前频率门 5 键全 clear。
- **实发**：2/2 封 `Result: 250`；日志 `device/reports/artifacts/send-gate/logs/elden-dts-boot-draft-20261216-sent-20261231T010714Z.txt`；
  首封 MID `<20261231010714.1304880-1-xiaqinghuan@mail.ustc.edu.cn>`；Subject `[PATCH 1/2] arm64: dts: qcom: sm8750-lenovo-elden: add board power and UFS`。
- **实发账**：`kernel/upstream/versions/send-log.tsv` 行 `2026-12-31T01:07:13Z  elden-dts-boot-20261216 ... 2  <20261231010714.1304880-1-xiaqinghuan@mail.ustc.edu.cn>  device/reports/artifacts/send-gate/logs/elden-dts-boot-draft-20261216-sent-20261231T010714Z.txt`。
- **排期日志**：`device/out/mail-schedule/2026-12-31-elden-dts-boot-20261216.log`。

## 2026-12-31T10:41:17Z reply 实发（同日前置系列记账后）

- **批准件**：`device/out/mail-20261216/reply-konrad-elden-dts/reply.txt`，SHA-256 `cc3e8d53950e2b58fd8af0808b4299716ac4f4f351db6809d8e8ff311e4a1db3`（= 本目录 `reply.txt` working copy；12-25 复核与已批件一致）。批准行 `reply-konrad-elden-dts` 指纹 `f30c29a999d48a91a4dfeab6e64b16a30d51b25245782dac916836c9cb442c60`，`approval.sh --status` rc=0。
- **实发**：`email` 解析、mail-draft-check GREEN、频率门 6 键 clear（reply 类不占日键）；`send-mail-ustc.py ... --send` 成功；
  MID `<179871367738.772228.1697581001889823260@mail.ustc.edu.cn>`；To Konrad Dybcio，Cc 9 人，共 10 收件人。
- **实发账**：`kernel/upstream/versions/send-log.tsv` 行 `2026-12-31T10:41:17Z  reply-konrad-elden-dts ... 1  <179871367738.772228.1697581001889823260@mail.ustc.edu.cn>  manual`。
- **排期日志**：`device/out/mail-schedule/2026-12-31-reply-konrad-elden-dts.log`；回复目录 `device/out/mail-20261216/reply-konrad-elden-dts/SENT.md`。
- **注**：该目录 `reply.txt` 曾于排期轮缺失（12-29 已按同一受管件恢复，12-31 发送前再次按批准表路径从本目录 `reply.txt` 恢复并逐字节核对）；两次均未新建批准、未改指纹。
