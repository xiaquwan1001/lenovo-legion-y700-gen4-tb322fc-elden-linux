# battmgr-sdp-20261129-v17 —— 投递记录

**状态：已投递（SENT 2026-11-29 17:19:17 +0800）。投递记录见文末「投递记录」节。**
本目录是 M2-A2 `qcom_battmgr: do not report power_now on SM8750` rebase 到 **torvalds v7.4-rc4**
（`b6a9fa34ce418`）的版本；已于 2026-11-29 17:19 经 smtp.ustc.edu.cn 发出并经 lore 复核收录。

## 系列代次（线程账）

- 2026-10-13 v1：`../m2-2026-10-13/`（lore MID `20261013002124.332111-1-…`）
- 2026-10-27 v2：`../m2-a2-linuxnext-20261027/`（MID `20261027132949.242685-1-…`；漏版本前缀，见 PITFALLS #450）
- 2026-11-29 ping：MID `179591275081.1950356.3705166610865085128@mail.ustc.edu.cn`（线程 24 封，最后维护者发言 2026-10-23）
- **本目录 = 第三代，patch Subject 带 `[PATCH v3]`**。目录名 `battmgr-sdp-20261129-v17` 为任务指定（沿用 lane 命名模板），**不是**说线程已有 16 版。

## 变更摘要 vs 上一版（10-27 件）

- **diff 正文逐字节不变**（除 blob index 行 `636d6f6..05846db` → `58e238e6fb2a1..21d33c06dbe42`，因上游 7.4 窗口 3 枚 battmgr 修复使行号/索引漂移）。
- 基线从 linux-next（10-27 快照）/7.3-rc7 时代 → **v7.4-rc4**；5 个 hunk 全部零偏移干净应用（`git apply --3way` 无 conflict、无 offset、无 fuzz）。
- commit message 一字未改；From 与 Signed-off-by 已统一为 `Xu Qianhui <xiaqinghuan@mail.ustc.edu.cn>`。
- 语义保持：SM8750 复用 SM8550 属性表但去掉 POWER_NOW（`num_properties = ARRAY_SIZE(...) - 1`）、变体 enum + `of_variants` + probe 分支，全部原样。

## 门禁（本轮实测，全文见 `archive/20261219-reports-old/battmgr-v17-rebase-20261129.md`）

| 门 | 结果 |
|---|---|
| `git apply --check` @ v7.4-rc4 | rc=0 |
| `git apply --3way` | rc=0，0 冲突 |
| checkpatch `--strict --no-tree`（空目录 patch 模式） | **0 errors / 0 warnings / 0 checks / 61 lines** |
| `make O=… W=1 drivers/power/supply/qcom_battmgr.o`（arm64，aarch64-linux-gnu-） | **rc=0**，0 warning；产物 aarch64 relocatable ELF |
| 净行数 vs 上游 v7.4-rc4 | `1 file changed, 27 insertions(+), 2 deletions(-)` |

## 投递前待办（已完成，见下节）

1. 收件人：To `linux-pm@vger.kernel.org`；Cc sre / linux-arm-msm / linux-kernel（同 10-27 件与 11-29 ping）。
2. 回复原线程（In-Reply-To = 10-27 原 MID），说明 rebase 到 7.4-rc4、diff 未变。
3. 上游交叉核对：`be5e7367bceb`（ICL 可写）仍不在 rc4（rc4 文件 `input_current_limit` 0 命中，本轮现查），本件与之零重叠；本窗新进 3 枚 battmgr（`a49f86cd1333c`/`87fd20da8ca8b`/`6c809e04ee4d`）与本件无冲突。
4. 投完把本文件状态改「已投递」并补 MID + lore 复核（沿用 10-27 件 SENT.md 的格式）。→ 已做，见下。

## 投递记录（2026-11-29 17:19:17 +0800）

- **Message-ID**：`<20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn>`，SMTP `Result: 250`
- **Subject**：`[PATCH v3] power: supply: qcom_battmgr: do not report power_now on SM8750`
- **In-Reply-To / References**：`<20261027132949.242685-1-xiaqinghuan@mail.ustc.edu.cn>`（回复 10-27 v2 原线程）
- **收件人（按 v7.4-rc4 MAINTAINERS 现查）**：To `linux-pm@vger.kernel.org`（POWER SUPPLY CLASS/SUBSYSTEM，M: Sebastian Reichel）；Cc `sre@kernel.org`、`konradybcio@kernel.org`（线程 reviewer）、`linux-arm-msm@vger.kernel.org`（ARM/QUALCOMM SUPPORT）、`linux-kernel@vger.kernel.org`。无 DT 改动 ⇒ 不投 devicetree@。
- 正文首段：AI 协助披露（作者本人校对，内容/测量/决定归作者）+ changelog 段（rebase 到 v7.4-rc4、5/5 hunk 零偏移、checkpatch 0E/0W/0C）。
- 发送命令：`git send-email --confirm=never --no-chain-reply-to --in-reply-to=<10-27 MID> --to=linux-pm@… --cc=… --suppress-cc=all /tmp/bm-final.eml`（凭据走 GNOME keyring，未写进任何文件；单枚 patch 未发 cover）。
- **投前门禁三道（worktree `/tmp/bm-send` @ v7.4-rc4，全部通过）**：
  ① `git am` rc=0（`git apply --check` 亦 rc=0）；② `perl scripts/checkpatch.pl --strict --no-tree` = `total: 0 errors, 0 warnings, 0 checks, 61 lines checked`；③ commit msg 含 `Signed-off-by: Xu Qianhui <xiaqinghuan@mail.ustc.edu.cn>` ✅（PITFALLS #775）。
- **lore 复核（发后 ~2 min）**：**已收录**
  `https://lore.kernel.org/linux-pm/20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn/`
  —— 标题 = 本 Subject、MID 逐字相同、In-Reply-To 指向 10-27 件、正文（AI 披露 + changelog + patch）完整。
  （curl 直取被 Anubis 403，用本机 Firefox 渲染通道取得；线程全 mbox 备查：`https://lore.kernel.org/all/<MID>/t.mbox.gz`。）
- **patchwork**：`/project/linux-pm/m/<MID>/` 暂 404（未摄取；patchwork 有延迟不能当第一判据，以 lore 为准）。复查命令：`https://patchwork.kernel.org/project/linux-pm/m/20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn/` 与列表搜索 `?q=power_now+SM8750`。
- **后续**：盯 review（Sebastian / Konrad），回信走 `read-mail-ustc.py --replies-only`；形状备选与答复话术见 `../m2-a2-linuxnext-20261027/REPLY-kaanapali.md`。
- 完整投递报告：`archive/20261219-reports-old/battmgr-v17-send-20261129.md`。
