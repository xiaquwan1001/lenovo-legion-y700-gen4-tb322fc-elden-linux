# 邮件频率 + 收件人防重核查（第二十八轮 lane b）— 2026-12-06

> 范围 = 主机侧只读核查 + 只新增工具：① `scripts/send-rate.py` 频率面（自检 / 近 7 天统计 / 回填 dry-run / 与真日志对账）；
> ② 新建 `scripts/mail-rcpt-dedup.py` 做收件人集合防重；③ 4 封 ping 草稿逐封 To/Cc 计数。
> **零外发**：本轮没发任何邮件、没跑 `SEND.sh --send`/`--yes`、没调 `send-approval.sh`、没走 `mailctl`/SMTP 探针、
> 没产生 `SENT.md`、没改任何草稿（`out/mail-20261209/*.txt` 逐字节未动）、未联网。
> 唯一写动作 = `versions/send-log.tsv` 用 `--record` 补记 13 条历史投递（任务授权动作，§2 逐条给证据）。

## 0. 数字结论

| 项 | 读数 | 命令 / 出处 |
|---|---|---|
| `send-rate.py --self-test` | **PASS=20 FAIL=0**，rc=0 | `out/mail-audit-20261206/rate/rate-selftest.txt` |
| 近 7 天频率读数（补记后） | **49 个键 / 窗口内 38 条事件**（台账共 53 条） | `rate/stats.tsv` |
| 同一读数（补记前，基线） | 42 个键 / 窗口内 31 条事件（台账共 40 条） | /tmp 快照，见 §2 |
| `--backfill` dry-run | **新事件 0，跳过 3**（3 份日志 backfill 解析不了） | `rate/backfill-dryrun-after.txt` |
| 台账对账 | 手工核过 **13 条真发过但台账没有** → 全部 `--record` 补记；13 条全部 `in_log=Y` | `rate/reconcile.tsv`、`rate/record-run.txt` |
| 台账未补记的已发现事件 | **10 组**（无机器可读地址 / 日志已失 / 在 `archive/` 或系列目录 = 超出任务点名面） | `rate/reconcile.tsv` 后半 |
| `mail-rcpt-dedup.py --self-test` | **PASS=13 FAIL=0**，rc=0（含 2 条硬 NEG：交集必红、折行地址必被看见） | 本报告 §5 |
| 4 封 ping 草稿防重 | **全绿 rc=0**，To∩Cc 全 ∅、归一化无重复 | `rate/dedup.tsv` |
| 负控（4 封压到同一天 12-09） | **rc=1，4 个键全红**（kernel.org / oss.qualcomm.com / linux-arm-msm / linux-kernel） | `rate/dedup-negative-control.txt` |
| 在飞系列 `SEND.sh` | 3 份（dwc3 v17 / elden-dts v10 delta / wcn7861 v3）全绿 | `rate/dedup.tsv` |

## 1. 频率面

### 1.1 口径（`send-rate.py` docstring 三键，本报告不重写，只引用）
个人地址 → 键 = **域**；邮件列表 → 键 = **列表地址**；系列族 → 键 = `family:<剥后缀名>`；上限 **1 次/UTC 日**。
真源 = `versions/send-log.tsv`（`--backfill` 从发送日志生成，`--record` 手工补记）。

### 1.2 读数
- `--self-test`：20 条断言全过（含 NEG：同日同域第二次 ⇒ 拦、同日同族 ⇒ 拦、次日 ⇒ 放行、同域不同列表 ⇒ 放行、backfill 幂等、坏行不当事件）。
- `--stats --days 7`（落盘 `rate/stats.tsv`，50 行）：
- **★先记一个显示缺陷（未修，只报）**：统计末行 `-- 近 N 天 X 个键 / Y 条事件` 的 **Y 取的是台账总行数**（`len(rows)`），不是窗口内事件数。
  本次补记前后该行分别打印 `40`→`53`，而窗口内真实事件数 = `31`→`38`。修它要改上一轮 `out/mail-20261209/gate.sh` D4 的逐字快照比对，
  超出 lane b 边界（`send-rate.py` 只许修 bug 且会牵动他轮门禁）⇒ 记在这里，交父代理裁。

### 1.3 `--backfill`（默认 dry-run，未写盘）
```
backfill: 新事件 0，跳过 3，台账 versions/send-log.tsv（dry-run，--write 才落盘）
  ! 跳过 …/mdss-v5-q28-evidence-20261116/logs/sent-20261117-121711.txt：无 RCPT/无 Result:250/无时间戳
  ! 跳过 …/out/mail-20261129/sent-ping-m2-a2-20261129.txt：同上
  ! 跳过 …/out/mail-20261129/sent-ping-m2-p3-20261129.txt：同上
```
「新事件 0」不等于「台账没漏」：**发现面太窄**（§2.3）。

## 2. 台账对账（`rate/reconcile.tsv`）

### 2.1 对账口径
- 窗口 = 台账首行 `2026-11-17T05:20:28Z` 起；一次投递 = 一条事件（一个系列多枚补丁仍算 1 次）。
- 点名面（任务原文）：`patches/upstream/*/logs/sent-*.txt`（39 份）+ `out/mail-*/SEND.md`/`SENT.md`（7 份）。
- `in_log`：台账按 **source 路径** 或 **(utc, series, MID)** 命中即 Y。
- 记录方式：`send-rate.py --record --series … --to … --cc … --when …`（幂等）。**每个地址都先机器核对「逐字出现在 evidence 文件里」**
  （`out/mail-audit-20261206/rate/reconcile-scan.py` 的 `verify()`，13/13 通过），因此补记行不是手抄猜测。

### 2.2 补记的 13 条（40 → 53 条事件）

| # | utc | 系列（台账 series） | 证据 | 为什么台账看不见 |
|---|---|---|---|---|
| 1 | 2026-11-17T04:17:11Z | `mdss-v5-q28-evidence-20261116` | `…/logs/sent-20261117-121711.txt` | 日志是 `send-mail-ustc.py` 摘要格式（无 RCPT/Result:250） |
| 2 | 2026-11-24T01:52:07Z | `mdss-v5-q28-evidence-20261116` | `out/mail-20261124/send-ping.log` | 文件名 `send-*.log`，不在 backfill 发现面 |
| 3 | 2026-11-24T15:15:33Z | `sm8750-adsp-nonsecure-20261107` | `out/mail-20261124/SENT.md` #1 + `draft-m10-fastrpc-ping.txt` | 通道无日志，只有 SENT.md 报备 |
| 4 | 2026-11-24T15:15:40Z | `m8-mdss-v5-20261114` | `out/mail-20261124/SENT.md` #2 + `draft-m8-mdss-ping.txt` | 同上 |
| 5 | 2026-11-25T02:23:28Z | `sm8750-adsp-nonsecure-20261107` | `out/mail-20261124/send-20261125-resend.log` | 退信补发，`send-*.log` 不在发现面 |
| 6 | 2026-11-25T02:23:33Z | `m8-mdss-v5-20261114` | 同 #5（同日志第二份事件） | 同上 |
| 7 | 2026-11-29T00:39:10Z | `mail-20261129` | `out/mail-20261129/sent-ping-m2-a2-20261129.txt` | lore mbox 回取件（无 RCPT/Result:250） |
| 8 | 2026-11-29T00:39:11Z | `mail-20261129` | `…/sent-ping-m2-p3-20261129.txt` | 同上 |
| 9 | 2026-11-29T11:42:59Z | `mail-20261129` | `out/mail-20261129/SENT.md` | wayland-devel 重发（非内核列表，只有报备） |
| 10 | 2026-11-30T13:32:07Z | `mail-20261130` | `out/mail-20261130/SENT.md` | wayland-devel 回 agx（USTC SMTP，只有报备） |
| 11 | 2026-11-30T15:28:38Z | `aw88461-20261201` | `archive/topics/patches-upstream/aw88461-20261201/logs/sent-20261130-232838.txt` | 日志随代次归档迁到 `archive/`，backfill 不扫 archive |
| 12 | 2026-12-03T14:50:00Z | `mail-20261203` | `out/mail-20261203/sent-m1u6-merge.log` | `sent-*.log` 不在发现面（Date 22:50 +0800） |
| 13 | 2026-12-03T15:09:51Z | `drm-panel-failed-state-20261203` | `out/mail-20261203/sent-drm-panel-v4.log` | 同上（Date 23:09:51 +0800） |

复跑幂等：第二次 `--record-all` 全部打印「在台账（跳过）」。

### 2.3 台账覆盖缺口的三个成因（都在工具侧，不是人忘记）
1. **发现面只认 `sent-*.txt`**：`discover_logs()` 的 glob 是 `patches/upstream/*/logs/sent-*.txt` / `out/mail-*/logs/sent-*.txt` / `out/mail-*/sent-*.txt`；
   本仓实际还有 `send-*.log`、`sent-*.log`（#2/#5/#6/#12/#13）**和 `archive/topics/patches-upstream/*/logs/sent-*.txt`（#11）**。
2. **摘要式日志解析不了**：`send-mail-ustc.py` 的日志只有 `From/To/Cc/Message-ID` 头，没有 `RCPT TO:`/`Result: 250`
   ⇒ `events_from_log()` 返回 None（#1/#7/#8 就是这三份）。
3. **无日志通道**：`send-mail-ustc.py` 早期不写日志，只有 `SENT.md` 报备（#3/#4/#9/#10）。

### 2.4 已发现但**未**补记（10 组，逐条给原因，见 `rate/reconcile.tsv` 后半）
- `aw88461-20261201-v2`（2026-11-30T23:47:45Z）：`patches/upstream/aw88461-20261201-v2/logs/` **已不存在**，SENT.md 只有「12 收件人」计数无地址。
- `v4l2-compliance-iris-20261127` v1/v2/v3（11-27T15:20:24Z / 11-28T00:37:37Z / 11-28T02:36:28Z）：日志只写姓名不写地址，无法生成域键。
- `dwc3-v10..v16`（11-20/11-23×2/11-24/11-25×2，6 次）、`elden-dts-v8/v9/v10`（11-25/11-26，3 次）、`haptics-v2-20261117`、`aw86927-v3-prep-20261124`：
  证据在 `archive/topics/patches-upstream/*/SENT.md`，**超出任务点名面**（点名面只到 `patches/upstream/*/logs/sent-*.txt` 与 `out/mail-*/SENT.md`），交父代理裁。
- `kbuild-dtbinst-20261129`、`battmgr-sdp-20261129-v17`：`patches/upstream/<系列>/SENT.md`，同上超面。
- `out/mail-2026{1201,1203,1204}/SENT.md` 里的 GitLab/GNOME/gh 网页或 API 评论：**不是 SMTP 投递**，台账不计。

⇒ 建议（下一轮，不在本 lane 动手）：把 `discover_logs()` 扩到 `send-*.log`/`sent-*.log`/`archive/**`，并给 `send-mail-ustc.py` 通道补 `| tee out/mail-<日期>/logs/sent-*.log`。

## 3. 收件人防重面（4 封 ping 草稿 + 3 份在飞 `SEND.sh`）

`rate/dedup.tsv`（`scripts/mail-rcpt-dedup.py --tsv --check …`）逐封读数：

| 文件 | 解析方式 | To（唯一） | Cc（唯一） | 列表键 | 个人地址 | To∩Cc | 归一化重复 | 判定 |
|---|---|---|---|---|---|---|---|---|
| `ping-01-a2-battmgr.txt` | header-block | 1 | 4 | 3 | 2 | ∅ | 无 | 绿 |
| `ping-02-p3-gamma-lut.txt` | header-block | 3 | 8 | 4 | 7 | ∅ | 无 | 绿 |
| `ping-03-camss-loic.txt` | header-block | 2 | 5 | 3 | 4 | ∅ | 无 | 绿 |
| `ping-04-dwc3-v17.txt` | header-block | 1 | 8 | 4 | 5 | ∅ | 无 | 绿 |
| `dwc3-v17-20261130/SEND.sh` | send.sh | 1 | 8 | 4 | 5 | ∅ | 无 | 绿 |
| `elden-dts-v10-delta-20261205/SEND.sh` | send.sh | 2 | 6 | 3 | 5 | ∅ | 无 | 绿 |
| `wcn7861-bt-v3-20261205/SEND.sh` | send.sh | 3 | 2 | 1 | 4 | ∅ | 无 | 绿 |

逐封原始读数 = `rate/dedup-per-draft.txt`（每封按自己的计划日再跑一次：12-09 / 12-11 / 12-12 / 12-14 各 rc=0）。

### 3.1 两条**必须点名**的发现
1. **`ping-04` 的 `Thinh.Nguyen@synopsys.com` 是混合大小写** —— 归一化后与 `thinh.nguyen@…` 同址；本例只有一处，不构成红，但正是判据②要防的形态。
2. **`mail-draft-check.py` 对这 4 封草稿是「SKIP 式 rc=0」**：它报 `RFC 0 收件人 / 逐行 0` —— 4 封草稿把 `STATUS:`/`系列 =`/链接放在最前面，
   真首部在 `====` 分隔线之后，`email.message_from_bytes` 在首个非首部行就收尾 ⇒ **看不见任何收件人**。
   即 gate b6 的绿是**空绿**。本 lane 不越界改 `mail-draft-check.py`（不在文件边界），但新的 `mail-rcpt-dedup.py`
   对同一形态用「头块扫描」兜住了（`kind=header-block`，4/4 都把 To/Cc 数出来，见上表）⇒ 判据面没有真空。

### 3.2 红项（唯一一处，且是**故意的负控**）
`rate/dedup-negative-control.txt`：强行把 4 封草稿的判定日都设成 `2026-12-09` ⇒ rc=1，4 个键全红：
`dom:kernel.org`（4 份）、`dom:oss.qualcomm.com`（3 份）、`list:linux-arm-msm@vger.kernel.org`（4 份）、`list:linux-kernel@vger.kernel.org`（4 份）。
这与 `reports/mail-round-20261206.md` §0 的 `send-rate.py` 负控（同日第二封 rc=1，同 4 键）**结论一致、独立实现**。
真实排期（12-09/11/12/14 各一天）下无红项。**除这条负控外，全部检查无红。**

## 4. 工具：`scripts/mail-rcpt-dedup.py`（新建，离线静态）

```
scripts/mail-rcpt-dedup.py --check <草稿|SEND.sh…> [--date YYYY-MM-DD] [--tsv]   # 0 绿 / 1 红 / 2 用法错
scripts/mail-rcpt-dedup.py --self-test                                          # 13 条断言
```
判据：① To∩Cc=∅；② 归一化（小写 + 去显示名）后不得重复；③ 同一频率键同日出现在 ≥2 份文件 ⇒ 红（日 = `--date` > `Date:` > `X-Send-Date:`，全无则 SKIP）；
④ 列表域按整址、个人地址按域，输出与 ③ 分桶同口径。解析：RFC 822（认折行）→ 失败退「头块扫描」；`SEND.sh` 读 `TO=`/`CC=` 变量。
**不联网、不读 SMTP、不发送**；地址死活仍归 `mail-rcpt-check.py`。
自检 13 条含两条硬 NEG：**NEG① To∩Cc 必须红**、**NEG② 折行续行上的地址必须出现在集合里（且 Cc 折行三段数成 3 个）**；
另含 NEG③大小写归一重复必红、NEG④同日跨文件同域必红、NEG⑤不同列表同日绿、NEG⑥解析不出收件人⇒rc=2。

## 5. 复跑命令（全部可复算）

```
python3 scripts/send-rate.py --self-test
python3 scripts/send-rate.py --stats --days 7        > out/mail-audit-20261206/rate/stats.tsv
python3 scripts/send-rate.py --backfill  # dry-run
python3 out/mail-audit-20261206/rate/reconcile-scan.py --write-tsv
python3 out/mail-audit-20261206/rate/reconcile-scan.py --record-all   # 幂等，已在台账的会跳过
scripts/mail-rcpt-dedup.py --self-test
scripts/mail-rcpt-dedup.py --check out/mail-20261209/ping-0*.txt
scripts/mail-rcpt-dedup.py --date 2026-12-09 --check out/mail-20261209/ping-0*.txt   # 负控，应 rc=1
scripts/mail-rcpt-dedup.py --tsv --check out/mail-20261209/ping-0*.txt patches/upstream/dwc3-v17-20261130/SEND.sh \
        patches/upstream/elden-dts-v10-delta-20261205/SEND.sh patches/upstream/wcn7861-bt-v3-20261205/SEND.sh
bash .pi/plans/2026-12-06-第二十八轮-精简与通信核查-ATL-droidloom-limbus-自动化验收/gate.sh --lane b
```

## 6. 回滚

- `versions/send-log.tsv`：13 行补记是纯新增（`git diff` = `13 insertions`），`git checkout -- versions/send-log.tsv` 即净；
  纯函数式回滚 = 删这 13 行（`--record` 无删除接口，按 `utc+series` 定位）。
- `scripts/mail-rcpt-dedup.py`、`out/mail-audit-20261206/rate/*`：新增文件，`rm` 即净。
- 本轮未改：4 封草稿（逐字节未动）、`SEND.sh`（未动）、`scripts/send-rate.py`（未改一行）、`scripts/mail-draft-check.py`（未改）。

## 7. 需要父代理裁决（本 lane 不做）

1. **`--stats` 末行口径缺陷**（Y = 台账总行数而非窗口内事件数）是否本轮修 —— 修它要动上一轮 gate D4 的逐字快照。
2. **`mail-draft-check.py` 在 4 封 ping 草稿上 SKIP 式空绿**：要不要补「头块扫描」使它真判（本轮只在新工具里兜住）。
3. **§2.4 的 10 组未补记事件**（尤其 `archive/` 里 dwc3 v10–v16 六次、elden-dts v8–v10 三次）是否并入台账。
