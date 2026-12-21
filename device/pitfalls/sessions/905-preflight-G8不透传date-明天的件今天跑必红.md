# #905 `send-preflight.sh` 的 G8 频门不透传 `--date`：明天的件今天跑必红

## 现象

12-12 的 ping-06 在 12-11 当天做投前预演：

```
$ scripts/send-preflight.sh --send-sh out/mail-20261209/ping-06-m6-dsi-phy.txt --base v7.3.6 …
G1 ok / G2 PASS / G3 0 errors / G4 REJECTED=0 / G5 RED / G6 ok / G8 FAIL
```

G8 红的理由不是件有问题：12-11 当天 `gmail.com` / `kernel.org` / `linux-kernel@vger` 三个日限键已被
`03:58:26Z` 的 aw88461 followup 用满（同日 11 枚 + 4 封回信）。**G8 判的是「今天」，不接受 `--date`。**

## 根因

`#902` 的同一根本：`send-rate.py --check` 的 **`--date` 只移动「日限层」，不移动「节奏层」**（7 天窗 / 48h 间隔）。
`send-preflight.sh` 调 `send-rate.py` 时**没有把目标日期透传**，于是：

- 未来日的件 ⇒ G8 用「今天」的键占用判 ⇒ **假红**（本案）；
- 反过来，若今天额度是空的、而目标日会被别件占满 ⇒ **假绿**（更危险）。

`sender`/`send-approval` 侧同源；只有 `send-rate.py` CLI 的 `--date` 语义被 `#902` 覆盖过，preflight 面没覆盖。

## 判据 / 正确姿势

- **当天的件当天跑 preflight**：过 `T00:00Z` 之后再跑（跨日界后「今天」就是目标日）。
- **提前预演只能这样读**：`send-rate.py --check --date <目标日>` **+** as-of 复算（`out/mail-r76/rate-matrix-r76.py`）
   两者都 rc=0；preflight 的 G8 红必须在 receipt 里注明「日界口径」，**不得**当成件的问题去改件。
- **修复方向（留给工具面）**：`send-preflight.sh` 增加 `--date` 并透传给 `send-rate.py`，同时让它同时跑日限层 + 节奏层
   （`#902` 的 `--date` 只动一层，本身要靠 as-of 复算补）。

## 取证

- `out/mail-r78/ping06-dryrun-20261211.log`（13 步原始输出；第 4 步 `rc=2` 到 `rc=1` 的两段）
- `reports/d10-monitor-r78-20261211.md` §3（两条红项：A = 缺 `BASELINE.tsv` 必须显式 `--base v7.3.6`；B = 本条）
- 关联：`#901`（草稿不能直接喂发信脚本）、`#902`（send-rate `--date` 只动日限层）
