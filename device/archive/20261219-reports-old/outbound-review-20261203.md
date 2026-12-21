# 外发件核验报告 — 2026-12-03（reviewer lane，**零外发、零写入上游**）

> 核验人 = 独立 reviewer 子代理；只读。**未发任何 GitLab/GitHub 写请求、未发信、未 push、未评论、未建分支**；未碰设备（无 ssh/adb/fastboot）。
> 读上游用的都是只读通道：`git ls-remote`、`git clone`（/tmp）、`glab api`（GET）。匿名 `curl` 到 `gitlab.gnome.org/api/v4/**` 本轮 **一律 406**（见 §0.1）。
> 本文件是本次唯一新增文件；仓内规范路径副本（`archive/20261219-reports-old/outbound-review-20261203.md`）由父会话决定是否落。

## 0.0 总表

| # | 件 | 结论 | 简洁 | 可复现 | 可回滚 | 阻塞项数 | 现态 |
|---|---|---|---|---|---|---|---|
| 1 | stevia `#127` cleanup MR（`!348`） | **FAIL（已外发，需补一处）** | PASS（754 C / 15 行；desc 与 commit 两处 `msg-style-check` GREEN） | **FAIL**：主证据「二进制逐字节相同」**复跑不成立**（`.text` 缩 352 B） | PASS（close MR / 删分支 / `git revert`，已核可执行） | **1**（P1） | **已开**：`opened`/`mergeable`/pipeline success/0 notes |
| 2 | phosh `#1329` 回复（note `2955276`） | **PASS with notes（已外发）** | PASS（755 C / 13 行 / 121 词，含披露行；无 AI 腔） | PASS（4 类论断都能指回仓内报告行；条款级） | PASS（删 note id；但「发出去」不可完全撤回） | **1**（P1，另 3 条 P2） | **已发**：note `2955276` @ `2026-12-03T05:01:19Z` |
| 3 | droid-juicer `lenovo,elden.toml` MR | **FAIL / BLOCK** | WARN（1420 C > 1200 硬线） | WARN（TOML 解析可复跑；16 件出处**不可复跑**且描述口径有误） | PASS（本地件，`git checkout --` 即可） | **2**（P0 自撞车 + P1 事实口径） | **未发**（但**我方已有同题 `!46` 在开**） |
| 4 | G-E3 触屏固件可再分发性 | **无件，仅需用户裁决** | — | — | — | 0 | 仓内**没有**可发文本（只有三选项分析） |

阻塞项合计 **4**（1 P1 + 1 P1 + 1 P0 + 1 P1）。

## 0.1 本轮通道与「未核」清单（先声明界限）

| 项 | 结果 | 证据 |
|---|---|---|
| 匿名 `curl` 读 GNOME API | **406**（`--noproxy '*'` 与不带 UA 都试过；单资源与列表端点均 406） | `curl -gs --noproxy '*' '.../projects/19269/merge_requests?iids[]=348' → http=406`；`…/issues/1329/notes?per_page=100 → 406` |
| 认证只读 `glab api` | **200**，本轮全部线上读数走它（只 GET） | `glab api --hostname gitlab.gnome.org 'projects/19269/merge_requests/348'` |
| 浏览器只读 | 撞 CAPTCHA（"Client Challenge"），无信息 | `browserfetch.mjs fetch …/merge_requests/348` → `title: Client Challenge` |
| **未核** | ① MR 描述/note 的**发送体 sha256**（没有原始发送副本可比，只能比对「仓内草稿 vs 服务端现值」）；② 任何设备侧读数（本轮不碰设备）；③ `droid-juicer` 端到端抽取（本就未验通）；④ 浏览器视图的分页/CI job trace（`trace` 需登录，已知 401） | — |

---

## 1. stevia `#127` cleanup MR — `!348`

**核验对象**：`archive/20261219-reports-old/stevia-127-cleanup-mr-20261203.md`、`patches-userland/stevia-127-cleanup-20261203/{0001-*.patch,README.md}`、以及**线上真件** `https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/348`。

**结论：FAIL（已外发；补丁体与落点都对，但 commit message 里那条「二进制逐字节相同」是假证据，且复跑命令块本身跑不出该结论）。**

### 1.1 Correct（已核实的部分）

| 论断 | 复跑命令 | 原始输出（摘） |
|---|---|---|
| 死代码：全仓仅「定义 + 绑定」两处 | `git -C build/sync-stevia-20261129 grep -n on_keypad_symbol_pressed 9ef1759f5bc5` | `9ef1759f5bc5:src/pos-input-surface.c:823:on_keypad_symbol_pressed (…)` + `:1888:  gtk_widget_class_bind_template_callback (widget_class, on_keypad_symbol_pressed);`（rc=0） |
| `PosKeypad` 只有 `key`/`done` | `git show 9ef1759:src/pos-keypad.c \| grep -n "signals\[\|g_signal_new"` | `272: signals[KEY] = … g_signal_new ("key"` / `284-285: signals[DONE] = … g_signal_new ("done"` |
| `.ui` 只绑这两条 | `git show 9ef1759:src/ui/input-surface.ui \| grep -n PosKeypad -A5` | `:63 <signal name="done" handler="on_keypad_done"` / `:64 <signal name="key" handler="on_keypad_key_symbol"`，块内无第三条 |
| 补丁可干净承接 | `git -C /tmp/rv-stevia apply --check <patch>` → **rc=0**；`git am <patch>` → **rc=0** | `1 file changed, 19 deletions(-)`；`grep -c on_keypad_symbol_pressed src/pos-input-surface.c` → **0** |
| 补丁体 = 线上 commit 的树 | `diff <(git show HEAD:src/pos-input-surface.c) <(git -C build/sync-stevia-20261129 show 86aac6e:src/pos-input-surface.c)` | 无差异（`file identical to pushed commit tree`） |
| 上游风格门 | `cd /tmp/rv-stevia && python3 .gitlab-ci/check-style.py --sha HEAD`（uncrustify `0.78.1_f`） | **rc=0** |
| commit 规则 | 对 `.gitlab-ci/commit-rules.yml` 五 deny 一 require 人工比对 | subject 51 字符、小写标识符、无结尾标点、无自引 MR 链接 ⇒ 合规 |
| 基线与落点仍成立 | `git ls-remote https://gitlab.gnome.org/World/Phosh/stevia.git refs/heads/main` | `9ef1759f5bc54c1a630a0de684f35ffdd4127d8d`（**与快照一致，未漂**） |
| 分支只 1 枚 commit（无顺带 push） | `git ls-remote https://gitlab.gnome.org/xuqianhui1001/stevia` | `86aac6edee30…  refs/heads/input-surface-drop-dead-keypad-callback`；`git rev-list --count 9ef1759..86aac6e` → **1**；`--name-status` → 只 `M src/pos-input-surface.c` |
| MR 现态 | `glab api …/merge_requests/348` | `state opened` · `sha 86aac6edee` · `user_notes_count 0` · `remove_source_branch true` · `draft false` |
| 查重（我独立复核） | `glab api …/merge_requests?state=opened&per_page=50` | 14 个 opened，标题含 keypad/dead/input-surface 的只有 `!348` 自己 ⇒ 无同题既有件 |
| fork 上的 `probe` MR 未污染上游 | `glab api …/projects/19269/merge_requests/1` | `!1 = "CI: fix alpine missing dependencies"`（2022，guidog，merged）⇒ 探针 MR 只在 fork（`projects/xuqianhui1001%2Fstevia` 的 `!1`，`closed` 于 40 s 后） |

### 1.2 Finding

**F1-1（P1，阻塞项）commit message 里「linked binary is byte-identical before and after」复跑不成立，且报告的复跑命令块跑不出该结论。**

- 证据 A（我的独立重编，同目录、同 meson 选项、只换 `src/pos-input-surface.c`）：
  ```console
  $ git -C build/sync-stevia-20261129 archive 9ef1759f5bc5 | tar -x -C /tmp/rv-b   # 全新树
  $ sed -i "s/>= 3.6.6/>= 3.6.5/" meson.build
  $ meson setup _b --cross-file=…/cross-aarch64-stevia.ini -Dgtk_doc=false -Dman=false   # rc=0
  $ ninja -C _b → rc=0，日志 grep -icE 'error|warning' = 0
  $ cp _b/src/phosh-osk-stevia /tmp/rv-baseline-bin          # 2271664 B, sha256 0656347392b4…47ab7
  $ git apply <patch> && ninja -C _b                          # rc=0，[1/15]…[14/15] Linking target src/phosh-osk-stevia
  $ cmp /tmp/rv-baseline-bin _b/src/phosh-osk-stevia
  /tmp/rv-baseline-bin _b/src/phosh-osk-stevia 不同：第 41 字节（第 1 行）
  $ ls -l: 2271664  vs  2269824      # 差 1840 B
  $ readelf -SW: .text 0x025b90 (154512) vs 0x025a30 (154160)   # .text 缩 352 B
  ```
- 证据 B（该函数确实被链进产物）：`aarch64-linux-gnu-nm -C /tmp/stevia-binary-BASELINE | grep -c on_keypad_symbol` = **1**；打补丁后的产物 = **0** ⇒ 删除改变了符号与 `.text`，不可能「逐字节相同」。
- 证据 C（lane 那次「IDENTICAL」的成因，可复现）：
  ```console
  $ git archive 9ef1759 src/pos-input-surface.c | tar -x -C .    # mtime 被设成 commit 时间 2026-12-02T19:39
  $ ls -l --time-style=full-iso:  src/pos-input-surface.c 2026-12-02 19:39:17  <  .o 2026-12-03 21:41:24
  $ ninja -C _b -n
  ninja: no work to do.        # ← 没重编，cmp 自然「相同」
  ```
  报告 §7 的命令块更直接：`git -C $HOME/y700-elden/build/sync-stevia-20261129 am <patch>`（补丁打到**源树**）之后 `ninja -C _b`（`_b` 属于 `/tmp/stevia-x`）⇒ 构建目录里根本没换文件；同一块里还有笔误路径 `git -C ../home/xuqianhui/y700-elden/...`。
- 为什么这条算阻塞级：假证据已经**写进 commit message 并推到上游分支**（`git cat-file -p 86aac6e` 明载该句），MR 一旦被 squash-merge 就永久留在 stevia 历史里；而它恰好是最容易被 guidog 用同一个 `ninja` 反驳的一句。
- **最小修法**：本地把该句改成可复跑的表述（例如 `No behaviour change: the removed callback has no caller, so its 352 bytes of .text are unreachable.`），`git commit --amend` 后**只 force-push 这一条分支**（MR 未 merge、无冲突、0 note，force-push 安全）；顺带把报告 §7 的复跑块改成「在同一个 `_b` 里 `git checkout` 两份文件、`touch` 后各编一次」或直接删掉该块。

**F1-2（P2）仓内补丁件与线上 commit message 不一致，而报告声称「commit message = 补丁内已写死的版本」。**
- 线上 `86aac6e`：`See: https://…/issues/127`、正文 "Nothing ever calls on_keypad_symbol_pressed(), so it is the only remaining user …"，且含 F1-1 的字节相同句。
- 仓内 `0001-*.patch`：`Closes: …`、正文 "It is the only place that fed a keypad symbol name to pos_input_method_send_string()"，**无**字节相同句。
- diff 体已核**逐字节一致**（§1.1 第 5 行），所以只是 message 漂移；但报告 §6 的「逐字」声明现在是错的，重放该补丁得到的是**另一份 commit message**。

**F1-3（P2）MR 描述用的是散文披露，不是本仓口径的 `Assisted-by:` 行。** 线上描述末段 = "I used an AI coding agent for the patch and for the build/test runs; the content and the decision are mine."；skill `upstream-pr-etiquette` §4 要求 `Assisted-by: pi coding agent (LLM)` **commit 尾 + MR 描述末尾各一行**（commit 已有）。官方政策（写明工具 + 辅助程度）已满足，故只算口径偏差。

**F1-4（P2）外发闸台账缺行。** `versions/send-approvals.tsv` 无本件记录（`tail` 只有 12-01/12-02 六行内核系列），而 `AGENTS.md` 2026-12-01 条要求补丁类外发「显式通知用户二次核对 + `send-approval.sh` 批准记录」；本次实际授权是 `TASKS/NEXT.md` T95 记的会话内授权。要不要补记一行属于父会话口径决定（补记不改已有事实）。

**F1-5（P2）「the only remaining user of the keypad-symbol path through `pos_input_method_send_string()`」措辞偏松。** `git grep -n pos_input_method_send_string 9ef1759` 还有 `src/pos-input-surface.c:629` 也传 `symbol`（`submit_symbol` 路径）。勿在被追问时把它当硬事实。

### 1.3 可回滚（已核可执行，虽未执行）

```bash
# ① 关 MR（未 merge 时）
glab api --hostname gitlab.gnome.org -X PUT 'projects/19269/merge_requests/348' -f state_event=close
# ② 删 fork 分支（MR 上 force_remove_source_branch=true，merge 后也会自动删）
git push https://gitlab.gnome.org/xuqianhui1001/stevia.git --delete input-surface-drop-dead-keypad-callback
# ③ 若已被 merge：在 main 上 git revert <merge sha>；本机无残留（sync 树 HEAD=533a9b3、tracked 零改动）
```
**如实性**：报告 §8 只写「未 push/未建 MR」，**没有任何撤销路径**（发出去之后才发现要撤时缺一段）。本轮补上；另注：MR 一旦被 merge 且带 `remove_source_branch`，撤回要另开 revert MR，不是「关掉就干净」。

### 1.4 发送建议

- **已发，改为「发后修补」**：① 先修 F1-1（amend + force-push 单分支），这是我建议的**唯一必做项**，越早越好（0 note、未 merge，改动代价最小）；② F1-2 把仓内 `.patch` 换成 `git -C sync-stevia format-patch -1 86aac6e`（修 F1-1 后再导），使重放=线上；③ F1-4 是否补台账行由父会话定；④ F1-5 不主动改，被问再答。

---

## 2. phosh `#1329` 回复（issue 评论 note `2955276`，**已发**）

**结论：PASS with notes。** 文本与草稿逐字一致、证据链可指回、长度过线；一条**错链**（P1）与三条 P2。

### 2.1 Correct

| 论断 | 复跑命令 | 原始输出 |
|---|---|---|
| 发送体 = 草稿逐字 | 草稿 fenced 块 vs 服务端 note：`glab api 'projects/16747/issues/1329/notes?per_page=100&sort=desc'` | note `2955276` `xuqianhui1001` `2026-12-03T05:01:19.530Z`；**755 字符 / 13 行 / 121 词**，与草稿块完全一致（首行 `Prepared with AI assistance (pi coding agent); reviewed and edited by me.`） |
| 长度硬线 | 同上 | 上游可见 680 C / 11 行（≤1200 C / ≤30 行）；全文 755 C / 13 行 ⇒ 过 |
| `dpkg -S` 解释三执行体 / alternatives 单启动者 / 2030 包 | `archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md` §1.1 V1–V2、`:38`、`:64` | 报告里 T88 V1「✅ 一致，三条分别归 `phoc`/`phosh`/`phosh-osk-stevia`」；V2 `Value = /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop`、`Priority: 30` + slave |
| 「无桌面栈覆盖层」 | `archive/20261219-reports-old/forky-vs-minimal-install-diff-20261202.md` §0/§4.2/`:302` | divert **6→2**，剩下两件都是 mesa（`libgallium-26.2.7-1.so`、`libEGL_mesa.so.0.0.0`）⇒ 桌面栈确实无 divert |
| 「版本 0.59.0-1」 | `archive/20261219-reports-old/mobian-bengalos-desktop-baseline-20261202.md:193-194` | `phoc 0.59.0-1` / `phosh 0.59.0-1+b1`；`phosh-osk-stevia` = forky `0.59.0-1` |
| 「BengalOS = 另一件事」 | 同上 §3 | BengaOS = forky + `deb.phosh.mobi/nightly` + mkosi 不可变 A/B，依赖 Debian `phosh-full` |
| AI 披露 | 正文首行 | 有 |
| AI 腔/产品名 | `python3 scripts/msg-style-check.py /tmp/tx-phosh1329-SENT.txt`（从服务端 note 落盘） | 无可改名单命中（`elden/Y700/TB322FC` = 0）；RED 只有结构项（见 2.2 F2-2） |
| #1329 无其它我方越权写入 | `glab api …/issues/1329/notes` | 8 条 note，末条即 `2955276`；本轮**零写入** |

### 2.2 Finding

**F2-1（P1，阻塞项）`#128` 是错链：在 phosh 的 issue 里，`#128` 自解析为 `phosh#128`，不是想指的 `stevia#128`。**
```console
$ glab api --hostname gitlab.gnome.org 'projects/16747/issues/128'
128 closed Battery icon displayed when no battery inserted | created 2019-07-11T15:54:39.262Z
```
原文（已发）：「…give a single OSK starter - **that fixed the double-starter crash from #128**」。读者点开得到 2019 年的电池图标 issue。
- 最小修法（二选一，我建议 **(a)**）：(a) 依用户 2026-12-03「不做形式更正」的既有裁决**不动**，仅在 guidog 若追问时回一句 `that was stevia#128`；(b) 发一条一行更正 note（`typo: that's stevia#128`）——但这与用户「不要冗余噪音」的裁决直接冲突，需要显式批准。
- 若将来重发同类文本：跨仓引用一律写全 `World/Phosh/stevia#128`。

**F2-2（P2）「三条全过」的词数自证不成立。** 草稿自报「含首行披露共 121 词」，而它自己写的硬线是「≤120 词」⇒ 按含披露口径是 **超 1 词**；按不含披露口径 109 词才过。且 `≤120 词` 这个数字**在两份 skill 里都不存在**（skill 只给 ≤1200 字符 / ≤30 行）。建议：要么删掉「≤120 词」这条自设线，要么明确「不含披露行」。
- `python3 scripts/msg-style-check.py /tmp/tx-phosh1329-SENT.txt` → **rc=1**，RED 两条 = 「7 行超过 75 列（最长 96）」「段落 4 > 3」。**判读**：该脚本按自身文件头只针对**补丁的 commit message**（75 列 / ≤3 段 / ≤20 行），对 issue 评论属越界口径；评论类真正可用的硬线是 ≤1200 C/≤30 行，本件过。此项按 **越界工具读数的诚实披露** 记录，不作为 FAIL 依据。

**F2-3（P2）「BengalOS would have cost us the ability to ship a locally built kernel」是判断不是测量。** 引用报告只描述「mkosi 不可变 A/B 镜像」的形态，没有「不可装自编内核」的实测。在 issue 评论里作为取舍理由可接受，但别升级成事实断言。

**F2-4（P2）备料文件没有撤销路径。** `archive/20261219-reports-old/phosh-1329-reply-draft-20261203.md` §5 只有「发法 + 发后复核」，没有「发错了怎么删」。补上：
```bash
glab api --hostname gitlab.gnome.org -X DELETE 'projects/16747/issues/1329/notes/2955276'
```
**如实性**：note 是本人所有，可删（GitLab 允许删自己的 note）；但**订阅者（guidog）的邮件通知已发出**，删除只影响页面 ⇒ 「发出去能不能撤回」= **页面可撤、信息不可撤**。报告未写这条差别。

### 2.3 发送建议

**不发新东西。** F2-1 按建议 (a) 静置（用户既有裁决优先）；F2-2/F2-3/F2-4 只改仓内备料文本，不外发。

---

## 3. droid-juicer `lenovo,elden.toml` MR（未发）

**结论：FAIL / BLOCK。** 不是「文本能不能发」的问题——**我方在同一个仓库、同一个文件路径上已经有一个开着 10 天的同题 MR `!46`**，而新件在内容上与它**互相矛盾**。发新 MR = 自撞车 + 自相矛盾。

### 3.1 Correct

| 论断 | 复跑命令 | 原始输出 |
|---|---|---|
| TOML 可解析、结构合规 | `python3 -c "import tomllib; …"` | `top keys: ['juicer'] | juicer keys: ['dynpart','firmware']`；`groups: 5 files: 16`（8+5+1+1+1） |
| 键名与上游 `Config` 一致 | 上游源码（`/tmp/djc/droid-juicer-0.4.3/src/firmware.rs:79-86`）；且上游 master 仍是 0.4.3 | `pub struct Config { dynpart: Option<String>, firmware: Vec<FwConfig>, folders: Option<Vec<FwFolder>>, partdump: Option<Vec<DumpConfig>> }` |
| `dynpart="super"` 是本机必需 | `archive/20261219-reports-old/droid-juicer-source-analysis-20261203.md` §1（含 firmware.rs 行号） | `map_dynpart()` 只起 `make-dynpart-mappings@<part>.service`；`partition` 硬编码 `/dev/disk/by-partlabel/<p>` |
| 落点无「他人同题件」 | `git clone --depth 1 https://gitlab.com/mobian1/droid-juicer.git` → `ls configs/` | 19 个 config，**无 lenovo**；master = `a160267 2026-10-12 Release version 0.4.3` |
| 设备名不该被判「产品名泄漏」 | skill `upstream-kernel-style` §4 | 只禁 `drivers/**` 通用驱动；device config 文件名/注释写机型是上游惯例（`configs/*.toml` 全是机型名） |

### 3.2 Finding

**F3-1（P0，阻塞项）与自家在开的 `!46` 同文件、同题、且事实口径冲突。**
```console
$ git ls-remote https://gitlab.com/mobian1/droid-juicer.git 'refs/merge-requests/4*'
ea9fe3d5c3bb81c246b959c2f0c6ca6ca07c4c4d  refs/merge-requests/46/head
$ git ls-remote https://gitlab.com/xiaquwan1001/droid-juicer.git
ea9fe3d5…  refs/heads/configs/lenovo-elden
$ git -C /tmp/dju show --stat mr46
configs: add Lenovo Legion Y700 Gen4 (TB322FC)   ← 2026-11-23，`opened`，0 note，mergeable
 configs/lenovo,elden.toml | 89 +++++++++++++++++++++++++++++++++++++++
```
两件对同一文件给出了**不同事实**：

| 项 | 在开的 `!46`（`ea9fe3d`） | 本次待发件 |
|---|---|---|
| ath12k `PEACH/hw2.0/*` 来源 | `partition="modem"`, `origin="image/peach"`，且**改名**（`amss20.bin→amss.bin`、`phy_ucode20.elf→m3.bin`、`bdwlan.elf→board.bin`…） | `partition="vendor"`, `origin="firmware/ath12k/PEACH/hw2.0"`，**原名直取**（含 `board.bin`/`board-2.bin`） |
| awinic 件 | `aw882xx_acf.bin` **rename** → `y700-gen4-speakers.bin` | `y700-gen4-speakers.bin` 原名 |
| GPU 件 | 有 4 件 `qcom/sm8750/gen80000_{zap.mbn,gmu.bin,sqe.fw,aqe.fw}` | **完全没有** |
| 传感器 DSP | `folders` 两条（vendor `etc/sensors/config`、persist `sensors/registry/registry`）→ `/usr/share/qcom/sm8750/LENOVO/TB322FC/sensors` | **没有**（只有 16 件 firmware） |
| 根目录件 destination | `"."` | `""` |

⇒ 无论哪边对，**现在再开一个新 MR 都错**：要么与 `!46` 重复（维护者会问「你 10 天前不是发过」），要么暗示 `!46` 作废却不说。
- **最小修法**：**不新开 MR**。把两件的事实合流成一份 `configs/lenovo,elden.toml`，`git push --force-with-lease` 到既有分支 `configs/lenovo-elden`（`!46` 自动更新），并在 `!46` 里留一条 3 行的说明（为什么本次改动：来源分区/改名/新增或删除哪些条目）。要动手前必须先把「这 16 件到底在 `vendor` 还是 `modem`」判清（见 F3-2）。

**F3-2（P1，阻塞项）「16 件出处」这一核心事实在本机不可复核，且 MR 描述给的成因与仓内报告不一致。**
- 报告侧：`archive/20261219-reports-old/droid-juicer-elden-20261203.md` §5.1 明确「live `vendor_a` 只有 1/16（novatek）；**原厂 vendor 清单（`out/android-min-avb-20261118/inv-vendor_a.tsv`，4269 条）里同样没有这 15 件**」。
- 待发描述 §Note on testing 却写：「could not be reproduced here because the `vendor` partition of this unit **no longer contains** 15 of the 16 files (it **was rebuilt** when the Android installation was stripped)」。
- 这两句不等价：原厂清单同样没有 ⇒ 「原本有、后来被重建掉了」这个成因**没有证据**（若按 `!46` 的说法，这些件本来就在 `modem`/`bluetooth` 分区）。
- 最小修法：删掉因果句，改成可核的表述，例如「The 16 names come from this unit's firmware manifest (`versions/firmware-manifest.tsv`, `vendor-only` rows recorded before the Android side was stripped); only 1 of them could be re-verified against the live `vendor` partition, so a stock unit is asked to confirm the full list.」——**且必须先与 `!46` 的来源说法对齐**。

**F3-3（P2）描述超本项目硬线。** `patches-userland/droid-juicer-elden-20261203/MR-DESCRIPTION.md` = **1420 字符 / 27 行**（行数过、字符超 ≤1200 共 220）。`python3 scripts/msg-style-check.py …/MR-DESCRIPTION.md` → **rc=1**（RED：「正文非空行 21 > 20」「13 行超 75 列」「段落 6 > 3」；后两条是内核 commit 口径，越界；第一条与 1200 字符线方向一致）。最小修法：合并第 3–4 段、去掉逐目录 5 条 bullet 里的重复（`qca/` 与 `ath12k` 都是「上游无此树/无此名」，可并成一句）。

### 3.3 可回滚

本件**纯本地**：`rm -rf patches-userland/droid-juicer-elden-20261203/`（未跟踪件）；若将来落进分支，则 `git checkout -- configs/lenovo,elden.toml` + `git push --force-with-lease`。**如实性**：`README.md` 与报告都写了「未 push、未开 MR」，属实（`git ls-remote` 上我们的分支只有 `!46` 那条）。但**两份文件都没提 `!46` 的存在** —— 这是本件最该修的口径漏洞（`README.md` 甚至把它列为「可独立提」的 L4 落点：`out/mobian-device-request-20261203/send-plan.md` §1）。

### 3.4 发送建议

**不发。** 顺序：① 先判「16 件在哪」并合流 `!46` 的事实；② 用 `force-with-lease` 更新 `configs/lenovo-elden`（不是新 MR）；③ 描述压到 ≤1200 字符并去掉无据因果句；④ `!46` 里留 3 行更新说明。**需要用户/父会话决策的一点**：沿用 `!46` 的「modem 分区 + 改名」事实，还是改用 manifest 的「vendor + 原名」事实——这条不能由 reviewer 裁。

---

## 4. G-E3 触屏固件可再分发性

**结论：无件，仅需用户裁决。**

| 查询 | 结果 |
|---|---|
| 有无「可发文本」（给联想/Novatek 的许可询问信、或 linux-firmware 的 `WHENCE` 条目提议） | **无**。`grep -rln "再分发\|redistribut" reports out TASKS patches-userland` 命中的都是分析段，不是外发稿；最近的只有 `archive/20261219-reports-old/novatek-touch-upstream-prep-20261201.md` §5.1（三条备选：① 厂商授权书 ② 只进 distro `firmware-nonfree` ③ 驱动 `firmware-name` 可选、用户自备） |
| 现行事实 | `TASKS/UPSTREAM.md:76`「**固件可再分发性另需用户裁决**（向联想/Novatek 发函）」；`linux-firmware` 的 `WHENCE` 触屏条目 **0 条**（无先例可套） |
| 相关但不同件 | 第 7 枚补丁（no-flash 固件下载）已按 Konrad 裁定走 **(b)** 并合入系列（`TASKS/UPSTREAM.md:92`）⇒ 上游那条**不再依赖**本案裁决；因此本项**不阻塞任何在飞投递**，纯法律面立项 |

**能不能写文本**：能（按 ①/②/③ 中任一路线写，≤1200 字符即可），但**写哪一路是用户决定**（谁来发、以何身份发、是否署名个人）。reviewer 建议在裁决前不产出稿件，避免又造一份「未发送件」。

---

## 5. 需修补清单（按优先级，全部为仓内/分支动作，无一需要新外发）

| # | 件 | 优先级 | 动作 |
|---|---|---|---|
| 1 | droid-juicer | **P0** | 不新开 MR；把新事实合流进在开的 `!46`（`push --force-with-lease` 到 `configs/lenovo-elden`） |
| 2 | droid-juicer | **P1** | 先判「16 件在 vendor 还是 modem」，再删描述里的无据因果句（"no longer contains / was rebuilt"） |
| 3 | stevia `!348` | **P1** | commit message 删/改「linked binary is byte-identical」句 → `--amend` → force-push 单分支；同修正报告 §7 的复跑块（含 `../home/…` 笔误） |
| 4 | phosh `#1329` | **P1** | 不动作（用户已裁「不更正」）；若 guidog 追问，回一句 `that's stevia#128`。仓内草稿补注释：`#128` 在 phosh 命名空间会解析到 phosh#128 |
| 5 | stevia | P2 | 用 `format-patch -1 86aac6e` 重导仓内 `.patch`，使「重放=线上」（现 `.patch` 是 `Closes:` 旧版） |
| 6 | stevia | P2 | 是否补 `versions/send-approvals.tsv` 一行（本件走的是会话内授权，不是 `send-approval.sh`） |
| 7 | droid-juicer | P2 | 描述压到 ≤1200 字符（现 1420） |
| 8 | phosh / stevia | P2 | 两份备料文件各补一段「撤销路径」（删 note id / close MR + 删分支 / revert），并写清「页面可撤、信息不可撤」 |

## 6. 报告自身的可复现索引（本轮实跑）

```bash
# 死代码三条判据
git -C build/sync-stevia-20261129 grep -n on_keypad_symbol_pressed 9ef1759f5bc5
git -C build/sync-stevia-20261129 show 9ef1759f5bc5:src/pos-keypad.c | grep -n "signals\[\|g_signal_new"
git -C build/sync-stevia-20261129 show 9ef1759f5bc5:src/ui/input-surface.ui | grep -n PosKeypad -A5
# 承接/风格
git apply --check <patch>; git am <patch>; python3 .gitlab-ci/check-style.py --sha HEAD
# 等效性（正确做法：同一 _b、同一目录、强制重编）
meson setup _b --cross-file=…/cross-aarch64-stevia.ini -Dgtk_doc=false -Dman=false
ninja -C _b && cp _b/src/phosh-osk-stevia /tmp/base && git apply <patch> && touch src/pos-input-surface.c && ninja -C _b
cmp /tmp/base _b/src/phosh-osk-stevia   # 本轮实测：不同（2269824 vs 2271664）
# 线上只读
glab api --hostname gitlab.gnome.org 'projects/19269/merge_requests/348'
glab api --hostname gitlab.gnome.org 'projects/16747/issues/1329/notes?per_page=100&sort=desc'
glab api --hostname gitlab.gnome.org 'projects/16747/issues/128'
git ls-remote https://gitlab.com/mobian1/droid-juicer.git 'refs/merge-requests/4*'
# 风格门（四份文本 + 一枚补丁）
python3 scripts/msg-style-check.py <patch>            # GREEN rc=0
python3 scripts/msg-style-check.py /tmp/tx-*.txt      # rc=1（内核口径越界，逐条已判读）
python3 -c "import tomllib; …"                        # 5 组 / 16 件
```

## 7. 建议发送顺序（给父会话）

1. **不新发任何东西**（stevia `!348`、phosh note 已在线上，droid-juicer 有 `!46` 在开）。
2. **先修 stevia `!348` 的假证据句**（amend + force-push 单分支）——它在别人眼皮底下，且是最容易被一句话反驳的。
3. **再合流 droid-juicer**：判来源 → force-with-lease 更新 `configs/lenovo-elden` → `!46` 留 3 行说明（这是本轮唯一「将来要发」的动作）。
4. **phosh `#1329` 静置**（等 guidog；超过 ~24 h 无回再考虑一句收敛，且需批准）。
5. G-E3 固件许可：等用户裁决路线，裁决前不写稿。
