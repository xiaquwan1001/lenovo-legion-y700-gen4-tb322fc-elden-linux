# PLAN — 第八十六轮（2026-12-12，四 lane：send-gate 收口 / droidloom 64 / ATL 下一缺口 / 上机只读）

> 依据 = `reports/todo-sweep-20261212.md` §1/§2、`reports/send-gate-unify-verify-20261212.md` §0（5 FAIL 全同根因）、
> `reports/round-80-summary-20261211.md` §3 项 4、`out/atl-coverage-r49-20261208/gaps.tsv`。
> 用户本轮交办：**至少推进 droidloom、ATL、上机线**。全部 lane 文件面互斥；设备 lane 串行持锁。
> 零外发、零设备写（设备 lane 只读）。

## 0 现查基线（L0 本轮现跑）

| 读数 | 值 | 命令 |
|---|---|---|
| `check-doctor` | **FAIL=0 / WARN=20 / rc=0** | `bash scripts/check-doctor.sh` |
| send-gate 复核 | 37 PASS / **5 FAIL**（全因 `scripts/send/gate.sh` 不转发 `--base/--tree/--allow-verbose`） | `reports/send-gate-unify-verify-20261212.md` §1 |
| 设备 | **在线（Linux）**，内核 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d` | `scripts/device-ctl who` |
| bot-review | 未处理 36（真 backlog 7 / 已记账 26 / 漂移 3），本轮处置见任务台账 r85 报告 §6 | `reports/bot-review-triage-r85-20261212.md` |
| 工作区 | 86 项未提交（send-gate 统一 + 12-12 各报告），L0 收口时统一提交 | `git status --short \| wc -l` |

## lane 表

| lane | 角色 | 写面（互斥） | gate | 依赖 | 资源 |
|---|---|---|---|---|---|
| **S 投递入口收口** | worker | `scripts/send/**`、`scripts/send-gate.sh`、`patches/upstream/SEND*.sh/template`、仓库文档里 send-gate 用法段、`~/.pi/agent/skills/software-development/upstream-mail-ustc/SKILL.md`、`reports/send-gate-fix-20261212.md` | `bash scripts/send/selftest.sh` rc=0；4 个活跃系列 `check` 出绿 receipt（aw88461-v2 / elden-dts-v13 / r80-q6apm / wcn7861-bt-v5）；复核报告里 5 条 FAIL 逐条转 PASS | 无 | 1–2 核 <10 min |
| **D droidloom 64** | worker | `scripts/droidloom-64-upgrade.sh`（新）、`out/droidloom-r86/**`、`reports/droidloom-64-prep-20261212.md` | 脚本 `--check` / `--selftest` rc=0；T110 #8/#9 判据在 64 树重跑读数落盘；`#112` base 现查；**不改设备** | 无（网络只读 gh） | ≤80 gh/lore 请求 |
| **A ATL 下一缺口** | worker | `out/atl-gap-r86/**`（新前缀）、`patches-userland/atl-gap-r86-20261212/**`、`reports/atl-gap-r86-20261212.md` | 新前缀与基线前缀**只差改动的 jar/so**；同一 APK before/after verdict 对（改前阴性对照仍在）；`ran_ok` 分母 16 现算 | `~/.local/atl-gap-r69` 只读 | slots 申请，≤8 核 |
| **P 上机只读** | physical-exec | `reports/device-r86-20261212.md`、`out/device-r86/**` | `bash scripts/device-regression.sh --quick` 基线读数；三条只读取证（journal 刷速 / input 设备计数 / ydotoold 重启）；**零写设备**；整笔持 `scripts/device-lock.sh` | 无（设备在线） | 设备 10 min 串行 |
| **V 复核** | verify-worker | `reports/r86-verify-20261212.md` | 独立重跑 S/D/A/P 四 gate，PASS/FAIL/不可核矩阵 | 四 lane 完成 | 轻 |

## 验收口径

- **S**：复核里 1.3/6.3/6.4 三条 FAIL 必须由「文档命令实跑 rc=0」而非改判据关掉；`--base/--tree/--allow-verbose` 真转发且有负例（乱填 base ⇒ rc≠0）。
- **D**：只出「64 树判据读数 + 升级脚本 + 候选补丁对账」，不写设备；`#112` 若无回包就记「零回复」。
- **A**：必须先给「下一缺口 → 可实现/语义不可达判词 + 判据」再动手；跑起来后 `ran_ok` 数字上升或给出不可达的机检理由；**禁止**改基线前缀。
- **P**：只读数 + 一行结论；任何设备写动作一律停手回报。

## 不派（本轮）

- `versions/**`、`TASKS/**`、`INDEX.md`、`DEVICE/**`：L0 收口时写。
- 设备写（droidloom 64 装机 / 内核试验）：需用户逐次放行。
- 外发邮件：日期门按 `out/mail-20261209/CALENDAR.tsv`，本轮零外发。
