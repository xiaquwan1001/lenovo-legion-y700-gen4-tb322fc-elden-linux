# SENT — camss v3 单补丁 1/1（2026-12-16，B28）

> **2026-12-18 状态：重复撤下（duplicate / superseded）。** 维护者树 `camss-next` 已有等价修复
> `e7c03fedf123a`（Robert Ijtsma，2026-11-27，`csid_set_power()` 统一 goto unwind + parent put）
> 及后续 `e8afdb0b`（`csid->id` → `csid_index(csid)`）；我方 v3 与它同函数同修复、冲突 4 处。
> Bryan 12-18T11:23Z 回信贴出 merge diff；我方 12-18T15:14:17Z 回信确认请 drop（不发 v4，
> MID `<179760685730.2015804.7178522551124367482@mail.ustc.edu.cn>`，lore 15:14:28Z 在档）。
> 详见 `reports/camss-v3-duplicate-20261218.md`、`out/mail-20261218/camss-dup/SENT.md`。
> 下面为 12-16 首次投递时的原始记录。

- **命令序列**：`send-gate.sh check --series patches/upstream/camss-20261209 --tree ~/elden-cache/trees/active/send-preflight-apply-24a19b953e2a3 --base v7.3-rc7`（`PREFLIGHT_OK`，receipt `reports/artifacts/send-gate/camss-20261209-20261216T041950Z.txt`；8 键 clear）→ `request`（申请单 `out/mail-20261216/APPROVAL-REQUEST.md`，指纹 `bc0d715492a3de89ced9a47ef39eb6775555fffeb0d780ee37f3df7d61b99a85`）→ `approve --by user --note "用户 2026-12-15：可以备料，准备完成再发（2026-12-16 窗口到点执行）"` → `send --dry-run`（8 RCPT ×2，Subject 通过）→ `send --yes`。
- **实发读数**：**2/2 `Result: 250`**，时刻 `2026-12-16T04:23:09Z`（cover 12:23:09 +0800 / 0001 12:23:10 +0800），日志 `reports/artifacts/send-gate/logs/camss-20261209-sent-20261216T042310Z.txt`。
- **信头 MID**：
  - `[PATCH v3 0/1]` `<20261216042310.3583631-1-xiaqinghuan@mail.ustc.edu.cn>`
  - `[PATCH v3 1/1]` `<20261216042310.3583631-2-xiaqinghuan@mail.ustc.edu.cn>`
- **收件面**：To 2（bryan.odonoghue@linaro.org、linux-media@vger.kernel.org）；Cc 6（mchehab@kernel.org、loic.poulain@oss.qualcomm.com、vladimir.zapolskiy@linaro.org、vijay.tumati@oss.qualcomm.com、linux-arm-msm@vger.kernel.org、linux-kernel@vger.kernel.org）= 8 RCPT（`SEND.conf` 原样）。
- **投出件**：`v3-0000-cover-letter.patch`（`[PATCH v3 0/1]`）+ `v3-0001-media-qcom-camss-csid-unwind-the-power-on-path-wi.patch`（`[PATCH v3 1/1]`）；`hold/v3-0002-*.patch` 未投（与 Gjorgji streams 系列改同一文件同两函数，2026-12-15 回信已通报）。
- **频率台账**：`send-gate.sh` 自动 `record` 已记 `versions/send-log.tsv`（`2026-12-16T04:23:09Z m4-camss-v3-20261215 n_msg=2`，7 键）。
- **发前复看线程**：Gjorgji 新来信 seq 14243（2026-12-15T15:06:18Z，`<65f8272f-2333-498e-99cb-515bf6e19f36@oss.qualcomm.com>`）表示 stream 讨论移到 api v3、认可已纠正的 flag 说法；不涉及 `csid_set_power()` 泄漏，不影响本枚 v3。
- **lore 归档**：**2/2 已在档**（`mailctl.py lore-search "20261216042310.3583631"`，lore 记 `2026-12-16T04:23:20Z`）：`https://lore.kernel.org/all/20261216042310.3583631-1-xiaqinghuan@mail.ustc.edu.cn/`、`...-2-xiaqinghuan@mail.ustc.edu.cn/`。
- **余项**：等评审（如人类回复按 review-chain 处理，不自动改）。
