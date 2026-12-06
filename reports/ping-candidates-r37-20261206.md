# Research: 「我方最后发言且静默 ≥7 天」候选的 ping 三道核对（R3 只读，2026-12-06T14:35Z 基准）

> lane = **R3（只读审计）**：零外发、零投递、零回帖、零 patchwork 推送、未改 `scripts|versions|patches`、未 commit、未碰设备。
> 全部证据 = 本机现查（`get_maintainer.pl` / `mail-sub-check.py` / `git apply --check`）＋ 只读 HTTP GET（lore `/all/<MID>/t.mbox.gz`、patchwork API 1.2、git.kernel.org `plain`、lists.linaro.org 归档），单站串行、间隔 ≥1 s。
> 交付说明：按运行时给定的权威输出路径落盘；正文即 `reports/ping-candidates-r37-20261206.md` 的内容，父代理按原名复制即可入库。

## Summary
13 个候选逐条过三道核对后，**只有 3 条值得 ping**：`aw86927 v4`（维护者自 v1 起 40.3 天零回帖、线程 1.7 天前刚拿到第三方 `Tested-by`）、`m6-dsi-phy v3`（Dmitry 已给 `Reviewed-by` + `Cc: stable`，msm-next 仍 2 处 `PLL_SYSTEM_MUXES` = 未取件）、`coresight MODULE_DEVICE_TABLE v2`（James Clark `Reviewed-by` 已并进 v2，`-next-20261204` 仍 0 命中）。其余 10 条判 **NO-PING**，其中 3 条**已合入**（board-dts v7 `ca0eb21c2777`、wl2868c v12 `in-next`、adsp v3 `6b032524be16`）、2 条被自家后续版本取代（m6-dsi-pll v2→v3、mdss-v5 说明→v6）、1 条**我方已自撤回**（tnoc，Jie Gan 已确认）、3 条已在既有排期（P3 gamma 12-11 / A2 12-09 / pstore 12-09）。
三道核对里查出两个**必须处理的前置件**：`aw86927` 的 binding 枚漏了 binding `maintainers:` 字段里的人（Griffin Kroah-Hartman）；`coresight@lists.linaro.org` 订阅在台账里仍是 `unknown` —— 且现查该列表 11 月归档里只有 v1 三封、**v2 三封没有**，即 v2 大概率被 nonmember hold 扣掉了。

## Findings

### 主表（13 条候选，静默天数按 2026-12-06T14:35Z 现算）

| # | 系列 | 我们的最后一投(UTC) | 静默天数 | 线程最后发言者(人/机器人) | patchwork 现态 | 地址核对(缺/多) | 列表订阅(全 confirmed?) | 机器人反馈(有无要点) | 判定 | ping 前置件 |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | `board-dts-single-20261113-sent-20261117`（v7） | 2026-11-17T05:20:28Z | 19.39 | **Bjorn Andersson（人）** 12-04T23:36:32Z，`b4-ty` = **Applied** | `accepted`（14991580）；commit `ca0eb21c27772d08352fa34281a7991ab1aaa898` | 无缺无多（`get_maintainer` 9 人/表 = 我方 9 人/表逐项相同） | 是（devicetree / arm-msm / lkml） | 1 条 sashiko（11-17T05:34:06Z），applied 后无意义 | **NO-PING**：已合入 | — |
| 2 | `wl2868c-v12-20261117` | 2026-11-17T05:21:25Z | 19.38 | **Mark Brown（人）** 11-17T16:17:30Z，`b4-ty` = **Applied** | `in-next`（14991614/14991615）；broonie `for-7.5` commits `84e67d2ee13f`、`602f57223457` | **多 1**：`linux-arm-msm@`（`get_maintainer` 未列；driver 枚只列 lgirdwood/broonie/lkml）；无缺 | 是（2/2） | 无 | **NO-PING**：已合入 | — |
| 3 | `m6-dsi-pll-v2-20261113-sent-20261117` | 2026-11-17T05:20:47Z | 19.38 | 我方（v2 与 v3 之间无人回） | `superseded`（14991582） | — | — | 无 | **NO-PING**：被自家 v3（`m6-dsi-phy-v3-20261126`）取代 | — |
| 4 | `dpu-gamma-lut-v2-20261113-sent-20261117` | 2026-11-17T05:20:46Z（ping = 11-29T00:39:11Z） | 19.38 / 距 ping **7.58** | 我方（线程仅 2 封，全我方） | `handled-elsewhere`（14991581）= 误分诊；torvalds/msm-next `dpu_crtc.c` `lut_size` = **0** ⇒ 未合 | 缺 `airlied@gmail.com` / `simona@ffwll.ch`（dri-devel 维护者；列表已覆盖，惯例可接受） | 是（4/4） | 无 | **NO-PING**：12-11 P3 ping 已在 12-09 批次排期，不重复 | — |
| 5 | `mdss-v5-q28-evidence-20261116`（v5 线程内的说明/回复） | 2026-11-24T01:52:07Z（换址补发 11-25T02:23:33Z） | 12.53 / 11.51 | 我方（`mdss` v5 线程 12 封，末封 = 我方 11-25T02:23:33Z） | v5 已被 **v6**（12-02T09:09:30Z）取代；v6 patch `15045566` `new` | — | — | sashiko×3（11-13，已由 v6 处置） | **NO-PING**：线程被 v6 取代 | — |
| 6 | **`aw86927-v4-prep-20261124`** | 2026-11-24T04:50:34Z | **12.41**（线程最后活动 1.72 d） | **Joonhoe Kim（人，`Tested-by`）** 12-04T21:20:14Z；维护者 Dmitry Torokhov **自 v1（10-27）起 40.3 d 零回帖** | 7 枚全 `new`（15015279–15015286） | **缺**：`Griffin Kroah-Hartman <griffin.kroah@fairphone.com>`（= binding yaml 的 `maintainers:` 字段，`get_maintainer` 标 `(in file)`，只对 `3/6` 生效）；**旧址**：`krzysztof.kozlowski@oss.qualcomm.com`（`MAINTAINERS` 现为 `krzk@kernel.org` / `krzk+dt@kernel.org`） | 是（3/3：linux-input / devicetree / lkml） | **无**（v4 线程 0 条机器人；v1/v3 的 sashiko 条目已在 v4 处置） | **PING** | In-Reply-To `<20261124045040.559317-1-xiaqinghuan@mail.ustc.edu.cn>`；Subject `Re: [PATCH v4 0/6] Input: aw86927 - add AW86937 support and fix the AW8693X boost/suspend behaviour`；To `Dmitry Torokhov`；Cc `linux-input@`、`devicetree@`（3/6 binding）、`linux-kernel@`、`26rote@gmail.com`（Tested-by）、`griffin.kroah@fairphone.com`、`robh@`、`krzk+dt@`、`conor+dt@` |
| 7 | `sm8750-adsp-nonsecure-20261107` | 2026-11-25T02:23:28Z（换址补发） | 11.51 | **Bjorn Andersson（人）** 12-04T21:40:00Z，`b4-ty` = **Applied** | `accepted`（14971025）；commit `6b032524be16fd2c869f767e1f52c847fec3278f` | 无缺 | 是 | sashiko（11-07 / 11-10，均早于 v3，已被 Konrad 意见覆盖） | **NO-PING**：已合入 | — |
| 8 | `m8-mdss-v5-20261114` | 2026-11-25T02:23:33Z | 11.51 | 我方（v6 取代） | v5 `new`；在飞的是 **v6**（12-02） | — | — | sashiko×3（v5，已由 v6 处置） | **NO-PING**：被 v6 取代 | — |
| 9 | **`m6-dsi-phy-v3-20261126`** | 2026-11-26T05:20:49Z | **10.38**（距 Dmitry R-b 8.76 d） | **Dmitry Baryshkov（人）** 11-27T20:26:47Z，`Reviewed-by` + `Cc: <stable@vger.kernel.org>` | `handled-elsewhere`（15024582）= 误分诊；msm-next `dsi_phy_7nm.c` `PLL_SYSTEM_MUXES` = **2 处**（= 未合） | 缺 `airlied@` / `simona@`（列表覆盖，可接受）；Dmitry 现址 = `lumag@kernel.org`（`MAINTAINERS`，其回帖 Cc 里亦自列该址） | 是（4/4：dri-devel / freedreno / arm-msm / lkml） | **无**（v3 线程 0 条机器人） | **PING** | In-Reply-To `<20261126052049.1544229-1-xiaqinghuan@mail.ustc.edu.cn>`；Subject `Re: [PATCH v3] drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable`；To `lumag@kernel.org`（保留 `dmitry.baryshkov@oss.qualcomm.com` 亦可）；Cc `dri-devel@`、`freedreno@`、`linux-arm-msm@`、`linux-kernel@`、`robin.clark@`、`abhinav.kumar@linux.dev`、`jesszhan0024@`、`sean@poorly.run`、`marijn.suijten@`、`liujianfeng1994@`。**补丁无需 rebase**：`git apply --check` 对 `~/src/qcom-for-next` HEAD `1745cacf888d` **rc=0**（件内路径已是 `dsi_phy_7nm.c`） |
| 10 | `sm8750-tnoc-periphid-20261127` | 2026-11-27T11:31:56Z | 9.13 | **Jie Gan（人）** 11-30T01:39:14Z | 我方 series `1224353` `new`（v1 未标 superseded） | — | — | sashiko 1×[Low]（建议补 `Fixes:`） | **NO-PING**：我方 **11-27T13:23:40Z 已自撤回**（MID `<179578582079.1094405.15142623585619157958@mail.ustc.edu.cn>`），Jie 11-30 回「You're welcome to fix the issue」确认 | — |
| 11 | **`coresight-moduletable-20261127`**（v2） | 2026-11-27T13:30:15Z | **9.04** | 我方（v2 线程 3 封全我方）；v1 线程 **James Clark（人）** 11-27T13:02:03Z 给 `Reviewed-by` | `new`（15029973/15029974；v1 的 15029441/2 亦仍 `new`）；`-next-20261204` 的 `coresight-ctcu-core.c` `MODULE_DEVICE_TABLE` = **0** | 无缺无多（`get_maintainer` 8 = 我方 8） | **否 2/3**：`coresight@lists.linaro.org` = `unknown`（preflight 判 FAIL）；另见 §「矛盾/缺证」v2 未进该列表 | **无**（v2 线程 0 条机器人） | **PING（有条件）** | In-Reply-To `<20261127133017.1606830-1-xiaqinghuan@mail.ustc.edu.cn>`；Subject `Re: [PATCH v2 0/2] coresight: add missing MODULE_DEVICE_TABLE() for CTCU and TPDA`；To `suzuki.poulose@arm.com`；Cc `mike.leach@arm.com`、`james.clark@linaro.org`、`leo.yan@arm.com`、`alexander.shishkin@linux.intel.com`、`linux-arm-kernel@lists.infradead.org`、`linux-kernel@vger.kernel.org`；**`coresight@lists.linaro.org` 要么先订阅确认、要么显式不 Cc** |
| 12a | `mail-20261129` 拆条 = **A2 battmgr ping** | 2026-11-29T00:39:10Z | 7.58 | 我方 | — | — | linux-pm / arm-msm / lkml confirmed | 无 | **NO-PING**：12-09 A2 第二封 ping 已排期 | — |
| 12b | `mail-20261129` 拆条 = **P3 gamma ping** | 2026-11-29T00:39:11Z | 7.58 | 我方 | 见 #4（14991581） | 同上 | 4/4 | 无 | **NO-PING**：12-11 P3 ping 已排期（同 #4，不重复） | — |
| 12c | `mail-20261129` 拆条 = **wayland-devel 重发** | 2026-11-29T11:42:59Z | 7.11 | 我方（hyperkitty 线程 `RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2`） | 非内核渠道，无 patchwork | 不适用 | wayland-devel confirmed | 无 | **NO-PING**：非内核补丁，7 天内核口径不适用 | — |
| 13 | `pstore-ram-initrd-overlap-20261116` | 2026-11-25T09:07:09Z（= 我方第 1 封 ping） | 11.23 | 我方（线程 4 封全我方，零人类/零机器人） | `handled-elsewhere`（14986696 / 14986697）= 误分诊；next `initrd_phys_range` = **0** | **缺**：`linux-fsdevel@` + VFS 维护者 `viro/brauner/jack`（`1/2` 改 `init/initrd.c`）；**多**：`linux-arm-msm@`（`get_maintainer` 未列） | `linux-kernel` confirmed；**`linux-fsdevel@` 不在 `versions/mail-subscriptions.tsv` ⇒ unknown** | 无 | **NO-PING**：`TASKS/HUMAN.md` **H13 已放行、排 12-09 批** | — |

### 判定计数
- **PING = 3**：`aw86927-v4-prep-20261124`、`m6-dsi-phy-v3-20261126`、`coresight-moduletable-20261127`（后者带条件）。
- **NO-PING = 10**：已合入 3（#1 #2 #7）、被自家新版取代 3（#3 #5 #8）、已自撤回 1（#10）、已在排期 3（#4/#12b P3、#12a A2、#13 pstore）、非内核渠道 1（#12c）。
- 即：**「静默 ≥7 天」这批里真正该 ping 的只有 3 条**，其余 10 条按任务第 4 条口径一律不许 ping。

### 逐条证据（可复跑）

**A. 投递地址（本机现算，树 = `/home/xuqianhui/src/qcom-for-next` HEAD `1745cacf888d`，Dec 5 22:18 -0600）**

```bash
cd /home/xuqianhui/src/qcom-for-next
perl scripts/get_maintainer.pl --no-git patches/upstream/<系列>/<件>.patch | sort   # 与 SEND.sh/已发日志逐项比
```
现查关键差异（只列 3 个 PING 候选 + 1 个排期件）：
- `aw86927 3/6` ⇒ `Dmitry Torokhov`、`Rob Herring`、`Krzysztof Kozlowski <krzk+dt@>`、`Conor Dooley`、**`Griffin Kroah-Hartman <griffin.kroah@fairphone.com> (in file)`**、`linux-input@`、`devicetree@`、`linux-kernel@`。`(in file)` 的来源已核实 = `Documentation/devicetree/bindings/input/awinic,aw86927.yaml` 的 `maintainers:` 字段就是 Griffin —— **我方 11-24 的 9 个收件人里没有他**（直接证据：`versions/send-log.tsv` 该行地址列表 + `patches/upstream/aw86927-v4-prep-20261124/SENT.md`）。
- `m6-dsi-phy v3` ⇒ 8 个个人 + 4 个列表；我方缺 `airlied@gmail.com`、`simona@ffwll.ch`（dri-devel 维护者；三封 dri-devel 列表已覆盖，属惯例可接受，不作「必须补」）。
- `coresight v2` ⇒ 8 项 = 我方 8 项，无缺无多。
- `pstore 1/2` ⇒ 缺 `linux-fsdevel@` + `viro/brauner/jack`；这与 12-03 落点审计结论一致，**不是新发现但仍是未修项**。
- 维护者变更（2026-11 以来）：`DRM DRIVER for Qualcomm display hardware` 的 Dmitry Baryshkov 现址 = **`lumag@kernel.org`**（`MAINTAINERS:8489`）；Krzysztof 现址 = `krzk@kernel.org` / `krzk+dt@kernel.org`，**`krzysztof.kozlowski@oss.qualcomm.com` 已不在树内**。`ARM/QUALCOMM SUPPORT` 仍是 Bjorn(`andersson@`)/Konrad(`konradybcio@`)/Abel(`abelvesa@`) 三人。
- 回复型 ping 的收件面：本报告 3 条 PING 的 Cc 清单都是**原线程 Cc ∪ get_maintainer 现值**，并已补 `amended` 项（aw86927 补 Griffin、dsiphy 补 airlied/simona 仅作可选）；这与 R2 记的 12-05 两封漏 `devicetree@`/`linux-arm-msm@`/`linux-kernel@` 属同类缺陷，本次已在表里逐条点出。

**B. 列表订阅（`python3 scripts/mail-sub-check.py --preflight patches/upstream/<系列>` 现跑）**

| 系列 | 结果 |
|---|---|
| `aw86927-v4-prep-20261124` | **3/3 confirmed**：devicetree(11-17)、linux-input(11-17)、linux-kernel(11-27) |
| `m6-dsi-phy-v3-20261126` | **4/4 confirmed**：dri-devel(11-26)、linux-arm-msm(11-27)、freedreno(**12-02 才确认**)、linux-kernel(11-27) |
| `coresight-moduletable-20261127` | **1/3 未确认 ⇒ rc=FAIL（拒发）**：`coresight@lists.linaro.org` = `unknown`（since 2026-12-01；台账 note 写明该部署确认路径不可用、需登录 Postorius 后点 Subscribe） |

⇒ **coresight 那条 ping 想发，先解 `coresight@` 订阅，否则 preflight 直接拒发；若坚持发，只能「显式不 Cc `coresight@`」。**

**C. 机器人反馈 / patchwork 现态**（lore `/all/<MID>/t.mbox.gz` 全 200；patchwork API 1.2）

| 系列 | lore 线程（封数 / 最后发言） | 机器人回帖 | patchwork |
|---|---|---|---|
| aw86927 v4 | 8 封；7 我方 + `Joonhoe Kim` Tested-by 12-04T21:20:14Z（19100 B） | **0 条**（v1 线程有 2 条 sashiko、v3 线程 1 条，均已在 v4 处置：v4 线程本体干净） | 7 枚全 `new` |
| m6-dsi-phy v3 | 2 封；我方 + `Dmitry Baryshkov` R-b（9360 B） | **0 条** | `15024582 handled-elsewhere`（误分诊，非处置） |
| coresight v2 | 3 封全我方（7229 B）；v1 线程 4 封含 James R-b（10085 B） | **0 条** | `15029973/74 new` |
| board-dts v7 | 3 封；Bjorn `b4-ty`（8542 B） | 1 条 sashiko（11-17T05:34:06Z） | `14991580 accepted` |
| wl2868c v12 | 5 封；broonie `b4-ty`（16835 B） | 0 | `14991614/15 in-next` |
| tnoc | 6 封；Jie Gan 11-30（15026 B） | 1 条 sashiko `[Low]` | `1224353 new` |
| mdss v5 | 12 封；末封我方 11-25（24176 B） | sashiko×3（11-13） | — |
| pstore | 4 封全我方（11276 B） | 0 | `14986696/97 handled-elsewhere` |
| adsp v3 | 9 封；Bjorn `b4-ty` | sashiko×2（v1/v2） | `14971025 accepted` |

**「机器人结论是否指向必须改代码」的判定：3 个 PING 候选全部为 0 条机器人回帖 ⇒ 不构成「先改或先答」的阻断**（aw86927 的 sashiko 债已在 v4 内闭合，v4 线程无新条目）。

**D. 是否还有必要 ping（第 4 条口径的现查依据）**
- 已 applied：`ca0eb21c2777`（board-dts v7）、`84e67d2ee13f`+`602f57223457`（wl2868c v12）、`6b032524be16`（adsp v3）——**三条都有维护者 `b4-ty` 原信 + patchwork `accepted`/`in-next` 双源**。
- 被自家取代：m6-dsi-pll v2 → `m6-dsi-phy-v3`（patchwork `superseded`）；mdss v5 说明 → v6（12-02 实投）；m8-mdss v5 → v6。
- 自撤回：tnoc（撤回 MID 在 lore 在档，Jie 已确认）。
- 备料未投：本轮无（`pstore` 是已投件，归 H13 排期）。

## Contradictions / Missing evidence

1. **`coresight@lists.linaro.org` 的「v1 进了、v2 没进」**（新发现，置信 medium-high）。直接证据：`https://lists.linaro.org/archives/list/coresight@lists.linaro.org/2026/11/` 页 1 有 `Re: [PATCH 0/2] coresight: add missing MODULE_DEVICE_TABLE() for CTCU and TPDA by James Clark`（正文含我方 v1 原文），全月 5 页里 `qianhui` 命中 3 次、`[PATCH v2` **0 次**；2026/12 页亦 `qianhui`=0。⇒ v2 三封大概率被 nonmember hold 扣掉（与台账 `unknown` 状态自洽）。**未取到**该列表的 per-message 页面/MID 校验（hyperkitty 的 `thread/<id>/` 页只回半渲染 HTML，标题为空），所以只能是「归档索引层面」的证据。
2. **两份台账缺口**（直接证据）：`versions/send-log.tsv` 里 **`pstore` 0 行**（11-16 三封 + 11-25 ping 全未入账），**tnoc 的 11-27T13:23:40Z 撤回信也未入账**；11-29 那批两封 ping 记在泛用 `series=mail-20261129` 下（frequency key = `mail-20261129`，不是 `family:dpu-gamma-lut` / A2 的族键）⇒ `send-rate.py` 对这两族的当日闸**看不到这两次投递**。本轮按约束未改台账。
3. **patchwork `handled-elsewhere` 不可采信**（PITFALLS #724 同族）：`m6-dsi-phy v3`(15024582)、`dpu-gamma v2`(14991581)、`pstore`(14986696/97) 三处均为误分诊，内容级现查全部未合入。表里已按内容级判据取值。
4. **`get_maintainer` 的 `(in file)` / `GitAuthor:` 行不是噪声**：`(in file)` 来自 binding yaml 的 `maintainers:` 字段（本次据此查出 Griffin 漏 Cc）；`GitAuthor: Bjorn Andersson` 是脚本对补丁内 trailer 的回溯产物，**不应据此加收件人**。
5. **aw86927 的 apply 面**：6 枚单独 `git apply --check` 得 4 OK / 2 FAIL（`2/6`、`5/6`）。初步看是**枚间依赖**（两枚都在 `aw86927_play_mode()`/宏定义区叠加），但**本轮未做顺序 apply 验证**（需可写 worktree，R3 只读不建）⇒ 若父代理决定「不止 ping 而要重发」，必须先补这条顺序门。上游侧 `dtor/input next` 与 torvalds 的 `aw86927.c` 同为 24592 B、`AW86937`=0 ⇒ 无「已被取件」迹象。
6. **`Lee Jones` 11-27 的 10 枚 input 清理批次**（series `1224839`，`[04/10] Input: aw86927 - use devm_work_autocancel() for haptics play work`，`new`）与 aw86927 `5/6`、`6/6`（play work / suspend 收尾）**同区**。ping 文本里应点一句「知悉该批次在飞、不冲突/需 rebase 我方可做」，否则维护者可能先看 Lee 那批。此项是 interpretation（同文件同结构，未做 hunk 级比对）。

## Sources

**Kept**
- lore `/all/<MID>/t.mbox.gz`（8 条线程，全 200）：aw86927 v4 `20261124045040.559317-1`、dsiphy v3 `20261126052049.1544229-1`、coresight v2 `20261127133017.1606830-1` 与 v1 `20261127113137.931578-1`、tnoc `20261127113158.932414-1`、board-dts v7 `20261117052029.31900-1`、wl2868c v12 `20261117052257.34849-1`、adsp v3 `20261111035731.940893-1`、mdss v5 `20261113155635.1677541-1`、pstore `20261116040049.434247-1` —— 线程成员、最后发言者、时间戳的**唯一直接证据**。
- `patchwork.kernel.org/api/1.2`（project 92 / 62 / 17 / 429）—— state 与 series id；`handled-elsewhere` 已按 PITFALLS #724 降权。
- `git.kernel.org` `plain`：torvalds / next(`-next-20261204`) / `dtor/input next` 的 marker 现查；`gitlab.freedesktop.org/drm/msm msm-next` 的 `dsi_phy_7nm.c` —— 判「是否已合入」的内容级判据。
- `lists.linaro.org/archives/list/coresight@lists.linaro.org/2026/{11,12}/`（5 页）—— coresight@ 投递实证。
- 本机 `scripts/get_maintainer.pl`（`qcom-for-next` 7.5-for-next 树，含 `MAINTAINERS:8489` 的 `lumag@kernel.org`）、`scripts/mail-sub-check.py --preflight`、`git apply --check`。
- `patches/upstream/*/SENT.md`、`versions/send-log.tsv`、`versions/mail-subscriptions.tsv`、`TASKS/HUMAN.md`（H13）、`reports/upstream-batch-20261209-20261205.md`（12-09 批次口径）—— 与原 To/Cc 和既有排期的对照面。

**Rejected**
- `lore.kernel.org/all/?q=...` 搜索页 —— 返回 6.8 MB 渲染页/Anubis 挑战页，解析不可靠；只用 `t.mbox.gz` 单 MID 端点。
- `lists.linaro.org/hyperkitty/...`（404）与 `postorius/lists/...`（404）—— 该部署路径是 `/archives/list/...`，旧路径不可用。
- `patches/?q=...` 不带 `project=` —— API 直接 400（`Searches must be limited with one of these parameters`）。
- `patchwork.freedesktop.org` —— 已知 API 404（12-01 起），dri-devel 侧改用 lore/hyperkitty。

## Next steps

**A. 三条 PING 的成件清单（按序，父代理执行）**
1. `aw86927 v4`：写 ping（In-Reply-To 见主表 #6），**补 `griffin.kroah@fairphone.com`**，把 `krzysztof.kozlowski@oss.qualcomm.com` 换成 `krzk+dt@kernel.org`；正文三点 = ① 引 `Joonhoe Kim` 的 `Tested-by`（Lenovo Y700 Gen5 TB323FU，双 AW86937，s2idle 三判据） ② 说明 Lee Jones `[04/10]` 批次在飞、可 rebase ③ 问「是否要我 rebase 到当前 input/next 再发一版」。先跑 `mail-sub-check --preflight`（已 3/3）与 `send-rate --check`。
2. `m6-dsi-phy v3`：`To lumag@kernel.org`，正文引 Dmitry 自己的 `Reviewed-by` + `Cc: stable`，并说明「当前 master/msm-next 的 `dsi_phy_7nm.c` 仍只有 2 处 `PLL_SYSTEM_MUXES`（未合），补丁对 `1745cacf888d` `git apply --check` rc=0（无需 rebase）」。**不重投 v4**（零代码改动，trailer 已在维护者手里）。
3. `coresight v2`：**先**解 `coresight@lists.linaro.org` 订阅（Postorius 登录 → Subscribe，台账写 confirmed 需 Welcome 回执或本人归档命中）；解不掉就显式不 Cc 该列表，只在正文说明「v2 未进 coresight@ 归档，如需列表留痕请回我，我重发」。正文引 James Clark 的 `Reviewed-by`（v2 已带）+ `Fixes:` 两枚已补。

**B. 建议发送日（`scripts/send-rate.py` 口径：每人域 / 每列表 / 每 family 每天 ≤1；UTC 日界）**
已知占用：12-06 delta（已发）、12-07 WCN7861 v4（已预约）、12-09 A2 ping、12-11 P3 ping、12-12 camss ping、12-14 dwc3 ping。三封 ping **都含 `linux-kernel@`**，因此必须分日落。

| 建议 UTC 日 | 系列 | 为什么是这天 | 冲突核查 |
|---|---|---|---|
| **2026-12-08** | `aw86927 v4` ping | 最久（维护者 40.3 d 零回帖）且刚拿到第三方 Tested-by，价值最高、宜最早 | 收件面 = linux-input@ / devicetree@ / lkml / kernel.org / gmail.com / fairphone.com；与 12-07 WCN7861（devicetree@ / linux-bluetooth@ / arm-msm / holtmann.org / gmail.com）**不同日**，不触发任何键 |
| **2026-12-13** | `m6-dsi-phy v3` ping | 若排 12-10，则 12-11 的 P3 ping 会**连打 dri-devel/freedreno/arm-msm 三天两封**（12-10、12-11），维护者侧观感差；12-13 与任何已占用日不相邻 | 收件面 = dri-devel@ / freedreno@ / arm-msm@ / lkml / kernel.org / linux.dev / poorly.run / somainline.org / gmail.com；**与 12-12 camss（linux-media@ / arm-msm / linaro.org）不同日** |
| **2026-12-15**（或订阅确认后提前） | `coresight v2` ping | 依赖前置件（coresight@ 订阅），给 3 个工作日窗口；14 号已被 dwc3 占用 | 收件面 = linux-arm-kernel@ / lkml / lists.linaro.org / arm.com / linaro.org / linux.intel.com；与 12-14 dwc3（linux-usb@ / devicetree@ / arm-msm / lkml / kernel.org）不同日 |

（备选：若父代理要求「越早越好」，`m6-dsi-phy v3` 可放 **12-10**，其余不变——代价是 12-10/12-11 连续两天对同一批 msm/dri 收件人发信，属规则内但观感不佳。`12-08`、`12-10`、`12-13`、`12-15` 之外的日子本轮未建议，因为 12-09/12-11/12-12/12-14 已被占。）

**C. 顺带修（不在本 lane 权限内，登记给父代理）**
- `versions/send-log.tsv` 补 3 行：pstore 11-16 投递、pstore 11-25 ping、tnoc 11-27 撤回信；并把 11-29 那两封 ping 的 `series` 从 `mail-20261129` 改挂回 `family:dpu-gamma-lut` / A2 族键（否则 `send-rate.py` 的族闸对这两族是盲区）。
- `pstore` 第 2 封 ping（12-09 批）成件时必须补 `linux-fsdevel@` + VFS 维护者，并把 `linux-arm-msm@` 从 Cc 去掉；同时 `linux-fsdevel@` 订阅状态在台账里是空 ⇒ 先 `mail-sub-check --verify`。
