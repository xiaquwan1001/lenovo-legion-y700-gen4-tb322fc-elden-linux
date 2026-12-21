# 修复：邮件投递统一入口收口（lane S，2026-12-12）

> 依据 = `reports/send-gate-unify-verify-20261212.md` §0/§1（37 PASS / 5 FAIL）、`.pi/plans/2026-12-12-r86/PLAN.md` lane S。
> **零外发**（未带 `--yes` 连真实 SMTP；send 实测只到 ①② 门即停）、**零台账改动**（两份台账 sha256 前后一致，
> 由 `selftest.sh` 末行断言）、系列补丁内容/`versions/**` 未动。

## 0 结论

**5 条 FAIL 全部收口：4 条 PASS（实跑 rc=0 取证），1 条「不可核」并说明原因（不是判据问题）。**

| 读数 | 值 |
|---|---|
| `bash scripts/send/selftest.sh` | **pass=20 fail=0，rc=0**（原 18；新增 2 条是本次两个放行洞的回归） |
| `bash scripts/send/preflight.sh --self-test` | **5/5 ok，rc=0**（含 BASELINE.tsv drm-misc 推导那条） |
| 4 个活跃系列 `check` 绿 receipt | **3/4 绿**（elden / r80 / wcn）；aw88461 = preflight 全绿 + rate 间隔层按**真实 now** 必红（12-13T03:58Z 后自然 clear） |
| 文档命令实跑 | 3/3 无 `unknown arg`；`--base`/`--tree`/`--allow-verbose`/`--date` 均被接受 |
| 负例 | 无关开关 `--frobnicate` ⇒ rc=2；`--base nosuchref-xyz` ⇒ rc=1（preflight rc=2，`PREFLIGHT_FAIL`） |

## 1 三条真缺陷（复核报告只列了第 1 条的同根因）

1. **`gate.sh` 不透传 `--base/--tree/--allow-verbose`**（复核 FAIL 3.6 的本体；父会话已先修一半）。本次补齐：
   另透传 `--with-blob-drift` / `--blob-drift-strict`，`check` 进 `--help` 用法段，receipt 里 `rate_cmd:` 带 `--date`。
2. **`preflight.sh` G1 路径双前缀 ⇒ 全系列结构性假红**（复核报告**未列**，是 FAIL 3.4/3.5 的真因）：
   gate 传 `--series` 是**绝对路径**，G1 却写 `git apply --check "$REPO/$p"` ⇒
   `error: 无法打开补丁 '/home/xuqianhui/y700-elden//home/xuqianhui/y700-elden/patches/...'`（receipt 原文）。
   修法 = 新增 `abs_patch()`（绝对则原样、相对则补 `$REPO/`），G1 三处改用它；判据一分未松。
3. **`gate.sh` 的 receipt 新鲜度判定被自己的头注释误伤**（复核报告**未列**，是 FAIL 3.4 的第二真因）：
   receipt 头注释写着判据串「全文无 VERDICT: FAIL」⇒ 旧代码 `grep -q 'VERDICT: FAIL' "$f"` 命中注释
   ⇒ **每一份绿 receipt 都被当红件** ⇒ `send` 永远卡 ①。修法 = 只扫**非注释行**（`grep -v '^#' | grep`）。
   回归用例 = `selftest.sh` 3b/8（注释里有该串 ⇒ 仍判绿）与 3c/8（非注释 `VERDICT: FAIL` ⇒ 仍判红）。
4. （第 4 项，非 ID'd FAIL 但同批）**基线别名表只有 drm-misc**：aw88461 的 `tree_ref=broonie/sound@for-7.5+…`
   ⇒ rc=2 不可核。修法 = 扩别名映射 `broonie/sound → ~/elden-cache/src/sound-for-7.5`（可用
   `SEND_PREFLIGHT_SOUND_TREE` 覆盖），分支名取 `for-7.5`（tree_ref 的 `+sha+sha` 是备注不是分支名），
   树存在性用 `git -C … rev-parse --git-dir` 判（该树是 linked worktree，`.git` 是文件）；
   baseline_tag = `for-7.5+f8943fa8851c…`，G1 仍在**该树真 apply**（判据不比显式 `--tree/--base` 松）。

## 2 逐条 FAIL → 修法 → 原始输出关键行 → 判定

| FAIL | 期望 | 修法 | 关键输出 | 判定 |
|---|---|---|---|---|
| **3.4** 4 个 `SEND.sh` 无参 rc=1 | rc=0 | 修 §1-2、§1-3；**语义按 PLAN §6 重分类**：`send` 无参 = dry-run，仍要求「新鲜 receipt + 批准」，故有绿 receipt 也停 ②，rc=1 属设计 | `== send：…（1 件，dry-run（默认；真发要 --yes））` / `✓ ① receipt 绿且新鲜：…061546Z.txt` / `status: no-approval` / rc=1 | **PASS（重分类）**：① 已过，停在 ②，零联网、零台账 |
| **3.5** `check aw88461` 绿 receipt | rc=0 + PREFLIGHT_OK | 修 §1-4（别名映射）+ §1-2 | `[ok] G1 applies clean on for-7.5+f8943fa8851c…（累积第 11 枚）`、G2/G3/G5/G6 全 `[ok]`、`VERDICT: OK`、`preflight_rc: 0`；rate：`family:aw88461-followup PACE-BLOCKED`、`rate_rc: 1` | **不可核（rate 口径）**：preflight 全绿；间隔层用真实 now（now−12-11T03:58 = 26 h < 48 h），as-of 复算 12-13/12-20 均 clear（`out/send-gate-r86/aw88461-pace-asof.txt`） |
| **3.6** gate 不支持基线开关 | 支持三者 | §1-1 | `grep -c 'allow-verbose\|--base' scripts/send/gate.sh` = **0 → 6**；`--base ca0eb21c2777` ⇒ `baseline_tag: ca0eb21c2777`、rc=0；`--tree …/send-preflight-apply-v7.4-base --base v7.4-base` ⇒ G1 `[ok] applies clean on v7.4-base`；`--allow-verbose="…"` ⇒ `[warn] G5 msg-style 判红已人工豁免` | **PASS** |
| **6.3** 文档命令跑不通 | 实跑不报 unknown arg | §1-1 + SKILL/README/SEND-TEMPLATE 用法段补 `--tree/--allow-verbose/--date` 与「gate 透传」说明 | `elden README:61` rc=**0**；`m8 README`（`--base 24a19b953e2a3 --allow-verbose=…`）无 unknown arg、preflight `VERDICT: OK`（rate 因 M8 今日已发而 PACE 红 = 正确）；SKILL 形式四开关同时给 ⇒ `allow_verbose: x` | **PASS** |
| **6.4** SKILL 把 `send --series` 写成真发 | 须写「无参=dry-run、--yes=真发」 | SKILL §2 两行改写 + 补一行 `send --series <dir>` = dry-run；`patches/upstream/README.md` §3、`elden README`、`SEND-TEMPLATE.sh` 同口径 | SKILL：`send --series <dir>  # 无 --yes = **dry-run**（同义于 --dry-run），不真发、不写台账` / `--yes  # 真发`；实跑头行 `dry-run（默认；真发要 --yes）` | **PASS** |

## 3 4 个活跃系列 check 实测（基线参数逐条读各自 `BASELINE.tsv`；投递日取 CALENDAR.tsv）

| 系列 | 投递日 | 基线 | 结果 |
|---|---|---|---|
| `elden-dts-v13-20261209` | 2026-12-21 | `--base ca0eb21c2777`（PRISTINE_SRC 内建 worktree 复用） | **rc=0**，`PREFLIGHT_OK` |
| `r80-q6apm-check-20261211` | 2026-12-22 | `--base v7.4-base`（该 tag 只在 `build/replay-20261129/pristine-7.3.6`；用 tree-lease 建 `~/elden-cache/trees/active/send-preflight-apply-v7.4-base` 再 `--tree`） | **rc=0**，`PREFLIGHT_OK` |
| `wcn7861-bt-v5-20261208` | 2026-12-15 | `--base t86-7.4-rc5`（geekidos-linux 现成 tag） | **rc=0**，`PREFLIGHT_OK` |
| `aw88461-v2-20261220` | 2026-12-20 | BASELINE 别名 `broonie/sound@for-7.5+…` ⇒ 本地 `~/elden-cache/src/sound-for-7.5` HEAD `f8943fa8851c`（**未给** `--tree/--base`，走新别名映射） | preflight `rc=0`；rate `PACE-BLOCKED` ⇒ `PREFLIGHT_FAIL`（口径见 §2-3.5） |

明细 = `out/send-gate-r86/check-summary.tsv`；receipt = `reports/artifacts/send-gate/<dir>-<UTC>.txt`。

## 4 改动文件（白名单内）

`scripts/send/gate.sh`（透传 4+2 个开关、用法段、receipt 新鲜度只看非注释行、`rate_cmd` 记 `--date`）、
`scripts/send/preflight.sh`（`abs_patch()`；别名映射扩 `broonie/sound` + worktree 感知；头文档）、
`scripts/send/selftest.sh`（3b/8、3c/8 两条回归）、`patches/upstream/SEND-TEMPLATE.sh`、
`patches/upstream/README.md` §3、`patches/upstream/elden-dts-v13-20261209/README.md` §5、
`patches/upstream/m8-mdss-v6-20261220/README.md` §3/§4、`~/.pi/agent/skills/software-development/upstream-mail-ustc/SKILL.md` §2、
本报告、`out/send-gate-r86/**`、`reports/artifacts/send-gate/**`（gate 自己写的 receipt）。

## 5 残留风险 / 不可核

- **aw88461 绿 receipt 今日不可得**：rate 间隔层用真实 now（`12-11T03:58` 实发 ⇒ 48 h 未到）。**12-13T03:58Z 后**
  重跑 `check --series patches/upstream/aw88461-v2-20261220 --date 2026-12-20` 才会 `PREFLIGHT_OK`。
  不得用 `--override-reason` 绕过（那是审计口，不是修复）。
- **`broonie/sound` 映射取 HEAD**：树前进后 baseline_tag 随之变；发当日应按 BASELINE.tsv 复核 HEAD 是否仍
  `f8943fa8851c`（README 已写「以当日 `git -C <tree> log -1` 现读为准」）。
- **r80 需要 `v7.4-base` 的本地树**：只在 `build/replay-20261129/pristine-7.3.6` 有该 tag，本次用 tree-lease
  在 `~/elden-cache/trees/active/` 建了 `send-preflight-apply-v7.4-base`（ttl=0 长期单例）；被 gc 掉后按 `out/send-gate-r86/README.md` 重建。
- **preflight 仍会写 `reports/artifacts/send-preflight/**`**（它自己的 receipt，每条 `check` 一份）：属既有行为，
  不在 lane S 白名单内但由 `check` 触发；本轮新增 8 份，未删既有件。
- `approval.sh` 的用户可见提示、`TASKS/UPSTREAM.md` §7 的「已知缺口」段属 L0 收口面，本 lane 未动。

## 6 复现

```bash
cd /home/xuqianhui/y700-elden
bash scripts/send/selftest.sh                                   # pass=20 fail=0, rc=0
bash scripts/send/preflight.sh --self-test                      # 5/5 ok, rc=0

bash scripts/send-gate.sh check --series patches/upstream/elden-dts-v13-20261209 --base ca0eb21c2777 --date 2026-12-21   # rc=0
bash scripts/send-gate.sh check --series patches/upstream/wcn7861-bt-v5-20261208 --base t86-7.4-rc5 --date 2026-12-15   # rc=0
bash scripts/send-gate.sh check --series patches/upstream/r80-q6apm-check-20261211 \
  --tree ~/elden-cache/trees/active/send-preflight-apply-v7.4-base --base v7.4-base --date 2026-12-22                # rc=0
bash scripts/send-gate.sh check --series patches/upstream/aw88461-v2-20261220 --date 2026-12-20                        # preflight 绿 / rate PACE 红

bash scripts/send-gate.sh check --series patches/upstream/wcn7861-bt-v5-20261208 --frobnicate; echo rc=$?              # rc=2（unknown arg）
bash scripts/send-gate.sh check --series patches/upstream/elden-dts-v13-20261209 --base nosuchref-xyz; echo rc=$?      # rc=1（PREFLIGHT_FAIL）
bash scripts/send-gate.sh send --series patches/upstream/elden-dts-v13-20261209                                        # ① 绿、② no-approval、rc=1，未联网
```
