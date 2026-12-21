# 4 个在跑 MR 的 `Assisted-by:` 补齐计划（2026-11-30，**只起草**）

> **本文件只是计划。本轮对 `gitlab.gnome.org` 全程只做 GET（`curl` 默认方法），
> 没有改任何描述、没有发任何评论、没有推任何分支**（自证见 §5）。
> 所有「追加文本」「待发 comment 原文」都是待用户逐字放行的草案。
>
> 政策依据：Phosh 官方 contributing guidelines（`phosh#1353` → 指向
> `codeberg.org/Phosh/phosh-dev-site/pulls/15`，`content/docs/development/contributing-guidelines.md` 第 1 条）
> 逐字要求 **「Add `Assisted-by:` lines to the relevant commits **and** the merge request
> description.」** —— 即 **commit 与 MR 描述都要有**，这是两份独立的位置，不是「写一处就够」。
> 政策取数过程见 `archive/20261219-reports-old/upstream-issues-mining-20261130.md` §0；
> 描述风格与长度审计见 `patches-userland/upstream/mr-style-audit-20261130.md` §1、§3 P1-b。
>
> 本文件**不改**上面两份文件里的结论；只在它们之上补「描述/commit 两个位置的 `Assisted-by:`
> 现状」这一项，因为 §3 P1-b 当时只统计了描述与 commit 的**形式**，没有逐条给出可执行文本。

判定口径（工单指定，严格照此，不自行加严）：

- 描述判定 = 对 `.description` 做 `grep "Assisted-by:"`，**有就判「有」**，不管措辞是否与标准行一致；
- commit 判定 = `/merge_requests/<iid>/commits` 里**最新一条** commit 的 `message` 是否含 `Assisted-by:`；
- 只对「没有」的一侧给动作；补 commit 必须 force-push ⇒ **只给建议，不执行**。

---

## 1. 取数（命令原文 + 原样输出）

取数时刻：`2026-11-30T08:35:57Z`（UTC）。全部走本地代理（`~/.curlrc` 里
`proxy = "http://127.0.0.1:7890"`，登录 shell 的 `https_proxy` 同值），`curl` 默认方法 = GET。

### 1.1 描述（4 次 GET，命令原文）

```
TOKEN=$(secret-tool lookup host gitlab.gnome.org)
mkdir -p /tmp/t79i
for x in "16747 2005 phosh" "16763 829 phoc" "19269 344 stevia" "22559 131 gmobile"; do
  set -- $x
  echo "=== $3!$2  project=$1"
  curl -s -H "PRIVATE-TOKEN: $TOKEN" \
    "https://gitlab.gnome.org/api/v4/projects/$1/merge_requests/$2" \
    -o /tmp/t79i/mr-$3-$2.json
  jq -r '"state=\(.state) draft=\(.draft) sha=\(.sha[0:8]) updated_at=\(.updated_at) user_notes_count=\(.user_notes_count) desc_len=\(.description|length)"' \
    /tmp/t79i/mr-$3-$2.json
  echo "-- tail200:"
  jq -r '.description | .[-200:]' /tmp/t79i/mr-$3-$2.json
  echo "-- grep Assisted-by:"
  jq -r '.description | if test("Assisted-by:") then "HAS Assisted-by" else "NO Assisted-by" end' \
    /tmp/t79i/mr-$3-$2.json
  echo
done
```

输出（原样）：

```
=== phosh!2005  project=16747
state=opened draft=false sha=5300355a updated_at=2026-11-27T08:24:39.948Z user_notes_count=3 desc_len=883
-- tail200:
s gone; if the request is refused again the
failed handler keeps the local state in sync.

Tested on Lenovo Y700 (SM8750P, aarch64), Debian sid, phoc 0.59rc1 with in-tree
wlroots + phosh 0.58/0.59rc1.
-- grep Assisted-by:
NO Assisted-by

=== phoc!829  project=16763
state=opened draft=true sha=c2d2bf38 updated_at=2026-11-28T09:42:08.756Z user_notes_count=2 desc_len=1315
-- tail200:
d aarch64, and tested on a Legion Y700 Gen4: swiping in from the edge closes the topmost window and Firefox no longer scrolls while the swipe is in progress.

Assisted-by: pi coding agent (LLM)
-- grep Assisted-by:
HAS Assisted-by

=== stevia!344  project=19269
state=opened draft=false sha=32d3f319 updated_at=2026-11-30T07:28:32.134Z user_notes_count=4 desc_len=1508
-- tail200:
3`); `ninja -C _b-cross` builds `src/libpos.a` and `phosh-osk-stevia` cleanly (aarch64 cross build).

---

This merge request was prepared with AI assistance; all findings were verified by the author.
-- grep Assisted-by:
NO Assisted-by

=== gmobile!131  project=22559
state=opened draft=false sha=4865aa8d updated_at=2026-11-30T01:29:59.259Z user_notes_count=2 desc_len=376
-- tail200:
C / `lenovo,elden`, 1904x3040). Tested with Phosh on a Legion Y700 Gen4 using gmobile built from this branch: gmobile reports the panel with an 80 px corner radius.

Assisted-by: pi coding agent (LLM)
-- grep Assisted-by:
HAS Assisted-by
```

`grep` 计数（`scan("Assisted-by:")` 次数，用来区分「出现 0 次 / 1 次」）：

```
phosh!2005   updated_at=2026-11-27T08:24:39.948Z notes=3 sha=5300355a grep_assisted_by=0
phoc!829     updated_at=2026-11-28T09:42:08.756Z notes=2 sha=c2d2bf38 grep_assisted_by=1
stevia!344   updated_at=2026-11-30T07:28:32.134Z notes=4 sha=32d3f319 grep_assisted_by=0
gmobile!131  updated_at=2026-11-30T01:29:59.259Z notes=2 sha=4865aa8d grep_assisted_by=1
```

### 1.2 commit（4 次 GET，命令原文）

```
TOKEN=$(secret-tool lookup host gitlab.gnome.org)
for x in "16747 2005 phosh" "16763 829 phoc" "19269 344 stevia" "22559 131 gmobile"; do
  set -- $x
  echo "=== $3!$2 commits"
  curl -s -H "PRIVATE-TOKEN: $TOKEN" \
    "https://gitlab.gnome.org/api/v4/projects/$1/merge_requests/$2/commits" \
    -o /tmp/t79i/commits-$3-$2.json
  jq -r 'length as $n | "n=\($n)", (.[] | "  \(.short_id) \(.created_at) ai=\(if (.message|test("Assisted-by:")) then "Y" else "N" end) sob=\(if (.message|test("Signed-off-by:")) then "Y" else "N" end) :: \(.title[0:60])")' \
    /tmp/t79i/commits-$3-$2.json
  echo
done
```

输出（原样）：

```
=== phosh!2005 commits
n=1
  5300355a 2026-11-24T14:53:26.000+08:00 ai=N sob=Y :: monitor: Keep power save state consistent when output power 

=== phoc!829 commits
n=1
  c2d2bf38 2026-11-28T17:40:33.000+08:00 ai=Y sob=Y :: cursor: Add an edge swipe back gesture

=== stevia!344 commits
n=1
  32d3f319 2026-11-29T14:01:21.000+08:00 ai=Y sob=Y :: pos-input-surface: Don't submit "KEY_BACKSPACE" as text from

=== gmobile!131 commits
n=1
  4865aa8d 2026-11-28T17:39:20.000+08:00 ai=Y sob=Y :: data: Add display panel for Lenovo Legion Y700 Gen4 (elden)
```

（四条 MR 的分支都只有 **1 个 commit**，所以「最新 commit」= 唯一 commit；不存在「旧 commit 带了
而 head 没带」的情况。该信息来自同一 `/commits` 响应的 `length`。）

四个 commit message 的 trailer 块（命令：`jq -r '.[0].message' /tmp/t79i/commits-<proj>-<iid>.json`，原样摘尾）：

```
phosh!2005   ... 
             Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
             （无 Assisted-by）

phoc!829     See: https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125

             Assisted-by: pi coding agent (LLM)
             Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>

stevia!344   Closes: https://gitlab.gnome.org/World/Phosh/stevia/-/issues/127
             Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
             Assisted-by: pi coding agent (LLM)

gmobile!131  Assisted-by: pi coding agent (LLM)
             Signed-off-by: Xu Qianhui <xiaqinghuan@mail.ustc.edu.cn>
             Part-of: <https://gitlab.gnome.org/World/Phosh/gmobile/-/merge_requests/131>
```

---

## 2. 判定表

| MR | 描述有 `Assisted-by:`? | commit 有 `Assisted-by:`? | 建议动作 | 追加文本 / 待发 comment |
|---|---|---|---|---|
| phosh!2005 | **没有**（`scan`=0） | **没有**（head `5300355a` 只有 `Signed-off-by`） | **改描述**（1 次 PUT）+ **补 commit**（建议，需 force-push，另需用户裁决） | 追加文本 A；comment C1（见 §3.1） |
| phoc!829 | **有**（末行 `Assisted-by: pi coding agent (LLM)`） | **有** | **不动**（描述/commit 两位置都合规；措辞差异见 §4 待裁决 ①） | 无 |
| stevia!344 | **没有**（`scan`=0；只有散文免责 `This merge request was prepared with AI assistance…`，不是 trailer） | **有**（`32d3f319`，但 trailer 顺序是 SOB → Assisted-by） | **改描述**（1 次 PUT）；commit 不动（顺序问题只登记，见 §4 ②） | 追加文本 B；comment C2（见 §3.2） |
| gmobile!131 | **有**（末行） | **有** | **不动**（审计已判「合格，不要再动」） | 无 |

> **★2026-11-30 20:2x 状态更正（API 现取）**：上表的「描述也没有」已过时 —— `phosh!2005` 的描述
> 已由用户手工替换为带 `Assisted-by:` 的 740 字符 / 9 行版本（`updated_at=2026-11-30T11:56:56.788Z`），
> **现在只差 commit**（`5300355a`，1401 字符 / 21 行，`Assisted-by` 出现 0 次；补齐需 force-push，待用户裁决）。
> 复核全账 = `polish-pack-20261130/POSTED.md`。


即：**需要改描述的 2 条**（phosh!2005、stevia!344），**需要补 commit 的 1 条**（phosh!2005，
force-push，只给建议），**完全不动 2 条**（phoc!829、gmobile!131）。

---

## 3. 逐条：追加文本 + 待发 comment 原文

标准行（工单指定，一字不改）：

```
Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```

### 3.1 phosh!2005

**追加文本 A** —— 描述当前末尾是 `… wlroots + phosh 0.58/0.59rc1.`（无尾随空行），
所以在它后面**追加一个空行 + 这一行**，改完的描述末 4 行应为：

```
Tested on Lenovo Y700 (SM8750P, aarch64), Debian sid, phoc 0.59rc1 with in-tree
wlroots + phosh 0.58/0.59rc1.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```

（只追加，不删改任何既有字符；883 → 883+2+71 = **956** 字符，其中 71 = 标准行 70 字符 + 换行。）

**待发 comment C1**（单行英文，2 句；先问再改）：

```
Following the project's contributing guidelines (genAI disclosure in the commit and in the merge request description), I'd append a single trailer line `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.` at the end of the description. Is that OK with you?
```

**补 commit 建议（不执行）**：head `5300355a` 的 trailer 块只有 `Signed-off-by`，按政策
「commits **and** the merge request description」还需要 commit 里也有。做法 = 在本地分支上
`git commit --amend` 插入同一行（放在 `Signed-off-by:` **之前**，与 phoc!829 的既有形状一致），
然后 `git push --force-with-lease`。**这会改写已公开的 commit 并触发 MR 重新 CI**，属上游写操作，
本轮不做，也不在 C1 里顺手带上（免得一句 comment 混两件事）。
若用户要合并成一次动作，可在 C1 后加一句（第二备选，未采用）：

```
I can also add the same trailer to the commit itself if you prefer to keep both in sync.
```

### 3.2 stevia!344

**追加文本 B** —— 描述当前末尾是散文免责行
`This merge request was prepared with AI assistance; all findings were verified by the author.`，
后面**追加一个空行 + 标准行**，改完末 5 行应为：

```

---

This merge request was prepared with AI assistance; all findings were verified by the author.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```

（同样只追加；1508 → 1508+2+71 = **1581** 字符。）
注意：这条追加会让描述**同时**保留散文免责 + trailer（重复披露）。是否顺手删掉散文段、以及
是否删掉 `---` 分隔线，属于 `mr-style-audit-20261130.md` §1 stevia!344 的第 4 条建议，
与「补 trailer」是两件事；**本轮只出追加，不合并**（合并会让 comment 要解释的变更变多）。

**待发 comment C2**（单行英文，2 句）：

```
Following the project's contributing guidelines (genAI disclosure in the commit and in the merge request description), I'd append a single trailer line `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.` at the end of the description. Is that OK with you?
```

（C1 与 C2 正文相同，是刻意的：同一政策、同一动作，不做逐条改写。）

**上下文提醒（不改这个文件的技术判定）**：stevia!344 的处置方向在
`mr-style-audit-20261130.md` §1 与本仓 2026-11-30 07:28 对 guidog 的承诺里是**关闭 + 先开
issue 问落点**。若用户采纳「关闭」，则**不要发 C2、也不要改描述**（关掉的 MR 补 trailer 无收益）。

---

## 4. 待用户裁决（本文件不决定）

1. **措辞差异**：phoc!829 / gmobile!131 描述与 commit 里的既有行是裸
   `Assisted-by: pi coding agent (LLM)`，**没有** `; reviewed and edited by the author.` 后缀。
   按工单判定口径（grep 存在性）它们算「有」⇒ 判「不动」；但若要求 4 条**措辞完全一致**，
   就还得对这 2 条各发一次写操作（PUT 描述 + 对 gmobile 是 amend commit）。**要不要统一，
   由用户定；本轮按工单口径判「不动」。**
2. **stevia!344 的 trailer 顺序**：commit `32d3f319` 是 `Signed-off-by` → `Assisted-by`，
   gmobile!131 是 `Assisted-by` → `Signed-off-by` → `Part-of`。审计 §3 P2-a 已建议统一为
   「`Signed-off-by` 放 trailer 块末尾」，那需要再 force-push 一次。收益 vs 噪声比很低，**建议不做**。
3. **phosh!2005 是否连 commit 一起补**（force-push）：见 §3.1。若只改描述，则该 MR 仍处
   「描述有、commit 无」的半合规状态 —— 政策字面要求两者都有，但 commit 侧已公开 3 天且
   maintainer 无异议，**权衡留给用户**。
4. **是否先问再改**：本计划默认「先发 comment 问一句，等回复再 PUT 描述」
   （与 `archive/20261219-reports-old/upstream-issues-mining-20261130.md` §3 待办 3 的「改描述前先在 MR 里问一句」一致）。

---

## 5. 无写请求核对（自证）

- **命令面**：本轮对 `gitlab.gnome.org` 的全部请求都是
  `curl -s -H "PRIVATE-TOKEN: $TOKEN" "https://gitlab.gnome.org/api/v4/…"`（§1.1、§1.2 共
  **8 次 GET**：4 次 `/merge_requests/<iid>` + 4 次 `/merge_requests/<iid>/commits`）。
  没有任何 `-X`/`-d`/`--data`/`--data-raw`/`-F`/`-T`/`--post-file`/`-I` 参数 ⇒ `curl` 走默认
  GET；未使用 `glab`、未 `git push`、未开 issue/comment、未改描述、未触发 pipeline。
  （`-o /tmp/t79i/…json` 只写本地临时文件。）
- **服务端对账**：与 `mr-style-audit-20261130.md` §4.5 在 `2026-11-30T08:07:35Z` 记录的
  同四件快照逐字段比对，**`updated_at` / `sha` / `user_notes_count` 完全一致**（本轮取数时刻
  `2026-11-30T08:35:57Z`，比审计晚 28 分钟）：

  | MR | 审计时（08:07Z） | 本轮（08:35Z） | 一致 |
  |---|---|---|---|
  | phosh!2005 | `2026-11-27T08:24:39.948Z` notes=3 `5300355a` | 同 | ✅ |
  | phoc!829 | `2026-11-28T09:42:08.756Z` notes=2 `c2d2bf38` | 同 | ✅ |
  | stevia!344 | `2026-11-30T07:28:32.134Z` notes=4 `32d3f319` | 同 | ✅ |
  | gmobile!131 | `2026-11-30T01:29:59.259Z` notes=2 `4865aa8d` | 同 | ✅ |

  任何评论 / 改描述 / 推分支都会推进 `updated_at` 或 `sha`；三项全等 ⇒ 本轮零写操作。
- **本地面**：本文件是唯一新增文件；`/tmp/t79i/` 下 8 个 JSON 是取数缓存（未入库）。

---

## 6. 下一步（等放行，本文件到此为止）

1. 用户裁决 §4 的 4 条（尤其 ① 措辞是否统一、③ phosh!2005 是否连 commit 补）。
2. 放行后按序执行：`C1` → 等回复 → PUT phosh!2005 描述（追加文本 A）；
   `C2` → 等回复 → PUT stevia!344 描述（追加文本 B）—— **若 stevia!344 改为关闭则跳过 C2/PUT**。
3. 每次写操作后把「改前/改后描述末 200 字符 + `updated_at`」贴回本文件 §7（待本轮之后追加）。
