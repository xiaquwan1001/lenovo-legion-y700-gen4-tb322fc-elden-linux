# 待人工 / 待外发 / 待设备清单（2026-12-04 第九轮收口时点）

> **2026-12-04 第十轮（07:5xZ）更新**：C2 核销（T101 已于 12-03 结项）、D3 裁定保留、D4 复探仍 unknown；本轮另修 4 条门红（`scripts/README.md` 过期 / `updates/novatek_ts_csot_3k_fw.bin` 未记账 / `§42` 单次假红（现 6/6 复跑绿，不可复现，按既有绿口径记） / `HISTORY` 落后）⇒ **全量门仅剩 `05-vk` 一族（lane B 在收）**。
>
> **2026-12-04 06:3xZ 更新**：§A 三条已按用户「全部按推荐做，允许外发」执行完（M1-U6 撤回信 MID `<179636582424.1319810.274845245692270149@mail.ustc.edu.cn>`、fd.o #343 描述 178 词 + note `3830979`、T105 八条决策落字）；全账 `archive/20261219-reports-old/outbound-20261204-b.md`。
>
> 取代 `archive/20261219-reports-old/pending-approvals-20261203.md` 作为当前一页；只列**需要人点头**、**需要外部动作**或**需要设备窗**的项。
> 能机检且无风险的一律已做（本轮做完的见 §E）。口径真源 = `TASKS/NEXT.md` §4.0/§4.0a、`TASKS/UPSTREAM.md` §7、`versions/send-approvals.tsv`。

## A. 需要你裁决（挡住下游）

| # | 裁决点 | 选项 | 建议与依据 |
|---|---|---|---|
| A1 ✅ | **（已执行 2026-12-04T06:30Z）M1-U6 `q6v5_pas` DTB firmware** 与 Gopikrishna Garmidi 2026-11-27 的 hunk **撞车**（语义相同、`state=new`、0 回帖） | ① 撤回我方 v1 + 给他一封认收信；② 合流（我方向他系列挂 Reviewed-by/signed-off 补位）；③ 维持等 | **建议 ①**：重复件在 arm-msm 只会被当噪声（`PITFALLS #813` 前车）；备料 `out/mail-20261129/` 与 `archive/20261219-reports-old/upstream-backlog-audit-20261129.md` 已齐 |
| A2 ✅ | **（已执行 2026-12-04T06:31Z）fd.o `wayland-protocols#343`**：`RAOF` 质疑「为何牵连合成器」+ `agx` 指描述链接 404 + `nav-back` 事件 vs 手势两分法 | ① 按 `archive/20261219-reports-old/wayland-343-redescription-20261203.md` 改描述 + 回帖；② 只回帖不改描述；③ 暂不回 | **建议 ①**：描述改完后「牵连合成器」的质疑自然消解（该报告已把二分法写清）；属 issue 评论，不在补丁闸内 |
| A3 ✅ | **（已执行）T105 六条先决决策落字**（③Vulkan WSI ④MediaCodec ⑤WebView ⑥多进程 ⑦沙箱 ⑧GPL 分发） | 逐条 `同意 / 改` | 草案依据实测：Vulkan 建议「不做自研 WSI、GLES-only 先算达标」（`sample_unity` 崩在 ATL `bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR`）；沙箱建议 bwrap（Flatpak 会丢 DBus 拉起，`ATL main.c:304`）；WebView 建议判据跑 `ATL_UGLY_ENABLE_WEBVIEW` 双档 |

## B. 纯外发（政策放行即可发；本表跟踪，不逐条等批准）

| # | 件 | 触发 | 现状 |
|---|---|---|---|
| B1 | A2 battmgr 第二封 ping | **2026-12-09 起**且线程仍无人类回 | 草稿 `out/mail-20261203/ping-a2-battmgr.txt` |
| B2 | P3 gamma LUT 第二封 ping | 同上 | `ping-p3-gamma-lut.txt` |
| B3 | aw86927 ping | **2026-12-10 起**且 v4 线程无人类回；**先查 Lee Jones 11-27 起的 10 连发是否已覆盖我方改动** | `ping-aw86927.txt` |
| B4 | elden DTS v10 ping（不发 v11） | **2026-12-10 起**且 `qcom.yaml` 仍 0 个 `elden` | `ping-elden-dts-v10.txt` |
| B8 | panel core **v4**（`patches/upstream/drm-panel-failed-state-v8-20261204/`，已备料、四道门绿） | **等维护者答复**（2026-12-04T09:04:59Z 回信问「v4 还是 follow-up」）；答复=要 v4 才 `--request`→核对→`--approve` | `patches/upstream/drm-panel-failed-state-v8-20261204/README.md` |
| B9 | fd.o `#343` **Draft MR**（XML 草案已备：`patches/upstream/wayland-nav-343-20261204/`） | **等 ack**（note `3831233` 问的两点：前缀、availability 归属层）；ack 后建 MR | `patches/upstream/wayland-nav-343-20261204/README.md` |
| B5 | droidloom `#58` / `#83` / `#74` / `#69` / `#79` 回复 | 拿到 55/57/59 读数后（`#67` 已于 12-04 评论 `7402031127`） | 要点 `archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md` |
| B6 ✅ | stevia `#127` cleanup MR | **已完结**：MR = `!348`（就是这件，不是「后继」），作者 `xuqianhui1001`、−19 行、`merged 2026-12-04T07:46:39Z` by `marge-bot`；合并后远端分支已删（2026-12-04T09:0xZ） | `archive/20261219-reports-old/stevia-127-cleanup-mr-20261203.md` |
| B7 | nt36536 v5 | **不重投**：Krzysztof 12-02「I drop your patches from DT Patchwork」⇒ 冷却期 | 已回信认收 |

## C. 需设备 / 凭据

| # | 项 | 缺什么 |
|---|---|---|
| C1 | **T104 droidloom 57/58/59 全挂**（`Android boot phase` 停住，55 正常） | 阻塞点在**上游 base 代次**（至今仅 `0.1.0-49`）⇒ 本机不改、等上游；已投 `denialwm/droidloom#67` |
| C2 ✅ | **（本条已过期，2026-12-04 第十轮核销）T101 LTS 7.2 重放件 DRM 不起** —— 12-03 16:5x 已成对件上机结项（`card0-DSI-1 connected`、`msm_dpu`=10、**人眼 PASS 无竖带**，trial `20261203T090006Z-t101-dsc-lts72-20261203`） | 无需动作；同轮 lane A 另把遗留假前提「`88e8000` PHY 未 match」否证（`archive/20261219-reports-old/t101-lts72-qmpphy-gap-20261204.md`），`TASKS/next/T101.md` 已加「前提纠正」节 |
| C3 | 人手验收类：`T36`（3 项）、`T44`/`T49`/`T55`（真手指 ⌫/输入法）、`T51`（真装真卸）、`T90`（电源键按键） | 你的手；脚本与件都已就位 |
| C4 | `T82` 剩余：`0002` 已裁「不做」；`0003`+`0004` 成对已上机 PASS；`0001` 冷起已 GOOD | 结论已齐，仅台账收口 |

## D. 门债（本轮新增/暴露，已登记未修）

| # | 项 | 现状 | 处置 |
|---|---|---|---|
| D1 | `05-vk.sh` 全量档 **20 条 FAIL** | 18 = `uts_dup*` 命名硬错（今日新编件：`lts72-*` 8 / `t82-*` 7 / `m3v5-*` 2 / `vk183` 1）；1 = 源树缺失未登记（`t82*` 不在 `versions/kernel-src-archive.tsv`）；1 = 身份表 `C=1`（现扫盘不含 22 个仍在表内的名字） | 18 条需按命名规则重编/改名；1 条补登记；1 条需退役登记或重出镜像（**禁用无参 `vk-identity.py`**） |
| D2 | `05-vk.sh` **不在 FAST 档** | `check-doctor --fast` FAIL=0 与 vk 门无关 | 已在 `INDEX.md` §0 ⑨ 写明口径；是否把 05-vk 拆成「快扫/全扫」另立项 |
| D3 ✅ | `wt/t84-rotation-suggest` 待重审 warn | **裁定：保留，WARN 为设计内**（该行登记的是本仓主 `.git` 的 worktree + `main`，每提交必过期；`scripts/rotate-suggest-test.sh` 正在用它当 T84 机测源，不能删；§38 已白名单降 WARN） | 不再追；要消 WARN 只能改门语义（会撞 §38 自己的反例夹具），不做 |
| D4 🟡 | `coresight@lists.linaro.org` 订阅 unknown warn | 2026-12-04 复探 `scripts/mail-sub-check.py --verify`：HyperKitty 本人搜索 0 条 ⇒ 仍无判据（**pending 在 moderator 队列**，12-02 已发催批信 MID `<20261202014243.4150198-1-…>`） | 诚实保留 unknown（pending ≠ confirmed）；拿到 Welcome 回执或本人归档命中后再改 |

## E. 本轮（2026-12-04 第九轮）已做完，不需你动

| # | 事项 | 结果 |
|---|---|---|
| E1 | **T103 结项** | preflight G1 树改由系列 `BASELINE.tsv.tree_ref` 推导（不可判 ⇒ rc=2），`--self-test` 5/5 + 三反例实测 |
| E2 | **panel core v3 已发**（`[PATCH v3]`，04:03:32Z，patchwork `15052888`） | sashiko 1 条 `[Low]` 判真但纯 doc/措辞 ⇒ **裁决折叠进 v4**（不为 bot Low respin），台账 `b139208a0a19cd02` 已记 |
| E3 | **云盘归档入账** | 109 件登记 `offsite:`（`versions/offsite-archives.tsv` + retired 表），`05-vk` FAIL 21→20，四处文档改对（原先全写「本地在盘」） |
| E4 | **`:0` 泄漏机检门** | `scripts/doctor/45-user-display-leak.py`（A `/proc` 运行时 + B 静态扫描，`--self-test` 17/17，阴性控制实测会红），接 `check-doctor` ALL+FAST |
| E5 | **T105 P1** | 夹具 `scripts/atl-run.sh` + 6 枚真实 APK 分阶段读数 + 真墙三处定位 |
| E6 | **仓库精简** | 删 `out/sysroot-trixie-arm64.dirty-20261129`(1.2 G) + 归档后删 3 个日志目录(404 M→117 MB zst)；`out-status --check` rc=0 |
| E7 | **通信/机器人评审双常设** | D10 d 轮（窗 2 h 57 min：人类 7 封但全非我方 To/Cc、人类 note 0）、bot 全扫 61 目标 / 登记后未处理 0 |
