# M11 pstore `state=handled-elsewhere` 定因（probe，2026-11-30T14:1xZ 现查）

**范围**：只读取证。未改 `TASKS/`、未 commit、未发任何邮件/评论、未碰设备。
**取证时点**：`date -u` = `2026年 11月 30日 星期一 14:17:13 UTC`（CST 2026-11-30 22:17）。
**对象**：patchwork series `1212262`（project 92 = `linux-arm-msm`），两枚 patch `14986696`（1/2）、`14986697`（2/2），cover `14171540`，MID `<20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn>`。

---

## ① 数字结论（先给数）

| 项 | 读数 |
|---|---|
| 两枚 patch `state` | `handled-elsewhere` / `handled-elsewhere` |
| `delegate` / `commit_ref` / `tags` | `null` / `null` / `{}`（两枚同） |
| `check` | `pending`（两枚；即 sashiko/CI 也未出结果） |
| patch 级 comments | `[]` / `[]`（**0 条**） |
| cover 级 comments | **1 条 = 我方 11-25 ping**（`2026-11-25T09:07:09`，MID `<179559762994.96050.5409562801088468974@mail.ustc.edu.cn>`） |
| 状态变更事件 | **2026-11-16T15:35:50.717340Z**（1/2）、**2026-11-16T15:35:51.647588Z**（2/2），`new → handled-elsewhere`，actor = `bamse` = **Bjorn Andersson `<bjorn.andersson@linaro.org>`**（linux-arm-msm 维护者） |
| 同批扫过的邻居件 | ≥6 枚，时刻连续 **15:35:23.539 → 15:35:51.648Z**（详见证据表 E4） |
| lore 线程封数 | **4 封**，**4/4 = 我方**（3 封 post + 1 封 ping），**外部回信 0** |
| `fs/pstore/ram.c` 三路内容级 | torvalds master、linux-next、kees `for-next/pstore` **md5 全同** `9c0c198dcc263d882cbc0bd64326fed3`（26504 B），`initrd`/`overlap` 命中 **0/0** |
| 全站竞争件 | arm-msm `q=initrd` 12 命中，**2026 年只有我方两枚**；各 pstore 相关 project 无第二份同题补丁 |
| 静默 | v1 → 今 ≈ **14 天**；ping（11-25T09:07Z）→ 今 ≈ **5.5 天**，线程仍 4 封 |

**一句话**：`handled-elsewhere` 不是"上游收了/被别人取代"，而是 **linux-arm-msm 维护者 Bjorn Andersson 在 2026-11-16T15:35:5xZ 一次"错树分诊"手工批量置位**（同批还扫了 dmaengine、net/wwan 等明显不属于 msm 的件）；三路内容级均无落点 ⇒ **上游实质进度 = 0，仍处"没人评审"**。

---

## ② 证据表（源 / 命令 / 原始读数）

> 全部命令均套 `timeout -k 5 90`，curl **默认 UA**（避 lore Anubis），未用浏览器 UA。

### E1 — patchwork：逐枚 patch 全字段
```bash
for id in 14986696 14986697; do curl -s "https://patchwork.kernel.org/api/1.2/patches/$id/"; done
```
读数（两枚一致，除 id/name/hash/msgid）：
```
id=14986696 name="[1/2] init: initrd: add initrd_phys_range()"   date=2026-11-16T04:00:48
id=14986697 name="[2/2] pstore/ram: skip zones overlapping the initrd" date=2026-11-16T04:00:49
state="handled-elsewhere"  delegate=null  commit_ref=null  tags={}  check="pending"
archived=false  related=[]  hash=f7140d56… / c5eef69a…
series=[{"id":1212262,"version":1,"total":2}]   submitter=Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
```

### E2 — patchwork：comments 两枚 + cover 一枚
```bash
curl -s "https://patchwork.kernel.org/api/1.2/patches/14986696/comments/"   # -> []
curl -s "https://patchwork.kernel.org/api/1.2/patches/14986697/comments/"   # -> []
curl -s "https://patchwork.kernel.org/api/1.2/covers/14171540/comments/"    # -> 1 条（我方 ping）
```
cover comment 唯一一条：
```
id=26484140 msgid=<179559762994.96050.5409562801088468974@mail.ustc.edu.cn>
date=2026-11-25T09:07:09 subject="Re: [PATCH 0/2] pstore/ram: …"
```
⇒ 与台账 M11 行记录的 ping MID **逐字一致**。

### E3 — ★状态变更事件（前一轮判为"不可取证"，本轮已取到）
`patchwork` 的 `/api/1.2/events/` **支持 `?patch=` 过滤**（D10 q 轮结论"patchwork 不暴露 state 变更事件/时刻"**作废**）。
```bash
curl -s "https://patchwork.kernel.org/api/1.2/events/?patch=14986696"
curl -s "https://patchwork.kernel.org/api/1.2/events/?patch=14986697"
```
原始读数（节选）：
```json
{"id":28179904,"category":"patch-state-changed","date":"2026-11-16T15:35:51.647588",
 "actor":{"id":33421,"username":"bamse","first_name":"Bjorn","last_name":"Andersson",
          "email":"bjorn.andersson@linaro.org"},
 "payload":{"patch":{"id":14986697,"name":"[2/2] pstore/ram: skip zones overlapping the initrd"},
            "previous_state":"new","current_state":"handled-elsewhere"}}
```
1/2 同型：`id=28179901`、`date=2026-11-16T15:35:50.717340`、`previous_state=new`、`current_state=handled-elsewhere`、actor 同。
两枚 patch 的其余事件只有 `patch-created` / `patch-completed`（2026-11-16T04:06:32），**无 delegate、无 comment、无 commit_ref 事件**。

### E4 — 同批"错树分诊"邻居件（判"批量/手工扫件"而非"针对本件的语义判定"）
```bash
for id in 14985235 14985236 14985237 14985349 14985350 14985351; do \
  curl -s "https://patchwork.kernel.org/api/1.2/events/?patch=$id"; done
```
| 时刻 (UTC 2026-11-16) | patch | 主题（明显不属 msm 树） |
|---|---|---|
| 15:35:23.539 | 14985235 | `[net,v6,3/3] net: wwan: qcom_bam_dmux: …` |
| 15:35:41.967 | 14985350 | `[2/3] dmaengine: Add support for immediate commands …` |
| 15:35:42.579 | 14985237 | `[net,v6,1/3] dmaengine: qcom: bam_dma: …` |
| 15:35:44.400 | 14985236 | `[net,v6,2/3] net: wwan: qcom_bam_dmux: …` |
| 15:35:46.797 | 14985351 | `[1/3] doc: dmaengine: client-api: …` |
| **15:35:50.717** | **14986696** | **我方 1/2 `init: initrd: add initrd_phys_range()`** |
| **15:35:51.648** | **14986697** | **我方 2/2 `pstore/ram: skip zones overlapping the initrd`** |
| 15:35:51.027 | 14985349 | `[3/3] dmaengine: bam_dma: Add support for immediate commands` |

全部 `actor=bamse`、全部 `new → handled-elsewhere`、时间跨度 **28 s**。
反证（非全自动）：同窗口投递的 `14986744`（`dt-bindings: clock: qcom: add Shikra…`，Taniya Das）与 `14986953`（`ASoC: wcd937x: …`，Chen Liu）事件只有 created/completed，**state 仍 `new`** ⇒ 是**逐件手工扫**，不是按时间自动置位、也不是重复检测（重复检测的自动态是 `superseded`）。
[support: **direct evidence**（API 原始字段）｜confidence: **high**]

### E5 — lore：线程封数与外部回信
```bash
curl -s "https://lore.kernel.org/all/20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz" -o cover.mbox.gz
zcat cover.mbox.gz | grep -c '^From '    # -> 4
```
逐封（按头部时间排序）：

| # | Date | From | Subject | Message-ID |
|---|---|---|---|---|
| 1 | Mon, 16 Nov 2026 12:00:47 +0800 | Qianhui Xu | `[PATCH 0/2] pstore/ram: refuse zones overlapping the initrd` | `…-1-…` |
| 2 | Mon, 16 Nov 2026 12:00:48 +0800 | Qianhui Xu | `[PATCH 1/2] init: initrd: add initrd_phys_range()` | `…-2-…` |
| 3 | Mon, 16 Nov 2026 12:00:49 +0800 | Qianhui Xu | `[PATCH 2/2] pstore/ram: skip zones overlapping the initrd` | `…-3-…` |
| 4 | Wed, 25 Nov 2026 17:07:09 +0800 | Qianhui Xu | `Re: [PATCH 0/2] …`（我方 ping） | `<179559762994.96050.…>` |

第 4 封头：`In-Reply-To: <20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn>`，`To: Kees Cook <kees@kernel.org>` ⇒ **ping 线程正确、且全过程 Kees / linux-pstore 零回信**。
[support: direct evidence｜confidence: high]

### E6 — 内容级三路（torvalds / linux-next / kees pstore 分支）
```bash
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/fs/pstore/ram.c" -o ram_torvalds.c
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/fs/pstore/ram.c"   -o ram_next.c
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/kees/linux.git/plain/fs/pstore/ram.c?h=for-next/pstore" -o ram_kees.c
md5sum ram_torvalds.c ram_next.c ram_kees.c
grep -c -i -E 'initrd|overlap' ram_*.c
git ls-remote --heads https://git.kernel.org/pub/scm/linux/kernel/git/kees/linux.git | grep pstore
```
读数：
```
9c0c198dcc263d882cbc0bd64326fed3  ram_torvalds.c   (26504 B)
9c0c198dcc263d882cbc0bd64326fed3  ram_next.c       (26504 B)
9c0c198dcc263d882cbc0bd64326fed3  ram_kees.c       (26504 B)
initrd/overlap 命中：0 / 0 / 0
refs/heads/for-next/pstore = 7c756181175d50200be487affa905e973f6cbaf5   （kees 树唯一 pstore 分支）
```
三个树**逐字节同文件** ⇒ 我方补丁在**任何**公开树里都不存在（既没按原形态，也没按变形态落树）。
辅证（细化"没人动过 ram.c"）：
```bash
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/log/fs/pstore/ram.c"
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/kees/linux.git/log/?h=for-next/pstore"
```
- torvalds `fs/pstore/ram.c` 最近三条：`2026-09-21 pstore: don't leave an ERR_PTR in the ramoops zone pointer`（Andrea Parri）、`2026-03-31 pstore/ramoops: Fix ECC parameter help text`、`2026-02-21 …`。
- kees `for-next/pstore` 顶端三条 pstore 提交全在 **2026-09-21**（`pstore-v7.4-rc1` tag 同点）⇒ **该分支自 9-21 起未再动过**，我方 11-16 的件未进。
[support: direct evidence｜confidence: high]

### E7 — patchwork 全站/分项目：有没有"另一份取代我们的补丁"
```bash
curl -s "https://patchwork.kernel.org/api/1.2/patches/?project=92&q=initrd&per_page=50"
curl -s "https://patchwork.kernel.org/api/1.2/patches/?project=335&q=ramoops&per_page=25"   # 335 = linux-hardening
curl -s "https://patchwork.kernel.org/api/1.2/patches/?project=365&q=ramoops&per_page=25"   # 365 = linux-mm
curl -s "https://patchwork.kernel.org/api/1.2/patches/?project=429&q=ramoops&per_page=25"   # 429 = devicetree
curl -s "https://patchwork.kernel.org/api/1.2/patches/?project=333&q=ramoops"               # 333 = security-module
```
读数：
- `project=92 q=initrd` → 12 命中，2026 年**只有我方两枚**（其余为 2014/2016 的 arm initrd 对齐 RFC、msm8992 defconfig）。
- `project=335 q=ramoops` → 2023 年 Mukesh Ojha 的一串 `pstore/ram: Rework logic for detecting ramoops`（多条 `handled-elsewhere`/`superseded`，早于本件 3 年），**无 2026 竞争件**。
- `project=429 q=ramoops` → 仅 `2026-11-13 dt-bindings: reserved-memory: ramoops: Update Kees's email`（Kees Cook，`accepted`）—— 只是改邮箱，**不是本问题的修复**；但它顺带确证 **Kees 仍是 ramoops/pstore 的 binding 维护者**。
- `project=365`/`333` → 命中的是 2024 年 Steven Rostedt `ramoops.mem_name=` 旧系列。
- 额外：我方 series **只存在于 project 92**（在 335/62/429 用 `q=initrd+overlap` 查均 0 命中）⇒ 该 series 只被 arm-msm 的队列收录，未进 pstore/linux-hardening 队列。
[support: direct evidence（命中集）+ 缺失（全站关键词搜索不可用，见 §5）｜confidence: medium-high]

### E8 — 有没有"内核里已经天然挡住"的机制（判断"handled elsewhere"是否指别处已修）
```bash
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/drivers/of/of_reserved_mem.c" | grep -n -i initrd
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/drivers/of/fdt.c"          | grep -n -i initrd
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/init/initramfs.c"        | grep -n "reserve_initrd_mem\|memblock_reserve"
```
读数：
- `of_reserved_mem.c`：**`initrd` 0 命中** ⇒ reserved-memory（含 ramoops 节点）注册时**不做**与 initrd 的重叠检查；`ram.c` 也无（E6）。
- `drivers/of/fdt.c`：initrd 仅在早期解出 `linux,initrd-start/end` 并记录（`early_init_dt_check_for_initrd` @806、`__early_init_dt_declare_initrd` @786），**不含重叠拒绝**。
- `init/initramfs.c`：**已有** `void __init reserve_initrd_mem(void)`（@619），内部 `memblock_reserve(start, size)`（@651）。
  ⇒ 事实层面：initrd 在 memblock 里**已被 reserved**；也就是说"pstore 侧查 memblock 重叠"这条更小的修法在原理上可行。
  （此句是**推断/设计提示**，不是任何维护者的意见。）
[support: direct evidence（grep 读数）+ interpretation（"更小修法可行"）｜confidence: high（事实）/ medium（设计判断）]

---

## ③ 三选一

> 判据：A = 被他人另一份补丁取代；B = 维护者直接取件但形态不同；C = 无法定因。

**结论：C（且明确排除 A、B）。**

- **不是 A**：全站/分项目检索（E7）在 2026 年**没有**第二份处理 initrd↔ramoops 重叠的补丁；`related=[]`；`handled-elsewhere` 的 actor 是 arm-msm 维护者而非 pstore 维护者，且**同一批 28 s 内**他还把 `net/wwan`、`dmaengine` 等明显不属 msm 的件标成同一状态（E4）⇒ 该状态是**"不是我这棵树的活"**的分诊标签，与"被取代"无关。
- **不是 B**：torvalds master / linux-next / kees `for-next/pstore` 的 `fs/pstore/ram.c` **三份 md5 全同、`initrd`/`overlap` 0 命中**，kees 的 pstore 分支自 2026-09-21 未再提交（E6）；`commit_ref=null`、无 `accepted`/`mainlined` 事件（E3）⇒ 没有任何落点提交，也没有"变形态取件"。
- **为什么仍记 C 而不是"已定因"**：我们能定死的是**`state` 的来历**（谁、何时、为什么批量置位，证据 E3/E4，置信 high）；**不能**定死的是"Kees/linux-pstore 是否私下处理过本件"——公开面 100% 沉默（0 评论、0 回信、0 落点），这属于**不可证伪的盲区**，与 `TASKS/UPSTREAM.md` 开篇"维护者直接取件合入而不回信是盲区"同一条限定。

**置信度**：`state 来历` = **high**（逐字 API 事件）；`上游实质进度 = 0` = **high**（三树同 md5）；`"handled-elsewhere 在本项目里的实际语义 = 错树分诊"` = **medium-high**（由 E4 行为模式归纳，patchwork 官方 state 语义文档本轮未取到，见 §5）。

---

## ④ 建议动作

1. **不重投 v2**（本轮明确不建议）。理由：全部反馈面为空（0 评论/0 回信/0 CI），**没有任何内容级意见可应答**；v2 若只是换封皮重发，在没有新信息的情况下是纯噪声，且会让"14 天静默"变成"3 次投递无回应"。
2. **不再补第二次 ping**（11-25 那封仍在 5.5 天静默期内，且已在同线程正确归档 E5）。若要再有动作，等 v1 满 ~4 周（≈2026-12-14）后再评估一次。
3. **台账口径（建议，本轮不改 `TASKS/`）**：M11 行的 `state` 一栏不要再写"状态待查/矛盾"，改写为
   「`handled-elsewhere` = **linux-arm-msm 维护者 Bjorn Andersson 2026-11-16T15:35:50/51Z 错树分诊批量置位**（同批 28 s 内扫了 net/wwan、dmaengine 等非 msm 件），**非上游处置**；三树 `fs/pstore/ram.c` md5 全同、0 命中 ⇒ 上游进度 0」。
   同时把"patchwork 不暴露 state 变更事件"这条旧判据**删掉/更正**——`/api/1.2/events/?patch=<id>` 可用（E3）。
4. **若将来确有理由出 v2**（两条都是**设计推断**，非上游意见，仅备料参考）：① 1/2 引入全局 helper `initrd_phys_range()` 的成本偏高，而主线 `init/initramfs.c` 已有 `reserve_initrd_mem()` → `memblock_reserve()`，改成"ramoops 侧查 memblock 重叠"可去掉跨子系统新 API；② 本 series 被 arm-msm 队列收录（project 92），pstore 维护者未必从该队列取件，重投时应确保落进 Kees 实际看的列表（如显式带上 `linux-hardening`/`linux-pstore`），并只投一次。

---

## ⑤ 诚实缺口

1. **lore 关键词搜索在本机不可用**：`https://lore.kernel.org/all/?q=…`、`/linux-pstore/?q=…` 一律 **403**（nginx，默认 UA 也是 403；非 Anubis 挑战页，是本机出口/端点被拒）。因此"是否有第三方在**别的线程**里讨论同一问题（未用 In-Reply-To）"只能用 patchwork 分项目 `q=` 近似，**不能**声称穷尽。lore 的 `/all/<mid>/t.mbox.gz` 与 `/r/<mid>` 正常。
2. **patchwork 事件的 `patch-state-changed` 不带自由文本理由**：只有 `previous_state`/`current_state`/actor/时间，`delegate`、`comment` 均无 ⇒ "为什么置成 handled-elsewhere"是**行为模式归纳**，不是维护者明言。
3. **官方 state 语义文档未取到**：`patchwork.readthedocs.io` 的 overview/configuration 两页抓下来不含 "handled elsewhere" 字样，patchwork 源码 raw URL 404 ⇒ §③ 的语义判断无文档背书，属 medium-high 而非 high。
4. **盲区不可证伪**：无法排除 Kees 在**私有分支**里做了本件的工作（公开面只有 `for-next/pstore` 一个 pstore 分支，见 E6，但"没公开的分支"原理上不可查）。
5. **`check=pending` 两枚**：本轮未深挖 sashiko/CI 为何一直 pending（可能只是没触发），若后续要靠 CI 结论判断，需要单独一轮。
6. 未复核 patchwork 之外的镜像（如 `lore.kernel.org/linux-pstore` 单独列表的 mbox 视图）；线程 mbox（`/all/…/t.mbox.gz`）已是跨列表合并视图，缺漏概率低但非零。

---

## 附：本轮命令清单（可复现）

```bash
date -u
curl -s "https://patchwork.kernel.org/api/1.2/series/1212262/"
for id in 14986696 14986697; do curl -s "https://patchwork.kernel.org/api/1.2/patches/$id/"; done
for id in 14986696 14986697; do curl -s "https://patchwork.kernel.org/api/1.2/patches/$id/comments/"; done
curl -s "https://patchwork.kernel.org/api/1.2/covers/14171540/comments/"
for id in 14986696 14986697; do curl -s "https://patchwork.kernel.org/api/1.2/events/?patch=$id"; done
for id in 14985235 14985236 14985237 14985349 14985350 14985351 14986744 14986953; do \
  curl -s "https://patchwork.kernel.org/api/1.2/events/?patch=$id"; done
curl -s "https://lore.kernel.org/all/20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz" | zcat | grep -c '^From '
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/fs/pstore/ram.c"      -o ram_torvalds.c
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/fs/pstore/ram.c"    -o ram_next.c
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/kees/linux.git/plain/fs/pstore/ram.c?h=for-next/pstore" -o ram_kees.c
md5sum ram_torvalds.c ram_next.c ram_kees.c ; grep -c -i -E 'initrd|overlap' ram_*.c
git ls-remote --heads https://git.kernel.org/pub/scm/linux/kernel/git/kees/linux.git | grep pstore
curl -s "https://patchwork.kernel.org/api/1.2/patches/?project=92&q=initrd&per_page=50"
curl -s "https://patchwork.kernel.org/api/1.2/patches/?project=335&q=ramoops&per_page=25"   # 亦 333/365/379/423/429/1
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/init/initramfs.c" | grep -n "reserve_initrd_mem\|memblock_reserve"
```

收尾: 只读取证完成；未改 `TASKS/`、未 commit、未发信、未碰设备；本报告落 `archive/20261219-reports-old/m11-pstore-state-probe-20261201.md`（另存子代理产物路径），工作树未新增其它文件。
