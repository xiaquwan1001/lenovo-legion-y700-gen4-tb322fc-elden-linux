# 2026-12-04 第十轮：T101 定因收口（主机侧）+ vk 账债 + 双常设 lane

需求原文：`核实进度，规划任务并派发`

## 0. 开工实测（2026-12-04 06:4xZ / 14:4x CST，父代理）

| 项 | 读数 | 命令 |
|---|---|---|
| 工作区 | `ct6040896e6` 干净（上轮 12-04 06:37 收尾），HEAD = `c6040896e6` | `git log --oneline -1`、`git status --short` |
| 设备 | 在线 **Linux**，`7.3.6-debug-vk189-suspend-ga6726a2def8f`；adb 侧只有他人机 `MDX5T20730009849`（禁写） | `scripts/device-ctl who` |
| 门 FAST | **FAIL=0 WARN=2**（存量：HISTORY 落后 / `wt/t84` 待重审），墙钟 3.078 s | `bash scripts/check-doctor.sh --fast` |
| 门 05（vk） | **FAIL=20 WARN=4**：18 `uts_dup*` 命名硬错 + 1 源树未登记（`t82-*` 7 件）+ 1 身份表过期 | `bash scripts/check-doctor.sh --only 05` |
| bot 评审 | 全扫 rc=0（未处理 0；未核 34 = 无 MID 可核，非「无回复」） | `python3 scripts/bot-review-check.py --series-dir patches/upstream` |
| 资源 | build-slot 空（可用 -j26）、磁盘 231 G 可用、`nproc`=28 | `build-slot status`、`df -h /home` |
| 待人工/待外发 | §A 三条已于 12-04T06:3xZ 执行完；§B ping 触发日期 12-09/12-10 **未到** ⇒ 本轮零外发 | `archive/20261219-reports-old/pending-approvals-20261204.md` |

## 1. 排序（机器可判在前；需设备/需人排后）

| 序 | 项 | 类型 | 谁 |
|---|---|---|---|
| 1 | **T101/C2**：7.2.15 重放件 DRM 不起 —— 主机侧对 `phy@88e8000`（qmp-combo）**未 match** 定因，出补件清单 + 可编译验证 | 主机 lane A | worker |
| 2 | **05-vk 门债 20 FAIL 收敛**（18 `uts_dup*` + 1 未登记 + 1 身份表过期） | 主机 lane B | worker |
| 3 | D10 通信只读巡检（常设，每轮必派） | 主机 lane C | researcher |
| 4 | 机器人评审全扫（每轮必扫） | 主机 lane D | reviewer |
| 5 | T101 上机复测（零写盘 `fastboot boot`）—— **等 lane A 出件后**，父代理串行 | 设备窗 | 父代理 |
| 6 | 人工验收类（T36/T44/T49/T51/T55/T90、C3） | 归人 | 用户 |

## 2. lane 形状（文件互斥 + 视图隔离）

| lane | 标签 | 写面 | 交付 + 判据 |
|---|---|---|---|
| **A** | worker | `archive/20261219-reports-old/t101-lts72-qmpphy-gap-20261204.md`、`patches/replay-20261204-lts/`（新建）、`build/replay-20261129/pristine-7.2.15/`（gitignored 树内 jj apply） | 定因：7.2.15 vs 7.3.6 的 `drivers/phy/qualcomm/` 逐文件/逐函数差量（重点 `phy-qcom-qmp-combo.c`、`phy-qcom-qmp-pcs-usb*`、`phy-qcom-qmp.h`、`dt-bindings`、`Kconfig/Makefile`），解释 `88e8000` 无 `probe of` 行为；出补件清单 + 用 `build-slot take y700-elden:t101-qmp --jobs 16` 编译 `drivers/phy/qualcomm/` rc=0；**不碰设备、不发信、不改 TASKS 状态行** |
| **B** | worker | `versions/vk-ledger-known-issues.tsv`、`versions/kernel-src-archive.tsv`、`archive/20261219-reports-old/vk-ledger-debt-20261204.md`、必要时 `out/*` 改名 | `bash scripts/check-doctor.sh --only 05` **FAIL 20→0**（WARN 允许存量）；逐条给「改名 / 登记例外」二选一 + 理由（例外须套 `scripts/vk-identity.py` 头注既有判据，禁批量白名单）；身份表**禁无参重生成**（先备份 + 逐行核对，或走 `--src-archive-write`）；不改 registry 号语义、不动 `patches/`、不碰设备 |
| **C** | researcher | `reports/d10-monitor-20261204-e.md`、`out/d10-20261204-e/` | 窗口 = 12-04 d 轮末 → 本轮；IMAP（两通道）+ lore/patchwork + 14 个 GitLab/GitHub 对象只读；需我方动作逐条（外发类标「需批」）；**零外发 / 零设备** |
| **D** | reviewer | `reports/bot-review-sweep-20261204-e.md` | `--self-test` + `--series-dir patches/upstream` 全扫；[High]/[Medium] 逐条真伪；**不 mark-done、不改台账、零外发** |

纪律：模型 `custom.ustc-pool/ustc-dsf`（工具面 inherit）；子代理**不续轮、不 push、不外发、不碰设备**；长跑命令 `setsid timeout -k` + 自检收尾。

## 3. 父代理本面（串行）

1. 等 lane A 报告 → 独立复跑其编译判据与差量命令；判据不成立则退回该 lane。
2. lane A 出件后决定是否立即上机（`fastboot boot` 零写盘）—— 上机前先在 QEMU 口径确认可判面，判不了的面显式写「需上机」。
3. 收口：`check-doctor` 全量 FAIL=0（由 lane B 解锁）+ WARN 逐条归类 + reports 索引/孤儿 0 + 工作区 clean。

## 4. 验收总口径（父代理独立复跑，L0 只核四锚点）

- A：报告含命令 + 原始输出（`grep` 行级）；编译 rc=0 可复跑；`git diff --stat` 只在声明写面。
- B：`--only 05` 两态读数（改前 20 / 改后 0）+ `--selftest` 不受影响；越界 diff 检查 `git diff --stat -- patches/ TASKS/`。
- C/D：报告落盘 + 「零外发」声明 + 窗口 UTC 起止 + `--self-test` 读数。
