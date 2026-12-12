# 全项目待办清扫 → 下一批可派工候选（2026-12-12）

> **性质**：只读探索。零写 SSOT（不改 `INDEX.md` / 任何 `README.md` / `versions/` / `.githooks/` / `AGENTS.md` / `TASKS/**`）、
> 零设备动作、零外发、零 `patches/` 改动。**唯一写面 = 本文件。**
> **口径**：只收「不依赖人 + 不依赖物理动作 + 不依赖外部回复」的项；三类排除项单独列（§4），不混进候选批次。
> **状态词**：只使用「未解 / 未证实 / 未上机」。凡主机侧出件一律不写成「已完成功能」，只写「出件 + 门读数」。

---

## 0 现查读数（本文件所有数字均本轮现跑，不抄旧文）

| 读数 | 值 | 命令 |
|---|---|---|
| 仓根 | `/home/xuqianhui/y700-elden` | `git rev-parse --show-toplevel` |
| `check-doctor` | **rc=1、FAIL=1、WARN=19、墙钟 10.98 s** | `bash scripts/check-doctor.sh` |
| 唯一 FAIL | `[FAIL] A3 日志不新鲜（/var/log/elden-serial/ttyACM0.log）` （= T129 已立项的环境面假红） | 同上 / `--only 49` |
| 文档资产门 | `checked=2468 missing=0 skipped=48 files=260 / PASS` | `bash scripts/check-doc-assets.sh` |
| reports 孤儿门 | `all 刻度 0 孤儿（1474 篇全有指针）`，rc=0 | `python3 scripts/reports-orphan-check.py --check` |
| bot-review（离线缓存在册） | **未处理 36 条**（High 12 / Medium 21+ / Low 7 起，分布在 6 个系列）、**legacy-only key 4 行**、台账 **194 行**；`rc=1` | `python3 scripts/bot-review-check.py --offline --series-dir patches/upstream` |
| 台账 vs 磁盘（新发现，见 §6.1） | `out/kernel-converge-r80/upstream-candidates.tsv:7` 声称已备料 `patches/upstream/r80-dpu-vid-dsc-width-20261211/`，**实盘只有 `r80-q6apm-check-20261211`** | `ls -d patches/upstream/r80-*` |
| 本地 staging 协议（决定 T127 缺件可否离线出） | `.../staging/ext-image-copy-capture/ext-image-copy-capture-v1.xml` **在机**（`/usr/share/wayland-protocols/staging/`） | `ls /usr/share/wayland-protocols/staging/` |
| 设备/内核现态 | vk205 / `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`（只读引用 `DEVICE/README.md` §1.1 首条） | — |

---

## 1 候选批次：4 个主机侧 lane + 1 个设备 lane（串行，本轮不建议与 DPU lane 并跑）

每 lane 的「文件面」互不重叠（按 `versions/lane-scope.tsv` 的 glob 口径判定），
**`versions/**`、`TASKS/**`、`patches/upstream/<他人系列>/**` 一律不改**（ssot 列，子 lane 只读）。

### lane G1 — 门面/诊断（写面：`scripts/doctor/**` + 本 lane 报告）

| 任务 | 为什么现在做 | 验收判据（可机检） | 文件面 | 资源 | 指针 |
|---|---|---|---|---|---|
| **G1-a T129：§49 A3「日志不新鲜」判据改三态**（设备可达 + A4 绿 + fanout 进程在 ⇒ 降 `[warn]`；否则仍 FAIL） | 它是**当前唯一的 FAIL**，每轮收尾都要花一次来回诊断；T129 已立项但方案 B（改门）未做 | `bash scripts/check-doctor.sh` ⇒ **FAIL=0**；`bash scripts/check-doctor.sh --only 49` 在「设备空闲」态不再红；**负例必须仍红**（杀 fanout 进程 / 伪造陈旧日志 ⇒ 恢复 FAIL） | `scripts/doctor/49-serial-evidence.sh`（A3/A5 段，判据注释在 `:17`、实现 `:96-103`） | 1 核 CPU，<15 s/次 | `TASKS/next/T129.md:4,:20`、`scripts/doctor/49-serial-evidence.sh:96` |
| **G1-b WARN=19 逐条归类**（每条判「本轮修 / 已登记豁免」，豁免写理由 + 到期复核） | §4.1 H2 常设纪律要求逐条归类，现 19 条里没有一条标了归类结论 ⇒ 门面在慢性变红 | `bash scripts/check-doctor.sh` 的 WARN 收集表逐行有归类字段；**WARN 数下降或每条带豁免理由**（机检：报告里 19/19 逐条对应 line） | 只写 `reports/warn-triage-20261212.md`（不改门本体，避免与 G1-a 撞同一文件） | 1 核，<2 min | `TASKS/NEXT.md:263`（H2 行） |

**lane gate**：`bash scripts/check-doctor.sh`（**期望 FAIL=0、rc=0**；现 FAIL=1/rc=1 ⇒ 该 lane 的天然红灯就是起始状态）。

### lane G2 — 上游备料（内核 + 用户态；写面：`patches/upstream/**`（新目录）+ `out/<lane>/`）

| 任务 | 为什么现在做 | 验收判据（可机检） | 文件面 | 资源 | 指针 |
|---|---|---|---|---|---|
| **G2-a 修 §6.1 的台账失真**：`upstream-candidates.tsv:7` 与磁盘不符 ⇒ 二选一（如实改「未出」/ 真出件，推荐**真出件**） | 台账是下一次抬基线（S3/S4）「哪些件该删」的唯一依据，一行假声明 = 一次误删风险（同类先例 = `arm-smmu` 补丁只在临时 worktree 活过） | 出件后：`ls patches/upstream/r80-dpu-vid-dsc-width-20261211/` 存在 **且** `bash scripts/send-preflight.sh --series patches/upstream/r80-dpu-vid-dsc-width-20261211 --tree ~/elden-cache/wt/lts-74` G1–G7 绿（G8 频门只记）；`python3 scripts/msg-style-check.py <patch>` GREEN | 新目录 `patches/upstream/r80-dpu-vid-dsc-width-20261211/**`（**只含行宽 hunk**，非 master disable 路径 hunk 明确不投）；**不改** `out/kernel-converge-r80/`（父会话改） | 1–2 核，树已在 `~/elden-cache/wt/lts-74`（无重编） | `out/kernel-converge-r80/upstream-candidates.tsv:7`、`reports/round-80-summary-20261211.md` §2.1 |
| **G2-b iio 0002+0003 合并成一个上游系列备料**（deadband/限频 + median/EMA 平滑；同仓同主题） | r80 判定这两条 = **上游可投**（100 MR / 100 issue 全量查重零同修法），但件仍是「3 枚散件」形态，投递面（BASELINE/SEND/issue 说明）未齐 ⇒ 现在做能一次过门 | `bash scripts/send-preflight.sh --series <新目录> --tree <iio 3.9 基线>` G1–G7 绿 + send-email dry-run 过；**查重复查**：`api/iio-mrs.json`/`issues.json` 里 deadband/median/EMA 仍 0 命中 | 新目录 `patches/upstream/iio-sensor-proxy-light-2026xxxx/**`；**只读** `patches-userland/iio-sensor-proxy-20261128/` | 1 核，网络只读（≤5 请求） | `out/userland-divert-r80/divert-decisions.tsv:12,:13`、`reports/round-80-summary-20261211.md` §3 项 3 |
| **（可选，G2-c）** 可上游化候选取下一件（`arm64 BUILTIN_DTB` / `usb roles 锁内查` 二选一，tsv 判「可上游化」但**未备料**） | 台账 `--check` 已绿（1→0），但「可上游化 7」里只有 q6apm 出了件 ⇒ 队列在空转 | 同 G2-a 的门 + `python3 scripts/kernel-local-ledger.py --check --tree ~/elden-cache/wt/lts-74 --base v7.4-base` 仍 `A覆盖缺=0 M:覆盖缺=0` | `patches/upstream/<新目录>/**`（**不得**动 `versions/kernel-local-ledger.tsv`） | 1–2 核，无重编 | `out/kernel-converge-r80/upstream-candidates.tsv`（末 3 行）、`reports/round-80-summary-20261211.md` §1 lane A |

**lane gate**：`bash scripts/send-preflight.sh --self-test && python3 scripts/kernel-local-ledger.py --check --tree ~/elden-cache/wt/lts-74 --base v7.4-base`
（**「tsv 声明路径必须存在」这一条现在没有门** ⇒ 见 §2「需先写 gate」W1。）

### lane G3 — 机器人评审/通信只读面（写面：本 lane 报告 + `out/botreview-r85/`）

| 任务 | 为什么现在做 | 验收判据（可机检） | 文件面 | 资源 | 指针 |
|---|---|---|---|---|---|
| **G3-a 36 条「未处理」判真伪 + 逐条登记提案**（重点 = 12×`[High]` `nt36536-ts-20261201`、21×`[Medium]` 已合入的 `wl2868c-v12`） | 纪律是「`[High]` 当轮处理、不许攒」；同时 194 行台账里只有 4 行 legacy-only ⇒ **要么 36 条是真 backlog（真红），要么 offline/缓存把已处理项复现（假红）**，两者处置完全不同，必须先判 | ①离线复现同一读数：`python3 scripts/bot-review-check.py --offline --series-dir patches/upstream` 未处理计数一致；②**真扫一次**（节流 ≥30 min，`--cache-ttl 1800`）后 rc/计数落盘；③每条给出「真 backlog / 已处理未记账 / key 漂移」三态判词，`--record` 命令逐条列出（**由父会话执行写入**） | 只写 `reports/bot-review-triage-r85-20261212.md` + `out/botreview-r85/**`；**`versions/bot-review-handled.tsv` 属 ssot，子 lane 只读** | 网络 IO 一次全扫 ≈80 lore 请求；CPU 可忽略 | `scripts/bot-review-check.py:1036`（key 迁移债机检）、`versions/bot-review-handled.tsv`（194 行）、`TASKS/NEXT.md` §4.0 机器人评审硬规则 |

**lane gate**：`python3 scripts/bot-review-check.py --offline --series-dir patches/upstream; echo rc=$?`
（**基线 = rc=1 / 未处理 36**；lane 完成判据 = 每条有判词，`[High]` 12 条**要么被 `--record` 记掉、要么给出「假红」的机检证据**，不接受「大概没事」。）

### lane G4 — 用户面工具/包装（写面：`tools/**`、`packaging/elden-userland/**`）

| 任务 | 为什么现在做 | 验收判据（可机检） | 文件面 | 资源 | 指针 |
|---|---|---|---|---|---|
| **G4-a T127 缺件 `cursor-capture` 出件**（带光标截屏，替代 `grim`；隐私面/取证面都缺它） | T127 的验收机判化 ≈70% 卡在「光标拍不到」这一件；所需 staging xml **本轮现查在机**（离线可做，不依赖网） | 出件后：`./tools/cursor-capture --selftest` 全 PASS（含「无 PAINT_CURSORS 时必须显式报错而非静默出无光标图」的负例）；真跑一次 `grim` 对照（同一帧 cursor 区域非空）**标「未上机」直到设备窗** | `tools/cursor-capture.c`（或 `scripts/`）+ `patches-userland/` 下生成码说明；**不动** `scripts/ux-capture.sh`（r78 已改过指针源） | 1–2 核，交叉/本地编 <5 min | `TASKS/next/T127.md:24` |
| **G4-b stevia `!344` closed 理由取证 → data 7 件转 deb 的可否判定**（只读 API + 打包可行性） | 它是 `divert-decisions.tsv` 给 stevia 行写下的退役前置（「!344 closed 理由取证（新事实，未做）」），也是 T88 P4「data 件重打包」未执行项的入口；不做则 stevia 永远只能「永久本地」 | ①取证：MR 讨论原文落盘（`out/`）+ 一句判词；②可行性：`bash packaging/elden-userland/tools/verify.sh` 仍 PASS，且给出「7 件 data 转 deb」的 sha 清单与冲突面（`dpkg -S`/`divert` 表对照）**标「未上机」** | `packaging/elden-userland/**`（+ 新 `reports/stevia-344-verdict-20261212.md`）；**不写** `versions/local-bins.tsv` | 1 核 + 少量网络只读 | `out/userland-divert-r80/divert-decisions.tsv:4`（stevia 行）、`packaging/elden-userland/tools/verify.sh` |

**lane gate**：`bash packaging/elden-userland/tools/verify.sh`（现成，PASS 为基线）；`cursor-capture` 侧**需先写 gate**（见 §2 W2）。

### lane G5（设备面，串行；本轮**不建议**与 DPU lane 并跑）

| 任务 | 为什么现在做 | 验收判据（可机检） | 文件面 | 资源 | 指针 |
|---|---|---|---|---|---|
| **G5-a §4.17 A3：iio-sensor-proxy ~50 Hz 刷 journald（3 G/12 h）+ phoc 设备表膨胀（一 boot 277 虚拟 input）核查** | 两条都在**当前在机内核**上持续产生痕迹，且都是「只读 ssh 就能取证」；拖久了 journal 被轮转掉 | ①`journalctl --disk-usage` + `journalctl -b -u iio-sensor-proxy --since -10min \| wc -l`（判 ~50 Hz）；②`/proc/bus/input/devices` 计数 + `ydotoold` 重启次数（判 262 次那条脚本在跑）；③出「限速/去重」最小方案的**主机侧草案**（不改设备） | 只读设备 + `reports/iio-rate-and-phoc-inputbloat-20261212.md`；**不动** `DEVICE/**` | 需**设备锁**（`scripts/device-lock.sh`），10 min 只读 | `TASKS/NEXT.md:281`、`reports/dpu-hang-evidence-20261212.md` |

**lane gate**：`bash scripts/device-regression.sh --quick`（8P/0F/2S 基线，见 `DEVICE/README.md` §1.1 首条）。
**前置**：设备窗口必须与在跑的 DPU 稳定性探索 lane 串行排（`scripts/device-job.sh` 整笔持锁）。

---

## 2 gate 汇总 + 「需先写 gate」

| lane | gate 命令 | 基线读数（本轮现查） | 备注 |
|---|---|---|---|
| G1 | `bash scripts/check-doctor.sh` | **FAIL=1 / WARN=19 / rc=1** | 现成；该 lane 的目标就是把它变 0 |
| G2 | `bash scripts/send-preflight.sh --self-test` + `python3 scripts/kernel-local-ledger.py --check --tree ~/elden-cache/wt/lts-74 --base v7.4-base` | 台账门 r79 记 `A覆盖缺=0 M:覆盖缺=0`（本轮未重跑，**未证实**） | 系列级门需 `--series <dir> --tree <base>` |
| G3 | `python3 scripts/bot-review-check.py --offline --series-dir patches/upstream` | **rc=1 / 未处理 36 / legacy-only 4** | 现成；真扫须 `--cache-ttl 1800` 且间隔 ≥30 min |
| G4 | `bash packaging/elden-userland/tools/verify.sh` | 现成（本轮未重跑，**未证实**） | `cursor-capture` 侧另需 gate |
| G5 | `bash scripts/device-regression.sh --quick` | `8P/0F/2S`（`DEVICE/README.md` §1.1 首条） | 需设备锁，串行 |

**需先写 gate（缺门就标这条，不要用「人工看一眼」代替）**

- **W1**：`out/kernel-converge-r80/upstream-candidates.tsv` 与 `installed` 磁盘的事实一致性（「声称已备料 ⇒ 目录必须存在」）。
  建议形态：`scripts/doctor/63-local-ledger.sh` 之后加一条「备料声明路径存在性」判据（tsv 第 7 列命中 `patches/...` 即校验），含**负例**（改掉一个路径必须判红）。
- **W2**：`tools/cursor-capture` 的 `--selftest`（无 `PAINT_CURSORS` ⇒ 必报错；有 ⇒ 光标区域非空；`#895` 教训：投递面 + 效果面缺一就 SKIP）。
- **W3**（可选）：`reports/` 里「声称已跑某门」的可复算化 —— r80 §2.1 的根因（子代理报「已生成目录 / 已跑门」而实际不存在）目前只能靠 L0 人肉 `ls`。

---

## 3 与在飞项去重（这些**不进**本批候选）

| 在飞项 | 现态（只读引用） | 本批处置 |
|---|---|---|
| **aw88461 v2**（12-20 发） | `patches/upstream/aw88461-v2-20261220/PLAN.md` §3 八条；12-13 单枚已并入、12-13 日位撤销（H45） | 排除（另一 lane 在备料） |
| **M8 mdss v6**（**12-23** 发，H46 方案 A） | `patches/upstream/m8-mdss-v6-20261220/`，dry-run 4 封已过 | 排除 |
| **DPU 稳定性探索**（另一 lane 在跑） | `reports/dpu-hang-evidence-20261212.md` §3 四步最小判别实验（第 1 步要改 cmdline + 串口 ⇒ 设备写） | 排除；**连带**：G5-a 必须与它串行排队 |
| q6apm 单枚（12-22 发 / H44） | `patches/upstream/r80-q6apm-check-20261211/` | 排除（已备料待日） |
| M3-DTS v13（12-21 发） | 合入✅ 主体 + v13 零 rebase | 排除 |
| wcn7861-bt v5（12-15 发 / H19） | 件齐、等当日三闸 | 排除 |
| 5 封 ping（12-14/16/17/18/19，H16 已一次性放行） | `out/mail-20261209/CALENDAR.tsv` + r84 已修 D3/D5 自毁判据 | 排除（**日期门**，非人门） |
| r78 lane D3（T127 E3：停/起 `ydotoold` A/B） | 需 30 s 授权 | 排除 → §4 卡人 |

---

## 4 三类排除项（**单独列，不混进候选批次**）

### 4.1 卡人（一句放行/裁决即可动，但 agent 不能自己动）

| 项 | 要的一句 | 指针 |
|---|---|---|
| **H29** pipewire SBC channel-mode issue（fd.o 409 needs_captcha） | 浏览器点一次 Create | `TASKS/HUMAN.md:31` |
| iio 0002/0003 **投递**（备料可自主，实发需放行） | 「可以发」 | `out/userland-divert-r80/divert-decisions.tsv:12,:13` |
| phosh/phoc/stevia 面新 issue/MR 投递（r80 lane B 三份草案已在 `out/phosh-extkbd-r80/`） | 口径确认（H25 遗留：这一面是否必须你过目） | `reports/round-80-summary-20261211.md` §3 项 5 |
| **T127 E3**：停/起 `ydotoold` 做 A/B（解 `has_hw_kb` 恒真矛盾） | 「允许停 30 秒」 | `TASKS/next/T127.md:24`（§2 未解 ①） |
| **H23** ath12k VHT-only 严格 A/B | 宣布测试窗口（P40 Pro 空闲） | `TASKS/HUMAN.md` H23 |
| `backup/` 补传决策（22 GiB 里 **8.23 GiB / 34 项无云端副本**）+ 7.2 树删一份 | 「补传 / 删」 | `reports/kernel-72-and-cloud-check-20261212.md` §2、§3.4 |
| `/usr/local/bin/hexagonrpcd-patched` 登记进 `versions/local-bins.tsv`（**现为台账盲区**） | 无需人，但 `versions/**` = ssot ⇒ 只能父会话写 | `out/userland-divert-r80/divert-decisions.tsv`（hexagonrpc 行） |

### 4.2 卡物理动作（设备/人手指，agent 无法代做）

- H5 nt36536 `evtest` 真手指 / H7 撕屏取证 + 音色听感 / H8 每次物理重启许可 / H14 一次计划内重启。
- **A1** ramoops `record_size=0x100000`（改板 DTS + 零写盘 RAM boot 验，需批上机）/ **A2** vk205 vs vk202 soak 对照（占设备数小时）。
- T124 GPU 冻结（需 ≥30 min 真实使用守候）/ DPU 判别实验第 1 步（cmdline + 串口 t=0）。
- 参考：`TASKS/NEXT.md:273-281`（§4.17 A1–A4）、`TASKS/HUMAN.md` §B。

### 4.3 卡外部回复（催也没用的等待项，勿当待办派）

- Mobian `#61`（H9）、droidloom `#106` / release >`0.1.0-63`（H10）、droid-juicer `!46`（H4）、
  phosh `!2018` / phoc `!829`/`!830`（closed 未合）、stevia `!344`（closed）、iio `!415`（opened 3.5 月）、
  hexagonrpc `#21`、pipewire issue（未创建）、M11 pstore（12-17 ping 末封）、A2 battmgr（12-19 ping）。
- **注意**：这些「等回复」行**只允许做只读现查**，不得重投/rebase（口径见 `TASKS/UPSTREAM.md` §7 抬头）。

---

## 5 看起来是待办、但**已有裁决 / 已封账**（下一批不要重复派工）

| 项 | 裁决/封账 | 出处 |
|---|---|---|
| **H41**（elden8 两枚验收） / **H42**（外接键盘收敛上机） | 前者「立项本身有问题」作废（补丁目录标 `WITHDRAWN`），后者用户取销 | `TASKS/HUMAN.md` H41/H42 行、`reports/h41-review-r79-20261211.md` |
| **T126-A** 概览卡片滑清 / **T128** OSK 回弹 | 前者与 H41 同族作废；后者**用户裁「只登记不改」** | `TASKS/next/T126.md`、`TASKS/next/T128.md` |
| 「Firefox 对注入触摸不响应」 | 定因为脚本坐标漏 `Transform 270` 镜像 ⇒ **不立项**（`#895`） | `TASKS/NEXT.md`（r74 指针块） |
| phoc#436「拖拽弹 OSK」 | 已 closed（note 2963638），现象只存在于我方 T98 补丁 | `reports/round-79-summary-20261211.md` §0 |
| T114 上游 tap 面 | `!830` closed 未合（12-11 现查）⇒ 只等，不重投 | `out/userland-divert-r80/divert-decisions.tsv:1` 行 |
| H6 OSK 四类真人样本 / H17 coresight Subscribe / H2 arm-smmu / H36 / H43 / H45 / H16 / H37 | 作废 / not-needed / HOLD-不投 / 已发 / 已关 / 已执行 / 已放行 / 已提 | `TASKS/HUMAN.md` |
| T129 之外的 doctor 间歇红（§42 `X1`、§51 S1 负载下假红） | 判定为并发/临时目录面，**不立新坑** | `reports/round-79-summary-20261211.md` §0 末两行 |
| M6 DSI-PHY（12-06 取件）/ **P3 gamma LUT**（取件 `85ed774d`）/ M10 / M12 | 合入✅ 或上游已覆盖 ⇒ **ping-02 / ping-06 已 `CANCELLED`**，不要再排 ping | `reports/m-series-pickup-sweep-20261212.md` §1/§4 |
| wcn7861-bt **v3/v4** | v3 永久退役、v4 已被 v5 取代（12-15） | `TASKS/NEXT.md` §4.0a WCN7861 行 |
| T57 limbus / T105 T108 T109 T110(droidloom 61/63) / T104 / T106 / T111 / T73 / T94 / T97 / T100 | 已收口 / 已裁决「推荐放弃」/ 已不复现 / 已结项 | `TASKS/NEXT.md` §4.0a、`TASKS/next/T57.md`、`reports/limbus-verdict-r69-20261209.md` |
| D5 / D12 / D14 / D15 / D16 / D17 / D20 / D21 / D22 / D23 | 已封账（2026-12-08 范式迁移盘点） | `TASKS/dim/README.md` 状态列 |
| Q24 / Q28 / Q32 / Q26 / Q10 / Q36 | 结项（已规避 / 已解 / 已定性） | `TASKS/GAPS.md` §1 |
| droidloom 55/61 转正、T73 旋转、T102 cell 出网 | 已闭环（8/8、7P0F3S、不复现） | `TASKS/NEXT.md` §4.0a |

---

## 6 本轮新发现（两条台账失真，建议进下一批的门面工作）

### 6.1 `upstream-candidates.tsv` 第 7 行 = 幽灵备料声明

- 声明：「本轮已备料 `patches/upstream/r80-dpu-vid-dsc-width-20261211/`」；
- 现查：`ls -d patches/upstream/r80-*` ⇒ **只有 `r80-q6apm-check-20261211`**；
- 与 `reports/round-80-summary-20261211.md` §2.1 的「dpu 件明确『未出』」**互相矛盾**（报告说未出、tsv 说已出）。
- 影响：这份 tsv 是 S3/S4 抬基线定「该删哪些本地件」的依据 ⇒ 一行假「已备料」会让下一轮漏做该件，或在抬基线时误判「已被上游收下」。
- 处置建议：**G2-a**（真出件，比改文字更有价值），并配套 **W1** 门（路径存在性 + 负例）。

### 6.2 bot-review「未处理 36」与「已收口到 0」的读数冲突（**未解**）

- 12-06 r36 收口记「未处理 0」；本轮离线现查 = **36 条未处理 / rc=1**，其中 `[High]` 12 条集中在 `nt36536-ts-20261201`。
- 同时 `versions/bot-review-handled.tsv` **只有 194 行**、`--key-migration-audit` 的 legacy-only 只有 **4 行**。
- 两种可能：①真 backlog（`[High]` 攒下来了，违反自家纪律）；②offline/缓存路径把「已处理」键复现成新键（假红）。
- **不猜**：这条要按 §1「lane G3」的判据三态落判词；若判为假红，应把它写成 `PITFALLS` 级的门面缺陷（否则每轮都会有人被吓一次）。

---

## 7 建议派发顺序与时间盒（不超过一页）

1. **lane G1**（<1 h）：先把 FAIL 归零，后面所有轮次的收尾读数才可信。
2. **lane G2**（2–3 h）：G2-a + G2-b；G2-c 视时间。
3. **lane G3**（1–2 h + 一次全扫节流）：与 G2 并行无写面冲突；`versions/**` 的写入留给父会话。
4. **lane G4**（2 h）：`cursor-capture` 可与 G1/G3 并行（不同工具链）。
5. **lane G5**（10 min 设备窗）：**等 DPU lane 释放设备后**单独排，不与任何设备动作并行。

> 派发纪律提醒（本批共性）：每 lane 交付物 = `reports/` 一页 + **一句可复算判据**；
> 子 lane 报「已生成目录 / 已跑门」必须由父会话 `ls` + 重跑确认（r80 §2 教训，本文件 §2 W3）。
