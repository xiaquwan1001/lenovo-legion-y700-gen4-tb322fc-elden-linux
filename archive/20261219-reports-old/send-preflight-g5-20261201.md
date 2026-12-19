# send-preflight 接入 G5 msg-style 风格门（2026-12-01）

任务：把已存在的 `scripts/msg-style-check.py`（三态 rc：0 绿 / 1 红 / 2 warn）接进投递预检
`scripts/send-preflight.sh`，成为第五道门 **G5**。口径 = Konrad Dybcio 原话，规则书
`.pi/skills/upstream-kernel-style/SKILL.md`（`AGENTS.md` 风格硬线）。

写入范围：`scripts/send-preflight.sh`、本报告。**未 commit、未发信、未改其它脚本、
未改 `patches/upstream/**` 内容、未派二级代理。**

---

## 1. 改动点

### 1.1 新增 G5 门（逐枚补丁）

在 G3 之后、与 G3 同循环体里逐枚补丁跑：

```
$ python3 scripts/msg-style-check.py <patch>
```

判据取该工具自己的 `VERDICT:` 行（不用 rc 猜，因为 rc=2 同时表示「仅 warn」与「环境错误」）：

| msg-style 判定 | G5 行为 | 计入 verdict |
| --- | --- | --- |
| `VERDICT: RED` | `[FAIL] G5 msg-style 判红` + 判红项原文（`RED:` 行，最多 10 行）进 stdout 与 receipt | **是**（整轮 `PREFLIGHT_FAIL`） |
| `VERDICT: WARN` | `[warn] G5 msg-style 判 warn（不判红，仅记入 receipt）` + `WARN:` 原文进 stdout 与 receipt | 否 |
| `VERDICT: GREEN` | `[ok]   G5 msg-style 绿` | 否 |
| 无 `VERDICT` 行 | `[FAIL] G5 msg-style-check rc=<rc> 未输出 VERDICT 行（脚本/环境异常）` | **是**（宁可判红，不静默放行） |

`--self-test` 之外的运行也做前置检查：`scripts/msg-style-check.py` 缺失 ⇒ rc=2（环境不满足）。

### 1.2 新增 `--allow-verbose=<理由>`（人工豁免）

- 作用于 G5 的 `RED`：降为 `[warn] G5 msg-style 判红已人工豁免（--allow-verbose），理由: <理由>`；
  判红项原文仍原样打印（stdout + receipt），供审计。
- 理由**原样**印进 stdout 与 receipt（`say` 同时 tee 到 receipt）；receipt 头部另加
  `allow_verbose: <理由>` 一行。
- **理由空 = 拒**：`--allow-verbose=` ⇒ stderr 一行 `--allow-verbose needs a non-empty reason`，rc=2。
- 只降 G5；G1/G2/G3/G4 照旧判红。
- 已知副作用（已写进 help 头）：豁免时 receipt 里仍保留 msg-style 自己的 `VERDICT: RED` 原文，
  故 receipt 可能出现两行 `VERDICT`。SEND 模板判据是 `PREFLIGHT_OK` 行 + receipt 全文不含
  `VERDICT: FAIL`，不受影响。

### 1.3 help 头注释 / 用法

- 头注释「四道门」→「五道门」，补 G5 判据与豁免语义（含上面那条已知副作用）。
- 用法行补 `[--allow-verbose=<理由>]`；`--self-test` 说明补 G5 两例。
- `usage()` 的 `sed -n '2,32p'` 改为动态算范围
  （`sed -n "2,$(( $(grep -n '^set -u' "$0" | cut -d: -f1) - 1 ))p"`）——
  这是必须的修正：头注释一长，静态行号会把 `--allow-verbose` 与 G5 说明截掉，help 与实际口径分叉。

### 1.4 `--self-test` 增两例（原 2 例 → 4 例，编号改成 x/4）

- **例3**：`patches/upstream/wl2868c-v5-20261102/`（已知 RED 系列）⇒ 断言 rc=1、stdout 与 receipt
  均无 `PREFLIGHT_OK`、且输出里有 `[FAIL] G5 msg-style`。
- **例4**：同系列 + `--allow-verbose="历史已投件，不改"` ⇒ 断言输出里**没有** `[FAIL] G5 msg-style`、
  有 `[warn] G5 msg-style`、理由字符串原样出现在 stdout 与 receipt，且 rc≠2（豁免不该变成环境错误）。
  rc 本身取决于其它门（该系列 G1/G3 另有两处红，故本例 rc=1）——按任务口径只要求「G5 不再判红」。

---

## 2. 自测原始输出

### 2.1 `bash scripts/send-preflight.sh --self-test`（全 4 例）

```
$ bash scripts/send-preflight.sh --self-test
self-test 1/4 ok: FAIL 系列 rc=1 且无 PREFLIGHT_OK
self-test 2/4 ok: 伪造 VERDICT: FAIL receipt ⇒ 模板 exit 1
self-test 3/4 ok: msg-style 判红系列 ⇒ G5 记 [FAIL]、rc=1、无 PREFLIGHT_OK
self-test 4/4 ok: --allow-verbose 把 G5 RED 降为 [warn] 并在 stdout+receipt 原样打理由（本例 rc=1，取决于其它门）
self-test rc=0
```

### 2.2 例3 原始输出（`--series patches/upstream/wl2868c-v5-20261102 --no-rcpt`）

```
$ bash scripts/send-preflight.sh --name selftest-g5-red \
      --series patches/upstream/wl2868c-v5-20261102 --no-rcpt
# send-preflight receipt
series: selftest-g5-red
date_utc: 20261201T140318Z
baseline_tag: v7.3.6
tree: /tmp/send-preflight-apply-v7.3.6
patches: 5
  v5-0000-cover-letter.patch
  v5-0001-regulator-dt-bindings-willsemi-wl2868c-add-the-WL.patch
  v5-0002-regulator-willsemi-wl2868c-add-the-WL2868C-camera.patch
  v5-0003-arm64-dts-qcom-sm8750-describe-two-of-the-three-C.patch
  v5-0004-arm64-dts-qcom-sm8750-lenovo-elden-describe-the-W.patch

===== v5-0000-cover-letter.patch =====
--G1 git apply --check
$ git -C /tmp/send-preflight-apply-v7.3.6 apply --check patches/upstream/wl2868c-v5-20261102/v5-0000-cover-letter.patch
[FAIL] G1 git apply --check
--G2 patch-claim-check
$ scripts/patch-claim-check.sh --patch patches/upstream/wl2868c-v5-20261102/v5-0000-cover-letter.patch --tree /tmp/send-preflight-apply-v7.3.6
[ok]   G2 claim check rc=0
--G3 checkpatch.pl --no-tree --strict
$ /tmp/send-preflight-apply-v7.3.6/scripts/checkpatch.pl --no-tree --strict - < patches/upstream/wl2868c-v5-20261102/v5-0000-cover-letter.patch
[FAIL] G3 checkpatch ERROR（WARNING 不判红）；ERROR 原文：
ERROR: Does not appear to be a unified-diff format patch
--G5 msg-style-check
$ python3 scripts/msg-style-check.py patches/upstream/wl2868c-v5-20261102/v5-0000-cover-letter.patch
[FAIL] G5 msg-style 判红（判据 = .pi/skills/upstream-kernel-style/SKILL.md）；判红项：
       RED: 正文非空行 79 > 30
       RED: 2 行超过 75 列（最长 92）
       RED: 段落 15 > 3
...（0001 绿、0002/0003/0004 各记 [FAIL] G5，全文见 receipt）
===== verdict =====
VERDICT: FAIL（存在 [FAIL] 门 ⇒ 拒发）
script_sha256: bf49eb73…
PREFLIGHT_FAIL selftest-g5-red /home/xuqianhui/y700-elden/reports/artifacts/send-preflight/selftest-g5-red-20261201T140318Z.txt 20261201T140318Z bf49eb73…

receipt: /home/xuqianhui/y700-elden/reports/artifacts/send-preflight/selftest-g5-red-20261201T140318Z.txt
rc=1
```

要点：`rc=1`，输出与 receipt **均无** `PREFLIGHT_OK`（只有 `PREFLIGHT_FAIL`），G5 记 `[FAIL]`。

### 2.3 例4 原始输出（同系列 + `--allow-verbose="历史已投件，不改"`）

```
$ bash scripts/send-preflight.sh --name selftest-g5-allow \
      --series patches/upstream/wl2868c-v5-20261102 --no-rcpt --allow-verbose="历史已投件，不改"
# send-preflight receipt
series: selftest-g5-allow
...
patches: 5
  ...
allow_verbose: 历史已投件，不改

===== v5-0000-cover-letter.patch =====
[FAIL] G1 git apply --check
[FAIL] G3 checkpatch ERROR（WARNING 不判红）；ERROR 原文：
--G5 msg-style-check
$ python3 scripts/msg-style-check.py patches/upstream/wl2868c-v5-20261102/v5-0000-cover-letter.patch
[warn] G5 msg-style 判红已人工豁免（--allow-verbose），理由: 历史已投件，不改
       RED: 正文非空行 79 > 30
       RED: 2 行超过 75 列（最长 92）
       RED: 段落 15 > 3
...
===== v5-0002-…-camera.patch =====
[warn] G5 msg-style 判红已人工豁免（--allow-verbose），理由: 历史已投件，不改
       RED: 正文非空行 21 > 20
       RED: 段落 4 > 3
       RED: 通用驱动出现产品/平台名 'Lenovo'
       RED: 通用驱动出现产品/平台名 'TB322FC'
（0001 仍是 [ok]   G5 msg-style 绿）
===== verdict =====
VERDICT: FAIL（存在 [FAIL] 门 ⇒ 拒发）      # 红来自 G1/G3，不是 G5
PREFLIGHT_FAIL selftest-g5-allow … 
rc=1
```

要点：G5 全部由 `[FAIL]` 变 `[warn]`（4 枚判红 / 1 枚绿），理由原样出现在 stdout 与 receipt；
rc=1 由该系列的 G1/G3 存量红决定，`--allow-verbose` 没有掩盖其它门。

### 2.4 补充：WARN 分支实机核对（仓库内无「仅 WARN」系列，用自建样例补证）

逐枚补丁扫全仓后，`msg-style-check` 只 warn 的样例为 0（每个有补丁的系列都红），
故用 `msg-style-check --selftest` 的 warn 样例体做一枚 `/tmp/warn-case.patch` 走 `--patch` 模式：

```
$ bash scripts/send-preflight.sh --name probe-g5-warnpath --patch /tmp/warn-case.patch --no-rcpt
[warn] G5 msg-style 判 warn（不判红，仅记入 receipt）；warn 项：
       WARN: 形容词断言 4 处且全文无实测数字
VERDICT: FAIL（存在 [FAIL] 门 ⇒ 拒发）      # 红来自 G1（补丁不针对 pristine 树）/G2，不是 G5
```

### 2.5 空理由拒绝

```
$ bash scripts/send-preflight.sh --allow-verbose= --name x --series patches/upstream/wl2868c-v5-20261102 --no-rcpt
--allow-verbose needs a non-empty reason
rc=2
```

---

## 3. 对现有在飞系列的 G5 实际判定（取 3 个）

选择口径：当前在飞/备料中且**未被并发进程改动**的三件（`elden-dts-v12-20261201` 因同期被另一
进程改写，不进本表，见 §5）。命令：

```
python3 scripts/msg-style-check.py patches/upstream/<系列>/          # 单工具
bash scripts/send-preflight.sh --name g5rep-<系列> --series patches/upstream/<系列> --no-rcpt   # 门链内
```

| 系列 | 状态 | 枚数 | G5 判定 | 判红项（摘要） |
| --- | --- | --- | --- | --- |
| `dwc3-v17-20261130` | 备料、未投递（v16 在飞） | 4 | **RED**（4/4 枚判红） | cover：正文 97 行>30、5 行>75 列、14 段>3；0001/0002：段落 4>3；0003：正文 21 行>20、段落 4>3 |
| `battmgr-sdp-20261129-v17` | A2 v3 已投（11-29），在飞等回信 | 1 | **RED**（1/1） | 段落 6>3；另有 3 条 WARN（`Tested on Lenovo Legion Y700 Gen4 (TB322` 灰区） |
| `novatek-nt36536-panel-v2-20261201` | 12-01 投出，在飞 | 5 | **RED**（1/5） | cover：subject 83>75 字符、正文 38 行>30、段落 8>3；0001–0004 全绿 |

门链内输出（每件 `PREFLIGHT_FAIL`，G5 计入 verdict）：

```
### dwc3-v17-20261130               rc=1   G5 [FAIL] 4 枚 / [ok] 0 枚
PREFLIGHT_FAIL g5rep-dwc3-v17-20261130 …/g5rep-dwc3-v17-20261130-20261201T140245Z.txt …
### battmgr-sdp-20261129-v17        rc=1   G5 [FAIL] 1 枚 / [ok] 0 枚
PREFLIGHT_FAIL g5rep-battmgr-sdp-20261129-v17 …/g5rep-battmgr-sdp-20261129-v17-20261201T140307Z.txt …
### novatek-nt36536-panel-v2-20261201 rc=1 G5 [FAIL] 1 枚 / [ok] 4 枚
PREFLIGHT_FAIL g5rep-novatek-nt36536-panel-v2-20261201 …/g5rep-novatek-nt36536-panel-v2-20261201-20261201T140308Z.txt …
```

**结论（如实）**：按 `AGENTS.md` 的风格硬线，这三件**都过不了 G5**；其中 `dwc3-v17` 与
`novatek-v2` 的判红集中在超长 cover（行数/段数/列宽），属可机改项；`battmgr-sdp-v17` 只差
段落数（6>3）一处。要复用这三件发下一轮，先按 G5 改 commit message，或在明确「历史已投件、
本轮不改内容」时用 `--allow-verbose="<理由>"` 显式豁免（理由进 receipt，可审计）。
这条与全仓基线一致：102 个系列里 8 绿 / 94 红（`msg-style-check` 既有口径）。

---

## 4. 验证清单

| # | 检查 | 结果 |
| --- | --- | --- |
| ① | 正/负例自测（§2.2/§2.3） | 负例 rc=1 且无 `PREFLIGHT_OK`；正例 G5 降 `[warn]`、理由原样、rc=1（其它门） |
| ② | 三个真实系列输出摘要（§3） | 3/3 系列 RED，逐枚明细见上表 |
| ③ | `bash -n scripts/send-preflight.sh` | 通过 |
| ④ | `bash scripts/send-preflight.sh --self-test` | 4/4 全绿，rc=0 |
| ⑤ | `bash scripts/check-doctor.sh --fast` | **FAIL=0**；WARN=1 = §8f「报告无人引用」点到本报告（见 §5.3） |
| ⑥ | `git status --porcelain` | 本任务写入 = `scripts/send-preflight.sh` + 本报告；其余条目见 §5 说明 |

---

## 5. 须父代理知情的两件事

1. **另一位写者在本轮把 `scripts/send-preflight.sh` 一起提交了**：commit `497445ea3`
   （2026-12-01 22:00:59，「PITFALLS #815 …」）已包含 G5 的全部改动（`git show 497445ea3:scripts/send-preflight.sh`
   与本报告 §1 一致）以及我的两枚探针 receipt（`probe-g5-red-…`、`probe-g5-allow-…`）。
   我本人**没有 commit**；此提交是并发会话所为，报告如实记录。若要把 G5 拆成独立提交，需 supervisor 决定
   （改写历史不在本任务授权内）。
2. **并发改写的系列**：同期 `patches/upstream/elden-dts-v12-20261201/v12-0001-…pcie0.patch` 与
   `patches/upstream/ath12k-bdf-20261201/0001-…BDF-lookup.patch` 被另一进程改动（22:01–22:02），
   且 `elden-dts-v12` 的 msg-style 判定在我两次运行之间从 RED（22 行/6 段）变为 GREEN（18 行/3 段）。
   故该系列**未**进 §3 表（数据不稳定）；`git status` 里这两条 ` M` 不是我改的，我未触碰 `patches/upstream/**`。
3. **本报告触发一条存量 WARN（需父代理补指针）**：`check-doctor --fast` 的 §8f 粗筛报
   「报告无人引用」并点名 `archive/20261219-reports-old/send-preflight-g5-20261201.md`。本任务写入范围只有两个文件，
   故未去改 `INDEX.md`/`TASKS`：需要父代理在某个入口（如 `TASKS/README.md` §7 或
   `archive/20261219-reports-old/upstream-style-remediation-20261201.md`）加一行指针。

---

## 6. 复现

```bash
cd /home/xuqianhui/y700-elden
bash -n scripts/send-preflight.sh
bash scripts/send-preflight.sh --self-test                     # 期望 4/4 ok、rc=0
bash scripts/send-preflight.sh --name t --series patches/upstream/wl2868c-v5-20261102 --no-rcpt
bash scripts/send-preflight.sh --name t --series patches/upstream/wl2868c-v5-20261102 --no-rcpt \
     --allow-verbose="历史已投件，不改"
```

（`--self-test` 与上面两条会往 `reports/artifacts/send-preflight/` 写 receipt：该目录的 `*.txt`
不被 `.gitignore` 排除。本次验证产生的未跟踪 receipt 已在收尾时删除，避免污染
`git status`；需要时用上面的命令重新生成。）
