# 需要人做的事（HUMAN 待办队列）

> **本文件唯一职责**：把「agent 做不了、只有人能做/只有人能放行」的项集中一处，方便你有空时一次处理完。
> 纪律：**能由 agent 自主推进的一律不进本文件**（那些在 `TASKS/NEXT.md` §4.0a / `TASKS/UPSTREAM.md` §7）；
> 每条 = 一句动作 + 判据 + 我已备好的件 + 指针；做完把该行移到文件末「已完成」并写日期，**不删**。
> 最后核对：**2026-12-06**（第三十八轮收口，`reports/mail-calendar-r38-20261206.md` 与 `TASKS/next/` 现查）。

## A. 放行类（差你一句"可以发/可以写"）

> **ATL 上游（`gitlab.com/android_translation_layer/*` 的 issue/MR）不在此列**：2026-12-06 用户改为「默认允许、发完报备」常设授权
> （`.pi/AGENT-OPS.md` §7；台账 `TASKS/next/T109.md`），发前只需核贡献要求 + 查重。

| # | 动作 | 我准备的件 | 判据 | 指针 |
|---|---|---|---|---|
| **H1** | ~~放行 **WCN7861 BT v4** 单补丁投递上游（v3 已被维护者判「同日多版」冻结）~~ ⇒ **✅ 2026-12-07T05:22:22Z 已发**（用户会话内「第一个可以发」）：MID `<20261207052222.211349-1-xiaqinghuan@mail.ustc.edu.cn>`、`Result: 250`、lore 200 | `patches/upstream/wcn7861-bt-v4-20261206/`（只改 `qcom,wcn7850-bt.yaml`：fallback 对 + `firmware-name` 必填；风格门 GREEN、`dt_binding_check` 按诊断文本判绿） | 投后 `send-approval` 记录 + lore 归档；**频率门：12-06 已有 delta 一投（同 kernel.org/linux-arm-msm/linux-kernel 键）⇒ 最早 2026-12-07**；★12-07 当日已过、名额**未被消耗**（本日零外发，见 `reports/d10-monitor-r46-20261207.md` §8）⇒ 现在放行即可**当天**投 | `TASKS/NEXT.md` §4.0a WCN7861 v4 行 · `reports/r35-wcn7861-v4-prep-and-legacy-retire-20261206.md` |
| **H2** | ~~放行 **D9 arm-smmu 窄改**~~ ⇒ **已评估 HOLD（2026-12-04 21:2x）：编译过、上机无判别力、无 reproducer ⇒ 不投**；要重启此线先补 reproducer | 台账条目 D9 + 依据 `arm-smmu.c:1524-1526` 校验逻辑；备料可自主、**投递需批准** | 批准后我出补丁 + preflight，再报你确认实发 | `TASKS/next/T82.md` 余项 · `reports/preserve-abi-upstream-research-20261204.md` §更正A/B/C |
| **H3** | 放行 **salsa 外部写**：fork `packaging-tools` 修 Mobian CI（`simple-ci.yml` 给 `dpkg-buildpackage` 加 `--host-arch=${BUILD_ARCH}`） | 定因已完成（job 10766710 首错 `dpkg-genbuildinfo: error: binary build with no binary artifacts found`） | fork 建好 + 本仓 `ci_config_path` 指过去 + T106 pipeline 转绿 | `TASKS/next/T106.md` · `reports/t106-mobian-ci-20261204.md` |
| **H4** | 放行 **`droid-juicer` MR 的后续追加**（`!46` **早已 opened**：`author=xiaquwan1001`、创建 `2026-11-21T09:31:14Z`、含 `11-23` TB322FC 配置 + `12-03` VPU 固件两个提交、维护者 **0 回复** ⇒ 「未 push、未开 MR」是旧文，**2026-12-08 已按现态改正**；待放行 = 是否再推 `lenovo,elden.toml` 16 件新版/`MR-DESCRIPTION.md` 更新） | 文件在 `TASKS/next/T88.md` 指针处；机制已验（partition 走 `/dev/disk/by-partlabel`、`dynpart = "super"`），整表未验 | `!46` 收维护者回 + 追加提交放行 | `TASKS/next/T88.md` · `reports/droid-juicer-elden-20261203.md` §5 · `reports/comm-lane-r49-20261208.md` §4.5（现态读数）（源 = `TASKS/next/T88.md`，2026-12-08 迁移盘点） |
| **H16** | **放行 12-08→12-15 的 8 封 ping**（一次性常设放行即可，不必逐封；**引擎收不到放行就一直空转**——内核信按 `.pi/AGENT-OPS.md` §7「发前须呈摘要批准」） | 8 份稿全在 `out/mail-20261209/`：`ping-05-aw86927`（12-08，**⚠ 2026-12-07 r47 实测：线程已有测试者实质回复 ⇒ 该封已无意义，走台账 B12 撤/改写**）/`ping-01-a2-battmgr`（12-09）/`ping-06-m6-dsi-phy`（12-10）/`ping-02-p3-gamma-lut`（12-11）/`ping-03-camss-loic`（12-12）/`ping-07-coresight`（12-13，**条件件**：`coresight@lists.linaro.org` 未 confirmed 则不 Cc）/`ping-04-dwc3-v17`（12-14）/`ping-08-pstore-v1-ping2`（12-15，**条件件**：`linux-fsdevel@` 订阅未 confirmed 就停手） | 每封当天**三条硬门当场重跑**：`bash out/mail-20261209/gate.sh`（D1–D8，含 `send-rate.py --check` 频率门 rc=0，**同一 UTC 日只发一封**）+ `send-preflight.sh` + 收件人/订阅复核；任一红就顺延一天，不顺延到次日第二封。发完当轮写 `SENT.md` + patchwork/lore 复核 + 报备 | `TASKS/UPSTREAM.md` §7「发信频率政策」+ `out/mail-20261209/{CALENDAR.tsv,README.md}` · 12-07 现状 = `reports/d10-monitor-r46-20261207.md` §8 |
| **H18** | **✅ 2026-12-08T00:39:32Z 已实发（用户会话内「h18放行」）**：7/7 `Result: 250`，MID `<20261208003938.641444-1..7>`，lore **7 封在档**；预检 `VERDICT: OK`；账 `patches/upstream/aw86927-v5-prep-20261207/SENT.md`。**余 = 测试者回信**（`reply-testers.txt`）撞频门（同 4 键当日用满）⇒ 最早 2026-12-09T00:00Z。原口径 = 已放行，等频率门后实发：投前预检七门**只剩 G8 频率**（12-07T05:22Z 已发 wcn7861-bt-v4 ⇒ v5 最早 **2026-12-08T00:00Z**；`send-approval --request` 也过同一道门）；已修 cover letter（47 行/11 段 → 22 行/3 段 GREEN，`G5` 原先把整包判 FAIL）+ 预检 `--tree` 假红（`PITFALLS #867`）。实发序列 = request→approve→preflight 重跑→`SEND.sh --yes`→`SENT.md`（`reports/aw86927-v5-send-prep-r59-20261208.md` §5）。原口径 = **备料完成（2026-12-07 晚），只等放行**：v5 六枚已出件（`patches/upstream/aw86927-v5-prep-20261207/v5-0000..0006`），门见同目录 `GATES-v5.md`（am rc=0 / checkpatch 0 ERROR / W=1 -Werror 0 warning / SEND.sh dry-run 7/7）；回信草稿 `reply-testers.txt`。**放行后**：`bash SEND.sh --yes` + 发回信。**频率门实测**：12-07 已发 wcn7861-bt-v4，同 key 当日用满 ⇒ v5 最早 **2026-12-08T00:00Z** 之后（明日先 `send-approval --request`）。原 H18 口径 = **放行 aw86927 回信/改版**：两名测试者（Zeknes、Joonhoe Kim）实测 5/6 寄存器差异并问「合入 v5 还是单独 follow-up」，**Joonhoe Kim 主动给 `Tested-by: # Lenovo Y700 Gen 5 (TB323FU)`** | 已登记（2026-12-07 用户点名）：`patches/upstream/aw86927-v5-prep-20261207/`（两位测试者原始邮件 + Zeknes 内联 revised 5/6 + 四行寄存器对照表）；形态建议 = **v5 合入**（不拆 follow-up），余四步见该目录 README | 我出件后 `send-approval --request` → 你 `--approve` → 实发 | `patches/upstream/aw86927-v5-prep-20261207/README.md` · `reports/d10-monitor-r47-20261207.md` §1.1 · `.pi/pending/ledger.jsonl` B11 |
| **H19** | **放行 WCN7861 v4 答复/ v5**：sashiko 判 3×[Medium]（#2、#3 成立、已在 v5 修掉；#1 fallback vs 独立 compatible 属设计取舍 = **仍需你拍**）。**★2026-12-07T20:28Z Luiz von Dentz 已回信催这件**（「Sashiko flagged a couple of problems with this one」）⇒ 从「可选」变「该回」 | **备料已完（第六十三轮 lane E）**：`patches/upstream/wcn7861-bt-v5-20261208/`（补丁 + SEND.sh + gate.sh + reply-luiz.txt），dt_binding_check / checkpatch / msg-style 全绿 | ① 拍 #1 走现案（pair + 强制 firmware-name）还是独立 compatible；② 拍发送日（12-09..17 无空日，建议 **12-15** + ping-07 顺延 12-18）；③ 我 `send-approval --request` → 你 `--approve` → 实发 | `patches/upstream/wcn7861-bt-v5-20261208/` · `reports/wcn7861-bt-v5-prep-20261208.md` · `.pi/pending/ledger.jsonl` B17 |
| **H17** | ~~登录 Postorius 点一次 Subscribe（`coresight@lists.linaro.org`）~~ ⇒ **✅ 无需做：2026-12-07 用户转述列表所有者答复「不需要」**（Mathieu Poirier `2026-12-02T14:11:48Z`：该列表 10 多年从没「批准」过谁，官方 acceptance 不是交互前提）。处置 = `versions/mail-subscriptions.tsv` 该行改 **`not-needed`**（evidence 引原文与 MID），`mail-sub-check --all` ⇒ `unknown 0`、`check-doctor --only 39` **WARN=0**；12-13 的 coresight ping 恢复 **Cc 该列表**（正文那句「订阅 pending 所以不 Cc」已删）。若仍进 moderator 队列，**只向 owner 问一次**，不再申请订阅 | — | 判据已达成（台账 `not-needed` + 39 门 WARN 0） | `versions/mail-subscriptions.tsv` · `reports/d10-monitor-r46-20261207.md` §9 |

## B. 真手指 / 现场目视类（设备在机时一次做完，顺序我排）

| # | 动作 | 用时 | 判据 | 指针 |
|---|---|---|---|---|
| **H5** | **nt36536 触屏 `evtest` 真手指验收**（T86 只剩这一条：`reset-gpios` 不在设备 DT ⇒ 走 B「驱动 optional」路线） | ~5 min | `evtest` 出 X/Y 坐标 + 触摸/抬起事件成对 | `TASKS/next/T86.md`  （源 = `TASKS/next/T86.md`，2026-12-08 迁移盘点） |
| **H6** | **OSK 四类真人样本**（G1-38 唯一剩余）：Firefox / GTK3 / Qt 各一例「弹起·失焦收·Alt+Tab 漏收·无抖动」 | ~10 min | 四类各记一次现象（成功/失败都记） | `TASKS/G1.md` G1-38 行 · `PITFALLS #653`  ⚠ 2026-12-08 盘点标记过期：G1-38 正文（2026-12-06）已否定该动作，处置待裁决 |
| **H7** | **撕屏取证 + 音色听感**（T80 两条归人的判据） | ~10 min | 撕屏：滑窗时截图留档；音色：主观描述「闷/尖/正常」 | `TASKS/next/T80.md`  （源 = `TASKS/next/T80.md`，2026-12-08 迁移盘点） |
| **H8** | **物理重启许可**（每次需要时） | — | 2026-12-06 已批准一次（droidloom 61 跨重启判据） | 本文件末「已完成」H8 |
| **H14** | **一次计划内重启**（验 G1-39 修好的持久化面）：`mtu 1400` + NM dispatcher 是否在真重启后仍生效 | ~2 min | 判据 = `ip -o link show wlan0` 见 `mtu 1400`、`net-selfheal.sh --check` rc=0、`/etc/NetworkManager/dispatcher.d/50-net-selfheal` 存在；顺带可核 droidloom 61 第二次跨重启（非必需） | `reports/g1-39-pmtu-rootcause-r36-20261206.md` §8 |
| **H20** | ~~放行 phosh `#1165` 回帖~~ ⇒ **✅ 2026-12-08 已发（用户会话内「h20 可以发了」）**：note **`2959582`** @ `2026-12-07T13:00:07Z`，`https://gitlab.gnome.org/World/Phosh/phosh/-/issues/1165#note_2959582`；正文 2483 字符、回读逐字一致；内容 = 正面回答 orientation-lock 为何仍 claim（`!2018` 三条代码证据）+ **AOSP 旋转建议先例**（android-9/10 带 tag 源码）+ LLM 协作口径；出口走 CERNET IPv6（代理 IPv4 被 CDN 406，见 PITFALLS #866）⇒ 现等 `guidog` 回应 | — | 已发；后续 = 等回复或按 review 改件 | `out/gitlab-20261208-r52/SENT.md` · `TASKS/next/T84.md` |

## C. 需外部人回复（我催，不由你动手）

| # | 等谁 | 在等什么 | 我的动作 |
|---|---|---|---|
| **H9** | Mobian 维护者 | `#61` 里选定 7.2/7.3 基线与先后顺序 | **✅ 2026-12-08 已发（用户会话内放行「h9 可以现在发」）**：note `843512` @ `2026-12-07T12:52:19Z`，`https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/issues/61#note_843512`；正文 4724 字符、回读逐字一致（`server==local.rstrip()` True）；数字已按第五十四轮现查订正（`5 commits` / CI `1495 modules`）⇒ 现只等维护者回复；报备 = `out/gitlab-20261208-r51/SENT.md` |
| **H10** | droidloom 上游 | base > `0.1.0-49` 发布（T104 复测 57+ 唯一阻塞） | 每轮现查发布页 |
| **H11** | 内核维护者（**判据已更新 2026-12-06 第三十八轮**） | v10 `1/2` 已 Applied（`65f5541`）；**v10 `2/2` delta 已于 2026-12-06T14:04:40Z 实发**（`Result: 250` ×2，MID `<20261206140441.3420706-1/-2>`，patchwork 系列 `1233413` `new`）⇒ 等 Bjorn 取件；**它是独立补丁、不是 v10 的回帖**（线程无 `In-Reply-To` 到 v10，patchwork 会按新 `1/1` 系列记）⇒ 若维护者问上下文，答「增量、叠加在已合入的 `ca0eb21c2777` 之上」（v2 备料里已写这句）。M11 pstore v1 静默 **11.2 d**（线程 4 封全是我方）；M8 **mdss 已是 v6**（12-02 起在飞）；A2 battmgr v3 静默 **7.3 d** 已进 7 d 口径（12-09 ping 已排） | 见 A 类 H13（H12 已于 12-06 发） |
| **H13** | **放行：M11 pstore v1 第二封 ping（末封）** —— **已定 2026-12-15 UTC**（原建议 12-09 与 A2 ping 撞 `kernel.org`/`linux-kernel`/vger 三键 ⇒ 第三十八轮改期，日历真源 `out/mail-20261209/CALENDAR.tsv`） | 稿 = `out/mail-20261209/ping-08-pstore-v1-ping2.txt`（收件面已按 R37 #13 改对：补 `linux-fsdevel@` + `viro/brauner/jack`，删 `linux-arm-msm@`）；该系列**没有 `SEND.sh`**，实走 `scripts/send-mail-ustc.py` | ~~**发前必须先把 `linux-fsdevel@` 订阅确认**~~ ⇒ **✅ 2026-12-07T04:20Z 已完成**（订阅请求 + 回确认两步，Welcome INBOX UID `1723412922`；`versions/mail-subscriptions.tsv` 该行 `unknown → confirmed`；台账 `out/mail-20261207/SENT.md`）⇒ 本条**只剩放行**（见给 H16 的一次性放行）；事后看有无回；仍无则按 §7 写「无回应」结项（末封，不再 ping） | `TASKS/UPSTREAM.md` M11 行 · `reports/mail-calendar-r38-20261206.md` |

> **H16 改期（2026-12-08 r62）**：8 封 ping 里 ping-05 已撤，余 7 封**整体 +2 天**到 **12-11..12-17**（真源 `out/mail-20261209/CALENDAR.tsv` 尾注）。原因 = 频率门（每键 1 次/UTC 日）：12-09 发 aw86927 测试者回信、12-10 发 Konrad 风格回信，两封 Cc 都含 `linux-kernel@vger`，而每封 ping 的 Cc 也含该键 ⇒ 这两天放不下 ping。稿子逐字未改，每封仍按当天三条硬门。

## 已完成（不删）

| # | 日期 | 结论 |
|---|---|---|
| H15 | 2026-12-07 | **已发**：phosh **!2018**（完整 MR，非 draft，13 文件，描述 1017 字符）+ issue `#1165` 回帖 note **2959024**；分支 `rotation-suggestion` HEAD `0055beb0a6`；构建判据 `out/phosh-fork-tests-20261207-112702.log`（ninja 992/992、meson test `Ok 2 / Fail 0`、`RESULT: PASS`）；AI 口径已翻转成「written by me, reviewed by my coding agent (pi)」；台账 `out/gitlab-20261207/SENT.md`，全账 `reports/t84-phosh-mr-2018-20261207.md`  （源 = `TASKS/next/T84.md`，2026-12-08 迁移盘点） |
| H12 | 2026-12-06 | **已发**：M3-DTS v10 `2/2` delta 系列（cover + 1 枚）`Result: 250` × 2，MID `<20261206140441.3420706-1/-2>`；批准 = 用户 2026-12-06「可以发邮件」+ 指纹 `f99fc8a6`；preflight `20261206T140410Z` OK；全账 `patches/upstream/elden-dts-v10-delta-20261205/SENT.md` |
| H8 | 2026-12-06 | 用户批准重启一次 ⇒ 用于 droidloom 61 跨重启判据（`release=61` + `adb=1` + `cell.json 53` + `diff-recipe rc=0`） |
