# 发信前二次核对闸门（send-approval）上线报告（2026-12-01）

## 0. 一句话

用户 2026-12-01 改外发口径：**发信前必须显式通知用户二次核对**（取代 11-27「默认一律允许、发完报备」）。
本 lane 交付 = `scripts/send-approval.sh`（request / approve / status / selftest）+ `versions/send-approvals.tsv`
（批准台账，指纹绑定「批的是哪一版」）+ `patches/upstream/SEND-TEMPLATE.sh` 第二道硬门 + `versions/send-calibration.tsv`
（校准台账，两条真实校准）。**未 commit、未发信**。

## 1. 机制

### 1.1 文件与职责

| 文件 | 职责 |
|---|---|
| `scripts/send-approval.sh` | 申请 / 批准 / 查询三动作；三态 rc 0/1/2；`--selftest` 五条断言（四类场景） |
| `versions/send-approvals.tsv` | 唯一真源：每系列一行，`pending → approved`，行内钉住**内容指纹**与投出件清单 |
| `out/mail-<UTC日期>/APPROVAL-REQUEST.md` | 给用户看的待发摘要（脚本生成；同日多系列时旧单改名留档） |
| `patches/upstream/SEND-TEMPLATE.sh` | 门 0 = preflight receipt（原有）；**门 1 = 用户二次核对已批准且指纹一致**（本次新增） |
| `versions/send-calibration.tsv` | 规则性校准台账（日期 / 来源 / 规则 / 适用面 / 证据） |

### 1.2 流程（四步）

1. `scripts/send-approval.sh --request --series patches/upstream/<系列> [--send-sh <SEND.sh>]`
   → 写 `APPROVAL-REQUEST.md`、台账记 `pending` + 指纹，并向 **stdout 打印醒目「待用户核对」段**。
2. agent 把申请单/摘要**呈给用户核对**（本闸门的目的）。
3. 用户批准后 `scripts/send-approval.sh --approve --series <系列> --by <用户> [--note "…"]`
   → 台账 `pending → approved`；**若当前指纹 ≠ 申请时指纹 ⇒ rc=1 拒绝**，提示重新 `--request`。
4. 投递脚本（新模板拷贝）真发前跑门 1：`--status` rc=0 才放行。

### 1.3 内容指纹（判「批的是哪一版」）

```
fingerprint = sha256( sort( sha256(每个投出件) ) )
```

投出件集合 = `--send-sh` 里可静态解析的 `send <glob>` 行（相对 SEND.sh 目录展开）；解析不到（`mapfile` 数组体例、
或没给 `--send-sh`）⇒ 系列目录下 `*.patch`（按名排序）。**集合本身也记进台账 `artifacts` 列**，`--status` 按同一集合复算，
文件缺失同样算 stale。⇒ 改了任一投出件、换版本、删件，都会让旧批准失效。

### 1.4 退出码（三态）

| rc | 含义 |
|---|---|
| 0 | `approved` 且当前指纹 = 台账指纹 ⇒ 可发 |
| 1 | `no-approval` / `pending` / `stale`（批准后内容已变）⇒ 拒发 |
| 2 | 用法或环境错误（缺 `--series`/`--by`、目录不存在、投出件算不出指纹） |

### 1.5 台账列（TAB 分隔）

`series  status  fingerprint  by  approved_utc  requested_utc  request_doc  note  artifacts`

## 2. 判据（可复现）

| 场景 | 期望 |
|---|---|
| 未 `--request` 就 `--approve` | rc=1，提示先 request |
| request 后改投出件再 approve | rc=1，「内容已变」+ 重新 request |
| 正常 request → approve | rc=0；`--status` = approved / rc=0 |
| approve 后改投出件 | `--status` = stale / rc=1 |
| SEND 模板：no-approval / pending / stale | exit 1，打印 `--request …` 提示 |
| SEND 模板：approved + 指纹一致 | 过门 1（继续到后续 send 段） |

## 3. `--selftest` 实测（mktemp + `git init` 夹具，每例独立仓库）

```
$ bash scripts/send-approval.sh --selftest
selftest ok: 1/4 未 request 就 approve ⇒ rc=1
selftest ok: 2/4 request 后内容改变再 approve ⇒ rc=1（内容已变）
selftest ok: 3/4 正常 request→approve ⇒ rc=0
selftest ok: 3b/4 approve 后 --status ⇒ approved + rc=0
selftest ok: 4/4 approve 后内容再变 ⇒ --status 报 stale（rc=1）
selftest: pass=5 fail=0
```

四类场景 = 任务要求的四例（第 3b 条把「approved + 指纹一致」显式钉住，避免只验 rc 不验状态）。rc=0。

## 4. 真实系列实跑（`dwc3-v9-draft-20261111`，DRAFT 未投递、无 SEND.sh）

选它做 request→approve 演示：**真实系列目录 + 天然不可发**（DRAFT；目录内没有 SEND.sh），不会给在飞系列留假批准。

### 4.1 `--request` stdout（醒目段原文）

```
════════════════════════════════════════════════════════════════
⚠  待用户核对：dwc3-v9-draft-20261111（1 枚）——未获批准，真发必被拒
════════════════════════════════════════════════════════════════
  申请单      : out/mail-20261201/APPROVAL-REQUEST.md
  内容指纹    : c1dd6b0db1ff95a6d1055b83665c043d253705dc2a7a0d90f2cd7e9d4303118e
  preflight   : -（未找到（尚未跑 send-preflight））
  收件人      : To 0 / Cc 0
  逐枚 Subject:
    1) [PATCH v9 DRAFT 1/3] dt-bindings: usb: snps,dwc3: two connectors are two endpoints of one port

  👉 请用户核对上面这份申请单；批准：scripts/send-approval.sh --approve --series patches/upstream/dwc3-v9-draft-20261111 --by <用户名>
════════════════════════════════════════════════════════════════
```

（该草案目录无 SEND.sh，故收件人 0/0；收件人解析在 §7 用两种真实 SEND.sh 体例单独验证。）

### 4.2 `APPROVAL-REQUEST.md` 原文

```markdown
# 待用户核对：dwc3-v9-draft-20261111

series: dwc3-v9-draft-20261111
requested_utc: 20261201T135218Z
series_dir: patches/upstream/dwc3-v9-draft-20261111
send_sh: （未提供）
patch_count: 1
fingerprint: c1dd6b0db1ff95a6d1055b83665c043d253705dc2a7a0d90f2cd7e9d4303118e

## 投出件（1 件，各自 sha256）

- patches/upstream/dwc3-v9-draft-20261111/v9-0001-dt-bindings-usb-snps-dwc3-two-connectors-one-hs-bus.patch — d7bd2c6bdf92b967bcc9b55737db5a110682bd5971ef5e0b0b8f9a99487257a8

## 逐枚 Subject

1. [PATCH v9 DRAFT 1/3] dt-bindings: usb: snps,dwc3: two connectors are two endpoints of one port

## 收件人

- To（0）: 
- Cc（0）: 
- 地址总数: 0（To + Cc 去重后）

## send-preflight receipt

- 路径: -
- sha256: -
- 结论行: 未找到（尚未跑 send-preflight）

## git diff --stat 汇总

- 工作区:  3 files changed, 49 insertions(+), 9 deletions(-)
- 暂存区: -

## 每枚 commit message 前 8 行

### patches/upstream/dwc3-v9-draft-20261111/v9-0001-dt-bindings-usb-snps-dwc3-two-connectors-one-hs-bus.patch

    DRAFT -- not sent.  Rework of the v8 binding per Rob Herring's review of
    2026-11-10 16:36Z (<20261110163640.GA85824-robh@kernel.org>):
    and, for the GPIO property:
    Two connectors sharing one High Speed D+/D- pair are two mux'ed data
    streams of one port, so they become endpoint@0 and endpoint@1 of port@0
    (the Super Speed lane stays port@1).  The GPIO that selects between them
    is no longer described by a private "port-select-gpios" property but by a
    "gpio-mux" controller referenced from "mux-controls", and the endpoint of

## 批准方式

    scripts/send-approval.sh --approve --series patches/upstream/dwc3-v9-draft-20261111 --by <用户名> [--note "..."]

内容指纹变了（改过投出件 / 换版本）⇒ 必须重新 --request，让用户再看一版。
```

### 4.3 `--approve` 与 `--status`

```
$ bash scripts/send-approval.sh --approve --series patches/upstream/dwc3-v9-draft-20261111 --by 测试用户 --note "demo only — DRAFT 系列，不用于真发"
✓ 已批准：dwc3-v9-draft-20261111（by 测试用户）
  fingerprint: c1dd6b0db1ff95a6d1055b83665c043d253705dc2a7a0d90f2cd7e9d4303118e（与申请时一致）
  申请单     : out/mail-20261201/APPROVAL-REQUEST.md
approve_rc=0

$ bash scripts/send-approval.sh --status --series patches/upstream/dwc3-v9-draft-20261111
series: dwc3-v9-draft-20261111
status: approved
fingerprint: c1dd6b0db1ff95a6d1055b83665c043d253705dc2a7a0d90f2cd7e9d4303118e
current: c1dd6b0db1ff95a6d1055b83665c043d253705dc2a7a0d90f2cd7e9d4303118e
by: 测试用户
approved_utc: 20261201T135218Z
requested_utc: 20261201T135218Z
request_doc: out/mail-20261201/APPROVAL-REQUEST.md
artifacts: patches/upstream/dwc3-v9-draft-20261111/v9-0001-dt-bindings-usb-snps-dwc3-two-connectors-one-hs-bus.patch
note: demo only — DRAFT 系列，不用于真发
status_rc=0
```

## 5. 批准后内容再变 ⇒ stale（真实系列内容的临时仓库复验）

为避免改仓库内补丁（本轮唯一写入 = 本报告/脚本/模板/两个 TSV），stale 用**同内容的临时 `git init` 仓库**复验：

```
== status after modifying artifact (temp copy of real series):
series: dwc3-v9-draft-20261111
status: stale（批准后内容已变 ⇒ 拒发，重新 --request）
fingerprint: c1dd6b0db1ff95a6d1055b83665c043d253705dc2a7a0d90f2cd7e9d4303118e
current: 1c31b1c48328092c1744b2a7f0ec423e0e7cf35ebae17afa419a073625a50368
by: 测试用户
...
rc=1
```

同场景在 `--selftest` 例 4 里也钉住（不依赖真实仓库）。

## 6. SEND 模板门 1 实测（临时仓库，伪造新鲜 PREFLIGHT_OK receipt 让门 0 先过）

```
== A) 未 request/approve：
✓ preflight receipt 绿且新鲜：reports/artifacts/send-preflight/demo-20261201T134913Z.txt
❌ 未获用户二次核对批准（send-approval --status rc=1）⇒ 拒发：
  series: demo
  status: no-approval
  ...
   先申请：scripts/send-approval.sh --request --series patches/upstream/demo --send-sh $PWD/SEND.sh
rc=1

== B) request+approve 后：
✓ preflight receipt 绿且新鲜：…
✓ 用户二次核对已批准且内容未变：fingerprint: bcd914f3241e19aa213989da6e31ce37ea7576bc00f645de007f728c7876f400
❌ 模板未填写 send 段（demo=demo）⇒ 拒发。…
rc=1   ← 已过门 1，停在模板原本的「未填 send 段」处

== C) 批准后又改投出件：
✓ preflight receipt 绿且新鲜：…
❌ 未获用户二次核对批准（send-approval --status rc=1）⇒ 拒发：
  series: demo
  status: stale（批准后内容已变 ⇒ 拒发，重新 --request）
  ...
rc=1
```

回归：`bash scripts/send-preflight.sh --self-test` 仍 **2/2 绿**（模板原有门 0 判据未变）。

## 7. 收件人解析实测（两种真实 SEND.sh 体例，临时仓库）

| 体例 | To | Cc | 说明 |
|---|---|---|---|
| `dwc3-v17-20261130/SEND.sh`（`TO=`/`CC=` 变量） | 1（`Thinh.Nguyen@synopsys.com`） | 8 | 非注释行的地址；From 与被批 To 从 Cc 中扣除 |
| `out/mail-20261202/SEND.sh`（`send <patch> "to" "cc"` 位置参数） | 8（`mani@`、`lpieralisi@`、`kwilczynski@`、`lee@`、`pavel@`…） | 12 | `send` 块第 1 个含地址续行 = To，其余 = Cc |

规则：只从**非注释行**取地址（注释里的历史 MID/地址不算收件人）；To = `TO=`/`--to=`/`send` 块第 1 续行，
Cc = 全部地址 − To − From。这是**静态近似**（不跑 `git send-email --dry-run`），用途 = 给用户核对摘要，不替代 `mail-rcpt-check`。

## 8. 现有在飞/备料系列 `--status`（台账里没有它们的行 ⇒ 全部 `no-approval`）

```
aw86927-v3-prep-20261124                   rc=1 no-approval
aw86927-v4-prep-20261124                   rc=1 no-approval
aw88461-20261201                           rc=1 no-approval
aw88461-20261201-v2                        rc=1 no-approval
aw88461-20261201-v3                        rc=1 no-approval
charger-icl-20261125                       rc=1 no-approval
coresight-moduletable-20261127             rc=1 no-approval
dwc3-v14-20261124                          rc=1 no-approval
dwc3-v15-20261125                          rc=1 no-approval
dwc3-v16-20261125                          rc=1 no-approval
dwc3-v17-20261130                          rc=1 no-approval
elden-dts-v10-20261126                     rc=1 no-approval
elden-dts-v8-20261125                      rc=1 no-approval
elden-dts-v9-20261126                      rc=1 no-approval
elden-dts-v9-prep-20261124                 rc=1 no-approval
kaanapali-tnoc-periphid-20261127           rc=1 no-approval
m6-dsi-phy-v3-20261126                     rc=1 no-approval
novatek-nt36536-panel-v1-20261201          rc=1 no-approval
novatek-nt36536-panel-v2-20261201          rc=1 no-approval
nt36536-ts-20261201                        rc=1 no-approval
sm8750-tnoc-periphid-20261127              rc=1 no-approval
v4l2-compliance-iris-20261127              rc=1 no-approval
```

台账里唯一的行 = 上面 §4 的 `dwc3-v9-draft-20261111 / approved / by 测试用户`（校验用，DRAFT 且无 SEND.sh）。

## 9. 校准台账（`versions/send-calibration.tsv`，两条真实校准）

| date | source | rule | applies_to | evidence |
|---|---|---|---|---|
| 2026-12-01 | user | 发信前必须显式通知用户二次核对（配 request/approve + 指纹） | all | 本条（AGENTS.md 外发策略 12-03 段、send-approval.sh、台账、SEND 模板门 1） |
| 2026-12-01 | user（转述 Konrad Dybcio） | commit message 要人话、只写直接相关内容、通用代码不得写产品/平台特例、不加无用东西 | kernel series | Konrad 原话五句（逐字，见 TSV） |

## 10. 边界与遗留

1. **既有系列的 `SEND.sh` 是旧模板拷贝，不含门 1**（本轮硬约束 = 不改它们）。新建投递目录 copy 新模板即自动带门；
   既有系列（上表 22 个）在真发前仍需人工按 §1.2 走 request/approve。是否批量把门 1 回填进旧 `SEND.sh` 属下一轮决策。
2. **日期口径**：脚本按 UTC 当天生成 `out/mail-<日期>/`，本机时钟 = 2026-12-01，故实测申请单落 `out/mail-20261201/`；
   项目叙事日期（本报告/校准台账/文件名）= 2026-12-01。
3. **收件人是静态近似**（§7），不联网、不做 RCPT 探测；RCPT 面仍由 `send-preflight --send-sh` 的 G4 负责。
4. **demo 批准行**留在台账里（`by 测试用户`，note 已写明 demo only）：该系列 = DRAFT 且无 SEND.sh，不可发；
   若日后要真投，内容必变 ⇒ 指纹失效，须重新 `--request` 让用户批新一版。
5. **`git status --porcelain`** 里本 lane 的文件 = `patches/upstream/SEND-TEMPLATE.sh`（M）、`scripts/send-approval.sh`（??）、
   `versions/send-approvals.tsv`（??）、`versions/send-calibration.tsv`（??）、本报告（??）；
   其余（`.pi/plans/…`、`scripts/README.md`、`scripts/msg-style-check.py`、`archive/20261219-reports-old/upstream-style-audit-20261201.md`）是并行 lane 的在写文件，本轮未触碰。
6. **门禁**：`bash -n` 绿（脚本 + 模板）；`shellcheck -S warning` 无告警；`check-doctor.sh --fast` **FAIL=0 / WARN=1**
   （WARN = 本报告尚未被入口文档引用，`s07-08-docs.py` §8f 粗筛；父代理把本报告挂进 INDEX/TASKS 后消失，
   不是本 lane 可写面 —— 本轮唯一写入不含入口文档）。
