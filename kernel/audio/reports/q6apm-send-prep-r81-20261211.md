# q6apm 单枚的投递面备料（2026-12-11 21:2x CST，第八十轮 §3 第 1 项的落地）

> 对象 = `patches/upstream/r80-q6apm-check-20261211/`（第八十轮 lane A 备料件，L0 亲手补做）。
> 本轮（21:1x 起）做的是**投递面**：BASELINE.tsv、SEND.sh、三道外门读数、排期。
> 结论先行：**门 G1–G6 全绿；G8 今日红（12-11 频率键已被 aw88461 11 枚整批用满）⇒ 今日不可发，
> 排 2026-12-22（UTC）独占日**；审批 (`send-approval --request`) 同样被频率门挡，只能在发送当日办。

## 1 新增件（两件）

| 件 | 内容 |
|---|---|
| `patches/upstream/r80-q6apm-check-20261211/BASELINE.tsv` | `sound/soc/qcom/qdsp6/q6apm.c` ↔ `torvalds@v7.4-base` ↔ blob `4cb597d737b169134c3524465d8a7ded12b0f9d9`（现算）；含 apply 树重建命令与「torvalds 别名不带 branch ⇒ G1 必须显式 `--base v7.4-base`」的坑 |
| `patches/upstream/r80-q6apm-check-20261211/SEND.sh` | 单枚新线程投递脚本：**三道硬门内建**（门0 preflight receipt <24 h 且无 `VERDICT: FAIL`；门1 `send-approval --status` rc=0；门2 `send-rate --check --from-send-sh` rc=0），另加静态段（件数/subject 前缀/收件面/新线程/AI 披露在 tearline 下/SoB=1/mailinfo/全 ASCII/smtp 预检）与 `git send-email --dry-run`。dry-run 只报门状态不拦（不做外发），`--yes` 时任一红即 exit 1 |

## 2 收件面（MAINTAINERS `QCOM AUDIO (ASoC) DRIVERS` 现查 + 本仓 ASoC 体例）

```
To:  srini@kernel.org, broonie@kernel.org, lgirdwood@gmail.com
Cc:  linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org
```
- 频率键 = `kernel.org` / `gmail.com` / `linux-sound` / `linux-arm-msm` / `linux-kernel` / `family:r80-q6apm-check`。
- 未 Cc devicetree（本件不碰 DT）、未 Cc `oss.qualcomm.com`（无对应收件人）。

## 3 门读数（原始，2026-12-11T13:21Z 现跑）

G1–G6（命令与 receipt）：

```console
$ bash scripts/send-preflight.sh --series patches/upstream/r80-q6apm-check-20261211 \
      --tree /tmp/r80-q6apm --base v7.4-base \
      --send-sh patches/upstream/r80-q6apm-check-20261211/SEND.sh
baseline_tag: v7.4-base
tree: /tmp/r80-q6apm           # git -C build/replay-20261129/pristine-7.3.6 worktree add /tmp/r80-q6apm v7.4-base --detach
--G1 mode: single
[ok]   G1 applies clean on v7.4-base
[ok]   G2 claim check rc=0
[ok]   G3 checkpatch 无 ERROR
[ok]   G5 msg-style 绿
[ok]   G4 rcpt check 无 REJECTED
[ok]   G6 列表订阅状态全 confirmed/not-needed
[FAIL] G8 频率/节奏门拦：4 个频率键在 2026-12-11 已用满（gmail.com, kernel.org,
       linux-kernel@vger.kernel.org, linux-sound@vger.kernel.org）
VERDICT: FAIL ⇒ receipt = reports/artifacts/send-preflight/r80-q6apm-check-20261211-20261211T132104Z.txt
```

> 首次尝试用 `--tree build/replay-20261129/pristine-7.3.6` 得 **G1 FAIL**：显式 `--tree` 语义是
> 「就在这棵树里 apply」，而那棵树的 HEAD 是 `daily-736-clean`（`b479fc447`）不是 `v7.4-base`
> ⇒ 必须先 `worktree add … v7.4-base` 再指 `--tree`。记进 BASELINE.tsv。

SEND.sh dry-run（避开外发，信封面正确）：

```console
$ bash patches/upstream/r80-q6apm-check-20261211/SEND.sh      # 默认 dry-run
❌ 门0：未找到含 PREFLIGHT_OK 的 receipt（dry-run：只记录，不拦）
❌ 门1：未获用户二次核对批准（send-approval --status rc=…）（dry-run：只记录，不拦）
❌ 门2：频率门拒（rc=1）…（dry-run：只记录，不拦）
  披露在 tearline 下 ✓（tearline 第 14 行 / 披露第 15 行）  SoB=1 ✓  mailinfo OK  全 ASCII ✓
  RCPT TO:<srini@kernel.org> / <broonie@kernel.org> / <lgirdwood@gmail.com>
  RCPT TO:<linux-sound@vger.kernel.org> / <linux-arm-msm@vger.kernel.org> / <linux-kernel@vger.kernel.org>
  Subject: [PATCH] ASoC: qcom: qdsp6: q6apm: check the return value of commands
  Message-ID: <20261211132153.3518376-1-xiaqinghuan@mail.ustc.edu.cn>
  linux-sound 在收件人里 ✓（日志 logs/dry-run-20261211-212153.txt）  rc=0
```

`send-approval --request` 当日**被同一道频率门挡**（rc 非 0，报 4 键已满）⇒ 审批件只能在发送当日生成
（与 H19/H39 同一形态）。

## 4 排期（口径 = 频率门 + 既有 `out/mail-20261209/CALENDAR.tsv`）

- 12-11 已实发 aw88461 11 枚（03:58:26Z）⇒ 4 键当日满。
- 12-12 ping-06 / 12-13 ping-02 / 12-14 ping-03 / 12-15 wcn7861-bt-v5 / 12-16 ping-04 / 12-17 ping-08 /
  12-18 ping-07 / 12-19 ping-01 / 12-21 elden-dts v13 —— 每封都 Cc `linux-kernel@` ⇒ 当日本件必红。
- **12-20** = 留给 aw88461 0011/0012（同族 48h 后、且必须独占一个 UTC 日；12-13 与 ping-02 撞键已排除）。
- ⇒ **本件排 2026-12-22（UTC）**：`send-rate --check --date 2026-12-22 --from-send-sh SEND.sh`
  现跑 = 5 键 clear + `linux-sound` 窗口 1/2（12-11 那次）⇒ rc=0。当日须**重跑**（不是预先信用）。

## 5 发送日的六步（照 H19/H39 的形态，一步不许省）

```bash
D=2026-12-22
# 0) 重建 apply 树（v7.4-base）
git -C build/replay-20261129/pristine-7.3.6 worktree add /tmp/r80-q6apm v7.4-base --detach
# 1) 频门当场
python3 scripts/send-rate.py --check --from-send-sh patches/upstream/r80-q6apm-check-20261211/SEND.sh
# 2) preflight（G8 当日须绿）
bash scripts/send-preflight.sh --series patches/upstream/r80-q6apm-check-20261211 \
     --tree /tmp/r80-q6apm --base v7.4-base --send-sh patches/upstream/r80-q6apm-check-20261211/SEND.sh
# 3) 呈用户核对（APPROVAL-REQUEST.md）
bash scripts/send-approval.sh --request --series patches/upstream/r80-q6apm-check-20261211 \
     --send-sh patches/upstream/r80-q6apm-check-20261211/SEND.sh
# 4) 用户批准后
bash scripts/send-approval.sh --approve --series patches/upstream/r80-q6apm-check-20261211 --by user
# 5) 实发 + 台账
bash patches/upstream/r80-q6apm-check-20261211/SEND.sh --yes
# 6) SENT.md + lore 回读 + patchwork 状态
```

## 6 未做（诚实记）

- **未实发**（频率门 + 无当日审批）；**未上机**（本轮不碰设备，行为面证据只有 vk205 冷启上的
  等价代码路径，见 README §5.1）。
- 当日若 `linux-sound` 窗口被 12-20 那次（aw88461 0011/0012）占成 2/2，本件仍可发（上限 2）；
  若再挤进第三个 linux-sound 系列则顺延。

## 指针

- 件：`patches/upstream/r80-q6apm-check-20261211/{0001-*.patch,README.md,GATES.md,BASELINE.tsv,SEND.sh}`
- 台账：`TASKS/UPSTREAM.md` §7（ASoC q6apm 行）、`out/mail-20261209/CALENDAR.tsv`（12-22 行）
- 人：`TASKS/HUMAN.md` **H43**（发送当日一句「可以发」）
