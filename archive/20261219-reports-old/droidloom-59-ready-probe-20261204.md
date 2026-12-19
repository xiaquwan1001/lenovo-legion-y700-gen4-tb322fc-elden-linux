# droidloom 59 就绪判据改：每次 poll 落日志 + 独立就绪信号做主判据（2026-12-04，主机侧）

> 工单 = 改 `scripts/droidloom-59-upgrade.sh` 的就绪判据，回应 `archive/20261219-reports-old/droidloom-59-device-20261204.md` §3/§4 的主要嫌疑：
> **就绪判据假阴性**（journal 里 ~10 s 已四通道握手，`droidloomctl status` 却被
> `Waiting for Droidloom to respond; another request may be in progress (up to 250 seconds)` 阻塞，
> 被 `timeout 20` 轮询连判 6 次非 ready ⇒ 自动回滚）。**零设备写、零上机、零外发**（selftest 纯夹具）。

## 1. 问题

- 现判据 1 与 `wait_cell_ready` 全走 `ctl_ready`（`droidloomctl status | grep -qi ready`），单点；
- 启停窗口内 ctl 阻塞打等待提示 ⇒ 假阴性；且 **poll 原文没留档**，上一轮无法取证（device 报告 §3 明确列缺）。

## 2. 改动逐条（`scripts/droidloom-59-upgrade.sh`，POSIX sh，`sh -n` 过）

| 位置（行号） | 改动 |
|---|---|
| 头部注释（~L36-41） | 新增 2026-12-04 沿革条目：poll 落日志 / 主信号 / judge1 语义 |
| L66-70 | 新 env：`CELL_SERIAL`（默认 `10.177.0.2:5555`，可覆写）、`READY_LOG_DIR`（默认 `logs`）、`READY_LOG`（惰性 = `ready-probe-<UTC>.log`）；selftest 注入点 `JOURNALCTL_BIN` / `ADB_BIN` |
| L106-112 `ready_log()` | poll/judge1 取证日志：每条一行写 `$READY_LOG_DIR/ready-probe-<UTC>.log`，目录不存在则 `mkdir -p`（`--check` 也走 judge1 ⇒ 同样落日志） |
| L116-118 `primary_ready()` | **主信号**：`as_user timeout -k 5 $CTL_TIMEOUT_S journalctl --user -u droidloom.service -n 200 -o cat | grep -c 'Android is ready'` ≥ 1（timeout 套在外部命令侧，没重犯 `timeout <shell函数>` bug） |
| L121-123 `adb_ready()` | **备用信号**：`timeout -k 5 30 adb -s $CELL_SERIAL wait-for-device` |
| L149-199 `wait_cell_ready()` 重写 | 每次 poll：ctl_status 的 **rc + 耗时（整数秒）+ 输出头 3 行** 与主信号读数都写 `ready_log`；主信号绿或 ctl 绿即返回（日志写明是哪个绿）；ctl 绿而主未绿不判红、继续轮询；窗口耗尽/连续 6 次后再试 adb 备用（timeout 30）；**三者全拿不到才 FAIL** |
| L303-327 `judge1()` 重写 | 判据 1 = **主信号 or ctl_ready 任一真 ⇒ PASS**；两个读数写 `ready_log`；主绿 ctl 未绿 ⇒ 打 `WARN`（不判红，明写「ctl 启停窗口假阴性嫌疑」）；全红 ⇒ FAIL；日志写明是哪一个绿（双绿/仅 journal/仅 ctl 三种措辞） |
| L419-420 selftest 隔离 | `READY_LOG_DIR` 默认指到 mktemp；`JOURNALCTL_BIN=false ADB_BIN=false`——selftest 绝不读宿主真 journal / 真 adb |
| L493-511 selftest 新反例 ⑧⑨ | 见 §3 |

夹具新增（`scripts/fake-pkg-droidloom-58/`）：`fake-journalctl-notready`（journal 无 'Android is ready'）、`fake-journalctl-ready`（有）、`fake-droidloomctl-waiting`（sleep 250 后打 Waiting 提示，模拟阻塞假象）。

## 3. selftest 读数（改前 → 改后）

- 断言数（用例数）：**7 → 9**（既有 7 条不退化）。
- 新反例：
  - ⑧ `journal_and_ctl_notready`：假 journalctl 无主信号 + 假 ctl 非 ready ⇒ 判据 1 **FAIL** ✅（会红：若判据 1 误判 PASS 本用例红）
  - ⑨ `ctl_waiting_journal_ready`：假 ctl 恒打 `Waiting for Droidloom to respond`（阻塞）但 journal 有 `Android is ready` ⇒ 判据 1 **PASS** + 输出含 **WARN** ✅（证明「ctl 阻塞不再吃掉就绪」）
- 实跑：`sh scripts/droidloom-59-upgrade.sh --selftest` ⇒ **9/9 PASS**（rc=0，~10 s）。
- poll 落日志实测（夹具注入离线跑 `wait_cell_ready`）：`/tmp` 下日志逐行出现 `poll ctl: rc=124 dur=1s head3=[…]` / `poll primary journal: not yet` / `backup adb …: not green` / `ready FAIL: journal 主信号 / ctl / adb 备用全未绿`，格式符合取证要求。

## 4. 给 L0 的一行设备执行单（含回滚）

```
sh /tmp/droidloom-59/../droidloom-59-upgrade.sh --apply 2>&1 | tee /tmp/droidloom-59-apply-3.log   # 失败自动回滚；若需手动回滚： sh droidloom-59-upgrade.sh --rollback
```

（实际路径按父代理 scp 落位；轮次①=我方 3 件、轮次②=官方-only，`PKG_DIR`/`host-bins` 换物料即可；apply 后取证读 `logs/ready-probe-*.log` 与 `journalctl --user -u droidloom.service`。）

## 5. 边界与卫生

- 零设备写（无 ssh/adb/scp）、零外发、未动 `patches/upstream/**` 与 `TASKS/*`、未跑 `vk-identity.py`。
- 外部命令均套 `timeout -k`；`sh -n` rc=0。
- 残余：主信号口径（`Android is ready` 字样）来自 droidloom-wayland 上游输出，若 59 改文案需同步——已在 `primary_ready()` 注释标明出处。
