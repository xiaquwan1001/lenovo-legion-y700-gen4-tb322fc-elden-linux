# droidloom-cell-net step 1 超时加固 · 改前/改后对照（第八十七轮 lane，2026-12-12，宿主侧离线可验 · 零设备写）

> 任务书 = `scripts/droidloom-cell-net.sh` 的 step 1 超时加固（r86 报告 §3 末行「另一条独立小改」）。
> 改前读数来源：`reports/droidloom-cellnet-r86-20261212.md` §0②/§1/§3（设备只读，133/134 s ×3、本 boot 32 min、26.8×）。
> 本轮**只在宿主改一个文件**：`scripts/droidloom-cell-net.sh`。无 ssh / 无 device-lock / 无 nft / 无 unit 改动。

## 0 结论

| 项 | 改前 | 改后 |
|---|---|---|
| step 1 单次 adb 调用的最坏耗时 | **无上限**（实测 133 s / 134 s / 32 min；r86 §0②） | `timeout -k 2 15`（`DL_ADB_TIMEOUT`）；有预算时再截到「剩余预算」 |
| 总预算口径 | **迭代计数**（`t += EGRESS_POLL`，只有 sleep 之后才涨） | **挂钟**（`START=$(date +%s)`，每轮顶部 `$(( $(date +%s) - START ))` 判边界） |
| 名义 5 s 预算的实际耗时（adb 替身阻塞 = 30 s） | 外层 `timeout 45` 才收手（脚本自己无边界，**45.00 s 被杀**） | **5.02 s**，`[skip]` + rc=0 |
| 生产尺度 300 s 预算 + adb 替身 `sleep 200` | 永远到不了自己的 300 s 边界 ⇒ systemd 480 s `SIGTERM`（`Result=timeout`） | **实测 300 s** 内 `[skip]` + rc=0（T1b，见 §2） |
| `[skip]` / `[ok]` 语义与退出码 | — | **不变**：预算耗尽仍是 `[skip]` + `rc=0`（unit 保持 active，判据归 `check`） |

## 1 外部调用清单（改前 → 改后）

改前（`git show HEAD:scripts/droidloom-cell-net.sh`）里所有外部调用，按「是否套 timeout / 预算来源」列表：

| # | 调用点（函数） | 实际命令 | 改前套 timeout？ | 改前预算来源 | 改后 |
|---|---|---|---|---|---|
| 1 | `adb_run`（唯一的 adb 出口；`cell()`/`probe_cell()`/`wait_cell_egress`/`cmd_check` 全走它） | `runuser -u xuqianhui1001 -- adb …` 或 `adb …` | **否** | 无（step 1 只靠迭代计数「5 s/轮」） | `timeout -k 2 $(call_limit 15)` ⇒ 单次 ≤15 s 且 ≤ 本轮剩余 |
| 2 | `probe_tcp53` | `timeout 3 bash -c "exec 3<>/dev/tcp/…/53"` | 是（3 s） | 固定 | 不变 |
| 3 | `dns_answer_ok` | `timeout 6 nslookup …` / `timeout 6 bash -c …` | 是（6 s） | 固定 | 不变 |
| 4 | `resolver_candidates` | `resolvectl status` | **否** | 无 | `timeout -k 2 5`（`DL_CMD_TIMEOUT`） |
| 5 | `nft_table_dump` | `nft list table ip …` | **否** | 无 | `timeout -k 2 10`（`DL_NFT_TIMEOUT`） |
| 6 | `apply_nft_table` | `nft delete table ip …` / `printf … \| nft -f -` | **否** | 无 | `timeout -k 2 10` |
| 7 | `drop_nft_table` | `nft delete table ip …` | **否** | 无 | `timeout -k 2 10` |
| 8 | `cmd_revert` | `nft list` / `nft delete` | **否** | 无 | `timeout -k 2 10` |
| 9 | `host_uplink_state` | `ip -br a show wlan0` | **否** | 无 | `timeout -k 2 5` |
| 10 | `wait_cell_egress` 的轮间 `sleep` | `sleep $EGRESS_POLL` | — | 迭代计数累加 | `budget_sleep`：睡到「本轮剩余」为止，不越界 |
| 11 | `detect_resolver` 的轮间 `sleep` | `sleep $RESOLVER_POLL` | — | 迭代计数累加 | 挂钟：`started=$(date +%s)`，`waited=$(( $(date +%s) - started ))` |

挂钟预算实现（新增，`adb_run` 之前）：

```
elapsed_now()  # $(( $(date +%s) - START ))
budget_left()  # BUDGET - elapsed，负数归 0
call_limit N   # 无预算 ⇒ N；有预算 ⇒ min(N, 剩余)；剩余 0 ⇒ 0（不再发起调用，adb_run 直接 return 124）
budget_sleep S # 有预算时 S = min(S, 剩余)
```

`START`/`BUDGET` 只在 `wait_cell_egress` 里置位（`START=$(date +%s)`、`BUDGET=$EGRESS_WAIT`），返回前置回 0 ⇒
`check`/`revert` 路径不受影响（单次上限固定为该类默认值）。

## 2 负例实测（挂钟数字，全部本轮实跑）

| 用例 | 命令 | 改前 | 改后 |
|---|---|---|---|
| 同口径缩放（预算 5 s，adb 替身 `sleep 30`） | `DL_ADB=<stub sleep30> DL_ADB_USER= DL_WAIT_EGRESS=5 DL_EGRESS_POLL=1 bash scripts/droidloom-cell-net.sh apply` | **45.00 s 被外层 `timeout -k 2 45` 杀掉**（脚本自身无边界，`ExecMainStatus=124` 形态） | **5.02 s**，`[skip]` + `rc=0`（外层 rc=0，非 124） |
| T1 负例缩放版（`--selftest`，预算 10 s，adb = `sleep 200`） | `bash scripts/droidloom-cell-net.sh --selftest` | —（改前无此用例） | **10 s**，`[skip]`，`rc=0`，journal 行 `等满 10s（挂钟 10s）` |
| **T1b 负例保真尺度**（预算 300 s = 生产默认，adb = `sleep 200`） | `DL_SELFTEST_FULL=1 bash scripts/droidloom-cell-net.sh --selftest` | 133 s/次 × 无穷 ⇒ 480 s systemd 强杀（r86 §0②） | **实测 300 s**（`等满 300s（挂钟 300s）`，`[skip]`，`rc=0`，断言 ≤315 s 通过） |
| T2 正例（adb 立即成功） | 同上 `--selftest` | — | 0 s 走正常分支：`cell adb 就绪` + `裸 IP 探针 2/2 绿`，**无** `[skip]` |
| T3a 边界（`EGRESS_WAIT=0`） | 同上 | — | 0 s：`[skip]` + `rc=0`，不进循环 |
| T3b 边界（adb 恒挂 `sleep 1000`，`DL_ADB_TIMEOUT=1`，预算 5 s） | 同上 | 改前 = 恒挂（无上限） | **5 s**：`[skip]` + `rc=0`，无死循环 |

改前同口径的「133 s」直接引 r86：`runuser[6620] 09:16:43→09:18:56`（133 s）、`[9316]`（134 s）、`[12232]`（134 s），
单位 5 s 预算 ⇒ **26.8×**；本 boot 活体 `runuser[6189] 14:00:38 → 14:32:52`（32 min）。

## 3 selftest 读数

```
$ bash -n scripts/droidloom-cell-net.sh            # 干净（rc=0）
$ bash scripts/droidloom-cell-net.sh --selftest    # 改前基线：92 通过 / 0 失败（8.7 s）
                                                   # 改后：106 通过 / 0 失败（25.0 s，含 T1/T2/T3）
$ DL_SELFTEST_FULL=1 bash scripts/droidloom-cell-net.sh --selftest
                                                   # 改后：110 通过 / 0 失败（含 T1b 保真尺度 300 s）
```

T1/T3 断言的是「挂钟 ≤ 预算 + 单次 kill 宽限」，不是「迭代次数」——把 `call_limit` 去掉（回到裸 adb）会立刻红
（T1 会耗 200 s+ 并撞外层 `timeout 120`，rc=124）。

## 4 复现命令

```sh
# 改后（宿主，零设备）
bash -n scripts/droidloom-cell-net.sh
bash scripts/droidloom-cell-net.sh --selftest
DL_SELFTEST_FULL=1 bash scripts/droidloom-cell-net.sh --selftest          # 保真 300 s 负例

# 手动同口径（改前/改后都能跑；改前会在外层 timeout 才收手）
printf '#!/bin/bash\nsleep 30\n' >/tmp/adb-sleep30 && chmod 755 /tmp/adb-sleep30
/usr/bin/time -f 'wall=%e s' timeout -k 2 45 env DL_ADB=/tmp/adb-sleep30 DL_ADB_USER= \
  DL_WAIT_EGRESS=5 DL_EGRESS_POLL=1 DL_STATE_FILE=/tmp/cn.state \
  bash scripts/droidloom-cell-net.sh apply
```

## 5 改动面 / 未动

- 只改 `scripts/droidloom-cell-net.sh`（`git diff --stat` = 1 file）。
- 新增环境变量（均**不改生产默认值**）：`DL_ADB_TIMEOUT`(15) `DL_NFT_TIMEOUT`(10) `DL_CMD_TIMEOUT`(5)；
  `--selftest` 的保真尺度开关 `DL_SELFTEST_FULL=1`（默认跳过，避免把 8.7 s 的自检拖成 5 min）。
- 语义未变：预算耗尽 = `[skip]` + `rc=0`；`[ok]`/`[FAIL]` 与所有退出码含义、nft 表名/规则文本、`check` 判据全未动。
  （本脚本**没有** `rc=3` 一类退出码：`skip_boot`/`skip_nft` 历来就是 `rc=0` ⇒ 「跳过不弄红 unit」的原义原样保留。）
- **未动**：`versions/**`、`TASKS/**`、`INDEX.md`、设备（无 ssh、无 systemd、无 nft）。
