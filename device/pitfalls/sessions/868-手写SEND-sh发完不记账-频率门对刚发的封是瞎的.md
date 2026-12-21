## #868 手写的系列 `SEND.sh` 发完**不记账** ⇒ 频率门对「刚发出的那 7 封」是瞎的（同日第二封照样 clear）

- **何时** 2026-12-08T00:39Z aw86927 v5 实发（7 封 `Result: 250`）之后，紧接着要发测试者回信。
- **现象** 发完立刻跑 `scripts/send-rate.py --check --to zeknes0202@163.com --cc 26rote@gmail.com,dmitry.torokhov@gmail.com,linux-input@vger.kernel.org`
  ⇒ **全 clear（可发）**，而这 7 封刚刚才把 `163.com` / `gmail.com` / `linux-input@vger` 全用满。
- **根因** 记账发生在两处：① 官方 `patches/upstream/SEND-TEMPLATE.sh` 的真发分支里会自调
  `send-rate.py --record --from-log <日志>`；② 各系列**手写**的 `SEND.sh`（本例 aw86927 v5、多数历史系列）**只有发送、没有记账**。
  `send-rate.py` 自己的 `--backfill` 只扫 `logs/sent-*.txt` 且是 dry-run（`--write` 才落盘），日常没人跑。
- **判据（三条）**
  1. 发完 `python3 scripts/send-rate.py --stats --days 1` ⇒ 台账里**没有**刚发的系列（或 `send-log.tsv` 末行时间不是刚才）；
  2. 同一 `--to/--cc` 再 `--check` ⇒ 仍 clear（假绿）；
  3. 手工 `--record --from-log logs/sent-<ts>.txt --when <UTC>` 后，同一 `--check` ⇒ 变 **BLOCKED**（证明门本身没坏，是账本缺）。
- **处置** 每个系列发完**必须**补一条 `send-rate.py --record --series <名> --from-send-sh <SEND.sh> --from-log logs/sent-*.txt --when <ISO>`
  （本系列已补：`record: 2026-12-08T00:39:32Z aw86927-v5-prep-20261207 keys=163.com,…,oss.qualcomm.com`）。
  长期修法候选 = 把 `--record` 直接嵌进手写 `SEND.sh` 的真发分支（照 SEND-TEMPLATE 第 120 行抄）。
- **教训** 「门绿」= 门 + 账本两件都对才成立；发信后第一件事是**看账本末行**，不是看下一次 `--check` 的 clear。
