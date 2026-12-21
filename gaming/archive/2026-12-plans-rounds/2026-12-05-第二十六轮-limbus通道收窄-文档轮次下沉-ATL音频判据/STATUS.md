# STATUS — 第二十六轮（2026-12-05 23:1x CST 起）

| lane | 状态 | 父代理独立复核 | 读数 |
|---|---|---|---|
| a limbus 通道收窄 | ✅ 交付 | `gate.sh --lane a` **rc=0**（14/14 ok）；阴性对照「改坏 verdict 取值 ⇒ rc=1（A2 1 行 verdict 越界）」 | 矩阵 14 行 = 6 in-window / 7 out-of-window / 1 undecided；hackTime 47/49/47/81/87/89 ms（只读取回 6 份 `.hkr`）；NEG phoc hits 0（沿用 r24 §6）；锁窗 22:56:50–22:56:56 CST |
| b 文档轮次下沉 | ✅ 交付 | `gate.sh --lane b` **rc=0**；**逐行零丢失复核**（不信任子代理给的区间）：下沉件里「非原件行」**0**、原文件被删的 **58(INDEX)/188(NEXT) 行全部**在 sink 出现；7 段 sha 对逐条相符 | INDEX **112 131 → 80 374 B**、NEXT **98 682 → 54 957 B**、INDEX 超长行 **38 450 → 19 051 B**；`check-progress-counts --selftest` / `doc-assets` / `docs-health` / `doctor --staged-fast` 全绿；无 md 整件删除；孤儿名单 `out/doc-trim4/sessions-orphans.tsv` |
| c ATL 音频判据+MediaCodec | ✅ 交付（父代理改 1 处数字 + 1 处门判据） | `gate.sh --lane c` **rc=0**；造坏对照：把唯一 `audio=audible` 行改成 `silent` ⇒ **rc=1**（修门后才红，见下） | 矩阵 6 行 / ran_ok=5；tunnel **audio=audible RMS=4632.3**（peak 32768 / ratio 0.0569，parec + 专用 null-sink + `--tap`）；`--self-test` **PASS=9 FAIL=0（5 NEG）**；MediaCodec **present 23（stub 14 / 真实现 9）: missing 9** ⇒ 判「整块未构造」；基线两前缀 md5 前后一致 |

## a 的复核锚点（父代理亲验，非子代理自报）
- `column -t out/limbus-r26-20261205/channels.tsv` ⇒ 14 行；`awk -F'\t'` 统计 6/7/1 与子代理回执逐项同。
- `out/limbus-r26-20261205/hkr-*` 6 份原文核对：`Root_Detection$%^1` / `ErrCode$%^20059` / hackTime 47–89。
- `device-session-r26.log` 显示仅 `ssh`(uname/uptime/droidloomctl status/ls) + `scp` 读，两笔 device-lock 窗口，无写命令。
- 口径精度已核：6 份 `.hkr` 是**本轮只读取回**（设备侧 20:37–20:47 CST 生成），不是本轮新 launch ⇒ 报告写「本轮取回」不写「本轮运行」，无夸大。

## 待父代理裁决（lane a 提出）
1. `maps_fd_reread` 1181 次 → undecided；补齐需新采集（sys_exit 面 + ≤8 MB/CPU 缓冲），**是否投**。
2. 是否要求「本轮新阴性对照进程」（现沿用 r24 的 phoc，已在 neg.tsv 登记理由）。
3. 下一轮单变量候选 = in-window 的 4 类通道（成本/风险表见 `reports/limbus-channels-r26-20261205.md` §6）。

## c 的复核发现（父代理，两处真问题）
1. **数字漂移**：报告初稿写「31 行 / present 22 / 真实现 8」，磁盘计数是 **32 行 / present 23 / 真实现 9**
   （`awk -F'\t' 'NR>1{print $2}' out/atl-r26-20261205/mediacodec-symbols.tsv | sort | uniq -c`）⇒ 已在报告 §数字处更正并留更正说明。
2. **门自身太宽（新 PITFALLS #848）**：C4 初版 `grep -qi audible` 会命中 `audio_note` 里的 `AUDIBLE_RMS=200`，
   把唯一 audible 行改成 silent 仍判绿 ⇒ 改为「按表头列名取 `audio` 列字面值 == audible 且同行 `attribution == ran_ok`」；
   重跑：造坏 **rc=1**、恢复 **rc=0**。

## b 的复核（父代理）
- 独立算法：把 `git show HEAD:INDEX.md` / `TASKS/NEXT.md` 与下沉件做**多重集比对** ⇒ 下沉件 0 行非原件；被删行 0 行未进 sinks。
- 新增行只有「指针 / 本轮摘要 / 开放项短表」：INDEX 8 行、NEXT 14 行（逐条看过内容）。
- 我自己同步 §0 摘要时 FIRST 把 NEXT 推到 **55 251 B**（撞回门限 55 000）⇒ 已压缩成一行指针（54 957 B）后重跑门 rc=0 —— 记录在案，说明门在看我自己的改动。
- 过时行更正：NEXT 短表原写「WCN7861 v3 备料就绪但未发（12-06 解禁轮再投）」，与同日裁定（**冻结不发**）矛盾，已改。

## 收口后补记（父代理，据 lane b 回执）
- **口径钉死**：B3 的「>300 B 行累计」实际是按**字符**数（`awk length()` + UTF-8 locale），门限 20 000 字符；
  同一遍在 `LC_ALL=C` 下是**字节**、约 2.2×（INDEX：19 051 字符 / 42 028 字节）。门里现在**两道读数一起打印**并注明非门限，
  防止下一轮有人换成字节口径后把门改成永远红或永远绿。
- **余量踏线**：NEXT 54 957 B / 门限 55 000 B，**只剩 43 B**。门新增余量提示 ⇒ 现在打 `SKIP: 余量仅 43 B（<500）`，
  下次向 §4 追加内容前必须先下沉一段（不许直接把门撞红，也不许抬阈值）。
- lane b 回执另给：`reports-orphan-check --check` rc=1(1 篇) → **rc=0 / 0 孤儿**；`TASKS/sessions` 索引级孤儿 **29 篇 / 357 260 B**（只出名单，未动文件）。
