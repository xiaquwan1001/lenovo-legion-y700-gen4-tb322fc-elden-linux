# 类 C 8 条「到底投没投」逐条判读 + m-gic MID 查证（R1 lane，第 37 轮）

> 轮次：2026-12-06 第三十七轮 lane R1（researcher，**只读判读、零外发**）。
> 边界：只写本文件；未改 `scripts/`、`versions/`、`patches/`；未 commit、未发信、未碰设备。
> 输入：`.pi/plans/2026-12-06-第三十七轮/PLAN.md`（lane 表 + R1 任务要点）、
> `reports/bot-review-mid-coverage-r36-20261206.md` §6/§8 类 C。
> 判据（题面）：四选一 = **已投**（MID + lore `t.mbox.gz` 200，或发送日志 `Result: 250` 原话）/
> **未投**（自述原话 + file:line）/ **拆件随某大系列投**（指明系列 + 该系列 MID）/ **不可判**（缺什么）。
> lore 请求：本轮共 **约 23 次**（7 次 `t.mbox.gz` + 13 次搜索 + 3 次页面/API 试探），全部串行、间隔 ≥2 s，**0 次 429**。

## 0. 结论表（一屏）

| # | 系列 | 结论 | 关键证据 |
|---|---|---|---|
| 1 | `camss-drop-contiguous-20261113` | **未投** | 目录只有 1 枚 `.patch`（无 README/无 MID/无发送日志）；`archive/20261219-reports-old/upstream-backlog-audit-20261129.md:77`「**不单独投**」；lore 侧 `linux-media` 搜 `DMA-contiguity` 只命中 2026-10-31 那两封，`camss d:20261113..20261207` 无我方件 |
| 2 | `camss-icc-20261031` | **未投**（有意的归属决策） | `archive/20261219-reports-old/camss-icc-table-fix-20261031.md:18`「**这是给 Hangxiang 系列的素材，不由我方投递**」；`archive/20261219-reports-old/patch-delivery-audit-20261107.md:65`「未投（有意决策）」；lore 三处搜索（linux-devicetree `voted interconnect` / linux-media `require only the voted` / linux-arm-msm `drop the camss interconnect`）**全 0 命中** |
| 3 | `dispcc-reset-v2-20261113` | **拆件随 `m8-mdss-v4-20261113`** 投（本目录零发信） | `dispcc-reset-v2-20261113/README.md:4`「零发信、零设备动作」+ `:11`「这个 v2 形状**已经投出去了**——就是 2026-11-13 的 `drm/msm/mdss` **v4** 三连」；v4 的 cover MID `cover.1794558882.git.xiaqinghuan@mail.ustc.edu.cn` → lore **200**，`out/mail-20261113/send-mdss-v4.log` **4×`Result: 250`** |
| 4 | `m3-1-v5-dt-resend-20261102` | **已投** | MID `179359806935.413510.7108025505776923330@mail.ustc.edu.cn` → lore **200**（7 948 B）；`archive/topics/upstream/upstream-status-20261105.md:42`「11-02（05:40Z）dwc3 `v5 1/2` 单封重投 … 在档」；Krzysztof 的回信 `20261102-armored-arcane-serval-43faf4@quoll` 以它为 `In-Reply-To` |
| 5 | `m3-4-2026-10-13` | **拆件随 `novatek-nt36536-panel-v2-20261201`** 投（本目录从未单独投） | 4 枚补丁 body 与 v2 的 `2/4…5/4` 逐字节同（差异仅 `index` 缩写与签名）；v2 MID `20261201103915.3503057-2` → lore **200**；lore `dri-devel` 最早 nt36536 40Hz 件 = **2026-12-01**，无 10-13 件 |
| 6 | `phoc-im-keyboard-grab-2026-10-18` | **已投**（上游 GitLab MR，已 merged） | `gitlab.gnome.org` commit **`bb1f7465`**：`author_name: Xu Qianhui`、`Part-of: …/phoc/-/merge_requests/820`、committed **2026-10-26T15:01:08+01:00**；README:3 的「MR 待推送」已过期 |
| 7 | `wcn7861-bt-driver-20261205` | **已投**（作为 `wcn7861-bt-20261205` 的 **2/2**） | `wcn7861-bt-20261205/SENT.md:18` 2/2 MID `20261205015945.1695359-3-xiaqinghuan@mail.ustc.edu.cn`、`:12`「`Result: 250` × 3」；该 MID → lore **200**（15 206 B） |
| 8 | `wl2868c-driver-20261028` | **未投**（该版；驱动内容后来随 v3 2/3 出） | lore `linux-devicetree wl2868c d:20261025..20261101` 只有 `[PATCH v2]` **单枚 binding**（2026-10-28T12:04:42）、`[PATCH v3 0/3]`、`[PATCH v4 0/4]`，**没有** `[PATCH v2 0/2]` 加驱动；`archive/20261219-reports-old/patch-delivery-audit-20261107.md:75`「driver 系列该版未投；被后续 v5/v6/v9 取代」 |
| 9 | `m-gic-its-claim-20261024` | **已投**；题面那个 404 MID 是 **dry-run 预生成值，记错来源已定位** | 正确 MID = `20261024075856.835932-1-xiaqinghuan@mail.ustc.edu.cn` → lore **200**（10 846 B）；`20261024073343.795643-1-…` → lore **404**，它的出处是 `README.md:42`「门 7 投递 dry-run … **预生成** Message-ID」（不是实发） |

## 1. 逐条详证

### 1.1 `camss-drop-contiguous-20261113` → 未投

- 目录面：`ls` 只有 `0001-media-camss-drop-the-DMA-contiguity-requirement-on-c.patch`；`grep -E 'Message-I[dD]'`
  = **0 命中**；无 `README.md`、无 `SENT.md`、无 `logs/`。
- 项目口径：`archive/20261219-reports-old/upstream-backlog-audit-20261129.md:77` 原文
  「两目录**无 README** | 补 README + 并入 camss 主体线，**不单独投**」（同格点名 `camss-icc-20261031`）。
  同文件 `:248` 再次点名「`camss-icc` / `camss-drop-contiguous`（依赖尚不存在的 `sm8750_resources`）」。
- lore 面（阴性证据，两发）：
  - `https://lore.kernel.org/linux-media/?q=%22DMA-contiguity%22` ⇒ 仅 2 条，均 **2026-10-31**
    （`[PATCH v2 0/2] media: camss: CSID power-on unwind and VFE stream handling` 及其回信）；
  - `https://lore.kernel.org/linux-media/?q=camss+d%3A20261113..20261207` ⇒ 首页 10 条**全是他人的**
    camss 线程（allan、Hangxiang v4/v8 等），无 `xiaqinghuan@mail.ustc.edu.cn` 的 camss 件。
- 判定：**未投**。置信 high（三面一致：无本地记录 + 项目明写不单独投 + 归档侧 0 命中）。
- 备注（判读，不是证据）：`archive/20261219-reports-old/git-tree-audit-20261113.md:137` 显示本地有分支 `camss/drop-contiguous-20261113`
  —— 说明件是**在本地树上做的**，与「未投」不矛盾。

### 1.2 `camss-icc-20261031` → 未投（有意决策）

- `archive/20261219-reports-old/camss-icc-table-fix-20261031.md:18`：「| 归属 | **这是给 Hangxiang 系列的素材，不由我方投递**
  （enable 系列整体归他；我方只发 fix-only 的 camss 0/2） |」；`:29-30` 只给「应用顺序（在 Hangxiang 的 enable 系列之后）」，
  即设计成给别人的素材，不是自己的投递件。
- `archive/20261219-reports-old/patch-delivery-audit-20261107.md:65`：「| `camss-icc-20261031/` | 归属 Hangxiang，**不投递** | 未投（有意决策） | `TASKS` §7 M4 行；`archive/20261219-reports-old/camss-icc-table-fix-20261031.md` |」。
- lore 三发全 0 命中（判据：lore 查询无结果时返回 404 —— 本轮用已知无结果串 `zzqqxxnotaword` 校正过这一行为）：
  - `linux-devicetree?q="voted interconnect"` ⇒ 404/0；
  - `linux-media?q="require only the voted"` ⇒ 404/0；
  - `linux-arm-msm?q="drop the camss interconnect"` ⇒ 404/0。
- 判定：**未投**。置信 high。

### 1.3 `dispcc-reset-v2-20261113` → 拆件随 `m8-mdss-v4-20261113` 投

- 本目录自述：`README.md:4`「> 零发信、零设备动作；基线 `gh/master` = `9d66f26fef`（7.4-rc3 线），门禁在 `/tmp/g74` 做。」
- 内容去向：`README.md:11`「2. 这个 v2 形状**已经投出去了**——就是 2026-11-13 的 `drm/msm/mdss` **v4** 三连」；
  `:41`「已作为 **mdss v4 2/3** 投出（patchwork `14931324`，state 现 `superseded`，v4 顶替）」。
- 接收系列的硬证据：`archive/topics/patches-upstream/m8-mdss-v4-20261113/README.md:1`「# M8 mdss v4（2026-11-13，**已发送**）」、
  `:14`「投递：`out/mail-20261113/send-mdss-v4.log`（4 × `Result: 250`），新线程 `--thread`」；
  `out/mail-20261113/send-mdss-v4.log` 内 `grep -c 'Result: 250'` = **4**，`Date: Fri, 13 Nov 2026 16:36:12 +0800`，
  cover `Message-ID: <cover.1794558882.git.xiaqinghuan@mail.ustc.edu.cn>`（`:37`）→ lore `t.mbox.gz` **200**（21 130 B）。
- 形态差（我做的机械比对，`diff` 三对补丁的 body）：本目录 3 枚与 v4 的 1/3…3/3 **同源但不等**，
  差异 = v4 按 Dmitry 要求删掉 RSCC（`README.md:45` 亦自述「唯一差别是我方 10-29 版把 RSCC 也列进 DT，而 v4 已按 Dmitry 要求删掉 RSCC」）。
- 判定：**拆件随 `m8-mdss-v4-20261113` 投**（cover MID `cover.1794558882.git.xiaqinghuan@mail.ustc.edu.cn`）。
  置信 medium-high：内容归属有双方自述 + 机械 diff，但**逐字节不同一份**，所以不能按「已投」记账。

### 1.4 `m3-1-v5-dt-resend-20261102` → 已投

- MID `179359806935.413510.7108025505776923330@mail.ustc.edu.cn` → `https://lore.kernel.org/all/<MID>/t.mbox.gz` **200**，7 948 B。
- 回读记录：`archive/topics/upstream/upstream-status-20261105.md:42`
  「| **11-02**（05:40–06:06Z） | dwc3 `v5 1/2` 单封重投 + M8 `v3 0/3` + wl2868c `v5 0/4` + 3 封回信 | 1 + 4 + 5 + 3 |
  `179359806935.413510…`、… | [234]–[247] | 在档 …|」（[nnn] = Sent Items 序号回读）；
  `archive/20261219-reports-old/patch-delivery-audit-20261107.md:45`「1/2 binding 单封已投 2026-11-02 05:40Z | MID `179359806935.413510…`；`reports/mail-send-20261102-b5-m3dt.md`（Sent[235] 回读）」。
- 第三方落档：本地 mbox 缓存里 Krzysztof Kozlowski 的回信 `Message-ID: <20261102-armored-arcane-serval-43faf4@quoll>`
  `In-Reply-To: <179359806935.413510.7108025505776923330@mail.ustc.edu.cn>`，正文抬头
  「On Mon, Nov 02, 2026 at 01:41:09PM +0800, Qianhui Xu wrote: > Resending only 1/2 …」。
  同时 patchwork 侧 `reports/artifacts/b17-20261117/pw-summary.json` 第 12 项：
  `latest_date = 2026-11-02T05:41:09`，projects = `devicetree / linux-arm-msm / linux-usb`，`instances = 3`。
- 未取到的东西（如实写明）：`reports/mail-send-20261102-b5-m3dt.md` **现已不在仓内**（`ls reports | grep m3dt` = 0 命中），
  所以本轮**没有**「`Result: 250`」那句原文；结论靠 lore 200 + Sent Items 回读台账 + 第三方回信三面支撑。
- 判定：**已投**。置信 high。

### 1.5 `m3-4-2026-10-13` → 拆件随 `novatek-nt36536-panel-v2-20261201` 投

- 本目录从未单独投：README（`:1-17`）只有 series 表 + 门禁 + 收件人，**无状态行、无 MID、无 send 日志**；
  `archive/20261219-reports-old/patch-delivery-audit-20261107.md:67`「| `m3-4-2026-10-13/` | 无状态行 | 备料封存 |」。
- lore 侧面：`https://lore.kernel.org/dri-devel/?q=novatek-nt36536+40Hz` 首页最早条目 = **2026-12-01**
  （`[PATCH 0/4] … 20261201091454`），**没有 2026-10-13 的 4 枚**。
- 机械同一性（我跑的）：把 4 枚 `.patch` 的 `diff --git` 之后整段与新系列 `v2-0001…v2-0004` 逐对 `diff`，
  差异只有两处 —— `index 8bd1256501..` vs `index 8bd1256501680..`（缩写长度）与文末 `-- \n2.53.0` 签名，**代码体一致**。
- 接收系列的硬证据：`20261201103915.3503057-2-xiaqinghuan@mail.ustc.edu.cn`（v2 1/4）→ lore **200**（13 538 B）；
  整串 `-1`（0/4 cover）…`-5`（4/4）在 `reports/artifacts/b17-20261117/pw-summary.json`/本地缓存 mbox 里齐备；
  v3（`20261202090911.3987891-1..5`）为后续重投。
- 判定：**拆件随 `novatek-nt36536-panel-v2-20261201` 投**（MID `20261201103915.3503057-2..5`）。置信 high。

### 1.6 `phoc-im-keyboard-grab-2026-10-18` → 已投（上游 GitLab，已 merged）

- 件本身：`0001-input-method-relay-Fix-NULL-deref-in-keyboard-grab-d.patch`（无 `Message-ID`，GitLab 件本就没有）。
- 硬证据（GitLab API 直取单个 commit，`curl https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/repository/commits/bb1f7465`）：

```json
{"id":"bb1f7465c8dc333e91c69c8052e852aa8a584200","created_at":"2026-10-26T15:01:08.000+01:00",
 "title":"input-method-relay: Fix keyboard-grab NULL deref",
 "message":"… Signed-off-by: Xu Qianhui <xuqianhui1001@mail.ustc.edu.cn> Part-of: <https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/820>",
 "author_name":"Xu Qianhui","committer_name":"Guido Günther","committer_email":"agx@sigxcpu.org"}
```

- 交叉印证（本仓）：`TASKS/next/T60.md:7`「我方提交进上游 = **phoc 1 条**（`bb1f7465 input-method-relay: Fix keyboard-grab NULL deref`，
  2026-10-26，已随 **v0.59.0** 发布、NEWS Contributors 列 Qianhui）」；`TASKS/next/T79.md:19`「**3368（phoc!820 merged）**」。
- 判定：**已投**（MR `!820`，commit `bb1f7465`，作者 = 本方 `xuqianhui1001@mail.ustc.edu.cn`）。置信 high。
- 例外说明：这**不是**内核邮件列表投递，lore 无从核 —— 判据换成 GitLab commit 元数据（题面允许「发送日志原话」等价面：
  此处 = 上游 commit 的 `Part-of` 指向本 MR，且作者/邮箱与本仓补丁一致）。

### 1.7 `wcn7861-bt-driver-20261205` → 已投（作为 `wcn7861-bt-20261205` 的 2/2）

- 同一枚补丁：`diff` 两文件 `---` 之后整段，差异只有 `wcn7861-bt-driver-20261205` 多出的 5 行
  `*** AI-assistance disclosure ***` 块（v1 单枚形态），代码体一致。
- 发送记录：`patches/upstream/wcn7861-bt-20261205/SENT.md:12`「`bash SEND.sh --yes` ⇒ **`Result: 250` × 3**（原文 `logs/sent-20261205T015945Z.txt`）」、
  `:18`「| 2/2 driver | `20261205015945.1695359-3-xiaqinghuan@mail.ustc.edu.cn` |」；
  台账 `versions/send-log.tsv:44`（`2026-12-05T01:59:43Z wcn7861-bt-20261205 … 3 <20261205015945.1695359-1-…>`）。
- 归档：`20261205015945.1695359-3-…` → lore `t.mbox.gz` **200**（15 206 B）。
- 判定：**已投**。置信 high。

### 1.8 `wl2868c-driver-20261028` → 未投（该版）；驱动内容首见于 v3 2/3

- 该目录形态：`0000-cover-letter.patch`（`[PATCH v2 0/2] regulator: wl2868c: add the WL2868C camera PMIC`，Date 20:27:07）
  + `0001`（19:58:32）+ `0002`（20:20:06），**无 README/SENT/logs**、无 `Message-ID`。
- 归档侧的阴性证据（判据最硬的一条）：`https://lore.kernel.org/linux-devicetree/?q=wl2868c+d%3A20261025..20261101`
  的 20 条里，10-28 只有**单枚** `[PATCH v2] regulator: dt-bindings: willsemi,wl2868c: add the WL2868C camera PMIC`
  （`20261028120442.99375-1`，lore 200，5 章 63 549 B），随后是 `[PATCH v3 0/3]`（`20261031034300.272730-1`）与 `[PATCH v4 0/4]`
  —— **不存在 `[PATCH v2 0/2]` 这一串**。
- 本仓交叉：`archive/topics/patches-upstream/wl2868c-20261028-v2/` **只有** `0001-regulator-dt-bindings …patch` 一枚
  （= 那封单枚 binding），与该 cover「Patch 1 是今天早些时候单独发出的 v2」逐条对上
  （`out/mail-20261028/wl2868c-driver/cover-letter.txt:8-11` 引用 `<20261028120442.99375-1…>`）。
- 台账口径：`archive/20261219-reports-old/patch-delivery-audit-20261107.md:75`「| `wl2868c-driver-20261028/` | 无 README | driver 系列该版未投；被后续 v5/v6/v9 取代 | `reports/mail-triage-20261030.md:164`「未投」 |」。
- 驱动内容后来确实出去过：`[PATCH v3 2/3] regulator: willsemi,wl2868c: add the WL2868C camera PMIC driver`
  = `20261031034300.272730-3`（2026-10-31T03:43:04Z，在档）。但**未做逐字节比对**，所以只作说明、不作「拆件」结论。
- 判定：**未投**（指本目录这一版）。置信 high。

### 1.9 `m-gic-its-claim-20261024` 的 MID 查证

三道题要分开答：

| 问题 | 答案 | 证据 |
|---|---|---|
| 该系列投没投？ | **已投**（2026-10-24 15:58 +0800，用户批准） | `README.md:69-70`「`git send-email`（USTC 通道）**已发**，SMTP `Result: 250`；Message-ID **`<20261024075856.835932-1-xiaqinghuan@mail.ustc.edu.cn>`**」；lore `t.mbox.gz` **200**（10 846 B）；`out/mail-20261029/lore-archive.txt` 该 MID 行首列 = `y`，Subject = `[PATCH] irqchip/gic-v3-its: Claim LPI tables inherited across kexec on DT` |
| `20261024073343.795643-1` 是什么？ | **`git send-email --dry-run` 预生成的 Message-ID**，不是实发值 ⇒ 题面「README 记的 MID」这句其实是**把门禁记录当成了投递记录** | `README.md:42`「| 7 投递 dry-run | `git send-email --dry-run --confirm=never` | `Result: OK`，**预生成** `Message-ID: <20261024073343.795643-1-…>` |」—— 原文自己就写了「预生成」；lore 该 MID **404**（与 dry-run 不真发一致） |
| 后续状态 | **已撤回**（2026-10-26，Marc Zyngier 否方案） | `TASKS/UPSTREAM.md:76`（M9-收口）「✅ **已撤回（2026-10-26，长期规划取舍）**」，撤回回信 MID `179301488974.13269.12823732532276833194@mail.ustc.edu.cn`（`In-Reply-To` Marc 原件，Sent Items [151] 回读）；`archive/20261219-reports-old/patch-delivery-audit-20261107.md:49`「已投；10-26 已撤回」 |

⇒ **正确 MID = `20261024075856.835932-1-xiaqinghuan@mail.ustc.edu.cn`**（lore 200）。
建议 L0 顺手把 `README.md:42` 那行改成「dry-run 预生成 MID（**未投递**，勿用作归档判据）」，并在 L1 状态行补「2026-10-26 已撤回」——
但**本轮不改**（R1 写边界只有本文件）。

## 2. 矛盾 / 缺失证据（不静默消化）

1. **phoc 的状态行与事实相反，且仓内两份文档互相矛盾**：
   - `patches/upstream/phoc-im-keyboard-grab-2026-10-18/README.md:3`「状态：**补丁已写好、已上机验证；MR 待推送**」；
   - `archive/20261219-reports-old/doc-ime-scope-audit-20261111.md:103`「上游侧该修复已进 0.59~rc1（`bb1f7465`，**2026-11-08**），我们那份 MR 仍「待推送」」；
   - `TASKS/next/T60.md:7`「2026-10-26，已随 v0.59.0 发布」；
   - **上游事实（GitLab API）**：`bb1f7465` committed **2026-10-26T15:01:08+01:00**，作者 = 本方，`Part-of !820`。
   ⇒ 结论：README 与 doc-ime-scope-audit 都**过期**（前者停在 10-18，后者在日期上写 11-08）。本轮按上游元数据判「已投」。
2. **m-gic README 缺「已撤回」**：`archive/20261219-reports-old/code-style-and-duty-overlap-audit-20261030.md:249`（C-03）已指出
   「系列 README **全文 0 处**提到「被否 / 撤回 / Marc Zyngier」」，本轮复核仍成立（`grep -n '被否\|撤回\|Zyngier' patches/upstream/m-gic-its-claim-20261024/README.md` = 0 命中）。
3. **`reports/mail-send-20261102-b5-m3dt.md` 缺失**：m3-1 的重投报告被 `archive/20261219-reports-old/patch-delivery-audit-20261107.md:45` 引用，
   但当前 `reports/` 里没有该文件 ⇒ m3-1 的「Result: 250」原话无法从仓内取到（本轮用 lore 200 + Sent Items 台账替代）。
4. **`wl2868c-driver-20261028` 的驱动补丁与 v3 2/3 是否逐字节同 —— 未核**（本版无发送，核它不影响结论；若 L0 想按「拆件」记账需另做一次 diff）。
5. **`dispcc-reset-v2-20261113` 与 mdss v4 不是同一份文件**（RSCC 差异，见 §1.3）：按「拆件随大系列」记账时必须带这句限定，
   不能写成「同件已投」。
6. 类 C 名单本身有一处口径偏差（供 W1 参考，不属 R1 判读）：这 8 条里 **2 条其实有明确的外部归档件**
   （`m3-1-v5` 已投、`wcn7861-bt-driver` 作为 2/2 已投），**1 条是 GitLab 已合并**（phoc）——
   即「无 MID、目录里也没有自述证据」这个描述对它们是**目录内证据缺失**，不是「事实不明」。

## 3. 需要 L0 去登记 `--record` 的清单

`versions/send-log.tsv` 现状：56 条事件，最早 `2026-11-17`（台账是 11-17 起回填的），之后有若干 `manual` 行补历史件。
按「已确证真发、但台账无行」筛，**只有 2 条**需要 L0 补登（都属历史件，登与不登都不影响当前频率闸，但影响台账完整性）：

| 系列 key | 建议 utc | 封数 | keys（域/列表） | 证据 |
|---|---|---|---|---|
| `m3-1-v5-dt-resend-20261102` | `2026-11-02T05:40:00Z` | 1 | `devicetree@vger.kernel.org,linux-usb@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org` | `archive/topics/upstream/upstream-status-20261105.md:42`；MID `179359806935.413510…` lore 200 |
| `m8-mdss-v4-20261113` | `2026-11-13T08:36:12Z` | 4 | `devicetree@vger.kernel.org,dri-devel@lists.freedesktop.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org` | `out/mail-20261113/send-mdss-v4.log`（`Date: Fri, 13 Nov 2026 16:36:12 +0800`，4×`Result: 250`，`:37` cover MID） |

**无需登记**：`wcn7861-bt-driver-20261205`（已含在 `versions/send-log.tsv` 的 `wcn7861-bt-20261205` 行，2026-12-05T01:59:43Z）；
`camss-drop-contiguous`、`camss-icc`、`wl2868c-driver-20261028`（均未投）；
`dispcc-reset-v2`（随 m8-mdss-v4，登 mdss 那条即可）；`m3-4`（随 novatek v2，已在台账 `2026-12-01T10:39:11Z` 行）；
`phoc`（GitLab，非邮件台账口径）；`m-gic`（2026-10-24，已远超频率窗，且 README 记的是 dry-run MID，**不建议**用 404 值登）。

## 4. 成本 / 本轮 lore 请求账

| 项 | 读数 |
|---|---|
| `t.mbox.gz` 复核 | **7 次**（200 ×6：m-gic 正确 MID / m3-1 重投 / wcn7861 2/2 / mdss v4 cover / nt36536 v2 1/4 / wl2868c 单枚 v2 binding；**404 ×1**：m-gic dry-run MID） |
| lore 搜索 | **13 次**（`linux-devicetree`×6、`linux-media`×4、`linux-arm-msm`×1、`dri-devel`×2）；**其中 5 次返回 404 = 0 命中**（含 1 次无意义串对照 `zzqqxxnotaword`，用于确认「404 ⇔ 该 inbox 无结果」这条判据） |
| GitLab API | 2 次（commit `bb1f7465` 成功；`merge_requests/820` 返回 406，改由 commit 的 `Part-of` 取证） |
| 限速 | 全部串行，≥2 s/请求；无 429 |

## 5. 复现命令

```bash
# 1) MID 在档否（唯一判据；页面状态码不可用）
for m in 20261024075856.835932-1-xiaqinghuan@mail.ustc.edu.cn \
         20261024073343.795643-1-xiaqinghuan@mail.ustc.edu.cn \
         179359806935.413510.7108025505776923330@mail.ustc.edu.cn \
         20261205015945.1695359-3-xiaqinghuan@mail.ustc.edu.cn \
         cover.1794558882.git.xiaqinghuan@mail.ustc.edu.cn \
         20261201103915.3503057-2-xiaqinghuan@mail.ustc.edu.cn ; do
  printf '%s -> ' "$m"; curl -s -o /dev/null -w '%{http_code}\n' \
    "https://lore.kernel.org/all/$m/t.mbox.gz"; sleep 2
done

# 2) 阴性证据（404 = 该 inbox 无此结果；先跑无意义串做对照）
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-devicetree/?q=zzqqxxnotaword'   # 期望 404
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-media/?q=%22DMA-contiguity%22'
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-devicetree/?q=wl2868c+d%3A20261025..20261101'

# 3) phoc 上游件（GitLab）
curl -s 'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/repository/commits/bb1f7465' | jq -r '.author_name,.message'

# 4) 拆件同一性（m3-4 vs novatek v2；wcn7861 driver vs 2/2）
diff <(sed -n '/^diff --git/,$p' patches/upstream/m3-4-2026-10-13/0001-*.patch) \
     <(sed -n '/^diff --git/,$p' patches/upstream/novatek-nt36536-panel-v2-20261201/v2-0001-*.patch)

# 5) 发送日志原话
grep -c 'Result: 250' out/mail-20261113/send-mdss-v4.log      # 4
grep -n 'Message-ID\|2/2 driver' patches/upstream/wcn7861-bt-20261205/SENT.md
```
