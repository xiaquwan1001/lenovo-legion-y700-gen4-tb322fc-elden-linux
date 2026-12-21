# aw88461 v2 改稿独立复核 —— 2026-12-12 12:1x 三处改动（只读重跑）

> 复核者：verify-worker（独立会话，只读；只认自己重跑的读数）
> 被审对象：`patches/upstream/aw88461-v2-20261220/`（README.md / PLAN.md / BOARD-TEST.md / series/0000–0011）
> 对照：`README.md` §4.1 的三条声明、`BOARD-TEST.md` §3/§3.1、`reports/aw88461-marco-review-r82-20261212.md` §3、
> `reports/dpu-hang-evidence-20261212.md` §3
> 时间：2026-12-12 12:2x–12:4x CST。**未改动任何被审文件**；唯一新增产物 = 本报告 + `logs/dry-run-20261212-121433.txt`（SEND.sh 自己写的 dry-run 日志）。
> 计数：**PASS 24 / FAIL 4 / 不可核 4**。

## 0. 一句话结论

三处改动的**主体都真实落地了**（0007 数值确实回到 10 ms / 100 ms 且零数值改动；cover 确实重写成 3 段；G1 tree、G5、G10 都独立复现）。
**4 条 FAIL 全部集中在「自我描述与实件不符」**：cover 里没有 `0x0311`、cover 词数 247 不实、README §4.1 把披露位置写成「§4」而实际在 §3.1、cover 的「fixes carry Fixes: tags」对 0005 不成立。**没有发现「声称改了但件没改」的实质回退。**

## 1. 判据矩阵

| # | 判据 | 期望 | 实测 | 判定 |
|---|---|---|---|---|
| A1 | 件数 | 12（cover+11） | 12，cover 首位 | PASS |
| A2 | 编号/Subject 前缀 | `[PATCH v2 NN/11]` NN=00..11 | 12/12 逐条对上 | PASS |
| A3 | SoB 数 | 每封 =1 | 12/12 =1 | PASS |
| A4 | 纯 ASCII | 12/12 | `grep -P '[^\x00-\x7F]'` = 0 命中 ×12 | PASS |
| A5 | 无 `TODO(` | 0 | 0 | PASS |
| A6 | AI 披露在 tearline 之下 | 12/12 | 披露行 > 首个 `---` 行，12/12 | PASS |
| A7 | mailinfo / 收件面 / 无线程头 | 全过 | SEND.sh 段 3/4/6 全 ✓（CC 含 linux-sound + marco_giunta） | PASS |
| A8 | dry-run RCPT | 132 | **132**（我的 121433 与 12:11 的 121121 除 Date/Message-ID 外逐字节同） | PASS |
| A9 | SHA256SUMS 自洽 | 全 OK | `sha256sum -c`：18/18 OK + series 12/12 OK | PASS |
| B1 | G1 `git am` 正向落地 | rc=0 / tree `d7d447e56942…` | **rc=0**，11 commits，`HEAD^{tree} = d7d447e56942dd1f623862880a6572be8360f6b9`（= README 声明） | PASS |
| C1 | 最终 tree `stop()` 静音等待 | 10 ms | `usleep_range(AW88461_10000_US, AW88461_10000_US + 500);` | PASS |
| C2 | 最终 tree PLL 轮询上限 | 100 ms | `regmap_read_poll_timeout(..., AW88461_2000_US, AW88461_100000_US);` | PASS |
| C3 | 0007 数值改动 | 0 | 12 组延时/轮询**数值元组** base == 0006 == 0007 == HEAD（逐项相等） | PASS |
| C4 | 0007「只多 enum + 名字替换」 | 0 非命名改动 | 数值 0 改动；但另有 **9 处 `usleep_range` 上界**由字面量改成 `base + slack` 表达式（1000+200 / 2000+500 / 10000+500 等，值完全相同）+ 新增 `#define AW88461_FADE_STEP 64` | PASS（附注：不是字面意义的「纯改名」，但无值变化） |
| C5 | 无 5 ms 残留 | 无 | `grep AW88461_5000_US` = 0；enum 为 100/500/1000/2000/10000/20000/100000 | PASS |
| D1 | cover `0x0211` 语境（手动 I2SEN=0） | 写清 | cover:16-18「With the bit held clear, SYSST read 0x0211 (NOCLKS clear)…」；r82 §3.3「另一次更严的对照（I2SEN 全程保持 0）：SYSST 全程 `0x0211`」 | PASS（附注：未点明「寄存器级 poke、未打本系列的核」，r82 §3.3 判读 3 明确要求「报告里必须这样写」） |
| D2 | cover `0x0311`（播放中）写清 | 出现并写清 | **cover 全文 0 命中**：`grep '0x0311' series/0000-cover-letter.patch` → 仅第 17 行命中 `0x0211`，无 `0x0311` | **FAIL** |
| D3 | 「SWITCHING came up only after…」有实测支撑 | 有 | r82 §3.3 逐字：`before I2SEN=1: 0x0211 SYSCTRL 0x7200` → `wrote 0x04 = 0x7240` → `t00 0x01: 0x0311`；更严对照里 bit8 全程 0 | PASS |
| D4 | cover「mute stays 10 ms / PLL wait 100 ms」 | 与 tree 一致 | cover:24-25 ↔ C1/C2 实件一致 | PASS |
| D5 | dvdd dummy regulator 句有上机日志支撑 | 有 | BOARD-TEST.md:44 逐字 `aw88461 9-0034: supply dvdd not found, using dummy regulator`（+ `9-0037` 同句）；语义与 `_devm_regulator_get_enable()` 一致 | PASS（原始 dmesg 未落盘，见 §3） |
| D6 | cover「Board test: same tree and .config…」 | 可核 | BOARD-TEST §1：测试树 = 在机核**同源** `lts-74 @06781135f` + `aw88461.c` 整文件替换 + `git apply 0001`；`fastboot boot` 零写盘 | PASS（「same tree」措辞略宽：二进制 ≠ 提交件，见 §3） |
| E1 | G5 msg-style | 12/12 GREEN | **12/12 VERDICT: GREEN**（cover：正文 25 行 / 最长 73 列 / **3 段**） | PASS |
| F1 | README §4.1-1：0007 只命名 + enum 补 `10000_US`/`100000_US` | 成立 | enum 第 61/63 行确有 `AW88461_10000_US`、`AW88461_100000_US`；C1–C5 全对上 | PASS |
| F2 | README §4.1-2：cover 426 → **247 词**、3 段、`0x0211`/`0x0311` 分开写清 | 成立 | 词数：改前（commit `26c68241d7` 版）**423**，改后 **260**（同法：Subject 空行后到 `Qianhui Xu (11):` 前的空白分隔 token，含 5 个 `- ` 项目符号；去掉符号 = 255）；3 段 ✓；`0x0311` ✗ | **FAIL**（247→260 差 13；426→423 差 3；`0x0311` 不存在） |
| F3 | README §4.1-3：12:11 复跑门读数 | 可复现 | G1 ✓（B1）、G5 ✓（E1）、G10 ✓（A8）、G2 ✓（G1 表见下）；G3/G4 我未复跑 | PASS（G3/G4 记「未复跑」） |
| G1 | G2 checkpatch `--strict` | 0 errors ×12 | 绝对路径/切到目录内：**0 errors 0 checks ×12**；4 封（0001–0004）各 1 条 `WARNING: Unknown commit id '2f1e8c7f7cd3' / 'e316e097ee60'` = README 说的「4 封」（README 写「0 warnings」略不准，但已点名该提示） | PASS（附路径坑，见 §3） |
| H1 | README §4.1-1「`BOARD-TEST.md` §4 已注明」 | 位置对 | 实际在 **§3.1「与提交件的差异」**；§4 是「未做 / 观察」，无 5 ms/20 ms 内容 | **FAIL**（引用定位错） |
| H2 | cover「the fixes carry Fixes: tags」 | 5 枚 fix 都有 | 只有 0001/0002/0003/**0004** 有 `Fixes:`；**0005（DVDD）没有**（r82 §4 第 4 条写的是「每枚真 bugfix 补 Fixes:」） | **FAIL**（轻微：4/5，属评审可挑的措辞） |
| H3 | 12:1x 改动是否已提交 | — | `git status`：README/PLAN/BOARD-TEST/SHA256SUMS×2/0000/0007/0008/0009/0010/0011 = **M（未提交）**，外加 3 个未跟踪 dry-run 日志 | 记录（README 未声称已提交，不计 FAIL） |

## 2. 关键原始读数（可复制复现）

```console
$ cd patches/upstream/aw88461-v2-20261220 && bash SEND.sh | tail -6
== 8) dry-run
  RCPT 行数: 132
  dry-run 通过 ✓（日志 logs/dry-run-20261212-121433.txt）
RC=0

$ git worktree add --detach /tmp/verify-aw88461-v2-1212 f8943fa8851c   # 在 ~/elden-cache/build/elden-tree
$ cd /tmp/verify-aw88461-v2-1212 && git am --keep-cr .../series/000[1-9]-*.patch .../series/001[01]-*.patch
RC=0
$ git log --oneline f8943fa8851c..HEAD | wc -l
11
$ git rev-parse HEAD^{tree}
d7d447e56942dd1f623862880a6572be8360f6b9      # = README §2 G1 声明

$ git show 234b97f211be -- sound/soc/codecs/aw88461.c | grep -E '^\+.*(usleep_range|poll_timeout|_US|FADE_STEP)'
+#define AW88461_FADE_STEP	64
+	AW88461_10000_US	= 10000,
+	AW88461_100000_US	= 100000,
+	usleep_range(AW88461_10000_US, AW88461_10000_US + 500);          # ← stop(): 10 ms
+				       AW88461_2000_US, AW88461_100000_US);  # ← PLL: 100 ms
...
```

数值元组比（base vs 0006-parent vs 0007 vs HEAD，12 组全部 `True`）：

```
base vs 0007-parent equal: True 12 12
0007-parent vs 0007  equal: True
FINAL delays/polls: [('usleep',(1000,1200)), ('usleep',(1000,1200)), ('usleep',(2000,2500)),
 ('usleep',(2000,2200)), ('usleep',(10000,10500)), ('usleep',(1000,1200)),
 ('usleep',(2000,2200)), ('usleep',(1000,1200)), ('usleep',(1000,1200)), ('usleep',(2000,2500)),
 poll 2000/100000, poll 2000/20000]
```

隔离 0007 自身（把宏展开回数值后 diff），残留行只有 10 处，全部非值改动：

```
ISOLATED-0007 NORM DIFF LINES: 31
+#define 64	64                                   # ← #define AW88461_FADE_STEP 64（改名新增）
-usleep_range(1000, 1200);  +usleep_range(1000, 1000 + 200);      ×5
-usleep_range(2000, 2500);  +usleep_range(2000, 2000 + 500);      ×2
-usleep_range(10000, 10500); +usleep_range(10000, 10000 + 500);   ×1
-usleep_range(2000, 2200);  +usleep_range(2000, 2000 + 200);      ×1
```

cover 计数（同一脚本，前后两版）：

```
26c68241d7（改前）prose words: 423 | paragraphs: 3
工作树（改后）  prose words: 260 | paragraphs: 3      # 去项目符号 = 255
$ grep -c '0x0311' series/0000-cover-letter.patch     # 0
$ python3 scripts/msg-style-check.py series/0000-cover-letter.patch
   长度: 正文 25 行(不含 1 行 trailer) / 最长行 73 列 / 3 段
   VERDICT: GREEN
```

## 3. 两个「门读数会骗人」的坑（本次实测发现）

1. **checkpatch 相对路径假红（1E ×11 封）**：从仓库根用 `patches/.../series/0005-….patch` 调用时报
   `ERROR: trailing whitespace … +-- `（把 mail 的签名分隔行 `-- ` 当新文件内容）。根因在
   `scripts/checkpatch.pl:1342` 的 `git_is_single_file()`：本仓 **git 跟踪着这些 .patch**，于是 `$file=1`
   ⇒ 走 `diff -u /dev/null <patch>` 分支，把整封邮件当「新增源码文件」检查（47 行 checked vs 正确 16 行）。
   改用**绝对路径**或 `./` 前缀、或 `cd` 进目录用裸名 ⇒ 恢复邮件模式，**0 errors**。
   ⇒ README 的 G2 读数成立，但复现命令必须写绝对路径，否则下次会假红。
2. **cover 的「实测」口径比二进制实际更宽**：cover 的 Board test 段没有一句提示「上机二进制是 5 ms / 20 ms 版」。
   `README.md` §4.1-1 与 `BOARD-TEST.md` §3.1 内部披露了，但**发出去的信里没有**；配合 cover 自己写的
   「the mute before TXEN off stays 10 ms and the PLL wait 100 ms」，维护者会合理以为这组读数是提交件的。
   这是本稿**唯一的实质对外风险**（非捏造，属披露缺口）。
3. 原始产物层：仓内**没有** dmesg / 寄存器读数的原始落盘（`grep -rn 'supply dvdd not found' out/` 空；
   全仓只有 BOARD-TEST.md 与会话记录里的引用），故 D5 的「上机日志」只能核到「报告自述 + 会话读数」，
   不能核到原始 dmesg 文件 —— 记「不可核」而非 PASS 更强。

### 3.1 派工单里的一条对照源不匹配（记录，非件的问题）

派工单要求「对照 `reports/dpu-hang-evidence-20261212.md` **§3**」，但该报告 §3 是 *DPU 卡死的最小判别实验方案*
（`fastboot boot` cmdline / 心跳探针 / IRQ 计数），**与 cover 的音频事实（I2SEN、0x0211/0x0311、dvdd）无任何交集**；
§5（11:3x 复核追加）讲的是串口日志能否当复位目击器，同样无关。故 D1–D4 的逐句对照只能落在
`aw88461-marco-review-r82-20261212.md` §3 + `BOARD-TEST.md` §3 上 —— 这两份我逐句核过（矩阵 D1–D6）。

## 4. 未复跑项与原因

| 项 | 原因 |
|---|---|
| G3 编译 `W=1` aw88461.o | 需完整 kbuild（写盘 + 长时），超出本次「只读 + 只跑门禁」范围；本稿三处改动不触 C 语义（C3/C4 已证） |
| G4 `dt_binding_check` | 0001 字节未变（SHA256SUMS OK），REAME 也自认未重跑；不重复付代价 |
| 上机播放回归 G11 全部读数 | 需 `fastboot boot` 设备；本轮只读不改设备。只有报告自述（BOARD-TEST §3） |
| `--request` / `SEND.sh --yes` / push | 明确禁止（只备料） |

## 5. 给父会话的最小修正清单

1. `README.md:84` → 词数 247 改 **260**（或「约 250」），删掉「`0x0211`/`0x0311` 分开写清」或**在 cover 里补 `0x0311`**
   （现文字只有 `0x0211`；`SWITCHING (bit 8)` 提到但没写值）。
2. `README.md:84` → 「`BOARD-TEST.md` §4 已注明」改 **§3.1**。
3. cover 第 1 段建议加一句「the build under test had the 5 ms / 20 ms delays; the posted series differs only there」，
   或把「Board test」改成「Board test of this driver on <board> (before the delay rename)」。
4. 0005 若视为 fix，补 `Fixes: e316e097ee60`；否则把 cover 的「the fixes carry Fixes: tags」改成「the first four」。
5. （流程）`scripts/checkpatch.pl` 的调用统一写绝对路径，避免 `git_is_single_file` 假红。
