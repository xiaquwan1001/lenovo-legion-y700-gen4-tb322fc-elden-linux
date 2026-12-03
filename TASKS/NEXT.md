## 4. 下一步（按顺序，含并行项）

> **本节只列开放项，一行一句结论 + 指针。** 历史裁决、已收口条目、N1/N2 全过程与旧编号 1–11 条**逐字**下沉 →
> `sessions/2026-11-03-TASKS-§4-待办沿革.md`（2026-11-03 前的 §4 全文，零删改）；
> **2026-11-14 的第二轮压缩**（19 个长块 → 结论+指针）沉到 `sessions/2026-11-14-TASKS-4-沿革下沉.md`（逐块 `§4-N`）。
> 功能状态只在 §1 任务行维护；未解/未收口只读 §0 与 §5；上游投递队列以 §7 为准。

> **★2026-11-21（全天增量）①–⑨ 过程叙事已逐字下沉** → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §E（2026-11-29 拆分，零改写）。

⑨ S5 取证件两侧能造（boot/vendor_boot v4 cmdline 改写器 + doctor §27）、fastboot 假 MISS 修掉（#699）。

**当前口径（2026-10-06 立，2026-11-03 复核）**

- **本轮主线** = 尽可能覆盖硬件驱动；判据 =「命令 + 原始输出」可复现。
- **本轮不投入**：Q24（2026-10-23 停止采样——根因已指名、日常线免疫，只读 §5 Q24）。UEFI/G1-29 已于 2026-11-01 恢复推进；G1-26/27/28 已出列。
- **迭代通道**：`fastboot boot`（零写盘）/ `--flash`；**kexec 定位 = 不需显示/网络的调试快环**（K3 裁决）——`mask=1` 全链零掉电、目标内核能起（写盘 marker + `nokaslr` 实证），但带磁盘根时死于 Q28 同源 bonded DSI 初始化，且 `0154` 对 kexec 机制性无效 ⇒ **本机 kexec 拿不到显示**；工程侧见 §7 M9，全过程见归档。
- **内核基线**：`clean/base`（= vk64 内核源 `d02658e63`，tag `baseline/clean-base`）为唯一功能基线；分界与旧树处置见归档。
- **boot_b 形态 / 上机纪律 / 归因分层**：只在 `DEVICE/README.md` §1.1、`PITFALLS` #3/#115 维护，本文件不复述。

> **★2026-12-03 待测项收口轮（父代理 + 5 lane）**：D10 人类面 = `reports/d10-monitor-20261203-b.md`（窗 9 h 50 min：人类 1 条 = Mark Brown 指 `audio-graph.yaml` 措辞；GitLab 14 对象零增量；需我方动作 2 硬件待批）；D10 c 轮（窗 33 min，人类 0 条、三文件夹 EXISTS 与 b 轮逐一相同）= `reports/d10-monitor-20261203-c.md`；机器人评审全扫 = `reports/bot-review-sweep-20261203.md`（空缓存 56 条结论 / 未处理 0，rc=2 = 1 系列无 MID 可核；本轮修两处工具假红）。
### 4.0 维度总表（**唯一派发入口**，2026-11-21 建立）

> 一行 = 一个「大方向」。**派子代理先读本表**：按维度派、不同维度可并行（主机侧），同维度内 ≤2 lane；
> 需设备的一律由主会话串行执行。每 lane 交付物必须落 `reports/` + 一句可复核判据。
> 详细沿革（11-18 → 11-21 六个长块）已逐字下沉 → `TASKS/sessions/2026-11-21-§4待办区块下沉.md`。
> **★历次 §4 增量叙事（11-21 → 11-25，6 块）已下沉**：逐字原文在 `TASKS/sessions/2026-11-27-TASKS-4-久积叙事下沉.md`；当前待办只读本表与 §4.0a。
>
> **★常设 lane（用户 2026-11-23 定；★2026-12-02 增「机器人评审」一项）**：每轮并行派发**至少一条通信 lane（D10）** —— 查邮件 INBOX + 我方在 **Mobian（gitlab.com/mobian1/*、salsa.debian.org/Mobian-team/*、droid-juicer MR）** 与 **phosh/phoc（gitlab.gnome.org/World/Phosh/*）** 的 MR/issue 回复；**只读，不回复不外发**（发信/推 MR 仍按 §7 逐次放行）。
> **★机器人评审 = 每轮必扫（用户 2026-12-02 要求）**：sashiko-bot / lkp / syzbot 的回复**不进** patchwork comments（`PITFALLS #814`），2026-12-02 那轮就是用户先发现、我们才去看的。
> 机检入口 = `python3 scripts/bot-review-check.py --series patches/upstream/<系列>`（`--series-dir patches/upstream` 全扫；`--self-test` 5/5；退出码 1 = 有未处理 [High] / 3 = [Medium]/[Low]）；
> 处理完用 `--mark-done <台账>` 登记 key。**判据：投出后 ≥10 min 的每一轮都跑一次；出 [High] 当轮处理，不许攒。**
> **D10 逐轮读数 → `TASKS/dim/D10.md`**（2026-11-30 的 g/h/i/j/k/l/m/n/o/p/q 各轮：窗口、判定词、全账路径都在该文件的「复扫轮次读数」表；本表不复述，避免两处漂移。**常设 lane 硬规则见上一行**）。
> **★2026-12-01 并行工作面派发**：按「文件互斥 + 维度隔离」派 4 lane —— D10 通信只读巡检 / N2 panel 4 枚重放（D2）/ M4-c 回 Loic 回帖草稿（D2）/ N6 `gate-upstream-dtbs.sh`（D5）；账与验收口径 = `.pi/plans/2026-12-01-并行工作面派发.md`。**设备面**（T36/T49/T51/T44/T55/T73 上机）本轮不做：设备当前在 Android（HWELS 5.10.43），切 Linux 需物理 BL 流程。
> **★2026-12-02 四条 lane 产物（父代理已独立复跑）**：① **门禁分级固化**（lane A）：新接 5 个子门 38–42（repo 边界 / 订阅台账 / 风格标定 / 会话归档 / 投递预检），ALL 35→40 / FAST 19→23，`--fast` FAIL=0 WARN=3 且总墙钟 2.74 s（改前 2.98–3.11 s）；断面 `reports/gate-matrix-20261202.tsv` + `reports/gate-matrix-refresh-20261202.md` ② **§7 停工令③ 缺口已闭**（lane B）：`&label {}` 跨文件 override（真因 = include 闭包只走一跳）+ 「注释行不算消费者」收紧，`--self-test` 12/12、0001 仍 rc=1、0003 转 rc=0 ⇒ **暂停令撤销**（`TASKS/UPSTREAM.md` §7），`reports/patch-claim-override-20261202.md` ③ **D10 增量**（lane C）：窗内人类 0；补录 Konrad 裁定 G-E3 走 (b)（解锁第 7 枚）+ Mark Brown 对 0003 的流程异议（推翻旧口径），`reports/d10-monitor-20261202.md` ④ **未发送件风格整改**（lane D）：7 系列 cover 重写，27 枚 `.patch` sha 不变，系列 RED 残余全在 commit prose（下一版 punch list），`reports/style-remediation-20261202.md`。
> **★2026-12-01 四条 lane 产物（父代理已独立复跑）**：① `reports/d10-monitor-20261201-b.md`（通信增量：人类 2 条 / 需我方动作 1 条 = `phosh!2005` 4 条代码级评审）② `archive/topics/patches-upstream/novatek-nt36536-panel-v1-20261201/` + `reports/n2-panel-replay-20261201.md`（panel 4 枚：父代理独立 worktree 复跑 apply **4/4 rc=0**、checkpatch **0E/0W/0C ×4**、`SEND.sh --dry-run` **5 封 OK**；**未发**）③ `out/mail-20261201/m4c-camss-reply.txt` + `reports/m4c-loic-reply-draft-20261201.md`（Loic 4 条意见：已处理 2 / 未处理 1 / 需澄清 1，**不需要改代码**；**未发**）。
> **2026-12-01 06:1x 只读巡检**（本轮增量 = `guidog` 在 p-m-s `#26` 给出落点裁决「新 panel + 每 app 子页 + 恢复默认按钮」；`gmobile!131` 已被 merged；`aw88461` 收到 sashiko-bot 5 条自动评审；11 个对象零增量）：`reports/d10-monitor-20261201.md`。
> **★2026-11-26 拆分**：本表只留「号 / 维度 / 状态 / 详情」；**开放项、需设备、权威指针逐行在 `TASKS/dim/D##.md`**
> （每份 = 拆分前原行逐字；索引 = `TASKS/dim/README.md`）。要看某维度的现状全文就点进去，别在本表里塞长文。

| # | 维度 | 状态 | 详情 |
|---|---|---|---|
| — | **已收口 48 项（前批 29 + 本批 19：T6、T38、T46–T48、T50、T52–T55、T59、T61–T66、T68）原文逐字下沉** | ✅ | `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` |
| **D1** | 设备日常化与运维 | ✅ | `TASKS/dim/D1.md` |
| **D2** | 上游化（主线 + Mobian） | — | `TASKS/dim/D2.md` |
| **D3** | 输入法与桌面体验 | ✅ | `TASKS/dim/D3.md` |
| **D4** | 安卓共存 / G2 | — | `TASKS/dim/D4.md` |
| **D5** | 脚本与工具卫生 | ✅ | `TASKS/dim/D5.md` |
| **D6** | 文档与踩坑精简 | — | `TASKS/dim/D6.md` |
| **D7** | UEFI / Gunyah（非主线） | — | `TASKS/dim/D7.md` |
| **D8** | G3 x86 / Steam | — | `TASKS/dim/D8.md` |
| **D10** | 通信跟踪（常设，每轮必派） | — | `TASKS/dim/D10.md` |
| **D9** | 主机稳定性与取证 | — | `TASKS/dim/D9.md` |
| **D11** | 设备发热 / 功耗 | — | `TASKS/dim/D11.md` |
| **D12** | 会话整体重启风险（Firefox「崩溃」真因） | ✅ | `TASKS/dim/D12.md` |
| **D13** | Phosh 边缘侧滑返回手势 | 🟡 **手感已正常（用户 2026-11-28 确认；★2026-11-30 追加：横竖屏转换场景真手指验收通过）；剩余 = 动画 + 事件不透传，二者都归 phoc** ⇒ 上游 MR **已转 `Draft:`**（维护者裁「`back` 在 Linux 无概念 ⇒ 先立 Wayland 协议/工具包层，代码后补」，见 T35/T37） | `TASKS/dim/D13.md` |
| **D14** | 数据线(SDP) 充电限流 100 mA ⇒ 净放电 | ✅（2026-11-28 ③ 反向接法上机结项：PD 9 V/1.3 A 供电成立，顺手修 `charge-watch` 两处误动作） | `TASKS/dim/D14.md` |
| **D15** | 每次输入测试都拉起新的 Firefox 窗（用户 2026-11-25 报） | 🟢 | `TASKS/dim/D15.md` |
| **D16** | 我们自己 patch 过的 systemd 单元没部署到设备（`verify.sh` 的 5 条 FAIL 背后） | ✅（2026-11-27 晚：传感器竞态固化成 `elden-sensorproxy-sync` + deploy §19 四件判据，真重启与失败路径双验） | `TASKS/dim/D16.md` |
| **D17** | 开机早期两个 A/B 守护单元都踩「块设备还没枚举」 | ✅（2026-11-28 父代理复核本 boot journal：`qbootctl-mark: slot b marked successful (after 0 x 2s wait)` + `ab-mark-successful` 读到 `_b` 零写盘幂等，无 FAIL 单元） | `TASKS/dim/D17.md` |
| **D18** | 自研「键盘设置」GUI（用户 2026-11-25 提：震动强度 / 词库引擎 / 按键声音 / 自定义功能键） | 🟡 | `TASKS/dim/D18.md` |
> **D18 上游化评估（2026-11-30）**：`reports/d18-upstream-eval-20261130.md` —— 震动强度的 udev 规则在 Debian sid `feedbackd 0.8.11-1` 里已有（我们的只是 trixie 0.8.2 的 workaround）；按键声音是上游内容缺口；词库引擎/功能键该去贡献 MR 而非新开 issue。 **落地**：设备 feedbackd 已升 0.8.11-1 并删掉本机 udev workaround（`reports/feedbackd-0811-upgrade-20261130.md`）。
| **D20** | 下载通道（rayburst/aria2）GitHub release 302+SAS hang | 🟢 过时（2026-11-28 用户裁决：不再跟踪，删待办项；原取证留档） | `TASKS/dim/D20.md` |
| **D19** | 无人值守上机闭环（BL ⇄ Linux） | ✅ | `TASKS/dim/D19.md` |
| **D21** | Gunyah 线现状 （拓展项，用户 2026-11-26 要求「至少一个 lane 负责 gunyah」） | ✅ | `TASKS/dim/D21.md` |
| **D22** | 核实「传感器驱动有问题」这个说法（用户 2026-11-26 要求单独 lane 核实） | ✅ | `TASKS/dim/D22.md` |
| **D23** | 崩溃取证通道（用户 2026-11-26「先修取证」） | ❌ **关闭（2026-12-01 用户裁决：kdump 实测 4 轮无 vmcore ⇒ 测不到就不要了）**；保留降级能力 = 串口抓「崩溃前」输出 + journal boot 边界 | `TASKS/dim/D23.md`、`reports/d23-kdump-20261201.md` |
| **D24** | droidloom 附属仓库整理 + 上游缺陷/社区分叉评估（用户 2026-11-26 设常设 lane；**首轮已收口 2026-11-26，待办见行内**） | 🟡 第三轮已收口（J1 5/6 在位、004 已补回、上游 55 零成本）；横竖屏根因已锁 ⇒ 上游 #79 + 本机 `T73`；余 = 升级 55 前先修 `droidloom-54-upgrade.sh` 的 004 判据 | `TASKS/dim/D24.md` |
| **D25** | 应用网格长按菜单：标记「适合移动应用」+ 卸载（用户 2026-11-30 需求；**两项在机可用 + 真删已验证 + 标记项已投上游 !2013**） | ✅ 2026-11-30 收口（用户实测卸载 Zutty 真删；标记项 MR [phosh !2013](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2013) pipeline 18/18 绿） | `TASKS/dim/D25.md` |

**维度互斥/依赖**：D1 必须先于 D7（ESP 在机的面）；D3④ 与 D1 共用一次上机窗；D4 与 D1 争同一收发窗口（**分时**）；D2 的 G7 与 D4 不可同轮（都要 a/b 槽控制权）。


### 4.0a★ 2026-11-27 本轮收口（含 #### 4.0a★N 夜间增量；原文逐字已下沉）

> 本节原文逐字下沉 → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §B（2026-11-29 拆分，零改写）。

### 4.0a 现役待办（2026-11-28 收尾时点；**唯一权威 = 本节 + 各行指针**）

> 只列「下一步可执行」的项；已完成项不在这里复述（它们在各维度文件与 `reports/`）。每条 ≤ 半天，除非标注。
> **★2026-11-29「对齐最新」路线指针块（T61，19 行）已逐字下沉** → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §C。

| # | 待办（一句话） | 状态 | 指针 |
|---|---|---|---|
| — | **已收口 48 项（前批 29 + 本批 19：T6、T38、T46–T48、T50、T52–T55、T59、T61–T66、T68）原文逐字下沉** | ✅ | `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` |
| **T55** | droidloom #65 已关单；余 = 真手指按 ⌫ 验收 | 🟡 两枚补丁已上机；余 = 真手指按 ⌫ 验收 | `TASKS/next/T55.md` |
| **T7** | 上游 DTS v10 在飞（v11 仅 cover 备料） | ⏸ upstream-gated（v10 在飞，v11 仅 cover 备料、不可发）；观察判据 = 至 2026-12-10 仍静默且 `qcom.yaml` 未取件 ⇒ 发一封 ping | `TASKS/next/T7.md` |
| **T44** | droidloom 用户态「直接 Ubuntu 编译」立项 | 🟡 52 余三件已重编上机；余 = 真手指/输入实测 | `TASKS/next/T44.md` |
| **T49** | 宿主 OSK 数字键盘没有「切回 9 键」入口 | 🟡 功能已在 0.59 件上等价存在（`^Keypad$`=1，在机 = Stevia 0.59.0）；余 = **真手指**在数字键盘按布局菜单 → `Keypad` → 回数字面板（在 0.59 上做，别再测 0.46） | `TASKS/next/T49.md` |
| **T51** | 自建原生 apk 包管理器（工具链已落地） | 🟡 ~~余 = GUI 观感目视 + 真点一次~~ **2026-12-01T09:03Z 上机机判已跑通**：`apk-roundtrip` = **PASS**（`com.elden.roundtrip` 装后 `pm list` 逐字命中且包数 138→139、卸后回 138、三方列表/`/data/data` 残留 0），`apk-gui` = **SKIP**（cell 内窗口宿主侧不可见，`#753` 同源）⇒ 仅剩容器内 GUI 目视（归人）；判据本体 = `scripts/gesture-apk-flows.sh --go apk-roundtrip`（`pm list packages` 逐字命中 + 包数 ±1 + 卸后回基线 + 三方列表/`/data/data` 零残留；装不上/卸不掉=BLOCKED；离线自检 101/101 含变异测试） | `TASKS/next/T51.md`、`reports/gesture-apk-flows-20261201.md` |
| **T41** | Mobian 上游化通道 | 🟡 账号/分支就绪：fork `mobian-sm8750-7.2`=48bccc69 已推（基线 v7.2.15，+41197/−719），issue #61 已追问 MR 目标分支/LTS 代次/Source 命名/quilt-vs-树内；余 = 等维护者回复后开 MR | `TASKS/next/T41.md` |
| **T28** | phosh：输入法弹窗「键盘意图」上游化 | 🟡 P2 件已出并留在役（T2/T5 协议层 PASS ×2）；未闭合 = 可视层（屏上无 popup）+ T3 `text_input_rectangle` 未达；余 = 人工解锁一次后按报告「一条龙」复跑 | `TASKS/next/T28.md` |
| **T29** | phosh 手势交互/视觉打磨 + 上游化（U1–U6 已起草，逐件待裁） | ✅ 2026-11-30 收口（U1 已投 gmobile !131 且标题对齐 commit 前缀、U2 用户否掉、U3/U4 `pending_accept`=48 设备 px 已取齐并在机验证、U5 挂协议层、U6b 不发） | `TASKS/next/T29.md` |
| **T35** | D13 吞事件 + 返回动画走上游 | ⏸ 等 phoc #125 维护者回复（MR 已转 Draft） | `TASKS/next/T35.md` |
| **T36** | D13 人手验收 3 项 | 🟡 **1/3 已过（2026-11-30 用户确认横竖屏转换时侧边栏返回手势正常）**；余 2 项（OSK 弹出时左缘滑动 / 全屏视频内滑动）**2026-12-01 已给机判入口** `scripts/gesture-apk-flows.sh --go back-swipe-osk|back-swipe-fullscreen`（判据 = 自建靶子窗唯一 id 在 post 的 `wlrctl toplevel list` 里消失 / 全屏标志 是→否；离线自检 101/101 含 9 条变异测试）⇒ **2026-12-01T09:1xZ 上机实跑（用户放行后）**：`back-swipe-config` **PASS**（映射层 7 phase）、`back-swipe-osk`/`back-swipe-fullscreen` **SKIP**（注入节点 ≠ 部署 lisgd 绑的物理节点；已补全屏靶子件 `uinput-mpv`，且部署 lisgd 本就支持 `ELDEN_TOUCH_NODE=` ⇒ 端到端链下一轮 ~30 min 可打穿）；余 = 真手指手感目视；OSK 层可见性缺口另立项（`#753` 同源） **★2026-12-02 route ① 落地并上机 PASS**：`GESTURE_APK_FLOWS_TEST_LISGD=1 --go back-swipe-osk` 真关窗（靶子 pre 在 / post 空，父代理独立复跑同样 PASS；`--selftest` 162/162）；`back-swipe-fullscreen` 仍 SKIP（本机 `wlrctl v0.2.2` 的 `toplevel list` 不打印 `(states…)` ⇒ 全屏基线读不到）；余 = 手感目视 + 全屏事实来源（`reports/t36-e2e-20261202-b.md`）。 | `TASKS/next/T36.md`、`reports/t36-e2e-20261202-b.md` |
| **T57** | Limbus 被 AppSealing 判 root（判据指到 /proc/self/mounts） | 🟡 R0/R1 两轮阴性已排除 SELinux 与 mounts 文本；剩余候选按可测性 = ① bionic 属性面（共享内存，syscall 不可见）② `/proc/self/maps` 品牌串 ③ popen 子进程 / A 类文件内容 | `TASKS/next/T57.md` |
| **T58** | 输入法语音输入（A：stevia 0.59 speech 回移；B：pw-record+whisper 临时链） 🟡 无人 E2E PASS + OSK 语音键桥协议级 PASS（Whisper RTF 0.62）；余 = ① 真人口述一句上屏 ② completion 模式输入框上真点一次（需人/解锁会话）；中文流式 partial 已在桥侧做通 | `TASKS/next/T58.md` |
| **T60** | phosh 系 0.46→0.59 对齐（已由 T66 整批上机） | ✅ 2026-11-29 晚收口（父代理复跑 ime-single-stack C1–C9 FAIL=0） | `TASKS/next/T60.md` |
| **T67** | 内核 LTS 重放（仅作 Mobian MR 前置）：主机侧已出件、未上机 | 🟡 主机侧已出件 + MR 备料齐（deb 40.8 MB / 1494 .ko）；未上机（只作 Mobian MR 前置）；**原「T41 前置」已解除**（账号已批、fork 分支已推） | `TASKS/next/T67.md` |
| **T69** | 跟上游内核差量（a830 已进 mainline：A 类可删 ~330 行 / B 类 8 处适配） | 🟡 B1 chip id 已上机（vk199）；**B3 已做（2026-12-01 只读取证：fuse `0xe8`=232 ⇒ speedbin 2，`supported_hw=BIT(2)`）**；chip id 口径**已定案 = `0x44050001`（2026-12-01 用户裁决，Mesa 侧走回移、已在机 vk199）** | `TASKS/next/T69.md` |
| **T70** | Mesa 缺 Adreno 830v1 表项 ⇒ 解锁 GPU chip id 0x44050001 | ✅ 2026-11-29 晚收口（5001 上机 + vk199 持久化，830v1 硬件渲染） | `TASKS/next/T70.md` |
| **T56** | §7 M 系列 5 条漂移已逐行合并 | 🟢 已结项（事实消解）：五行已合并；~~①补 ping/作废重做待用户裁决~~ → 2026-12-01 收敛 = A2 v3 已于 2026-11-29T09:19Z 实投（`reports/battmgr-v17-send-20261129.md`，MID `20261129091917.1324744-1`）⇒ 二元不再存在；余 = 等维护者，12-09 时间闸后再议 ping | `TASKS/next/T56.md` |
| **T71** | 设备 apt 更新（安全档） | ✅ 2026-11-29 晚已执行（116 升/0 删；自编件与内核不受影响） | `TASKS/next/T71.md` |
| **T37** | 四处上游线程跟进（常设 D10 顺带）：gmobile !131 review、droidloom #69 表态、phoc… | 🟡 常设跟踪；已投 fd.o #343（opened）+ 酷安 2 篇；gmobile `!131` 标题已对齐；`stevia!344` 已 closed 搬 #127；余 = `phoc!829` 归档复核（等协议层结论）+ `phoc#125` 搬运待裁。**手势协议外部参考与 keysym 否决记录**（pointer-gestures 三阶段先例、phoc `layer_surface_effects_v1`、river、at-spi）= `reports/gesture-protocol-references-20261201.md` | `TASKS/next/T37.md` |
| **T72** | 自编 phoc 0.59 的 Xwayland 路径被编成构建 staging 目录 ⇒ 设备无 X11 | ✅ 2026-11-30 收口：正解 = wrapper 加 `WLR_XWAYLAND=/usr/bin/Xwayland`（phoc 0.59 **无** `xwayland-path` meson 选项，`XWAYLAND_PATH` 编在 wlroots 0.20 subproject）；`xwayland` 已进 `deploy-desktop-shell.sh` PKGS、`verify.sh` 加 F3 判据、规避软链已删、两轮重启复核 | `TASKS/next/T72.md` |
| **T79** | 上游评审风格整改（guidog 关闭 phosh!2013 并点名：先问落点 / 砍噪声 / 人工把关） | 🟡 5 件已落地：语境提取报告 + 技能 `upstream-pr-etiquette` + 4 MR 审计 + 评审归档表 + issue 标签面；**投递已由用户手工完成并复核**（`p-m-s#143` 落地、`stevia!344` closed 且搬 #127、`phosh!2005` 描述+commit trailer 齐）；余 = `phoc#125` 搬运/关 MR 待裁；**历史回帖逐条归档（9 对象 / 12 条，真值非「30+」）= `reports/t79-reply-archive-20261201.md`，表在 `patches-userland/upstream/review-log.md`**；**p-m-s#143 已被关闭（撞 2023 的 #26）⇒ 投前查重硬门 = `--find` + 技能 §1.6 + `PITFALLS #802`**；`stevia#127` 已取证（6 格矩阵实做 4 格 / 0 复现 / 旧前提被推翻）= `reports/stevia-127-trace-20261201.md`，回帖草稿待放行；**★2026-12-01T17:0xZ 时效性核查（live）**：polish-pack 7 件中 **3 件失效**（`stevia-344-description.md`、`pms-issue.md`、`comment-before-edit.md` 半失效）+ **phosh!2005 优先级变了**（`guidog` 11-30T21:13Z 给了 **4 条代码级 inline**，我方 0 回 ⇒ 先答代码再谈描述）⇒ 修正后余量 = ~~① 回 phosh!2005 4 条 inline~~ **2026-12-01T10:09Z 已办**（commit `d08d1247` 推到 `monitor-power-mode-unavailable`、描述补 addendum、回帖 note `2952911`；pipeline 1156439 跑中）② `phoc#125` 等用户裁 ③ `stevia#127` 补 Wayland trace + 最小复现客户端（明细表 = `TASKS/next/T79.md` 末节；未回台账 = `review-log.md` B.2） | `TASKS/next/T79.md` |
| **T80** | 设备自动化调试/控制基础设施（消灭「只能物理按钮/真人手指」） | 🟡 `device-ctl` v2+put/get（selftest 72/72）+ `device-regression.sh`（--ui 10 PASS）+ P1 接入 4 文件；GTK4 行激活、cc 切页视觉耗时、**「听见」三段判据**均已打穿（PASS/FAIL/SKIP 三态上机）；余 = AT-SPI 语义点选试点 + 撕屏取证与音色听感（归人） | `TASKS/next/T80.md` |
| **T81** | 部署脚本的裸 `scp` 切 `device-ctl put`（#800 防呆下沉到部署路径） | ✅ 2026-11-30 20:36 结项：§16/§13/§25/`--install-uinput` 四处全切；`deploy --check` MISS=0、6 件设备 sha 与仓内对齐、两处阴性对照（0 字节源 ⇒ 该节 `no`、旧件不被破坏） | `TASKS/next/T81.md` |
| **T73** | droidloom 旋转后合成空间/窗口不跟随（用户 2026-11-30 报）：上游 issue **#79** + 候选修复已贴；本机补丁已出件 | 🟡 补丁出件（抽取单测 3/3）；**未上机**（composer 是 Soong-only，本机无 AOSP 树）；PR 通道被拒 | `TASKS/next/T73.md` |
| **T74** | 凭据真源 = keyring：fd.o/GNOME/salsa 三个 PAT 都在位且 200；fd.o #343 回帖被 spam 风控挡 | 🟡 凭据已核（三面 200）；**fd.o #343 实质回复已投出**（网页路径 note `3818137` + API note `3818229`，07:37Z，报备 `out/mail-20261130/SENT.md`）；余 = 等对方回应 + 出 `wp_navigation_intent_v1` interface XML RFC | `TASKS/next/T74.md` |
| **T75** | 状态栏下拉亮度条偶发丢色（调节正常） | ✅ **结案：设计行为**（自动亮度开 ⇒ `has-origin=FALSE` ⇒ 不画填充；上游 `cfb5bf4c` 有意） | `TASKS/next/T75.md` |
| **T76** | 设置交互（实为 gnome-control-center 48.4）：首行恒高光 / 切页延迟 / 点太快只高亮不切换 | 🟡 ① `:hover` 残留（设计）② **已机判×2**：建面板 8–141 ms（中位 15–25）+ 换页视觉落定中位 158–211 ms（净 50–110，通道 103）⇒ **cc 侧不足以解释「明显延迟」** ③ **已结案 = 8 px 拖动阈值**（25/25 不丢，阳性对照会红）；余 = 真手指触摸链 / OSK layer、phosh 快速设置 revealer 排队（另一套判据） | `TASKS/next/T76.md` |
| **T77** | 震动强度 UI 入口 | ✅ **入口已恢复**：应用网格「Mobile Settings → Feedback → Haptic strength」；控制面 `feedbackd max-haptic-strength`(0–1)；第二入口自研「键盘设置」；未做小项 = 应用网格重复「键盘设置」两份 .desktop（删旧份或 NoDisplay，并改 `deploy §23` 判据为「只有一份」） | `TASKS/next/T77.md` |
| **T78** | 装/自编 `phosh-mobile-settings`（震动强度面板缺席的真因） | ✅ **已上机 `0.55.0-elden1`**；用户实测 Feedback 面板正常；余 = 震动等级手感（用户「后面调」） | `TASKS/next/T78.md` |
| **T82** | 板级 DT/驱动上游规范**差集**（合规 ≠ 完整）：纯上游 schema 下 `CHECK_DTBS` 诊断 **45** 条（日常线自带 binding 只剩 1 条）、`dt-check-style --strict` 914 条 | 🟡 门禁 + 台账已落地：`scripts/gate-board-dts-pure-upstream.sh`（run A=1/run C=45 实跑一致，ratchet 基线 + `--selftest` + doctor ALL 档 37 子门）+ `versions/dt-conformance-ledger.tsv` 45 行（修法分布 upstream-dep 25 / fix-binding 13 / fix-dts 6）+ 3 枚安全 binding 草案（run C 45→41）；**已实发 3 枚 binding**（`out/mail-20261202/`，3/3 `Result: 250`，0001 lore 归档已核；Subject 误带 `1/3..3/3` 已记 `PITFALLS #812`）；另 0004 dwc3 usb-psy-name 已备；**风险已爆**：三枚 binding 中 0002 被 Luca Weiss 拒（claim 循环自证）、0001 被 Konrad 判 slop、0004 撞 Venkat 重复 ⇒ 已 withdraw/认收/撤回，并加投递暂停与 claim/preflight/approval/G5 四道门（`PITFALLS #813/#814`）；余 = 13 缺 schema/1 根 compatible（upstream-dep）、D18–D21 等 dwc3 v17 合入后复测、**7 条 fix-dts 计划已出**（`reports/t82-fixdts-deviceplan-20261201.md`：QEMU 全判不了 ⇒ 需上机 + 探针，估 3–4 冷起轮/2.5–3 人日，优先 D28/D29）、5 条 wontfix-binding（需驱动+binding 联合系列） | `TASKS/next/T82.md` |
| **T83** | 私有固件 blob 可替代性分级（20 件 = A 7 / G 5 / H 8；总 12–20 人日） | 🟡 零成本 3 件已备件：`scripts/firmware-swap-a-class.sh`（`--check/--apply/--rollback/--selftest` 全绿，本轮只 dry-run）＋上游候选件 sha 表；**两处更正** = vpu35_p4 裸名是 WHENCE Link 别名、上游件是 QC **test key** 签名（「可分发 ≠ 可直接换」）、skl_hda 属 dpkg 不 unlink；**A 类 haptic 已变我方产物**（`tools/fwgen/aw86927-waveform.py` parse→emit 逐字节相等，4 profile 过驱动校验链）；BDF 容器可裁剪/重打包（2.25 MB→113 KB，载荷逐字节同）+ **新发现**：容器里 board 名是 `device=1107` 而本机 PCI `17cb:110e`（精确匹配 `core.c:353-357`）⇒ 光改 `board_api1_only=false` 无效；**ACF 命题消解**：原件 1792 B **本身就是仅 REG**（4 段全 `data_type=4 ACF_SEC_TYPE_HDR_REG`，无 DSP 段），`tools/fwgen/aw88461-acf.py verify` = `emit(reg)` 逐字节等于原件（sha `9f2a14b4…`）；驱动 `aw88395_lib.c:562/:1140`、`aw88461.c:233-249` 无 DSP 必填。**haptic 已真上机**（设备件改 `7f81d4b1…`，备份在 `/root/fw-backup-20261201/`，rebind 后无 `-EILSEQ`，manifest 记 `selfmade`）；**BDF 判明当前内核不可行**（`board_api1_only=true` + 容器名 `17aa/e0e6`≠实机 `17cb/110e`）；**ACF 为 no-op**（与原件同 sha）；余 = BDF 需先改内核+重做容器 | `TASKS/next/T83.md` |
| **T84** | phosh 触屏交互缺口补齐，第一步 = 旋转意图「建议按钮」（3–5 人日，不加新协议） | 🟡 第一步落地（host 侧）：`wt/t84-rotation-suggest/` 纯三态机（`rotation-suggest.c/.h`，|pitch|≥40°/300 ms/|z|<0.85 g/5 s 超时）+ manager 第三态（锁定仍跑传感器）+ `suggested-transform` 属性；`scripts/rotate-suggest-test.sh` 基线 7/7 + `--selftest` 三种坏配置全转红；**UI 第二步已落**（`PhoshRotateButton` 继承 `PhoshLayerSurface` TOP 层 + 锚点几何纯函数，机判 **23 checks 全 PASS**、两种写反注入全红；全量 meson 仍缺 `libecal-2.0-dev` 等 dev 包）；**已对上上游需求件**：phosh `#1165`「Add a Rotate Button」open（2026-03-24），已在 #1165 回帖（note `2953074`，988 字符）；余 = 设备窗 + 等维护者答复落点 | `TASKS/next/T84.md` |
| **T85** | 触屏协议/意图基础设施：跟 `xdg-nav`（fd.o #343 + Guido 已表态）与触觉/取消语义缺口 | 🟡 RFC 草案已出：`patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v1.xml`（**wayland-scanner 三连绿**，父代理删掉了多余的 global `destroy` event）+ `README-rfc.md`/`CHANGES-needed.md` + 7 组查重（HTTP 码记录）；**原型已出**：`0001-phoc-xdg-nav-v1-server-prototype.patch`（7 文件 +601 行，父代理 `git apply --check` 干净，三单元 ninja 零错；全量 ninja 卡存量 wlroots text-input 不匹配）+ `demo/mininav.c`（父代理实编 **DEMO BUILD OK**，需 `xdg-shell` 生成码 + `--libs` 后置）；**原型已出并过风格/门禁**：phoc `xdg-nav` 服务端原型补丁（apply 干净）+ `demo/mininav.c` 实编通过；余 = 等 agx ack（fd.o #343 notes 匿名 401，需登录复核） | `TASKS/next/T85.md` |
| **T86** | nt36536 系列在本机 **probe 不起来**：板 DT 缺 `reset-gpios` + `vcc`/`iovcc`，而系列 core 强制 `devm_gpiod_get("reset")` ⇒ 已发 v2 在唯一 in-tree 用户上不可运行（热插拔实测 `failed to request reset GPIO: -2`） | 🟡 **两处已定因**：① DT 缺 `reset-gpios`/`vcc`-`iovcc` 而 core 强制 `devm_gpiod_get("reset")`；② **patch 0003 的 SPI 读帧**（`spi_write_then_read` 两段 transfer vs 本地单枚全双工 `len+1`）⇒ trim 读回 tx 字节、`fw_identify` `-ENODEV` 且静默。余 = 取证 vendor DTB → 定 DT 补全 vs 驱动 optional；SPI 帧修法交 v3 | `TASKS/next/T86.md`、`热插拔验证报告（`reports/` 下 `nt36536-patch7-hotplug` 前缀，lane 完成后落盘）` |
| **T87** | OSK **没有「收起」入口**（foot 等非文本输入客户端里收不起）：唯一真源 = stevia `surface-visible`，phosh 只镜像不决策；foot 不建 text-input ⇒ 自动收起链对它天然不存在；现存三个官方入口全不可发现（键盘下滑手势 / home bar powerbar 长按 432×5 px / DBus `SetVisible`） | 🟡 已评估（源码级，`reports/osk-hide-eval-20261202.md`）；余 = 上机 T1/T3/T4（判「入口问题 vs 手势坏了」+ 钉死 drag-handle 归属）⇒ 若收不起则本机 stevia 补丁加「收起」键；上游已有 open issue `phosh#1329/#1196/#995`，按 T79 先问后写 | `TASKS/next/T87.md` |
| **T88** | **桌面栈基线对齐到官方包**（guidog 两次点名 stevia `#128` / phosh `#1329` 后的主线；用户 2026-12-02 裁「先对齐基线再谈上游」） | 🟡 **P0–P3 已执行（2026-12-02 晚）**：forky 全量升级完成（1784 包 → 0 待升级），V1–V5 全绿（dpkg -S / alternatives 30+slave / OSK 父进程=systemd --user / dpkg -V 空 / 0 撞名）；余 = GPU（转 T89）与 P4/P5：三边对账（Mobian 自有仓 60 包**无** phosh/phoc/stevia、`mobian-phosh`=`Depends: phosh-full`；BengalOS=forky+`deb.phosh.mobi/nightly`+mkosi 不可变；Debian **forky/unstable 整包有同一套 0.59** 而 trixie/backports **无** `phosh-osk-stevia`）⇒ 裁决「迁 Debian testing」；设备只读试算 **1784 包 / 1103 MiB**（只混装桌面栈 = 208 包且照样升 libc6 2.41→2.43，已否决）；五阶段方案 P0 备份→P1 OSK 单启动者（官方布局 prio 30 + slave，脚本 `tools/stevia-osk-alternatives-align.sh` 已改）→P2 forky→P3 清覆盖层→P4 补丁分流→P5 上游；**待用户裁 3 条**（长期基线 / 备份介质 / mesa hold） | `TASKS/next/T88.md`、`reports/desktop-stack-baseline-migration-20261202.md`、`reports/mobian-bengalos-desktop-baseline-20261202.md` |
| **T89** | **GPU（Adreno 830）主线 Mesa 不认 chip id `0x44050001`**：forky `mesa 26.2.7` 打 1 行 device-table 补丁后本机重编并替换 2 个文件 | ✅ 2026-12-02 21:00 收口：`GL renderer: Adreno (TM) 830v1`、`unsupported GPU id` 计数 0、`systemctl --failed` 空；关键坑（soname 必须 `26.2.7-1`）= `PITFALLS #820`；余 = 上游化（受「暂不发信」限制） | `TASKS/next/T89.md` |
| **T90** | **电源键无法点亮屏幕**（phosh 0.59 无 shell 侧 unblank：`on_power_button_pressed()` 按下分支空转、全树无 `AddUserActiveWatch` 消费端；点亮只靠外部 `SetActive(false)`，本机补偿件 `elden-unblank` 订阅的 watch **一次性** ⇒ 第一次能亮、之后不亮） | 🟡→✅ **已上机（2026-12-02 22:0x）**：修件（每次 fire 重新武装）部署 + 服务重启；实机注入 `KEY_POWER` 三连过（`fires` 1→5、`dpms` 随按键正确翻转、每次重新武装新 id）；顺带 `mem_sleep` 钉死 s2idle（`/etc/tmpfiles.d/elden-mem-sleep.conf`）；**触摸：定因后按用户裁定不做规避** —— phoc 0.59 熄屏时 `handle_touch_down()` 先 `return` 再 `notify_activity` ⇒ 触摸被整条丢弃（`PITFALLS #822`）；加 evdev 源实测真机 `event4` 熄屏期 0 事件（空转）⇒ 已撤，补偿件回 D-Bus 单源；正解 = 上游换两行顺序（发信暂停期不投）；风险 R1（启用 droidloom 时旧 `zwlr_output_power_v1` 死 proxy 回流） | `TASKS/next/T90.md`、`reports/power-key-wake-triage-20261202.md` |
| **T91** | **T88 P3 未收尾**：`/usr/local` 残留 4 类自编 stevia **数据件**（布局/completer/23 个 .mo/metainfo = 27 路径），在 `XDG_DATA_DIRS` 上**遮蔽包内件**（`/usr/local/share` 先于 `/usr/share`） | ✅ **已清理（2026-12-02 22:0x）**：27 路径 → 1 条（只留包内没有的 `zh_CN` `.mo`，白名单到期改 **2027-03-31**）；备份 `/root/pre-forky/t91-20261202-220223/`；OSK 重启用包内 `layouts.json` 正常；门禁 `FAIL=0 WARN=1` | `TASKS/next/T91.md`、`scripts/doctor/43-desktop-baseline.py`、`reports/desktop-baseline-gate-20261202.md` |
| **T92** | phoc 0.59-rebase 件上机验收 + §43 门 B6 的 divert 登记口径 | ✅ **已上机（2026-12-03）**：B6 改「本地 divert 必须登记 `versions/local-bins.tsv`」（selftest 13/13、`--only 43` FAIL=0 WARN=3）；首轮件因 `libgnome-desktop-3.so.20` ABI 缺口回滚（PITFALLS #823），lane H5 重编后 `9e422d7b…` 上机 = greetd/phoc/phosh/OSK 全起、`dpkg -V` 干净、`wlr-randr` 八档可选、`grim` 91 KB、§43 FAIL=0 WARN=5（两条已登记 divert）；**余** = 新开 T97（syncobj 未广告）+ P5 手势机判 **（2026-12-03 P5 已 PASS、P4 单栈 FAIL=0；余 = H1–H4 真人 + P8 折叠补偿）** | `TASKS/next/T92.md`、`reports/phoc-059-rebase-device-20261203.md` |
| **T93** | stevia 0.59 rebase 件编译与上机 | ✅ **编译 + 上机（2026-12-03）**：`0f310307…`（10/10 补丁标记、max GLIBC 2.34）→ ABI 缺口回滚 → lane H5 重编 `e473ceef…` 上机；`scripts/ime-single-stack.sh --check` = **单栈成立（C1/C2/C4–C9 OK、C3 SKIP、FAIL=0）**；顺带修 C8 路径漂移（`/usr/local/bin` → `command -v`）；**余** = H1/H2 真手指 | `TASKS/next/T93.md`、`reports/stevia-059-rebase-device-20261203.md` |
| **T94** | droidloom 54→55 上机 | ✅ **2026-12-03 结项**：八判据 **8/8**（会话重启后复跑仍 8/8）、17 个应用、adb device；途中修 3 件（`/` 0775 ⇒ `chmod 755`、判据 6 `comm` 15 字符截断、root adb key 对齐）+ 一次硬复位（无 panic，重跑自愈） | `TASKS/next/T94.md`、`reports/droidloom-55-upgrade-20261203.md` |
| **T95** | GitLab 三条回复现状核对与投递 | 🟡 **核对完成、草稿定稿、未投**：三线程无新回复（与 12-02 父代理读数一致）；新事实 = 我方 #1329 回帖是邮件引文糊的、#127「as discussed」= 清死代码；**投递阻塞 = keyring 锁（需用户图形登录）** | `TASKS/next/T95.md`、`reports/gitlab-d-round-final-20261203.md` |
| **T96** | `m8-mdss-v6` 两条 sashiko 处置 + 批量机检吞条目 | ✅ **2026-12-03 结项**：Medium 事实成立（性质 = 需澄清，补一句 message）、Low 成立（改 `MDSS core INT2 reset`）；工具漏报定因 = `dedupe()` 身份撞 v5 已登记实例 + key 含入口 mid，改机器人自身 Message-ID 后 `--self-test` 22/22、单系列 rc=0 | `TASKS/next/T96.md`、`reports/mdss-v6-bot-triage-20261203.md` |
| **T97** | phoc 0.59 rebase 后 syncobj 未广告 | ✅ **结项：前提不成立**（假红）—— 设备 forky 后没有 `wayland-info`，补装 `wayland-utils` 后 `wp_linux_drm_syncobj_manager_v1` = **1**（58 globals），patch 6 工作正常 | `TASKS/next/T97.md`、`reports/osk-user-feedback-20261203.md` §4 |
| **T98** | foot 里下滑收起 OSK 后再点输入框不回（输入意图不刷新） | ✅ **2026-12-03 修好并上机验收**（phoc+stevia 两件套）：机制定论 = 焦点未变不发 `enable`、phoc 只中继；修法 = phoc 在「按到已启用 text-input 的 surface」时重发 `activate` + stevia 把重复 `activate` 释为「重新显示」。上机 P1–P4 全 PASS（收起不自弹 / 点输入区 1 s 内回 / 点顶栏仍不弹 / 可重复）；余 = GTK 客户端与硬键盘门控未单独跑 | `TASKS/next/T98.md`、`reports/t98-device-acceptance-20261203.md` |
| **T99** | 词库缺口：整串匹配不到就没候选（`kkkk`→坎坎坷坷 这类 CC-CEDICT 没有的词） | ✅ **2026-12-03 结项**：jieba 四字格富化（+2 980 条，已过滤口语/生僻/非 L1 字）→ 新词库上机；设备判据 `kkkk`→**坎坎坷坷**、`sjds`→神经毒素、`zhongguo`/`dddd` 前 5 不变、单次 26–42 ms（<60）、+4.31%（shards+aux）；回滚件 `/root/pinyin-backup-20261203.tar` | `TASKS/next/T99.md`、`reports/pinyin-lexicon-enrich-20261203.md` |

> **路由（2026-11-29 拆分）**：开放项正文（原行逐字）= `TASKS/next/T##.md`（索引 `TASKS/next/README.md`）；已收口行（本轮 19 行 + 前批 29 行）= `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` / `2026-11-29-§4.0a收口项下沉.md`。历史引用 `TASKS/NEXT.md T##` / §4.0a 由此跳转。

- **手势三件账（2026-11-28 归拢）**：`reports/d13-gesture-leniency-20261128.md`（放宽阈值后的手感与死区实测）、`reports/droidloom-osk-keypad-hide-20261128.md`（OSK 弹出与键盘自隐的证据链）、`reports/gesture-animation-feasibility-20261128.md`（动画可行性 + 上游 2023 立场）；维护者否掉「先交手势 MR」后结论仍有效，只是交付顺序变了。

### 4.1 常设项（每轮/每收尾都做，不占维度）
- **H1 资产清理** —— 正文 = `RESOURCES/README.md` §3；**2026-11-25 用户授权轮已实删 79 G**（`/tmp` 本项目 8 件 + `build/` 链接产物，`/` 82%→73%），执行记录与「明确不删」清单 = `reports/disk-cleanup-20261125.md`，取证 = `reports/tmp-forensics-20261125.md` / `reports/build-residue-verify-20261125.md`；`out-archive.py` KEEP 表同日修正（vk189/vk192 免误归档）。
- **phosh 系升级决策（2026-11-29，综合 4 lane）**：**不全量更新**。A 全对齐被 N 实测阻断（trixie 增量 `apt -s` = exit 100 / 12 条 Breaks，aptitude 首解 3 升/35 新/**66 删**；硬约束 = `Breaks: gsd<<49` + `Breaks: phosh-osk-stub`，glibc 不是门槛 max 2.39）；
  B 分层技术上可行（K：phoc 0.59 静态嵌 wlroots 0.20.2 / stevia 0.59 / gmobile 0.7.5 三件交叉编全绿）；**推荐 = phosh 留 0.46 + 按件选升（gmobile 0.7.5 最低成本、stevia 0.59 收益最大、phoc 0.59 只作设备窗实验）+ 上游化走补丁投 main**。N 的 podman 依赖真值见 `reports/phosh059-podman-feasibility-20261129.md`（18 deb 已落 `out/phosh059-sid-debs/`）；全账 `reports/phosh-upgrade-decision-20261129.md`。
- **Limbus 线（2026-11-29 定因更正 + 两轮实验）**：真判据 = AppSealing `Root_Detection=1`（ErrCode 20059）而非模拟器检测，时间线与 SIGALRM 看门狗、6 个假说裁决见 `reports/limbus-logo-exit-20261129.md`；
  prop 伪装六键全部生效但引入 PackageManager 解析副作用（已回滚）见 `reports/limbus-prop-experiment-20261129.md`；两篇合起来是 limbus 线的唯一取证件。
- **H2 完整性巡检** —— `bash scripts/check-doctor.sh`（FAIL=0）+ 镜像基线复算**必须走 O_DIRECT**（`PITFALLS #513`）+ 仓 `git fsck`；WARN 逐条归类到「本轮修 / 已登记豁免」；**reports/ 孤儿只以专职门 `python3 scripts/reports-orphan-check.py --check`（doctor §33，FAIL 级）为准，§8f 只是粗筛（只 WARN、绿了不算无孤儿）**。
- **需要物理 POR 的样本一律排在最后**（用户在机旁时一次做完）。

### 4.2 收尾轮次纪律（2026-10-23 用户定，仍有效）

- **需要物理 POR 的样本一律排在最后**（用户在机旁断电/开机时一次做完），其间只做不重启的项。
- TF 卡（G1-6/Q10）已收口出列；**Q28 补采样与 Q32 已于 2026-10-24 收口**，其余「需要 POR」项全部关闭 ⇒ 现无待取 POR 样本；判据备查 → 归档。
---


## 4.9 2026-11-29 第二批产出指针（原文逐字已下沉）

> 本节原文逐字下沉 → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §D（2026-11-29 拆分，零改写）。



### 4.10 本轮报告指针（2026-12-02 夜间轮，一行一份、附用途）

- D10 d 轮巡检读数（13.2 h 窗口、人类 10 条、需动作 7 条）：`reports/d10-monitor-20261202-d.md`
- GitLab 三条回复草稿与现状核对：`reports/gitlab-d-round-replies-20261202.md`
- 四封 Linux 上游回信草案与发/不发建议（3 封已实发，Mark Brown 并入首封）：`reports/d-round-reply-drafts-20261202.md`
