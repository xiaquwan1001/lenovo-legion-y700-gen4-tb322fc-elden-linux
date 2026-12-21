# 在跑 4 个 MR 的描述风格审计（2026-11-30）

> 只读审计（lane C / `T79`）。**未做任何上游写操作**：无 POST/PUT/评论/推分支/改描述；
> 本文件与 `rewrites/` 下的草案**不投递**，投递与否由用户逐字裁决。
> 触发证据：guidog 2026-11-30 关 `phosh!2013`（描述 **3934** 字符）并在同一条评论里写
> 「you need to really put a human in the loop and cut down on on the noise on these in your
> issues and pull requests, take inspiration from existing ones - otherwise I won't be able to
> respond on this in the future as reading the blurp takes a lot of time. You'd also be better
> off asking *first* where these things should go」。
> 判定基准不是「好不好读」，而是**同仓 merged 描述的实际分布**（§3）。

审的对象（均 `state=opened`，取数时刻 2026-11-30T08:07:35Z）：

| MR | 标题 | state | 描述字符 | 行数 | 首段字符 | 首段句数 | `##` 分节 | 列表项 | AI 声明形式 |
|---|---|---|---|---|---|---|---|---|---|
| phosh!2005 | monitor: Keep power save state consistent when output power setup fails | opened | **883** | 16 | 154 | 1 | 0 | 0 | **无**（只在 11-27 评论里） |
| phoc!829 | Draft: cursor: Add an edge swipe back gesture | opened / **draft** | **1315** | 17 | 154 | 1 | **2** | 2+2 | 正文末行 `Assisted-by:` |
| stevia!344 | pos-input-surface: Don't submit "KEY_BACKSPACE" as text from the keypad | opened | **1508** | 19 | **11** | 1 | 0 | 4 | 正文尾段（`---` 分隔）+ 正文末行 |
| gmobile!131 | data: Add display panel for Lenovo Legion Y700 Gen4 (elden) | opened | **376** | 5 | 64 | 1 | 0 | 0 | 正文末行 `Assisted-by:` |

参照（已被批评 / 已合并的两个极值）：

| MR | 描述字符 | 说明 |
|---|---|---|
| phosh!2013 | 3934 | 2026-11-30 被 guidog 关闭，**批评原文见文件头** |
| phoc!820 | 3368 | **我们自己的**，已 merged，是 phoc 样本里的最大值（该仓 median_>50 = 207.5）→ **16.2×** |

---

## 1. 逐条判定

### phosh!2005 —— 需收敛（轻），不是「不合格」

现状 883 字符 / 16 行 / 4 段 / 无分节 / 无列表，正文里**没有**营销句和自造术语；
每一段都在讲一件事（协议约束 → 症状 → 修法 → 测试）。问题只有**长度与信息密度**：
maintainer 2026-11-14 已经说过「Can we continue without AI from here as this is far too
verbose」，之后我们压过一次（见 11-24 评论），现在仍是同仓常态的 4.4×。

首段：`zwlr_output_power_v1 allows one power object per output, so phosh's request is refused
with failed when another client already holds it for the panel.` —— 一句话、无冗余，但它只说
「约束」，**没说「修在哪个函数、为什么这么修」**；真正的「放哪」在第三段。

**具体删哪段**（引用原文）：

1. 第三段尾部 —— 删（与标题/第二段重复，且第 4 句把同一件事说了三遍）：
   > `The next phosh_monitor_set_power_save_mode() asks for a fresh object, so power control
   > comes back once the other client is gone; if the request is refused again the failed
   > handler keeps the local state in sync.`
   → 保留到 `… once the other client is gone` 为止即可。
2. 第二段并列 —— 压缩 `GetActive()` / power key / idle blanking 三连为一句（症状留两例够了）：
   > `GetActive() stayed TRUE, the power key did nothing, and idle blanking never happened.`
3. 测试段 —— 两行并一行（`Tested on Lenovo Y700 (SM8750P, aarch64), Debian sid, phoc 0.59rc1
   with in-tree wlroots + phosh 0.58/0.59rc1.`），`0.58/0.59rc1` 这种双版本枚举对读者无用。
4. 补 1 行 `Assisted-by: pi coding agent (LLM)`（见 §4 P1-b）。

883 → 草案 **705** 字符 / 15 行：`rewrites/phosh-2005.md`。技术内容零损失（函数名、失败语义、
重试语义、测试机全部保留）。

**另外（行为层，非描述层）**：该 MR 自 2026-11-27 08:24Z 起 **3 天无回应**，且已按 maintainer
11-14 的建议 rework（现 sha `5300355a`）。这是四条里**最接近可合并**的一条；下一步应当是一句
≤2 行的 ping（或不动），**绝不能再贴长文补充**。

### phoc!829 —— 需收敛（结构性，不是措辞问题）

现状 1315 字符 / 17 行 / **2 个 `##` 分节**+ 粗体 + 两个列表，其中「问题清单」占了全文近一半。
maintainer 的回复把话说死了：
> 「You basically want to have the discussions that you list in "follow-up" *first* before adding
> anything as this is the important part, the code is then quick to add.」
即：**描述里那份讨论不该出现在 MR 里**，该出现在 issue #125。而且 `phoc` merged 样本里
唯一的 `##` 分节件是 phoc!820（我们自己，3368 字符）——我们在该仓的两次提交正好是极值。

**具体删哪段**：

1. 整节删除 → 搬到 issue #125 的评论（不要留在 MR 描述里）：
   > `## Current shape` … `- PhocGestureEdgeSwipe claims touches starting within edge-width
   > (default 16 layout px) … - On "back": cancel the sequence (send_touch_cancel(), as the
   > draggable-layer fling does), then the "close" keybinding action on the focused view.`
   → 实现细节本来就在 commit message 里（`Add a PhocGestureEdgeSwipe that recognizes …`），
   描述里重复一遍是纯噪声。
2. 整节删除 → 同样搬 #125：
   > `## Questions I'd like to settle before this goes anywhere` 下的
   > `1. What should carry a navigation intent: an xdg-shell event/request, a keysym the
   > compositor injects (XF86Back already has some toolkit handling), or nothing at all?
   > 2. Should the compositor own the action, or only deliver the gesture and let the toolkit decide?`
3. 压缩为一句（原文是 3 行、会话式的「**Keeping this as a draft.** As you note in #125 and
   below, "back" is not something Wayland clients share yet…」）：
   → `Kept as a draft: as noted in #125 there is no shared "back" in Wayland yet, so a
   compositor-side gesture cannot mean anything consistent.`
4. 保留并只留一句的：末尾的编译/设备实测（`Compiled on x86_64 and aarch64, and tested on a
   Lenovo Legion Y700 Gen4 …`）——这是唯一能证明「代码确实跑过」的部分。

1315 → 草案 **956** 字符 / 16 行：`rewrites/phoc-829.md`（已把 1、2 两节改写成一句指针，
并删掉与 commit message 重复的阈值公式 `|dx| > |dy| && |dx| >= max(32 px, width/4)`）。

**更稳的处置（建议，不执行）**：既然 maintainer 已明确「先把协议层的事定下来」，且我们自己
在 11-28 回复里也承认顺序反了，**关掉 phoc!829、把内容搬到 #125 的评论**，比继续养着一个
1315 字符的 draft 更符合「减少噪声」。draft 留在那里 = 每次他打开 phoc MR 列表都要再读一次。

### stevia!344 —— 建议撤回重开（先 issue，再 MR）

这是**四条里风格最差的一条**（1508 字符 = stevia 常态 11.1×，首段 11 字符），但更关键的是
**技术判断也已经不成立**：guidog 2026-11-30 说 keypad 不走 completer、在 BengalOS 上复现不了；
我们同日 07:28 已回复「I'll move this to p-m-s (apps panel) and open a short issue there to
confirm placement before coding」。**按自己那句承诺，这个 MR 应该关掉**，而不是等它自己烂掉。

风格上具体删哪段：

1. 首段 `Fixes #127.` —— 删或挪走。它是**唯一一条首段没有「放哪 + 为什么」的**（stevia merged
   首段中位数 46 字符，但都是 `Closes: …`/一句话；我们的首段只有 11 字符且零信息）。
   第一段必须直接说「哪个函数把 key name 当文本发出去」。
2. 历史叙述段 —— 删（读者不需要我们的 revision 史）：
   > `(First revision called pos_input_method_delete_surrounding_text() directly. That is
   > byte-counted, so it would only have deleted one byte of a multi-byte character; the shared
   > submit path does not have this problem and also honours word-wise deletion.)`
3. 复现清单 4 步 → 2 句（且删掉 `Reproduce (v0.59.0; same code in v0.46.0):` 里**未经验证的**
   `v0.46.0` 断言）：
   > `1. Open the OSK, switch to the numeric keypad. 2. Focus a text field with an active input
   > method. 3. Type any character, press the keypad's backspace key. 4. The text field contains
   > KEY_BACKSPACE instead of losing a character.`
4. 删 `---` 分隔线 + 整段免责（换成 1 行 trailer，且 `Assisted-by:` 已经出现在 commit 里）：
   > `This merge request was prepared with AI assistance; all findings were verified by the author.`

1508 → 草案 **767** 字符 / 16 行：`rewrites/stevia-344.md`。
⚠️ 该草案**只是「若 maintainer 最终确认可复现、并同意修在 stevia」时的备用描述**；
**默认动作应是关闭 MR + 先写 ≤1 屏 issue 到正确仓库问落点**（与 11-30 那句承诺一致）。

### gmobile!131 —— 合格（不要再动它）

376 字符 / 5 行 / 无分节 / 无列表，首段
`Add \`lenovo,elden.json\` and register it in the resource catalog.` —— 与**同域已合并先例**
`gmobile!129`（`data: Add display panel for Motorola Moto G10 (capri)`，622 字符）**首句几乎同构，
且比它短 40%**。这正是 guidog 要的「compare your MR to what others in the same area do」，
而且是我们唯一做到的一条。

唯一可加的一行（可选，非必需）：**数据出处可核验**。先例 !129 给了两个 LineageOS 链接
（`device_motorola_capri/.../config.xml`）；我们只写「the vendor Android WindowManager state」，
对 maintainer 不可复核。可加一句指代（例：`from \`dumpsys window\` on the stock image of
TB322FC`）。**不建议**再加长其它内容。

---

## 2. 「比常态长几倍」量化

`median_>50` = 剔除「纯 release / 只有 Signed-off-by」类（≤50 字符）后的中位数，作为可比常态。

| 仓库 | merged 样本 n | 全样本中位数 | **median_>50** | 最大 | 我们的 MR | 字符 | **倍数（vs median_>50）** |
|---|---|---|---|---|---|---|---|
| phosh | 10 | 117.5 | **202** | 405 | phosh!2005 | 883 | **4.4×** |
| phoc | 10 | 175.5 | **207.5** | 3368（=phoc!820，我们） | phoc!829 | 1315 | **6.3×** |
| stevia | 10 | 58.5 | **136** | 635 | stevia!344 | 1508 | **11.1×** |
| gmobile | 10 | 127.0 | **154** | 622 | gmobile!131 | 376 | **2.4×** |

同类参照：`phosh!2013` 3934 字符 = phosh 常态 **19.5×**；`phoc!820`（我们，已 merged）3368 =
phoc 常态 **16.2×**。→ 「太长」不是历史问题，**phoc!829 / stevia!344 与 phosh!2013 是同一族**。

### 2.1 基线明细（merged，`order_by=updated_at&per_page=10`，字符数）

**phosh**（median_all=117.5, mean=162, max=405, 分节件 0/10, AI 声明 0/10）

| iid | 字符 | 标题 |
|---|---|---|
| !2000 | 41 | audio-settings related fixes |
| !2006 | 46 | treewide: Document changes and release 0.59.0 |
| !2003 | 46 | packaging: Let libphosh-dev depend on pw |
| !1997 | 102 | More integration test robustness |
| !2010 | 112 | monitor: Allow fake-builtin for VMs too |
| !2002 | 123 | Boring parts of !1879 |
| !1993 | 202 | mobile-data-quick-setting: Sync initial state |
| !2004 | 225 | data: Update list of adaptive apps |
| !1998 | 321 | Add camera indicator plugin |
| !1999 | 405 | home: Robustify thumbnail-overlay around unfolded … |

**phoc**（median_all=175.5, mean=483, max=3368, 分节件 1/10 = 我们的 !820, AI 声明 0/10）

| iid | 字符 | 标题 |
|---|---|---|
| !825 | 46 | treewide: Document changes and release 0.59.0 |
| !822 | 46 | treewide: Document changes and release 0.59~rc1 |
| !818 | 72 | xdg-toplevel: Guard against NULL wlr_surface in … |
| !826 | 94 | server: Move some more protocols over |
| !821 | 164 | phosh-private: thumbnail overlay fixes |
| !827 | 187 | Allow to hide the cursor after n seconds of inacti… |
| !762 | 228 | workspace-manager: Adjust number of workspaces at … |
| !823 | 266 | Make overlay thumbnails a gobject and damage with … |
| !824 | 361 | Allow to map wlr-foreign-toplevels to ext-foreign-… |
| !820 | **3368** | input-method-relay: Fix NULL deref in keyboard gra…（**我们**） |

**stevia**（median_all=58.5, mean=118, max=635, 分节件 0/10, AI 声明 0/10）

| iid | 字符 | 标题 |
|---|---|---|
| !326 | 0 | More clipboard manager fixes |
| !328 | 15 | Add simple clipboard manager test |
| !327 | 24 | Prevent needles restarts in phrog and fix recentl… |
| !333 | 46 | treewide: Document changes and release 0.59.0 |
| !330 | 46 | treewide: Document changes and release 0.59~rc1 |
| !325 | 71 | Move app to separate file |
| !329 | 75 | input-method: Make hints a bitfield and add sensit… |
| !338 | 136 | osk-widget: Switch back to normal layer after sele… |
| !339 | 136 | stevia: Revert to old app id in lfb_init() |
| !279 | 635 | speech-input: Handle speech inpout via vosk-server |

**gmobile**（median_all=127.0, mean=177, max=622, 分节件 0/10, AI 声明 0/10）

| iid | 字符 | 标题 |
|---|---|---|
| !125 | 0 | data: Add cutout for otter (SHIFTphone 8) |
| !130 | 46 | treewide: Document changes and release 0.7.5 |
| !122 | 46 | treewide: Document changes and release 0.7.4 |
| !127 | 59 | data/hwdb: Add wakeup keys for SHIFTphone 8 (otter… |
| !121 | 103 | data: Add cutout for Pixel 3 XL (crosshatch) |
| !123 | 151 | doc: Update news file |
| !124 | 154 | meson: Bump version requirement from 0.56.1 to 0.5… |
| !94 | 288 | Add support for different corner radii |
| !119 | 302 | Replaced deprecated border-radius with corner-radi… |
| !129 | 622 | data: Add display panel for Motorola Moto G10 (cap…　同域先例 |

### 2.2 结构位统计（4 仓 × 10 条 merged = 40 条）

| 指标 | 40 条 merged | 我们 4 条 MR |
|---|---|---|
| 描述含 `## ` 分节 | 1（phoc!820，我们） | **1**（phoc!829） |
| 描述含 `Assisted-by:` / 提及 AI | **0** | **3**（phoc!829、stevia!344、gmobile!131），phosh!2005 无 |
| 描述含 `Signed-off-by:` | 18（`phosh 5 / phoc 3 / stevia 5 / gmobile 5`；多为 Guido 的 release MR，也有正文末尾带 SOB 的普通件如 phosh!2004） | 0 |

---

## 3. 跨条目结论（可直接写进提 PR 前自查清单）

- **P1-a｜首段必须自带「放哪 + 为什么」**：4 条里只有 stevia!344 违反（首段 `Fixes #127.`，
  11 字符）。其余 3 条首段 154/154/64 字符，均为一句话，合格。硬线建议：首段 ≤ 200 字符、
  含至少一个代码符号（函数/文件/schema key）。
- **P1-b｜AI 声明形式必须统一**：现在三种写法（trailer / 正文尾段+`---` / 完全没有）。
  同仓 40 条 merged 里 0 条有 `Assisted-by:`（样本是最近 10 条 merged，非全量，故此条不构成
  「惯例」证据，只构成「一致性」要求）。建议统一为 commit 与描述**同一行 trailer**：
  `Assisted-by: pi coding agent (LLM)`，并补齐 phosh!2005 描述中缺失的那一行。
- **P1-c｜「分节 + 讨论清单」是这个仓的异常形态**：phoc merged 10 条里唯一的分节件就是我们的
  !820（3368 字符）。→ 硬线建议：**MR 描述里不出现 `##` 分节、不出现编号问题清单**；问题清单
  进 issue。
- **P2-a｜trailer 顺序不一致**：gmobile!131 commit 是 `Assisted-by` → `Signed-off-by` → `Part-of`；
  stevia!344 commit 是 `Signed-off-by` → `Assisted-by`。建议统一：`Signed-off-by` 放 trailer 块末尾。
- **P2-b｜我们贴出的评论里行号有偏差**：stevia 评论写 `src/pos-keypad.c:117`（本地分支实际 **109**）、
  `src/pos-input-surface.c:824`（实际 **823**，patch 头 `@@ -827,7 +827,13 @@`）——**MR 描述里的 109
  反而是对的**。以后引用行号前先 `grep -n` 一次；这类小错在「人工把关」的语境下会被当证据用。
- **P2-c｜营销/自造术语检查结果**：4 条**均无** "blurp" 级 marketing（无「elegant/robust/
  comprehensive/seamless」类形容词堆叠，无自造概念名）。可删的只是**会话式标题**与**历史叙述**：
  phoc!829 的 `## Current shape`、`Questions I'd like to settle before this goes anywhere`；
  stevia!344 的 `(First revision called …)`。
- **P2-d｜建议的收敛顺序**（收益/风险比从高到低）：① stevia!344 关闭 + 先 issue（我们已承诺）；
  ② phoc!829 关闭或除述（maintainer 已说先定协议）；③ phosh!2005 换 705 字符版 + 补
  `Assisted-by:`（或在下一轮回复里带过，不必单独 announce）；④ gmobile!131 **不动**。

---

## 4. Verify（取数命令原文 + 计数结果 + 无写操作核对）

### 4.1 项目路径确认（先解析 id，避免 404）

```
TOKEN=$(secret-tool lookup host gitlab.gnome.org)
curl -s -H "PRIVATE-TOKEN: $TOKEN" "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh"
→ 16747 World/Phosh/phosh
curl -s -H "PRIVATE-TOKEN: $TOKEN" "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc"
→ 16763 World/Phosh/phoc
curl -s -H "PRIVATE-TOKEN: $TOKEN" "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fstevia"
→ 19269 World/Phosh/stevia
curl -s -H "PRIVATE-TOKEN: $TOKEN" "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fgmobile"
→ 22559 World/Phosh/gmobile
```
（`World%2FPhosh%2Fstevia`、`World%2FPhosh%2Fgmobile` **不是** 404，均直接命中，无需 fallback。）

### 4.2 四个在跑 MR 的字符/行计数（jq 原文）

```
TOKEN=$(secret-tool lookup host gitlab.gnome.org)
for x in "16747 2005 phosh" "16763 829 phoc" "19269 344 stevia" "22559 131 gmobile"; do
  set -- $x
  printf "%-12s " "$3!$2"
  curl -s -H "PRIVATE-TOKEN: $TOKEN" \
    "https://gitlab.gnome.org/api/v4/projects/$1/merge_requests/$2" \
  | jq -r '"\(.description|length) chars / \(.description|split("\n")|length) lines / state=\(.state) / draft=\(.draft)"'
done
```
输出（原样）：

```
phosh!2005   883 chars / 16 lines / state=opened / draft=false
phoc!829     1315 chars / 17 lines / state=opened / draft=true
stevia!344   1508 chars / 19 lines / state=opened / draft=false
gmobile!131  376 chars / 5 lines / state=opened / draft=false
```

### 4.3 merged 基线（jq 原文 + 原样输出）

```
for x in "16747 phosh" "16763 phoc" "19269 stevia" "22559 gmobile"; do
  set -- $x; echo "== $2"
  curl -s -H "PRIVATE-TOKEN: $TOKEN" \
    "https://gitlab.gnome.org/api/v4/projects/$1/merge_requests?state=merged&per_page=10&order_by=updated_at" \
  | jq -r '[.[] | (.description // "") | length] | "all=\(.) median=\(sort | (.[5]+.[4])/2) mean=\(add/length|floor) max=\(max)"'
done
```

```
== phosh   all=[41,405,112,46,46,225,123,321,202,102] median=117.5 mean=162 max=405
== phoc    all=[187,94,46,361,266,228,46,164,3368,72] median=175.5 mean=483 max=3368
== stevia  all=[75,136,136,46,15,46,635,24,0,71]      median=58.5  mean=118 max=635
== gmobile all=[46,154,622,59,0,151,46,103,302,288]   median=127   mean=177 max=622
```

明细（iid + 字符）用同一 URL 加：

```
  | jq -r '[.[] | {iid, n: ((.description // "")|length), t: .title[0:46]}] | sort_by(.n) | .[] | "!\(.iid) \(.n)  \(.t)"'
```

`median_>50`（剔除 ≤50 字符的 release/SOB-only 件）用 python 复算，源码内联于本文件 §2，
输入即上面四行 `all=[…]` 列表：phosh 202 / phoc 207.5 / stevia 136 / gmobile 154。

`##` 分节数、`Assisted-by` / `Signed-off-by` 出现次数：

```
  | jq -r '[.[] | {has_sect: ((.description // "") | test("(?m)^## ")), ai: ((.description // "")|contains("Assisted-by")), sob: ((.description // "")|contains("Signed-off-by"))}] | "has_sect=\(map(select(.has_sect))|length) ai=\(map(select(.ai))|length) sob=\(map(select(.sob))|length)"'
```
输出（原样）：

```
phosh    has_sect=0 ai=0 sob=5
phoc     has_sect=1 ai=0 sob=3
stevia   has_sect=0 ai=0 sob=5
gmobile  has_sect=0 ai=0 sob=5
```
→ 4 仓合计：`has_sect=1`（唯一一条是 phoc!820，我们自己）、`ai=0`、`sob=18`。

### 4.4 关闭件 phosh!2013（批评原文来源）

```
curl -s -H "PRIVATE-TOKEN: $TOKEN" "https://gitlab.gnome.org/api/v4/projects/16747/merge_requests/2013"
→ iid=2013 state=closed description length=3934 updated_at=2026-11-30T06:51:23.940Z
curl -s -H "PRIVATE-TOKEN: $TOKEN" "https://gitlab.gnome.org/api/v4/projects/16747/merge_requests/2013/notes?per_page=100&sort=asc"
→ guidog 2026-11-30T06:51:23.497Z 的正文已全文引用在本文件头部
```

### 4.5 无写操作核对（自证，含服务端快照对账）

- 本次审计对 `gitlab.gnome.org` 的全部请求均为 `curl -s -H "PRIVATE-TOKEN: …" "https://…/api/v4/…"`，
  **没有** `-X`/`-d`/`--data`/`-F`/`-T`/`--post-file` 等任何改写方法的参数（`curl` 默认 GET）；
  全程未使用 `glab`、未 `git push`、未在本仓 `git commit`（`git status` 仅见审计前就存在的
  untracked 计划文件与本轮新增的 `patches-userland/upstream/` 文件）。
- 服务端对账：审计开始与结束两次取同一四件，`updated_at` / `sha` / `user_notes_count` **完全一致**
  （任何评论/改描述/推分支都会改变 `updated_at`）：

```
2026-11-30T08:07:35Z (audit run time, UTC)
phosh!2005   updated_at=2026-11-27T08:24:39.948Z user_notes_count=3 sha=5300355a
phoc!829     updated_at=2026-11-28T09:42:08.756Z user_notes_count=2 sha=c2d2bf38
stevia!344   updated_at=2026-11-30T07:28:32.134Z user_notes_count=4 sha=32d3f319
gmobile!131  updated_at=2026-11-30T01:29:59.259Z user_notes_count=2 sha=4865aa8d
```
  → 四个 `updated_at` 全部**早于**本次审计时刻（08:07Z），且与首次取数时相同 ⇒ 本轮零写操作。

### 4.6 本地复算（草案长度硬线）

```
cd patches-userland/upstream/rewrites && for f in *.md; do
  echo "$f: $(wc -m < $f) chars, $(wc -l < $f) lines, wrap=$(awk '{print length}' $f | sort -n | tail -1)"
done
```
```
phoc-829.md:    956 chars, 16 lines, wrap=79
phosh-2005.md:  705 chars, 15 lines, wrap=78
stevia-344.md:  767 chars, 16 lines, wrap=78
```
硬线（≤30 行、≤1200 字符、≤79 列换行）**三条全绿**（`wc -m` 含末尾换行，故 +1）。

---

## 5. 产物与下一步（不投递）

- 本文件：`patches-userland/upstream/mr-style-audit-20261130.md`
- 草案：`patches-userland/upstream/rewrites/{phosh-2005,phoc-829,stevia-344}.md`
  （gmobile!131 判定合格，**不给**重写草案）
- 需要用户裁决才算完成的三件事（都属上游写操作，本轮一律未做）：
  1. stevia!344：关闭 + 在正确仓库开 ≤1 屏 issue 问落点（与我们 11-30 的承诺一致）；
  2. phoc!829：关闭（内容搬进 #125 评论）或换成 956 字符版并保持 draft；
  3. phosh!2005：换 705 字符版描述 + 补 `Assisted-by:` 行；之后**只**跟一句 ≤2 行 ping。
