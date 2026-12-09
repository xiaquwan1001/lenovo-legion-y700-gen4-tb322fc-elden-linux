# PLAN: 2026-12-09 第六十七轮 — 用户交办（P40 热点先记下）+ 其余全部派发

需求原文：`规划任务并派发。有关P40pro的5g热点连接的测试，热点密码是88880000但手机在被其他项目使用，先记下，等用户告知测试时间。其他的所有任务可以派发。`

- **P40 热点测试 = 本轮不执行**，只记账（不占 lane）：`TASKS/HUMAN.md` H23、`.pi/pending/ledger.jsonl` B20 已按此改；
  口令明文**只存主机** `~/.config/elden/p40-hotspot.psk`（0600，仓库外）⇒ 仓库里零明文（全局规则 2）。
- 其余按 `TASKS/NEXT.md` §4.0a / `TASKS/UPSTREAM.md` §7 / 台账 `open` 项派 4 条 lane：**一条设备 lane（串行）+ 三条主机 lane**。

## 0. 开工读数（L0 现查，2026-12-09 10:2x CST）

| 项 | 读数 | 来源 |
|---|---|---|
| 负载 / 槽位 / 内存 | `-j23` 可用、build-slot 空 26、mem 可用 18.6 GB | `host-load` / `build-slot list` / `mem-slot avail` |
| 设备 | 在线 Linux，在机 **vk200**（`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`），`adb` 无本机设备 | `scripts/device-ctl who` |
| 上一轮 | r66 = ath12k VHT-only A/B 第一轮（判据未达成：降级分支未触发 + P40 PSK 错） | `reports/ath12k-vht-ab-r66-20261209.md` |
| 今日外发面 | CALENDAR 尾注：**2026-12-09 = 回 Loic（B19，审批已 approved、频门 T00:05Z 起）**；B15 → 12-10、reply-konrad → 12-11 | `out/mail-20261209/{CALENDAR.tsv,RUNBOOK-20261209.md}` |

## 1. lane 表（文件面互斥；设备只有 a 持锁）

| lane | 域 | 标签:模型 | 允许写的文件面 | gate | 依赖 |
|---|---|---|---|---|---|
| **a** | ath12k 降级判据修复 + 重编 + 上机（零写盘）；顺带查 `ath12k-rescan.service` 在实验核上失败 | physical-exec:custom.ustc-pool/ustc-glm | `patches/local/ath12k-vht-only-20261208/**`、`reports/ath12k-vht-ab-r67-*.md`、`logs/ath12k-r67-*`、`out/ath12k-r67/**`、tree-lease 新树 | `gate.sh --lane a` | **独占设备**；`build-slot`（kbuild 自动）；`fastboot boot` 零写盘，收尾必须回 boot_b |
| **b** | 通信与外发：B19 回 Loic 实发 + D10 收信分诊 + bot-review 扫描 + GitLab/Mobian/ATL 巡检 | mail-io:custom.ustc-pool/ustc-glm | `out/mail-20261209/**`、`patches/upstream/wcn7861-bt-v5-20261208/SENT.md`、`patches/upstream/aw86927-v5-prep-20261207/SENT.md`、`reports/{d10-monitor,comm-lane,bot-review}-r67-*.md` | `gate.sh --lane b` | 无设备；**外发只允许 B19 这一封** |
| **c** | M3-DTS **v13** 备料（v11 已归档、v12 是当前未投件，L0 2026-12-09 定名）：N3 `&iris{okay}` + N5 `gmu@3d37000` 上游形态 + `gate-upstream-dtbs.sh` 五门（不出门、不投） | code-boundary:custom.ustc-pool/ustc-qwen | `patches/local/elden-dts-v13-20261209/**`、`reports/elden-dts-v13-prep-r67-*.md`、tree-lease 新树 | `gate.sh --lane c` | `build-slot`（dtbs_check） |
| **d** | 主机卫生与机检：/tmp 第三轮回收（B18）+ tree-lease gc + 磁盘 + docs-health/孤儿报告/台账口径清单 | doc-audit-lead:custom.ustc-pool/ustc-qwen | `reports/{tmp-cleanup-l,hygiene-r67}-*.md|.tsv`、`/tmp` 内按报告删除项 | `gate.sh --lane d` | 无设备（**不跑设备子门**，见 §3） |

**禁止面（全部 lane）**：不 `git push`、不 `git commit`（L0 统一提交）；不改 `INDEX.md`/`TASKS/*.md`/`versions/`/`.pi/pending/ledger.jsonl`（**SSOT 与台账归 L0**，要改就写进回执让 L0 落）；不动别的 lane 的文件面；不删 `backup/`；不写设备持久化状态。

## 2. lane 任务书要点

### a — ath12k 判据修复（判据三态，不许假绿）
1. 输入 = `reports/ath12k-vht-ab-r66-20261209.md` §2.1（内层 `ahvif->vif->cfg.assoc` 在 `BSS_CHANGED_ASSOC` 处理时仍 false）。修法优先**把 `he_support` 显式传进 `ath12k_mac_vdev_start_restart()`**，其次才是放宽内层判据；两种都写清取舍。
2. 编译：单对象 → 整核 `KDIR=<树> LOCALVERSION=-vk202-ath12k scripts/build-kernel.sh Image.gz dtbs` rc=0 + symbol guard；`checkpatch --strict` 0 ERROR。
3. 上机（`fastboot boot` 零写盘，收尾回 `boot_b`）：按 §4 两条取读数 ——
   ① `journalctl -k -b | grep -c 'mhi: -110'`；② `ath12k-rescan.service` 是否成功（vk200 对照 vs vk201 实测），失败就给「为什么」的代码级或时序级判据。
4. **降级分支的 `mode 0x0a` 判据本轮无法测**（P40 热点被别的项目占用 + 主机无无线网卡做 VHT-only AP）⇒ 必须**显式 SKIP**并写「需 P40 窗口」，不许把「能起能编」写成判据达成。
5. 出件：`patches/local/ath12k-vht-only-20261208/0002-*.patch` + 更新 `TESTPLAN.md`（含 P40 PSK 取用方式：`~/.config/elden/p40-hotspot.psk`，**不许把明文写进仓库**）。

### b — 通信与外发（唯一允许的实发 = B19）
1. 按 `out/mail-20261209/RUNBOOK-20261209.md` 的纪律跑 B19（正文 = `out/mail-20261209/reply-loic/reply.txt`）：频率门 `send-rate.py --check` rc=0 → `send-approval.sh --status` approved → `msg-style-check --reply` GREEN → `send-mail-ustc.py --send` 抓 MID → **手工** `send-rate.py --record` → lore 回读 → 写 SENT + 报告。
   任一门红 ⇒ 停手、写「未发 + 门读数」，不换版本、不绕过。
2. D10 收信分诊：INBOX 增量（人类 / 机器人分开计数）+ 在飞系列人类回复；`bot-review-check.py --series-dir patches/upstream --cache-ttl 1800` 一次（**本日只跑一次**）；出 `[High]` 当轮处理或登记处置。
3. 只读巡检：Mobian `#61`、droid-juicer `!46`、phosh `!2018`/`#1165`、phoc `#125`、ATL `!368`/`!369`、droidloom `#74/#79/#83/#106` —— 每条给「零新回复 / 有新回复（链接+一句结论）」。
4. **除 B19 外零外发**；不许自行准备第 2 封。

### c — M3-DTS v13 备料（★2026-12-09 第一次派发空转 22 min 被停，第二次派发收窄为「给路径 + 用 N6 门一键跑」）
1. 基线 = 当前未投件 `patches/upstream/elden-dts-v12-20261201` + 已 Applied（`ca0eb21c2777` 板 DTS、v10 `2/2` delta）；把 **N3**（`&iris{okay}` + 上游 `vpu35_p4.mbn`）与 **N5**（`gmu@3d37000` 上游形态）落成 `patches/local/elden-dts-v13-20261209/`。
2. 门：`scripts/gate-upstream-dtbs.sh <系列目录>` 五门（G1 apply / G2 checkpatch / G3 dt_binding_check / G4 dtbs_check / G5 DTB md5）一键跑 + 阴性对照必红（改错 `reg` 一位）。
3. 不出门、不投、不写 `TASKS/UPSTREAM.md`（M3-DTS 行由 L0 更新）。

### d — 主机卫生与机检
1. B18 `/tmp` 第三轮回收：按 `reports/tmp-cleanup-k-20261208.md` 的保留清单重跑，**删除判据加一条**「HEAD 存在于本地对象库（`git cat-file -e`）才可删」；落 `reports/tmp-cleanup-l-20261209.{md,tsv}`（回收字节数现测）。
2. `tree-lease list` / `tree-lease gc`（默认 dry-run，无 `--dry-run` 开关）读数 + 磁盘 `df -h` / `du -sb /tmp ~/elden-cache` 前后对照。
3. 机检清单（只报不改）：`docs-health --brief`、`scripts/check-doc-assets.sh`、孤儿报告（近 7 天 `reports/*.md` 无引用）、`ledger.jsonl` 一致性（`state=open` 里 `trigger.date` 已过期的行）。
4. **不跑 `check-doctor` 的设备子门**（lane a 持锁），`--fast` 档允许；拿不到就 SKIP 并写明原因。

## 3. 收口（L0）

1. 父代理独立复跑每条 lane 的 gate + 抽查 1–2 条原始读数（全局规则 7）。
2. SSOT 同步：`INDEX.md` §0（r67 一段）、`TASKS/NEXT.md` §4.0a（只改行内标记/指针）、`TASKS/UPSTREAM.md` §7（M3-DTS / ath12k 行）、`TASKS/HUMAN.md`（B19 发完 → 已完成；H23 保持「等窗口」）、ledger（B19 done / B20 / 新增项）。
3. `scripts/check-doctor.sh`（全量，设备空闲后）+ 工作区 clean + **同轮推送**双远端。
4. 报告：`reports/round-67-summary-20261209.md`（一行一 lane：读数 + 判据三态）。
