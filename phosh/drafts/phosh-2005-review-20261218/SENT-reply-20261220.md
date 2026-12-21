# SENT — phosh!2005 rebase 说明回帖（2026-12-20）

> 放行 = 用户 2026-12-20 晚「可以，选推荐 B」（方案 B = 不回退，改为回帖说明）。
> 件 = `out/gitlab-2005-rebase-20261220/reply.txt`（原始 json 同目录；本文件为入库副本）；通道 = gitlab.gnome.org API v4。
> **只发这一条评论**：未改 MR、未 push 代码、未关 MR、未发邮件。

## 1. 发前门

| 门 | 命令 | 读数 |
|---|---|---|
| 统一门禁 | `upstream-gate check --kind reply --channel gitlab --repo World/Phosh/phosh --issue 2005 ...` | **rc=0**（FAIL=0 WARN=6）；receipt `~/.pi/agent/state/upstream-gate/receipts/20261220T123401Z-gitlab-reply.json` |
| 频率（U12） | 手工 `flood.json`（GitLab 后端未接，按 `_flood_levels` 口径） | `prs_24h=0 comments_24h=0 merged_total=0` ⇒ 正常 |
| 查重（U4） | `dedup.json`（curl gitlab.gnome.org，state=all/全历史/3 同义词/issue+branches） | 26 命中（均为无关项）⇒ `new:` |
| 真人偏好（U19） | `prefs.json`（style 维） | PASS |
| 证据锚点（U8） | 正文含 main commit URL | PASS |
| 回帖 lint（U21） | 裸 sha 在 URL 80 字符内 | PASS |

## 2. 实发读数

| 项 | 值 |
|---|---|
| 端点 | `POST /api/v4/projects/World%2FPhosh%2Fphosh/merge_requests/2005/notes` |
| HTTP | **201 Created** |
| note id | **2972021** |
| 服务器时刻 | `2026-12-20T12:34:21.309Z` |
| 回读 | `GET .../notes/2972021` = **200**；`local.strip() == readback.strip()` = **True** |
| 发后 MR 态 | `state=opened`、`sha=80d0a9aa37e559e621aed4d667a881f812ecc06b`、`detailed_merge_status=mergeable` |

原始件：`out/gitlab-2005-rebase-20261220/{post.json,readback.json,dedup.json,flood.json,prefs.json,reviewer-guidog.txt}`。

## 3. 正文（逐字）

```
Understood — sorry for the churn. I rebased onto main after it moved ahead to
54706408 (https://gitlab.gnome.org/World/Phosh/phosh/-/commit/54706408bf1c37cf44e8b75929c62ca09e1938bc);
no conflicts, and the range-diff is identical (both commits show `=`). The only
change is one line dropped from the second commit message. I should have said
so before force-pushing. I won't touch it again without noting it here first.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```

## 4. 未做 / 边界

- **未回退**（方案 A 弃）：保持 head `80d0a9aa`，不再自行 force-push；等 guidog 重新评审/approve。
- 未碰其它 MR/issue（stevia!350 / #1378 / pms!418 等本轮未动）。
- 台账：`~/.pi/agent/state/upstream-gate/records.tsv` 末行已记（reviewed-by=xuqianhui）。
