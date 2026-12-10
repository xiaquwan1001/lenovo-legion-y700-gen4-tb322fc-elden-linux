# LANE-m — aw88461 三封回信实发（H35）— 2026-12-10

状态：**完成**（第七十三轮）。只发了三封回信；**系列补丁未发**。

## 授权

- 用户本轮 **H35「h35 可以发」**（三封回信）。
- 收件面一处冲突由总管当轮裁定「**选 A**」：从 Cc 删掉黑名单死地址后发。

## 实发（串行，逐封 rc=0 才发下一封）

| # | 稿 | Message-ID | UTC | rc |
|---|---|---|---|---|
| 1 | Re: v3 0/2（cover） | `<179688833352.884616.17789967785359407865@mail.ustc.edu.cn>` | 07:38:53Z | 0 |
| 2 | Re: v3 1/2（dt-bindings） | `<179688833891.884747.3640909126048405176@mail.ustc.edu.cn>` | 07:38:58Z | 0 |
| 3 | Re: v3 2/2（codecs） | `<179688834419.884897.12892276800127849329@mail.ustc.edu.cn>` | 07:39:04Z | 0 |

收件人：To 1 + Cc **11** = 12/封。

## 门（发前，逐封；原始输出 = `out/mail-r73/aw88461-replies/logs/gates-r73.txt`）

- ① `msg-style-check --reply`：3/3 **rc=0 GREEN**（12/10/12 行自有正文）。
- ② `mail-rcpt-check`：**先 RED**（`wangweidong.a@awinic.com`，黑名单 #808）⇒ 删该地址后
  3/3 **rc=0，REJECTED=0**（余 12 个 UNKNOWN = 探针源不可达，非判据）。
- ③ `send-rate --check --to marco_giunta@outlook.it --series reply-marco`：3/3 **rc=0**（发前 0/3）。
- 凭据：`pi-smtp-check` **rc=0**。

## 修收件面的方式（重要，防下轮误判）

- **没有改 r72 草稿**：`patches/upstream/aw88461-followup-20261210/reply-marco-*.txt` 原样保留。
- 发送用的是副本 `out/mail-r73/aw88461-replies/reply-marco-*.txt`，只删 `Cc` 里的死地址；
  python 断言 header 之后的 **body 三封逐字节相同**（sha256 `bed0dc5a…`/`92897685…`/`5e93854a…`）。
- **与 v3 的差异 = 仅删该死地址**，其余 11 人逐字不动。

## 发后复核

- lore：三封**全部在档**（`linux-sound`），`07:39:17Z`/`07:39:17Z`/`07:39:24Z`，MID 逐字相同，
  raw 已取回 `out/mail-r73/aw88461-replies/lore/{1,2,3}.raw`。
- patchwork：`15040458` comment `07:38:58`、`15040459` comment `07:39:04`（第二判据）。
- 线程：三条 `In-Reply-To` 与 Marco `mail-12052/12053/12054` 的 MID **逐字符相同** ⇒ 接对。
- 退信：`Undelivered` 近 1 天 **0 条**（对照 #808 的 9 封）。
- 台账：`versions/send-log.tsv` **66 → 69**（+3，全部经 `send-rate.py --record`，未手改）；
  复查门③ = 该地址今日 **3/3 用满**，今日不再向该地址发件。

## 遗留（交给 L0）

1. **10 枚增量系列 → 12-11**（今日频门被 B14 占满 3 键，L0 排定时器）；发前仍需真机播放回归
   （PLL 20 ms / 静音 5 ms）+ DAPM-only 起机结论。
2. `TASKS/next` 与 `TASKS/UPSTREAM.md` G-E1 行回填「已回信」指针（本 lane 未碰 `TASKS/**`）。
3. 等 Marco 答复；profile/`Playback Switch` ABI 另起系列，不塞进增量集。

## 产物

- `out/mail-r73/aw88461-replies/`（发送副本 + `logs/sent-*.txt` + `logs/gates-r73.txt` + `lore/*.raw`）
- `patches/upstream/aw88461-followup-20261210/SENT.md`
- `reports/aw88461-replies-sent-r73-20261210.md`
