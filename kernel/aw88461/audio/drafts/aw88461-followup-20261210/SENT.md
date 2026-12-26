# SENT —— aw88461 三封回信（Marco Giunta），r73 / 2026-12-10

> 授权：用户本轮 H35「h35 可以发」；总管同轮就收件面一处冲突裁定「选 A」（删死地址后发）。
> 范围：**只发这三封回信**。本目录的 10 枚增量补丁系列**未发**（今日频门被 B14 占满 3 键，
> 系列排 12-11，由 L0 排定时器）。订阅未动，`SEND.sh --yes` 未跑。
> 收件面事实：**三封回信的 Cc 已按 PITFALLS #808 修干净**——`wangweidong.a@awinic.com`
> （黑名单 `upstream-554-doesnt-exist`，since 2026-12-01，v1/v2/v3 已因此产生 9 封退信）已从
> 三封的 Cc 中移除。**与 v3 的差异 = 仅删该死地址**，其余 11 个收件人逐字不动。

## 1. 三封的实发读数

| # | 稿 | Message-ID（实发，Sent Items 逐字回读） | UTC 时刻 | rc | 收件人 |
|---|---|---|---|---|---|
| 1 | `reply-marco-cover.txt` （Re: v3 0/2） | `<179688833352.884616.17789967785359407865@mail.ustc.edu.cn>` | 2026-12-10T07:38:53Z | 0 | To 1 + Cc 11 = **12** |
| 2 | `reply-marco-binding.txt` （Re: v3 1/2） | `<179688833891.884747.3640909126048405176@mail.ustc.edu.cn>` | 2026-12-10T07:38:58Z | 0 | To 1 + Cc 11 = **12** |
| 3 | `reply-marco-driver.txt` （Re: v3 2/2） | `<179688834419.884897.12892276800127849329@mail.ustc.edu.cn>` | 2026-12-10T07:39:04Z | 0 | To 1 + Cc 11 = **12** |

投递方式：`python3 ~/.local/bin/send-mail-ustc.py <file> --send`（USTC SMTP 465/SSL），
**串行**发，#N 的 rc=0 才发 #N+1。逐封原始输出 = `logs/sent-{1-cover,2-binding,3-driver}.txt`，
门读数 = `/out/mail-r73/aw88461-replies/logs/gates-r73.txt`。
发送用的副本在 `/out/mail-r73/aw88461-replies/reply-marco-*.txt`（本目录的 r72 草稿**未改写**，保留原样）。

## 2. 最终 Cc 名单（三封完全相同，11 人）

```
Cc: alsa-devel@alsa-project.org, broonie@kernel.org, conor+dt@kernel.org,
    devicetree@vger.kernel.org, krzk+dt@kernel.org, lgirdwood@gmail.com,
    linux-kernel@vger.kernel.org, linux-sound@vger.kernel.org, perex@perex.cz,
    robh@kernel.org, tiwai@suse.com
```
计数 = **11**。**与 v3 的差异 = 仅删 `wangweidong.a@awinic.com`**（其余 11 个逐字相同，含顺序）。
`To:` = `Marco Giunta <marco_giunta@outlook.it>`（三封相同）。

## 3. 线程头核对（发前逐封比对原始评审信）

| 稿 | In-Reply-To | 原信 | 结论 |
|---|---|---|---|
| cover | `<SN6PR19MB23034C28CA28448103776330FC552@…outlook.com>` | `out/mail-20261210/aw88461-marco/mail-12052.eml`（Marco, 2026-12-09T16:02:34+0100, 「Re: v3 0/2」） | ✅ 接对：回的是 cover 那条 |
| binding | `<SN6PR19MB2303D97C08A4E455D5312E8FFC552@…outlook.com>` | `mail-12053.eml`（16:04:05+0100, 「Re: v3 1/2」） | ✅ 接对 |
| driver | `<SN6PR19MB23031A4D5E001CD5AA267EF6FC552@…outlook.com>` | `mail-12054.eml`（16:05:18+0100, 「Re: v3 2/2」） | ✅ 接对 |

`References` = 我方 v3 对应件 MID + 上面那条 In-Reply-To，两级齐全
（cover ↔ `…2982169-1-`、binding ↔ `…2982169-2-`、driver ↔ `…2982169-3-`）。
**三条 In-Reply-To 与 Marco 原信 Message-ID 逐字符相同**，Subject 前缀 `Re:` 与原文一致。

## 4. 发后复核

- **lore（第一判据）**：三封全部进档，`mailctl lore-search "aw88461"` 命中且 MID 逐字相同
  （`lore/<n>.raw` 已取回）：cover `07:39:17Z`、binding `07:39:17Z`、driver `07:39:24Z`。
  `mailctl lore linux-sound <三个 MID>` 全部 200（list = `linux-sound`）。
- **patchwork（第二判据，非第一）**：已把两封作为 comment 摄入到对应补丁——
  `15040458`（binding）comment `2026-12-10T07:38:58`、`15040459`（driver）comment `2026-12-10T07:39:04`。
- **退信面**：`mailctl search "Undelivered" --days 1` = 0 条（删死地址的直接效果，对照 #808 的 9 封退信）。
- **台账**：`versions/send-log.tsv` 66 → **69** 行（+3），三行由 `send-rate.py --record` 写入，未手改；
  复查 `--check` 现在报「同一地址今日已 3 封，上限 3」⇒ **今日不再向 marco_giunta@outlook.it 发任何件**。

## 5. 下一步（不在本文件执行）

1. **10 枚增量补丁系列**：今日频门被 B14 占满 3 键 ⇒ 排 **12-11**，由 L0 排定时器；发前仍需
   真机播放回归（PLL 等待 20 ms / 静音后 5 ms）+ DAPM 起机结论。
2. `TASKS/next` 与 M 行回填由 **L0** 做（本文件只作证据指针）。
3. 等 Marco 对三封的答复；若他要求 profile/ABI 方案再另起讨论（回信已承诺先给「Playback Switch
   与 profile」的 ABI 系列）。

---

# 续：11 枚系列实发（2026-12-11T03:58Z，第七十五轮）

> 授权：用户 2026-12-11 会话内「h37、h35可发」⇒ `send-approval.sh --approve --by user`
> （指纹 `36fff6f6e0103bbbea7886df2af1b375c38c526b7cc2be4d76985236957d0d44`，与申请时一致）。
> 投前门：`send-preflight.sh` 收据 `reports/artifacts/send-preflight/aw88461-followup-20261210-20261211T035727Z.txt`
> = **VERDICT: OK**（`--tree ~/elden-cache/src/sound-for-7.5 --base f8943fa8851c`；树已从 /tmp 持久化）。

## 6. 11 封实发读数

| 项 | 读数 |
|---|---|
| 命令 | `bash patches/upstream/aw88461-followup-20261210/SEND.sh --yes` |
| 结果 | **11/11 `Result: 250`**；日志 `logs/sent-20261211-115836.txt`（12 528 B） |
| 时刻（首封） | `2026-12-11T03:58:26Z`（`send-rate --record --from-log` 取自日志） |
| MID 族 | `<20261211035836.2233433-1..11-xiaqinghuan@mail.ustc.edu.cn>` |
| 线程 | cover 无 `In-Reply-To`/`References`（新线程，SEND.sh 第 3 步实测） |
| 收件面 | To `broonie@kernel.org`；Cc 9（linux-sound / devicetree / lkml + 6 人）；死地址仍为空 |
| 台账 | `versions/send-log.tsv` += `2026-12-11T03:58:26Z aw88461-followup-20261210`（8 键） |

## 7. 投前门（当日原始读数）

- `send-rate.py --check --from-send-sh …/SEND.sh` → 8 键全 **clear**、rc=0（当日两封回信按 §7③ 不占额度；该语义本轮已修为 `reports/send-rate-reply-semantics-20261211.md`）
- `send-approval.sh --approve` 自跑频率/节奏门 = clear（列表 7 天 ≤2、同族 ≥2 天）
- `send-preflight.sh`（`--series` + `--send-sh` + `--tree` + `--base`）= **OK**

## 8. lore 回读（2026-12-11T12:2xZ 已回填）

**11/11 在档**（`linux-sound`；本系列 Cc 不含 `alsa-devel`，那里查不到是预期）：

| # | raw 字节 | # | raw 字节 |
|---|---|---|---|
| 0/10（cover，MID `-1`） | 7 556 B | 06/10（`-7`） | 11 169 B |
| 01/10（`-2`） | 7 070 B | 07/10（`-8`） | 9 482 B |
| 02/10（`-3`） | 9 401 B | 08/10（`-9`） | 7 403 B |
| 03/10（`-4`） | 8 189 B | 09/10（`-10`） | 8 284 B |
| 04/10（`-5`） | 6 142 B | 10/10（`-11`） | 17 864 B |
| 05/10（`-6`） | 11 086 B | | |

复核命令（逐枚，`-N` 为 MID 的 `…2233433-N-…`）：
```sh
for i in $(seq 1 11); do
  python3 scripts/mailctl.py lore linux-sound 20261211035836.2233433-$i-xiaqinghuan@mail.ustc.edu.cn -o /tmp/r76all-$i
done
```
注：发后 ~10 min 内仍间歇 403/404（Anubis），12:2xZ 逐枚可取；`-10`/`-11` 首次 MISS、重查即命中。

## 9. 后续
- `0011`/`0012` 仍在 `deferred/`：同族两版间隔 **≥2 天** ⇒ 最早 **2026-12-13** 单独一版（需重新 `--request`）。

