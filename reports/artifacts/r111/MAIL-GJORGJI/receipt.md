# r111 MAIL-GJORGJI 回执

## 1. 结论
PASS（来信已核实；回信已实发并归档；v3 判词与改版建议落盘；未发补丁、备料未改）

## 2. 产物路径
- 来信/正文：`out/mail-r111-gjorgji-20261215/incoming-14094.eml`、`incoming-14094.txt`
- 回信草稿/实发日志：`out/mail-r111-gjorgji-20261215/reply-gjorgji.txt`、`logs/sent-reply-gjorgji.txt`、`logs/sent-items-readback.txt`
- 门/线程证据：`out/mail-r111-gjorgji-20261215/gates.txt`、`thread-evidence.md`、`SENT.md`、`v3-rework-plan.md`
- 他的 RESEND v2 系列原件：`out/mail-r111-gjorgji-20261215/lore-gjorgji-series/`（9 raw）
- lore 归档回读：`out/mail-r111-gjorgji-20261215/lore-archive/reply-gjorgji-archived.raw`
- 主报告：`reports/camss-gjorgji-20261215.md`
- 台账：`versions/send-log.tsv` 追加 1 行（`rate.py --record`，reply-gjorgji-camss-20261215，2026-12-15T09:49:49Z）

## 3. 关键数字
- 来信：INBOX seq 14094，10595 B；Gjorgji 的链接 = `[PATCH RESEND v2 00/12]` 2026-11-25，**v3 未投递**（lore 12-01 起仅本封）
- 回信：MID `<179732818987.2283109.9290228283533765433@mail.ustc.edu.cn>`，2026-12-15T09:49:49Z（Sent Items seq 564 回读一致）
- 文风门：msg-style GREEN（自有 12 行 / 引用 6）；mail-style-audit GREEN（强锚点 14 / 附和 0 / 感谢 0）
- 频率闸：rc=0（5 键 clear）；lore raw 6969 B / 121 行 sha256 `bccf1729810231e6e27ec0f83a2214d285f837b8cbd73efe1ef94f687e7b5fb0`
- 冲突面：Gjorgji 09/12 与我们 v3-0002 同 `camss-video.c` pre-image `0852eb6f1315`、同两函数 ⇒ hold 0002，只留 0001（v7.4-rc6 上 `apply --check` OK，bug 在 `camss-csid.c:697`）
- v3 窗口：最早 2026-12-16T00:44:42Z（父会话先改版再 check→request→approve→send）

## 4. 复现命令
```sh
cd /home/xuqianhui/y700-elden
python3 scripts/msg-style-check.py --reply out/mail-r111-gjorgji-20261215/reply-gjorgji.txt
python3 scripts/mail-style-audit.py --thread out/mail-r111-gjorgji-20261215/incoming-14094.eml out/mail-r111-gjorgji-20261215/reply-gjorgji.txt
timeout -k 10 90 python3 ~/.local/bin/lore-query.py "https://lore.kernel.org/all/?q=f:gjorgji.rosikopulos@oss.qualcomm.com+d:20261201-"
timeout -k 20 120 python3 scripts/mailctl.py lore linux-media 179732818987.2283109.9290228283533765433@mail.ustc.edu.cn -o /tmp/recheck
```
