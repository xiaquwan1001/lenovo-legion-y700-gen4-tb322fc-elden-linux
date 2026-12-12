# PLAN — 邮件审查/投递脚本统一（2026-12-12）

> 用户裁定：默认放行所有推荐。目标 = **一个入口、一份状态**；`SEND.sh --yes` 不再能绕过
> preflight / 批准 / 频率三道门。完成后再派下一轮（todo-sweep 的 G1/G3/G4/G5 lane）。

## 0 现状（问题）

- `scripts/send-preflight.sh`（585 行，产 receipt）、`scripts/send-approval.sh`（691 行，台账+指纹）、
  `scripts/send-rate.py`（864 行，频率台账）、`patches/upstream/SEND-TEMPLATE.sh`（131 行，消费三道门）、
  **35 个 per-series `SEND.sh`**（各自复制/变体，质量不一）。
- 实际漏洞：`aw88461-v2-20261220/SEND.sh --yes` 不读 receipt/批准/频率；审批指纹不含 `SEND.sh`/`SEND.conf`
  ⇒ 批准后改 CC 不失效。

## 1 契约（父会话定，lane 不许自行改）

| 项 | 定值 |
|---|---|
| 唯一入口 | `scripts/send-gate.sh`（薄 wrapper → `scripts/send/gate.sh`） |
| 子命令 | `check` / `request` / `approve` / `status` / `send` / `record` / `init` / `selftest` |
| 系列定位 | `--series patches/upstream/<dir>` |
| 系列规格 | `<dir>/SEND.conf`（shell `KEY=value`）：`SERIES_NAME`（频率门族名）、`TO`、`CC`、`FROM`（可选）、`PATCH_GLOB`（可选默认先 `*.patch` 再 `series/*.patch`）、`PATCH_VERSION`（可选；给了就断言每封 Subject 含 `[PATCH v<N> `） |
| 件发现 | 根目录 `*.patch` 为空才回退 `series/*.patch`；顺序按文件名排序；cover 必须在首位（若有） |
| receipt | `reports/artifacts/send-gate/<dir>-<YYYYmmddTHHMMSSZ>.txt`，含 `PREFLIGHT_OK <SERIES_NAME> <path> <ts>`，门红只印 `PREFLIGHT_FAIL` |
| 批准台账 | `versions/send-approvals.tsv`（格式不变；新增列的改动须兼容旧 9 列） |
| 指纹 | `sha256( sorted(sha256(每个 patch)) + sha256(SEND.conf) )` ⇒ **改 CC/收件面/件集合都会 stale** |
| 频率台账 | `versions/send-log.tsv`（格式不变；`record` 走 `send-rate.py --record`） |
| `check` | 跑 preflight 全门（含 `--series` 布局）；写新 receipt；不联网发信 |
| `request` / `approve` / `status` | 复用现有 approval 逻辑；`request` 的摘要列出 TO/CC/全部件/指纹 |
| `send` | **硬序**：① fresh receipt（<24h，无 FAIL）② approval approved 且指纹一致 ③ 当天 rate clear ④ 批量发送 ⑤ 每封 250 确认断言 ⑥ 自动 `record`。任一红 `exit 1`；**无 force 开关** |
| `send --dry-run` | 只跑 ①–③ + 发送器 dry-run，不写台账、不发信 |
| 退出码 | 0 通过 / 1 门拒 / 2 用法或环境错 |
| 兼容 | 旧脚本路径保留 **wrapper**（打印 deprecation 到 stderr，转发参数）；旧系列 `SEND.sh` 不动；**5 个活跃系列**改 `SEND.conf` + 3 行 `SEND.sh` shim（`exec send-gate.sh send --series <dir> "$@"`，无参 = dry-run，`--yes` = 真发） |
| 自测 | `scripts/send/selftest.sh`：本地 SMTP sink，覆盖 8 条阴性控制 + 1 条正例；不碰真台账 |

## 2 lane 表

| lane | 角色 | 写面（互斥） | gate | 依赖 | 资源 |
|---|---|---|---|---|---|
| **A core** | worker | `scripts/send/**`（新）、`scripts/send-gate.sh`、`scripts/send-{preflight,approval}.sh` + `scripts/send-rate.py` 的 wrapper 化 | `bash scripts/send/selftest.sh` rc=0；`bash scripts/send-gate.sh --help` | — | 主机 CPU 轻 |
| **B migrate** | worker | `patches/upstream/{aw88461-v2-20261220,m8-mdss-v6-20261220,r80-q6apm-check-20261211,elden-dts-v13-20261209,wcn7861-bt-v5-20261208}/SEND.conf` + 同名 `SEND.sh`（改 shim）、`patches/upstream/SEND.conf.template`、`patches/upstream/SEND-TEMPLATE.sh`（改成指针）、**M8 4 枚 Subject `v6`→`v7` + README 本次投递段** | `bash -n` 全过；M8 `PATCH_VERSION=7` 与 Subject 一致；`SEND.sh` 无参 = gate `send --dry-run`，**缺 receipt/批准时 rc=1 是设计**（`check`+`approve` 后才 rc=0） | 契约（不依赖 A 代码存在） | 轻 |
| **C docs** | worker | `TASKS/UPSTREAM.md` §7 投递口径、`patches/upstream/*/README.md` 里的发送命令、技能 `upstream-mail-ustc` 指针 | `grep` 无旧入口的「唯一入口」表述；`docs-health --brief` 无新增红旗 | 契约 | 轻 |
| **D verify** | verify-worker | 只读；写 `reports/send-gate-unify-verify-20261212.md` | 独立重跑 A 的 selftest + B 的 5 个 dry-run + 一次 aw88461 v2 全链 dry-run；查 docs 与实现一致 | A+B+C 完成 | 轻 |

拆分依据：A/B/C 文件面互斥；D 只读。**多 writer 不用 worktree**（写面无交叠）；若出现同文件冲突，由父会话裁定。
设备/内存：本轮全主机侧，不占设备租约、不占 mem-slot。

## 3 验收（父会话复核）

1. `scripts/send-gate.sh check --series .../aw88461-v2-20261220 --tree <pristine> --base f8943fa8851c --date 2026-12-20` → **发当日** rc=0；12-12 预跑因 send-rate 间隔层用真实 now（now−12-11=1 天）必 `PACE-BLOCKED`，属已知、非门缺陷。
2. 阴性控制（selftest 内）：缺 receipt / 旧 receipt / 未批准 / 改 CC（SEND.conf）/ 改一封 patch / 频率红 / Subject 编号坏 / 非 ASCII → 全 `exit 1`。
3. 正例（本地 sink）：1 批 N 封，每封 250 确认，`record` 写临时台账，**不碰** `versions/send-log.tsv`。
4. `bash patches/upstream/aw88461-v2-20261220/SEND.sh`（无参）→ 只 dry-run；`--yes` 在未批准时 `exit 1`。
5. 旧路径 wrapper：`scripts/send-preflight.sh --self-test` 仍绿（转发）。
6. 全程不发信、零设备动作（唯一例外 = 2026-12-12 M8 误发事故，见 `reports/incident-accidental-m8-send-20261212.md`）。

## 3.1 裁定记录（2026-12-12 04:4x）

- preflight `--self-test` 例 2：由 A 改为测 gate 的 receipt 判据（退役模板不再被测）；旧 wrapper `--self-test` 保持 4/4 绿。
- M8：`SERIES_NAME=m8-mdss-v7-20261220`（v6 已于 12-02 实投，本次是对 Konrad 评审的下一版）；**件同步改 v7**（4 个 Subject + README 本次段），目录名保留历史名。`send-rate` 两版同族 `family:m8-mdss`。
- `PATCH_VERSION` 断言进 gate，防「目录/件/Subject」版本再次漂移。

## 3.2 复核结论（2026-12-12 05:2x）

D lane：42 判据 37 PASS / 5 FAIL（同一根因 = gate 不转发 preflight 的 `--base/--tree/--allow-verbose`）。
父会话已修：`scripts/send/gate.sh` 增加 `--tree/--base/--allow-verbose/--date` 透传；SKILL 的 `send` 行补 `--yes` 语义；selftest 复跑 **18/18**。
剩余两条按设计重分类：`SEND.sh` 无参 rc=1（无 receipt/批准）、aw88461 预跑 rc=1（间隔层真实 now）。
详见 `reports/send-gate-unify-verify-20261212.md` 的「父会话修复后复跑」节。

## 4 后续

D 绿后派下一轮（todo-sweep）：G1 doctor 三态、G3 bot-review 三态、G4 cursor-capture、G5 设备面（串行）。
