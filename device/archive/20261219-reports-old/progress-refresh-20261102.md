# 进度整理：11-01/11-02 最新事实下的「数字与时间线」对齐（只产编辑清单）

> 2026-11-02 12:0x CST。**只读整理，未改任何 SSOT 文件**（`git status` 里本文件与本会话记录是本轮唯一新增）。
> 派工：复算 `TASKS/README.md` §0 计数 → 对账「在机状态」三处指针 → 扫 `TASKS/sessions/` 最近 18 个文件的 `★SSOT 待并入` → `PROGRESS.md` 时间线补稿 → `reports/` 孤儿 → 只读门禁。
> 纪律：本文件只给「文件:行号 | 现状原文 | 精确替换文本 | 依据」，父会话逐条套用；**不改数字的地方也写明「为什么不用改」**。

---

## §0 一页结论（先数字）

| 项 | 数 | 说明 |
|---|---|---|
| **不一致** | **7 条** | §0 计数口径 4 条（G1 完成度实际 33/34 而非 30/34；G1 注释的 🟡 部分 4 → 实测 🟡1+🟢3；复核命令注「27 行」→ §1 实有 28 行；G2 注释把 🆕 当 🟡 且未说清 8 = ✅6+🟢1+🎯1）+ 在机指针 2 条（`TASKS:19` 停在 10-29/vk181；`INDEX:127` 写「最新一轮 = 10-31」）+ 轮次 1 条（`TASKS:418`「boot_b 两轮」vs 现场 3 轮） |
| **待并入** | **3 条** | ① EUD 新坑（`PITFALLS` 全文 `grep -i eud` = 0 命中）② `giantec,aac-*` 2 行 dt-validate 余项（`TASKS`/`PITFALLS` 0 命中）③ `PITFALLS` 索引号 **59 / 69 各两行**（既有 DEFER，仍未处理）。其余 9 条带内容的「待并入」经 rg 逐条确认**已并入** |
| **孤儿报告** | **0** | 10-31 / 11-01 / 11-02 新增 `reports/*.md` 共 **69 篇**，逐篇 `grep -rl --include='*.md'` 均 ≥1 处引用（与 `check-doctor` §8「reports/ 无孤儿报告」一致）；**但有 5 篇只被「整理件」单链引用**，见 §5 |
| 门禁 | `check-doctor` **FAIL=0 WARN=3**；`gen-history --stats` 总 **909** 提交 / 覆盖 10-03→11-02 | 见 §6 |

---

## §1 TASKS/README.md §0 计数复算（原始输出）

### 1.1 命令与输出（可直接复跑）

```bash
cd /home/xuqianhui/y700-elden
sed -n '/^## 1. G1/,/^## 2. G2/p' TASKS/README.md | grep -Ec '^\| ?\*{0,2}G1-'          # → 27
sed -n '/^## 2. G2/,/^## 3\./p' TASKS/README.md | grep -Ec '^\| ?\*{0,2}C[0-9]+'      # → 12
# 合并行（正则不命中，须单独算）：| ✅ G1-12…21 | … 10 个 ID
G1=$(sed -n '/^## 1. G1/,/^## 2. G2/p' TASKS/README.md | grep -E '^\| ?\*{0,2}(G1-[0-9]|✅ G1-)')
for m in ✅ 🟡 🟢 🎯 🆕 ⛔ ❌ ⬜; do printf '%s\t%s\n' "$m" \
  "$(echo "$G1" | awk -F'|' -v m="$m" '{s=$4; gsub(/^ +/,"",s); if (index(s,m)==1) c++} END{print c+0}')"; done
```

实测输出（2026-11-02）：

```
G1 命中行 = 27        # 不含合并行
G1 §1 表内总行 = 28   # 27 + 合并行「| ✅ G1-12…21 |」（TASKS/README.md:32）
✅ 20   🟡 1   🟢 3   🎯 0   🆕 0   ⛔ 1   ❌ 2   ⬜ 0
G2 行 = 12
✅ 6    🟡 2   🟢 1   🎯 1   🆕 1   ⛔ 0   ❌ 0   ⬜ 1
```

### 1.2 G1：37 个 ID 的逐条归属（`awk -F'|' '{print $2, $4}'` 全表）

- ✅ **20 行 = 20 个 ID**：`G1-0/1/2/3/4/5/7/9/11/23/24/25/26/27/28/31/32/34/35/36`
- ✅ **合并行 = 10 个 ID**：`G1-12…21`（`TASKS/README.md:32`）
  ⇒ **✅ 合计 30 个 ID**
- 🟢 **3**：`G1-8`（已出分）、`G1-22`（根因指名、停止采样）、`G1-33`（已随根因指名结项）
- 🟡 **1**：`G1-6`（新卡有条件收口，剩余 = 不再追）
- ⛔ **1**：`G1-29`；❌ **2**：`G1-10`、`G1-30`
- 校验：30 + 3 + 1 + 1 + 2 = **37** ✓；在范围 = 37 −（⛔1 + ❌2）= **34** ✓

### 1.3 与「30/34」是否一致 —— **不一致（差 3）**

§0 的 **30 恰好等于「✅ 的 30 个 ID」**，而 `TASKS:24` 又写「含 `G1-33` = 「已规避」结项」，但 `G1-33` 的标记是 **🟢 不在那 30 里**（同理 `G1-22`、`G1-8`）。

⇒ 三个 🟢 都是「已结项（🟢 的语义：已规避/已出分/已结项）」，在范围 34 = 30 ✅ + 3 🟢 + 1 🟡
⇒ **完成应为 33/34（唯一部分项 = `G1-6`）**，或至少不能再说「30 含 G1-33」。
（若坚持报 30，必须把 3 个 🟢 行改成 ✅ 才自洽 —— 两种改法数字一样，见 §2 的 A1/A2 二选一。）

### 1.4 G2：**8/12 数字自洽**，错在「标记词表/归类叙述」

- ✅ 6 = `C2/C4/C6/C7/C10/C11`；🟢 1 = `C0`（已采）；🎯 1 = `C1`（去 workaround 治本完成）⇒ **6+1+1 = 8** ✓ 与分母 12 相符。
- 但 `TASKS:26` 写「🟡 部分 **2**（**C3** 待 PI 回包、C5 …）」，而 `C3` 的行内标记是 **🆕**（`TASKS/README.md:98` 起）；🟡 实际只有 `C5`、`C8`。
- 根因 = §0 注声明的词表只有 `✅/🟡/⛔/❌/⬜`，表里却在用 `🟢/🎯/🆕` ⇒ 派工单给的「按第 3 列状态标记分类计数」**无法机械执行**，必须先补词表（§2 A4）。

---

## §2 编辑清单 A：`TASKS/README.md` §0

> 套用顺序建议：A4（词表）→ A2/A5（叙述）→ A1（数字列）→ A3（复核命令注）→ A6（运维行）→ A7（轮次）。

**A1 | `TASKS/README.md:14`（G1 行「完成度」列，行尾）**

| 现状原文 | 精确替换 |
|---|---|
| `| **30/34**（口径见下表注） |` | `| **33/34**（✅ 30 + 🟢 3 已结项；唯一部分项 = `G1-6`；口径见下表注） |` |

依据：§1.1 复算输出（✅20 行 + 合并行 10 ID = 30；🟢3；🟡1；⛔1；❌2；37−3 = 34）。
**备选（若决定维持 30）**：把 `G1-8`/`G1-22`/`G1-33` 三行行首 `🟢` 改成 `✅`，A1 保持 `30/34` —— 但那就必须同时删掉 A2 里「🟢 3」的表述，两种改法只能选一。

**A2 | `TASKS/README.md:24`（G1 明细注，整行替换）**

| 现状原文（截断） | 精确替换 |
|---|---|
| `>   ✅ 完成 **30**（含 `G1-33` = 「已规避」结项；`G1-23`/`G1-35` 带 🟡 保留项已并入完成，其残留写在各自行）＋ 🟡 部分 **4**（`G1-6`、`G1-22`、`G1-23`、`G1-35`，其中后两者与完成计数重叠，故**完成率按「30/34」报告并单列部分项**）。` | `>   **✅ 30 个 ID**（行内 ✅ 20 个 + 合并行 `G1-12…21` 10 个）＋ **🟢 3**（`G1-8` 已出分、`G1-22` 根因指名停止采样、`G1-33` 已随根因指名结项；三者按「已结项」计入完成）＋ **🟡 1**（`G1-6` 新卡有条件收口）。` |
| （同段紧接） | 追加一行：`>   ⇒ 已在范围 34 内完成 **33**、部分 **1** ⇒ **完成度 = 33/34**（🟢 计入完成；若把 🟢 三行改 ✅ 则表述统一为「33/34」）。` |

依据：逐行标记实测（§1.2）；🟢 的语义取自三行正文（`G1-8`「已出分」、`G1-22`「停止采样」、`G1-33`「已结项」）。

**A3 | `TASKS/README.md:27`（复核命令注）**

| 现状原文（截断） | 精确替换 |
|---|---|
| `> - 复核命令（数字与文档不一致时以命令输出为准，并回头改本表；2026-10-29 实测 G1 = **27 行 / 37 个 ID**（`G1-12…21` 一行含 10 项）、G2 = **12 行**）：` | `> - 复核命令（数字与文档不一致时以命令输出为准，并回头改本表；**2026-11-02 复算**：G1 §1 表 **28 行 / 37 个 ID** —— 其中合并行 `| ✅ G1-12…21 |` 不被下面第一条命令命中，故该命令只会输出 **27**；G2 = **12 行**）：` |

依据：`sed -n '/^## 1. G1/,/^## 2. G2/p' … | grep -c '^\| ?\*{0,2}G1-'` → 27（本文件 §1.1），而 §1 表内实际行数 = 28（含 `TASKS/README.md:32` 合并行）。

**A4 | `TASKS/README.md:30`（标记词表）**

| 现状原文 | 精确替换 |
|---|---|
| `>   然后按每行第 3 列的状态标记分类计数（`✅`/`🟡`/`⛔`/`❌`/`⬜`）。` | `>   然后按每行第 3 列的状态标记分类计数。**词表（6 类）**：`✅` 完成 / `🟢` 已结项（已规避、已出分、已随根因结项）/ `🟡` 部分 / `🎯` 治本完成 / `🆕` 取证已做未收口 / `⛔` 搁置 / `❌` 取消 / `⬜` 未开始；**`🟢`/`🎯` 计入完成**，`🆕` 计入部分。` |

依据：G1 用了 `🟢`(×3)、G2 用了 `🟢`(C0)/`🎯`(C1)/`🆕`(C3)，词表未声明这三类（`TASKS/README.md:56/58/70/78/98` 等行首标记）。

**A5 | `TASKS/README.md:26`（G2 明细注，整行替换）**

| 现状原文（截断） | 精确替换 |
|---|---|
| `> - **G2**：总数 = **12**（…）。✅ 完成 **8**（C0、C1、C2、C4、C6、C7、C10、C11）＋ 🟡 部分 **2**（C3 待 PI 回包、C5 待 U7 App 实开预览）＋ 🟡 结论已出未立项 **1**（C8）＋ ⬜ 未开始 **1**（C9 打分表出数）。⇒ **完成度 = 8/12**。` | `> - **G2**：总数 = **12**（`C0`…`C11`；`C-历史` 那行是 5 项聚合工作，**不计入分母**）。完成 **8** = `✅` 6（C2、C4、C6、C7、C10、C11）+ `🟢` 1（C0 已采）+ `🎯` 1（C1 去 workaround 治本完成）；部分 **2** = `🆕` C3（取证已做、待装 PI Checker）+ `🟡` C5（待 U7 App 实开预览）；另 `🟡` C8（书面结论已出、未立项）＋ `⬜` C9（打分表出数）。⇒ **完成度 = 8/12**。` |

依据：§1.1 的 G2 标记实测（✅6/🟢1/🎯1/🟡2/🆕1/⬜1 = 12）；**数字 8/12 正确，勿改**。

**A6 | `TASKS/README.md:19`（运维/资产行，行首句）**

| 现状原文（行首 ≤300 字） | 精确替换（同位置替换该句，其后内容保留） |
|---|---|
| `| 运维/资产 | **2026-10-29 在机状态快照（★在机口径以 `DEVICE/README.md` §1.1 首条为准；本行时间停在 10-29，已被 vk183 转正与 11-01 三轮写盘取代）**：`boot_b` = **`boot-elden-vk181-daily.img`**（UTS `…-debug-vk172`，`uname -v #28`），今日曾刷入 `vk182-camssv3`（M4 v3 上机复验）后**已回滚**；` | `| 运维/资产 | **2026-11-02 在机状态（★在机口径以 `DEVICE/README.md` §1.1 首条为准；本行只给指针，不再自己记快照）**：`boot_b` 分区 sha256 = **`fb55997c…`**（11-01 16:2x 能正常启动的 vk183 件，`archive/20261219-reports-old/uefi-slotboot-stuck-fastboot-20261101.md:75`）、UTS `…-debug-vk172`、`boot_id` `109a2bce…`、`current-slot=_b`、a/b 均 bootable、根 `/dev/sda17` ext4；10-29 的 `vk181-daily` / `vk182-camssv3` 快照已过时（沿革见 `DEVICE/README.md` §1.1）；` |

依据：`DEVICE/README.md:27-33`（11-02 首条）、`archive/20261219-reports-old/uefi-slotboot-stuck-fastboot-20261101.md:75`（`fb55997c` = 能启动件）、`TASKS/README.md:429`（11-02 终态）、`git log -3`（996ae48 同步 DEVICE §1.1）。
⚠ **不要**把 `fb55997c` 写成「vk183 原件」：原件备份是 `aedae5f1…`（`archive/20261219-reports-old/uefi-ddr-blackbox-20261101.md` 抬头）；`fb55997c` 的确切组成**待确认**，只写可复现的「11-01 16:2x 能启动件」。

**A7 | `TASKS/README.md:418`（10-11-02 块「零写盘」句）**

| 现状原文 | 精确替换 |
|---|---|
| ``全程零写盘除 `boot_b` 两轮（均已读回核验并复原）`` | ``全程零写盘除 `boot_b` 三轮（A1/A2/A3 各一轮 + 各轮刷回，均读回核验并复原）`` |

依据：`TASKS/sessions/2026-11-02-UEFI四臂判别与收尾.md` §2 表「`boot_b` 写 | 3（+3 次刷回）」；`DEVICE/README.md:30`「只在 `boot_b` 上写过 3 轮载荷」；`archive/20261219-reports-old/uefi-ddrcut-fallback-20261101.md` §6-A 三臂各一镜像。

---

## §3 编辑清单 B：`INDEX.md` §3（在机状态指针）

**B1 | `INDEX.md:127`（「最新一轮」句）**

| 现状原文（截断） | 精确替换 |
|---|---|
| `**最新一轮（2026-10-31）= 四 lane 轮**（M8 收尾 / 平板夜间通道 dry-run / greetd 停时 / 邮件分诊 / 投递前门禁 / 文档审计），逐条见 `TASKS/README.md` §5「2026-10-31 四 lane 轮」。在机/根形态见 `DEVICE/README.md` §1.1。` | `**最新一轮（2026-11-02）= UEFI ①「载荷有没有被执行」四臂判别 + 收尾**（四臂 `stage1` 全 0、A3 判读更正为「回落 Android」、`boot_b`/槽属性全部复原），逐条见 `TASKS/README.md` §5「2026-11-02 上午」与 `archive/20261219-reports-old/uefi-ddrcut-fallback-20261101.md` §6-A/§6-D；上一轮 2026-10-31 四 lane 见 §5「2026-10-31 四 lane 轮」。在机/根形态见 `DEVICE/README.md` §1.1。` |

依据：`TASKS/README.md:427-430`（11-02 块）、`git log -3`（996ae48 / 2c05e54 / a152bf5 均为 11-02 收尾与更正）。

**B2 | `INDEX.md:124`（10-17 抢救 sha）：不改。**
该行明确写的是「2026-10-17 当日晚 P0 抢救」，`boot_b` sha `78a2beb1…` 是**当时**的件，不是当前件；把它改成 `fb55997c` 反而会造假。只在 B1 里给「当前值」入口即可。

**B3 | `DEVICE/README.md:27`（§1.1 首条）：不改（与最新证据一致）。**
逐项核对：`boot_id 109a2bce…` = `TASKS/README.md:429`；`boot_b fb55997c…` = `archive/20261219-reports-old/uefi-slotboot-stuck-fastboot-20261101.md:75`；「a/b 两槽均 `Bootable:1`」= `archive/20261219-reports-old/uefi-ddrcut-fallback-20261101.md` §6-D 尾「`qbootctl`：slot `_b`，a/b **均 Bootable 1**」；根 `/dev/sda17` ext4 = 同上。⇒ **三处指针里唯一正确的一处**。

---

## §4 编辑清单 C：`TASKS/sessions/` 最近 18 个文件的 `★SSOT 待并入`

扫描命令：`ls -1 TASKS/sessions/*.md | tail -18`（含 `README.md`）+ `grep -n 'SSOT 待并入' <18 files>`。
时间点提示：本清单基于 **11:0x 的目录快照**；11:36 之后并行任务新增了 `TASKS/sessions/2026-11-02-文档精简.md`（不在 18 个之内，见 §7）。

### 4.1 已并入（rg 逐条确认，**无需动作**）

| 会话文件 | 待并入内容 | 校验（命中位置） |
|---|---|---|
| `2026-10-31-camss-icc-fix-material.md:8` | D6 标注「素材已出 / 归属 Hangxiang / 不由我方投递」 | `TASKS:606`「D6 吸收 Shuai Liu 的 icc 表 finding … ✅ 素材已出（2026-10-31）… **归属 Hangxiang 系列，不由我方投递**」✅ |
| `2026-10-31-下午-三封回信与wl2868c-v4.md:13` | v4 出件 + 三封回信 | `TASKS:558`、`TASKS:607` ✅（残余见 §4.2②） |
| `2026-10-31-下午续-v4投递-greetd生成链-UEFI-E1.md:13` | 残余「真 POR 后回填 `DEVICE` §1.1（vk183 转正）」 | `DEVICE/README.md:46`「2026-10-31 15:30 … `vk183-fastrpc` 已转正为日常件」✅ |
| `2026-10-31-四lane轮-M8收尾-邮件分诊-投递前门禁.md:17` | 四 lane 结论 + PITFALLS +138 + DEVICE U2 两处 | `TASKS:561`（「2026-10-31 四 lane 轮」小节）、`PITFALLS` 索引含 #477–#487 ✅（残余见 §4.2③） |
| `2026-10-31-阻塞项A类三lane与B类窗口单.md:15` | ①§5 本轮条目 ②PITFALLS「投递前必须跑系列自足性门禁」 ③§7 M6/M8 行改写 | ①`TASKS:576-585` ✅ ②`PITFALLS/README.md:183`「#478 投递前必须跑「系列自足性重放」」✅ ③`TASKS:867`（M6 已投递）/`TASKS:578-579`（M8/M6 结论）✅ |
| `2026-11-01-UEFI-EUD调试通道可行性.md:7` | TASKS §5 EUD 行 | `TASKS:408-410`（lane D 已收口 / `EUD wait` 0/10 / L0 待物理）✅（PITFALLS 半见 §4.2①） |
| `2026-11-01-UEFI可观测性换向调研.md:7` | ①TASKS §5 Q25/§4 N1 ②PITFALLS「logfs 只看第 1 段」③「把 1–2 s 复位当载荷 bug」 | ①`TASKS` 中 `logfs` 8 处 / `SunUEFI` 3 处 ✅ ②`PITFALLS/README.md:190`「#485 `logfs` 八成为工厂模板…只有 seg0」✅ ③`PITFALLS/README.md:185`「#480 … ~1–2 s 整机掉电 … **不是**载荷异常」✅ |
| `2026-11-01-UEFI重打包口径纠正.md:20` | §5 纠正块 | `TASKS:379-395`（11-01 块顶部口径）✅ |
| `2026-11-01-卡fastboot闭环-引导固件代次与槽位脱钩.md:7` | §5 + DEVICE §1.1 + INDEX + PITFALLS #484/#485 | `TASKS:364-370`、`DEVICE:35-45`、`INDEX:129-136`、`PITFALLS:188-190` ✅ |

另 **3 个文件自报「无」**（无需动作）：`2026-10-30-断电续作与双口反接.md:8`、`2026-10-31-linux18并入linux17.md:8`、`2026-10-31-上游批次-patchwork-icc素材.md:14`。

### 4.2 未并入（**3 条，需父会话处置**）

| # | 来源 | 该并入什么 | 归属/建议动作 |
|---|---|---|---|
| ① | `2026-11-01-UEFI-EUD调试通道可行性.md:7`（PITFALLS 半句） | **新坑：把「XBL 打印 `EUD Init`」当成「EUD 可用」** —— `logfs` 10/10 段有 `EUD Init`，但 `EUD wait` **0/10**、运行 DT `eud` 节点 **0 个** ⇒ **0 次 probe** | `PITFALLS` 新增 **#488**（索引末行 = `PITFALLS/README.md:192` #487 之后），正文落 `PITFALLS/sessions/152-*.md`。判据一句：`EUD Init` 是 XBL 打印，**不是**驱动 probe；只能看 `lsusb 05c6:9500/9501` 或运行 DT 节点数。依据 `grep -ic eud PITFALLS/README.md` = **0** |
| ② | `2026-10-31-下午-三封回信与wl2868c-v4.md:13`（残余） | `dt-validate` 余 **2 行** `giantec,aac-*`，需 **gt9764 binding** 落地才消（属上游系列依赖，非本仓库缺陷） | `TASKS` §7 M4 行或 §1 G1-5 行尾补一句「已知余项」；依据 `grep -rn 'aac-\|giantec' --include='*.md' TASKS PITFALLS` **0 命中** |
| ③ | `2026-10-31-四lane轮….md:17`（残余） | `PITFALLS` 索引号 **59 与 69 各两行**（既有 DEFER） | 重编号（#364 与触屏中文输入法两行都在 `PITFALLS/README.md:85-86`；#378/#379/#380 三行都在 `:96-98`）。**属格式债，非本轮新增** |

### 4.3 纪律缺口（不改文件，只提醒）

最近 18 个 session 文件里 **5 个完全没有 `★SSOT 待并入` 字段**（字段用 `grep -c '待并入'` = 0）：
`2026-10-31-PrePi可见性静态调查.md`、`2026-10-31-UEFI早期可见性通道调查.md`、`2026-11-01-UEFI-1005配方干净header复测.md`、`2026-11-01-UEFI-DDR通道前置与回落干扰.md`、`2026-11-02-UEFI四臂判别与收尾.md`。
后三者内容其实**已并入**（`TASKS:379-430`），只是没写字段 ⇒ 下次「扫描待并入」会漏。建议在 `INDEX.md` §2 的「会话结束时写什么」第 6 条里把该字段标为**必填**（本清单不动 `INDEX`，只列为建议）。

---

## §5 编辑清单 D：`PROGRESS.md` 时间线（10-28 → 11-02）

### 5.1 现状

- `grep -n '2026-10-3' PROGRESS.md | tail -3` ⇒ 时间线**最后一行 = 2026-10-31**；
  `grep -c '2026-10-30'` = **0**、`grep -c '2026-11-01\|2026-11-02'` = **0** ⇒ **10-30 / 11-01 / 11-02 三天完全缺行**（10-31 只有 3 行，均与 UEFI/在机态无关）。
- 10-28→11-02 落盘但未进时间线的 `reports/*.md` 共 **69 篇**（`ls reports/*.md | grep -E '202610(30|31)|2026110(1|2)'`，其中 67 篇 `grep` 不到于 `PROGRESS.md`）。公开叙述不必逐篇列，建议按下列 **6 段**补（每段 ≤4 行，**不写完成度等台账数字**）。

### 5.2 可直接插入的 6 段草稿（插在现有 `2026-10-31` 行之后，保持表格三列 `| 日期 | 里程碑 | 结果 |`）

```markdown
| 2026-10-30 | **传感器（G1-34）修好并上机**：根因不是库版本而是「修复从未进镜像」——`fastboot.c:2599` 判 `qcom,non-secure-domain` 的 DT 改动只活在未提交工作区 ⇒ 抽成独立 DT commit 重编 | `HasAccelerometer/AmbientLight/Proximity` 三真、`ssccli` 出真值（Z≈9.61）；`TASKS/README.md` §1 G1-34、`archive/20261219-reports-old/code-style-and-duty-overlap-audit-20261030.md` C-01 |
| 2026-10-31 | **`vk183-fastrpc` 转正为日常件**：用户物理断电做真 POR | 判据全绿（Q28 七项计数全 0、`DSI PLL lock failed=4` 与基线同、1639 个 `.ko`、失败单元 0、传感器出 `face-up`）；`reports/trials/20261031T073414Z-vk183-daily-por-r1.json`、`reports/artifacts/por-vk183-20261031/` |
| 2026-10-31 | **UEFI `E1-v0b` 上机 = 不交棒**（证伪「含 UFSDxe 就会交棒」）：`fastboot boot` 零写盘 | 60/60 s 采样恒为 `18d1:d00d`、同一 bus/device ⇒ 从未离开 ABL；`fastboot reboot` 9 s 回 Linux；`archive/20261219-reports-old/uefi-e1-v0b-onboard-20261031.md` |
| 2026-11-01 | **卡 fastboot 事故闭环**：U2 一度只能进 fastboot（无 Android/ssh/adb） | 真根因 = **引导固件代次与 A/B 槽脱钩**（`*_a`+LUN1 = 259 原厂 UEFI `6.0.260611`；`*_b`+LUN2 = 上一版 `6.0.260514`），ABL 按活动槽选 boot LUN ⇒ `fastboot --set-active` 另一槽，双向复现（a→Android / b→Linux）；`archive/20261219-reports-old/uefi-slotboot-stuck-fastboot-20261101.md`、`PITFALLS #484/#485` |
| 2026-11-01 | **DDR 取证通道打通 + 一条硬结论：本机 DRAM 跨复位不保真** | 1 MiB 写 `0xA5`，热复位后 26–32% 字节出现 1–3 bit 翻转且几乎全为 1→0；全 0x00 复位后仍逐字节 0 ⇒ 判据必须改用单调编码（`0xFF`=到过该 stage）；`archive/20261219-reports-old/uefi-ddr-blackbox-20261101.md` §0/§2 |
| 2026-11-02 | **UEFI「载荷到底有没有被执行」四臂判别 = 四臂全 0**，并撤回一条错判 | A1（cache 回写）/A2（改 System RAM）/A3（补 ramdisk+cmdline）`stage1` 全 0；中途「A3 挂死=被执行」经用户现场证实为**回落 Android**；新硬事实：`a` 槽 `unbootable` **只挡一次**，ABL 会自己换槽并清位 ⇒ 要切断回落必须让槽**内容**不可用；`archive/20261219-reports-old/uefi-ddrcut-fallback-20261101.md` §6-A/§6-D、`PITFALLS #487` |
```

**不建议放进 PROGRESS 的**（属于台账/内部口径）：`TASKS` §0 的完成度、`/34` 分母、`PITFALLS` 编号本身、`check-doctor` FAIL/WARN 计数、`vk182-camssv3` 等中间镜像号。

---

## §6 编辑清单 E：`reports/` 孤儿

### 6.1 扫描（10-31 / 11-01 / 11-02 新增 69 篇，逐篇反向引用）

```bash
cd /home/xuqianhui/y700-elden
for f in $(ls -1 reports/*.md | grep -E '20261031|2026110(1|2)'); do b=$(basename "$f")
  n=$(grep -rl --include='*.md' -F "$b" . 2>/dev/null | grep -v "^./reports/$b$" | wc -l)
  [ "$n" -eq 0 ] && echo "ORPHAN $b"; done            # → 无输出
```

**结论：孤儿 = 0**（与 `scripts/check-doctor.sh` §8「reports/ 无孤儿报告（每篇都被至少一处引用）」一致）。

### 6.2 但 5 篇只有「单链、且链在整理件里」（建议补挂到 SSOT）

| 报告 | 唯一入链 | 建议补挂位置 |
|---|---|---|
| `archive/20261219-reports-old/research-horizontal-sm8750-20261101.md` | 仅 `archive/20261219-reports-old/lanes-consolidated-20261101.md` | `TASKS` §5 「2026-11-01 四 lane 收口」块末补一行指针（§4 N1 UEFI 行亦可） |
| `archive/20261219-reports-old/research-vertical-y700-lineage-20261101.md` | 同上 | `TASKS` §7 M3/M4 行（「上游化改『基于 v2 的增量』」这条结论就来自它） |
| `archive/20261219-reports-old/uefi-combined-boot-plan-20261101.md` | 仅 `TASKS/sessions/2026-11-02-UEFI四臂判别与收尾.md` | `TASKS` §1 `G1-29` 行尾（lane B 中止 + `~/ext-repos/sunuefi` 已迁） |
| `archive/20261219-reports-old/tablet-dev-env-20261030.md` | 仅 `TASKS/sessions/2026-10-30-平板开发环境落地.md` | `RESOURCES/README.md` §1/§3（平板夜间通道资产） |
| `archive/20261219-reports-old/doc-mail-audit-20261101.md` / `asset-inventory-20261101.md` | 整理件 + 并行任务的 `doc-slim` | 已被 `archive/20261219-reports-old/doc-slim-20261102.md` 引用，**不建议再挂**，避免与并行产物重复 |

### 6.3 与并行产物的分工（避免重复套用）

`archive/20261219-reports-old/doc-slim-20261102.md`（11:38 落盘，**另一会话产物**）已覆盖 5 条 P0，其中与「入口文档过期正文」重叠的有：
`DEVICE:35` 两条「当前状态，唯一权威」、`DEVICE:286` GPT 容量数字、`README:16-18/81` Q28 口径、`INDEX:144` G1-29 归入「勿重推」。
⇒ **本清单不再列这 4 处**，父会话按 `doc-slim` 的报告套用即可；本清单只补它未覆盖的 7 条（§0 计数、在机指针、轮次）。

---

## §7 只读门禁与统计（原文摘录）

```bash
scripts/check-doctor.sh            # 2026-11-02 12:0x
```
```
[warn] registry 前的历史镜像无 manifest（历史留白，见审计档案）：vk183-fastrpc
[warn] 账本已登记的例外（理由见 vk-ledger-known-issues.tsv）：dtbo1(uts_dup14) … m3v5-daily(uts_dup12)
[warn] 无版本号构建拷贝 1 个（build-boot.sh 默认产物，不拦构建；收口时改名或删）：boot-elden.img
== 汇总: FAIL=0  WARN=3 ==
```

```bash
scripts/gen-history.sh --stats
```
```
总提交数 = 909    当前 HEAD = 996ae48
覆盖区间 = 2026-10-03 → 2026-11-02（31 个自然日）   平均每日 = 29.3 条   峰值日 = 2026-10-12（74 条）
2026-10-30 31 / 2026-10-31 37 / 2026-11-01 18 / 2026-11-02 5
--- type top10 --- docs 242 / q 47 / chore 46 / feat 40 / fix 31 / test 28 / upstream 23 / history 17 / uefi 13 / kexec 12；type 种数 = 87
```

两个脚本均**未写文件**（`gen-history.sh --stats` 在 `scripts/gen-history.sh:19-33` 直接 `exit 0`；`check-doctor.sh` 仅打印）。未跑 `gen-history.sh`（无参）与任何带 `--write` 的生成器，未 `git add/commit`。

---

## §8 复现命令汇总（本文件所有数字）

```bash
cd /home/xuqianhui/y700-elden && git rev-parse --show-toplevel      # /home/xuqianhui/y700-elden
sed -n '/^## 1. G1/,/^## 2. G2/p' TASKS/README.md | grep -Ec '^\| ?\*{0,2}G1-'     # 27
sed -n '/^## 2. G2/,/^## 3\./p' TASKS/README.md | grep -Ec '^\| ?\*{0,2}C[0-9]+'   # 12
grep -n 'G1-12' TASKS/README.md | head -1                             # :32 合并行 ✅ G1-12…21
grep -n '109a2bce\|唯一权威' DEVICE/README.md                          # :27 首条（正确）；:35 重复权威（doc-slim 已覆盖）
grep -n '最新一轮\|78a2beb1' INDEX.md                                  # :127 过期；:124 历史（不改）
grep -n '零写盘除' TASKS/README.md                                     # :418 两轮 → 三轮
grep -c 'fb55997c' DEVICE/README.md                                    # 3
ls -l --time-style=+%m-%d_%H:%M reports/*20261102* TASKS/sessions/*2026-11-02*
```

> 自检：本文件是本会话唯一新增的 `reports/` 文件；`TASKS/sessions/2026-11-02-进度整理.md` 为同一会话的会话记录（按 `INDEX.md` §2 纪律新增，未改任何既有文件）。
