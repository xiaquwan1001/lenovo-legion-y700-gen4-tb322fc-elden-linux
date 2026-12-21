# 投递记录（2026-10-27 21:29 +0800）

- 补丁：`0001-power-supply-qcom_battmgr-do-not-report-power_now-on.patch`（linux-next 基线，`+27 −2`）
- **To**：`linux-pm@vger.kernel.org`
  **Cc**：`Sebastian Reichel <sre@kernel.org>`、`linux-arm-msm@vger.kernel.org`、`linux-kernel@vger.kernel.org`
- Message-ID：`20261027132949.242685-1-xiaqinghuan@mail.ustc.edu.cn`，`Result: 250`
- 归档复核：`/linux-pm/` **1/1**（2026-10-27T13:29:50Z）
- **★形式失误与补救**：这一封**没有打 `[PATCH v2]` 标签**，与 2026-10-13 那封同主题，容易被当成重复投递。
  已于同日 21:32 补一封自回复（Message-ID `179310794919.246319.18194934566240136@mail.ustc.edu.cn`），
  `In-Reply-To` 指向本封、`References` 同时带上 2026-10-13 原件（`20261013002124.332111-1-…`），
  说明「这是 10-13 的重发、只改基线与一处措辞」并回答厂商 drop 的问题。教训见 `PITFALLS #450`。
- 相关线程既有往来：2026-10-23 我方已回 Konrad 三封（`179275354818…` / `179276336012…` / `179276342356…`），
  其中包含「no vendor sources 说得太绝对」的更正；Konrad 同日给出 `android_kernel_lenovo_sm8750` 仓库。
- 待办：盯 review（Sebastian / Konrad）；形状备选与答复话术见 `REPLY-kaanapali.md`

## 2026-11-29 08:39 CST ping（用户裁决「先补 ping，不行再重做」）

- 回复原线程（`In-Reply-To` = 原 MID），提醒仍适用于 master 7.4-rc4（现查 `qcom_battmgr.c` 仍无条件报 `POWER_NOW`）。
- MID：`179591275081.1950356.3705166610865085128@mail.ustc.edu.cn`
- lore 复核：`/all/<MID>/t.mbox.gz` → **200 / 133800 B**（线程全 mbox）
- 收件人：To linux-pm；Cc sre、Konrad、linux-arm-msm、lkml
- 若 ping 后仍无回应 ⇒ 下一步「作废重做」：rebase 到 7.4-rc4 + 重跑门禁（用户 2026-11-29 裁决顺序）。
