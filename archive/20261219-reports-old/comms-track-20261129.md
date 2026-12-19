# D10 通信跟踪（2026-11-29 06:0x–06:3x CST，只读为主；一处外发已报备）
> **2026-12-05 精简第二轮**：本主题前序 9 篇已出仓 → `~/elden-cache/trim2/20261205/reports/`（台账 `versions/trim2-20261205.tsv`；回滚 `scripts/trim2-20261205-rollback.sh`）。

> 常设 lane（用户 2026-11-23 定，每轮必派）。本轮**由父代理自跑**：原派的 `mail-io` 子代理卡在读邮箱那一步（无图形会话 ⇒ GNOME keyring 锁，python IMAP 脚本挂住 25 min 无输出），已 `stop` 并按规则 21「同一工单空转即父代理自己做」接手。
> 口径：**只读**（GET / `gh api` / lore）；唯一外发 = 回复 droidloom `#65`（见 §3，按 AGENTS「默认一律允许 + 发完报备」）。

## 1. 通道与工具事实（本轮新增，可复跑）

| 项 | 事实 | 命令/判据 |
|---|---|---|
| USTC 邮箱 IMAP | **本轮 SKIP（不是 0 封）**：无图形会话 ⇒ keyring 无凭据，`read-mail-ustc.py` 卡住 | `secret-tool lookup host smtp.ustc.edu.cn:465` → 空；子代理 `currentTool=bash` 挂 25 min |
| gitlab.gnome.org API | **必须 `curl --noproxy '*'`**：走本机代理（`https_proxy=127.0.0.1:7890`）一律 **HTTP 406**；noproxy 直连 **200 + 合法 JSON** | `curl -sS -w '%{http_code}' <api>` = 406（有代理） / `curl --noproxy '*' …` = 200 |
| lore `t.mbox.gz` | wayland-devel 那封 MID 仍 **HTTP 404**（= 未进归档，与 11-28 判定一致：信在 mailman 审核队列） | `curl -sS -o /tmp/t.mbox -w '%{http_code}' -L https://lore.kernel.org/wayland-devel/<MID>/t.mbox.gz` = 404 bytes=9 |
| gh CLI | 可用（GitHub 评论读写都通） | `gh api repos/denialwm/droidloom/issues/65` |

## 2. 上游对象现态（逐字字段）

| 对象 | 现查 | 变化 |
|---|---|---|
| **droidloom `#65`**（IME 键盘整轮唤不出） | **`state=closed`**（`closed_at=2026-11-28T17:02:27Z`，`closed_by=synthia-si[bot]`）、comments **4** | **有变化**：维护者（机器人代发）回复 = 「这正是 release 52 已修的 bug，`start input restarting=true` 时 IME 丢失 task ⇒ 之后 show 请求不再到宿主 ⇒ `droidloom-wayland` disable；修 = `b30e8d8`；请升级 0.1.0-52 重测」 |
| **droidloom `#48`** | `state=open`、comments **1**、`updated_at=2026-11-27T14:45:11Z` | 无变化（我方 11-27 的复现数据已挂上） |
| **droidloom `#69`**（图形 IME 不投影到宿主） | `state=open`、comments **0**、`updated_at=2026-11-28T01:55:36Z` | 无变化（0 表态） |
| **gmobile `!131`** | `state=opened`、`draft=false`、`detailed_merge_status=mergeable`、`sha=4865aa8de663…`、`user_notes_count=2`、`updated_at=2026-11-28T09:39:36Z` | 无变化 |
| **phoc `!829`** | `state=opened`、**`draft=true`**、`sha=c2d2bf38e362…`、`user_notes_count=2`、`updated_at=2026-11-28T09:42:08Z` | 无变化（按维护者要求转 Draft 等协议层） |
| **phoc `#125`** | `state=opened`、`user_notes_count=13`、`updated_at=2026-11-28T09:42:12Z` | 无变化（末条仍我方） |
| **wayland-devel 投递** | lore `t.mbox.gz` 404 | 无变化；**待用户**：回 mailman 订阅确认（token 在 11-28 INBOX 的 `confirm …` 信里；本轮 keyring 锁 ⇒ 发不了信） |

## 3. 本轮唯一外发（已报备）

- **对象**：<https://github.com/denialwm/droidloom/issues/65#issuecomment-7246731211>（`2026-11-28T22:25:57Z`，1801 B）
- **内容**：按维护者要求「升级 52 后重测」给结论 —— ① 升级路径（`droidloom-image`+`droidloom-runtime` → 0.1.0-52，`droidloomd` 从 52 源树重打我方三贴重编，cell `Android is ready`）；② 号段框 11 位逐键全落（`uiautomator` = `text="138 0013 8000"`，`restarting=true` 仍 11 次但提交不再丢）；③ 对照 = Settings 搜索框 6 字全进；④ 残留 = 图形 IME 不投影（#69，另一件事）；⑤ 复现命令。
- **三件前提**：开头如实披露 AI 辅助（作者本人校对）✅；每条结论带命令/读数 ✅；逐条回应维护者指出的点（`b30e8d8` / restarting / 重测）✅。
- **复核**：`gh api …/comments` 读回 `user=xiaquwan1001, created=2026-11-28T22:25:57Z, len=1801`，issue `comments` 3→**4**。

## 4. 结论表（项 / 判 / 父代理动作）

| 项 | 判 | 动作 |
|---|---|---|
| droidloom `#65` | **有变化：上游关单（52 已修）**，并要求重测 | ✅ 已回帖实测量（§3）；我方 T48/T50 结论与之一致，无需改判 |
| droidloom `#69` | 无变化（0 评论） | 等（T37 常设跟进） |
| droidloom `#48` | 无变化 | 等 |
| gmobile `!131` / phoc `!829` / phoc `#125` | 三项均无变化（无维护者新表态） | 等（T37） |
| USTC INBOX | **本轮未读（keyring 锁）** | **需用户**：登录图形会话后跑 `read-mail-ustc.py --days 2`；并回 wayland-devel 订阅确认（token 见 11-28 INBOX） |
| wayland-devel 归档 | 仍 404（未进归档） | 同上，等订阅确认/审核放行 |

## 5. 未做

- Mobian（gitlab.com/mobian1、salsa）本轮未扫：`gitlab.com` 走代理是否同样 406 未验证，且优先级低于上面四项（无在飞 MR 变化预期）。
- USTC INBOX 与 Junk 全程未读（keyring）。
- gmobile/phoc 的 notes 正文（需登录态 API）未读，只能看计数与时间戳。
