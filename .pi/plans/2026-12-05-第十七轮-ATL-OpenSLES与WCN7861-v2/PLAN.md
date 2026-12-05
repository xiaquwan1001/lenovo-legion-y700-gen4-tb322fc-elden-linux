# PLAN: 2026-12-05 第十七轮 — ATL OpenSLES（T107）+ WCN7861 v2 备料 + 设备取证 + 常设两面

> 骨架 = `scripts/round-new.sh`（split 形态）。账 = `.pi/plans/2026-12-05-第十七轮-ATL-OpenSLES与WCN7861-v2/`。
> **用户常设授权（2026-12-05 11:2x CST 原话）**：「备料+编译上机+简洁草案+可复现+diff+可回滚——以后都这样，无需等人授权。atl都可以做」
> 已落 `AGENTS.md` 外发策略节：这六类动作不逐次请示；**仍保留**「真正发出内核补丁/信件前 `send-approval.sh --request` 呈摘要」与「写设备槽位走 `device-lock.sh` + 显式回滚」两闸。

## 0. 开工实测（父代理）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `ed8f923b1a`（第十六轮收尾），worktree clean | `git log --oneline -1` / `git status --short` |
| 上一轮 | 第十六轮 5 lane gate a–e 全 rc=0；`close-txn` 6 PASS / 0 FAIL | `.pi/plans/2026-12-05-ATL-P2沙箱与D12裁定/` |
| ATL 现态 | P0/P1/P2 全绿；真墙① 缺符号 9→7（两枚 `libandroid` 已补），余 7 枚 = OpenSLES 面（tunnel 仍 `native_symbol`） | `reports/atl-native-wrap-20261205.md` / `reports/atl-p2-sandbox-20261205.md` |
| WCN7861 | v1 成对系列 12-05 01:59Z 已投（3 封 250）；sashiko 1×[High]（真）+ 1×[Medium] + 5×[Low]；台账 D14 | `patches/upstream/wcn7861-bt-20261205/` / `.pi/pending/ledger.jsonl` |
| 设备 | 在线 Linux（`7.3.6-debug-vk189-suspend-ga6726a2def8f`），本轮 lane c 只读取证 | `scripts/device-ctl who` |
| 资源 | 见各 lane 派单时的 `pi-load --brief` / `build-slot avail`（lane a/b 都要编） | — |

判断：本轮 4 lane，**全部按常设授权自主推进**（不含任何外发动作）。

## 1. lane 表

| lane | 角色 | 文件边界（互斥） | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| a | worker | `scripts/atl-opensles*.sh`(新)、`scripts/atl-sandbox-matrix.sh`(新)、`scripts/atl-sandbox.sh`(可改)、`reports/atl-opensles-20261205.md`、`out/atl-t107-20261205/` | `bash .pi/plans/2026-12-05-第十七轮-ATL-OpenSLES与WCN7861-v2/gate.sh --lane a` | 无 | vscreen `lob-remake` |
| b | worker | `patches/upstream/wcn7861-bt-v2-20261205/`(新)、`reports/wcn7861-v2-20261205.md`、`out/wcn7861-v2-20261205/` | `... --lane b` | 无 | build-slot `y700-elden:wcn7861-v2 --jobs 6` |
| c | worker | `reports/wcn7861-baud-evidence-20261205.md`、`out/wcn7861-evidence-20261205/` | `... --lane c` | 无（只读） | 设备锁 `scripts/device-job.sh` |
| d | researcher | `reports/d10-monitor-20261205-c.md`、`reports/bot-review-sweep-20261205-c.md` | `... --lane d` | 无 | 无（只读） |
| P（父代理） | 收口 | `TASKS/next/T107.md`、`TASKS/next/T105.md`、`TASKS/NEXT.md`、`INDEX.md`、`.pi/pending/ledger.jsonl` | `bash scripts/close-txn.sh` | a–d | — |

## 2. 各 lane 判据要点

- **a（ATL T107 OpenSLES）**：给 `libgame.so` 余下 7 枚缺符号（`slCreateEngine` + 6×`SL_IID_*`）出一条**能跑通的路**：thin shim（导出 7 枚符号，`SL_IID_*` 用上游真值常量）挂进沙箱（`cfg.d` 映射或 `LD_PRELOAD`，**只在沙箱内，不污染系统**）；判据 = tunnel 从 `native_symbol` 前进（`signal=0` 且跑满时间盒），且 `gles3jni` 仍 `gl`、`demo_app` 仍 `ran_ok`；同时把沙箱档矩阵补到 4 枚 APK（新增 `scripts/atl-sandbox-matrix.sh`，输出 tsv）并落定 `--net` 语义（写进脚本 `--help` 与报告）。
- **b（WCN7861 v2 备料）**：v2 系列 = cover + binding（例子 `max-speed` 改 `3200000`，或按上游惯例补 8 Mbps 映射——**取有证据那条**）+ 逐条回应 sashiko 1×[Medium] / 5×[Low] 的**简洁草案**（`sashiko-reply.txt`，人话、上游风格）；四道门：`git apply --check` 对基线树、`checkpatch --strict` 0 ERROR、`scripts/msg-style-check.py`、`send-preflight.sh`；出 diff（`git diff --stat` + 逐 hunk）与回滚（撤回路径）；**不发**。
- **c（设备侧取证）**：只读确认 v1 行为 = 控制器速率被静默降成 115200：`hci_qca` dyndbg 开 `*:v`（debugfs，掉电即失，非落盘）抓 `qca_set_baudrate`/`host_set_baudrate` 与 `oper_speed`；附 `hcitool`/`btmgmt` 读数与 `dmesg` 原文；**零写盘**（除 debugfs 临时位），报告写回滚（`echo 0 > /sys/kernel/debug/dynamic_debug/control` 或重启自然恢复）。
- **d（D10 + bot 轻扫）**：窗口 = 上一轮报告终点至本 lane 开工（≈1.5–2 h）；两面向；bot 侧若要复扫 rc，注明「窗内我方无新系列则与上轮同」。

## 3. 不改动声明

- **外发零动作**：本轮不投补丁/信件/MR/issue；lane b 只出草案与门读数。
- 设备：lane c 由 `scripts/device-job.sh` 整笔持锁，只读 + debugfs 临时位；`adb`/`fastboot` 一律 `-s <serial>`；不写槽位。
- GUI 一律 `vscreen exec lob-remake`（lane a 独占），禁 `:0`。
- 各 lane 不碰领域层 SSOT（`INDEX.md`/`TASKS/**`/`versions/*`/ledger），父代理收口同步。

## 4. 复核安排（全局规则 7）

| 产出 lane | 复核者 | 方式 |
|---|---|---|
| a–d | 父代理（L0 四锚点） | 独立重跑 `gate.sh --lane <id>` + 抽样（shim 符号表 `nm -D`、tunnel stages、checkpatch 读数、device dmesg 原文、bot rc） |

**阴性对照**：每条 lane gate 内置桩产物必红；lane a 另要求「无 shim 时 tunnel 仍 `native_symbol`」对照；lane c 要求报告含 dmesg 原文行。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-05 11:3x | — | 四 lane 全自主推进（用户常设授权） | 用户原话 + `AGENTS.md` 常设授权节 |
| 2026-12-05 11:3x | — | 外发仍过 `send-approval` 闸 | AGENTS.md 未废该条（用户列的是备料/编译/上机/草案/可复现/diff/回滚） |
