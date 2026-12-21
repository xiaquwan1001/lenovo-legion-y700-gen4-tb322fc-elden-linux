# r57 lane A — Konrad 风格清单 P1 三处落实（#4/#5/#6，备料，零外发）2026-12-08

来源 = `reports/konrad-style-feedback-r55-20261208.md` §2 #4/#5/#6；派工 = `.pi/plans/2026-12-08-第五十七轮/PLAN.md`（判据 A）。
只改这三个补丁文件；未动已发系列（m8-mdss-v6）、外部件（qcom-camss-*）、`wcn7861-bt-v4-*`、`TASKS/`。

## 备份与回退

- 备份（原件，改前）= `out/konrad-p1-r57/`（保留原名）+ `sha256sums-before.txt` / `sha256sums-after.txt`。
- **回退一行**：`cp -a out/konrad-p1-r57/*.patch patches/upstream/wcn7861-bt-v5-prep-20261208/ && cp -a out/konrad-p1-r57/v5-*.patch patches/upstream/aw86927-v5-prep-20261207/`

| 件 | 改前 sha256（前 8 位） | 改后 sha256（前 8 位） |
|---|---|---|
| wcn7861 0001 | 83e0e130 | 8543f0b2 |
| aw86927 v5-0005 | febc997b | 43ff047a |
| aw86927 v5-0006 | 3a4afa86 | 0cb7a268 |

## 三处改前/改后

### #4 `wcn7861-bt-v5-prep-20261208/0001-…fallback.patch`（commit 正文，文件 84 → 82 行）

删掉解释 `btqca.c` 前缀拼接内幕的半句，只留 binding 侧事实（firmware-name 必填、否则回落 WCN7850 默认镜像）。

- 改前（4 行）：
  `firmware-name is mandatory for that pair: without it the driver would pick the WCN7850 default images hmtbtfw%02x.tlv and hmtnv%02x.bin, and btqca.c prepends the directory prefix itself, so the property holds bare file names.`
- 改后（2 行）：
  `firmware-name is mandatory for that pair: without it the driver loads the WCN7850 default firmware images.`

### #5 `aw86927-v5-prep-20261207/v5-0005-…patch`（diff 内注释，文件 141 → 137 行；hunk 头 `+49,14`→`+49,11`）

代码注释与 commit message 逐句重复 ⇒ 寄存器语义留在 commit message（**未删任何寄存器事实**：PLAYCFG1 bit5、PLAYCFG3 两步 stop、AUTO_BST bit4、BRK_BST_MD bit2、VBATCTRL bit6 全部仍在正文），代码注释压成一行。

- 改前（diff 内 5 行）：
  `/* On AW86937/AW86938, AUTO_BST remains at bit 4 of PLAYCFG3 while bit 2 is BRK_BST_MD. Playback is stopped by selecting PLAY_MODE_STOP in PLAYCFG3 and then issuing GO in PLAYCFG4, unlike AW86927's explicit STOP bit. */`
- 改后（1 行）：
  `/* AW8693X: bit 2 is BRK_BST_MD, keep clear during RAM playback. */`

### #6 `aw86927-v5-prep-20261207/v5-0006-…patch`（play() 行内注释，文件 256 → 252 行；hunk 头 `+370,30`→`+370,27`）

删「何时」（紧邻两行 `READ_ONCE(suspended)||!READ_ONCE(enabled)` 已写明），保留「为什么」半句（close 后再重启的后果）。同补丁 close()/devres/INIT_WORK 三处块注释未动。

- 改前（4 行）：
  `/* Ignore new effects while the chip is parked in standby (suspended) or while nobody has the device open: a queued effect would either fail or restart playback that close() already stopped. */`
- 改后（1 行）：
  `/* A queued effect would restart playback that close() already stopped. */`

## 门禁读数

1. `python3 scripts/msg-style-check.py`（各跑一次，改后）：
   - wcn7861 0001：**VERDICT: GREEN**，正文 8 行（不含 2 行 trailer）/ 最长 74 列 / 3 段，rc=0（#4 改的是正文，绿）。
   - aw86927 v5-0005：**VERDICT: RED，段落 4 > 3**（正文 15 行 / 71 列 / 4 段）。**改前同读数（RED，同 4 段）**——本轮只改 diff 内注释，checker 只读 `---` 前正文，读数与基线一致、未劣化；两段均为寄存器事实正文（判据 A4 要求保留），压段需重写寄存器叙述，超出本轮授权范围，留待下版重投时一并处理。
   - aw86927 v5-0006：**VERDICT: RED，段落 4 > 3**（正文 15 行 / 73 列 / 4 段）。同上，改前同读数。
2. wcn7861 `gate.sh`（pristine 树 `/tmp/pf-v4` @ fe6ff8d5d675c = v7.4-rc5，干净）：
   - `--selftest`：**SELFTEST PASS**（rc=0；突变后 `'firmware-name' is a required property` 必红）。
   - `--selftest-minitems`：**SELFTEST PASS**（rc=0；`firmware-name: ['nvm.bin'] is too short` 必红）。
   - 附带正跑：`./gate.sh /tmp/pf-v4` **GATE PASS**（rc=0，本 binding 零诊断）。
3. aw86927 `bash SEND.sh --dry-run`（只 dry-run）：**通过**，**7 封**（cover + 6），`7/7 OK`（mailinfo），末封 Subject = `[PATCH v5 6/6] Input: aw86927 - stop playback over suspend, close and shutdown`，rc=0。
4. aw86927 目录无 `gate.sh`（`ls` 确认），无 `--selftest` 可跑，如实记 SKIP。

## 汇总门

`bash .pi/plans/2026-12-08-第五十七轮/gate.sh --all` ⇒ **rc=0**（A1–A8 全 ok）。

## 下一版重投前还剩哪些没处理（对照 r55 §2 #1–#8）

- **#1**（elden camera-PM 注释 6 行块）与 **#2**（同补丁 commit 15 行叙述段）：本轮未动，`elden-dts-delta-v2-prep-20261206` 待压。
- **#3**（wcn7861 commit 里 `dt_binding_check passes…` 句）：本轮未动（不在 lane A 三处内），重投前删。
- **#5/#6 的 commit message 4 段问题**：风格门仍 RED（段落 4 > 3），重投前需把正文压回 3 段（寄存器事实不删）。
- #4/#5/#6 的点名词句：本轮已处理完。
- **#7**（m8-mdss-v6）：已发，不改；若 v7 再投时按建议缩。**#8**（qcom-camss-*）：外部件，仅作反面样例。

## 零外发声明

**本轮零外发**：未运行任何 `SEND.sh --yes` / `git send-email`（真发）、未发邮件/回信/issue/PR；SEND.sh 仅 `--dry-run`。
