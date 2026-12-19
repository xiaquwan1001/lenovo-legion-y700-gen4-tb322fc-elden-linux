# stevia 两件起草（第六十五轮 lane c）—— #57 评论稿 + layout/0006 投前自检

> 2026-12-08 ｜ lane c（纯主机侧：**零投递、零评论、零 MR、零 commit**）
> 基线树 = `build/sync-stevia-20261129`（v0.59.0 tag `v0.59.0` + 本仓 7 件；另 `git fetch origin main` → **`22f8c670`**，2026-12-08 现查）
> 上游取证 = GitLab REST（`gitlab.gnome.org/api/v4`，经 `127.0.0.1:7890`）+ 仓内 `scripts/upstream-context-mining.py --find`
> 写入白名单 = 本文件 + `patches-userland/stevia-059-20261129/r65-issue57-comment.md` + 该目录 README §7 增补

## §0 一行结论

**#57 = 评论稿（不出补丁：协议形状属上游设计决定，草案 U3 只是设计稿）；layout/0006 = 不投（查重硬门发现 #127 已 closed、其 keypad 修点已被我们自己的 !348 删除，main 上 `0006` 第 2 段已无法 apply）——两件都不投递，#57 评论稿可直投（过润色）。**

---

## §1 查重记录（技能 `upstream-pr-etiquette` §1.6 / PITFALLS #802：`state=all` + 不限时间 + 同义词 ≥3 组 + issue/MR 双面 + 邻近仓）

### 1.1 命令（原样）

```bash
scripts/upstream-context-mining.py --project World/Phosh/stevia \
  --find "completer,pipe,loadable module,dbus completer,surrounding text"     # 命中 56 件
scripts/upstream-context-mining.py --project World/Phosh/stevia \
  --find "backspace,delete surrounding text,virtual keyboard key"             # 命中 22 件
scripts/upstream-context-mining.py --project World/Phosh/phosh \
  --find "completer,dbus completer,osk completer"                             # 13 命中，「completer」全是 incomplete 子串噪声，**无同题件**
```

### 1.2 结论表（件 = 影响裁定的那几条；URL 全列）

| 件 | 状态 / 日期 | 与我们的关系 | 结论 |
|---|---|---|---|
| [#57 Add a "DBus" completer](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/57) | **open**，2025-05-02 开，最后活动 2025-12-16，label `helpwanted`；正文已写明「In contrast to `pipe` we could support surrounding text」 | **同题承接件**（没有它才该开新 issue） | **不开新件**；去 #57 增量发言（= 本 lane 评论稿） |
| [#28 Make completers loadable modules](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/28) | open，2024-01-07，`completion` | 同族但目标不同（.so 插件化） | 不碰；评论里不提，免跑题 |
| [#29 Allow to query available completers](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/29) | open，2024-01-07 | 同族（UI 选择面） | 同上 |
| [#32 Allow to chain completers](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/32) | open，2024-01-18 | 同族 | 同上 |
| [#108 Support for Chinese word completion](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/108) | open，2026-04-30 | **同一缺口的用户可见症状**（字级而非词级） | 评论里引用它作为「为什么需要」 |
| [#109 Allow expanding the completion list for chinese](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/109) | open，2026-04-30 | 同上（候选展开） | 引用 |
| [#74 Support Chinese input using ibus or fcitx5](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/74) | **closed** | 老同题诉求（要外部引擎） | 说明「已由 pipe/uim 路线满足」，不再重开 |
| [!76 completers: Add unix pipe like completer](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/76) | **merged** 2023-04-26 | pipe 协议的来源 | 评论里只引用，不重设计 |
| [#60 add a demo pipe script](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/60) | **closed** 2025-05-22 | 上游曾拒/收「示例脚本」 | **不要**在 MR 里附我们的中文引擎脚本 |
| [#127 Keypad backspace types "KEY_BACKSPACE"…](https://gitlab.gnome.org/World/Phosh/stevia/-/issues/127) | **closed 2026-12-02**（guidog：「Closing as discussed, feel free to send a cleanup MR separately.」） | layout/0006/0007 的母 issue | 见 §3：**已关，不能再拿它当投递理由** |
| [!344 pos-input-surface: Don't submit "KEY_BACKSPACE"…](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344) | **closed**（我方 2026-11-30 自关，转 #127） | 我们第一版修法（= layout/0006 的 keypad 段） | 已被我们自己撤回 |
| [!348 input-surface: Drop dead on_keypad_symbol_pressed()](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/348) | **merged 2026-12-04**（`marge-bot`；main merge commit `c7cb98b`） | 我方 cleanup MR：**删掉了 `on_keypad_symbol_pressed()` 整个函数** | 0006 第 2 段上游**已无落点** |

**一句话**：#57 无他人重复劳动（`helpwanted` 挂着、无实现 MR）⇒ 评论即可；layout/0006 的落点被上游（含我方 !348）走在前面了 ⇒ 不投。

---

## §2 第一件：stevia #57（completer 注册表 / pipe 协议）

### 2.1 形态裁定 = **评论稿**，不做补丁

草案 U3（`archive/20261219-reports-old/d18-upstream-eval-20261130.md` §2.3）是**协议提案大纲**，不是 patch：
「给 pipe 加可选 surrounding-text / selection 字段」有 ≥3 种合理形状（stdin 前置行 / 额外 argv / 环境变量 + 一次 `set_surrounding_text` vfunc），
选哪种是上游设计决定（#57 正文已经把它归到「DBus completer」名下）。按任务口径「设计稿 ⇒ 出评论稿而非假补丁」，
本 lane **不生成 `*r65*.patch`**，改成：一句现状 + 两句缺失能力 + **一个**决定问题（pipe 先补 vfunc，还是等 DBus）。

### 2.2 落点事实（上游 `main` `22f8c670` 现查，均已核到 file:line）

| 事实 | 证据 |
|---|---|
| 接口已有可选 `set_surrounding_text` / `set_selected` | `src/pos-completer.h:50-52`、`:70` |
| 表面层**已经**把 surrounding text 转给 completer（所以只缺实现） | `src/pos-input-surface.c:1558` `pos_completer_set_surrounding_text(...)`；`pos-completer.c:331-344` 空实现即跳过 |
| pipe completer 只实现 4 个 vfunc | `src/completers/pos-completer-pipe.c:380-383`（`get_name`/`feed_symbol`/`get_preedit`/`set_preedit`） |
| 选中候选时尾随空格由**表面层**硬加，completer 只能靠 `set_selected()` 拦 | `src/pos-input-surface.c:457` `g_strdup_printf ("%s ", completion)`；`:460` `if (pos_completer_set_selected (...) == FALSE)` ⇒ 无 `set_selected` = 必有空格 |
| 退格只有「整 preedit」粒度（无音节级） | `src/pos-input-surface.c:320-334` `pos_input_surface_handle_backspace()` 只有 WORD/CHAR 两档 |

### 2.3 成品

- 评论稿正文 + 投前 5 问自查表 = **`patches-userland/stevia-059-20261129/r65-issue57-comment.md`**
- 长度现查：正文段 `wc -m` = **1185**（门限 1200）、`wc -l` = **20**（门限 30）；含 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`（技能 §4 口径：commit 尾 + 描述末各一行，**不写**免责段落）。

### 2.4 投递说明（≤20 行）

```
收件面：https://gitlab.gnome.org/World/Phosh/stevia/-/issues/57 （comment，不新开 issue、不开 MR）
系列形态：单条评论，无补丁。正文 = r65-issue57-comment.md「正文」段，1185 字符 / 20 行。
前置门：
 1) 用户逐字润色（技能 §6：外发文本必须人工过一遍，删 AI 腔）；
 2) 首句已含「我已读过 #57」语义（避免被指重复劳动）；
 3) AI 披露尾行在位（`Assisted-by:` 一行，不加免责段）；
 4) 只问一个决定（pipe 先补 vfunc vs 等 DBus），不夹带实现细节；
 5) 附的 file:line 全部对 `main` `22f8c670` 复核过（发前若 main 前移，行号需再核一遍）；
 6) 不附我们的中文引擎脚本（#60 closed，附脚本会被当 demo-script 话题）。
风险：维护者可能直接回「照 #57 做 DBus」⇒ 那时这是「先问后写」的正常结果，不是被否。
```

---

## §3 第二件：layout/0006（backspace via input-method，原挂 #127）

### 3.1 投前自检（三条命令原样 + 读数）

```bash
# 干净 v0.59.0 与上游 main 两棵只读树
git -C build/sync-stevia-20261129 archive v0.59.0    | tar -x -C /tmp/v059
git -C build/sync-stevia-20261129 archive FETCH_HEAD | tar -x -C /tmp/vmain   # FETCH_HEAD = 22f8c670 (origin/main)
```

| 检查 | 命令 | 读数 |
|---|---|---|
| 0006 对 **v0.59.0** `git apply --check` | `cd /tmp/v059 && git apply --check --stat layout/0006-...patch` | **rc=0**，`1 file changed, 16 insertions(+), 3 deletions(-)` |
| 0007 对 **v0.59.0（裸树）** | 同上 | **rc=1** `src/pos-input-surface.c:327 打补丁失败` ⇒ **0007 依赖 0006 先落**（它是 0006 的定向回退 + 环境变量门） |
| 0006 ⇒ 0007 顺序 | `cp -a /tmp/v059 /tmp/v059b && git apply 0006 && git apply --check 0007` | **rc=0**（`49 insertions(+), 13 deletions(-)`）⇒ 两件是**串联件，非并列件** |
| 0006 对**上游 main `22f8c670`** | `cd /tmp/vmain && git apply --check -v layout/0006-...patch` | **块 #1 成功（偏移 +2）**；**块 #2 失败**：要找的 `on_keypad_symbol_pressed()` 已被 !348 删掉（`grep -c` v0.59.0 = 2 → main = **0**） |
| 0007 对上游 main | 同上 | **rc=1**（`src/pos-input-surface.c:314`）——需先有 0006，故同样不适用 |

### 3.2 与 0007 的关系 + 「当初为什么首选 0006」

- **关系**：`0006` = 「IM 激活时退格改走 `delete_surrounding_text()`」（主布局 + keypad 两处）；
  `0007`（2026-12-02）= **把 0006 的默认行为回退成上游的 `KEY_BACKSPACE` 键事件**，只把 IM 编辑留在 `POS_BACKSPACE_VIA_IM=delete-surrounding` 后面，并把「删 1 字节」改成「删末个 UTF-8 字符」。⇒ 0007 ⊃ 0006（0007 必须先有 0006 才 apply 得动）。
- **当初（D18 §0.2 A1 排第 1）为什么首选 0006**：① 上游 #127 **当时 open**，是「修上游 open bug」而非新功能；② 我们已有一枚在 aarch64 中文输入下回归过的 rebase 件；③ 成功后本机常驻补丁少一枚（0006 若被上游吸收，0007 也随之退役）。三点都是**「上游还缺这个修法」**的推论。

### 3.3 裁定（一句话）+ 理由

**投哪个：都不投 —— 0006 作历史（不投），0007 保持本机现状（不做投递件）。**

理由（每条都是本轮现查，不是推测）：

1. **母 issue 已被我们自己关掉**：#127 于 2026-12-02 由引导者按「Closing as discussed, feel free to send a cleanup MR separately」关闭；此前 2026-11-30 我们已自认「happens always」的复现段是错的，并撤回 !344。⇒ 拿 #127 当投递理由会重演「证据被指不实」。
2. **0006 的 keypad 段上游已无落点**：我们自己提的 cleanup MR !348（2026-12-04 **merged**）删掉了 `on_keypad_symbol_pressed()`；`main` 上 `grep -c` = 0，`git apply --check` 块 #2 直接失败。
3. **0006 的主布局段与上游现状相反**：`main` `src/pos-input-surface.c:320-334` `pos_input_surface_handle_backspace()` 在 IM 激活时**照旧发 `KEY_BACKSPACE` 键事件**（= 我们 0007 的默认路径）。把它改成 IM 编辑 = 反向改上游的既有选择，而维护者对此的立场是「the bug is elsewhere（嵌套合成器的 focus/keymap），不是 stevia」。
4. **上游可接受的形状在别处**：`#7`（open）明确承认「非 text-input 客户端退化成 vk keymap」是已知且有意为之；要改那条设计得先改 #7 的题，不是靠一枚本地补丁。
5. **本机需求已被 0007 覆盖**：droidloom（按事件码转发键）需要的 IM 编辑仍由 `POS_BACKSPACE_VIA_IM=delete-surrounding` 提供，且默认与上游逐字一致 ⇒ **不需要上游化**。

⇒ 结论只影响「有没有投递件」，不影响设备行为：`patches-userland/stevia-059-20261129/layout/0007` 保持现役，`0006` 保留在目录里作 0007 的先行件（README 已如此记录）。

### 3.4 投递说明（≤20 行）

```
收件面：无（本件不投）。若将来重启，唯一合法入口 = stevia issue 面新开一条「droidloom/嵌套合成器 IM relay 下退格无效」，
        带最小客户端 + Wayland trace（#127 里 guidog 明确要求的两件），并与 #7 交叉引用；
        不得再把 #127 当母 issue（已 closed by us）。
系列形态：无。0006+0007 仅作本机串联件保留（顺序：0006 → 0007，已验证 0006 后 --check 0007 rc=0）。
前置门（将来重启时才需要）：
 1) 最小复现客户端（GTK4 Entry + 嵌套合成器）+ 两端 WAYLAND_DEBUG trace；
 2) 显示「不设 POS_BACKSPACE_VIA_IM 时确实坏、设了就好」的对照读数；
 3) 先问落点（stevia vs 协议层 vk keymap 语义），按技能 §2 三句式，不夹带补丁；
 4) 用户逐字润色 + AI 披露一行；
 5) 我们的 0007 默认路径与上游 `main:332` 逐字一致这一条要在正文里写明（证明我们不是要改默认行为）。
风险：若重启，评审大概率仍问 #7（上游已知的 vk 退化），可能再次被判「not stevia's bug」。
```

---

## §4 交叉影响与诚实边界

- **本 lane 没有替他人改口径**：`TASKS/UPSTREAM.md:94` 的「给 #57 提 MR 或评论（草案 U3 已出）」现态 = 评论稿已就绪；`TASKS/NEXT.md` 的 `stevia-28-57` 行属 lane e 面，未动。
- **`layout/0006` 的处置与 README §1 表不冲突**：README 仍把它列为现行件（0007 的先行件），本报告只裁定「不投递」。
- **未做**：不跑编译（本 lane 无编译任务；0006/0007 的 aarch64 构建读数沿用 2026-11-29 payload 记录），不碰设备，不 commit/push。
- **行号脆弱性**：本报告所有 file:line 对 `main` `22f8c670`（2026-12-08）成立；上游前移后投前必须重核。
