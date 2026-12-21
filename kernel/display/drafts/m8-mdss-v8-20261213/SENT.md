# SENT — M8 mdss v8（4 枚，2026-12-18 实发）

## 2026-12-18T04:32:40Z 实发（唯一入口 `scripts/send-gate.sh`）

- **命令序列**：
  - `bash scripts/send-gate.sh check --series patches/upstream/m8-mdss-v8-20261213 --tree ~/elden-cache/wt/lts-74 --base v7.4-base`
    ⇒ `PREFLIGHT_OK`，receipt `reports/artifacts/send-gate/m8-mdss-v8-20261213-20261218T043047Z.txt`（G1/G2/G3/G5/G6/G8/G9 绿；G9 仅 WARN 必填叙述项）
  - `request` ⇒ `out/mail-20261218/APPROVAL-REQUEST.md`（内容指纹 `cfc7fd965a99caf54190fba1d3261de1b50f1ad0e527b20f52cb3171557821a6`）
  - `approve --by user --note "默认口径：2026-11-27 外发默认允许 + 全局规则 33（H58 待裁按推荐维持 2026-12-18）；L0 代行二次核对"` ⇒ approved（指纹一致）
  - `send --dry-run` ⇒ 15 RCPT / Subject 通过（日志 `reports/artifacts/send-gate/logs/m8-mdss-v8-20261213-dry-run-20261218T043232Z.txt`）
  - `send --yes` ⇒ **4/4 `Result: 250`**
- **实发读数**：时刻 `2026-12-18T04:32:40Z`（日志内 Result 记录 04:32:37Z），MID：
  - `<20261218043240.1908744-1-xiaqinghuan@mail.ustc.edu.cn>`（0/3 cover）
  - `<20261218043240.1908744-2-xiaqinghuan@mail.ustc.edu.cn>`（1/3 dt-bindings）
  - `<20261218043240.1908744-3-xiaqinghuan@mail.ustc.edu.cn>`（2/3 drm/msm/mdss）
  - `<20261218043240.1908744-4-xiaqinghuan@mail.ustc.edu.cn>`（3/3 arm64 dts sm8750）
  - 日志 `reports/artifacts/send-gate/logs/m8-mdss-v8-20261213-sent-20261218T043240Z.txt`
- **收件面**：To 3（linux-arm-msm@、dri-devel@、freedreno@）; Cc 12（devicetree@、linux-kernel@、konradybcio@、lumag@、abelvesa@、andersson@、robin.clark@、robh@、krzk+dt@、conor+dt@、airlied@、simona@）=
  15 RCPT（SEND.conf r114 修正后全集）。
- **频率台账**：`versions/send-log.tsv` 自动 record 已记 `2026-12-18T04:32:37Z m8-mdss-v8-20261213 n_msg=4`（10 键）。
- **lore 归档**：**已回读确认**（2026-12-18T04:53Z 复核，`reports/mail-monitor-prep-20261218.md` §2）：4/4 于 **2026-12-18T04:33:00Z** 归档（发后 ~20 s）；`mailctl.py lore-search 20261218043240.1908744` rc=0；raw 4 枚均 200（8711/24360/6884/7712 B）；`t.mbox.gz` 200/16199 B。链接：`https://lore.kernel.org/all/20261218043240.1908744-1..4-xiaqinghuan@mail.ustc.edu.cn/`。
- **sashiko 自动评审（3 封，待 triage）**：`<sashiko-outbox-276707@kernel.org>` 2026-12-18T04:42:21Z（2/3，1×[Low] reset array get pins one-shot resets until unbind）；`<sashiko-outbox-276709@kernel.org>` 04:42:43Z（3/3，1×[Medium] two-reset MDSS fix untested after dropping RSCC）；`<sashiko-outbox-276733@kernel.org>` 04:46:43Z（1/3，2×[Low] false SM8750-only reset claim for 9 INT2 SoCs / omitted qcom,sm7250-mdss.yaml constraint）⇒ 待判读是否回帖或出 v9，不自行改已发件。
- **关联**：H58（按推荐维持 12-18）；`versions/promise-ledger.tsv` P01 → done；`TASKS/UPSTREAM.md` M8；`patches/upstream/m8-mdss-v8-20261213/README.md` 状态更新。
