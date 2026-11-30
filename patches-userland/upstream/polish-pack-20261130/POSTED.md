# 投递实录（2026-11-30 用户按简化操作手工完成，父代理 API 只读复核）

> 入口仍是 `README.md`（操作单）。本文件只记**已经发生**的上游状态与硬数，口径 = 「命令 + 原始读数」。
> 复核时间 2026-11-30 20:2x（本地）/ `2026-11-30T12:1x–12:2xZ`；接口 = `https://gitlab.gnome.org/api/v4/`，
> token 用 `secret-tool lookup host gitlab.gnome.org` 现取，全程只读 GET。

## 一、五对象现状（README 的 5 个对象 + 复核结论）

| # | 对象 | 动作 | 实测硬数（本轮 GET 原值） | 结论 |
|---|---|---|---|---|
| 1 | `phosh!2005` | ✅ 已换描述 + 1 行 ping | 描述 **740 字符 / 9 行 / 最长行 250**，`draft=false`，`sha=5300355a`，`updated_at=2026-11-30T11:56:56.788Z`，末行 = `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`；ping note `2951718`（11:57:50Z，1 行） | **内容与我方草案逐词一致**（去空白归一后相等）；行数 15→9 只因长行不折行，技术内容零损失 |
| 2 | `phoc!829` | ✅ 按「不动」执行 | 描述 **1315 字符 / 17 行**，`draft=true`，`sha=c2d2bf38`，`updated_at=2026-11-28T09:42:08.756Z`（三条与 README 基线完全一致）；`phoc#125` 目前**没有**「Current shape / 两个问题」等价内容 | 止损核对通过，**描述一字符未改**；#125 搬运或关闭 II 仍待用户裁决 |
| 3 | `stevia!344` | 🟡 只发了「搬 issue」的声明（`moving this to an issue to confirm placement first`，note `2951730`，12:06:50Z） | 描述**仍是 1508 字符 / 19 行**（未修剪），`state=opened`，`draft=false`，`sha=32d3f319`；stevia issue 列表最新仍是 **#127**（我方 11-29 开的同一 bug，无新 issue） | **状态不一致**：说搬没搬、说关没关，描述也还是长版 ⇒ 见 §三 待办 |
| 4 | `gmobile!131` | ✅ 按「不动」执行 | 描述 **376 字符 / 5 行**，`draft=false`，`sha=4865aa8d`，末行 `Assisted-by: pi coding agent (LLM)` | 与 README 基线一致，合格，未被动过 |
| 5 | `phosh-mobile-settings` 新 issue | ✅ 已开 **#143** | `<https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/143>`，`created_at=2026-11-30T12:18:39.597Z`，标题与草案**逐字相同**，正文 **1428 字符 / 18 行 / 最长行 297**，末行 `Assisted-by:` 完整行，`user_notes_count=0` | **正文与我方草案逐词一致**（去空白归一后相等）；行数 28→18 只因不折行 |

## 二、复核方法（可重跑）

```
TOKEN=$(secret-tool lookup host gitlab.gnome.org)
# 1) 描述长度/行数/尾部
curl -s -H "PRIVATE-TOKEN: $TOKEN" \
  "https://gitlab.gnome.org/api/v4/projects/16747/merge_requests/2005" \
| jq -r '"\(.description|length) chars / \(.description|split("\n")|length) lines / draft=\(.draft) / sha=\(.sha[0:8]) / \(.updated_at)"'
# 2) 与我方草案逐词比对（去空白归一）
python3 - <<'PY'
import json,re,urllib.request
# posted vs patches-userland/upstream/polish-pack-20261130/*.md 第 3 行起 —— 本轮结果 True/True/True
PY
# 3) note 流水
curl -s -H "PRIVATE-TOKEN: $TOKEN" ".../merge_requests/2005/notes?sort=asc" | jq -r '.[]|"\(.created_at) \(.author.username) \(.body[0:60])"'
```

- 项目 id：`phosh=16747`、`stevia=19269`、`phoc=16763`（README 里用的就是它）、`gmobile`/`p-m-s` 走 `World%2FPhosh%2F<name>`。
- GNOME 面 GET 偶发空响应（代理节点间歇，见 D10 m 轮）：本轮 5 次里有 2 次空 body，重试即 200 ⇒ **空响应不当结论**。

## 三、复核剩下的两条（都不是文本问题，是动作没闭环）

1. **`stevia!344` 需要收口**：只有一句「moving this to an issue」，MR 仍 opened。二选一（都由用户点）：
   - (a) **关闭 !344**，指向已有 `#127`（同一 bug 的 issue 已在 11-29 开着，不必再开一条）；
   - (b) 若要问落点，就在 `#127` 里加一句问「这个修法该留在 stevia 还是移去别处」，**不要再开新 issue**（重复 issue 正是 guidog 说的 noise）。
   文本草案见 `stevia-closeout/`（父代理起草，未投）。
2. **`phosh!2005` 的 commit 缺 `Assisted-by:`**：`5300355a` 提交信息 **1401 字符 / 21 行**，`Assisted-by` 出现次数 **0**（描述里已有）。
   书面政策要求**提交信息与 MR 描述都带** ⇒ 补齐必须 force-push（本包原定不改 commit，故留作用户裁决），且 21 行本身偏长，可与补齐同一次 push 一起压。

## 四、其余口径不变

- `out/mail-20261130/SENT.md` 记的 fd.o `wayland-protocols#343` 实质回复（note `3818229`，2026-11-30T07:37:24Z）属**更早的一次用户手工投递**，已在 SENT 里报备；fd.o 无 PAT ⇒ 只能网页复核。
- 本目录除 `POSTED.md`（本文件）与 `stevia-closeout/`（草案）外无新增；**没有任何 API 写操作**。
