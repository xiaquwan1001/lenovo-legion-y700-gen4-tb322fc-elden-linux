# PLAN: 2026-12-04 第九轮派发（L0 调度 → 3 条主题 L1 → L1 自派 L2 执行 → L1 复核 → ≤20 行回执）

L0 = 父会话（调度/裁定/gate/设备面串行）；L1 = 3 条主题 lead（`allowNestedSubagents: true`）；L2 = 各 L1 自派 worker。
上一轮（第八轮）已全部提交，`git status --porcelain` = 空、HEAD = `612d4ddd44`。

## 0. 开工实测（L0，2026-12-04 13:1x CST / 05:1x UTC）

| 项 | 读数 | 命令 |
|---|---|---|
| 设备 | 在线 Linux `7.3.6-debug-vk189-suspend-ga6726a2def8f`；cell `Android is ready`（droidloom 55） | `scripts/device-ctl who` |
| adb | 只有他人机 `MDX5T20730009849`（P40pro，禁写） | `adb devices` |
| 槽位 | 预算 26，已占 12，剩余 14 | `build-slot status` |
| 磁盘 | `/` 231 G 可用（75%） | `df -h /home` |
| 工作区 | clean；HEAD `612d4ddd44` | `git status --porcelain` |
| 门 | `check-doctor --fast` FAIL=0 | `bash scripts/check-doctor.sh --fast` |

## 1. 目标与验收

- 一句话：两条常设（D10 / 机器人评审）+ 上游件可发性收口（preflight 树推导验收 / 7 枚 rebase 件四道门 / panel v3 发前重核）+ T105 P1 真实 APK 三档验证。
- 全局 gate：`bash .pi/plans/2026-12-04-第九轮-派发/gate.sh`（rc=0）
- **禁止（全 lane）**：任何外发（`git send-email` / `git push` / `glab`·`gh` 写 API / `curl -X POST` / issue 评论）、`send-approval.sh`（归 L0）；
  改 `TASKS/*.md` 状态行（归 L0；`TASKS/dim/D10.md` 是本轮唯一例外，属 A lane 台账）；改 `patches/upstream/**` 既有系列任何文件（只许新建目录）；
  碰设备（ssh/adb/fastboot = L0 独占）；跑 `scripts/vk-identity.py`；`pkill -f` 自匹配写法。

## 2. lane 表

| L1 | 标签/模型 | 主题 | L2 拆分 | 产物边界 | gate |
|---|---|---|---|---|---|
| **A** | researcher `custom.ustc-pool/ustc-dsf` | 通信 + 机器人评审（双常设）+ T106 CI 取证 | A1 D10 d 轮；A2 bot 评审 d 轮全扫（含 v6 新系列）；A3 Mobian CI 只读一次 | `reports/d10-monitor-20261204-d.md`、`reports/bot-review-sweep-20261204-d.md`、`TASKS/dim/D10.md`、bot 台账 | `gate.sh --lane a` |
| **B** | worker `custom.ustc-pool/ustc-glm` | 上游件可发性与 T103 收口 | B1 preflight `tree_ref` 验收（self-test 5/5 + 正/反例）；B2 7 枚 rebase 件四道门 + 可发判定；B3 panel v3 发前重核 | `archive/20261219-reports-old/preflight-tree-ref-accept-20261204.md`、`archive/20261219-reports-old/upstream-rebase-gates-20261204.md`、`archive/20261219-reports-old/panel-v3-send-rereview-20261204.md` | `gate.sh --lane b` |
| **C** | worker `custom.ustc-pool/ustc-glm` | T105 P1 真实 APK 三档验证（ATL） | C1 `scripts/atl-run.sh` 夹具；C2 5 个目标 APK 分阶段判据；C3 6 条决策落字草案 | `scripts/atl-run.sh`、`archive/20261219-reports-old/t105-atl-p1-20261204.md`、`out/atl-p1-*/`（不入仓） | `gate.sh --lane c` |

依赖：无相互依赖（文件互斥）。资源槽：C 起编前 `build-slot take y700-elden:T105-p1 --jobs 8`、收工 `drop`；大内存步骤 `mem-slot`；出窗一律 `vscreen exec lob-remake -- …`，**禁碰 `:0`**。
设备面 = L0 串行：T101 调试镜像零写盘 `fastboot boot` 探针（`out/t101-dbg-20261204/*.img`，上一轮已出件未上机）+ panel v3 批准呈报。

## 3. 复核安排（全局规则 7：不压 L0）

| 产出 | 复核者 | 方式 | 必报 |
|---|---|---|---|
| A1–A3 / B1–B3 / C1–C3 | **各 L1 自己**（产物落盘后） | 同 gate 独立重跑 + 抽样 1 个数指回命令 + `git status` 越界 | 各报告末节「L1 复核」 |
| 三条 lane 汇总 | L0 在批次间隔派 1 条 **reviewer L1**（非产出方） | `gate.sh` 全跑 + 每 lane 抽 1 数复跑 | ≤20 行 |

L0 只核 4 个廉价锚点：越界 diff / gate rc / 产物路径 + sha256 / 抽样一行数字。

## 4. 收尾（L0）

`check-doctor --fast` FAIL=0；`reports-index.py --check` + `reports-orphan-check.py --check`；`INDEX.md` §0 追加本轮块；`TASKS/NEXT.md` + `TASKS/next/T105.md` 等状态行（只 L0 动）；panel v3 走 `send-approval.sh --request` 呈用户。

## 5. 追加（2026-12-04 13:5x，L0 记录）

- **隔离事故（PITFALLS #833）**：lane C 的侦察探针 `/tmp/atl-recon/probe.sh` / `probe2.sh` 裸跑 ATL，继承 `WAYLAND_DISPLAY=wayland-0` / `DISPLAY=:0` ⇒ 窗口弹到用户桌面并抢焦点；L0 已 kill 全部 ATL 进程并把 `~/.local/atl-20261204/bin/android-translation-layer` 临时改名为 `.held` 中断循环，两次 steer lane C 要求「一律 `vscreen exec lob-remake -- env -u WAYLAND_DISPLAY -u DISPLAY`」并在夹具内写死断言。
- **追加验收（对 lane C）**：`scripts/atl-run.sh` 必须含隔离断言 + `--help` 里写明；报告必须含「隔离事故与纠正」一节；至少 1 枚 APK 在 vscreen 内复跑取证。

## 6. lane 状态（2026-12-04 14:1x，L0 记）

| lane | 状态 | 产物 | gate | L0 复核 |
|---|---|---|---|---|
| A 通信+bot | ✅ 收 | `reports/d10-monitor-20261204-d.md`、`reports/bot-review-sweep-20261204-d.md`、`TASKS/dim/D10.md` | rc=1（唯一红源 = L0 未提交 `TASKS/NEXT.md`，已裁定接受） | patchwork `15052888` msgid/date/series 三字段符合；self-test 39/39；台账 116 行 |
| B 上游件 | ✅ 收 | `archive/20261219-reports-old/preflight-tree-ref-accept-20261204.md`、`archive/20261219-reports-old/upstream-rebase-gates-20261204.md`、`archive/20261219-reports-old/panel-v3-send-rereview-20261204.md` | rc=0 | patches 冻结、三报告在位、T103 正反例齐 |
| C T105 P1 | ⏳ 在飞 | `scripts/atl-run.sh`、`reports/t105-atl-p1-*.md` | — | 过程已纠偏：全程 `vscreen exec … env -u WAYLAND_DISPLAY DISPLAY=:3`（ps 现查） |
| E 精简+文档 | ✅ 收 | `.pi/plans/…/LANE-E-{slim,docs}.md` | 不适用（只读） | 已按裁决执行 A1 删 / A4 归档后删（见 LANE-E-slim.md 末节） |
| F `:0` 泄漏门 | ✅ 收 | `scripts/doctor/45-user-display-leak.py`、`scripts/tests/fixtures/display-leak/`、`archive/20261219-reports-old/gate-user-display-leak-20261204.md` | `--only 45` FAIL=0 | self-test 17/17；**阴性控制我自造泄漏进程 ⇒ 报 A1 FAIL，清理后 rc=0** |
| G 云盘入账 | ✅ 收 | `versions/offsite-archives.tsv`、retired +109 行、`scripts/vk-identity.py`、4 处文档、`archive/20261219-reports-old/cloud-archive-20261203.md`、`archive/20261219-reports-old/offsite-ledger-20261204.md` | `05-vk.sh` FAIL 21→20 | 20 条构成现查一致（18 uts_dup / 1 src / 1 freshness）；`vk-kernel-identity.tsv` 未动；selftest rc=0 |
| H 独立复核 | ⏳ 在飞 | `archive/20261219-reports-old/round9-verification-20261204.md` | — | — |

## 7. 独立复核（lane H）结论与 L0 处置（2026-12-04 14:3x）

`archive/20261219-reports-old/round9-verification-20261204.md`：gate 全跑 + 每 lane 抽 2 数复跑 + 越界专查 ⇒ **P0=0 / P1=0 / P2=4**，四条均已就地修：

| # | 偏差 | 处置 |
|---|---|---|
| P2-01 | `INDEX.md` 引 `check-doctor.sh:77/110` 行号已漂 | 改 `78/121`（`ALL=`/`FAST=` 现查行号，加新门后） |
| P2-02 | lane G 改了 `TASKS/G1.md:5`（PLAN §0 未列该文件为例外） | 追认授权（内容 = 把「本地在盘」改成「在云盘」+ 指针），PLAN 本节登记；该改动已随本次提交入库 |
| P2-03 | `versions/bot-review-handled.tsv` 本轮 +2 行，lane A 回执只记 +1 | 归属核清：`a03a53c6bd7a6b3d` = lane A 登记（v2 Medium 已被 v3 修掉）、`b139208a0a19cd02` = **L0 登记**（v3 新 Low 的折叠裁决），两行内容均有效，不改内容 |
| P2-04 | `RESOURCES/README.md:367` 多一个右括号 | 已删多余 `）`（原括号随改写失去配对） |

复核方的「真越界 0」判定我复核过其口径：`patches/upstream/**`、`versions/vk-kernel-identity.tsv`、`TASKS/UPSTREAM.md`、`TASKS/G2.md` 全零改动；云盘只见过取回文档串，无写操作痕迹（`copy/sync/delete/move` 执行 0 处）。
