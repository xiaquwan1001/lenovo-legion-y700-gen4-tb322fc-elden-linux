# PLAN: 2026-12-09 第六十八轮 — 外发就绪（三封按日排） + ath12k-rescan 饥饿修复 + B21 投递件

拍板（L0，2026-12-09 11:4x CST）：本轮**零实发**（今日 `send-rate --stats` 显示 4 个键已满：kernel.org / devicetree / linux-arm-msm / linux-kernel，均 4 次；下一封最早 12-11）。
可自主推进的三件事各一 lane：① 外发就绪面（B14 12-11 首封 + B15/B17 就绪核对 + D10 分诊）；② 设备面 ath12k-rescan 饥饿（r67 §3 两条修法，本轮落「最小改」并上机量）；③ B21 板 DTS v13 投递件（12-21，五门 + SEND + 频门）。
**用户硬要求**：凡碰外发的任务书必须逐条写死五道门（见 §2-a / §2-c），子代理贴原始读数、不许绕过。

## 0. 开工读数（L0 现查，2026-12-09T03:4xZ）

| 项 | 读数 | 来源 |
|---|---|---|
| 负载 / 槽位 / 内存 | `-j21` 可用、build-slot 0/26、mem 可申请 16.6 GB | `host-load` / `build-slot list` |
| 设备 | 在线 Linux，`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`（vk200），adb 无本机设备 | `scripts/device-ctl who` |
| 今日外发 | 12-09 已发 2 封（01:55Z tplg / 03:23Z 回 Loic）；4 键满 ⇒ 本轮零实发 | `send-rate.py --stats --days 1` |
| 下一封 | B14 回 Konrad @ **2026-12-11**：频门 rc=0、风格门 GREEN、`send-approval --status` = **no-approval**（需 `--request`） | 本轮 L0 实测（见 §3） |
| 邮件日历门 | `bash out/mail-20261209/gate.sh` rc=0 | 本轮 L0 实测 |
| 工作区 | clean（仅 `versions/bot-review-sent-mids.tsv` 两行待 L0 提交） | `git status --short` |

## 1. lane 表（文件面互斥；设备只有 b 持锁）

| lane | 域 | 标签:模型 | 允许写的文件面 | gate | 依赖 |
|---|---|---|---|---|---|
| **a** | 外发就绪：B14 五门 + `--request`；B15/B17 就绪核对；D10 分诊；bot-review 一次 | mail-io:custom.ustc-pool/ustc-glm | `out/mail-20261209/**`、`out/konrad-style-tuning-20261208/**`、`reports/{outbound,comm-lane,d10-monitor}-r68-*.md`、`versions/send-approvals.tsv`（**只准经脚本写**）、`patches/upstream/{aw86927-v5-prep-20261207,wcn7861-bt-v5-20261208}/**`（只读为主，SENT 不动） | `gate.sh --lane a` | 无设备；**零实发**（今日键满 + 日期未到） |
| **b** | ath12k-rescan 饥饿：最小改（unit 时序）落件 + 上机量；对照 r67 的 +240 s | physical-exec:custom.ustc-pool/ustc-glm | `patches/local/ath12k-vht-only-20261208/**`、`logs/ath12k-r68-*`、`out/ath12k-r68/**`、`reports/ath12k-rescan-r68-*.md` | `gate.sh --lane b` | **独占设备**；零写盘 `fastboot boot`；收尾回 boot_b |
| **c** | B21 板 DTS v13 投递件：五门重跑 + SEND.sh + cover 风格门 + 12-21 频门 | code-boundary:custom.ustc-pool/ustc-qwen | `patches/upstream/elden-dts-v13-20261209/**`、`reports/elden-dts-v13-send-r68-*.md`、`logs/dts-v13-r68-*` | `gate.sh --lane c` | 无设备；`build-slot`（dtbs_check）；**不 `--request`、不实发**（L0 收口时串行做 request） |

**禁止面（全部 lane）**：不 `git push`、不 `git commit`（L0 统一提交）；不改 `INDEX.md`/`TASKS/*.md`/`versions/`（除 lane a 经 `send-approval.sh` 写的台账行）/`.pi/pending/ledger.jsonl`（SSOT 与台账归 L0，要改写进回执）；不动别的 lane 的文件面；不删 `backup/`；不写设备持久化状态（lane b 只用 `/run/systemd/system` drop-in，重启即消，收尾必须删掉并核实）。

## 2. lane 任务书要点

### a — 外发就绪（零实发；唯一允许的写外发面 = `--request` 台账）
1. **B14 回 Konrad（2026-12-11）**，正文 = `out/mail-20261209/reply-konrad/reply.txt`，SEND 绑定件 = `out/mail-20261209/reply-konrad/SEND-REPLY.sh`。逐条跑并贴原始输出：
   - ① `python3 scripts/send-rate.py --check --date 2026-12-11 --to "Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>" --cc "andersson@kernel.org,konradybcio@kernel.org,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org,abelvesa@kernel.org" --series konrad-style-tuning-20261208` ⇒ **rc 必须 0**
   - ② `bash scripts/send-approval.sh --request --series out/mail-20261209/reply-konrad --send-sh out/mail-20261209/reply-konrad/SEND-REPLY.sh` ⇒ 生成 `out/mail-20261209/APPROVAL-REQUEST.md`（若已有别的系列申请单，脚本会改名留档，属正常）+ `--status` 应为 **pending**（用户尚未 `--approve`）
   - ③ `python3 scripts/msg-style-check.py --reply out/mail-20261209/reply-konrad/reply.txt` ⇒ GREEN；**WARN 必须逐条列进报告**
   - ④ 补丁系列门：本封是回信、无补丁系列 ⇒ 显式写「`send-preflight.sh` 不适用（无系列目录）」；另跑 `bash out/mail-20261209/gate.sh` 全绿
   - ⑤ 发信日（12-11）才做的两步写进 RUNBOOK：真 MID 只认 `--send` stdout → `python3 scripts/send-rate.py --record` → `python3 scripts/mailctl.py lore-search "<Subject 片段>"` → 写 SENT.md
2. **数字复核**：正文里 10,000 / 86th / 71st 三个数字必须能指回 `out/konrad-style-tuning-20261208/` 的分析产物（`report` / `corpus` / `tools`）；若不一致**改正文再重跑 ②③**（正文一改，申请单即 stale）。把三个数字的出处（文件+行/命令）写进报告。
3. **B15（12-20 aw86927 测试者回信）/ B17（12-15 wcn7861-bt v5）就绪核对**（只核、不改稿、不 request）：B17 跑 `bash scripts/send-preflight.sh patches/upstream/wcn7861-bt-v5-20261208` + `send-rate --check --date 2026-12-15 …`；B15 跑 `send-rate --check --date 2026-12-20 …` + `msg-style-check --reply`；读数逐条记。
4. **D10 收信分诊**：INBOX 增量（人类/机器人分开计数）、H22 tplg 的 lore 是否进档（未进档只记，12-16 才 ping）、在飞系列人类回复；`bot-review-check.py --series-dir patches/upstream --cache-ttl 1800` **本日只跑一次**，`[High]` 当轮处理或登记处置。
5. **硬约束**：零实发；不许改日期参数、不许 `--override-reason`、不许跳过任何一门；任何一门红 ⇒ 停手写「未发 + 门读数」，不换版本不绕过。

### b — ath12k-rescan 饥饿最小改（设备串行）
1. 输入 = `reports/ath12k-vht-ab-r67-20261209.md` §3（时序：fastboot RAM 冷起 SSC 不出流 ⇒ `elden-sensorproxy-sync` 跑满 240 s ⇒ multi-user 迟到 ⇒ rescan After=multi-user 被拖到 +240 s）。
2. 修法（本轮只做「最小改」，根治 EPROBE_DEFER 只写取舍不实现）：`ath12k-rescan.service` 去掉 `After=multi-user.target`，改 `After=systemd-udevd.service` + `ExecStartPre=/bin/sleep 20`；**落件形态** = `patches/local/ath12k-vht-only-20261208/systemd/` 下放 unit 片段 + `apply.sh`（dry-run/`--apply`/`--rollback`），**不在设备写持久面**。
3. 上机：镜像用现成 `out/ath12k-r67/boot-elden-vk202-ath12k.img`（`fastboot boot` 零写盘；2026-12-09 存在）。drop-in 必须**开机前**在位 ⇒ 放设备 `/etc/systemd/system/ath12k-rescan.service.d/10-order.conf`，**先备份**到 `/root/ath12k-rescan-dropin-backup-20261209/`，测完删除并核实（`ls` 空 + `systemctl cat` 不再显示 + `systemd-analyze verify` 通过）。这是本轮唯一允许的设备持久化写，写前后各留读数：
   - 判据 ① rescan `journalctl -b -u ath12k-rescan` 的 start 相对 boot 的秒数 **< 60**（对照 r67 = +240 s）；
   - 判据 ② wlan0 出现且能取址（`ip -br a show wlan0`，DHCP 或静态都行）；
   - 判据 ③ `systemd-analyze verify` 对 drop-in 0 error；对照 = 去掉 drop-in 的同一镜像。
4. 收尾：删 `/etc` drop-in + 备份目录保留（或按报告写明删除）、`scripts/device-ctl who` 必须回 vk200（`7.3.6-debug-vk189-suspend-ga6726a2def8f`）、`scripts/slot-switch.sh status` 记读数。上机全程 `timeout -k`，`fastboot -s <serial>`。
5. 若设备不可达或实验核镜像缺失 ⇒ **诚实 SKIP** 并写缺什么，不许拿「能编」冒充「已量」。

### c — B21 板 DTS v13 投递件（12-21）
1. 输入 = `patches/local/elden-dts-v13-20261209/`（r67 备料：1 枚 +4 行 `&iris{okay}` + 阴性对照）与 `reports/elden-dts-v13-prep-r67-20261209.md`。**先 `ls` 核实现状再动**（PITFALLS #876）。
2. 成件到 `patches/upstream/elden-dts-v13-20261209/`：patch（命名 `v13-0001-*.patch`）+ `README.md`（收件面/基线 `ca0eb21c2777`/该系列为何只 1 枚）+ `SEND.sh`（照 `patches/upstream/SEND-TEMPLATE.sh`，`--dry-run` 可跑，`send <patch>` 形态）+ `SENT.md` 模板（留空 MID）。
3. 五门逐条跑、贴原始读数：
   - `bash scripts/gate-upstream-dtbs.sh patches/upstream/elden-dts-v13-20261209 --base ca0eb21c2777`（G1 apply / G2 checkpatch / G3 dt_binding_check / G4 dtbs_check / G5 DTB md5）+ **阴性对照必红**（改错 `reg` 一位）；
   - `bash scripts/send-preflight.sh patches/upstream/elden-dts-v13-20261209`（G1 apply / G2 claim / G3 checkpatch / G4 rcpt / G5 msg-style；receipt 落 `reports/artifacts/send-preflight/`）；
   - `python3 scripts/msg-style-check.py --patch patches/upstream/elden-dts-v13-20261209/v13-0001-*.patch`（RED 拦、WARN 逐条记）；
   - `python3 scripts/send-rate.py --check --date 2026-12-21 --to … --cc … --series elden-dts-v13-20261209` ⇒ rc 必须 **0**（收件面按 §7 M3-DTS 行 / `get_maintainer.pl` 现算，写进 README）。
4. **不实发、不 `--request`**（L0 收口时串行 request）；报告里写清 12-21 发信日的五步（MID/record/lore-search/SENT.md/报备）。

## 3. 收口（L0）
1. L0 独立复跑：`gate.sh --all`；另亲手重跑 lane a 的 ①③、lane c 的 ⑤ 频门、lane b 的一条设备读数（规则 7）。
2. SSOT：`INDEX.md` §0（r68 一段）、`TASKS/NEXT.md` §4.0a 指针、`TASKS/UPSTREAM.md` §7（M3-DTS/B21、ath12k 行）、`TASKS/HUMAN.md`（B14 待批准 → 不改行，补注；H23 仍等窗口）、ledger（B14：pending approval 注；B21：件位）。
3. 报告：`reports/round-68-summary-20261209.md`；process = `TASKS/sessions/2026-12-09-第六十八轮.md`。
4. `scripts/check-doctor.sh` 全量 FAIL=0（WARN 逐条归类）+ 工作区 clean + 双远端已推。
