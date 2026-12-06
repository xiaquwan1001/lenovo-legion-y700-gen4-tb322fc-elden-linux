# 通信收尾（第二十九轮 lane a，2026-12-06）—— 零外发

> 输入 = 第二十八轮 lane b/c 的三份读数（`reports/mail-target-review-20261206.md`、
> `out/mail-audit-20261206/targets/{targets.tsv,mismatch.tsv}`、`reports/mail-rate-rcpt-audit-20261206.md` §7）。
> 本 lane 只做**可执行修正**，不再出复核报告。
> **零外发**：未跑 `SEND.sh --send/--yes`、未调 `send-approval.sh`、未走 `mailctl`/SMTP 探针、未生成 `SENT.md`、
> 未联网。写动作只有三类：① 在飞 `SEND.sh` 的 `TO=`/`CC=` 行；② 7 个系列的 `BASELINE.tsv`（新文件）；
> ③ `scripts/mail-draft-check.py` 的空绿修复。另跑了一次 `send-preflight.sh --no-rcpt` 作为基线可判性探针
> （本地 git apply/checkpatch，不碰 SMTP；产出一份 receipt `reports/artifacts/send-preflight/aw88461-20261201-v3-20261206T034230Z.txt`）。

## §0 数字结论

| 项 | 读数 | 依据 |
|---|---|---|
| 在飞收件人修正 | **9 处全落地**：3 缺收件人 + 1 多发列表 + 5 地址规范（其中 2 处在 4 封 ping 的草稿首部） | `out/mail-close-r29/send-targets.tsv`（13 行：9 Y + 4 复核无改动的 N） |
| `SEND.sh` 收件人数（改前→改后） | elden-dts Cc **6→7**；m8-mdss To **2→3** / Cc **6→7**；aw88461 Cc **11→10** | 静态解析 `TO=`/`CC=`（含 `CC="$CC,…"` 累加），逐地址列在 §1 |
| `BASELINE.tsv` | **7 个系列补齐**（4 封 ping 对应的 4 个系列 + 3 个在飞 `SEND.sh` 系列） | `out/mail-close-r29/baseline.tsv`；第三列 sha 逐个与补丁 `index` 行 pre-image 交叉核对（17/17 相同） |
| `send-preflight.sh --series` 结构门 | 补前 = `rc=2`「无 BASELINE.tsv」；补后 **6/7 越过 tree 推导**（aw88461 实测全门绿 rc=0）；elden-dts 仍 rc=2 且**故意**如此（见 §3） | `out/mail-close-r29/preflight-probe.txt` |
| `mail-draft-check.py --self-test` | **PASS=11 FAIL=0**（含「缺 To 必红」「折行 Cc 必被看见」两条 NEG） | `out/mail-close-r29/draft-check-selftest.txt` |
| 4 封 ping 草稿 | 真判（`kind=header-block`，RFC 5/10/7/9 个收件人）**rc=0**，只剩折行 WARN | `out/mail-close-r29/draft-check-ping-drafts.txt` |
| 历史草稿回归 | 同一批 **107** 份：旧版 FAIL **14** → 新版 FAIL **2**（2 份都是真阳性 em dash） | `out/mail-close-r29/draft-check-history-diff.txt` |
| 台账（`versions/send-log.tsv`） | **未动**（`git diff` 无该文件） | `git status --porcelain versions/send-log.tsv` |

## §1 在飞收件人修正（只改 To/Cc 行）

改前 → 改后（逐地址；MAINTAINERS 证据行号口径 = master 副本 `M:行号`）：

### 1.1 `patches/upstream/elden-dts-v10-delta-20261205/SEND.sh`

- `:24` CC 末补 `abelvesa@kernel.org`（Abel Vesa，`M:3513 R:` ARM/QUALCOMM SUPPORT；`get_maintainer.pl` git-mode 对 0001 输出含他）。
  Cc 6 → 7；To 不动（`andersson@kernel.org,konradybcio@kernel.org`）。

### 1.2 `patches/upstream/m8-mdss-v6-20261202/SEND.sh`

- `:42` **To** 补 `freedreno@lists.freedesktop.org`（`M:8500 L:`，与 arm-msm/dri-devel 同列；与兄弟件 ping-02 的 To 同形）。To 2 → 3。
- `:44` `konrad.dybcio@oss.qualcomm.com` → `konradybcio@kernel.org`；`dmitry.baryshkov@oss.qualcomm.com` → `lumag@kernel.org`（`M:3512` / `M:8493`）。
  顺带把 `<Name <addr>>` 的显示名写法压成裸地址（解析等价，避免再被 `getaddresses` 折叠）。
- `:45` `abel.vesa@oss.qualcomm.com` → `abelvesa@kernel.org`（`M:3513`）；**新增** `Rob Clark <robin.clark@oss.qualcomm.com>`（`M:8492 M:`，F: drivers/gpu/drm/msm/）。Cc 6 → 7。
- ⚠ 文件头注释 `:11-14` 仍写「收件人来源 = v5 实际发送记录」——本轮按「只改 To/Cc 行」的边界**没动注释**，
  注释与收件人的口径差已登记在 §7。

### 1.3 `patches/upstream/aw88461-20261201-v3/SEND.sh`

- `:25` 删 `alsa-devel@alsa-project.org`（MAINTAINERS 全库 `^[LRM]:.*alsa-devel` 0 命中；`SOUND` 段 L: 只有
  `linux-sound@vger.kernel.org`，`M:26279`）。Cc 11 → 10；`linux-sound` 仍在（SEND.sh `:68` 的断言照旧过）。

### 1.4 两处草稿首部（4 封 ping 里的非规范地址）

- `out/mail-20261209/ping-01-a2-battmgr.txt:13`：`konrad.dybcio@oss.qualcomm.com` → `konradybcio@kernel.org`（`M:3512`）。
- `out/mail-20261209/ping-02-p3-gamma-lut.txt`：删掉改前 `:14` 的 `Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>`
  （同人双投；`:15` 的 `lumag@kernel.org` 保留，`M:8493`）。Cc 9 → 8。
- 两处都是**只改首部行**：正文、`In-Reply-To`、`Subject`、`§FACTS/§GATES` 注记逐字未动（文本改动 = 1 行替换 + 1 行删除；草稿在 `out/`
  下、被 `.gitignore:51`（`/out/*`）忽略，所以 `git diff` 里看不到 —— 回滚见 §8）。

复核后**不需要动**的：`ping-03`（mchehab 已在 `:16`）、`ping-04`、`wcn7861-bt-v3`、`dwc3-v17`（逐地址与审计表相同）。

## §2 `BASELINE.tsv`（7 个系列）

列口径照现有件 `<file>\t<tree_ref>\t<blob sha>`，只登记**被改文件**（新增文件无 pre-image）。第三列一律现查
`git -C ~/elden-cache/src/geekidos-linux rev-parse <tag>:<path>` 并与补丁 `index <pre>..` 前缀交叉核对：

| 系列 | tree_ref | 依据 |
|---|---|---|
| battmgr-sdp-20261129-v17 | `torvalds@v7.4-rc4` | qcom_battmgr.c = `58e238e6fb2a1…` = 补丁 index pre-image；SENT.md 亦记 rebase 到 v7.4-rc4 |
| dpu-gamma-lut-v2-…-sent-20261117 | `torvalds@v7.3-rc7` | dpu_crtc.c = `42d0a529b4…` = index pre-image |
| m4-camss-v2-20261031 | `torvalds@v7.3-rc7` | camss-csid.c / camss-video.c 两个 blob = index pre-image；cover 明写 "apply on v7.3-rc7" |
| dwc3-v17-20261130 | `torvalds@v7.4-rc5` | 6 个 blob 全等于 v17 的 index pre-image |
| aw88461-20261201-v3 | `torvalds@v7.4-rc4` | 3 个 blob 与 v7.4-rc4 相同（**README 写的 v7.4-rc3 与实测不符**，见 §7） |
| m8-mdss-v6-20261202 | `torvalds@v7.3-rc7` | 4 个 blob = index pre-image |
| elden-dts-v10-delta-20261205 | `qcom@for-next` | cover `base-commit: ca0eb21c2777`；pre-image blob `73f4452` 只存在于 qcom for-next（mainline 无此 dts）⇒ 不写 torvalds |

`tree_ref` 的解析路径只有 `torvalds|mainline` 与 `drm-misc` 两条（`scripts/send-preflight.sh:215-234`），所以前 6 个系列
现在都能越过 `:199-203` 的「无 BASELINE.tsv ⇒ rc=2」。

## §3 探针：结构门真的开了（`preflight-probe.txt`）

```
# 对照件（未补 BASELINE.tsv）
$ send-preflight.sh --series patches/upstream/sm8250-widgets-20261202 --no-rcpt
baseline tree undeterminable: sm8250-widgets-20261202 无 BASELINE.tsv…   → rc=2
# 本轮补过的件
$ send-preflight.sh --series patches/upstream/aw88461-20261201-v3 --no-rcpt
baseline_tag: v7.3.6
baseline_source: BASELINE.tsv tree_ref=torvalds@v7.4-rc4（mainline ⇒ PRISTINE_SRC + BASE_TAGS）
VERDICT: OK（全部门绿，可进入 SEND 流程）        → rc=0
# elden-dts：仍 rc=2，但**消息不同**（不再说「无 BASELINE.tsv」）
baseline tree undeterminable: … tree_ref=qcom@for-next 别名 qcom 无本地克隆映射…   → rc=2
```

两条必须说清的读数：

1. `baseline_tag: v7.3.6`——mainline 分支**不用** `tree_ref` 里的 tag，用的是 `BASE_TAGS` 默认值（`:72`）：
   `tree_ref` 只决定「走哪棵树」，tag 仍要显式 `--base`。这是工具既有行为，不是本轮引入；已列 §7 残余 ①。
2. elden-dts 的 rc=2 是**对的**：它的真基线是 qcom for-next（本地无克隆），写 `torvalds@…` 会得到「文件不存在」的假红并
   把「不猜」变成「猜错」。要么补 qcom for-next 克隆，要么发送时显式 `--tree <克隆> --base ca0eb21c2777`。

## §4 `mail-draft-check.py`：把「SKIP 空绿」修成真判

旧行为（HEAD）：4 封 ping 草稿首部前有 `STATUS:/系列 =/链接` 说明，`email.message_from_bytes` 在第一条非首部行收尾，
解析出 **0 个收件人** ⇒ 走「缺 To:/Subject: ⇒ 不是草稿」分支打 **SKIP**，退出码 0 —— gate 的绿是空的。

改动（`scripts/mail-draft-check.py`）：

- `header_block()`：RFC 解析拿不到 To/Cc 时，抽「首部行 + 折行续行」组成首部块再解析（`kind=header-block` 显式标出）。
- **缺 To/Subject ⇒ FAIL**（不再 SKIP）。只有「首部块里连 To/Cc/In-Reply-To 都没有」的件才 SKIP；
  另把两类取证件显式归入 SKIP：首行 `#` 注记块（lore 回取件/原件摘录）、含 `RCPT TO:` 的 `git send-email` 日志。
- B 视角（「真会发给谁」）改为**发送器真模型**：`~/.local/bin/send-mail-ustc.py` 2026-11-17 起用
  `compat32 + get_all + 折行拼回 + 逗号切`（该文件 `:28-50` 原文），旧版「逐行只读第一行」的模型早已落后 ⇒
  折行不再判红（改记 WARN），A≠B 的牙改由**真会拆错**的形态承担（自检 NEG③ = 显示名里带逗号）。
- 正文边界：带前置说明的草稿取「首部块后第一条分隔线 → 下一条分隔线」，草稿尾部 `§FACTS/§GATES` 中文注记
  不再被当成正文非 ASCII（否则 4 封 ping 会假红）。
- `--self-test`（新增，11 条断言，含两条指定 NEG）：
  `PASS=11 FAIL=0`，其中「**NEG①：缺 To 的草稿 ⇒ 必须 rc=1**」「**NEG②：折行 Cc 续行上的地址必须被看见（RFC 与发送器模型都 4 个）**」。

回归（同一批 107 份历史草稿）：FAIL 14 → 2。少的 12 份是旧「逐行模型」对折行回复件的假红（真发送器早已修）；
多的 0 份；留下的 2 份 `out/mail-20261202/panel-4of4-reply-{A,B}.draft.txt` 是正文含 U+2014 em dash 的**真阳性**（历史草稿、未投）。

## §5 10 组 archive 期历史事件：裁定 = 暂不补记（28 轮父代理已裁）

裁定沿用 28 轮父代理结论：**不并入 `versions/send-log.tsv`**（本 lane 一行未动）。逐条证据与原因仍在
`out/mail-audit-20261206/rate/reconcile.tsv` 后半（10 行 `in_log=N`），这里只写「为什么补会重复计数」：

1. **台账的语义是频率门，不是投递史**：键 = `域|列表|family` 的「1 次/UTC 日」。那 10 组都在 11-17..11-30，
   **全部落在 `--stats --days 7` 窗口之外**（今天 12-06），补了不改变任何「今天还能不能发」的判定，只把窗口内
   事件数（现 38）与总行数搅在一起 —— 而本次新加事件以后还会被后续轮反复引用。
2. **归档目录数 ≠ 投递次数**（实测）：`archive/topics/patches-upstream/dwc3-v10-20261118/` **没有 SENT.md**
   （从未投，只是备料副本），而 `dwc3-v10-20261120/SENT.md` 的 cover MID 是 `20261117052137…`（**11-17** 的发送，
   目录名却是 11-20）⇒ 按 SENT.md 逐目录补记会同时**多计一次**和**记错日期**。同族的 `dwc3-v12/v13-20261123`
   又是同日两投（09:53Z / 11:08Z，即 12-05 事故的同型），补记必须逐条判「是不是同一个 MID 的副本」，
   这是人工考古，不是机械回填。
3. **缺机器可读的收件人**：`aw88461-v2` 的 `logs/` 已不存在（SENT.md 只有「12 收件人」计数）、
   `v4l2-compliance-iris` v1–v3 日志只有姓名没有地址 ⇒ 键生成不了；硬补只能是手抄，违反「每条论断附可复现证据」。
4. **真正的修法在工具侧**：扩 `send-rate.py discover_logs()` 到 `send-*.log`/`sent-*.log`/`archive/**`
   （28 轮报告 §2.3 已把三个成因写死），以及给 `send-mail-ustc.py` 通道加 `| tee …/logs/sent-*.log`。
   这是下一轮的工具活，不是本轮往台账里塞行。

⇒ 结论：**暂不补记**；台账本轮的读数是「53 条事件 / 近 7 天 38 条」，任何新一轮若真要补，必须先按 MID 去重
再按 §2.3 的工具侧修法重跑 backfill，而不是按目录遍历。

## §6 复跑命令

```
python3 scripts/mail-draft-check.py --self-test                                   # PASS=11 FAIL=0
python3 scripts/mail-draft-check.py out/mail-20261209/ping-0*.txt                 # rc=0（4 封，WARN=折行）
python3 scripts/mail-draft-check.py --quiet out/mail-*/*.txt patches/upstream/*/mail-body.txt   # FAIL 2（历史 em dash）
bash scripts/send-preflight.sh --series patches/upstream/aw88461-20261201-v3 --no-rcpt          # rc=0
bash scripts/send-preflight.sh --series patches/upstream/elden-dts-v10-delta-20261205 --no-rcpt # rc=2（qcom 无克隆）
python3 scripts/send-rate.py --self-test                                          # PASS=20 FAIL=0（未改台账）
bash .pi/plans/2026-12-06-第二十九轮-通信收尾-精简二刀-supervisor复现/gate.sh --lane a
awk -F'\t' 'NF>=3 && $1 !~ /^#/{print $1"\t"$2"\t"$3}' patches/upstream/*/BASELINE.tsv
```

## §7 残余风险（交父代理裁，本 lane 不改）

1. **`tree_ref` 的 tag 不参与 mainline 解析**（`send-preflight.sh:72` 的 `BASE_TAGS` 仍是 `v7.3.6-base v7.3.6`）：
   补了 BASELINE.tsv 只解决「树可判」，`--series` 单跑仍会用 v7.3.6 做 `git apply --check`。要真用记录里的 tag
   得在它 mainline 分支里 `BASE_TAGS=$branch`（改的是 preflight 本体，超出本 lane 边界）。
2. **`m8-mdss-v6/SEND.sh:11-14` 的注释仍写「收件人来源 = v5 实际发送记录」**，与实际收件人（补了 Rob Clark/freedreno、
   改了三个 canonical 地址）不一致；按「只改 To/Cc 行」的边界没动注释。
3. **`aw88461` README 的基线自相矛盾**：`README.md:59,67` 记 v7.4-rc3，实测 pre-image blob 与 **v7.4-rc4** 相同。
   台账按实测记 rc4；README 待下一轮改（本 lane 不碰 README）。
4. **`send-preflight.sh` 的 receipt 目录多了 1 份本轮探针件**
   （`reports/artifacts/send-preflight/aw88461-20261201-v3-20261206T034230Z.txt`，rc=0 全绿）；它是探针副产物，
   不是外发凭证（`grep -c 'RCPT TO' = 0`，`--no-rcpt`）。
5. **`mail-rcpt-dedup.py` 对多行 `CC="$CC,…"` 只看到第一行**（m8-mdss 报 `Cc=2`）——既有缺陷，与本轮改动无关，
   但会让「SEND.sh 收件人集合」的防重读数偏小；要修得改它的 `parse_send_sh()`。

## §8 回滚

- `SEND.sh` 三件：`git checkout -- patches/upstream/{elden-dts-v10-delta-20261205,m8-mdss-v6-20261202,aw88461-20261201-v3}/SEND.sh`。
- 7 份 `BASELINE.tsv`：都是**新增**文件，`rm patches/upstream/{…}/BASELINE.tsv` 即净。
- 两份草稿首部：草稿在 `out/` 下、被 `.gitignore:51` 忽略 ⇒ `git checkout` 回不来，按文本改回：
  `out/mail-20261209/ping-01-a2-battmgr.txt:13` 改回 `    Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>,`；
  `out/mail-20261209/ping-02-p3-gamma-lut.txt` 在 `Cc: Abhinav Kumar …` 与 `    Jessica Zhang …` 之间补回
  `    Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>,` 一行。
- `scripts/mail-draft-check.py`：`git checkout -- scripts/mail-draft-check.py`（本轮全部改动都在该文件内，含 `--self-test`）。
- 台账/草稿正文/补丁/`Subject`/`send-approval` 状态：**本轮一行未动**。
