# PLAN — 下一轮（2026-12-12，todo-sweep 落地）

> 依据 = `reports/todo-sweep-20261212.md` §1/§2。本轮在「发送门统一」（`.pi/plans/2026-12-12-send-gate-unify/`）
> 之后开跑；G2（上游备料）暂不开，避免与统一入口改 `patches/upstream/` 撞车。
> 全部 lane 文件面互斥；设备 lane 串行。

## lane 表

| lane | 角色 | 写面 | gate（基线） | 依赖 | 资源 |
|---|---|---|---|---|---|
| **G1 门面** | worker | `scripts/doctor/49-serial-evidence.sh`（A3/A5 段）、`reports/warn-triage-20261212.md` | `bash scripts/check-doctor.sh` **FAIL=0/rc=0**（基线 FAIL=1/WARN=19/rc=1）；负例仍红 | 无 | 1 核 <15 s |
| **G3 bot-review** | worker | `reports/bot-review-triage-r85-20261212.md`、`out/botreview-r85/**` | `python3 scripts/bot-review-check.py --offline --series-dir patches/upstream`（基线 rc=1/36；每条三态判词，High 12 必有结论） | 无 | 网络 ≤80 请求，节流 ≥30 min |
| **G4 用户面** | worker | `tools/cursor-capture.c`（或 `scripts/`）、`packaging/elden-userland/**`、`reports/stevia-344-verdict-20261212.md` | `./tools/cursor-capture --selftest`（需先写，W2）+ `bash packaging/elden-userland/tools/verify.sh` | 无 | 1–2 核 <5 min |
| **G5 设备只读** | physical-exec | `reports/iio-rate-and-phoc-inputbloat-20261212.md` | `bash scripts/device-regression.sh --quick`（8P/0F/2S）；只读 ssh；持 `scripts/device-lock.sh` | DPU 探索 lane 已结束（2026-12-12 12:25） | 设备 10 min |
| **V 复核** | verify-worker | `reports/next-round-verify-20261212.md` | 独立重跑 4 个 gate；不通过项一行一条 | G1/G3/G4/G5 完成 | 轻 |

## 验收口径

- G1：`check-doctor` FAIL=0；三态判据负例（杀 fanout / 陈旧日志）仍 FAIL；WARN 19 条逐条「本轮修/已登记豁免+到期」。
- G3：36 条逐条「真 backlog / 已处理未记账 / key 漂移」；真扫前 `--cache-ttl 1800`，`--record` 只列命令由父会话执行。
- G4：`cursor-capture --selftest` 含「无 PAINT_CURSORS 必报错」负例；stevia 取证落盘 + 7 件 data 转 deb 的 sha/冲突面清单（标「未上机」）。
- G5：只读取证三读数（journal 刷速、`/proc/bus/input/devices` 计数、ydotoold 重启次数）+ 主机侧限速草案；**不写设备**。
- V：4 个 gate 的原始输出 + PASS/FAIL/不可核矩阵；任何「声称改了但没改」与 SSOT 冲突逐条列出。

## 不派（本轮）

- **G2 上游备料**：等 send-gate 统一入口验收后再派（同一写面）。
- 任何 `versions/**`、`TASKS/**` 写入：父会话审核后执行。
- 外发与设备写：需用户逐次放行（H16 已一次性放行的 5 封 ping 除外，走 RUNBOOK）。
