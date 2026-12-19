# PLAN: 2026-12-05 第十五轮 — 门禁拆分工具化 + 双 DM 重启复验 + WCN7861 驱动 consumer + 常设两面

> 骨架来源 `scripts/round-new.sh`（结构与退出码契约）；判据逐条填进 `gate.sh`（未填即红）。
> 需求原文（用户 2026-12-05 06:0x，pi-auto 计划文本）：「可以上机;现在token有独立于keyring的存储可以直接用；一个子代理用于拆分门禁」。
> 第十四轮产物已在开工时提交 `a3f8595d52`（此前 14 轮产物全部未入库，属跨轮记账债）。

## 0. 开工实测（父代理，2026-12-05 06:0x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `a3f8595d52`（第十四轮收口提交），worktree clean | `git log --oneline -1` / `git status --short` |
| 设备 | 在线 Linux，`7.3.6-debug-vk189-suspend-ga6726a2def8f`，uptime 6:49（b 槽），`display-manager`=alias、`gdm.service`=**masked**、`pgrep -c gdm`=0、`phoc`=1、`card0-DSI-1 connected`、`--failed`=0 | `scripts/device-ctl who` + `ssh elden-root` |
| **★未验的一项** | 本次 boot（23:11:27 起）**双 DM 修复落盘前**仍在跑 gdm greeter：`journalctl -b \| grep -c gdm-greeter`=84、`gnome-session-shutdown`=40，mask 时间戳 23:27:18 ⇒ **修复从未跨重启验证** | 同上 |
| 凭据 | `~/.config/pi-auto/tokens.env`（0600，882 B）含 `GH_TOKEN` / `GITLAB_TOKEN{,_COM,_GNOME,_SALSA,_FREEDESKTOP}` / `USTC_MAIL_PW`；文件头自述「keyring 副本，供无桌面/自动化」⇒ 本轮各 lane **直接用该文件，不依赖 keyring** | `cut -d= -f1 ~/.config/pi-auto/tokens.env` |
| 主机负载 | LOAD OK：28 核 load 3.27、busy 17%、mem 可用 87%、建议 `-j22` | `pi-load --brief` |
| 槽位 | build 剩余 26；mem 可申请 25063 MB | `build-slot avail` / `mem-slot avail` |
| 待批台账 | due=0 / scheduled=4（B1–B4 全在 12-09/10 到期）/ conditions=6（B5/B8/B9/C1/C3/D4 均在等外部或人工） | `python3 scripts/pending-queue.py --brief` |

判断：**本轮不碰上游外发（无到期件，§7 逐次批准仍有效）**；设备只用零写盘/重启这一类可回滚动作；构建只用于 bluetooth 子目录与门禁自测。

## 1. lane 表

| lane | 角色 | 文件边界（互斥） | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| a | researcher | `reports/d10-monitor-20261205.md` | `gate.sh --lane a` | 无 | 无（只读 API/邮箱） |
| b | researcher | `reports/bot-review-sweep-20261205.md` | `gate.sh --lane b` | 无 | 无（只读） |
| c | worker | `scripts/round-gate-split.sh`（新）、`scripts/round-new.sh`、`reports/round-gate-split-20261205.md` | `gate.sh --lane c` | 无 | 无（不编译） |
| d | worker | `reports/device-reboot-verify-20261205.md`、`reports/d-reboot-20261205/` | `gate.sh --lane d` | 设备锁 | 设备串行锁 |
| e | worker | `patches/upstream/wcn7861-bt-driver-20261205/`、`reports/wcn7861-bt-driver-20261205.md`、`reports/e-wcn7861-driver-20261205/` | `gate.sh --lane e` | 设备锁（lane d 之后） | build-slot（bluetooth 子目录）+ mem-slot |
| P（父代理） | 收口 + 复核 | `TASKS/NEXT.md`、`INDEX.md`、`TASKS/next/T82.md`、`.pi/pending/ledger.jsonl` | `bash scripts/close-txn.sh` | a–e | — |

## 2. 各 lane 判据要点

- **a（D10 常设通信）**：窗口 = 上一轮收口（2026-12-04 23:2x CST）至本轮开工；三面读数（邮件三箱 / Mobian-salsa+GitHub / phosh+GNOME+fd.o），每个数字配命令行；**不许出现「keyring 锁」作 SKIP 理由**（`tokens.env` 直用；仅 `git send-email` 仍走 keyring，本轮不外发）。产物必须写「凭据来源 = `~/.config/pi-auto/tokens.env`」与窗起止时刻。零外发。
- **b（机器人评审常设全扫）**：`python3 scripts/bot-review-check.py --self-test` 读数 + `--series-dir patches/upstream` 全扫 rc/未处理计数 + 与上一轮 i 轮读数对照；出 [High] 当轮判真伪（只判不改，改动归后续轮或本 lane 报告建议）。
- **c（门禁拆分）**：把「一轮一坨 gate.sh」拆成 `gates/<lane>.sh` 逐 lane 入口 + `gates/_common.sh`（函数库）+ 薄 `gate.sh` 调度器（`--lane/--all/--list`，退出码契约不变、空门必红）；新工具 `scripts/round-gate-split.sh`（`--write` / `--check` / `selftest`）能对既有轮次就地拆分并保留 `gate.monolith.sh` 原件；`scripts/round-new.sh` 生成新骨架即分文件。**回归判据 = 第十四轮 7 条 lane 拆分前后 rc 与判决行逐条一致**；阴性对照 = 把某 lane 判据改成恒真 ⇒ 拆后仍红/原门仍红，且桩报告必红。
- **d（双 DM 重启复验）**：`reboot` 前后 `boot_id` 必须不同；新 boot 内 `journalctl -b | grep -c gdm-greeter` = **0**、`gnome-session-shutdown` = **0**、`systemctl is-enabled display-manager` 解析到 greetd、`pgrep -c gdm` = 0、`phoc` ≥ 1、`card0-DSI-1` = connected、`systemctl --failed` 空、`device-regression --quick` 无 FAIL、`check-doctor.sh --only 46`/`--only 47` 全绿；窗口内 ≥60 s 无 churn。**回滚命令必须写进报告**（四名 unmask + alias 改回 gdm3）。人眼项（锁屏出现/消失的手感）如实标「需人工」，不许自证。
- **e（WCN7861 驱动侧上游 consumer）**：先现查 7.4-rc5 树 `drivers/bluetooth/{hci_qca,btqca}.c` 里 wcn7861/wcn7850 命中数（三树：torvalds/next/维护者树任一）；出 1 枚**最小**驱动补丁（`qcom,wcn7861-bt` → 复用 wcn7850 路径 + 固件命名），过 `git apply --check` + `checkpatch --strict` **0 ERROR** + `drivers/bluetooth` 子目录编译 rc=0；**零写盘上机**验证（`fastboot boot`，不写槽）hci0 UP + `brhbtfw20.tlv` 加载；查重（lore/patchwork 关键词计数）。**只备料不投**。

## 3. 不改动声明

- 不投任何上游件（补丁/邮件/MR/issue 一律不发）；`§7` 逐次批准仍有效。
- 设备动作必须先 `scripts/device-job.sh` 或 `scripts/device-lock.sh` 持锁，`adb`/`fastboot` 一律 `-s <serial>`；只允许**零写盘** `fastboot boot` 与 reboot，**禁刷任何槽**。
- 各 lane 不碰领域层 SSOT（`INDEX.md`/`TASKS/README.md`/`TASKS/UPSTREAM.md`/`versions/*`），父代理收口时同步。
- lane c 不改任何历史轮次的 `gate.sh`（拆分只在临时副本上做回归；`--write` 只对显式给出的目录生效）。

## 4. 复核安排（全局规则 7：不压 L0）

| 产出 lane | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| a–e | 父代理（L0 四锚点） | 独立重跑 `gate.sh --lane <id>` + 抽样现查（pipeline id / bot rc / 拆分回归 rc 表 / 设备 journal 计数 / 驱动 patch grep） | 退出码 + 关键数字 |

**阴性对照（门必须会红）**：每条 lane 的 gate 内置「桩产物/桩报告 ⇒ 红」断言；lane c 额外要求「拆分后把一条判据改坏 ⇒ 仍红」。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-05 06:0x | — | 骨架生成并填判据 | `scripts/round-new.sh` + 本轮 5 lane 边界 |
| 2026-12-05 06:0x | — | 先提交第十四轮遗留产物（`a3f8595d52`） | worktree 有 23 项未入库，属跨轮记账债 |
| 2026-12-05 06:0x | c | 「拆分门禁」= 轮次 gate 的分 lane 化工具（不是 check-doctor，后者 2026-11-05 已拆完；也不是 05-vk 分档，D2 已裁维持现口径） | `scripts/check-doctor.sh` 头注释 + `archive/20261219-reports-old/pending-ledger-decay-20261204.md` §3 |
| 2026-12-05 06:0x | — | 凭据面改用 `tokens.env`，本轮不再以 keyring 锁为 SKIP 理由 | 用户原话 + `tokens.env` 头注 |
