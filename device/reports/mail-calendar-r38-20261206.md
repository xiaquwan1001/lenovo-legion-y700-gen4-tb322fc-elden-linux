# 发信日历 r38（2026-12-07 → 12-15）：机器可读真源 + 逐稿 rc + 冲突矩阵

> lane = **CAL**（第三十八轮）。**本轮零外发**：不 `SEND.sh --send`、不 `gh comment`、不 `git send-email`、不 `--record`、未碰设备。
> 真源 = `out/mail-20261209/CALENDAR.tsv`（列 `file<TAB>utc_day<TAB>to<TAB>cc<TAB>series<TAB>rc`）。
> rc = 2026-12-06 当场 `python3 scripts/send-rate.py --check …` 的真实退出码；门 `gate.sh CAL` 会**逐行重跑**（不采信本文件）。
> 原始输出两份：`out/mail-20261209/logs/rate-check-calendar-r38.txt`（9 稿全量）与 `…/logs/conflict-matrix-r38.txt`（假设同日）。

## 0. 结论

- **9 稿 / 9 个 UTC 日 / 每键每天 1 次全部 clear（rc=0）**，`checks/cal_tsv.py` = `行数=9 问题=0`，`checks/cal_keys.py` = `天数=9 冲突=0`。
- 日历覆盖 12-07 → **12-15**（12-16 留作条件件顺延日）。每日恰好一稿 —— 这不是偏好，是门的数学：
  九稿**全部含 `linux-kernel@vger.kernel.org`**，八稿含 `kernel.org` 域，六稿含 `linux-arm-msm@`。
- 补了 4 份缺稿（`ping-05` aw86927 / `ping-06` m6-dsi-phy / `ping-07` coresight / `ping-08` pstore），
  并把 pstore 收件面按 R37 #13 改对（补 `linux-fsdevel@` + VFS 三人、删 `linux-arm-msm@`）。
- 唯一的**未解前置** = `linux-fsdevel@` 订阅（台账 `unknown`）⇒ pstore 那封是本日历里唯一可能被 nonmember hold 扣掉的稿。

## 1. 日历表（真源 = `CALENDAR.tsv`，此表供人读）

| # | UTC 日 | 稿 | 系列 / family 键 | 键数 | rc | 名额判据 |
|---|---|---|---|---|---|---|
| 0 | 2026-12-07 | `patches/upstream/wcn7861-bt-v4-20261206/SEND.sh`（**只取收件人，不改件**） | `wcn7861-bt-v4-20261206` / `family:wcn7861-bt` | 9 | 0 | 12-06 的 delta 已占掉当日键，v4 顺延；`TASKS/HUMAN.md` H1 已注 |
| 1 | 2026-12-08 | `ping-05-aw86927.txt` | `aw86927-v4-prep-20261124` / `family:aw86927` | 7 | 0 | R37 #6 PING；维护者自 v1（10-27）零回帖、12-04 刚拿第三方 Tested-by |
| 2 | 2026-12-09 | `ping-01-a2-battmgr.txt` | `battmgr-sdp-20261129-v17` / `family:battmgr-sdp` | 5 | 0 | v3 静默 6.7 d（12-09 批原排期） |
| 3 | 2026-12-10 | `ping-06-m6-dsi-phy.txt` | `m6-dsi-phy-v3-20261126` / `family:m6-dsi-phy` | 11 | 0 | R37 #9 PING；R-b 已在维护者手里但 msm-next 仍 2 处 `PLL_SYSTEM_MUXES` |
| 4 | 2026-12-11 | `ping-02-p3-gamma-lut.txt` | `dpu-gamma-lut-v2-20261113-sent-20261117` / `family:dpu-gamma-lut` | 11 | 0 | v2 投出 18.8 d、11-29 ping 后 7.0 d |
| 5 | 2026-12-12 | `ping-03-camss-loic.txt` | `m4-camss-v2-20261031` / `family:m4-camss` | 7 | 0 | 球在对方 2.4 d（Loic 11-02 意见 → 我方 12-03 逐条回） |
| 6 | 2026-12-13 | `ping-07-coresight.txt`（**条件件**） | `coresight-moduletable-20261127` / `family:coresight-moduletable` | 6 | 0 | R37 #11 PING；解禁 = 订阅判据见 §5，判不过按「不 Cc coresight@」发；顺延日只能 **12-16** |
| 7 | 2026-12-14 | `ping-04-dwc3-v17.txt` | `dwc3-v17-20261130` / `family:dwc3` | 8 | 0 | v17 投出满 14 d 才发（`§Eligibility`，不早于此日） |
| 8 | 2026-12-15 | `ping-08-pstore-v1-ping2.txt` | `pstore-ram-initrd-overlap-20261116` / `family:pstore-ram-initrd-overlap` | 8 | 0 | H13 放行但原建议 12-09 撞 A2 ⇒ 取首个空日；本封 = 第二封 ping（末封） |

**键不相交的口径**：`send-rate.py` 的键 = 个人地址**域** / 邮件**列表地址** / `family:<系列名>`，判定窗是**单个 UTC 日**。
⇒ 同一个键跨日**不冲突**（那正是「一天一稿」的排法）；两稿落在同一天只要有一个键相同就会被拦（`--check` rc=1），
`checks/cal_keys.py` 另有一份独立实现（它把**所有**地址都算成 `domain:`，更严），两者对本月历都判 0 冲突。

## 2. 逐稿 rc 原始输出（2026-12-06 当场）

```text
### 2026-12-07  SEND.sh  series=wcn7861-bt-v4-20261206
$ python3 scripts/send-rate.py --check --to 'Marcel Holtmann <marcel@holtmann.org>,Luiz Augusto von Dentz <luiz.dentz@gmail.com>,linux-bluetooth@vger.kernel.org' --cc 'Bartosz Golaszewski <brgl@kernel.org>,Rob Herring <robh@kernel.org>,Krzysztof Kozlowski <krzk+dt@kernel.org>,Conor Dooley <conor+dt@kernel.org>,Balakrishna Godavarthi <quic_bgodavar@quicinc.com>,Rocky Liao <quic_rjliao@quicinc.com>,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org' --series wcn7861-bt-v4-20261206 --date 2026-12-07
send-rate: 判定日 2026-12-07（UTC）· 上限 1 次/天 · 收件人 12 个 · 键 9 个
  devicetree@vger.kernel.org                 clear        
  family:wcn7861-bt                          clear        
  gmail.com                                  clear        
  holtmann.org                               clear        
  kernel.org                                 clear        
  linux-arm-msm@vger.kernel.org              clear        
  linux-bluetooth@vger.kernel.org            clear        
  linux-kernel@vger.kernel.org               clear        
  quicinc.com                                clear
[rc=0]

### 2026-12-08  ping-05-aw86927.txt  series=aw86927-v4-prep-20261124
$ python3 scripts/send-rate.py --check --to 'Dmitry Torokhov <dmitry.torokhov@gmail.com>' --cc 'Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, Conor Dooley <conor+dt@kernel.org>, Griffin Kroah-Hartman <griffin.kroah@fairphone.com>, Joonhoe Kim <26rote@gmail.com>, devicetree@vger.kernel.org, linux-input@vger.kernel.org, linux-kernel@vger.kernel.org' --series aw86927-v4-prep-20261124 --date 2026-12-08
send-rate: 判定日 2026-12-08（UTC）· 上限 1 次/天 · 收件人 9 个 · 键 7 个
  devicetree@vger.kernel.org                 clear        
  fairphone.com                              clear        
  family:aw86927                             clear        
  gmail.com                                  clear        
  kernel.org                                 clear        
  linux-input@vger.kernel.org                clear        
  linux-kernel@vger.kernel.org               clear
[rc=0]

### 2026-12-09  ping-01-a2-battmgr.txt  series=battmgr-sdp-20261129-v17
$ python3 scripts/send-rate.py --check --to 'linux-pm@vger.kernel.org' --cc 'Sebastian Reichel <sre@kernel.org>, Konrad Dybcio <konradybcio@kernel.org>, linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org' --series battmgr-sdp-20261129-v17 --date 2026-12-09
send-rate: 判定日 2026-12-09（UTC）· 上限 1 次/天 · 收件人 5 个 · 键 5 个
  family:battmgr-sdp                         clear        
  kernel.org                                 clear        
  linux-arm-msm@vger.kernel.org              clear        
  linux-kernel@vger.kernel.org               clear        
  linux-pm@vger.kernel.org                   clear
[rc=0]

### 2026-12-10  ping-06-m6-dsi-phy.txt  series=m6-dsi-phy-v3-20261126
$ python3 scripts/send-rate.py --check --to 'Dmitry Baryshkov <lumag@kernel.org>' --cc 'Rob Clark <robin.clark@oss.qualcomm.com>, Abhinav Kumar <abhinav.kumar@linux.dev>, Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, Marijn Suijten <marijn.suijten@somainline.org>, Jianfeng Liu <liujianfeng1994@gmail.com>, dri-devel@lists.freedesktop.org, freedreno@lists.freedesktop.org, linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org' --series m6-dsi-phy-v3-20261126 --date 2026-12-10
send-rate: 判定日 2026-12-10（UTC）· 上限 1 次/天 · 收件人 11 个 · 键 11 个
  dri-devel@lists.freedesktop.org            clear        
  family:m6-dsi-phy                          clear        
  freedreno@lists.freedesktop.org            clear        
  gmail.com                                  clear        
  kernel.org                                 clear        
  linux-arm-msm@vger.kernel.org              clear        
  linux-kernel@vger.kernel.org               clear        
  linux.dev                                  clear        
  oss.qualcomm.com                           clear        
  poorly.run                                 clear        
  somainline.org                             clear
[rc=0]

### 2026-12-11  ping-02-p3-gamma-lut.txt  series=dpu-gamma-lut-v2-20261113-sent-20261117
$ python3 scripts/send-rate.py --check --to 'linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, freedreno@lists.freedesktop.org' --cc 'Abhinav Kumar <abhinav.kumar@linux.dev>, Jessica Zhang <jesszhan0024@gmail.com>, Dmitry Baryshkov <lumag@kernel.org>, Marijn Suijten <marijn.suijten@somainline.org>, Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, linux-kernel@vger.kernel.org' --series dpu-gamma-lut-v2-20261113-sent-20261117 --date 2026-12-11
send-rate: 判定日 2026-12-11（UTC）· 上限 1 次/天 · 收件人 10 个 · 键 11 个
  dri-devel@lists.freedesktop.org            clear        
  family:dpu-gamma-lut                       clear        
  freedreno@lists.freedesktop.org            clear        
  gmail.com                                  clear        
  kernel.org                                 clear        
  linux-arm-msm@vger.kernel.org              clear        
  linux-kernel@vger.kernel.org               clear        
  linux.dev                                  clear        
  oss.qualcomm.com                           clear        
  poorly.run                                 clear        
  somainline.org                             clear
[rc=0]

### 2026-12-12  ping-03-camss-loic.txt  series=m4-camss-v2-20261031
$ python3 scripts/send-rate.py --check --to "Bryan O'Donoghue <bryan.odonoghue@linaro.org>, linux-media@vger.kernel.org" --cc 'Mauro Carvalho Chehab <mchehab@kernel.org>, Loic Poulain <loic.poulain@oss.qualcomm.com>, Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org' --series m4-camss-v2-20261031 --date 2026-12-12
send-rate: 判定日 2026-12-12（UTC）· 上限 1 次/天 · 收件人 7 个 · 键 7 个
  family:m4-camss                            clear        
  kernel.org                                 clear        
  linaro.org                                 clear        
  linux-arm-msm@vger.kernel.org              clear        
  linux-kernel@vger.kernel.org               clear        
  linux-media@vger.kernel.org                clear        
  oss.qualcomm.com                           clear
[rc=0]

### 2026-12-13  ping-07-coresight.txt  series=coresight-moduletable-20261127
$ python3 scripts/send-rate.py --check --to 'Suzuki K Poulose <suzuki.poulose@arm.com>' --cc 'Mike Leach <mike.leach@arm.com>, James Clark <james.clark@linaro.org>, Leo Yan <leo.yan@arm.com>, Alexander Shishkin <alexander.shishkin@linux.intel.com>, linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org' --series coresight-moduletable-20261127 --date 2026-12-13
send-rate: 判定日 2026-12-13（UTC）· 上限 1 次/天 · 收件人 7 个 · 键 6 个
  arm.com                                    clear        
  family:coresight-moduletable               clear        
  linaro.org                                 clear        
  linux-arm-kernel@lists.infradead.org       clear        
  linux-kernel@vger.kernel.org               clear        
  linux.intel.com                            clear
[rc=0]

### 2026-12-14  ping-04-dwc3-v17.txt  series=dwc3-v17-20261130
$ python3 scripts/send-rate.py --check --to 'Thinh Nguyen <Thinh.Nguyen@synopsys.com>' --cc 'Greg Kroah-Hartman <gregkh@linuxfoundation.org>, linux-usb@vger.kernel.org, Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org' --series dwc3-v17-20261130 --date 2026-12-14
send-rate: 判定日 2026-12-14（UTC）· 上限 1 次/天 · 收件人 9 个 · 键 8 个
  devicetree@vger.kernel.org                 clear        
  family:dwc3                                clear        
  kernel.org                                 clear        
  linux-arm-msm@vger.kernel.org              clear        
  linux-kernel@vger.kernel.org               clear        
  linux-usb@vger.kernel.org                  clear        
  linuxfoundation.org                        clear        
  synopsys.com                               clear
[rc=0]

### 2026-12-15  ping-08-pstore-v1-ping2.txt  series=pstore-ram-initrd-overlap-20261116
$ python3 scripts/send-rate.py --check --to 'Kees Cook <kees@kernel.org>' --cc 'Tony Luck <tony.luck@intel.com>, Guilherme G. Piccoli <gpiccoli@igalia.com>, Alexander Viro <viro@zeniv.linux.org.uk>, Christian Brauner <brauner@kernel.org>, Jan Kara <jack@suse.cz>, linux-fsdevel@vger.kernel.org, linux-kernel@vger.kernel.org' --series pstore-ram-initrd-overlap-20261116 --date 2026-12-15
send-rate: 判定日 2026-12-15（UTC）· 上限 1 次/天 · 收件人 8 个 · 键 8 个
  family:pstore-ram-initrd-overlap           clear        
  igalia.com                                 clear        
  intel.com                                  clear        
  kernel.org                                 clear        
  linux-fsdevel@vger.kernel.org              clear        
  linux-kernel@vger.kernel.org               clear        
  suse.cz                                    clear        
  zeniv.linux.org.uk                         clear
[rc=0]
```

## 3. 冲突矩阵（谁撞哪个键、怎么解开）

**为什么必须一天一稿**（不是审美问题）：
- 9 稿**全部** Cc `linux-kernel@vger.kernel.org` ⇒ 列表键 `linux-kernel@vger.kernel.org` 每天只能用一次。
- 8 稿含 `kernel.org` 域（Rob/Krzysztof/Conor/lumag/kees/brauner…）⇒ 域键每天只能用一次。
- 6 稿含 `linux-arm-msm@vger.kernel.org`；4 稿含 `gmail.com`；3 稿同时含 `dri-devel@lists.freedesktop.org`。
⇒ 任何两稿同日都会撞 3–4 个键。`checks/cal_keys.py` 逐例实证（原始输出 `logs/conflict-matrix-r38.txt`）：

```text
# 冲突矩阵证据：假设同日的键交集（checks/cal_keys.py 逐例现跑，2026-12-06）
## pstore@12-09_vs_A2 rc= 1
同一天多稿：2026-12-09 = ['ping-01-a2-battmgr.txt', 'ping-08-pstore-v1-ping2.txt']
2026-12-09 键冲突：ping-01-a2-battmgr.txt × ping-08-pstore-v1-ping2.txt → ['domain:kernel.org', 'domain:vger.kernel.org', 'list:linux-kernel@vger.kernel.org']
天数=1 冲突=1
## pstore@12-13_vs_coresight rc= 1
同一天多稿：2026-12-13 = ['ping-07-coresight.txt', 'ping-08-pstore-v1-ping2.txt']
2026-12-13 键冲突：ping-07-coresight.txt × ping-08-pstore-v1-ping2.txt → ['domain:vger.kernel.org', 'list:linux-kernel@vger.kernel.org']
天数=1 冲突=1
## aw86927@12-07_vs_wcn7861 rc= 1
同一天多稿：2026-12-07 = ['SEND.sh', 'ping-05-aw86927.txt']
2026-12-07 键冲突：SEND.sh × ping-05-aw86927.txt → ['domain:gmail.com', 'domain:kernel.org', 'domain:vger.kernel.org', 'list:devicetree@vger.kernel.org']
天数=1 冲突=1
## dsiphy@12-13_vs_coresight rc= 1
同一天多稿：2026-12-13 = ['ping-07-coresight.txt', 'ping-06-m6-dsi-phy.txt']
2026-12-13 键冲突：ping-07-coresight.txt × ping-06-m6-dsi-phy.txt → ['domain:vger.kernel.org', 'list:linux-kernel@vger.kernel.org']
天数=1 冲突=1
## CALENDAR.tsv 本体
rc= 0 天数=9 冲突=0
cal_tsv rc= 0 行数=9 问题=0
```

**本日历解开的四处**：

| # | 原本会撞的排法 | 撞的键 | 解开方式 |
|---|---|---|---|
| 1 | **H13 建议 pstore 排 12-09**（与 A2 同日） | `domain:kernel.org`、`domain:vger.kernel.org`、`list:linux-kernel@` | pstore 改到**首个空日 12-15**（12-07…12-14 已逐日占满）；12-16 作顺延日 |
| 2 | R37 §B 建议 dsi-phy 排 12-13 | `domain:vger.kernel.org`、`list:linux-kernel@`（与 coresight 同日） | 保持 SSOT 已落的 **12-10**（`TASKS/UPSTREAM.md` §发信频率政策「已排期」段）；12-13 留给 coresight |
| 3 | aw86927 若挤 12-07（与 WCN7861 v4 同日） | `domain:gmail.com`、`domain:kernel.org`、`domain:vger.kernel.org`、`list:devicetree@` | aw86927 排 **12-08**（R37 #6 与 SSOT 一致） |
| 4 | pstore 若排 12-13（coresight 的条件日） | `domain:vger.kernel.org`、`list:linux-kernel@` | 同上第 1 条：pstore 走 12-15；**coresight 若顺延，只能去 12-15 之后（12-16），不许占 12-15** |

**顺延规则（条件件专用，写死在此避免临场拍脑袋）**：
- coresight（12-13）判不过 ⇒ 先看 **12-15**（pstore 占）与 **12-16**：coresight 只能取 **12-16**；再晚出窗口，下一轮重排。
- pstore（12-15）若当天 `linux-fsdevel@` 仍未确认 ⇒ **不换日硬发**，改为「等订阅」：拿到 Welcome 后的首个空日（下一轮重排）。
- dwc3（12-14）`§Eligibility` 是硬条件：12-14 之前收到任何人类回帖 ⇒ 该封作废，12-14 名额不转移给别的稿（避免临时插队撞键）。

## 4. 发送当天必做的当场复跑清单（每稿通用，按序）

1. `python3 scripts/send-rate.py --check --to "<CALENDAR.tsv 的 to>" --cc "<CALENDAR.tsv 的 cc>" --series "<series>" --date <当天>`
   ⇒ 必须 rc=0。**台账是活的**：当天若已投过别的件，本行会从绿变红 —— 以当场读数为准，不以本报告为准。
2. `python3 scripts/mail-sub-check.py --preflight <系列目录>`（**pstore 无 `SEND.sh`，此步改用 `--verify linux-fsdevel@vger.kernel.org`**）。
3. `bash scripts/send-preflight.sh --series …`（仅对带 `SEND.sh` 的系列；pstore ping 无此门）＋ `send-approval.sh --request` → 用户 `--approve`。
4. 正文/头的现查数字（各稿 §FACTS）：树内 marker 必须仍为「未合入」，收件人现址必须仍存在（`get_maintainer.pl` 或 MAINTAINERS 现算）。
5. 回复型硬条件：`In-Reply-To` 指向的原 cover **仍在 lore 在档**（`t.mbox.gz` 200），且线程里**没有新的人类回帖**；有 ⇒ 本封作废，改写回信。
6. 发送通道：ping 类走 `python3 ~/.local/bin/send-mail-ustc.py <去注释块临时件> --send | tee out/mail-20261209/logs/sent-<名>.log`
   （12-03 教训：该脚本每次重生 Message-ID 且不落日志 ⇒ 自己 `tee`，事后从 `Sent Items` 回读 MID）。
7. 发完立刻 `python3 scripts/send-rate.py --record --from-log <日志>`，并在 lore 复核归档（`/list/<MID>/t.mbox.gz` 200）。

## 5. 订阅前置（`linux-fsdevel@`；`coresight@` 仍是老问题）

| 列表 | 台账现态 | 动作 | 证据要求 |
|---|---|---|---|
| `linux-fsdevel@vger.kernel.org` | **`unknown`**（本轮新加行，2026-12-06） | 草稿 `out/mail-20261209/subscribe-linux-fsdevel.txt`：发到 `linux-fsdevel+subscribe@vger.kernel.org`，Subject/正文 `subscribe`；回 confirm 信 → Welcome | `Welcome to the "Linux-fsdevel" mailing list` 的箱/UID/时间，或 `--verify` 本人归档命中。**没有 Welcome 不许写 confirmed** |
| `coresight@lists.linaro.org` | `unknown`（since 2026-12-01） | 老路已试尽（12-02 已发 `coresight-owner@` 催批，无 Welcome）⇒ `ping-07` **显式不 Cc 该列表**，正文一句说明 | 同上；台账不改 |

`--verify linux-fsdevel@vger.kernel.org` 2026-12-06 现跑 = `VERDICT: UNKNOWN (rc=1) | HTTP 404 ⇒ 降级 unknown`（探测不到 ≠ 未订阅，保持 unknown 才是诚实读数）。

## 6. `TASKS/HUMAN.md` 的建议（**只写建议，本轮未改该文件**）

| 行 | 现值 | 建议 |
|---|---|---|
| **H13** | 「放行 … **建议排 12-09 批**」；草稿指 `reports/d10-monitor-r36-20261206.md` §1① | ① 建议日改 **12-15**（12-09 与 A2 撞 `kernel.org`/`lkml` 键，已实证）；② 草稿指针改 `out/mail-20261209/ping-08-pstore-v1-ping2.txt`（r36 那 3 行草稿**不 Cc `linux-fsdevel@`/VFS**，且带多余 `linux-arm-msm@`）；③ 增一句「发前先解 `linux-fsdevel@` 订阅（`out/mail-20261209/subscribe-linux-fsdevel.txt`）」 |
| **H11** | 「M11 pstore v1 静默 **11.1 d**」 | 数字会继续涨；建议改成相对口径「自 11-25 首封 ping 起静默」，避免每轮手改 |
| 新增一行（建议） | — | 「12-08 aw86927 / 12-10 dsi-phy / 12-13 coresight 三封 ping 的**逐稿成件与收件面**见 `reports/mail-calendar-r38-20261206.md`；其中 coresight 带条件、pstore 需先订阅」 |

## 7. 边界与未做

- 只写：`out/mail-20261209/**`、`versions/mail-subscriptions.tsv`（**仅新增 `linux-fsdevel@` 一行，状态 unknown**）、本报告、`.pi/plans/2026-12-06-第三十八轮/lanes/CAL/LANE.md`。
- 未改 `patches/upstream/**`（WCN7861 v4 只读其 `SEND.sh` 取收件人）、未改 `scripts/`、未 `git add`/`commit`、未碰 `TASKS/HUMAN.md`。
- 未发任何信、未调 `send-approval.sh --request`、未 `--record`。
- `python3 scripts/reports-orphan-check.py --check` 现报 3 篇孤儿（本报告 + DOC/T110 两份新报告）—— 收尾时由 L0 的
  `TASKS/sessions/2026-12-06-第三十八轮.md` 加指针消掉；本 lane 无权写 sessions 文件。
- 遗留（不属本 lane 权限）：`versions/send-log.tsv` 仍缺 pstore 11-16 投递 + 11-25 ping 两行、tnoc 撤回信一行，且 11-29 那两封 ping 挂在 `mail-20261129` 下 ⇒ `send-rate.py` 对 `family:dpu-gamma-lut` / A2 族键是盲区（R37 §矛盾 2）。**本日历的 rc 读数因此偏乐观**：pstore 与 P3/A2 的族键历史不在台账里（跨日，不影响本月历判定；真发当天按 §4 复跑）。
