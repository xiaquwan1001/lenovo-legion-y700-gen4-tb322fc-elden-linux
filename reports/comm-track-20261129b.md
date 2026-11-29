# D10 通信跟踪 · 2026-11-29 第三轮（lane C，只读）

> **窗口**：`2026-11-29T02:58Z` → `2026-11-29T07:30Z`（约 **4.5 h**）。基线 = 上一份同类报告 `reports/comms-track-20261129-b.md` 收口时刻（其附录实测 `02:58:35Z`）。
> **硬边界**：全程只读。零外发、零回帖、零 push、不碰 MR/issue，唯一写入 = 本文件（+ 子代理 artifact 镜像）。
> 通道：USTC IMAP（`~/.local/bin/read-mail-ustc.py`，BODY.PEEK）+ outlook（`himalaya`）+ lore `t.mbox.gz` + `curl --noproxy '*'`（gitlab.gnome MR 列表端点）+ `glab api`（notes）+ `gh api`。
> 对象口径 = 任务指定清单：dwc3 v15/v16、elden 板（现最新 = **v10**，v11 仅备料未投）、charger-icl、phosh `!2005`、stevia `#127`/`!344`、droid-juicer `!46`、gmobile `!131`。

## §0 数字结论

| 指标 | 值 |
|---|---|
| 窗口内新人类 inbound（两套邮箱合计） | **0 封**（USTC 窗口内仅 `@ustc.edu.cn` 机器信 2 封；outlook 仅 2 封 GNOME GitLab **pipeline 通知**，机器信） |
| 退信/DSN | **0 封**（三箱 `mailer-daemon`/DSN 面空） |
| lore 7 线程封数 vs 上一轮 | **全部不变**：battmgr 24 / dpugamma 2 / elden v10 4 / dsi-phy v3 2 / dwc3 v16 5 / pstore 4 / adsp v3 8 ⇒ **人类新回复 0** |
| GitLab 增量 | phosh `!2005` `user_notes_count` 2→**3**，但新 note（`2026-11-27T08:24:39Z`）= **我方自己的 AI 披露回帖**，非维护者；gmobile `!131`、phoc `!829`/`#125`、Mobian `!46`、salsa **全部零变化**；stevia `!344`/`#127` 维护者表态 **0** |
| GitHub 增量 | hexagonrpc PR `#31` 零新评论（仍 `a23886a1`）；droidloom 我方 `#74/#75/#69` 零回复；**新外部 issue `#76`**（`enYao39`，`06:57:21Z`，0 评论，非我方） |
| 需我方回应条目 | **0 项** |
| 需用户放行（外发类） | **0 项新增**（沿用既有：phosh `!2005` 若还要追加回信须放行；wayland-devel 那封按上轮用户裁决「待审核就等」，本轮已确认进 lore 与否见 §4） |

## §1 结论表（对象 | 最新人类动作 | 需回应 | 建议）

| 对象 | 最新人类动作时间 (UTC) | 需我们回应 | 建议动作 |
|---|---|---|---|
| dwc3 v16（lore 5 封） | sashiko "no issues" `11-25T14:36:14Z`（人类 0） | 否 | 等 Thinh/Greg 评审；静默 ≈89 h，未到 ping 门槛 |
| elden 板 DTS（任务写 v8；实际最新 **v10**，lore 4 封；v11 仅备料**未投**） | sashiko `11-26T05:30:05Z`（人类 0） | 否 | T7 口径「等真实修订触发」；binding 依赖 wl2868c 进 torvalds/merge window |
| charger-icl | **从未投出**（2026-11-25 判已被上游 `be5e7367bceb` 覆盖，不投） | 否 | 无线程可跟踪；维持「本地 backport 参考」 |
| phosh `!2005` | 维护者末条 = guidog `11-14T13:12:08Z`；我方 AI 披露 note `11-27T08:24:39Z` 后 **0 维护者回复** | 否 | 等维护者；追加回信须用户放行 |
| stevia `#127` / `!344` | **维护者 0 表态**；`!344` `updated_at=11-29T06:01:40Z`（= 我方 pipeline fix，sha `32d3f319`）、`#127` `05:54:37Z` | 否 | 等 review；勿催 |
| Mobian `mobian1/droid-juicer !46` | 无（notes 0，`11-23T11:10:29Z`，≈7.8 天） | 否 | 勿催 |
| gmobile `!131` | 维护者 0 新表态（notes 2、`11-28T09:39:36Z`，sha `4865aa8d`） | 否 | T37 跟踪 |
| phoc `!829`（draft, `c2d2bf38`）/ `#125`（13 notes） | `11-28T09:42Z`（均我方动作） | 否 | 归档复核出来后才有 `!829` 后续 |
| hexagonrpc PR `#31` | 末条 = 我方 `11-29T00:26:47Z`（`a23886a1`） | 否 | 等维护者点 CI / 评审 |
| droidloom `#74/#75/#69` | 0 评论 | 否 | 等 |
| droidloom `#76`（新，外部 `enYao39`） | `11-29T06:57:21Z`，0 评论 | 否 | 观察；非我方线程 |

## §2 邮件增量（逐箱）

- **USTC**（`--days 1`）：INBOX 29 / Junk 0 / Sent 8（SINCE 28-Nov）。窗口内（≥02:58Z）INBOX 仅 `[10513]/[10514]`（`03:00:11Z`，USTC GitLab pipeline 噪音）+ `[10512]` 教务 `02:56:32Z`（窗口前 2 分钟）；**无个人地址新信**。最后人类来信仍是 `[10493] Pengyu Luo 11-28T05:56:59Z`（已由 `[404]` 回掉）。
- **outlook**（`himalaya envelope search 'date:2026-11-29T02:58..'`）：inbox 2 封 = GNOME GitLab Stevia pipeline 通知（`13:56 Failed 2620a215` / `14:02 Fixed 32d3f319` 本地 CST = 05:56Z/06:02Z）⇒ 正是我方 `!344` 分支 `keypad-backspace-delete-surrounding` 的 CI 重跑（fail→pass）；junk/sent 均 empty。通道自检 `--check` 5×PASS。
- **退信**：0（`grep -i 'mailer-daemon|Delivery Status'` 三箱无命中）。

## §3 lore 线程（`t.mbox.gz`，封数与上一轮逐字比对）

| 线程 | MID | 封数 | 上轮 | Δ |
|---|---|---|---|---|
| M2 A2 battmgr | `20261027132949.242685-1-…` | 24 | 24 | 0 |
| M2 P3 dpu gamma v2 | `20261117052046.32092-1-…` | 2 | 2 | 0 |
| M3 elden v10 | `20261126052057.1544590-1-…` | 4 | 4 | 0 |
| M6 dsi-phy v3 | `20261126052049.1544229-1-…` | 2 | 2 | 0 |
| dwc3 v16 | `20261125142309.3265777-1-…` | 5 | 5 | 0 |
| M11 pstore | `20261116040049.434247-1-…` | 4 | 4 | 0 |
| M10 adsp v3 | `20261111035731.940893-1-…` | 8 | 8 | 0 |

⇒ 窗口内零新回复（含上轮两封 ping 后无维护者跟进）。wayland-devel 归档复核：`lore.kernel.org/{all,wayland-devel,lkml}/<navigation-intent-MID>/t.mbox.gz` 全 **404** ⇒ 仍卡 mailman 审核，按用户裁决「等」，不重发。

## §4 GitLab / GitHub 逐对象现态

| 对象 | 现查（逐字关键字段） | Δ vs 上一轮 |
|---|---|---|
| gmobile `!131` | `opened/mergeable/notes=2/updated=2026-11-28T09:39:36Z/sha=4865aa8d` | 无 |
| phoc `!829` | `opened/draft=true/notes=2/updated=2026-11-28T09:42:08Z/sha=c2d2bf38` | 无 |
| phoc `#125` | `opened/notes=13/updated=2026-11-28T09:42:12Z` | 无 |
| phosh `!2005` | `opened/notes=3/updated=2026-11-27T08:24:39Z/sha=5300355a`；`glab api` 读 notes：新 note id `2948291` = **我方 `xuqianhui1001`**（"Disclosure first: I use an AI assistant… "= 回 guidog「no AI」要求的披露帖） | notes 2→3，**增量是我方**；guidog 自 `11-14` 后仍零回复 |
| stevia `!344` | `opened/draft=false/mergeable/notes=0/updated=2026-11-29T06:01:40Z/sha=32d3f319`（title `pos-input-surface: Don't submit "KEY_BACKSPACE" as text from the keypad`） | 维护者 0 表态；`06:01Z` 更新 = 我方 pipeline fix 触发 |
| stevia `#127` | `opened/notes=0/updated=2026-11-29T05:54:37Z` | 维护者 0 表态 |
| Mobian `droid-juicer !46` | `opened/notes=0/updated=2026-11-23T11:10:29Z/sha=ea9fe3d5` | 无（≈7.8 天） |
| salsa `Mobian-team` | 31 open MR，`mine: 0`，最新 `updated_at=2026-11-22T09:33Z` | 无 |
| hexagonrpc PR `#31` | `open/mergeable=true/review_comments=2/comments=0/head=a23886a1/updated=2026-11-29T00:26:47Z`；issue comments 空 | 无 |
| droidloom | 我方 `#74/#75`（02:36Z）/`#69`（11-28T01:55Z）均 0 评论；**新 `#76`** `enYao39 06:57:21Z` 0 评论（非我方） | +`#76`（外部） |

## §5 需用户放行清单

- **本轮零新增**。既有沿用项（不属本轮触发）：① phosh `!2005` 若需追加实质回信（披露帖 `11-27T08:24:39Z` 已发，guidog 未回，暂无追加必要）；② wayland-devel 那封卡审核（用户已裁「等」）；③ 全部内核系列第二次 ping / 重投均未到门槛（照 `reports/comms-track-20261128-d.md` §6「不做清单」）。

## §6 诚实边界

1. `gitlab.gnome.org` notes 匿名 `401`，phosh `!2005`/stevia 两对象的 note 计数靠列表端点、内容靠 `glab api`（phosh `!2005` 已读到人）；gmobile `!131`/phoc `!829`/`#125` note 内容仍读不到（与上轮相同 ⇒ 按「计数不变 = 无新 note」推论）。
2. lore 列表级搜索面（Anubis）未做，只按已知 MID 直取 ⇒ 不知道的新线程发现不了。
3. patchwork 未查（历史口径 Anubis）。
4. outlook 的 2 封 Stevia pipeline 通知 = GNOME GitLab 站内通知转发；stevia 侧维护者是否在网页看过/点赞，notes 之外的面不可证。

## §7 Verify：实跑命令与关键原始输出

```
date -u                     → Sun Nov 29 07:30:09 UTC 2026
timeout -k 5 120 python3 ~/.local/bin/read-mail-ustc.py --days 1
  === INBOX : 29 封（SINCE 28-Nov-2026）=== / "Junk E-mail" : 0 封 / "Sent Items" : 8 封
  窗口内仅：[10512] 教务系统 02:56:32Z（窗口前）、[10513]/[10514] USTC GitLab 03:00:11Z（机器）
timeout -k 5 120 sh scripts/read-mail-outlook.sh --check
  [PASS]×5 → check: 全部通过 rc=0
himalaya envelope search -m inbox 'date:2026-11-29T02:58..'
  4844 2026-11-29 14:02 GNOME GitLab Stevia | Fixed pipeline for keypad-backspace-delete-surrounding | 32d3f319
  4841 2026-11-29 13:56 GNOME GitLab Stevia | Failed pipeline … | 2620a215      # junk/sent: Page: 1, empty
curl -sS -L https://lore.kernel.org/all/<MID>/t.mbox.gz ×7                     # 全 200
  封数 grep -c '^From '：battmgr=24 dpugamma=2 eldenv10=4 dsiphyv3=2 dwc3v16=5 pstore=4 adsp=8（全 Δ0）
curl -sS --noproxy '*' 'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2F{gmobile/merge_requests?iids%5B%5D=131,phoc/merge_requests?iids%5B%5D=829,phosh/merge_requests?iids%5B%5D=2005,stevia/merge_requests?iids%5B%5D=344}&state=all'
  gmobile: opened/mergeable/notes2/2026-11-28T09:39:36Z/4865aa8d
  phoc!829: opened/draft=true/notes2/09:42:08Z/c2d2bf38
  phosh!2005: opened/notes3/2026-11-27T08:24:39Z/5300355a
  stevia!344: opened/mergeable/notes0/2026-11-29T06:01:40Z/32d3f319
curl -sS --noproxy '*' '…/projects/World%2FPhosh%2F{stevia/issues/127,phoc/issues/125}'
  stevia#127: opened/notes0/2026-11-29T05:54:37Z   phoc#125: opened/notes13/2026-11-28T09:42:12Z
glab api --hostname gitlab.gnome.org 'projects/World%2FPhosh%2Fphosh/merge_requests/2005/notes?sort=desc'
  2948291 False xuqianhui1001 2026-11-27T08:24:39Z 'Disclosure first: I use an AI assistant…'   # 我方披露帖
curl -sS 'https://gitlab.com/api/v4/projects/mobian1%2Fdroid-juicer/merge_requests?iids%5B%5D=46&state=all'
  opened/notes0/2026-11-23T11:10:29Z/ea9fe3d5
curl -sS 'https://salsa.debian.org/api/v4/groups/Mobian-team/merge_requests?state=opened&per_page=50'
  31 open MRs; mine: 0; latest updated: 2026-11-22T09:33:52Z
gh api repos/linux-msm/hexagonrpc/pulls/31
  {"comments":0,"head":"a23886a1","mergeable":true,"review_comments":2,"state":"open","updated_at":"2026-11-29T00:26:47Z"}
gh api 'repos/denialwm/droidloom/issues?state=open&sort=updated&per_page=10'
  {"n":76,"u":"enYao39","upd":"2026-11-29T06:57:21Z","c":0} … {"n":75/74,"u":"xiaquwan1001","c":0} {"n":69,"u":"xiaquwan1001","c":0}
curl -sS 'https://lore.kernel.org/{all,wayland-devel,lkml}/<navigation-intent-MID>/t.mbox.gz' → 404/404/404（仍卡审核）
```

## §8 收尾

- 本文件 = 本轮唯一仓库写入；未外发、未回帖、未推 MR、未碰设备、未调 grow_loop。
