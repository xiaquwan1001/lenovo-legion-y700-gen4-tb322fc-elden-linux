# aw88461 v2 发送门审计（只读复核）

- 日期：2026-12-12（UTC 04:2x）｜复核者：verify-worker（只读，独立重跑）
- 对象：`patches/upstream/aw88461-v2-20261220/`（cover + 11 枚，`series/` 下）与四道门
  （`SEND.sh` 静态门 + `send-rate` / `send-approval` / `send-preflight`）
- 边界：**没有**发信、**没有** `--yes`、**没有** `--request`、**没有**改仓内任何件。
  全部破坏性实验在 `/tmp/sgaudit/c1..c11`（原目录的 `cp -a` 副本）里做；
  `SEND.sh` 的 dry-run 也在副本里跑（原仓 `logs/` 是 **tracked** 目录，原地跑会新增未跟踪件）。
- 补丁内容不在本报告范围（另有 lane）。`reports/aw88461-v2-review-verify-20261212.md` 未读、未重复。

---

## 1 PASS/FAIL 矩阵

判据逐条重跑，命令写在「证据」列。基线 dry-run（副本）`bash SEND.sh` → **rc=0 / RCPT 132 / Result: OK ×12**。

| # | 判据 | 期望 | 实测 | 判定 | 证据 |
|---|---|---|---|---|---|
| 1a | 件数 12 + cover 在首位 | 红则退 | `cover 在首位 ✓`，12 件 | PASS | `SEND.sh:25-26`；dry-run 输出 |
| 1b | 12 封 Subject 前缀 `[PATCH v2 NN/11]` | 逐封核对 | 00/11…11/11 全对 | PASS | `SEND.sh:28-37`；阴性控制 c2 真红 |
| 1c | `TODO(` 未清不得发 | 有则红 | `无 TODO( ✓` | PASS | `SEND.sh:40-42`；c3 真红 |
| 1d | CC 必含 linux-sound | 缺则红 | ✓ | PASS | `SEND.sh:46`；c10 真红 |
| 1e | CC 必含 marco_giunta@outlook.it | 缺则红 | ✓ | PASS | `SEND.sh:47`；c1 真红 |
| 1f | TO 必须是 broonie | 否则红 | ✓ | PASS | `SEND.sh:48`（常数自检，非真门，见 §5） |
| 1g | 件内不得出现 awinic.com | 有则红 | ✓ | PASS | `SEND.sh:49`；c11 真红 |
| 1h | 无线程头（In-Reply-To/References） | 有则红 | ✓ | PASS | `SEND.sh:53`；c6 真红 |
| 1i | 每封 SoB=1 | ≠1 则红 | 12/12 = 1 | PASS | `SEND.sh:59-60`；c5 真红（SoB=0） |
| 1j | 披露行号 **>** 首个 `---` | 当前实现口径 | 12/12 满足 | **FAIL（口径本身错，见 §3）** | `SEND.sh:61-62`；c7 证反向 |
| 1k | 纯 ASCII | 有非 ASCII 则红 | 12/12 纯 ASCII | PASS | `SEND.sh:63`；c4 真红（`°`） |
| 1l | `git mailinfo` 逐封可解析 | 失败则红 | 12/12 OK | PASS（但门实际不会红，见 §5） | `SEND.sh:69-71`；垃圾件 rc=0 |
| 1m | dry-run 的 **RCPT 数 = 12×11 = 132** | 132 | **132**（unique 11 × 12 封） | **未断言 ⇒ FAIL** | `SEND.sh:87` 只 `grep -c` 打印；c8 去掉 perex 后 **120 仍 rc=0** |
| 1n | dry-run 成功 | rc=0 | rc=0，`Result: OK` ×12 | PASS | 副本 `logs/dry-run-20261212-121748.txt`；原仓 `…-110831/…-121433.txt` 亦 132 |

计数：**PASS 12 / FAIL 2**（1j、1m）。另 1f 记为「自检常数」不计门。

---

## 2 阴性控制（全部真跑，退出码 + 原始报错行）

每条 = `cp -a` 副本 + 单点破坏 + `bash SEND.sh`（无 `--yes`）。

| 控制 | 破坏 | rc | 原始报错行 |
|---|---|---|---|
| c1 | CC 去掉 marco_giunta@outlook.it | 1 | `❌ CC 缺 marco_giunta@outlook.it` |
| c2 | 0011 Subject `11/11` → `12/11` | 1 | `❌ 第 11 封 subject 编号/版本不对（期望前缀 '[PATCH v2 11/11] '）` |
| c3 | 0004 正文插 `TODO(board): …` | 1 | `series/0004-…patch:13:TODO(board): …` + `❌ 件里还有 TODO( 标记（先补上机读数再发）` |
| c4 | 0006 正文插 `25 °C` | 1 | `❌ series/0006-…patch 非 ASCII` |
| c5 | 0009 删掉 Signed-off-by | 1 | `❌ series/0009-…patch SoB=0` |
| c6 | cover 加 `In-Reply-To:` | 1 | `❌ 带线程头（v2 走新线程）` |
| c10 | CC 去掉 linux-sound | 1 | `❌ CC 缺 linux-sound` |
| c11 | 0002 加 `Reported-by: someone@awinic.com` | 1 | `❌ 补丁里出现 awinic.com 地址（PITFALLS #808 退信源）` |
| **c7** | **把 cover 披露移到 tearline 之上（= AGENTS.md ① 要求的布局）** | **1** | **`❌ series/0000-cover-letter.patch 披露不在 tearline 下`** |
| **c8** | **CC 去掉 perex@perex.cz（非 marco / 非 linux-sound）** | **0** | `RCPT 行数: 120` → `dry-run 通过 ✓` |

⇒ 8 条按设计真红；c7 证明门 5 把**合规布局**判红；c8 证明「132」是打印值、不是门。

---

## 3 AI 披露门的语义矛盾（重点）

### 3.1 mailinfo 实测

```
$ git mailinfo msg patch < series/0000-cover-letter.patch      # v2
→ msg 47 行；grep -n 'AI-assistance' msg → 无（grep rc=1）
$ git mailinfo msg3 … < patches/upstream/aw88461-20261201-v3/0000-cover-letter.patch
→ msg3 32 行；24:*** AI-assistance disclosure ***（rc=0）
12/12 枚 v2：全部 LOST-DISCLOSURE（披露在首个 `---` 之后被截掉）
```
v3 cover 披露在 29 行、tearline 在 38 行（**之上**）；v2 cover 披露在 54 行、tearline 在 53 行（**之下**）。

### 3.2 真正发出去的邮件里有没有？（本地 sink 实测，无网络）

用 `git send-email --smtp-server=/tmp/sgaudit/sink.sh`（smtp-server 给**程序路径**时 git 直接 exec 它，
不建连），把 cover / 0004 各投一份到本地文件：

```
cover 3139 B / 66 行：59:*** AI-assistance disclosure ***   （body 里，`---` 后 4 行）
0004  第 17 行 `---`，18:*** AI-assistance disclosure ***，23 行又一个 `---`，48 行 `-- `
```
源码佐证 `git-send-email:1987-2000`：正文 = 头块后**逐行 `$message .= $_`**，不做 tearline 裁剪
（send-email 根本**不调用** mailinfo，`grep mailinfo git-send-email` 无匹配）。

### 3.3 结论

- **收件人在邮件正文里看得到**披露（原样字节，未被折叠成签名：`-- ` 在更后面）。
  「mailinfo 会截掉 ⇒ 收件人看不到」这个说法**只对一半**：截断发生在**读**（`git am` / b4 / patchwork
  的 commit-message 视图），不发生在**发**。
- 真正的损失面 = **提交历史**：这 12 枚一旦被 `git am` 收下，commit log 里**没有** AI 披露；
  lore 上可见、patchwork 的 commit message 字段不可见。
- **错的是 SEND.sh 门 5**（`SEND.sh:62` 的 `-gt`），不是「开头披露」那条规则：
  - `AGENTS.md:32`「外发三件前提 ① 开头披露 AI 辅助」；
  - v3（已发出的那一版）披露在正文内，且 `patches/upstream/aw88461-20261201-v3/SEND.sh:70-71`
    的注释就是「**cover 在正文内**」——v2 把门和位置一起改坏了，属回归；
  - `README.md:41` 的 G7 判据行（`披露行号 > 首个 ---`）跟着错，`README.md:92` 未同步。

### 3.4 最小修法（只给判据与行号，未动手）

1. `SEND.sh:62`：`[ "$d" -gt "$t" ]` → `[ "$d" -lt "$t" ]`（即「披露必须在胎线**之上**/正文内」）。
2. 12 枚把披露块移到 `Signed-off-by:` **之前**（块 = 5 行，`*** AI-assistance disclosure ***` 起）：

   | 件 | 披露块行 | 移到（SoB 行）之前 |
   |---|---|---|
   | 0000 | 54-58 | 52 |
   | 0001 | 17-20 | 15 |
   | 0002 | 21-24 | 19 |
   | 0003 | 21-24 | 19 |
   | 0004 | 14-17 | 12 |
   | 0005 | 14-17 | 12 |
   | 0006 | 20-23 | 18 |
   | 0007 | 16-19 | 14 |
   | 0008 | 17-20 | 15 |
   | 0009 | 13-16 | 11 |
   | 0010 | 14-17 | 12 |
   | 0011 | 13-16 | 11 |

   搬完把 patch 里那**第二个 `---`**（如 0004 的第 18 行）删掉，否则 tearline 重影。
3. 同步 `README.md:41`（G7 判据改 `披露行号 < 首个 ---`）与 `README.md:92`（门数，见 §5）。
4. **影响面已实测为 0 副作用**（用 c7/c9 副本量过）：
   - `scripts/msg-style-check.py` 对 c7 cover：`3 段 / VERDICT: GREEN`（披露段按样板剔除，
     见 `msg-style-check.py:105-109,483-519`）；与搬前读数逐字相同。
   - `checkpatch.pl --strict --no-tree` 对 c9 的 0004：与搬前输出 **diff 为空**（仅既有的
     `WARNING: Unknown commit id 'e316e097ee60'`，README 已认作预期）。
5. 若用户裁定「披露就该留在提交历史之外」，那要改的是 `AGENTS.md:32` 与 v3 的写法，
   **不能两处同时存在且相反**——这是目前唯一需要人裁的点。

---

## 4 外三门（只读阅读 + 可离线跑的只读调用）

### 4.1 `scripts/send-preflight.sh`

- 门清单与 README 说的「G1..G6」不一致：脚本头注释写 **G1–G8**（G7 blob-drift 默认不跑、
  G8 send-rate 默认硬门），却自称「七道门」(`:9`)。G1 apply / G2 patch-claim / G3 checkpatch
  / G4 mail-rcpt / G5 msg-style / G6 mail-sub / G8 send-rate。
- **对 v2 直接不可用**：`:194` 只 glob `$SERIES/*.patch`，v2 的 12 枚在 `series/` 子目录
  ⇒ `:195` `no .patch files in …` **rc=2**。实测 glob 计数：`ls .../aw88461-v2-20261220/*.patch` = 0，
  `series/*.patch` = 12。（未执行脚本本体：它在 `reports/artifacts/send-preflight/` 落 receipt，
  且 G4 会做 SMTP RCPT 探测，超只读边界；判据是 `:193-195` 的确定分支。）
- **它不消费 receipt，它产 receipt**。消费方是 `patches/upstream/SEND-TEMPLATE.sh:46-58`
  （① 有 `PREFLIGHT_OK <系列名>` 行；② 全文无 `VERDICT: FAIL`；③ 时间戳 < 24 h），
  再加 `:61-73` 批准闸、`:75-87` 频率闸。**v2 的 SEND.sh 里这三道一个都没有**（见 §5）。

### 4.2 `scripts/send-approval.sh`

- 指纹 = 投出件各自 sha256 升序再 sha256（`:133-146`）。**有效期：没有**。
  `approved_utc` 不参与判据；24 h 只在 `--request` 生成的摘要里做 `⚠ 已过期` **提示**（`:345-349`），
  不拦。
- **指纹不含 `SEND.sh` 本身**：`collect_artifacts`（`:109-131`）只从 `send <spec>` 行或
  `$SERIES_DIR/*.patch` 取件。⇒ 批准后**改 CC / 加 `--no-pace` / 改 TO 都不会让批准失效**；
  而 CC 正是 marco 那次出错的字段。
- **对 v2 直接不可用**：v2 的 SEND.sh 没有 `send` 行（实测 `sed` 抽取 **count=0**），
  fallback `ls $SERIES_DIR/*.patch` 也是 0（件在 `series/`）⇒ `do_request:305` 前一步
  `die` **rc=2「没有可投出件」**。现跑 `--status`（只读）：`status: no-approval`、**rc=1**。
  台账里 aw88461 只有一行 `aw88461-followup-20261210 | approved | 36fff6f6… `（12-11 那批，已被 v2 取代）。

### 4.3 `scripts/send-rate.py` —— 族名会用错（**README/SEND.sh 的指示是反的**）

`series_family`（`:198-209`，`VOLATILE = -(v\d+|sent|r\d+|prep)(-[\w.]+)?$`，`:105`）实测：

```
aw88461-v2-20261220            -> family:aw88461            ← 目录名
aw88461-followup-v2-20261220   -> family:aw88461-followup   ← README 要求写的名字
```
台账真值（`versions/send-log.tsv`）：`2026-11-30` / `2026-12-01` 两次投递的键是 **`family:aw88461`**；
`2026-12-11T03:58:26Z` 的 follow-up 是 **`family:aw88461-followup`**。现跑：

```
--series aw88461-followup-v2-20261220 --date 2026-12-20 … → ❌ 拒发 rc=1
    PACE family:aw88461-followup：同系列族 aw88461-followup-20261210 已发过（12-11T03:58Z）
--series aw88461-v2-20261220          --date 2026-12-20 … → rc=0（family:aw88461 clear，
    linux-sound 窗口 1/2）
```
即：① `README.md:§3.0` 与 `SEND.sh:94-96` 声称「写目录名会得到 `family:aw88461-v2`（新族）」
是**事实错误**——`-v2` 会被 `VOLATILE` 剥掉；② 按它写的名字反而把 11-30/12-01 两版**排除**在族间隔层外，
且 12-20 当天会 **PACE-BLOCKED**，只能加 `--no-pace` 才 clear —— 而 `--no-pace` 把**窗口层 + 间隔层一起关掉**
（`send-rate.py:47`），正是它想防的事；③ `send-approval` 的 `rate_gate` 用
`--from-send-sh` 推族名（`send-rate.py:753`：`Path(...).parent.name` = 目录 basename）⇒ 自动门用
`family:aw88461`，人工指令用 `family:aw88461-followup`；`SEND-TEMPLATE.sh:120` 的 `--record --series "$SERIES"`
又记账到目录名 ⇒ **记账键与检查键错配，下一版会被静默放过**。
需人裁：v2 到底属于 `aw88461` 族（我倾向，语义上就是同一系列的 v2）还是 `aw88461-followup` 族。

---

## 5 声明 vs 实现 / 死门清单

`README.md:92` 写「SEND.sh 内含 **9 项静态门**」。实测：**9 是段落号，不是静态门数**。
静态内容门 = 1)→6) 共 **6 个小节、12 条断言**；7) 凭据预检（仅 `--yes`）、8) dry-run、9) 真发。

| 位置 | 问题 | 性质 |
|---|---|---|
| `SEND.sh:87` | `grep -c '^RCPT TO:'` 只**打印**「RCPT 行数」，不断言 132 | 声明了没检查（c8：120 仍 rc=0） |
| `SEND.sh:62` | 要求披露在胎线**之下**（`-gt`） | 判据反向（c7） |
| `SEND.sh:40` | `grep -v '^$'` 恒为空过滤（`grep -n` 带文件名从不输出空行） | 死代码 |
| `SEND.sh:69-71` | `git mailinfo` 对垃圾/截断件仍 **rc=0**（仅空输入 rc=1） | 近乎死门（实测 garbage rc=0、truncated rc=0、plain-text rc=0） |
| `SEND.sh:93-99` | 三道外门只在 **dry-run** 打印；`--yes` 路径（`:103-109`）不读 receipt、不查批准、不查频率 | 声明了没强制（对照 `SEND-TEMPLATE.sh:45-87`） |
| `SEND.sh:48` | `[ "$TO" = broonie ]` 与上面刚赋的常数比 | 是防手滑自检，不是门 |
| `SEND.sh:82,105` | 12 封**单次** `git send-email`；只查 `rc`，无模板的逐封 `Result: 250 ×1`（`TEMPLATE:116-118`）与发后 `--record`（`:120`） | 中途失败时无法判定哪几封已出、重跑会重投（#803 面只剩 rc 兜底） |

补充证据完整性：`sha256sum -c SHA256SUMS.series` = **12/12 OK**；但工作区是脏的
（`git status` 有 10 项 M，含 README/SHA256SUMS/series/0000,0007-0010）——即被审的这套件**尚未提交**。

---

## 6 需父会话/用户裁定

1. **披露位置二选一**：改门（+搬 12 件）还是改 `AGENTS.md:32`。现状自相矛盾，且发出去后
   commit log 无披露（§3）。
2. **族名**：`aw88461` vs `aw88461-followup`（§4.3）；定了要同时改 README、SEND.sh 注释与
   `--record` 的 `--series`。
3. **v2 的目录布局与三门不兼容**：`send-preflight` rc=2、`send-approval --request` rc=2。
   要么把 12 件放回系列根目录（或给两脚本加 `series/` 支持），要么承认这两门对 v2 不可用。
4. **v2 的 SEND.sh 绕开三门**：`bash SEND.sh --yes` 不谈 receipt/批准/频率即可发。
   要么按 `patches/upstream/SEND-TEMPLATE.sh` 重做，要么接受「门只是人工纪律」。

---

## 7 复现命令

```bash
# 基线 dry-run（副本，避免在 tracked logs/ 里新增件）
cp -a patches/upstream/aw88461-v2-20261220 /tmp/sgaudit/base && cd /tmp/sgaudit/base && bash SEND.sh

# 阴性控制（每条一个副本；破坏点见 §2 表）
cp -a /tmp/sgaudit/base /tmp/sgaudit/cN && cd /tmp/sgaudit/cN && bash SEND.sh; echo "rc=$?"

# 披露可见性（本地 sink，不建连）
printf '#!/bin/sh\nexec cat >> /tmp/sgaudit/captured-mbox.txt\n' > /tmp/sgaudit/sink.sh; chmod +x /tmp/sgaudit/sink.sh
git send-email --confirm=never --no-annotate --smtp-server=/tmp/sgaudit/sink.sh \
  --to=test@example.invalid --cc=test2@example.invalid series/0000-cover-letter.patch
grep -n 'AI-assistance' /tmp/sgaudit/captured-mbox.txt

# 族名
python3 -c "import importlib.util as u;s=u.spec_from_file_location('r','scripts/send-rate.py');m=u.module_from_spec(s);s.loader.exec_module(m);print(m.series_family('aw88461-v2-20261220'), m.series_family('aw88461-followup-v2-20261220'))"
python3 scripts/send-rate.py --check --date 2026-12-20 --to broonie@kernel.org --cc "…" --series aw88461-followup-v2-20261220
bash scripts/send-approval.sh --status --series patches/upstream/aw88461-v2-20261220   # rc=1 no-approval（只读）
```
