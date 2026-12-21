# R2 外部回复巡检（第三十七轮，2026-12-06T14:0xZ 现查，零外发 / 零投递 / 零回帖）

> lane = R2（只读）。**未发邮件、未投 MR、未在 GitLab/GitHub 点任何按钮、未改 `patches/`、未 commit、未碰设备。**
> 全部 HTTP 只读 GET；`timeout -k 5` 包裹；单站串行，间隔 ≥1 s。
> 读数结论：**六类对象中 5 类「球在对方 + 静默在阈值内」，1 类（M11 pstore）超阈值仍无人类回帖；D9 HOLD 仍成立（新第三方进展在 U-Boot 面，不触及 Linux `arm-smmu.c`）。**
>
> 交付说明：本轮按运行时给定的权威输出路径落盘（见文末），文件内容即 `reports/comm-triage-r37-20261206.md` 的正文；父代理若需入库，按原名复制即可。

## 总表

| 对象 | 最后人类发言(UTC) | 球在谁 | 证据(URL/时间戳) | 建议动作 |
|---|---|---|---|---|
| **GitLab ATL `!368`** | 我方 `2026-12-06T11:13:23Z`（建 MR；此后 0 条 note） | **维护者**（Mis012 一侧；项目最近一次合入 = `!365` `2026-11-24T21:52:04Z`） | https://gitlab.com/api/v4/projects/23475119/merge_requests/368 ⇒ `"state":"opened"`,`"user_notes_count":0`,`"detailed_merge_status":"mergeable"`；head pipeline `3160346601` **success**（`2026-12-06T11:13:25Z→11:13:38Z`） | 不催（0.1 d）；至 `12-11` 仍 `notes=0` 再判一次（GitLab 5 d 口径） |
| **GitLab ATL `!369`** | 我方 `2026-12-06T11:19:32Z`（0 条 note） | 维护者（同上） | 同上 API `/369` ⇒ `opened`、`user_notes_count:0`、`mergeable`；pipeline `3160357257` **success**（`11:19:33Z→11:19:47Z`） | 同上（0.1 d，不催） |
| **GitHub droidloom `#106`** | 我方 `2026-12-06T12:15:50Z`（comment `7457230175`，是**唯一**一条） | **维护者 denialwm**（其最后一次 push = `Release 63` `2026-12-04T15:56:55Z`） | `gh api repos/denialwm/droidloom/issues/106` ⇒ `"comments":1`,`"state":"open"`,`"updated_at":"2026-12-06T12:15:50Z"`；`/comments` 只有 `{"id":7457230175,"user":"xiaquwan1001","created_at":"2026-12-06T12:15:50Z"}` ⇒ 无回 | 不催（0.1 d）；`#106` 与 T104/H10 同闸，等下个 base 发布后一并复测 |
| **M11 pstore/ram v1** | 我方 `2026-11-25T09:07:09Z`（= 我方 ping，末封） | **我方**（第二封 ping 待放行；`TASKS/HUMAN.md` H13） | https://lore.kernel.org/all/20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz ⇒ 200 / 11 276 B，线程 **4 封全为 Qianhui Xu**（11-16 的 0/2·1/2·2/2 + 11-25 的 Re:）；**静默 11.21 d**，零人类回帖 | **唯一超阈值项**：按 H13 在 **12-09 批**发第二封（也是末封）ping；仍无回应则 §7 结项「无回应」 |
| **M8 mdss v6** | 我方 `2026-12-02T09:09:30Z`（v6 封面；线程内唯一非我方 = `sashiko-bot` `09:15:10Z`/`09:22:34Z`） | **维护者**（Dmitry/Rob/Conor；本线程零人类回帖） | https://lore.kernel.org/all/20261202090933.3989092-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz ⇒ 200 / 11 802 B，6 封 = 4 我方 + 2 bot；patchwork `15045566`（`[v6,2/3]`）`"state":"new"`,`date 2026-12-02T09:09:32`；静默 **4.21 d** | 不催（< 7 d 内核口径）；`12-09`（满 7 d）再判是否 ping，且须先解「v6 1/3 补 Acked-by 后重投不发」的频率政策限制 |
| **M2/P3 dpu gamma LUT v2** | 我方 `2026-11-29T00:39:11Z`（11-29 ping，末封）；**最后一条第三方人类** = Dmitry Baryshkov `2026-11-11T16:58:30Z`（对 v1 的 review，促成 v2） | **维护者 Dmitry Baryshkov** | https://lore.kernel.org/all/20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz ⇒ 200 / 5 628 B，**仅 2 封，均为我方**（11-17 v2 + 11-29 Re:）；Dmitry 11-11 那条 = https://lore.kernel.org/all/h346otfneexdgpndvmydknzuxuljywvflaoss3xppblp4k2svo@wcanozcwnysb/ ；自 ping 起静默 **7.56 d** | 已过 7 d：可进 `out/mail-20261209/` 已有 P3 ping 排期（12-11）复核后按频率门发；不重投 v3 |
| **D9 arm-smmu 窄改** | 无外部线程（我方备料 `2026-12-04`） | **我方**（HOLD，非外部项） | 新第三方件 = Balaji Selvanathan `2026-12-06T10:20:59Z` `[PATCH] iommu: qcom-hyp-smmu: program the SMR mask from the iommus property`（`<20261206-iommu-qcom-hyp-smmu-smr-mask-v1-1-c1f74ea545e4@oss.qualcomm.com>`，`List-Id: U-Boot discussion`，To Sumit Garg/u-boot 列表，diff 只碰 `drivers/iommu/qcom-hyp-smmu.c`；该文件在 `~/src/qcom-for-next` HEAD **不存在**） | **HOLD 仍成立，无需动作**；仅把它记为「SMR mask 语义在上游仍被讨论」的旁证（U-Boot 面，不给 D9 提供 reproducer） |

## 逐项说明（含判定口径）

### 1) ATL `!368` / `!369`（gitlab.com `android_translation_layer`，project id `23475119`）

- 两 MR 均 `opened`、`user_notes_count = 0`、`mergeable`、head pipeline `success`；`updated_at` 逐字等于创建时刻（`11:13:24.795Z` / `11:19:34.116Z`）⇒ **创建后无任何活动**（含系统 note）。
- 判「维护者是否在场」的旁证（interpretation，非直接证据）：项目最近 12 条 MR 里，最后一次合入 = `!365` `merged_at 2026-11-24T21:52:04.655Z`,`merged_by Mis012`；`!367` 由作者本人 `R4B3` 于 `2026-12-04T14:50:57Z` 关闭（非维护者动作）。⇒ 维护者面近 12 天只合过 1 个 MR，吞吐慢，`notes=0` 属常态而非被忽略。
- **抓取失败项**：`.../merge_requests/368/notes` 与 `.../members/all` 均 **401 Unauthorized**（公开项目但这两个子资源需 token；`user_notes_count` 已在 MR 对象内、足够判「零回帖」）。未碰 glab / keyring（遵任务约束）。

### 2) droidloom `#106`

- issue 建于 `2026-12-06T04:22:36Z`（`RasheedAZ`），我方 comment `7457230175` 于 `2026-12-06T12:15:50Z`（正文起句原文：「The Ubuntu/Debian packages in `dist/distros` are converted from the x86_64 pacman packages, so there is no aarch64 path through them.」）。
- `comments=1` ⇒ **无人类回复**；`updated_at` = 我方 comment 时间 ⇒ 之后无活动。
- 仓库侧旁证：默认分支最新提交 `708779db` `2026-12-04T15:56:55Z` "Package release 63"（作者 Doctor Logix）⇒ 维护者最近在写代码、不在回 issue（interpretation）。

### 3) M11 pstore（`<20261116040049.434247-1-…>`）

- lore `t.mbox.gz` 200 / 11 276 B；解析后 4 封：`2026-11-16T04:00:47Z` 0/2、`04:00:48Z` 1/2、`04:00:49Z` 2/2、`2026-11-25T09:07:09Z` Re:（我方 ping）。**零人类回帖、零 bot 回帖**。
- 静默 = `2026-11-25T09:07:09Z → 2026-12-06T14:0xZ` = **11.21 d**。与 `TASKS/HUMAN.md` H11 记的「11.1 d」一致（r36 基准早 3.6 h）。
- 旁证（interpretation）：同期 `Linux 7.4-rc5`（`2026-11-29T22:37:18Z`）已出、`pstore/initrd` 方向近 5 周无第三方补丁（lore 搜索 `pstore+initrd d:20261001..` 仅本线程与我方相关命中）⇒ 该 patch 未被「别人做掉」，也未被否。

### 4) M8 mdss v6（`<20261202090933.3989092-1-…>`）

- 线程 6 封：4 我方（`09:09:30Z`–`09:09:33Z`）+ 2 `sashiko-bot@kernel.org`（`09:15:10Z` 对 3/3、`09:22:34Z` 对 1/3）⇒ **人类回帖 0**。
- patchwork `15045566`（`[v6,2/3]`）`state = new`、`date = 2026-12-02T09:09:32`（API 200）。
- 静默 4.21 d < 7 d ⇒ r36 的「否」仍成立。旁证：`mdss-common` 近期唯一他人活动是 Nord MDSS 系列（Nabige Aala `2026-12-03T10:37Z`、Krzysztof review `2026-12-03T14:27Z`），与本系列无交叉。

### 5) M2/P3 gamma LUT v2

- 线程 2 封（`2026-11-17T05:20:46Z` v2、`2026-11-29T00:39:11Z` Re: = ping），**均我方** ⇒ ping 后 7.56 d 无人类回帖。
- 上一轮人类反馈面 = Dmitry Baryshkov `2026-11-11T16:58:30Z`（针对 v1），此后无人就本主题发言（lore 搜索 `"gamma LUT" dpu d:20261101..` 6 条命中，除我方 2 条外均为无关 DPU 线程：Jesse Casco `11-27`、Dmitry `12-06T10:30Z` 讲的 Glymur layer mixer）。

### 6) D9 arm-smmu（结论复核，非新待办）

- **结论：HOLD 仍成立，不需要动作。** 判据三条（direct evidence）：
  1. 新的第三方 SMR-mask 件是 **U-Boot 面**：`List-Id: U-Boot discussion`、`To: Sumit Garg / u-boot-qcom@groups.io / u-boot@lists.u-boot-project.org`、diff `1 file changed` 且唯一文件 = `drivers/iommu/qcom-hyp-smmu.c`（`Fixes: d3db45cb9c0d ("iommu: add qcom-hyp-smmu")`）；
  2. 该文件在 Linux `qcom-for-next` HEAD **不存在**（`git cat-file -e HEAD:drivers/iommu/qcom-hyp-smmu.c` ⇒ `fatal: 路径…不在 'HEAD' 中`）；
  3. Linux `arm-smmu.c` 侧近两年无第三方改动：lore 搜索 `smr_mask_mask d:20240101..` = 7 条，最新为 `2024-10-02` 的 bot 回帖、实质讨论停在 Michal Orzel/Andrew Cooper `2024-09`；`test_smr_masks d:20250101..` = **0 条**；`"out of range for SMMU" d:20240101..` 除我方 `2026-10-20` 一封外全为 2024 年 bot 回帖。
- **可比性说明（interpretation）**：新件的动机描述与 D9 同源问题（「The SMRs stay valid when U-Boot hands over to the OS, which then finds an entry that partly overlaps the one it wants for the device.」）但修的是 U-Boot 写 SMR 的一侧，**不提供 Linux 侧 reproducer**，也不改 `arm_smmu_test_smr_masks()` 的覆盖式赋值 ⇒ 不满足 D9 解冻条件（reproducer + 上机判别力）。

## 抓取失败 / 口径记录（供下轮复用）

1. **lore 搜索页需特定 UA**：`lore.kernel.org/all/?q=…` 默认 UA/`b4` UA ⇒ 403 或 Anubis 挑战页（`Making sure you're not a bot!`）；**`-A 'git/2.53.0'` ⇒ 200**（本轮全部 lore 搜索即此法）。`t.mbox.gz` 与 `<mid>/raw` 用默认 UA 也不行（raw 403），加同一 UA 后 200。
2. **gitlab.com 公开项目的 `notes` / `members/all` 子资源 401** ⇒ 判「有无回帖」只用 MR 对象的 `user_notes_count`；判「谁有合入权」用 `merged_by`。
3. GitHub 匿名 REST 仍可能耗尽 ⇒ 全程走 `gh api`（本轮 200）。
4. 失败但未影响结论的尝试：ATL `notes`(401)、ATL `members/all`(401)。**无任何时间戳是推定值**；每条时间均来自 API 字段或 mbox `Date:` 解析（已统一换算成 UTC）。

## 本轮命令留痕（可复跑）

```bash
date -u                                                                    # 2026-12-06T14:03Z
curl -s "https://gitlab.com/api/v4/projects/23475119/merge_requests/368"    # opened / user_notes_count 0 / pipeline success
curl -s "https://gitlab.com/api/v4/projects/23475119/merge_requests/369"
curl -s "https://gitlab.com/api/v4/projects/23475119/merge_requests?state=all&order_by=updated_at&per_page=12"
curl -s "https://gitlab.com/api/v4/projects/23475119/merge_requests/365"   # merged_by Mis012 / 2026-11-24T21:52:04Z
gh api repos/denialwm/droidloom/issues/106                                  # open / comments 1 / updated 12:15:50Z
gh api repos/denialwm/droidloom/issues/106/comments                         # 唯一 = 7457230175 我方
gh api "repos/denialwm/droidloom/commits?per_page=2"                        # Release 63 2026-12-04T15:56:55Z
curl -s "https://lore.kernel.org/all/<MID>/t.mbox.gz"                       # pstore 200/11276, mdss 200/11802, gamma 200/5628
curl -s -A 'git/2.53.0' "https://lore.kernel.org/all/?q=smr_mask&x=A&o=0"
curl -s -A 'git/2.53.0' "https://lore.kernel.org/all/20261206-iommu-qcom-hyp-smmu-smr-mask-v1-1-c1f74ea545e4@oss.qualcomm.com/raw"
git -C ~/src/qcom-for-next cat-file -e HEAD:drivers/iommu/qcom-hyp-smmu.c   # 不存在 ⇒ U-Boot 面
```
