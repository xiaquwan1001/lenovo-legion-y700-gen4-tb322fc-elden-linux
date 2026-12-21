# 上游化 M 系列「未结项」清点 + 本周动作（2026-12-12，只读）

> 现查时刻：**2026-12-12T04:1xZ / 12:1xCST**。本文件**只读**：未发信、未用 send-email、未改订阅、
> 未改 `TASKS/**`、未改 `out/mail-*/CALENDAR.tsv`、未推 patchwork state、未碰设备。唯一的写面 = 本文件。
> 真源优先级：`TASKS/UPSTREAM.md` §7 行内文（权威）＞ `archive/2026-12-21-old-reports/upstream-status-20261205.md`（一页基线，已过期处逐条标）
> ＞ `out/mail-20261209/CALENDAR.tsv`（发信日历，只增不改）＞ `.pi/pending/ledger.jsonl`（B 号待办）。
> 阶段词表严格用 §7 的 7 态：`缺口`/`备料`/`门禁`/`在飞`/`等回复(ping 到期日)`/`合入✅`/`撤回❌`。

## §0 一页数字（全部现查，未估算）

| 项 | 读数 | 依据 |
|---|---|---|
| §7 M 表行数 | **16 行**（`TASKS/UPSTREAM.md:64-79`） | 逐行核对 |
| 终态行 | **9 行**：已裁 5（M1/M3-6/M5/M7/M12）＋合入✅ 2（M6/M10）＋撤回❌ 2（M9/M9-收口） | 同上 |
| **未结项行** | **7 行**：M2、M3、M3-DTS（已合入但带下一版动作）、M4、M4-a′、M8、M11 | 同上 |
| 表外但共用日位的在飞对象 | 4 个：`wcn7861-bt v5`（B17）、`r80-q6apm`（§7:80）、`N4`（§7:126）、**`drm-panel-failed-state v3`（不在册，见 §6-R1）** | §1 附表 |
| 到期 ≤ **2026-12-26** 的必动动作 | **10 个发送日 / 10 件** ＋ 1 个非发送动作（M11 12-14 复审） | §2 |
| 与 aw88461 v2（12-20）**已解**的日位冲突 | 1（M8 → 12-23，H46 方案 A 已落盘） | `TASKS/HUMAN.md:80`、`CALENDAR.tsv:70-75` |
| 与 aw88461 v2（12-20）**未解**的规则级冲突 | **1**：H16「任一红顺延一天」会在 12-19/12-18 红时直接压到 12-20 ⇒ 需改成「顺延到下一个空日」 | `CALENDAR.tsv:58`、§2.3 |
| **卡人**项（需用户一句话才动） | **4**：12-20 v2、12-21 v13、12-22 q6apm、12-23 M8 | §5 |
| **卡设备**项 | **0**（本周无一项需要上机/上设备；v2 的上机回归已于 12-12 完成） | `patches/upstream/aw88461-v2-20261220/README.md:45`（G11） |
| 现查到的**新外部人类回复**（12-11 之后） | **0 条**（lore mbox 逐线程核 + 收件箱 12-12 现扫） | §3 |
| `不可读` 面 | 1（GitHub REST API 限流 403；已用 `gh` CLI 取到同读数，见 §3-N4） | §3 |

## §1 未结项总表（M 表 7 行，逐行给依据行号）

| 对象 | 阶段（7 态） | 最新代次/日期 | 下一动作 | 到期日 | 卡人 / 卡设备 | 依据文件:行 |
|---|---|---|---|---|---|---|
| **M2** A2 battmgr v3（P3/U6 已闭） | **等回复(ping 到期日)** | A2 v3 **2026-11-29T09:19Z**（`15033864`）；P3 取件 `85ed774d`（12-06）；U6 12-04 已撤回 | 只发第二封 ping（**不重投、不 rebase**）；当日三闸现跑 | **2026-12-19**（ping-01） | 否 / 否（H16 已放行） | `TASKS/UPSTREAM.md:65`、`CALENDAR.tsv:5`、`reports/m-series-pickup-sweep-20261212.md:15` |
| **M3** dwc3 v17（3+cover） | **在飞** | v17 **2026-11-30T09:26+0800**（4 封）；末条 = sashiko bot `11-30T01:35Z` | 发 ping-04（先过三道核对）；不重投 | **2026-12-16**（ping-04） | 否 / 否（H16 已放行） | `TASKS/UPSTREAM.md:66`、`CALENDAR.tsv:10`、`reports/m-series-pickup-sweep-20261212.md:16` |
| **M3-DTS** elden 板 DTS | **合入✅**（带下一版动作） | 板 DTS+binding 已在 `qcom-arm64-for-7.5-2`（内容级，12-11 复核）；**v13 件 12-09 成件** | 12-21 现跑频门 + `send-approval --request` → 实发 v13（**N3 `&iris` 同一枚**，合并投） | **2026-12-21** | **是**（`--approve` 需用户）/ 否 | `TASKS/UPSTREAM.md:67`、`TASKS/UPSTREAM.md:125`、`CALENDAR.tsv:46` |
| **M4** aw86927(G-E2) + camss(M4-c) | **等回复(ping 到期日)** | aw86927 v5 **2026-12-08T00:39Z**（7/7 250，末条 sashiko `00:59Z`）；camss v2 `168139` 末条 = **我方 12-03T14:37Z** | camss：发 ping-03；aw86927：**无 ping**（B12 已撤），欠的是 v6（r72 的 6 条 true-open） | camss **2026-12-14**；aw86927 **未排期** | 否 / 否 | `TASKS/UPSTREAM.md:69`、`TASKS/UPSTREAM.md:122`、`CALENDAR.tsv:8` |
| **M4-a′** aw88461 v2（cover+11） | **备料**（件齐、门绿，等发日） | v2 **2026-12-12 成件**（12 门 G1–G11 绿，含上机播放回归）；上一批 10 枚 `2026-12-11T03:58:26Z` 实发 | 12-20 当日三闸现跑 → `--request` → 用户一句「可以发」→ `SEND.sh --yes` | **2026-12-20**（独占日） | **是**（approve）/ 否 | `TASKS/UPSTREAM.md:70`、`patches/upstream/aw88461-v2-20261220/README.md:31-45`、`reports/aw88461-marco-review-r82-20261212.md:123` |
| **M8** mdss reset 形状（v7） | **备料**（v5 线程在飞） | v6 实投 `2026-12-02T09:09Z`；**Konrad 两封评审 `12-11T10:35:15Z`/`10:35:56Z`** ⇒ 我方回信 `12-11T11:32:27Z`；v7 件 4 枚成件 | 12-23 当日 `gate.sh` + `send-preflight` + `--request` → `SEND.sh --yes` | **2026-12-23**（H46 裁定） | **是**（approve）/ 否 | `TASKS/UPSTREAM.md:74`、`patches/upstream/m8-mdss-v6-20261220/README.md:1-9`、`reports/m8-reply-r79-20261211.md:1-30` |
| **M11** pstore/ram initrd 重叠 | **等回复(ping 到期日)** | v1 `2026-11-16T04:00:49Z` + ping `2026-11-25T09:07Z`；**全线程 4 封全是我方，零回复** | ① 12-14 本地复审 v1（满 4 周）② 12-17 发**末封** ping-08（`linux-fsdevel` 已 confirmed） | 复审 **2026-12-14**；ping **2026-12-17** | 否 / 否 | `TASKS/UPSTREAM.md:77`、`CALENDAR.tsv:11`、`reports/m-series-pickup-sweep-20261212.md:17` |

### §1 附表：不在 M 表但占本周日位 / 不在册的对象

| 对象 | 阶段 | 最新 | 下一动作 | 到期日 | 卡人 | 依据 |
|---|---|---|---|---|---|---|
| **wcn7861-bt v5** | 备料（已三授权） | 备料 12-08；v4 12-07 实投（Krzysztof 12-09「Same comments」已答） | 12-15 当日门禁 → 实发 | **2026-12-15** | 否（拍定+授权已完成） | `.pi/pending/ledger.jsonl:41`（B17）、`CALENDAR.tsv:21`、`TASKS/UPSTREAM.md:169-182` |
| **r80-q6apm 单枚** | 备料（预检 G8 当日重跑） | 件 12-11（1 patch 15+/4−） | 12-22 当日六步 | **2026-12-22** | **是**（H44「可以发」） | `TASKS/UPSTREAM.md:80`、`CALENDAR.tsv:59`、`TASKS/HUMAN.md:58` |
| **N4** audioreach tplg PR #99 | 在飞（等评审） | **PR #99 OPEN，0 comment，`updated_at=2026-12-11T03:57:09Z`**（= 我方创建时刻） | 不 ping；有评论再改同分支 | 无 | 卡外部 | `TASKS/UPSTREAM.md:126`、`reports/audioreach-tplg-pr99-20261211.md:11` |
| **`drm/panel: skip enable after a failed prepare` v3** | **在飞（§7 未登记）** | `15052888` 2026-12-04T04:03Z；末条 = **我方 12-04T09:04:59Z** 答 sashiko | 等 dri-devel；§7 应补一行 | 无 | 卡外部 | patchwork `15052888`；件 `patches/upstream/drm-panel-failed-state-v6-20261204/` |

## §2 到期 ≤ 2026-12-26 的必动动作（按日排，含冲突标记）

### §2.1 逐日表（今天是 2026-12-12，本表 10 个发送日 + 1 个非发送动作）

| UTC 日 | 动作 | 件 / 稿 | 三个硬门 | 谁放行 | 冲突风险 |
|---|---|---|---|---|---|
| 12-14 | ping-03 camss（M4-c） | `out/mail-20261209/ping-03-camss-loic.txt` | `gate.sh` → `send-preflight` → 收件人/订阅 | H16 已放行 | 低（唯一键 linux-media/linux-arm-msm/linux-kernel） |
| **12-14** | **M11 复审 v1（不发信）** | `patches/upstream/pstore-ram-initrd-overlap-20261116/` | 只读判据 | 无需 | — |
| 12-15 | **wcn7861-bt v5** | `patches/upstream/wcn7861-bt-v5-20261208/SEND.sh` | 每日现跑（as-of 12-15 = 全 clear） | 已三授权 | 中：`--date` 预跑假红（时钟口径，见 §2.2） |
| 12-16 | ping-04 dwc3 v17（M3） | `ping-04-dwc3-v17.txt` | 同上 | H16 | 低 |
| 12-17 | ping-08 pstore（M11，末封） | `ping-08-pstore-v1-ping2.txt` | 同上 | H16+H13 | 低 |
| 12-18 | ping-07 coresight（非 M） | `ping-07-coresight.txt` | 同上 | H16 | 低（按 H17 不 Cc linaro 列表） |
| 12-19 | ping-01 A2 battmgr（M2） | `ping-01-a2-battmgr.txt` | 同上 | H16 | **高：若红 ⇒ 顺延会撞 12-20 v2** |
| **12-20** | **aw88461 v2（M4-a′）12 封** | `patches/upstream/aw88461-v2-20261220/` | 频门（`--series aw88461-followup-v2-20261220`）+ preflight + 132 RCPT | **用户 approve** | **独占日：任何别的件都不得入** |
| 12-21 | elden-dts v13 + N3 iris（M3-DTS） | `patches/upstream/elden-dts-v13-20261209/SEND.sh` | 当日频门（as-of clear）+ preflight | **用户 approve** | 中：与 12-20 相邻，若 v2 顺延到 12-21 即双撞 lkml+devicetree |
| 12-22 | q6apm 单枚 | `patches/upstream/r80-q6apm-check-20261211/SEND.sh` | 当日 G8 现跑 + preflight | **H44 一句话** | 中低：`linux-sound` 7 天窗口 = 1/2（12-20 计 1 次），不拦 |
| 12-23 | **M8 mdss v7（4 封）** | `patches/upstream/m8-mdss-v6-20261220/SEND.sh` | 当日现跑（as-of clear，9 键） | **用户 approve** | 独占日（H46 方案 A） |

### §2.2 现跑的频门读数（本文件唯一"网络+本地"混合读数，命令在 §7）

```
$ python3 scripts/send-rate.py --check --from-send-sh <件>/SEND.sh --date <日>
2026-12-20 aw88461-v2      rc=0  （linux-sound 窗口 1/2，其余 11 键 clear）
2026-12-21 elden-dts-v13   rc=0  （6 键 clear）
2026-12-23 m8-mdss         rc=0  （9 键 clear）
2026-12-15 wcn7861-bt-v5   rc=1  ← **假红**：间隔层/窗口层用真实 now，不看 --date

# 12-20 的**族名陷阱**（必须显式给 --series，否则静默换族）：
$ ... --from-send-sh …/aw88461-v2-20261220/SEND.sh --series aw88461-followup-v2-20261220 --date 2026-12-20
  family:aw88461-followup            PACE-BLOCKED   ← today(12-12) 离 12-11 只 1 天，**同为假红**
  （不给 --series 时族名剥成 `aw88461-v2` = 新族，族间隔层静默放过 ⇒ 看起来 rc=0，那是“没栅”不是“通过”）
$ python3 out/mail-r73/repro-pace-asof.py     # as-of 复算（12-11..12-21 逐日）
wcn7861-bt-v5  12-12 BLOCK(pace) | 12-13..12-21 全 OK
aw88461-series 12-13 BLOCK(family-gap) | 12-14..12-21 全 OK
5 封 ping / elden-dts-v13 12-12 起逐日 OK
```
⇒ **结论**：12-15 与 12-20 的“当日可发性”成立；两者今天的 rc=1 都属**已登记的时钟口径坑**
（`TASKS/UPSTREAM.md` §7 头 12-11 条、`patches/upstream/aw88461-v2-20261220/PLAN.md:26-30`），
**不是新阻塞**。但 12-20 那道**必须带 `--series aw88461-followup-v2-20261220`**，否则枪无栅。

### §2.3 与 aw88461 v2（12-20）抢日位的冲突 —— 逐条

1. **已解**：M8 mdss v6 原也排 12-20（两件同命中 `devicetree@vger` + `linux-kernel@vger`）。用户 12-12
   裁 **H46 方案 A** ⇒ v2 留 12-20、**M8 → 12-23**（`TASKS/HUMAN.md:80`、`CALENDAR.tsv:70-75`、
   `TASKS/UPSTREAM.md:74`）。两件各自独占，12-23 无别的已排件。
2. **未解（规则级，真风险）**：`CALENDAR.tsv:58` 的 H16 放行写「每封当天闸门当场重跑、**任一红顺延一天**」。
   12-18 ping-07 红 ⇒ 落到 12-19 ⇒ 把 ping-01 又挤到 12-20；12-19 ping-01 红 ⇒ 直接落 12-20。
   **这两条都会踩坏 v2 的独占日**。⇒ 建议把顺延规则改成「**顺延到下一个空日，跳过 12-20 / 12-23**」
   （12-24、12-25 在 `CALENDAR.tsv` 里**无已排件**，但 `--date` 读数本轮未跑，发当日必须现算）。
3. **次风险**：v2 若 12-20 当日被拦（族间隔、或用户未批），顺延只能去 **12-24 之后** —— 12-21 v13、
   12-22 q6apm、12-23 M8 三日已占，且 v2 与 v13 都 Cc `devicetree@vger`+`lkml`，同日必互撞。
4. **非冲突但需知**：12-20 v2 与 12-22 q6apm 同属 `linux-sound` 目标列表 ⇒ 12-22 的 7 天窗口读数
   为 **1/2**（不拦，余 1 次）；12-20 之后到 12-27 之间不得再插第三个 `linux-sound` 系列件。

## §3 每个在飞对象现查一次（lore 线程 + patchwork + 维护者树取件）

> 检索口径：lore 一律取 `/<list>/<mid>/t.mbox.gz`（200 = 可读）；patchwork 一律 `api/1.2`
> （`patches/<id>/` + `patches/<id>/comments/`）；`patchwork.linuxtv.org/api/1.2` 对 camss；
> 维护者树取件用 `git.kernel.org .../plain/<path>?h=<branch> | grep -c <marker>`。
> **patchwork `state` 不作证据**（本轮几乎全部 arm-msm/devicetree 副本被批量标 `handled-elsewhere`
> ＝ 跨 project 自动标记，`PITFALLS #724`/`#814`）。

| 对象 | lore 线程读数 | patchwork 读数 | 取件/marker | 判定 |
|---|---|---|---|---|
| **M2** A2 battmgr | `linux-pm/20261129091917.1324744-1…/t.mbox.gz` 200，**20 封，末封 = 我方 11-29T17:19+0800** | `15033864` comments=**0**（arm-msm 与 linux-pm 两份副本均 0） | `sre/linux-power-supply for-next` `qcom_battmgr.c` grep `sm8750-pmic-glink` = **0** | **零回复**（静默 12.8 d），ping 仍必要 |
| **M3** dwc3 v17 | `linux-arm-msm/…189458-1…` 200，4 封全我方；`linux-usb/…189458-1…` 200，**5 封，末封 = sashiko `11-30T01:35:30Z`** | `15035416/17/18` comments=**0**（linux-usb 侧 `new`） | `gregkh/usb usb-next` `roles/class.c` grep `usb_role_switch_at_endpoint` = **0** | **无人类回复**（12 d），同 §7 定性（末条是机器人） |
| **M3-DTS** v13 | 12-06 delta 线程无新信（`15058937`） | delta `15058937` state=`new`、comments=0 | `qcom/linux for-next` 与 `arm64-for-7.5-2` 板 DTS 的 `vin12-supply` = **0**；`iris` = **0** | **delta 6 天未取件**；v13 的投递理由（上游无 `&iris`）**仍成立** |
| **M4** camss v2 | —（linuxtv） | linuxtv `168136` comments=0；`168139` comments=**2**，末条 = **我方 `2026-12-03T14:37:49`** | mainline/next 无 `camss-csid-980.c`（404，12-12 复跑同 `reports/m-series-pickup-sweep-20261212.md:19`） | 球在 **Loic**，ping-03 仍必要 |
| **M4** aw86927 v5 | `linux-input/20261208003938.641444-1…` 200，**10 封**：7 我方 + **sashiko ×3（`00:47:42Z`/`00:53:33Z`/`00:59:11Z`）** | `15065046..15065051` comments：仅 6/6 有 1 条（sashiko Medium：shutdown） | — | **无人类回复**（4 d）；不 ping，欠 v6 |
| **M4-a′** aw88461 | `linux-sound/20261211035836.2233433-1…` 200，**24 封**：11 我方 + 10 sashiko + Marco `12-11T12:31:49+0100` + **末封 = 我方 `12-12T08:37:13+0800`（=00:37:13Z）** | 01/10..10/10 comments 各 1–2 条，**最新 = `12-11T04:18:53Z`（sashiko）**；devicetree 侧 01/10 `needs-ack` | — | **Marco 之后零新信**；v2 无需回答新问题 |
| **M8** mdss v6 | `dri-devel/20261202090933.3989092-1…` 200，**9 封**：4 我方 + sashiko ×2 + **Konrad ×2（`12-11T11:35:15+0100`/`11:35:56+0100` = 10:35Z）** + **末封 = 我方 `19:32:27+0800`（=11:32:27Z）** | `15045572` c=2、`15045573` c=1（均 Konrad+我方），`15045574` c=0 | `msm-next` 未取（v7 未投） | **无新回复**；球在 Dmitry（INT2 叫法）+ 12-23 投 v7 |
| **M11** pstore | `linux-kernel/20261116040049.434247-1…` 200，**4 封全我方**，末封 = ping `11-25T17:07+0800` | `14986696/14986697` comments=**0** | next `initrd.h`/`fs/pstore/ram.c` grep `initrd_phys_range` = **0/0**（12-12 复跑） | **17 d 零回复**，ping-08 是末封 |
| **wcn7861-bt v5** | v4 线程末 = Krzysztof `12-09T08:04:03Z`「Same comments」，我方 12-10 已回 | `15060407`（devicetree）`changes-requested`、`15060414`（bluetooth）`new` | — | 无新回复；v5 12-15 照发 |
| **N4** PR #99 | — | **不可读（GitHub REST 403 限流）**；改用 `gh pr view` ⇒ `state=OPEN, comments=[], updatedAt=2026-12-11T03:57:09Z` | — | 零评审活动 |

## §4 我方欠的动作（每条给一句可执行命令 / 文件位置）

1. **12-14 ping-03（camss）** —— 先建信封再发（草稿不能直喂发信脚本）：
   `python3 out/mail-r76/build-envelope.py out/mail-20261209/ping-03-camss-loic.txt`；
   然后 `bash out/mail-20261209/gate.sh --refresh-guard` → `bash out/mail-20261209/gate.sh`（rc 必须 0）。
2. **12-14 M11 复审 v1（满 4 周）** —— 判据 = `patches/upstream/pstore-ram-initrd-overlap-20261116/README.md:36-52`
   的「门禁」表（含 `:46` 的真机 UEFI/GRUB 行）；产出写进下一轮报告，**不改台账**（本轮写面受限）。
3. **12-15 wcn7861-bt v5** —— 当日：`python3 scripts/send-rate.py --check --from-send-sh
   patches/upstream/wcn7861-bt-v5-20261208/SEND.sh`（频门从目录名剥出族 = `wcn7861-bt`，与 v2/v4 同族
   ⇒ 当日只许一版，正是想要的语义）→ `bash patches/upstream/wcn7861-bt-v5-20261208/SEND.sh --yes`。
4. **12-16/12-17/12-18/12-19 四封 ping** —— 同 1 的信封+gate 两件；每封当日重跑，**顺延规则按 §2.3-2 改**
   （跳过 12-20/12-23）；稿在 `out/mail-20261209/ping-0{4,8,7,1}-*.txt`。
5. **12-20 aw88461 v2** —— 唯一欠的是发信序列：
   `bash scripts/send-approval.sh --request --series aw88461-followup-v2-20261220`（呈摘要给用户）；
   批准后 `bash patches/upstream/aw88461-v2-20261220/SEND.sh --yes`。
   **不要再改件**：G1–G11 已全绿（`README.md:31-45`），r82 §4 那 8 条已全部落地（`README.md:27-29` 逐条对得上）。
6. **12-21 elden-dts v13** —— 当日 `bash scripts/send-preflight.sh --name elden-dts-v13-20261209`
   → `send-approval.sh --request` → `SEND.sh --yes`；判据 = `reports/elden-dts-v13-send-r68-20261209.md`。
   N3（`&iris`）已含在该枚，**不另立件**（`TASKS/UPSTREAM.md:125`）。
7. **12-22 q6apm** —— 差用户一句「可以发」（`TASKS/HUMAN.md:58` H44）；六步原文 =
   `reports/q6apm-send-prep-r81-20261211.md` §5。
8. **12-23 M8 v7** —— 当日 `bash out/mail-20261209/gate.sh` → `scripts/send-preflight.sh --name
   m8-mdss-v6-20261220 --base 24a19b953e2a3` → `--request` → `SEND.sh --yes`；
   3/3 的 msg-style RED 按既有口径 `--allow-verbose` 留痕（`README.md:33-35`）。
9. **M4 aw86927 v6（未排期）** —— 欠的是 6 条 true-open（`reports/aw86927-v5-bot-triage-r72-20261210.md`）；
   零外发、可自主开工，不占日位。
10. **aw88461 旧批的撤回口径**：上一批 10 枚**无需单独撤回信** —— v2 是同一线程族的新版本
    （`README.md:1-4`「完整重投，取代 12-11 那批」），Marco 已收到我方 12-12 的回信即等于预告。
11. **§6-R1 补台账**：`drm-panel-failed-state v3`（`15052888`，末条我方 12-04）**不在 §7 表内**，
    下轮应在 §7 补一行（本轮禁改 `TASKS/**`）。

## §5 「不需要人」与「必须人等外部」分开

### §5.1 不需要人（agent 自己就能推进，本周 7 项）
- 12-14 ping-03 camss（H16 已一次性放行）
- 12-16 ping-04 dwc3 / 12-17 ping-08 pstore / 12-18 ping-07 coresight / 12-19 ping-01 A2（同上）
- 12-15 wcn7861-bt v5（#1 走现案 / 日期 / send-approval **三项授权已落**，`ledger B17`）
- 12-14 M11 复审（纯本地判据）

### §5.2 必须人等外部回复（本周 5 项，全部**无可执行的推进动作**，只能核取件）
| 对象 | 等谁 | 静默 | 复启触发 |
|---|---|---|---|
| M2 A2 battmgr | Sebastian Reichel / linux-pm | 12.8 d | 回信，或 12-19 ping 后回信 |
| M3 dwc3 v17 | Thinh Nguyen / Greg KH | 12 d（末条机器人） | 回信；或 12-16 ping 后回信 |
| M4 camss v2 | **Loic Poulain**（球在他） | 9 d | 回信；或 12-14 ping 后回信 |
| M4 aw86927 v5 | Dmitry Torokhov | 4 d | 回信（另：v6 可自主备料） |
| M11 pstore | Kees Cook | 17 d | 回信；12-17 末封 ping 后即结项 |
- 另有 2 项**卡外部但无日位**：N4 PR #99（等维护者评审）、N2/G-E3 nt36536（等 dri-devel/linux-input，
  且第 7 枚要等回信才出）。
- **卡设备：0**。本周唯一需要设备的是 aw88461 v2 的上机播放回归，已于 12-12 做完并记在
  `patches/upstream/aw88461-v2-20261220/BOARD-TEST.md`（G11 PASS，`README.md:45`）。

## §6 台账/文案口径不一致清单（只说事实，本轮不改）

- **R1（缺行）**：`drm/panel: skip enable after a failed prepare` v3 已实投（`15052888`，12-04）
  且我方已答 sashiko（12-04T09:04:59Z），但 §7 表**无此行** ⇒ 会长期"隐身"。
- **R2（行内文过期）**：§7 M4-a′ 行写「v2 未开工（PLAN.md §3 八条）」，而 `README.md:1-5` 记
  「系列已成件、12 门全绿、dry-run rc=0」（12-12 09:20 CST）。**以 README 为准**，行内文需改。
- **R3（行内文过期）**：§7 M8 行写「v6 全集 2026-12-11（4 枚备料，未投）」，实际目录里是
  **v7 内容**（1/3 措辞按 Konrad 改、2/3 合行，`README.md:1-10`）；目录名 `m8-mdss-v6-20261220`
  与内容版本号不一致，发信时 Subject 需按 v7 写。
- **R4（§7 G-E2 行过期）**：行内「改走 v5 测试者回信 = B15（按 CALENDAR 尾注排 2026-12-20）」——
  B15 已于 **12-09T06:07:26Z 实发**（`CALENDAR.tsv:24-25`），该到期日已失效；当前 G-E2 的真实欠项是 **v6**。
- **R5（§7 M2 行口径）**：`archive/2026-12-21-old-reports/upstream-status-20261205.md:§2` 仍写 A2「第二封 ping 12-09 被政策挡」，
  政策已于 12-06 解除、ping 现排 12-19（`CALENDAR.tsv:5`）⇒ 旧页只作基线，不覆盖 §7。
- **R6（patchwork state 噪声）**：本轮 arm-msm / devicetree 侧我方件几乎全被标 `handled-elsewhere`
  （跨 project 自动标记），linux-usb / bluetooth / alsa-devel 侧仍是 `new` ⇒ **同族两套 state 并存**，
  任何"按 state 判进度"的脚本都会误判。

## §7 只读声明与检索边界（可复跑）

```console
# lore 线程（200 = 可读；本轮 9 个线程全部 200）
curl -s 'https://lore.kernel.org/<list>/<mid>/t.mbox.gz' | gunzip | grep -E '^(Date|From):'
# patchwork（comments 计数与末条作者）
curl -s 'https://patchwork.kernel.org/api/1.2/patches/<id>/comments/'
# camss（linuxtv 独立实例）
curl -s 'https://patchwork.linuxtv.org/api/1.2/patches/168139/comments/'
# 维护者树取件（-L 必需，next/qcom 会 301）
curl -sL 'https://git.kernel.org/pub/scm/linux/kernel/git/qcom/linux.git/plain/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts?h=for-next' | grep -c 'vin12-supply'
# 频门
python3 scripts/send-rate.py --check --from-send-sh <件>/SEND.sh --date <YYYY-MM-DD>
python3 out/mail-r73/repro-pace-asof.py
# 收件箱只读（人类回信扫描，2 天窗）
python3 scripts/mailctl.py --json inbox --days 2
```
边界（诚实记）：
1. `lore.kernel.org/all/?q=…` 与部分 `/raw` 仍被 Anubis 挡（本轮 `/all/` 查询 = **403**）⇒ 检索一律走
   "已知 MID → `/t.mbox.gz`"，不做全站搜索；因此**不能**证明"上游别处没有讨论我们"，只能证明"这些线程没有新信"。
2. GitHub REST 匿名 **403 限流** ⇒ N4 读数取自 `gh` CLI（已认证），不是"不可读"。
3. patchwork `state`/`tags` 一律不作证据（PITFALLS #724/#814）。
4. 未核 vger 的 nonmember/moderator 状态；未核 `linux-next` 每日快照时间戳与本轮读数的先后。
5. 本轮零外发：`versions/send-log.tsv` 无新增行；未跑 `send-approval --request`；未改任何 SEND.sh。
