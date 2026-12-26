# SENT — novatek-nt36536 panel **v2**（2026-12-01T18:39:15+0800 = 10:39:15Z）

**状态：✅ 已投递（5 封全 `Result: 250`）。** 触发 = sashiko-bot 对 v1 的 3 条 `[Low]` 自动评审（09:20–09:23Z）。

| 项 | 值 |
|---|---|
| 系列 | `[PATCH v2 0/4] drm/panel: novatek-nt36536: mode additions and lifecycle fixes for CSOT PP8807HB1-1` |
| 基线 | Linux **7.4-rc5** = `fe6ff8d5d675c` |
| 原始日志 | `logs/sent-20261201-183915.txt`（5×`Result: 250`，行 35/67/102/137/172） |
| Message-ID | cover `<20261201103915.3503057-1-…>`，`-2`…`-5` 依次对应 1/4…4/4 |
| Cc | 与 v1 相同 + **`stable@vger.kernel.org`**（仅 2/4–4/4 的 `Cc: stable` trailer 触发，3 封命中） |

## sashiko 三条意见 → v2 逐条处置

| # | 意见（原文要点） | 处置 | 依据 |
|---|---|---|---|
| v1 2/4 | `missing Fixes trailer for novatek_probe() ordering fix` | ✅ 加 `Fixes: 75a5dbd1f4f7 ("drm/panel: Add Novatek NT36536 panel driver")` + `Cc: <stable@vger.kernel.org>` | 驱动在 **v7.3 已进发布版**（`git cat-file -e v7.3:…/panel-novatek-nt36536.c` = present；v7.2 absent）⇒ 确属「已发布内核里的缺陷」 |
| v1 3/4 | `missing Fixes: for novatek_prepare() fix` | ✅ 同上 | 同上 |
| v1 4/4 | ① `missing Fixes trailer` ② `Should panel->prepared be checked in drm_panel_enable() instead of a driver-specific enable()?` | ① ✅ 加 `Fixes` + `Cc: stable`；② ❌ **不搬进 core**，在 commit message 里写明理由 | `drm_panel_enable()` 是 **void**（`drivers/gpu/drm/drm_panel.c:763`），且「prepare 从未被调用」与「prepare 失败」在该处不可区分（`panel->prepared` 只在 `drm_panel_prepare()` 里置 true）⇒ 搬进 core 会连带跳过那些 bridge ops 不走 `drm_panel_prepare()` 的面板 |

## 门禁（父代理复跑）

| 门 | 结果 |
|---|---|
| `git am` 4 枚到空 worktree（`/tmp/n2-v2-apply` @ `fe6ff8d5d675c`） | **4/4 rc=0**，`git diff --stat` = 1 file, **58+/16−**（与 v1 逐字节同） |
| `checkpatch --strict --no-tree` | cover **0E/0W**；4 枚 **0E**，W 全部 = `Unknown commit id '75a5dbd1f4f7'`（浅克隆假阳性，该提交实测存在） |
| v1→v2 代码差异 | **0**（只有 commit message 变） |
| `SEND.sh --dry-run` | 5 封 OK |

## 未做 / 后续

- `patchwork.freedesktop.org` API 仍 404 ⇒ 归档只能网页复核（`/project/dri-devel/list/?q=nt36536`）。
- 若维护者选「搬到 `drm_panel_enable()`」路线，那是一条独立的 core 补丁（需要先论证对所有面板安全），不与本系列混。
