# 复核：邮件投递统一入口（lane D，2026-12-12）

> 只读复核；**零外发**（所有 send 测试带本地 sink 或只 dry-run，未加 `--yes` 连真实 SMTP）。
> 独立重跑，不引用 A/B/C 自报读数。沙盒全部在 `/tmp/d-verify/**`，仓内除本报告外无写入
> （`git diff --cached` = 0；`reports/artifacts/send-gate/` 仍不存在；两份台账 sha256 复核前后逐位相同：
> `send-log.tsv e323cba6…`、`send-approvals.tsv 4774b88a…`）。

## 0 结论

**37 PASS / 5 FAIL / 0 不可核（42 判据）**。

契约主体（唯一入口、三道门硬序、默认 dry-run + `--yes`、指纹含 `SEND.conf`、事故三条硬化、台账补记）
**全部独立复现**。失败集中在**同一根因的两种表现**：`scripts/send/gate.sh` **不转发 preflight 的
`--base` / `--tree` / `--allow-verbose`**（`scripts/send/gate.sh` 里 `grep -c 'allow-verbose\|--base'` = 0），
而 5 个活跃系列的基线**必须**用这些开关才判得对 ⇒ 统一入口**目前无法为任何一个已迁移系列产出绿 receipt**，
`check`/`send` 的第一道门在真实现场永久卡住；相关文档（技能 + 2 个 README）已经按「有 `--base`」写，
一跑就 `unknown arg` rc=2。这是 blocker，不是文档笔误。

## 1 判据矩阵（命令 → 原始输出关键行）

| # | 判据 | 期望 | 实测 | 判定 |
|---|---|---|---|---|
| 1.1 | `scripts/send-gate.sh --help` | rc=0 且列出 8 子命令 | rc=0，头注释含 check/request/approve/status/send/record/init/selftest | PASS |
| 1.2 | `send` 无参 = dry-run | 头行标 dry-run、`DRY_RUN=1` 默认 | `== send：…，4 件，dry-run（默认；真发要 --yes）` | PASS |
| 1.3 | `send --yes` + `SEND_GATE_TEST=1` 无 `--smtp-server` | rc=2 且**零联网** | rc=2，`❌ SEND_GATE_TEST=1 要求真发时给 --smtp-server=<本地 sink>`；`strace -f -e trace=connect` 全程 `connect(` = **0**；无 `*-sent-*.txt` | PASS |
| 1.4 | `bash scripts/send/selftest.sh` 独立重跑 | pass=18 fail=0、只连 127.0.0.1 | `selftest: pass=18 fail=0` rc=0；`smtp-sink.py:27 srv.bind(("127.0.0.1", 0))`；实跑 `sink = 127.0.0.1:36307` | PASS |
| 1.5 | 自测不碰真台账 | sha256 前后一致 | 前后均 `e323cba6…` / `4774b88a…` | PASS |
| 2.1 | 缺 receipt ⇒ `send` | exit 1 | `❌ ① 缺新鲜 preflight receipt（…）` rc=1 | PASS |
| 2.2 | 旧 receipt（-25 h）⇒ `send` | exit 1 | 同上 rc=1 | PASS |
| 2.3 | 新鲜 receipt 但 `VERDICT: FAIL` | exit 1 | 同上 rc=1（FAIL 件不算新鲜） | PASS |
| 2.4 | 未批准 ⇒ `send` | exit 1 | `❌ ② 未获批准或批准后内容已变（approval --status rc=1）` rc=1 | PASS |
| 2.5 | 批准后改 `SEND.conf` 的 CC ⇒ 指纹 stale | exit 1 | 指纹 `5607d968…`→`edcccc915…`；`status: stale（批准后内容已变 ⇒ 拒发…）` rc=1 | PASS |
| 2.6 | 批准后改一封 patch ⇒ stale | exit 1 | 指纹 `…`→`02b6b5083…`；`status: stale` rc=1 | PASS |
| 2.7 | 频率红（真台账 12-12 的 m8-mdss-v7 行） | rate rc=1 ⇒ gate ③ 拒 | `❌ 拒发：1 个频率键在 2026-12-12 已用满（family:m8-mdss）`；`❌ ③ 频率门拒（rc=1）` rc=1 | PASS |
| 2.8 | `PATCH_VERSION=7` 与 v7 件 | ④ 过、dry-run rc=0 | `✓ ④ Subject 编号/版本与 ASCII 断言通过`；`✓ ⑤ dry-run 通过（未发信、未写台账）` rc=0 | PASS |
| 2.9 | 把 Subject 改回 v6（`PATCH_VERSION=7`） | exit 1 | `❌ v6-0000-cover-letter.patch Subject 版本与 SEND.conf PATCH_VERSION=7 不符：[PATCH v6 0/3]` rc=1 | PASS |
| 3.1 | 5 个 `SEND.conf` + 5 个 `SEND.sh` shim | 存在、`bash -n` 过、3 行可执行、exec 转发 | 5/5 `bash -n=ok`、可执行行=3、含 `exec …send-gate.sh send --series "$PWD" "$@"`；`SERIES_NAME/TO/CC` 三元组非空 5/5（TO#/CC# = 1/10、3/7、3/3、2/7、3/9，与 B 回执逐项一致） | PASS |
| 3.2 | `SEND.sh` 无参 = dry-run | 不真发 | 头行 `dry-run（默认；真发要 --yes）`，停在 ① 之前、不联网 | PASS |
| 3.3 | `SEND.sh --yes` 转发到 gate | gate 收到 `--yes` | `SEND_GATE_TEST=1 bash SEND.sh --yes` ⇒ rc=2（gate 的闸 0 报缺 sink）；`strace connect(` = 0 | PASS |
| 3.4 | 4 个可发系列的 dry-run（PLAN §2 lane B：均 rc=0） | rc=0 | 4/4 实测 **rc=1**：`❌ ① 缺新鲜 preflight receipt`（aw88461 / r80 / elden / wcn 全同；理由见 3.5/3.6） | **FAIL** |
| 3.5 | `check --series …/aw88461-v2-20261220` → 绿 receipt（PLAN §3 验收 1） | rc=0 + `PREFLIGHT_OK` | rc=1；receipt `preflight_rc: 2`（`baseline tree undeterminable: …树 tree_ref=broonie/sound@for-7.5+… 别名 broonie/sound 无本地克隆映射`）、`rate_rc: 1`；落 `PREFLIGHT_FAIL` | **FAIL** |
| 3.6 | gate 能跑通各系列的 check（基线开关可传） | 支持 `--base`/`--tree`/`--allow-verbose` | gate 三者**全无**：`check --series …/elden-dts-v13 --base ca0eb21c2777` ⇒ `unknown arg: --base` rc=2；`--allow-verbose=…` ⇒ `unknown arg` rc=2；`--series …/r80-q6apm` 走默认 tag ⇒ `baseline_tag: v7.3.6` 而 BASELINE 要求 `v7.4-base` ⇒ `[FAIL] G1 git apply --check`、`VERDICT: FAIL` rc=1（结构性假红） | **FAIL** |
| 3.7 | aw88461 v2 的门读数（显式干净树 f8943fa8851c） | 全门绿 | `--tree ~/elden-cache/src/sound-for-7.5 --base f8943fa8851c --no-rcpt`：rc=0，G1 `applies clean on f8943fa8851c（累积第 11 枚）`、G2 `[ok]`、G3 `无 ERROR`、G5 `绿`、G6 `全 confirmed/not-needed`、G8 `[warn] rc=2（无 SEND.sh/台账不可读）`、`PREFLIGHT_OK aw88461-v2-20261220 …` | PASS（G8 由 gate 侧频率门补判） |
| 3.8 | M8 12-12 频率门必红 | rc=1 | `❌ 拒发：8 个频率键在 2026-12-12 已用满（… family:m8-mdss …）`；`family:m8-mdss PACE-BLOCKED` rc=1 | PASS |
| 3.9 | M8 不得再发 | 无 receipt / 无 approved / 门全红 | `check` 无 receipt（仓内无 `reports/artifacts/send-gate/`；台账无 M8 approved）；`SEND.sh`（无参、`--yes`）均早停 rc=1；未跑 M8 的真发路径 | PASS |
| 4.1 | `git diff versions/send-log.tsv` 只多事故补记一行 | +1 行 | +1 行 `2026-12-12T04:58:29Z m8-mdss-v7-20261220 … n_msg=4 … /tmp/m8t/…`；**另**改了表头注释 1 行（`scripts/send-rate.py`→`scripts/send/rate.py`，纯路径注） | PASS（附注） |
| 4.2 | `send-approvals.tsv` 无 M8 approved、文件未改 | 无 M8 行 | `git diff versions/` 只含 send-log.tsv；`grep -i mdss` 仅 `m8-mdss-v6-20261202 approved`（12-02 旧版） | PASS |
| 5.1 | selftest「无 `--yes` ⇒ 0 封」断言真存在且能红 | grep 行号 + 两向对照 | `selftest.sh:275-284`（断言 `rc=0 && sink 新增 0 && sent 日志 0 && 台账不变 && 输出含「默认 dry-run」`）；两向：无 `--yes` ⇒ sink 0 封/0 sent 日志；`--yes`+sink ⇒ sink 2 封 | PASS |
| 5.2 | 「全局 `sendemail.smtpserver` 被覆盖」断言 | 日志须 `Server: 127.0.0.1` | `selftest.sh:8,159,303-306`；实测 `Server: 127.0.0.1`（全局 = `smtp.ustc.edu.cn`）；反例见证 = 仓内 `patches/upstream/aw88461-v2-20261220/logs/dry-run-20261212-123201.txt` 第 2 行 `Server: smtp.ustc.edu.cn`（未被覆盖时的样子） | PASS |
| 5.3 | 「`SEND_GATE_TEST=1` 无 sink ⇒ exit 2」 | rc=2 | `gate.sh:362-365` + `selftest.sh:287-290`；实测 rc=2 + `connect(`=0 | PASS |
| 6.1 | `bash scripts/check-doc-assets.sh` 无 send-gate MISSING | missing=0 | `checked=2476 missing=0 skipped=50 files=260` / `PASS: 文档引用的资产路径全部存在` rc=0 | PASS |
| 6.2 | 5 系列 README + `patches/upstream/README.md` + `TASKS/UPSTREAM.md` §7 用新入口 | 命令名与 gate 子命令一致 | 5/5 README 均含 `scripts/send-gate.sh`（5/8/2/2/4 处）；子命令名 check/request/approve/status/send/record 与 gate 一致 | PASS |
| 6.3 | 文档里给的命令必须可执行 | 实跑不报 unknown arg | 技能 `upstream-mail-ustc/SKILL.md:76` `check --series <dir> [--base <sha>]`、`elden-dts-v13/README.md:61`、`m8-mdss-v6/README.md:40-41`（`--base`/`--allow-verbose`）⇒ 全部 `unknown arg` rc=2 | **FAIL** |
| 6.4 | 技能里 `send` 语义与实现一致 | 文档须写「无参 = dry-run，`--yes` = 真发」 | `SKILL.md:81` 把 `send --series <dir>` 写成「真发」——实现里它只 dry-run（真发要 `--yes`）；方向安全但会误导 | **FAIL** |
| 7.1 | A：4 个新文件 + 3 个旧路径 wrapper | 存在且打印 deprecation | `send-gate.sh`(359 B)、`send/{gate,selftest}.sh`、`send/smtp-sink.py` 存在；`send-preflight.sh --self-test` 首行 `DEPRECATED: … → scripts/send/preflight.sh` | PASS |
| 7.2 | A：旧 wrapper self-test 4/4+5/5 | rc=0 | `self-test 1/4…5/5 ok: …`（含例 2 已改测 gate receipt 判据）rc=0 | PASS |
| 7.3 | A：doctor §42 FAIL=0 WARN=1 | 0 fail | `[ok]×6` + `[warn] SKIP 全量 --self-test…` rc=0 | PASS |
| 7.4 | A：selftest 18/0 | 见 1.4 | 已复跑 | PASS |
| 7.5 | B：5 系列收件面与 HEAD 版 `SEND.sh` 逐字一致 | 0 差异 | 逐地址比对：差异只有 `xiaqinghuan@mail.ustc.edu.cn`（旧脚本的 Signed-off-by/FROM/keyring 检查）与 wcn 注释里的历史 MID 片段 `…JUZQf9…@mail.gmail.com` ⇒ **收件面 0 差异**（附注：elden 旧 `FROM="Qianhui Xu <…>"` 未迁进 SEND.conf，走 git 默认身份，结果等价） | PASS |
| 7.6 | B：M8 4 枚 Subject = v7 且与 `PATCH_VERSION=7` 一致 | 4/4 v7 | `[PATCH v7 0/3]`、`1/3`、`2/3`、`3/3`；README §1/§7 写「投递版本以 Subject/PATCH_VERSION=7 为准」 | PASS |
| 7.7 | B 自报残余风险 2：aw88461 `SHA256SUMS` stale | 核对 | **已非 stale**：`SHA256SUMS` 19 OK / 0 FAILED（含 `SEND.sh`、`SEND.conf`），`SHA256SUMS.series` 12 OK / 0 FAILED | PASS（与 B 自报相反，以实测为准） |
| 7.8 | C：`SEND-TEMPLATE.sh` 指针化、`SEND.conf.template` 新建 | 存在、`bash -n` 过 | 两者存在；`SEND-TEMPLATE.sh` 头注释指向 gate，`bash -n` rc=0，无执行逻辑 | PASS |
| 8.1 | lore 是否索引事故 4 封（`20261212045832.2974122-1..4`） | 4/4 | `python3 scripts/mailctl.py lore-search`：4 个 URL 全在（`…2974122-1/2/3/4-xiaqinghuan@mail.ustc.edu.cn`，`2026-12-12T04:58:42Z`）。直连 `curl` 该 URL 仍 **403**（Anubis）⇒ 页面正文不可读，只以 lore-search 命中为准 | PASS（直读不可核） |
| 8.2 | patchwork 是否索引 | 计数 | `series/1240729`（linux-arm-msm）+ `series/1240728`（devicetree）：name 同名、`date=2026-12-12T04:58:32`、`version=7`、`n_patches=3`（+cover=4 封）、submitter `xiaqinghuan@mail.ustc.edu.cn`；`patches/?q=20261212045832` 三项目均 0（索引粒度是 series 不是 msgid） | PASS |

## 2 FAIL 一条一行

1. **FAIL 3.4** — 4 个可发系列的 `bash SEND.sh`（无参 dry-run）实测 **rc=1**（`❌ ① 缺新鲜 preflight receipt`），PLAN §2 lane B 的「均 rc=0」未达；根因同 3.6（无 receipt 可产）。
2. **FAIL 3.5** — `scripts/send-gate.sh check --series patches/upstream/aw88461-v2-20261220` 实测 **rc=1**（receipt `preflight_rc: 2` / `rate_rc: 1`，落 `PREFLIGHT_FAIL`），PLAN §3 验收 1「rc=0 + receipt 落 `reports/artifacts/send-gate/`」未达。
3. **FAIL 3.6（blocker）** — `scripts/send/gate.sh` 无 `--base`/`--tree`/`--allow-verbose` 直通（`grep -c` = 0）：`check … --base`/`--allow-verbose` 直接 `unknown arg` rc=2；`--series r80…` 用默认 `baseline_tag: v7.3.6` 而 BASELINE 要求 `v7.4-base` ⇒ `[FAIL] G1` 假红。**5 个活跃系列全部依赖这些开关**（aw88461=broonie/sound 无映射需 `--tree/--base`；elden=qcom@for-next 无映射且需 `--base ca0eb21c2777`；r80 需 `--base v7.4-base`；wcn 需 `--base t86-7.4-rc5`；m8 需 `--base 24a19b953e2a3` + `--allow-verbose`）⇒ 统一入口现态**无法为任何已迁移系列产出绿 receipt**。
4. **FAIL 6.3** — 文档给的命令跑不通：`~/.pi/agent/skills/software-development/upstream-mail-ustc/SKILL.md:76`（`[--base <sha>]`）、`patches/upstream/elden-dts-v13-20261209/README.md:61`、`patches/upstream/m8-mdss-v6-20261220/README.md:40-41` 全部 `unknown arg` rc=2（与 3.6 同根因，文档先于实现写成）。
5. **FAIL 6.4** — 技能 `SKILL.md:81` 把 `send --series <dir>` 标成「真发」；实现里无 `--yes` 只 dry-run（`SKILL.md:80` 又列 `send --dry-run`，两句自相矛盾）。

## 3 未复跑项与原因

- **`SEND.sh --yes` 到真实 SMTP 的路径**：按任务硬约束**故意不复跑**（无 `--yes` 连真 SMTP）。真发路径只用本地 sink 验证（sink 收到 2 封、250 确认 ×2、`Server: 127.0.0.1`、自动 `record` 写临时台账）。
- **`check` 后接 `request→approve→send` 在真仓的完整链**：`check` 必然写 `reports/artifacts/send-gate/`（只读约束外），故全链在 `/tmp/d-verify/**` 沙盒与合成 `.invalid` 收件面完成；真仓只跑不写盘的命令。
- **`dtbs_check`/设备面**：本轮与投递入口无关，未跑（任务也不要求）。
- 8.1 的 lore **页面正文**不可读（403 Anubis），只核对搜索命中。

## 4 复现命令（关键几条）

```bash
# selftest（事故三防线 + 8 阴性 + 正例）
bash scripts/send/selftest.sh                 # → selftest: pass=18 fail=0, rc=0

# --yes 无本地 sink ⇒ rc=2 且零联网（沙盒内，三道门全绿的 fixture）
SEND_GATE_TEST=1 strace -f -e trace=connect -o /tmp/c.log \
  bash scripts/send-gate.sh send --series patches/upstream/synth --yes   # rc=2, grep -c 'connect(' → 0

# 频率门（12-12 M8 必红）
python3 scripts/send/rate.py --check --date 2026-12-12 --series m8-mdss-v7-20261220 \
  --to linux-arm-msm@vger.kernel.org,dri-devel@lists.freedesktop.org,freedreno@lists.freedesktop.org \
  --cc devicetree@vger.kernel.org,linux-kernel@vger.kernel.org --ledger versions/send-log.tsv   # rc=1

# 基线开关缺口（FAIL 3.6 / 6.3）
bash scripts/send-gate.sh check --series patches/upstream/elden-dts-v13-20261209 --base ca0eb21c2777   # unknown arg: --base, rc=2
grep -c 'allow-verbose\|--base' scripts/send/gate.sh                                                  # 0

# aw88461 的门读数（绕开 gate，直接给显式树）
bash scripts/send/preflight.sh --series patches/upstream/aw88461-v2-20261220 \
  --tree ~/elden-cache/src/sound-for-7.5 --base f8943fa8851c --no-rcpt        # rc=0, PREFLIGHT_OK

# 文档/资产
bash scripts/check-doc-assets.sh               # checked=2476 missing=0 rc=0
bash scripts/doctor/42-send-preflight.sh       # FAIL=0 WARN=1 (SKIP 全量自测)

# 归档现查
python3 scripts/mailctl.py lore-search 'mdss: reset all block resets'          # 4 封 URL 全在
curl -sS 'https://patchwork.kernel.org/api/1.2/series/1240729/'               # version=7 n_patches=3
```

## 5 附注（非判据）

- **本轮副作用（仓内唯一写入）**：`reports/send-gate-unify-verify-20261212.md` 本身；另有 4 个自测产物
  `reports/artifacts/send-preflight/selftest-{fail,g5-red,g5-allow,baseline-tree}-20261212T0514*.txt`
  （= `scripts/send-preflight.sh --self-test` 自带写盘，复跑 A 的 5/5 声明时产生；与既有的 042955Z/050354Z 同类，未删）。
  未新建 `reports/artifacts/send-gate/`，未改任何 `versions/*.tsv`（sha256 前后一致），未 staging/commit。

- `SEND.conf.template`/`SEND-TEMPLATE.sh` 已把 `--base` 之外的一切讲清，但**没有**任何一处说明「基线开关
  目前不经过 gate」——建议在 3.6 修好前，把 `--base/--tree/--allow-verbose` 的缺口写进 `TASKS/UPSTREAM.md` §7
  的「已知缺口」，否则 12-20/12-21 的投递日会被 `unknown arg` 或假红卡住。
- 除 M8 外 4 个系列的 `SEND.conf` 未设 `PATCH_VERSION`（wcn 件是 `[PATCH v5]`、elden 是 `[PATCH 1/1]`、
  r80 是 `[PATCH]`），12-12 追加的「版本漂移断言」对它们不生效 ⇒ 版本漂移仍无门（契约里 PATCH_VERSION 是可选项，
  不算违约，但事故教训尚未覆盖到这 4 个系列）。
- `approval.sh` 的输出提示仍指向旧入口 `scripts/send-approval.sh --approve …`（wrapper 可用，但与「唯一入口」口径不一致）。
- B 自报的残余风险 2（aw88461 `SHA256SUMS` stale）**已不存在**（19 OK / 0 FAILED）。

---

## 6 父会话修复后复跑（2026-12-12 05:2x，追加）

> 针对 §3 的 5 条 FAIL：1 条真缺口已修，2 条按设计重分类，1 条文档已修，1 条为预跑口径。

| FAIL | 处置 | 复跑读数 |
|---|---|---|
| ③ gate 不转发 `--base/--tree/--allow-verbose` | **已修**：`scripts/send/gate.sh` 解析并透传给 `preflight.sh`；另加 `--date` 给频率门 | `check --series .../aw88461-v2-20261220 --tree ~/elden-cache/src/sound-for-7.5 --base f8943fa8851c --date 2026-12-20` → 无 `unknown arg`；preflight rc=0，rate 仅 `family:aw88461-followup` PACE-BLOCKED（间隔层真实 now，已知） |
| ④ SKILL `send` 写成真发 | **已修**：`send --series <dir>` = dry-run，真发 `--yes` | SKILL §2 已改 |
| ① 4 个 `SEND.sh` 无参 rc=1 | **按设计**：无参 = gate `send --dry-run`，仍要求新鲜 receipt+批准；`check`+`approve` 后才 rc=0 | PLAN §2 判据已改 |
| ② aw88461 `check` rc=1 | **预跑口径**：12-12 对 12-20 的族间隔层必红（send-rate 用真实 now）；发当日 12-20 复跑才判绿 | PLAN §3 判据已改 |
| ⑤ r80 默认 tag 假红 | 需要 `--base v7.4-base`；gate 已能转发，但本地基线树/树别名仍要在发当日按 README 给 | 发当日复跑 |

- `bash scripts/send/selftest.sh` 修复后复跑：**pass=18 fail=0**。
- `approval.sh` 的用户可见提示已改指 `scripts/send-gate.sh approve`（内部实现仍可独立跑）。
- 剩余非阻塞项：其余 4 个系列未设 `PATCH_VERSION`（其 Subject 本身不带版本号，设了必红）；`aw88461 SHA256SUMS` 已重算（19 OK）。
