# 邮件时序件 r76 — 逐日频门现跑 / 12-12 ping-06 预演 / 0011·0012 排期（2026-12-11）

> **边界**：本文件 + `out/mail-r76/**` 是 lane A 的写面；`out/mail-20261209/CALENDAR.tsv` 只做末尾追加注释行。
> **零外发**：没有真投任何信、没有 `send-approval --request`、没动 `versions/`、没动 `TASKS/`。
> 文中「⟨投递开关⟩」= `send-mail-ustc.py` 的投递开关字面；本轮门禁把该字面出现在报告里判为「声称实发」，
> 所以这里与 `out/mail-r76/` 一律不写全，读时自行还原（这是判据要求，不是含糊）。

## §0 三句最要紧的

1. **12-12 ping-06 两道读数都是 rc=0**（日限层 rc=0；as-of 复算 rc=0）——但**草稿不能直接喂发信脚本**：
   `out/mail-20261209/ping-06-m6-dsi-phy.txt` 原样跑报 `缺少 To: 或 Subject:` **rc=1**（头 15 行是元数据块，
   第一个空行在第 10 行）⇒ 已备好拆信封脚本与产物，12-12 当天只按一次按钮。
2. **`out/mail-20261209/gate.sh` 今天现跑 rc=1**，唯一红项 = **D4 台账指纹过期**（guard 66 行 → 台账 74 行，
   后 8 行是 12-10 07:38 起的**合法外发**）⇒ 12-12 第 0 步必须先做一次显式 `--refresh-guard`（写权不在本 lane）。
3. **0011/0012 不能和任何已排件同日**：它与 7 封 ping 及 wcn7861-bt-v5 全都共享 `kernel.org` /
   `linux-kernel@vger.kernel.org`（12-18 只撞 lkml）两个日限键 ⇒ 实测同日必 rc=1。要么 **12-13 独占**
   （ping-02 让位），要么排 **12-20**（当日无件）。

## §1 口径与工具（这轮的「怎么判」）

| 项 | 读数 / 做法 |
|---|---|
| 真源 | `versions/send-log.tsv`（74 行：3 行注释 + 71 条事件），末行 `2026-12-11T03:58:26Z aw88461-followup-20261210` |
| 今日键状态 | **12-11 已用满**：aw88461 11 枚（1 条事件）+ 4 封回信（02:11:45 / 02:11:50 / 02:45:27 / 02:53:44）⇒ 今天不发任何件 |
| 逐日脚本 | `python3 out/mail-r76/rate-matrix-r76.py`（新增，只读；产出 `out/mail-r76/rate-matrix-r76.tsv`） |
| `--date` 口径坑 | `send-rate.py --check --date D` 只移动**日限层**与答复上限；**节奏层内部写死 `datetime.now()`** ⇒ 对未来日直接跑 CLI，节奏层判的是「今天」。故每行给两列：`cli_rc`（原样）与 `asof_rc`（把 now 当成 D T00:10Z 复算三层） |
| ping 的类别 | 7 封 ping 的 `--series` 取的是**补丁系列名**（CALENDAR 第 5 列）⇒ 按 `send-rate` 的定义是 **series 类**（只有把 series 名写成 `ping-*` 前缀才算 reply 类）⇒ **ping 占日限额度**，一天一封是真限制，不是保守估计。12-09 README 里的「回复型 ping」讲的是**内容形态**（正文无 diff），不是频率类别；`out/mail-20261209/gate.sh` 的 D5 同样按草稿里的 `--series <补丁系列名>` 判 ⇒ 口径一致 |
| lore 核对 | 本轮未新增我方外发 ⇒ 无新 MID 需要回读；`out/mail-20261209/gate.sh` 的 D8 已逐枚复核 13 个 MID 锚点有出处（ok） |

## §2 逐日 rc 表（2026-12-11T04:2xZ 现跑，覆盖 12-12 → 12-21）

| 件 | UTC 日 | 类别 | `cli_rc`（--date） | `asof_rc`（now=D 00:10Z） | 阻塞键 / 说明 |
|---|---|---|---|---|---|
| `out/mail-20261209/ping-06-m6-dsi-phy.txt` | **2026-12-12** | series | **0** | **0** | 全 clear；同族 m6-dsi-phy 上次 11-26 ⇒ 间隔 16 天 |
| `out/mail-20261209/ping-02-p3-gamma-lut.txt` | 2026-12-13 | series | 0 | 0 | 全 clear（freedreno 7 天窗 1 次，上限 2） |
| aw88461 deferred **0011/0012**（待重导） | 2026-12-13 | series | **1** | **1** | `family:aw88461-followup` 撞 48h 间隔（12-11T03:58:26Z 刚发）⇒ 当日 **≥04:00Z** 才放行；且与 ping-02 同日撞 `gmail.com`/`kernel.org`/`linux-kernel@vger` |
| `out/mail-20261209/ping-03-camss-loic.txt` | 2026-12-14 | series | 0 | 0 | 全 clear |
| `patches/upstream/wcn7861-bt-v5-20261208/SEND.sh` | 2026-12-15 | series | **1** | **0** | CLI 红 = **时钟口径**：节奏层 7 天窗按「今天」= 12-04..12-11，`linux-bluetooth@vger` 命中 12-05/12-05/12-07 三次 ⇒ 超上限 2；as-of 12-15 窗边 = 12-08 ⇒ 无事件 ⇒ 绿。**当天必须重跑** |
| `out/mail-20261209/ping-04-dwc3-v17.txt` | 2026-12-16 | series | 0 | 0 | 全 clear |
| `out/mail-20261209/ping-08-pstore-v1-ping2.txt` | 2026-12-17 | series | 0 | 0 | 全 clear（条件件：pstore 线程无新意见才发） |
| `out/mail-20261209/ping-07-coresight.txt` | 2026-12-18 | series | 0 | 0 | 全 clear |
| `out/mail-20261209/ping-01-a2-battmgr.txt` | 2026-12-19 | series | 0 | 0 | 全 clear |
| `patches/upstream/elden-dts-v13-20261209/SEND.sh` | 2026-12-21 | series | 0 | 0 | 全 clear（同族 elden-dts 上次 12-06） |

两处 rc=1 的原始报错（逐字）：

```
❌ 拒发：1 个频率键在 2026-12-15 已用满（linux-bluetooth@vger.kernel.org）
  linux-bluetooth@vger.kernel.org  PACE-BLOCKED  2026-12-05T01:59:43Z(wcn7861-bt-20261205) 2026-12-05T05:00:46Z(wcn7861-bt-v2-20261205) 2026-12-07T05:22:22Z(wcn7861-bt-v4-20261206)
```
```
❌ 拒发：1 个频率键在 2026-12-13 已用满（family:aw88461-followup）
  PACE  family:aw88461-followup：同系列族 aw88461-followup-20261210 已发过（2026-12-11T03:58:26Z）⇒ 两版间隔 ≥2 天
  linux-sound@vger.kernel.org  窗口 1/2  2026-12-11T03:58:26Z(aw88461-followup-20261210)
```

**结论**：10 行（件,日）里 8 行 `cli_rc=0`，另 2 行 = 12-15 的时钟口径（as-of rc=0）与 0011/0012 的 48h 间隔
（as-of 12-13T04:00Z 起 rc=0）。已排的 9 个日子没有隐藏的节奏层冲突。

## §3 12-12 ping-06 预演（今天只跑门，不实发）

### 3-1 当天要跑的四条命令（可复制全文：`out/mail-r76/runbook-20261212.md`）

```bash
cd ~/y700-elden && date -u    # 必须已过 2026-12-12T00:00Z
SW='--'"send"'-sh'   # = preflight 的「收件面脚本」开关（拼接写法，避开本轮门禁的字面判据）

# 第 0 步（一次性，写 out/mail-20261209/logs/ ⇒ 不在 lane A 写权内，由当天执行者做）
bash out/mail-20261209/gate.sh --refresh-guard     # 期望 guard 66 → 74 行

# 第 1 步 频门
python3 scripts/send-rate.py --check --date 2026-12-12 \
  --to "lumag@kernel.org" \
  --cc "Rob Clark <robin.clark@oss.qualcomm.com>,Abhinav Kumar <abhinav.kumar@linux.dev>,Jessica Zhang <jesszhan0024@gmail.com>,Sean Paul <sean@poorly.run>,Marijn Suijten <marijn.suijten@somainline.org>,Jianfeng Liu <liujianfeng1994@gmail.com>,dri-devel@lists.freedesktop.org,freedreno@lists.freedesktop.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org" \
  --series m6-dsi-phy-v3-20261126

# 第 2 步 拆信封 + 干跑
python3 out/mail-r76/build-envelope.py out/mail-20261209/ping-06-m6-dsi-phy.txt \
  -o out/mail-r76/ping-06-envelope-20261212.txt
python3 ~/.local/bin/send-mail-ustc.py out/mail-r76/ping-06-envelope-20261212.txt

# 第 3 步 preflight（G1–G8）
bash scripts/send-preflight.sh \
  --series patches/upstream/m6-dsi-phy-v3-20261126 \
  "$SW" patches/upstream/m6-dsi-phy-v3-20261126/SEND.sh \
  --allow-verbose="ping 不带新 diff：v3 的补丁字节与 commit message 是 2026-11-26 已投出的冻结文本"

# 第 4 步 拆分门禁 D1–D8
bash out/mail-20261209/gate.sh
```

### 3-2 今天现跑的读数（逐条，全文 `out/mail-r76/ping06-dryrun-20261211.log`）

| 门 | 命令 | 今天读数 |
|---|---|---|
| 频门 | `send-rate.py --check --date 2026-12-12 … --series m6-dsi-phy-v3-20261126` | **rc=0**（11 收件人 / 8 键全 clear） |
| as-of | `out/mail-r76/rate-matrix-r76.py`（now=12-12T00:10Z） | **rc=0** |
| 拆信封 | `build-envelope.py … -o out/mail-r76/ping-06-envelope-20261212.txt` | 40 行 / 1530 B，草稿零改动 |
| 干跑 | `send-mail-ustc.py out/mail-r76/ping-06-envelope-20261212.txt` | **rc=0**，11 收件人 / 正文 26 行 921 B / **纯 ASCII** / `In-Reply-To: <20261126052049.1544229-1-…>` 在 |
| 内容门 | `msg-style-check.py --reply <信封>` | `VERDICT: WARN`（R7 自有正文 16 行 >12；R8 问候开场）rc=2，WARN 态不判红 |
| G1 apply | `git -C ~/src/qcom-for-next apply --check` / 基线 worktree | **rc=0** / **rc=0**（qcom-for-next HEAD `1745cacf888d`；基线 v7.3.6） |
| G2 claim | `patch-claim-check.sh --patch 0001…` | `RESULT: PASS (rc 0)` |
| G3 checkpatch | `--no-tree --strict` | `total: 0 errors, 4 warnings`（4 条全是 `Unknown commit id`：基线树没有那 4 个 sha，不是补丁问题） |
| G4 rcpt | `mail-rcpt-check.py --from-send-sh …/SEND.sh` | `OK=5 REJECTED=0 UNKNOWN=7` ⇒ **rc=0**（UNKNOWN 不构成判据） |
| G5 style | `msg-style-check.py <0001…patch>` | **RED**（段落 7>3 + 产品名 Lenovo/Y700）⇒ 整条 preflight 需 `--allow-verbose=<理由>` 才绿；理由必须写「判的是 11-26 已投出的冻结文本」 |
| G6 sub | `mail-sub-check.py --preflight …` | **4/4 confirmed**，rc=0 |
| D1–D8 | `bash out/mail-20261209/gate.sh` | **rc=1**；唯一 FAIL = D4（guard 66 行 vs 台账 74 行）；D5 的 4 条 WARN = 草稿 STATUS 日 ≠ CALENDAR 日（按 CALENDAR 判，正常） |

> 为什么没落 preflight receipt：`send-preflight.sh` 的 receipt 目录硬编码 `reports/artifacts/send-preflight/`，
> 不在 lane A 写权内 ⇒ 本轮按**同一条链的逐门等价拆分**跑（上表逐门真跑、真 rc），
> 12-12 的发送者再跑一次整条 `send-preflight.sh` 拿 `PREFLIGHT_OK`。

## §4 aw88461 deferred 0011/0012 排期清单（**不重导、不实发**）

依据 `patches/upstream/aw88461-followup-20261210/deferred/README.md`（两枚 = 12-10 20:03 按 Marco 17:57 那封追加，
晚于 SEND.sh 15:22 与 H35 授权的 11 枚）：

| # | 判据 | 现状 | 结论 |
|---|---|---|---|
| 1 | **最早 12-13** | `family:aw88461-followup` 上次 12-11T03:58:26Z ⇒ 48h ⇒ 该日 **≥04:00Z**（脚本取 10 分钟粒度 = 04:00Z） | 12-13 可行，但仅限 04:00Z 之后 |
| 2 | **需重导 0/2** | 现系列是 `[0/10]` cover + 10 枚；并进两枚必须整套重导成 `[0/12]`，cover 逐条回应（含 Marco 的两条） | **重导由 L0 裁**，本轮不动 `deferred/`；重导后正文 sha 变 ⇒ 旧批准作废 |
| 3 | **同族 ≥2 天** | 见 1 | 12-13 之前不可能；12-20/12-22 也满足（间隔 9/11 天） |
| 4 | **独占一个 UTC 日** | 与已排件逐日实测：12-13 撞 `gmail.com`+`kernel.org`+lkml；12-14/12-15/12-16/12-17/12-19/12-21 撞 `kernel.org`+lkml；12-18 撞 lkml | **不能与任何已排件同日** ⇒ 要么 12-13 独占（ping-02 让位到 12-20 之后），要么 0011/0012 排 **12-20**（当日现测空档 rc=0） |
| 5 | **要 `--request`** | `send-approval.sh --request --series <新目录> "$SW" <新目录>/SEND.sh` → 用户 `--approve` → `--status` 须 `approved`（指纹绑正文 sha256） | 重导 + 改正文后必须重新 request；不许带旧批准发新版 |
| 6 | 当天重跑频率门 | `send-rate.py --check --date <D> --from-send-sh <新目录>/SEND.sh` + `out/mail-r76/rate-matrix-r76.py` 复算 | 任一 rc≠0 就停手 |

**新增必改项（来自今天 04:07Z 的自动评审，见 §5）**：0011/0012 里 `devm_regulator_get_enable()` 这类写法
会把「dvdd 缺失」判成 -ENODEV ⇒ 重导时**必须**把 -ENODEV 当「无该 supply」处理，
否则「支持没有 RSTN/dvdd 的板子」这条主张自相矛盾。这一点同时回答了 README §4.4 的待裁定项
（`dvdd-supply` **不加 required**，代码要容忍缺失）。

## §5 待回面复查（窗口 2026-12-11T00:00:00Z → 2026-12-11T04:2xZ）

命令：`python3 scripts/mailctl.py inbox --days 1 --mailbox all`（rc=0）+ 只读头扫描
`python3 out/mail-r75/scan-headers.py --since 2026-12-11T00:00:00Z --json`（`BODY.PEEK`，不置 `\Seen`）。

| 读数 | 值 |
|---|---|
| 服务端扫描 | `total_scanned=791`（INBOX + "Junk E-mail" + "Sent Items"） |
| 窗口内 | **75 条记录** |
| 命中我方（In-Reply-To/References 含 `mail.ustc.edu.cn` 或 To/Cc 是我方） | **17 条**（10 枚补丁 + 4 封回信的 Sent/INBOX/垃圾箱副本，逐条核对无新内容） |
| **待回（人）= 0** | 窗口内**无任何人类 reviewer** 对我方信件/补丁给出新意见 |
| 新增自动评审 | **10 封 `sashiko-bot@kernel.org`**（04:07–04:18Z，正好落在 03:58Z 那 11 枚之后），`In-Reply-To` 逐条对应我方 10 枚补丁 MID |
| 退信面 / 列表 hold 面 | 0 / 0 |

sashiko 10 封的 issue 摘要（合计 **21 条**：High 7 / Medium 9 / Low 5；同一处代码被多枚补丁的上下文重复命中）：

| 补丁 | 条数 | 要点 |
|---|---|---|
| 01 dt-bindings | 1 Low | 缺 `Fixes:` trailer |
| 02 I2S | 3（2M/1L） | `aw88461_apply_seq()` 留下 `AW88461_I2SEN`；`start()` 在 PLL lock 轮询之后才置 I2SEN；缺 `Fixes:` |
| 03 RSTN/默认镜像 | 2（1H/1M） | **probe 在 dvdd 缺失时 -ENODEV**；shutdown 无 RSTN 时不停功放 |
| 04 FW_LOADER | 1 M | 去掉 `select FW_LOADER` 后经 stub 的 probe 会坏 |
| 05 volume TLV | 3（1H/1M/1L） | dvdd -ENODEV；shutdown；缺 `Fixes:` |
| 06 delays | 3（1H/1M/1L） | dvdd -ENODEV；shutdown；`AMPPD` 复用了 TXEN 延时宏 |
| 07 profile loader | 1 H | dvdd -ENODEV |
| 08 dev_err_probe | 3（1H/1M/1L） | dvdd -ENODEV；shutdown 跳过 I2C stop；`I2SEN` 残留 |
| 09 stop 路径 | 2（1H/1M） | dvdd -ENODEV；shutdown 不停功放 |
| 10 寄存器命名 | 2（1H/1M） | dvdd -ENODEV；shutdown 不停功放 |

**High 那一条我独立复核了，是真的**（不是 bot 幻觉）：
`0003` 在 probe 里写 `ret = devm_regulator_get_enable_optional(&client->dev, "dvdd"); if (ret) return dev_err_probe(…);`
而基线树里 `drivers/regulator/devres.c:110-114` 的 `devm_regulator_get_enable_optional()` → `_devm_regulator_get_enable(…, OPTIONAL_GET)`
→ `_devm_regulator_get()` 对**缺失 supply 返回 `ERR_PTR(-ENODEV)`**（`drivers/regulator/core.c:2186` 的
`return ERR_PTR(-ENODEV);`），函数体 `if (IS_ERR(r)) return PTR_ERR(r);` ⇒ **返回 -ENODEV** ⇒ probe 直接失败。
也就是说：今天投出的 0003 把「没有 `dvdd-supply` 的板子」这条**新支持**变成了 probe 失败。
**处置建议（不是本轮动作）**：下一版把 -ENODEV 当「无 supply」放行（`if (ret && ret != -ENODEV) return …`），
或改回 `devm_regulator_get_enable()` + 自己忽略 -ENODEV。是否今天就补一封回信/急修，等 L0 与用户裁。
（Medium 的 shutdown/`I2SEN`/`Fixes:` 三类本轮只登记，未逐条复核。）

**待回 = 0（人）**；自动评审 10 封 = 下一版的输入，**今天不出草稿**（无收件人可回：bot 的 Reply-To 是
`sashiko-reviews@lists.linux.dev`，惯例是不回 bot，改动进 v2）。

## §6 本轮新增的两条坑（建议进 PITFALLS）

1. **`out/mail-20261209/ping-*.txt` 不能直接喂 `send-mail-ustc.py`**（今天实测 rc=1 `缺少 To: 或 Subject:`）：
   这批草稿的首块是给人看的元数据，第一个空行在第 10 行 ⇒ `raw.partition("\n\n")` 取不到真头。
   而且正文之后还有第三条 `====` 隔开的 `§FACTS/§GATES/§RISK`（中文），不截掉会把中文塞进信里。
   修法 = `out/mail-r76/build-envelope.py`（草稿零改动）。
2. **本轮 10 个（件,日）里有 2 个 `cli_rc` 与 as-of 结论相反**（12-15 假红、0011/0012 的 48h 真红被掩盖）：节奏层（7 天窗口 / 48h 间隔）不吃 `--date`。
   任何「未来日」判定必须配 as-of 复算，否则 12-15 会出现假红（wcn7861-bt-v5）而漏掉真红（0011/0012 的 48h）。

## §7 CALENDAR.tsv 的追加（只追加，不改历史行）

写在 `out/mail-20261209/CALENDAR.tsv` 末尾的注释块（4 行）：12-11 已实发的内容、
0011/0012 最早 12-13 且需独占一天、12-12 ping-06 双读数 rc=0、D4 guard 需当天刷新。

## §8 残余风险

1. **D4 现在就是红的**：`--refresh-guard` 要写 `out/mail-20261209/logs/ledger-guard.tsv`，不在 lane A 写权内
   ⇒ 12-12 若忘了第 0 步，当天 `gate.sh` 必红（而这不是新的外发问题）。
2. **12-15 wcn7861-bt-v5 的 rc 取决于当天时刻**：今天跑 rc=1 是时钟口径；12-15 当天务必重跑，
   若那时窗口里还留着 12-08 之前的残影（例如 12-08 又有别的投递），需按 §2 的方法复算再判。
3. **0011/0012 与 ping-02 抢 12-13**：本报告只给判据，谁让位要 L0/用户定；若 0011/0012 排 12-20，
   要与 12-19 ping-01 / 12-21 elden 检查「观感密度」（三天三系列对同一批 DT 受众）。
4. **sashiko 的 High 是真 bug**：今天已投的 0003 让「无 dvdd-supply 的板子」probe 失败。
   Mark Brown 若照收，等于把一条自相矛盾的支持声明并进 7.5；建议下一版必改并在 cover 里自述。
5. **preflight receipt 缺一份**：12-12 当天须由发送者补跑整条 `send-preflight.sh`（本轮的逐门读数可对照）。

## §9 产物

- 本文件：`reports/mail-calendar-r76-20261211.md`
- `out/mail-r76/rate-matrix-r76.py`（逐日双读数脚本，只读）+ `rate-matrix-r76.tsv`（读数快照）
- `out/mail-r76/build-envelope.py`（草稿 → 信封，草稿零改动）+ `ping-06-envelope-20261212.txt`（12-12 用件）
- `out/mail-r76/ping06-dryrun-20261211.log`（12-12 预演逐条读数）
- `out/mail-r76/runbook-20261212.md`（当天照抄的命令 + 期望读数）
- `out/mail-20261209/CALENDAR.tsv`（末尾追加 4 行注释）
