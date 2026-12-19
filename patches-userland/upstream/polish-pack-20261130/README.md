# 投递包 polish-pack-20261130 —— 一页操作单

> **状态（2026-11-30 晚更新）：已由用户按简化操作手工投递，父代理只读复核通过 —— 见 `POSTED.md`。**
> 已完成：`phosh!2005` 换描述 + 1 行 ping、`p-m-s#143` 新开；核对未变：`phoc!829`（1315/17、draft、`c2d2bf38`）、`gmobile!131`（376/5）。
> 仍有两条动作没闭环：`stevia!344`（说了搬 issue 但 MR 仍 opened、描述仍 1508 字符）与 `phosh!2005` 的 commit 缺 `Assisted-by:` —— 见 `POSTED.md` §三。
> 原始状态说明（历史）：本目录只出文本，**没有任何上游写操作**。
> 下面每个文件都可**全选复制即粘**：「这是草案」这类说明只在本 README 里。
> 输入来源：`patches-userland/upstream/mr-style-audit-20261130.md`（风格/长度基准）、
> `rewrites/{phosh-2005,stevia-344}.md`（收敛稿）、`assisted-by-plan-20261130.md`（披露位置）、
> `patches-userland/phosh-appmenu-20261130/pms-placement.md` §6（issue 草稿）、
> `archive/20261219-reports-old/upstream-issues-mining-20261130.md` §0（官方政策五条）。

## 0. 五个待投对象（按此顺序做，前面的做完再往下）

| # | 对象 | 用哪个文件 | 动作 | 验收（硬数） |
|---|---|---|---|---|
| 1 | phosh!2005 | `phosh-2005-description.md` | 换描述 + 尾部一句 ping | **741 字符 / 15 行**，末行 = `Assisted-by:` |
| 2 | phoc!829 | 无（**不动描述**） | 只做止损核对（§2 步 2 的四条 GET） | 描述仍是 **1315 字符 / 17 行**、仍 draft |
| 3 | stevia!344 | `stevia-344-description.md` | 换描述（或按 §2 步 3 改判断：先关后 issue） | **803 字符 / 16 行**，末行 = `Assisted-by:` |
| 4 | gmobile!131 | 无（**不动**） | 只目视确认没被动过 | 描述仍是 **376 字符 / 5 行** |
| 5 | p-m-s 新 issue | `pms-issue.md` | 新开 issue（标题 + 正文） | 正文 **28 行**（≤36），含 AI 披露行 |

顺序理由见 `mr-style-audit-20261130.md` §3 P2-d：phosh!2005 最接近可合并且只差一次换描述；
phoc!829/stevia!344 要先定「还该不该存在」，所以它们的动作里含「不改」这个选项。

## 1. 两条通用规矩（每步都适用）

1. **帖前先问一句。** 改任何描述之前，先在 MR 里发一条 comment 问要不要我缩短，**等一句回复再动描述**。
   依据：guidog 2026-11-30 原话 `You'd also be better off asking *first* where these things should go`。
   待发原文（同时存于 `comment-before-edit.md`，各 ≤2 句）：

   phosh!2005 ——
   ```
   I'd like to cut the description above down to the protocol constraint, the
   two symptoms, the fix and the test line, since the merged ones in this repo
   are much shorter. Would that be fine with you?
   ```

   stevia!344 ——
   ```
   Before I trim the description here: should this stay a merge request at all, or
   would you rather I close it and ask about the right place for the keypad
   backspace in an issue first? I'd rather drop the text down to the repro and the
   fix either way.
   ```

2. **别碰 commit。** 政策要求 `Assisted-by:` 同时进 commit 和描述；本包只管描述那一半。
   补 commit 要 force-push，**不在本包范围**，也不要在顺手改描述时一起做。

## 2. 逐步操作

### 步 1 — phosh!2005（换描述）

- 去哪：https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005
- 怎么点：先发 `comment-before-edit.md` 的 phosh 段 → 等回复 → 页面右上「Edit」→
  在 Description 框里**全选替换**成 `phosh-2005-description.md` 第 3 行起的全部内容 →
  「Save changes」。粘贴范围 = 第 3 行到文件末尾（第 1 行是给你看的 HTML 注释，不要粘）。
- 验收 = **741 字符 / 15 行 / 最长行 78 列**，且**最后一行就是**
  `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`
  （现状 883 字符 / 16 行 → 净减 142 字符；删掉的是第三段尾部把「重试语义」说了三遍的两句、
  `0.58/0.59rc1` 双版本枚举，补的是 `Assisted-by:` 行，技术内容零损失。）
- 可选一处你亲自改：审计 §1 认为首段只说了「协议约束」、没说「修在哪个函数」；
  把首段首句换成 ``wlr_output_power_handle_failed()`` 开头即可（行数不变）。
  改完按 §3 的复算命令重记字符数，别让验收数字失真。
- 之后：**只**跟一句 ≤2 行的 ping，**不要**再贴长文补充。例：

  ```
  Reworked as suggested last time and trimmed the description. Anything else
  you want changed?
  ```

### 步 2 — phoc!829（不动，只核对止损）

- 去哪：https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/829
  与 https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125
- 只读核对四条（`curl` 默认 GET，不要带 `-X`）：
  ```
  TOKEN=$(secret-tool lookup host gitlab.gnome.org)
  curl -s -H "PRIVATE-TOKEN: $TOKEN" \
    "https://gitlab.gnome.org/api/v4/projects/16763/merge_requests/829" \
  | jq -r '"\(.description|length) chars / \(.description|split("\n")|length) lines / draft=\(.draft) / sha=\(.sha[0:8])"'
  ```
  ① 描述是否仍是 **1315 字符 / 17 行**、`draft=true`；② `sha` 是否仍是 `c2d2bf38`；
  ③ `#125` 里是否已经有人写了「`## Current shape` / 两个问题」等价内容（有就不用搬）；
  ④ `updated_at` 是否仍是 `2026-11-28T09:42:08.756Z`。
- 验收 = 上面四条的**实际值**报回来；描述**一个字符都不改**。
- 决策留给你（本包不替你选）：保留 draft（则换 `rewrites/phoc-829.md` 的 956 字符 / 16 行版）
  或关闭并把两节讨论搬进 #125 评论。**这两条本包都不执行**，因为都属上游写操作。

### 步 3 — stevia!344（换描述，或先关）

- 去哪：https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344
- 两个分支，选一个（选前先发 `comment-before-edit.md` 的 stevia 段）：
  - **(a) 换描述**：同步骤 1 的点击路径 → `stevia-344-description.md` 第 3 行起 →
    验收 **803 字符 / 16 行 / 最长行 78 列**，末行 `Assisted-by:` 行（现状 1508 字符 / 19 行）。
  - **(b) 先关、后 issue**：这是审计的默认建议（我们 2026-11-30 已承诺「先问落点」）。
    关闭时 comment 里写一句「moving this to an issue to confirm placement first」，
    落点 issue 用第 5 步的模板思路（但目标是 stevia 或 p-m-s，不是 phosh）。
- 现状里已被删掉的东西（相对 1508 字符版）：首段 `Fixes #127.` 之后的历史叙述段
  （`First revision called pos_input_method_delete_surrounding_text()…`）、4 步复现清单里未验证的
  `v0.46.0` 断言、`---` 分隔线 + 段落式 AI 免责。

### 步 4 — gmobile!131（不动）

- 去哪：https://gitlab.gnome.org/World/Phosh/gmobile/-/merge_requests/131
- 只目视：描述 **376 字符 / 5 行**、无 `##` 分节、末行 `Assisted-by:`。**保持原样**。
  唯一可选加句（可不加）：把数据出处写成 ``from `dumpsys window` on the stock image of TB322FC``。

### 步 5 — p-m-s 新 issue

- 去哪：https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings → 左侧 **Issues** → **New issue**
- 怎么粘：`pms-issue.md` **第 5 行** → Title 框；**第 7 行到末尾** → Description 框 →
  「Create issue」。第 1–3 行是给你看的 HTML 注释，不要粘。
- 验收 = 正文 **28 行**（上限 36）、1448 字符、末行
  `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`
  （政策第 3 条：issue 也必须有 AI 披露；这里是 1 行 trailer，不是段落。）

## 3. 文件与长度（`wc -m -l patches-userland/upstream/polish-pack-20261130/*.md` 原样输出）

```
  157  6822 patches-userland/upstream/polish-pack-20261130/README.md
   40   989 patches-userland/upstream/polish-pack-20261130/comment-before-edit.md
   17   836 patches-userland/upstream/polish-pack-20261130/phosh-2005-description.md
   34  1740 patches-userland/upstream/polish-pack-20261130/pms-issue.md
   34  1723 patches-userland/upstream/polish-pack-20261130/polish-checklist.md
   18   899 patches-userland/upstream/polish-pack-20261130/stevia-344-description.md
  300 13009 total
```

`wc -m` 把末尾换行也计入，且 description 文件第 1 行是 HTML 注释，所以**真实粘贴长度**要单算：

| 文件 | 粘贴范围 | 字符 | 行 | 最长行 | 上限 |
|---|---|---|---|---|---|
| `phosh-2005-description.md` | 第 3 行起 | **741** | **15** | 78 | ≤1200 / ≤30 |
| `stevia-344-description.md` | 第 3 行起 | **803** | **16** | 78 | ≤1200 / ≤30 |
| `pms-issue.md` | 第 5 行 + 第 7 行起 | 1448 | **28** | 79 | ≤36 行 |
| `comment-before-edit.md` | 各代码块内 | 197 / 248 | 3 / 4 | — | ≤2 句 |

复算命令（改完贴之前再跑一次，三个数都记下来）：

```
for f in phosh-2005-description stevia-344-description; do
  p=patches-userland/upstream/polish-pack-20261130/$f.md
  echo "$f: $(tail -n +3 $p | wc -m) chars, $(tail -n +3 $p | awk 'END{print NR}') lines, wrap=$(tail -n +3 $p | awk '{print length}' | sort -n | tail -1)"
done
```

**本轮没有为了达标再删**：两份 description 草案（705 / 767 字符）本来就在 1200/30 限内，
本包只做两件事 —— ① 把末尾 trailer 换成政策要求的完整行
（`Assisted-by: pi coding agent (LLM)` → `… ; reviewed and edited by the author.`，+40 字符），
② 把相对现状删了什么写进上面的验收栏。更细的删除理由见 `mr-style-audit-20261130.md` §1。

## 4. 一页看完的边界

- **本包不含** phoc!829 的替换描述（在 `rewrites/phoc-829.md`，956 字符 / 16 行）——
  因为步 2 的默认动作是「不动」；要用时直接取那个文件。
- **本包不发任何东西**：五个对象的写操作全部由你手动完成。
- 政策五条里跟本包直接相关的只有第 1 条（`Assisted-by:` 进 commit 与描述）、第 2 条
  （你要能口述每处改动 → `polish-checklist.md` 第 9 条）、第 3 条（issue 也要披露、要砍啰嗦）。
