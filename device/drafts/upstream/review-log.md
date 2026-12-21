# 上游评审回复归档（四分类）

> **投前硬门（政策级，2026-11-30）**：`Assisted-by: pi coding agent (LLM)` 必须出现在 **commit 尾 + MR 描述末**；
> 人工须能完全解释每处改动；**禁 AI 生成媒体**（图/视频/音频）。政策原文 = `phosh#1353` →
> `codeberg.org/Phosh/phosh-dev-site/pulls/15`；逐字要点 = `archive/20261219-reports-old/upstream-issues-mining-20261130.md` §0。
>
> 用途：把每次维护者的纠正变成下次投前的自查项（技能 `.pi/skills/upstream-pr-etiquette/SKILL.md` §5）。
> 四分类：`归属` / `复用` / `过长` / `缺证据`（另设 `流程` 记 DCO/commit message 类）。
> 追加规则：每次回帖后 1 行；原话只截关键句（逐字，不改写）；指向证据文件。

## 生成口径（T79 ② 历史回帖逐条归档，2026-11-30T14:3xZ UTC）

| 项 | 值 |
|---|---|
| 生成时间 | `2026-11-30T14:31Z`（API 只读 GET，无任何上游写操作） |
| 账号 | `xuqianhui1001`（GNOME GitLab user id `176517`） |
| 盘面范围 | `World/Phosh/{phosh,phoc,phosh-mobile-settings,stevia,gmobile}` × `merge_requests`+`issues`，`author_username` + `state=all`；另对全仓 `updated_after=2026-09-01` 的 MR/issue 全扫一遍 note，确认无遗漏对象 |
| fd.o | `gitlab.freedesktop.org` `wayland%2Fwayland-protocols`：**我方 authored MR 0 / issue 0，note 0**（HTTP 200，非 401/403） |
| 入账判据 | 对象上存在**我方 authored 非系统 note**（`system=false` 且非 `changed the description`/`added N commit`/`mentioned in` 等事件型） |
| 实际入账 | **9 个对象 / 12 条我方正文 note**（另 3 个我方 authored 对象无我方 note：`phoc!820`、`phosh!2013`、`p-m-s#143`） |
| 分类 | 沿用 `scripts/upstream-context-mining.py` 的 `CATEGORIES` 正则表（10 类），**按命中对象数**计；逐条人工复核 |
| 数字/频次报告 | `archive/20261219-reports-old/t79-reply-archive-20261201.md` |

```bash
# 复算（token 从 secret-tool 取，不落盘、不进输出）
TOKEN=$(secret-tool lookup host gitlab.gnome.org)
API=https://gitlab.gnome.org/api/v4 ; P=127.0.0.1:7890
for proj in World/Phosh/phosh World/Phosh/phoc World/Phosh/phosh-mobile-settings \
            World/Phosh/stevia World/Phosh/gmobile; do
  enc=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1],safe=''))" "$proj")
  for ep in merge_requests issues; do
    curl -s --proxy http://$P -H "PRIVATE-TOKEN: $TOKEN" \
      "$API/projects/$enc/$ep?author_username=xuqianhui1001&state=all&per_page=100" \
      | jq -r '.[] | "\(.iid)\t\(.web_url)"'
  done
done
# 单对象的全部 note（含我方）：把上面 iid 代入（mr 用 merge_requests，issue 用 issues）
curl -s --proxy http://$P -H "PRIVATE-TOKEN: $TOKEN" \
  "$API/projects/World%2FPhosh%2Fstevia/merge_requests/344/notes?sort=asc&per_page=100" \
  | jq -r '.[] | "\(.created_at)\t\(.author.username)\t\(.system)\t\(.body|length)"'
```

---

## A. 历史 5 条（2026-11-30 建表时入账，逐字保留）

| 日期 | MR/issue | 类别 | 维护者原话（截取） | 我们改了什么 |
|---|---|---|---|---|
| 2026-10-18 | `phoc!820` | 过长 + 流程 | 「please make this **less verbose (is it AI created?)** … **continue without AI** … don't want to talk to AI」 | 维护者代改：删 AI boilerplate、加测试、重写 commit message（MR 已 merged） |
| 2026-11-14 | `phosh!2005` | 过长 | 「Can we continue **without AI** from here as this is **far too verbose**」 | 11-24 rework 到 883 字符；仍为同仓常态 4.7×（待收敛，草案 `rewrites/phosh-2005.md`） |
| 2026-11-28 | `phoc!829` | 归属 | 「there is **no concept of "back" in Linux**. You need to establish that on a **Wayland protocol level/toolkits first**」 | MR 转 Draft，描述压到 1315；另发 wayland-devel（`out/mail-20261128/navigation-intent-01.txt`） |
| 2026-11-29 | `stevia!344` | 归属 | 「the bug is elsewhere though … the question is **how do you get into this situation**?」 | 补复现路径（`pos-keypad.c:117`），仍未说服维护者；待按 p-m-s 路线重估 |
| 2026-11-30 | `phosh!2013` | 归属 + 过长 + 人工 | 「**niche feature for distros** … could be in **p-m-s** in an apps panel … **put a human in the loop** and **cut down on the noise** … **asking *first***」 | MR closed；功能按 p-m-s 重估（`patches-userland/phosh-appmenu-20261130/pms-placement.md`）；流程整改 = T79 |

## B. 逐条回帖归档（本轮现取 API 补齐，按时间升序；一 note 一行）

> 「我方 note」列 = `UTC 时间 / 归一后字符数 / 要点`；「维护者后续」= 该 note **之后**的维护者（非我方、非 bot）正文，无则记「无回复」。
> 结论分类：**接受** / **被质疑后改正** / **被否** / **仍开放**。

| # | 日期（UTC） | MR/issue | 类别 | 我方 note（时间 / 字符 / 要点） | 维护者后续原话（逐字截取） | 结论 |
|---|---|---|---|---|---|---|
| 1 | 2026-11-24 | [`phosh!2005`](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005) | 过长 + 人工 | 06:43 / **319** / 「Reworked as suggested: failed handler 置 mode=on 并丢对象，`monitor.h` 改动删掉，commit msg 与描述都缩短」 | **无回复**（此后至今无维护者正文） | 仍开放 |
| 2 | 2026-11-27 | `phosh!2005` | 过长 + 人工 | 08:24 / **1143** / AI 披露段 + 逐点回应「你的建议已落在 5300355a」 | **无回复** | 仍开放（我方最长 note 之一，1.5× 归档中位 745） |
| 3 | 2026-11-30 | `phosh!2005` | — | 11:57 / **92** / 「Reworked as suggested last time and trimmed the description. Anything else you want changed?」 | **无回复** | 仍开放 |
| 4 | 2026-11-28 | [`phoc!829`](https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/829) | 归属 + 流程 + 人工 | 09:42 / **812** / 「Fair… 这条确为 LLM 起草；已加 `Assisted-by:`、描述砍短、转 Draft；手势现在无意义」 | 无（批评在 08:43，之后维护者未再发声） | 仍开放（Draft） |
| 5 | 2026-11-28 | [`phoc#125`](https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125) | 归属 | 01:55 / **2015** / 用户态绕过实测数据（lisgd + uinput `KEY_BACK`、1904×3040 触摸屏） | 08:50 「The issue here is **not the phoc code but the toolkit / protocol integration**. See my comment in !829」 | 仍开放（issue 自 2020-04） |
| 6 | 2026-11-28 | `phoc#125` | 归属 | 09:42 / **432** / 「Agreed — 转 draft，先到协议/工具链层问；phoc 里做只能关视图，正是错的」 | **无回复** | 仍开放 |
| 7 | 2026-11-28 | [`gmobile!131`](https://gitlab.gnome.org/World/Phosh/gmobile/-/merge_requests/131) | 过长 + 流程 + 人工 | 09:40 / **679** / 承认 LLM 起草，commit msg/描述按同域 display-panel 条目重写 + `Assisted-by:` | **无回复**（08:47 的要求已满足，未见反对） | 仍开放（唯一长度合格件 376/5 行） |
| 8 | 2026-11-29 | [`stevia!344`](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344) | 缺证据（+ 归属/根因） | 09:02 / **2442** / 「复现发生在 input method 激活时」+ 逐行路径（`pos-keypad.c:117`、`select_layout_by_im_purpose()`） | 11-30 07:13 「**That doesn't matter here** as the keypad doesn't run through the completer. **I can't reproduce this** with stevia's `entry.py` in the numeric input field … on BengalOS」 | 被质疑（证据不成立） |
| 9 | 2026-11-30 | `stevia!344` | 归属 | 07:28 / **860** / 让步：「I'll move this to p-m-s … 先问组件再写码，并保持简短」（引用了维护者原话） | 无（维护者在该 note 后未再回 MR） | 被质疑后改正 |
| 10 | 2026-11-30 | `stevia!344` | 流程 | 12:06 / **50** / 「moving this to an issue to confirm placement first」 | **无回复** | 被质疑后改正 |
| 11 | 2026-11-30 | `stevia!344` | 流程 | 13:24 / **146** / 自关：「Closing this in favour of stevia#127, which already tracks the same bug」 | 无（MR 已 closed） | 被否（自关收口） |
| 12 | 2026-11-30 | [`stevia#127`](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/127) | 缺证据 | 13:24 / **831** / 「let me ask the placement question here… 现象描述 + 代码路径」 | 13:51 「**Idk** since I'm still unclear why you end up in this situation but **lead us down the completely wrong path** … by claiming it happens always so **please be more careful and check yourself** … trace the Wayland messages … build a **minimal** test client」 | 被否（证据链被指不实） |
| 14 | 2026-12-01 | [`phosh!2005`](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005) | 复用 + 断言 | 10:09 / **~900** / 「Reworked, thanks.」+ 逐条 4 点（helper 抽取 / 该分支是 libwayland 建 proxy 失败的兜底不是「别家占用」/ 两处注释改成假设语气）+ 下一条 commit `d08d1247` | 待回 | 已回（note `2952911`；提交 `d08d1247` 已 push 到分支 `monitor-power-mode-unavailable`，描述补 addendum） | CI：`1156439` `failed`（`commit-log-check` 缺 `Signed-off-by` + `check-style` 两处 uncrustify）⇒ `1bf5c18a` 补 DCO 尾注并逐字照抄 CI 的 style hunk ⇒ `1156935` `success`（`archive/20261219-reports-old/phosh-pipeline-1156439-20261202.md`） |
| 15 | 2026-12-02 | [`phosh#1329`](https://gitlab.gnome.org/World/Phosh/phosh/issues/1329) | 归属（先问落点） | 03:38Z / **~700** / 问「可见的『收起键盘』入口该落在 stevia 布局键 / phosh shell 侧 / 其它」；附我方事实（foot 不建 text-input ⇒ 无 deactivate；手势在本机可用但不可发现） | 待回 | note `2953658`（正文含 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`） |
| 16 | 2026-12-17 | [`phosh!2005`](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005) | 精简 / 代码质量 | 12:22 / **267** / 「Reworked as suggested: ... Pushed as 936d952.」（回答 guidog 12-17 的 7 条 inline：helper 改名+统一写入点 / 返回值 gboolean / 压注释 / 还原无关缩进） | 待回（本轮评审 `2968995–2969003`，其后仅我方 note `2969051`，7 条讨论已 resolve） | 已回（push `936d952`；pipeline `1167440` running） |
| 13 | 2026-11-30 | [`stevia#127`](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/127) | 缺证据 + 流程 | 15:04 / **~300** / 承认「happens always」段是错的并致歉，重述实际复现路径 | **无回复**（issue 仍 opened，3 条我方/维护者正文 note） | 被否后改正（维护者要求的「Wayland trace + 最小复现客户端」尚未交） |

### B.2 待回台账（维护者已发声、我方未回；2026-12-01 核查新增）

| 对象 | 维护者 | 时间（UTC） | 条数 | 要什么 |
|---|---|---|---|---|
| [`phosh!2005`](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005) | `guidog` | 2026-11-30T21:13:40–47Z | **4 条代码级 inline** | ① `constructed` 与本处重复 ⇒ 抽公共函数；② 该分支怎么到达（能否被别的 client 占用时进入）；③ 「你不知道这一点」⇒ 改成假设语气；④ 注释「`on` 不一定成立」有误导 |

### B.1 我方 authored 但无我方 note 的对象（不入 B 表，仅登记）

| 对象 | 状态 | 事实 |
|---|---|---|
| [`phoc!820`](https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/820) | merged 2026-10-31 | 我方 0 条正文 note；维护者代改（v2/v2.1 → 「All quiet, merging.」） |
| [`phosh!2013`](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2013) | closed 2026-11-30 | 我方 0 条正文 note；guidog 单条批评后直接关 |
| [`p-m-s#143`](https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/143) | opened | 我方 0 条正文 note（仅 1428 字符描述，已按 `Assisted-by:` 政策写好）；尚未有人回复 |

## C. 频次（维护者口径，按命中对象数；含 A 表两对象 = 11 对象全集）

| 类别 | 命中对象 | 对象 |
|---|---|---|
| **人工把关 / 先问后写 / AI 腔** | **5** | `phoc!820` `phosh!2005` `phoc!829` `gmobile!131` `phosh!2013` |
| **过长 / 噪声** | **4** | `phoc!820` `phosh!2005` `gmobile!131` `phosh!2013` |
| **归属 / 层级** | **3** | `phoc!829` `phoc#125` `phosh!2013` |
| 提交信息规范（DCO/`Fixes:`/style） | 3 | `phoc!820` `phoc!829` `gmobile!131` |
| 缺证据（复现/最小例） | 2 | `stevia!344` `stevia#127` |
| 复用现有框架 / 测试 / 命名一致 | 各 1 | 均 `phoc!820` |
| 动机先行 / 别加 workaround | 0 | — |

> 与 `archive/20261219-reports-old/upstream-context-mining-20261130.md` §0.2（全仓第三方样本）对照：全仓榜首是「归属/层级 17」，
> **我方自己的榜首是「人工把关/AI 腔 5」+「过长 4」** —— 即我们被点名的问题集中在**呈现方式**，不是技术判断。
> 正则误判诚实记录：`stevia!344` 被正则归到 `evidence`（命中 "reproduce"），人工复核应记 **归属/根因错位**（「the bug is elsewhere」）。

## 统计口径
- 全量证据与频次：`archive/20261219-reports-old/upstream-context-mining-20261130.md`
- 本轮逐条归档数字结论与建议：`archive/20261219-reports-old/t79-reply-archive-20261201.md`
- 分类脚本：`scripts/upstream-context-mining.py`（`--self-notes <iid>` 可回放单 MR 全部维护者原话）

## 回帖逐条归档（追加，最新在下）

| 日期 | MR | 类别 | 维护者原话片段 | 我们改了什么 |
|---|---|---|---|---|
| 2026-12-20 | `phosh!2005` | 流程（approved MR 纪律） | "Please don't change approved MRs, especially not without noting what you did, as this just makes them drop back to the queue as they need a new review round." | 回帖说明：rebase 到 main（无冲突、range-diff 两枚 `=`），仅去 commit message 一行；承诺不再未说明改动（note `2972021`） |
| 2026-12-20 | `stevia#131` | 归属/范围（route） | "The pipe completer is for experimentation only. … everything else would need a more complete protocol, see e.g. #57" | 接受口径（回帖 note `2972063`）；不投 pipe 草稿补丁；issue 由 guidog 自关 |
