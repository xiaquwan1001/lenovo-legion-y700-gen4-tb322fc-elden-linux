# 待批台账去腐（lane a）— 2026-12-04 第十二轮

职责边界：只改 `.pi/pending/ledger.jsonl` 的 D1/D2/D6 三条（state/note/evidence 就地改，
不删行、不新增 id），落本报告。不动 C4/D5、`TASKS/NEXT.md`、`scripts/`、`TASKS/next/T82.md`；
零外发；不碰设备。

## 0. 开工实测（worker 独立复跑，2026-12-04 19:30–19:33 CST，HEAD 附近，父代理读数对照）

| 项 | 命令（原始，可复查） | 实测读数 | 父代理读数（PLAN §0） | 一致 |
|---|---|---|---|---|
| 05-vk | `bash scripts/check-doctor.sh --only 05` | `FAIL=0 WARN=5 墙钟=7.095s`（本门 7.085s），rc=0 | FAIL=0 WARN=5 | ✔ |
| 05-vk 墙钟（计报告用） | `time bash scripts/check-doctor.sh --only 05` | real ≈ 7.1s | 6.3s | 量级一致（宿主负载浮动） |
| 第十轮 gate | `bash .pi/plans/2026-12-04-第十轮-派发/gate.sh` | rc=0，`ok: TASKS 未动（只许 L0）` | rc=0 | ✔ |
| 提交 | `git log --oneline 1a6f0a8f1d -1` | `1a6f0a8f1d 第十轮：… vk 门债 20→0 …` | 同 | ✔ |
| FAST 列表 | `grep -n 'FAST=' scripts/check-doctor.sh` | 不含 `05-vk.sh`（05 只在 `ALL=` 档） | 同 | ✔ |
| 台账 | `python3 scripts/pending-queue.py --check` | 24 条 schema 全绿 | — | — |
| brief | `python3 scripts/pending-queue.py --brief` | `pending: due=0 scheduled=4 conditions=9 open=13 closed=11 today=2026-12-04` | 同 | ✔ |

05 复跑原始读数要点：`[ok] registry vk50-200 单调、无重复（132 行）`；
`[warn] 账本已登记的例外（理由见 vk-ledger-known-issues.tsv）` 计 **23 行**（uts_dup / num_ne_tag 例外）；
`[warn] 源树不可核…23 行身份暂不可核`、`[warn] 内核身份表降级一致（C=2）`、
`[warn] 无版本号构建拷贝 1 个（boot-elden.img）`、`[warn] 云盘归档 109 件` —— 共 WARN=5，FAIL=0。

## 1. D1 — 05-vk 20 条 FAIL：已腐，结项

- 复跑命令：`bash scripts/check-doctor.sh --only 05` → **FAIL=0**，WARN=5（其中 23 行走
  `versions/vk-ledger-known-issues.tsv` 登记的例外）。
- 佐证：第十轮提交 `1a6f0a8f1d`（`vk 门债 20→0`）即台账 action 描述的重编/登记工作的落地。
- 结论：台账描述「20 条 FAIL」是修复前的旧债读数，**已修未结项**。state `open → done`，
  evidence 追加本报告路径。

## 2. D6 — 第十轮 gate 的「TASKS 未被改」断言：本轮真修，结项

- 改前实测（独立复跑）：`bash .pi/plans/2026-12-04-第十轮-派发/gate.sh` 一度 rc=0；
  随后 lane b 正当落盘 `TASKS/next/T82.md`（其文件边界内的合法改动）后同一命令变
  **rc=1，红在 `MISS: TASKS 被改`** —— 证实该断言（`git diff --quiet -- TASKS/`，
  工作区 vs index）随任何后续轮次合法改 TASKS/ 必红，即 D6 本体，不是已修未结项。
- 修复（父代理 L0 授权，超出 lane a 原文件边界）：只改 gate.sh 那一句，改成按第十轮
  自己的提交 `1a6f0a8f1d` 判 SSOT 数字文件（`TASKS/README.md|G1.md|G2.md`），
  工作区状态不判。
- 改后实测：工作区仍带 lane b 的 T82.md 未提交改动，
  `bash .pi/plans/2026-12-04-第十轮-派发/gate.sh` → **rc=0**，
  `ok: 该轮提交未改 TASKS SSOT 数字文件（工作区不判）`（时间稳定证明）。
- 阴性对照（报告内读数）：取最近一次真改 `TASKS/README.md` 的提交
  `c45c848047`（`git log -1 --format=%h -- TASKS/README.md`）跑同一谓词
  `git show --name-only --format='' c45c848047 | grep -qE '^TASKS/(README\.md|G1\.md|G2\.md)$'`
  → **判红（正确）**。state `open → done`。

## 3. D2 — 05-vk 是否拆快扫/全扫两档：裁决 = **维持现口径**

现口径：`scripts/check-doctor.sh` 的 `FAST=` 列表不含 `05-vk.sh`，05-vk（§5 vk 版本账 +
§5d 内核身份表）只在 `ALL=` 档跑。

理由：
1. **墙钟超 FAST 总预算**。本轮实测 `--only 05` = 7.1s（父代理 6.3s，浮动但同量级），
   而 FAST 总预算是 6s（脚本头注释：`fast 总墙钟会响「>6 s」的软 WARN`，实测基线已 ~5.6s）。
   单独这一个门就超整个 FAST 预算，塞进去必然每次收尾都顶爆软 WARN——
   正是脚本 2026-11-05 审计轮点名要拆的「恒响的告警等于没告警」形态。
2. **05 是常驻重件**。vk 镜像解压 + 132 行 registry 单调性 + 159 行身份表比对，
   脚本注释自己把 §05-vk 列为「常驻重件」（单门预算按 11–12s 上限写）。
3. **债已清零，快扫无对象**。快扫的意义是「早发现新增硬错」；D1 已证 FAIL=0 且
   registry/身份表核账走全量，硬错会先在其他廉价门（如 registry 一致性）冒头；
   05 全量在收尾门必跑（ALL 档），漂移不会漏检。
4. **不为改而改**。拆档要新增/改造子门 + 调 FAST 预算 + 重做基线读数，收益只有
   「FAST 墙钟 +7s 但仍在预算外跑」——负收益。

代价读数汇总：`--only 05` 7.1s（本轮 worker）/ 6.3s（父代理）；FAST 现基线 ~5.6s / 预算 6s；
ALL 全量正常 ~24s 量级（脚本注释）。若未来 05 瘦身到 <2s，可重开此裁决。

state `open → done`，note 写一句裁决。

## 4. 不动项确认

- C4、D5：保持原 state（本轮 gate 也校验其仍 open/blocked）。
- `TASKS/NEXT.md`、`scripts/`、`TASKS/next/T82.md`：未改（`git status` 可验）。
- 零外发：本轮无任何邮件/评论/MR 动作。

## 5. 复跑命令清单（验收者可逐条重放）

```sh
bash scripts/check-doctor.sh --only 05            # 期望 FAIL=0（WARN≈5）
bash .pi/plans/2026-12-04-第十轮-派发/gate.sh      # 期望 rc=0（工作区有合法 TASKS 改动也须 rc=0）
python3 scripts/pending-queue.py --check          # 期望 rc=0
python3 scripts/pending-queue.py --brief
bash .pi/plans/2026-12-04-第十二轮-台账去腐与通信巡检/gate.sh --lane a   # 期望 rc=0
```
