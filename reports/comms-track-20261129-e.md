# D10 通信跟踪 · 2026-11-29 第三轮（lane D10，只读增量 `-e`）

> **窗口**：`2026-11-29T02:58Z`（上轮 `-b` 切点）→ **`2026-11-29T05:47Z`**（本轮收口）。
> **只读纪律**：未发信、未回帖、未推 MR、未改任何仓库文件；唯一写入 = 本文件。lore 一律 `t.mbox.gz` + **默认 curl UA**；GitLab 用 `glab`（GNOME，认证态）/ `curl`（gitlab.com 匿名）；GitHub 用 `gh`（`env -u *_proxy`）。
> **基线**：`reports/comms-track-20261129-b.md`（02:58Z）；**基线勘误两条**见 §3/§4（camss v2 其实有 1 封人类回帖；guidog 11-28 的 3 封评审在 `-b` 里只被当作「无变化」带过、从未被精读）。

---

## §1 一页表

| 对象 | 类型 | 最新人类动作 + 时间（UTC） | 静默天数 | 需我方动作（一句话） |
|---|---|---|---|---|
| **phoc `!829`（edge-swipe-back）** | 用户态 | **guidog 评审** `11-28T08:43:48Z`（见 §4.1） | ≈0.9 d | **无**——我方 `09:42Z` 已转 draft + 回帖（砍描述 + `Assisted-by:`）；等 guidog 对 draft 的下一眼 |
| **gmobile `!131`（elden 面板）** | 用户态 | **guidog** `11-28T08:47:48Z`（§4.2） | ≈0.9 d | **无**——我方 `09:40Z` 已重写 commit message/描述并回帖；等评审 |
| **phoc `#125`（back 手势 issue）** | 用户态 | **guidog** `11-28T08:50:53Z`：「先做 protocol/toolkit 讨论」 | ≈0.9 d | **长期项**：把我方在 wayland-devel 的讨论结果带回该 issue（等归档出现） |
| **phosh `!2005`** | 用户态 | guidog `11-27T08:24:39Z` | ≈1.9 d | 无（等评审） |
| **Mobian droid-juicer `!46`** | 用户态 | 无（最后动作 `11-23T11:10:29Z`） | ≈5.8 d | 无 |
| **droidloom `#65`** | GitHub issue | 无（末条仍我方 `11-28T22:25:57Z`，comments=4 全我方） | ≈0.3 d | 无 |
| **hexagonrpc PR `#31`** | GitHub PR | flamingradian `11-28T16:55:55Z`（已回，`a23886a`） | ≈0.5 d | 无（等 maintainer 批 CI run） |
| **dwc3 v16**（M3） | 内核 | **0 新人类**；线程末 = sashiko `11-25T14:36:13Z`（bot） | 人类侧 ≈5.3 d（Greg KH v14 时代 `11-24T07:14Z`） | 无（静默未到 ping 阈值） |
| **elden DTS v10**（M3-DTS） | 内核 | **0 新人类**；末 = sashiko `11-26T05:30:05Z`（bot）；最近人类 = Krzysztof Acked-by `11-25T12:04Z` | ≈4.2 d | 无（判据：至 12-10 静默才发 ping） |
| **elden v8 旧线程** | 内核 | 末 = 我方 `11-29T00:28:45Z`（回 Pengyu，`[404]`）；人类末仍 Pengyu `11-28T05:56:59Z` | —— | 无（Pengyu 诉求已满足，用户已裁决回帖） |
| **M6 DSI-PHY v3** | 内核 | Dmitry R-b `11-27T20:26:47Z` | ≈1.4 d | 无（不发 v4，等维护者取件；盯 `msm-next` 的 `PLL_SYSTEM_MUXES` 计数） |
| **M8 mdss reset v5** | 内核 | **0 新**；末 = 我方换址补发 `11-25T02:23:33Z`；最近人类 sashiko `11-13T16:12Z` | ≈16.5 d | 无（未到 14 天/人类侧已超——按上轮口径先不加第二封 ping，与 M2 批同议） |
| **M10 ADSP non-secure v3** | 内核 | **0 新**；末 = 我方补发 `11-25T02:23:28Z`；最近人类 Konrad `11-09T13:16Z` | ≈20.5 d | 同上，列入 12-09 复议批 |
| **M11 pstore v1** | 内核 | **0 新**（Kees Cook 全程 0）；末 = 我方 ping `11-25T09:07:09Z` | ≈4.3 d（ping 后） | 无 |
| **M2 A2 battmgr（ping 后）** | 内核 | **0 新**；末 = 我方 ping `11-29T00:39:10Z`（lore 24 封不变） | 0 d（刚 ping） | 等 12-09 |
| **M2 P3 dpu gamma（ping 后）** | 内核 | **0 新**；末 = 我方 ping `11-29T00:39:11Z` | 0 d | 等 12-09 |
| **M4 camss v2**（series 1197609） | 内核 | **Loic Poulain 对 v2 2/2 的回帖 `11-02T09:22:10Z`**（§3 勘误） | ≈27.9 d | **需读**：先把 Loic 的意见内容取出来再定 ping/重做（audit 的「零人类回帖」结论作废） |
| **aw86927 v4**（M4-a） | 内核 | **0 新**（连 bot 都 0）；末 = 我方 `11-24T04:50:40Z` | ≈5.1 d | 无（12-01 后可议 ping） |
| **iris colorspace v3** | 内核 | **0 新**（Bryan/Hans 未说话，media-ci 无 v3 回执）；末 = 我方 v3 `11-28T02:36:28Z` | ≈2.1 d | 下轮首查 INBOX 有无 `patchwork@media-ci.org` + `linux-media` 线程是否 8 封 |
| **wayland-devel 首帖** | 内核（用户态协议） | lore **仍 404**（未进归档，待审核中，按用户裁决等） | —— | 下轮再查 MID `179585895673…` 是否出现 |

**两套邮箱（窗口 02:58Z→05:47Z）**：outlook 三箱 **0/0/0**（`envelope search 'date:2026-11-29T03:00..'` 全 empty，`--check` 5×PASS）；USTC 新 3 封 = `[10512]` 教务系统（非上游）、`[10513]/[10514]` USTC GitLab bot（netease-mini-player pipeline）。**上游人类 inbound = 0**。IMAP 路**可用**（keyring 未锁，无 GDM 锁问题）。

---

## §2 数据来源与原始响应摘要

### 2.1 lore 线程（`GET https://lore.kernel.org/all/<MID>/t.mbox.gz`，UA `curl/8.5.0`，全 200）

| 系列 | 封数 | 末封 | HTTP |
|---|---|---|---|
| dwc3 v16 `20261125142309.3265777-1` | 5 | sashiko 11-25T14:36:13Z | 200 |
| elden v10 `20261126052057.1544590-1` | 4 | sashiko 11-26T05:30:05Z | 200 |
| elden v8 `20261125091309.124354-1` | **8**（-d 时 7，+1 = 我方回 Pengyu） | 我方 11-29T00:28:45Z | 200 |
| DSI-PHY v3 `20261126052049.1544229-1` | 2 | Dmitry R-b 11-27T20:26:47Z | 200 |
| mdss v5 `20261113155635.1677541-1` | 12 | 我方 11-25T10:23:33+08 | 200 |
| fastrpc v3 `20261125022328.680070-1` | 8 | 我方 11-25T10:23:28+08 | 200 |
| pstore v1 `20261116040049.434247-1` | 4 | 我方 11-25T17:07+08 | 200 |
| aw86927 v4 `20261124045040.559317-1` | 7 | 我方 11-24T12:50+08 | 200 |
| battmgr（ping MID `179591275081.1950356…`） | 24 | 我方 ping 11-29T00:39:10Z | 200 |
| dpu gamma（ping MID `179591275120.1950387…`） | 2 | 我方 ping 11-29T00:39:11Z | 200 |
| iris `20261127152024.2149804-1` | 7 | 我方 v3 11-28T02:36:28Z | 200 |
| camss v2 `20261031041154.308030-1` | 11 | **Loic Poulain 11-02T09:22:10Z**（§3） | 200 |
| wayland-devel `179585895673.2877352…` | —— | **HTTP 404**（仍未归档） | 404 |

### 2.2 patchwork（本轮**恢复可用**——工具事实更新）

```
curl -sS 'https://patchwork.kernel.org/api/1.2/series/1197609/'   → HTTP 200，JSON 正常
  name = "media: camss: CSID power-on unwind and VFE stream handling"
  received_total = 2, date = 2026-10-31T04:11:54
  patches msgid = <20261031041154.308030-2/-3-xiaqinghuan@mail.ustc.edu.cn>
```
> 上一轮记「patchwork 返回 Anubis 挑战页」**已不成立**（本轮默认 curl UA 一次拿到合法 JSON）。以后 patchwork 查询可直接用。

### 2.3 GitLab（GNOME 侧 `glab api`；单对象端点 `projects/<id>/merge_requests/<n>` 对 phosh/gmobile 偶发 **406**（CAPTCHA），**改走 `glab` 认证态即可**；phoc issues 端点匿名 curl 也 200）

| 端点 | HTTP | 关键字段 |
|---|---|---|
| `projects/16763/merge_requests/829` | 200（glab） | `state=opened` `draft_status` `notes=2` `updated_at=2026-11-28T09:42:08.756Z` `sha=c2d2bf38` `reviewers=[]` |
| `projects/16763/merge_requests/829/notes` | 200 | guidog 2 条（08:43:48 人类 + 08:50:53 system）+ 我方 5 条（09:40–09:42：加 commit c2d2bf38、**转 draft**、改描述、人类回帖） |
| `projects/22559/merge_requests/131` | 200（glab） | `opened` `mergeable` `notes=2` `updated_at=09:39:36Z` `sha=4865aa8d` `draft=False` |
| `projects/22559/merge_requests/131/notes` | 200 | guidog 08:47:48 + 我方 09:40:15 人类回帖 |
| `projects/16763/issues/125` | 200（匿名 curl 亦 200） | `user_notes_count=13`（上轮 11）`updated_at=09:42:12Z` |
| `projects/16747/merge_requests/2005` | 200（glab） | `opened` `mergeable` `notes=3` `updated_at=2026-11-27T08:24:39.948Z`（无变化） |
| gitlab.com `mobian1/droid-juicer/merge_requests/46` | 200（匿名） | `opened` `mergeable` `notes=0` `updated_at=2026-11-23T11:10:29.562Z`（无变化） |
| `gh api repos/denialwm/droidloom/issues/65` | 200 | `comments=4` `updated=2026-11-28T22:25:57Z`（全我方） |
| `gh api repos/linux-msm/hexagonrpc/pulls/31` | 200 | `state=open` `mergeable=true` `commits=7` `updated=2026-11-29T00:26:47Z` |

### 2.4 邮箱

```
sh scripts/read-mail-outlook.sh --check                       → 5×PASS，rc=0
himalaya --account outlook envelope search -m {inbox,junk,sent} 'date:2026-11-29T03:00..'
                                                              → 三箱全 `Page: 1, empty`
~/.local/bin/read-mail-ustc.py --days 1 --limit 400           → INBOX 29 / Junk 0 / Sent 8（SINCE 28-Nov）
```
窗口内 USTC 新增：`[10512]` 教务系统（课程测验，非上游）、`[10513]/[10514]` `03:00:11Z` USTC GitLab bot（netease-mini-player）。**无上游人类 inbound、无新 DSN**。

---

## §3 勘误 1：camss v2 有 1 封人类回帖，audit「零人类回帖」结论作废

`reports/upstream-backlog-audit-20261129.md` 记 series 1197609「在审 28.9 天、**零人类回帖**」。本轮 lore 现查该线程 11 封：

```
2026-10-31T12:11:54+08:00 | 我方 | [PATCH v2 2/2] media: camss: video: factor pipeline stream on/off…
2026-11-02T09:22:10Z      | Loic Poulain <loic.poulain@oss.qualcomm.com> | Re: [PATCH v2 2/2] …
```

即 **v2 投出约 2 天后 Loic 就回过**（对 2/2），此回复在 b17 时代 artifacts（`reports/artifacts/b17-20261117/`）里存在，但 11-29 的 audit 报告漏记。**影响**：camss v2 的处置不能按「零回帖→直接 ping」走，**必须先取出 Loic 意见内容**（是否 R-b/是否要改）再定下一步。本 lane 未下载正文（超出本窗口最小动作），留给 M4 lane。

## §4 勘误 2：guidog 11-28 的 3 封评审（此前从未被精读，实际已闭环）

`-b` 报告把这 3 封只当作「对照 16 封」的附带提及；`-d` 报告的「!829 0 note 0 reviewer」写于 06:37Z（当时正确）但没被后续更正。**实际时间线（GitLab notes 逐字）**：

- `08:43:48Z` guidog → **phoc `!829`**（note_2949005）：「Linux 没有 back 概念，要先在 Wayland protocol/toolkit 层建立；把 follow-up 里那些讨论**先做**，代码是快的部分。Is this AI generated? …please reduce the verbosity.」
- `08:47:48Z` guidog → **gmobile `!131`**（note_2949008）：「Is this AI generated? …对比同领域别人的 MR，调整 commit message 与描述。」
- `08:50:53Z` guidog → **phoc `#125`**（note_2949009）：「问题不在 phoc 代码而在 toolkit/protocol 集成，见 !829 评论，希望你去推进。」
- `09:39–09:42Z` 我方：gmobile 重写 commit（`4865aa8d`）+ 回帖承认 LLM 辅助；phoc !829 加 `Assisted-by:`、砍描述、**转 draft**、回帖（「taking the question to the protocol discussion」）。

**判定**：这一轮评审**已经闭环**（我方当天回应了全部 3 条），当前 0 项欠回信。唯一的真欠账 = **wayland-devel 那个「back/navigation intent」讨论要真的推进**（guidog 点名的就是它；帖目前在 mailman 待审核，lore 404）。

---

## §5 本轮「没有任何新人类回帖」的对象（明确列出，不省略）

dwc3 v16、elden v10、M6 DSI-PHY v3、M8 mdss v5、M10 fastrpc v3、M11 pstore、M2 A2 battmgr、M2 P3 dpu gamma、iris colorspace v3、aw86927 v4（以上 lore）；phosh `!2005`、Mobian droid-juicer `!46`、droidloom `#65`/`#69`/`#74`/`#75`（#74/#75 = 我方 11-29 新建）、hexagonrpc PR #31（其首条评审已在上轮记账并回复）。

---

## 结论（5 行）

1. 窗口 2 h 49 min，两套邮箱与 12 条 lore 线程**上游人类新消息 = 0**；本轮真正的增量是把 **guidog 11-28T08:4xZ 三封评审**（!829/!131/#125）首次精读入账——我方当天已在 GitLab 全部回应（转 draft + `Assisted-by:` + 重写 commit），**当前 0 项欠回信**。
2. 勘误 1 件：**camss v2 有 Loic Poulain `11-02T09:22:10Z` 的回帖**（对 2/2），`upstream-backlog-audit-20261129.md` 的「零人类回帖」不成立，处置需先读 Loic 意见。
3. 工具事实：patchwork API 在**默认 curl UA** 下恢复可用（series 1197609 JSON 200）；GNOME GitLab 匿名 406 依旧，`glab` 认证态可用。
4. 静默台账对齐：camss v2 实际静默从 28.9 天修正为「人类末动作 27.9 天（Loic）」；其余在飞系列静默天数见 §1 一页表，无一到达「必须 ping」阈值。
5. 真欠账 1 项：guidog 点名的 **wayland-devel back/navigation intent 讨论**仍卡在 mailman 待审核（lore 404），是 back 手势上游化的前置——等归档或按需催审。

**产物**：`/home/xuqianhui/y700-elden/reports/comms-track-20261129-e.md`

**Verify**：
```bash
grep -c 'Loic Poulain' <(curl -sS 'https://lore.kernel.org/all/20261031041154.308030-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz' | gunzip)
glab api --hostname gitlab.gnome.org "projects/16763/merge_requests/829/notes?per_page=50" | grep -c guidog
grep -n 'guidog 11-28T08:43' /home/xuqianhui/y700-elden/reports/comms-track-20261129-e.md
```
