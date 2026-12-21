# 会话进度核实（只读审计）— 2026-12-02

**审计对象**：会话 `2026-12-02T08-18-02-402Z_01a235d5-0422-76c2-b921-a22c766f473b`（下称 **S1**，父会话 jsonl 最后写入 19:00:45）
**接替会话**：`2026-12-02T11-00-45-627Z_01a23669-fdbb-76c2-b921-a231cd3c448a`（下称 **S2**，19:26 时仍在运行）
**审计时刻**：2026-12-02 19:26 (+08)。**性质：只读** —— 本审计未 `git add/commit/stage`、未改任何既有文件、未碰设备、未发上游消息；唯一新增文件 = 本报告。
**方法**：解析 `.pi/sessions/<S1>/<子>/run-0/session.jsonl`（12 个 run；时间戳取 assistant 消息，角色取 `.pi/sessions/subagent-artifacts/<id>_input/_output.md`）+ `git log` / `git status` / `git show 0a078c29c:<file>` 逐件对账 + `stat` mtime/size + workflow `status.json`。

---

## 0. 一句话结论

**这个会话的活绝大多数已落盘并提交；真偏差只有三类、共 5 处**：
① 两份**已提交**报告在 commit（18:59:11）之后又被改（19:02:24 / 19:03:26）⇒ **改进从未入库**，工作区现在是脏的；
② 「Mobian/BengalOS 基线对账」的数据早在 19:02:11 就已完成（落在 sidecar），但正式报告直到 **19:22:25**（S2）才出现 ⇒ S1 时间线上「已完成」与「文件存在」不同步 22 分钟；
③ 三份新报告未跟踪、未进 `reports/README.md` 索引。
另外，**任务书里「10+ 个被 killed 的子代理」这一前提不成立**：`d7514127` 这个 id 在全盘（`.pi/` 与 `~/.cache/pi-tmp/`）检索为 0 命中；中断的 run 只有 `44101792` 与 `324870ed` 两个，终态是 `stopped: session was replaced`（工作流 `55a09288`，state=stopped），不是 killed；且两者数据都完好。

---

## 1. S1 子代理全表（12 个 run，实测时刻 +08）

| run | 角色 | 任务（取自任务书原文） | 活跃区间 | 调用 | 落盘 | 结果 |
|---|---|---|---|---|---|---|
| `34571a10` | researcher | 仓库体量/文档膨胀只读审计 | 16:23:58–16:40:55 | 113 | `.pi/plans/2026-12-02-仓库精简清单.md` | 已提交 `890419504`(16:49) |
| `8ed3799a` | researcher | 主线 Linux 跑安卓应用的真实路径 | 16:23:58–16:39:57 | 92 | `outputs/aea5905c…/research.md`(35 KB) | 已转 `archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md`，提交 `890419504` |
| `cc5c7e61` | worker | 内核机器人评审低风险清账 | 16:23:58–16:44:46 | 124 | `novatek-nvt-ts-spi.c`、`archive/20261219-reports-old/bot-lowrisk-fixes-20261202-b.md` | 已提交 `890419504` |
| `77d60a82` | researcher | foot 是否用 text-input-v3 | 16:35:17–16:44:48 | 57 | `outputs/4942b174…/research.md`(17 KB) | 已转 `archive/20261219-reports-old/foot-text-input-evidence-20261202.md`(17:12:45)，提交 `68af436ef`(17:12) |
| `a3d84909` | worker | 中文联想词/候选质量修复 | 16:35:17–17:15:30 | 114 | `elden-pinyin-completer`、`gen-pinyin-aux.py`、`scripts/check-ime-candidates.sh`、`archive/20261219-reports-old/ime-candidates-sjd-20261202.md` | 已提交 `8c1670a14` |
| `2ca30fcb` | worker | 三系列投递备料（SEND.sh+preflight） | 16:49:15–16:58:48 | 47 | `SEND.sh`、`archive/20261219-reports-old/send-prep-three-series-20261202.md` | 已提交；三系列 16 封实投 = `9026a7426`/SENT §11 |
| `0747d50e` | researcher | phoc OSK↔text-input 缺陷落点源码取证 | 17:17:03–17:25:10 | 73 | `outputs/a47b035a…/research.md`(15 KB) | 已转 `archive/20261219-reports-old/phoc-text-input-relay-source-audit-20261202.md`(17:51:54)，提交 `e6a08622c` |
| `7a2564e2` | worker | IME 运行时取证件（不建窗） | 17:17:03–17:51:10 | 121 | `tools/ime-text-input-capture.sh`、`.gitignore` | 已提交 `39180cca5`（含 `PITFALLS #818`） |
| `e926f3c8` | worker | phoc input-popup MR 备料 | 18:22:36–18:35:18 | 113 | `archive/20261219-reports-old/phoc-input-popup-mr-prep-20261202.md`、`mr-draft.md` | 已提交 `0a078c29c`；**MR 未 push（用户裁决冻结）** |
| `790a75f1` | worker | 在飞系列的真人回复扫描+回信草稿 | 18:31:19–19:02:41 | 123 | `archive/20261219-reports-old/upstream-human-replies-20261202.md`、`fetch-lore-threads.py`、`re-sm8250-widgets-withdraw.draft.txt` | 已提交 `0a078c29c`，**但附录 A 未入库**（§2-B1） |
| `44101792` | researcher | **Mobian/BengalOS/Debian meta 三边基线对账** | 18:43:31–**19:02:11** | 111 | **仅** `outputs/55a09288…/research.md`(276 行) | run 终态 `stopped`（session replaced）⇒ §2-A1、§3.1 |
| `324870ed` | worker | 本机桌面栈偏离清单 | 18:43:31–**19:04:29** | 76 | `archive/20261219-reports-old/device-desktop-stack-deviations-20261202.md` | 已提交 `0a078c29c`，**19:03:26 第三轮修正未入库**（§2-B2）；run 终态 `stopped` |

**并发形态**：三批（16:23 / 16:35 / 17:17 各 2–3 个并行），最后 18:43 一批 2 个（工作流 `55a09288`，async=true）。

---

## 2. 偏差表

### A 类：会话里已做完，但当时没有对应产物

| # | 事项 | 会话证据 | 文件/提交状态 | 判定 | 建议动作 |
|---|---|---|---|---|---|
| **A1** | Mobian/BengalOS/Debian meta 三边基线对账（`Phosh-OSK` alternatives 三边取值、phosh-tour 首登触发） | `44101792` 111 次调用，19:02:11 结束；成果写 `.pi/sessions/subagent-artifacts/outputs/55a09288…/research.md`（276 行 / 12 KB） | S1 收尾（19:00:45 父代理最后写台账）时**正式报告不存在**；`archive/20261219-reports-old/mobian-bengalos-desktop-baseline-20261202.md` 由 S2 于 **19:22:25** 创建（46,829 B / 620 行） | **已完成但未持久化到报告路径**（gap ≈22 min）；数据未丢 | 不必重做。以 `outputs/…/research.md` 为原料，只补新报告 §6.1/§8 列出的 `未证实:` 项（§3.1 末列 6 条） |
| **A2** | guidog 在 GitLab 的持续回复扫描（用户 18:58:36 明示「交给下一个会话决定是否再派子代理」） | S1 无对应子代理、无产物；S1 最后一条 assistant 收尾（18:47）写「等两个后台子代理回来」 | S2 于 19:08:29 由父代理 `write` 出 `archive/20261219-reports-old/gitlab-guidog-replies-20261202.md`（mtime 19:10:04，15,286 B / 222 行）**未跟踪** | S1 **按指示正确移交**（不算遗漏）；产物在 S2 落地 | 纳入索引与提交（P0-2） |
| **A3** | 桌面栈基线迁移方案（分阶段 + 回滚 + 判据） | S2 父代理 19:26:34 写 `archive/20261219-reports-old/desktop-stack-baseline-migration-20261202.md`（15,694 B） | **未跟踪、未进索引** | 新产物未纳管 | 与 A1/A2 同批提交；`python3 scripts/reports-index.py` |

### B 类：文件比 commit 新（会话里改的，提交里没带）

| # | 文件 | 会话证据（绝对时刻 +08） | git 对账 | 判定 | 建议动作 |
|---|---|---|---|---|---|
| **B1** | `archive/20261219-reports-old/upstream-human-replies-20261202.md` | `790a75f1` 18:31–18:5x 写正文（已提交）；**父代理在 commit 之后**（transcript 内 python here-doc：`script = open('reports/artifacts/upstream-human-replies-20261202/fetch-lore-threads.py').read()`）追加「附录 A：抓取脚本全文」 | commit `0a078c29c`（18:59:11）里 `grep -c "附录 A"` = **0**；工作区 = **2**（该行在 242 行处）；文件 mtime **19:02:28** > commit；`git diff --stat` = **+129 行** | **改进未入库**。风险点：附录 A 是 `fetch-lore-threads.py` 唯一的入库副本（原件被 `.gitignore:184` 忽略） | `git add` 单独提交；若也要 `mail.json.gz` 需 `git add -f` |
| **B2** | `archive/20261219-reports-old/device-desktop-stack-deviations-20261202.md` | `324870ed` 18:54:18 `write` 35,613 B → 19:00:49 / 19:02:24 两次 `edit` → **19:03:26 第三轮 `bash` + python here-doc**（把 `{asan,overlay,…}`/`{,-left,-right}` 合并单元格拆成逐行、`elden-keyboard-apply` 归位 `sbin`、补「件数核对 = 33 件」注、wlroots 行加 `ldd /usr/bin/phoc.dpkg-dist` 证据） | commit blob = 19:02:24 版本（41,864 B）；工作区 = 19:03:50（44,025 B）；`git diff` = **25 行未提交** | **审核者纠正未入库**：committed 版仍是「按字母顺序会漏读」的旧表 | 提交这 25 行（内容型修正，非格式噪音） |
| **B3** | `reports/artifacts/upstream-human-replies-20261202/{fetch-lore-threads.py,mail.json.gz}` | 子代理产出 | `.gitignore:184`（`reports/artifacts/**`）⇒ 目录整体被忽略；只有 `threads.tsv` 进了 `0a078c29c` | 设计如此，但**复现能力目前单点依赖 B1 的附录 A，而 A 还没提交** ⇒ 真·单点风险 | 先做 B1；原件若要入库 `git add -f` 或移到 `scripts/` |
| **B4** | `reports/README.md` 索引 | 会话内每次提交前均跑 `python3 scripts/reports-index.py` | 19:26 时索引 `grep -c "mobian-bengalos\|gitlab-guidog"` = **0**；**19:32:27 S2 重跑后 = 6**（含 `desktop-stack-baseline-migration`） | 索引曾落后（因三份从未 `git add`），**现已由 S2 修好**；但索引与文件仍处「未提交」状态 | 无需再跑；随 A1/A2/A3 同批 `git add` 提交 |

### C 类：子代理产物核查（含对任务书前提的纠正）

> **时刻提醒**：本审计窗口内 S2 正在活跃写台账 —— 19:31:21 新建 `TASKS/next/T88.md`、19:31:29 `TASKS/NEXT.md`、19:31:36 `INDEX.md §0`、19:32:27 `TASKS/G1.md` / `TASKS/UPSTREAM.md` / `reports/README.md`。
> 19:33:29 现值：`git status` 已有 11 个 M + 5 个 ??（含 `HISTORY/days/2026-12-02.md`、`PITFALLS/sessions/README.md`），HEAD 仍是 `0a078c29c` —— 即 S2 的台账更新**全部还在工作区、尚未提交**。
> 因此 **B4（索引落后）在 19:32:27 已被 S2 自行修好**（`grep -c` 现值 6）；下列 P0-2 / P0-4 / P0-5 的部分内容同样正在被并行完成 ⇒ **执行前先 `git status` 与 `git diff` 复核，别重复写**。

| # | 事项 | 核查结果 |
|---|---|---|
| **C1** | 「killed 子代理 `44101792` / `324870ed`」 | `status.json`：workflow `55a09288` **state=stopped**，两个 child 的 status 字段仍写 `running`（终态未回写）；session 目录存在且完整（`44101792` 400 KB）；`44101792` 现被 S2 当独立异步子代理继续跑（19:04:18 起，`ps` 可见 `async-cfg-44101792.json` / `async-cfg-ddc55bd1.json` 的 runner 进程）⇒ **不是 killed，是 session replaced** |
| **C2** | 「`d7514127`（doc-audit-lead）」 | **全盘 0 命中**：`find /home/xuqianhui/.cache/pi-tmp /home/xuqianhui/y700-elden/.pi -name "*d7514127*"` 为空；`.pi/sessions/<S1>/` 的 12 个子目录里没有该前缀；S1 从未派过 `doc-audit-lead`（12 个 run 的角色只有 researcher×5 / worker×7）。⇒ **该 id 不存在**，属上游摘要里的虚构项；不要为它安排补办。（本机确有历史 `doc-audit-lead` run，但 id 是 `13fefdea…`/`4051c3a2…`/`61bb8842…` 等，均非本日这两路） |
| **C3** | 「10+ 个子代理 session.jsonl 缺失」 | **不成立**：12 个 run 全部有 `run-0/session.jsonl`，另各有 `subagent-artifacts/<id>_<role>_transcript.jsonl`（如 `ddc55bd1` 1.79 MB）；无缺失件 |
| **C4** | 「文档状态同步 / 交接件」 | 确有缺口但归因不同：S1 未派此类子代理；用户 18:58:36 的「把验收子代理的任务交接给下一个会话」在 S1/S2 两侧**都没有落成文件**（`.pi/plans/` 最新三篇 = 12-02 的仓库精简清单 / 第二轮规划 / 按新要求规划，无「验收与交接」件）⇒ 交接目前只存在于 S1 的最后一条 assistant 收尾语（18:47） |

---

## 3. 两路中断 run 的收获与缺口（避免下一会话重复劳动）

### 3.1 `44101792`（Mobian / BengalOS / plain-Debian meta 包三边对账）

原料：`.pi/sessions/subagent-artifacts/outputs/55a09288-f285-48c6-9457-2002a289dfb0/research.md`（276 行；另有 sidecar 副本 275 行、md5 不同 ⇒ 以 `outputs/` 为终稿）；
正式化版本：`archive/20261219-reports-old/mobian-bengalos-desktop-baseline-20261202.md`（19:22:25，620 行，含 §9 全复现命令）。
**已拿到、可直接引用**：

- **三边都不自己打 phosh 桌面栈**：Mobian 只是 overlay（trixie 主仓 **60 包**，phosh/phoc/stevia 命中 **0**），`mobian-phosh` = `Depends: phosh-full`；BengalOS = Debian `meta-phosh` 57.1(forky) + `deb.phosh.mobi/nightly`（suite `forky-nightly`）+ mkosi 出不可变 A/B 镜像（公开 manifest 1365 包）。
- **OSK「单启动者」的官方实现 = update-alternatives priority + slave 链接**：trixie `phosh-osk-stub 0.46.0-1` priority **60、无 slave**；forky/nightly `phosh-osk-stevia 0.59.0-1` priority **30 + slave**，`Phosh-OSK.service` 是 `PartOf=target` 的 dependent unit（不需单独 enable）⇒ 我们的「双启动者撞名致会话重启」（`PITFALLS #818`）在官方口径下有现成解，不必自造。
- **phosh-tour 首登触发由包自管**：autostart `mobi.phosh.PhoshTour-first-login.desktop` + user unit `--run-once`（状态文件路径在 unit 内）；Debian postinst 自动 enable（本机实测已 enable、首登已发生）⇒ guidog 点的「tour 没装/没触发」不需要我们写 trigger。
- **版本落点唯一**：forky `phosh-core/phosh-full 57.1` + phosh/phoc/stevia `0.59.0-1`；**trixie-backports 无 phosh**（实证）；Mobian recipes 默认已建在 forky。
- **迁移代价硬数字**（S2 在设备 `/tmp` 沙箱 `Dir::` 重定向试算，不动系统）：全量切 forky = **1784 包 / 1103 MiB / 删 13**；「只混装桌面栈」= 208 包但仍升 libc6 2.41→2.43、python3.13→3.14、glib 2.84→2.90 ⇒ 定向混装方案否决。

**它自标 `未证实:` 的 6 条（要动迁移前必须先补，别当已知）**：
1. `images.mobian.org` 当前发布镜像的实际 suite/包清单（HTTP 无目录列表，未深挖）；
2. BengalOS 镜像内 alternatives 库的实际 `Value`（需进 VM）；
3. `0001-phoc-honor-any-mode.patch` / `0002-phosh-report-supported-scale.patch` 是否已被官方 0.59 吸收（forky 二进制 `strings` 无命中 ⇒「大概率未含」，非定论）；
4. **我们的 `phoc-ime-popup` 三枚补丁与上游 0.59 的 input-popup 代码路径重叠**（forky `phoc_0.59.0-1` 命中 `get_input_popup_surface`×3、`popup_handle_surface_commit`、`../src/xdg-popup.c`）⇒ **增量是否仍需要：未证实** —— 这条直接决定 phoc MR 的存废，优先级最高；
5. forky `phosh-core 57.1` 在 elden 上能否拉起（连带 `gnome-control-center>=1:50`、`gnome-settings-daemon>=50` 一大批）；
6. `iio-sensor-proxy-20261128/0001-0003` 未核实上游。

### 3.2 `324870ed`（本机桌面栈偏离清单）

收获 = `archive/20261219-reports-old/device-desktop-stack-deviations-20261202.md` 全文（在跑版本表 + 25 处 divert + `/usr/local` 153 件全表 + 构建树 sha256 溯源 + dpkg 无主路径 5 条 + OSK 进程树 `ppid=gnome-session-binary` + 4 条证据边界）。
**缺口** = §2-B2 的 25 行未提交修正；以及其自陈的 4 项未验证面仍留在报告「证据边界」段。

---

## 4. 未完成动作清单（P0 可直接做；P1+ 需裁决或授权）

**P0 — 不依赖任何裁决**

1. 提交 B1/B2 未入库修正：`archive/20261219-reports-old/upstream-human-replies-20261202.md`（+129 行附录 A）、`archive/20261219-reports-old/device-desktop-stack-deviations-20261202.md`（25 行表格式/件数修正）。
2. 纳管新报告（索引已由 S2 于 19:32 重跑，只差 `git add`）：`archive/20261219-reports-old/mobian-bengalos-desktop-baseline-20261202.md`、`archive/20261219-reports-old/gitlab-guidog-replies-20261202.md`、`archive/20261219-reports-old/desktop-stack-baseline-migration-20261202.md`、`TASKS/next/T88.md` + 已改的 `INDEX.md` / `TASKS/{G1,UPSTREAM,NEXT,README,ANDROID-COMPAT}.md` / `reports/README.md`（19:31–19:32 S2 写入，全部未提交）。
3. 补 `Acked-by: Rob Herring (Arm) <robh@kernel.org>` 到 `patches/upstream/m8-mdss-v6-20261202/0001-dt-bindings-display-msm-mdss-common-describe-additio.patch`（插在 `Signed-off-by:` 之前，diff 不变）。**现查：该文件内 `Acked-by: Rob` 命中 0 次**（子代理建议、父代理未执行；依据 = `archive/20261219-reports-old/upstream-human-replies-20261202.md` §6-A2）。
4. 落台账：`out/mail-20261202/SENT.md` §6 第 1 行标「NAK by Srini 2026-12-02T08:50:54Z，撤件」；`TASKS/UPSTREAM.md` 记 mdss-v6 Acked-by 丢失一事（子代理报告原文：**本代理未改台账**）。
5. ~~把 S1→S2 的交接写成文件（C4）~~ **S2 已用另一种形式兑现**：`TASKS/next/T88.md`（19:31:21）= 桌面栈基线对齐的立项 + 事实表 + 三条待裁 + 冻结项，事实上承担了交接件；`.pi/plans/2026-12-02-验收与交接.md` 仍不存在（按需再补）。

**P1 — 需用户裁决（`archive/20261219-reports-old/desktop-stack-baseline-migration-20261202.md` §4 已列三条）**

6. 是否接受 **Debian testing(forky)** 为长期基线（备选 = 留 trixie 只做 P1 = `Phosh-OSK` alternatives 对齐；工具已就位：`tools/stevia-osk-alternatives-align.sh`，mtime 18:33:13）。
7. P2 备份介质：外置 USB SSD vs `zstd tar → /var/backups`（≈34 GB，设备内 ~1 h）。
8. mesa 4 件 hold 是否放开（放开需上机复测 `glxinfo -B` / UI 三态 / `scripts/qemu-full-chain-smoke.sh`）。

**P2 — 上游外发（全部卡在发送闸，不得抢跑）**

9. `out/mail-20261202/re-sm8250-widgets-withdraw.draft.txt`（mtime 18:39:36，**仅草稿，未发**）→ `scripts/send-approval.sh --request` 呈用户核对 → `--approve --by <user>`。子代理自陈：**未发、未跑 send-approval**。
10. phoc input-popup MR：**不 push**（用户 18:47 裁决「其余保持冻结」）；且须先解 §3.1-④ 的重叠疑点，否则 MR 可能是重复劳动。
11. `out/issues-20261202/stevia-dual-launcher.md`（18:26:58）是否投递 —— 若切 forky，双启动者问题可能自然消失：**先答 P1-6 再发**。
12. 24 h 内复扫上游：S1 的 lore 扫描是 **10:40Z 快照**，v5 / panel v3 / mdss v6 发出仅 ~1.5 h（mdss v6 的 bot 6–13 min 就回，v5 连 bot 都没有）。脚本已内联在 B1 附录 A，`git add` 后可原地复跑。
12b. **更正第二处事实错误**：`#1329` 我方称 `phosh-tour` 未装，实际装着（`0.46.0-1`、unit enabled、`run-once` 状态文件在开机后 4 s 生成）⇒ `archive/20261219-reports-old/gitlab-guidog-replies-20261202.md` §3.5 + 附录 B 已有更正草稿（**未发**）；这条与我方 `archive/20261219-reports-old/mobian-bengalos-desktop-baseline-20261202.md` §5.5 的实测互相印证，发前先核对措辞。

**P3 — 补证**

13. 补 §3.1 的 6 条 `未证实:`。**其中 ④ 已有后续（19:31，S2 现查）**：forky `phoc 0.59.0-1` 里的 `get_input_popup_surface` 只是 **wlroots 协议代码生成符号**，`git grep -c input_popup v0.59.0 -- src` = **0** ⇒ 上游未实现、补丁不被「已实现」作废（记于 `TASKS/next/T88.md` §5）。**这条推翻了本版 §3.1-④ 的「重叠风险」初判**（那条是 researcher 从二进制 `strings` 命中得出的推断，非源码级证据）；MR 冻结的理由回到「基线未对齐」，不是「上游已有」。
14. m8-mdss-v6 1/3 的 yaml description 术语与 3/3 不一致（`README.md:35-38` 记「按 diff 零变化口径未动」）⇒ 要不要另出一枚纯文案补丁：**需先裁口径**，超出子代理授权。

---

## 5. 交叉验证与工具口径

- `bash scripts/recent-sessions.sh 3` 只看「最近会话 + 末条消息」，把 S1/S2 当两件事，**看不到** 12 个子代理 run、被中断的 run、以及「文件比 commit 新」这类偏差。本项目做时间序裁决时至少要叠加：`git status --porcelain`（本次的脏工作区就是这么来的）+ `.pi/sessions/<sid>/*/run-0/` 存在性 + `git show <commit>:<file>` 与工作区做**内容级** diff（只看 mtime 会被「commit 之后又改」骗过去，B1/B2 即两例）。
- `git status` 现值（19:26）：`M archive/20261219-reports-old/device-desktop-stack-deviations-20261202.md`、`M archive/20261219-reports-old/upstream-human-replies-20261202.md`、`?? reports/{mobian-bengalos-desktop-baseline,gitlab-guidog-replies,desktop-stack-baseline-migration,session-progress-audit}-20261202.md`。
- 与 `AGENTS.md` 收尾判据的差距：**工作区不 clean**（P0-1/P0-2 未做）；`check-doctor` 本轮**未跑**（只读审计，不应改动后自证）。

## 6. 本审计自身的边界

- 只读：未 `git add/commit/stage`、未改既有文件、未碰设备、未发信；仅新增本报告（写作过程中一版草稿曾把 `d7514127` 当作真实 run 写入，已在本版按全盘 0 命中的核查结果删除并改为 C2 纠正条目）。
- 时刻敏感：S2 与其子代理在审计期间持续写入 —— `mobian-bengalos-*` 19:22:25、`desktop-stack-baseline-migration-*` 19:26:34、`TASKS/next/T88.md` 19:31:21、`INDEX.md` 19:31:36、`TASKS/{G1,UPSTREAM}.md` 与 `reports/README.md` 19:32:27。本报告的事实核查截至 **19:33**；「未跟踪 / 索引落后」是快照值，执行前务必重新 `git status --porcelain` + `git diff --stat`（届时 S2 可能已经把 P0-2 做掉，甚至已经 commit）。
- 未核查：`check-doctor`、设备现态（`scripts/device-ctl who`）、patchwork 状态（`PITFALLS #814` 口径：不作判据）。
