# phosh/phoc 只读跟进（lane b，2026-12-09 第六十九轮）

> 出口口径：`gitlab.gnome.org` API 走 **CERNET IPv6 直连（`curl -6 --noproxy '*' --interface eno1`）+ PRIVATE-TOKEN**
> ⇒ 全部端点 **HTTP 200**。直连**不带 token** 的单端点 GET = **HTTP 406**（varnish `cache-nrt-*`，`PITFALLS #866` 同源）；
> 本机代理（127.0.0.1:7890）本轮对 GNOME 恒 `TLS unexpected_eof`，不可用。原始读数 = `/tmp/f{2018,1165,2013,125}*.json`
> + `python3 scripts/comm-monitor.py --since 2026-12-08T00:00:00Z --json`（04:52:15Z 跑通，gitlab face `changed=[phosh!2018, phosh#1165]`）。
> 本轮 **零评论、零 push、零 commit**。

## 1. 四行态势表

| 项 | 谁在等谁 | 最后一条（非系统）评论 | 需要我方动作 |
|---|---|---|---|
| `phosh!2018`（rotation-suggest，sha `ba689419`，opened、单端点 `mergeable`） | **等 guidog** 对 ba68941 改版表态；MR 上人类评论 0，讨论在 #1165 | guidog `12-07T15:11:37Z`（#1165，提 `PhoshRotationManagerMode` 枚举方向）；我方 `12-08T01:04:53Z` 已按两点改完并回帖 | 无新意见 ⇒ **本轮未改版**；fork pipeline `1161145` 自 `12-08T01:12Z` 起 **status=manual（Blocked，waiting for manual action）** —— 手动 job 未触发，可选动作 = 网页点 run（本轮未做） |
| `phosh#1165`（旋转按钮） | **等 guidog** 回我方 `12-08T01:04` 的修复回帖 | 我方 `2026-12-08T01:04:53.030Z`（"Both points are right … branch is updated with ba68941"）；guidog 末条 `12-07T15:11:37Z` | 无（同线程 1 条/轮纪律，不再自投） |
| `phosh!2013`（app-grid Mobile Friendly 菜单） | **closed（11-30）**；guidog 判「niche feature，适合放 p-m-s apps panel」并要求降噪 | guidog `2026-11-30T06:51:23Z` | 已关闭，无动作；若续做 = 移到 p-m-s 新提案（本轮不做） |
| `phoc#125`（back gesture） | **等我方**按 guidog 指引去 protocol/toolkit 层（wayland #343） | 我方 `2026-11-28T09:42:12Z`（"moved !829 to draft …"）；guidog `11-28T08:50` | 无新评论（11 天静默）；待办 = wayland #343 跟进，非本轮 |

## 2. !2018 改版判定

- 判据（PLAN §2-b-3）：「若 !2018 有新评审意见 ⇒ 出改版」。现查：MR notes 非系统 = **0**；#1165 在 `12-08T01:04` 之后**无任何人评论**；
  我方 `12-08` 回帖已覆盖 guidog 12-07 的两点（orientation-lock 下按钮不出现 + `PhoshRotationManagerMode` 枚举化）。
- ⇒ **本轮未改版**（分支 `wt/t84-rotation-suggest/phosh-0.58.0` 未动，未跑构建）。pipeline 现状读数：
  `head_pipeline id=1161145, iid=18, sha=ba689419, status=manual, detailed_status="Blocked / waiting for manual action",
  created 2026-12-08T01:04:54Z, coverage 61.90`（原始 = /tmp/f2018.json）。

## 3. T28 产出

见 `reports/t28-relay-r69-20261209.md`（函数 + 行号 + 一条可上机实验）。

## 4. 复现命令

```sh
TOK=$(grep GITLAB_TOKEN_GNOME ~/.config/pi-auto/tokens.env | cut -d= -f2 | tr -d '" ')
curl -6 --noproxy '*' --interface eno1 -sS -H "PRIVATE-TOKEN: $TOK" \
  'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh/merge_requests/2018' | jq '{state,updated_at,sha,head_pipeline:{status:.head_pipeline.status,detailed:.head_pipeline.detailed_status.text}}'
# 同型取 notes / #1165 / !2013 / phoc#125
```
