# CAMSS-HUMAN（r107 lane A）：Vijay Kumar Tumati 对 camss v2 2/2 的疑问 — 2026-12-15

> 来信 = USTC IMAP seq **14038**，`Vijay Kumar Tumati <vijay.tumati@oss.qualcomm.com>`，
> `Mon, 14 Dec 2026 19:11:15 -0800`，Subject `[SPAM] Re: [PATCH v2 2/2] media: camss: video: factor pipeline stream on/off into a helper`
> （Message-ID `<2390bf61-4e0a-4316-b147-18beac2b87b3@oss.qualcomm.com>`，In-Reply-To 我方 v2 2/2
> `<20261031041154.308030-3-xiaqinghuan@mail.ustc.edu.cn>`）。
> 原文：`out/mail-r107-camss/vijay-20261214-raw.eml`（15657 B，mailctl fetch 14038）与 `vijay-20261214-original.txt`。
>
> 产物：回信 `out/mail-r107-camss/reply-vijay.txt`（**已实发**，MID `<179730876205.3750818.10757791282486815026@mail.ustc.edu.cn>`）；
> 报备 `out/mail-r107-camss/SENT.md`；读数 `reports/artifacts/camss-r107/{gates.txt,code-evidence.txt,1.raw}`；
> v3 备料 `patches/upstream/camss-20261209/`（**未发**：`--request` 被频率闸拒，待批）。
> 说明：本报告覆盖同名旧稿（12:31 的中间稿；当时上游连接中断、v3/lore 两节尚空）。

## §0 结论（三行）

1. 来信 = **2 个待答点**（multi-RDI 并发的 start-failure unwind 行为；`media: qcom: camss:` 前缀 Nit）+ 一段「CAMSS 今天是否支持该用例」的摸索性陈述。
   判词：**第 1 点成立且 v2 确有缺口**（v2 的 start-failure unwind 会 `.s_stream(0)` 停掉 RDI0 的共享 CSIPHY/sensor）；**第 2 点成立**（前缀应改）。
2. 判定 = **需要改代码（v3）**；按 §7 回信不在 send-approval 闸内 ⇒ **回信已实发**（2026-12-15T04:26:02Z，lore 已归档）；
   **v3 补丁只备料、未发**（`send-approval.sh --request` rc=2 被频率闸拒：family:m4-camss 48 h 间隔未满 + 当日 kernel.org/arm-msm/lkml 键已用）。
3. 门：回信 `msg-style-check --reply` **GREEN** / `mail-style-audit --thread` **GREEN**；v3 三件 `msg-style-check` **GREEN**、`checkpatch --strict` **0 errors 0 warnings 0 checks**、`git apply --check` 通过（v7.3-rc7）。

## §1 来信与本地既有档案（不重推）

| 项 | 读数 |
|---|---|
| 来信 | USTC INBOX **seq 14038**，`Vijay Kumar Tumati <vijay.tumati@oss.qualcomm.com>`，`Mon, 14 Dec 2026 19:11:15 -0800`，MID `<2390bf61-4e0a-4316-b147-18beac2b87b3@oss.qualcomm.com>`，In-Reply-To = v2 2/2 `<20261031041154.308030-3-xiaqinghuan@mail.ustc.edu.cn>`；原文 `out/mail-r107-camss/vijay-20261214-raw.eml`（15657 B）+ `vijay-20261214-original.txt` |
| 同线程我方近作 | 12-03 回 Loic（`out/mail-20261203/m4c-loic-reply.txt` + `SENT.md` §2，MID `<179630866936.3175234.9569113122711398222@mail.ustc.edu.cn>`，4 条逐答）；12-14 ping（`out/mail-20261209/ping-03-camss-loic.txt` / `.send.txt`，Sent Items seq 560，MID `<179720908085.67379.6290945544189264945@mail.ustc.edu.cn>`） |
| 既有档案结论（复用，不重推） | 12-03 已答 Loic：① 走法接受；② `-ENOTUNIQ` 静默 `break`（`camss-video.c:284-285`）；③ 双 source link 属 Bryan 的 pixel-path 系列；④ 等 Bryan。12-14 ping 只问方向。**Vijay 的 multi-RDI 问题此前无人问过，是新问题** |
| 本地补丁/树 | v2 系列 `patches/upstream/m4-camss-v2-20261031/`（`BASELINE.tsv` = torvalds@v7.3-rc7，pre-image `camss-video.c 0852eb6f13`、`camss-csid.c 48459b46a9`）；本机 pristine 树：v7.3-rc7 = `~/elden-cache/trees/active/send-preflight-apply-24a19b953e2a3`（`24a19b953e2a3`），v7.4-rc6 = `.../send-preflight-apply-v7.4-base`（`a2a317968`） |

## §2 Vijay 来信逐条判词 + 证据

### 点 1（核心）：multi RDI concurrency on one CSID（sensor + CSIPHY 共享）

> "Does this cover multi RDI concurrency on one CSID, where the sensor and CSIPHY are shared? Say VFE0 RDI0 is already streaming and enabling VFE0 RDI1 then fails. Does the error path walks all the way back up, and since the CSIPHY and sensor were marked enabled by RDI0's start, will v4l2_subdev_disable_streams() call .s_stream(0) on them and stop RDI0 as well?"

**判词：v2 不覆盖；他的推演成立。** 逐层证据（树 A = v7.3-rc7 基线，树 B = v7.4-rc6 主线；命令与摘录见 `reports/artifacts/camss-r107/code-evidence.txt`）：

| 层 | 事实 | 证据（树 A 行号；树 B 行号见括注） |
|---|---|---|
| VFE | 每 `vfe->line[i]`（RDI0/RDI1/…）是**独立 v4l2_subdev**，各带 sink=0/src=1 两 pad 与自己的 video node ⇒ RDI1 的 VFE line pad 未被使能，unwind 时 `disable_streams()` 回 `-EALREADY` 被跳过 | `camss-vfe.c:2056` `msm_vfe_register_entities()`；`:2066` 循环；`:2073` `v4l2_subdev_init`；`:2092` SRC pad；`:2130` link 到 video（B: `camss-vfe.c:2053`） |
| CSID | CSID 一个 subdev，**每个 VFE line 一个 source pad**（sink=0、FIRST_SRC=1、共 5 pad）：RDI0 是 pad 1、RDI1 是 pad 2 ⇒ RDI1 pad 位未置 ⇒ `-EALREADY`，CSID 不动 | `camss-csid.h:21-23`；`camss.c:5008-5012`（`MSM_CSID_PAD_FIRST_SRC + j`）（B: `camss.c:5027`） |
| CSIPHY | 只有**一个 source pad**（sink=0/src=1，2 pad）；它的 `enabled_pads` 位由 RDI0 的 start 置上 | `camss-csiphy.h:20-22`；`camss-csiphy.c:411` `csiphy_set_stream()`（→`:309` `csiphy_stream_off()`） |
| v4l2 核心 | 使能状态按 **pad** 记（`sd->enabled_pads`），无使用者计数；`.s_stream()` fallback 在 disable 时：`if (!(sd->enabled_pads & ~BIT_ULL(pad))) ret = v4l2_subdev_call(sd, video, s_stream, 0)`（「最后一个 pad 关掉才停」）。单 source pad 的 CSIPHY/sensor 的「其它 pad」恒为 0 ⇒ **必调 `.s_stream(0)`** | `v4l2-subdev.c:2307` `enable_streams`（`:2361` `-EALREADY`、`:2368` `already_streaming`、`:2389` 置位）；`:2409` `disable_streams`（`:2462` `-EALREADY`、`:2474-2476` fallback 判据）；`:2707-2712` `is_streaming()` 回 `sd->s_stream_enabled`；`:475-504` `call_s_stream()`（B: `:2532`、`:2763`） |
| unwind 代码 | v2 后像 `camss-video.c:326` 在 start 失败时**无条件** `camss_video_subdevs_set_stream(video, false)`（从 video 节点一路走上游）；RDI1 的失败点是**第一个** subdev（VFE line），此时本次 start 一个都没使能，却会把 CSIPHY/sensor 关掉 | v2 补丁 `v2-0002-…patch`（后像行号 253-329；`-EALREADY` 忽略在 299）；树 A `camss-video.c:324-328` |
| 旧代码对比 | 旧 start error path 直接 `goto error`（只 `video_device_pipeline_stop()`，不走上游）⇒ RDI1 在 VFE 步失败时 **RDI0 不受影响**；**v2 的 unwind 是新引入的回归面**（对多 RDI 场景） | v7.3-rc7 `camss-video.c:283-291`（v2 pre-image） |
| teardown 侧 | 正常 `video_stop_streaming()` 停 RDI0（RDI1 仍在流）同样会经过 CSIPHY/sensor 的单一 source pad ⇒ 也会 `.s_stream(0)` 停掉共享 PHY/sensor；**旧 `v4l2_subdev_call(s_stream,0)` 循环也如此**（`call_s_stream` 那时 `s_stream_enabled=1`，照调 driver）⇒ 多 RDI 并发在**今天的 CAMSS 本来就不安全**，v2 没修这面也没改坏这面 | `camss-video.c:342-355`（v2 后像）；`v4l2-subdev.c:475-504` |
| 何时能走到 walk（报告备注，未写进邮件） | 若 RDI0 启动时 RDI1 的 CSID→VFE link 已 enabled，`media_pipeline` populate 会把 vfe_rdi1/video_rdi1 pad 收进同一条 pipe（`media_entity_has_pad_interdep` 默认全 interdependent，`mc-entity.c:266-281`），RDI1 的 `media_pipeline_alloc_start()` 复用该 pipe（`mc-entity.c:978-995`）⇒ 走到 subdev walk；若 link 晚使能，RDI1 populate 撞上已有 pipe 的 pad ⇒ `mc-entity.c:824-829` `-EBUSY`（早于 walk，不动 subdev） | `drivers/media/mc/mc-entity.c` 上述行（树 A） |

**回复口径**（已发）：① 「No, and the stop you describe does happen」+ 三段机制（VFE line 独立 subdev、CSID 每 line 一 pad 被跳过、CSIPHY/sensor 单 source pad 已被 RDI0 置位 ⇒ `.s_stream(0)`，RDI0 失 PHY+sensor）；② teardown 同病、旧循环也一样，本版不碰；③ 「Both go into v3: the prefix, and an unwind that only disables the pads the failing start enabled」。

### 点 2：`media: qcom: camss:` 前缀 Nit

**判词：成立。** v2 两枚 + cover 写的是 `media: camss:`；主线近期 camss 补丁统一 `media: qcom: camss:`（同线程/邻近线程例：`[PATCH 1/5] media: qcom: camss: vfe-17x: …`、`media: qcom: camss: csid-gen2: fix RDI enable bit manipulation`，`mailctl search camss` 可见）。**v3 已改**（§4）。

### 点 3：「not sure how widely this use case is used or supported with CAMSS today…」

**判词：现状 = 不真正支持并发 RDI**（见上表 teardown 行 + v2 的 unwind）；但 **link setup 确实允许**（`camss.c:5008-5012` 按 VFE line 各建一条 link；media-ctl 可同时 enable 两条 CSID→VFE line link），用户态因此可以尝试。
线上回答用「teardown of one RDI still stops the shared PHY and sensor, as the old `.s_stream(0)` loop did」覆盖，不展开 `-EBUSY` 细节。

## §3 判定与动作

- **判定：需要改代码/出新版（v3）**；但回信本身是答复（§7 不在 send-approval 闸内）⇒ 回信**实发**，v3 **只备料**、`--request` 待批。
- **回信实发读数**（详见 `out/mail-r107-camss/SENT.md`、`reports/artifacts/camss-r107/gates.txt`）：
  - `msg-style-check.py --reply out/mail-r107-camss/reply-vijay.txt` ⇒ 自有正文 10 行 / 引用 7 行 / **GREEN**（rc=0）。
  - `mail-style-audit.py --thread out/mail-r107-camss/vijay-20261214-raw.eml out/mail-r107-camss/reply-vijay.txt` ⇒ 强锚点 5 / 附和辞 0 / 感谢 0 / 过程表态 0 / **GREEN**（rc=0）。
  - `scripts/send/rate.py --check --date 2026-12-15 … --series reply-vijay-camss-20261215` ⇒ **rc=0，5 键 clear**（reply 类别按地址 ≤3/天）。
  - `~/.local/bin/send-mail-ustc.py out/mail-r107-camss/reply-vijay.txt --send` ⇒ rc=0，`已发送 OK`（22 行 / 1202 B / 纯 ASCII / 7 收件人）。
  - **MID `<179730876205.3750818.10757791282486815026@mail.ustc.edu.cn>`**（Sent Items seq 562 回读逐字相同；时间 `2026-12-15T04:26:02Z` = `Tue, 15 Dec 2026 12:26:02 +0800`）。
  - lore 回读：`mailctl.py lore linux-media <MID>` ⇒ rc=0，raw 6619 B（`reports/artifacts/camss-r107/1.raw`，sha256 `dbf6cf83…45e5f`）；页面 https://lore.kernel.org/linux-media/179730876205.3750818.10757791282486815026@mail.ustc.edu.cn/ 标题/MID/In-Reply-To 逐字正确；`mailctl lore-search` 搜索索引尚未收本封（命中线程旧件，raw 已证明归档）。
  - 台账：`rate.py --record --series reply-vijay-camss-20261215 --when 2026-12-15T04:26:02Z` ⇒ `versions/send-log.tsv` +1 行。
- 回复头部收件面 = 来信 To/Cc 原样（Vijay/Bryan/linux-media；Cc Loic/Vladimir/arm-msm/lkml），**零新增**收件人。

## §4 v3 备料（`patches/upstream/camss-20261209/`，未发）

| 件 | 内容 | 门 |
|---|---|---|
| `v3-0000-cover-letter.patch` | `[PATCH v3 0/2] media: qcom: camss: CSID power-on unwind and VFE stream handling`；版本变更 2 条（前缀；unwind 只反解本次使能的 subdev，注明由 Vijay 报告） | msg-style **OK**（8 行/3 段） |
| `v3-0001-…csid…patch` | 同 v2 1/2 内容，前缀 `media: qcom: camss:`；subject 收短为 `…unwind the power-on path with one error label`（71 字符） | msg-style **OK**；checkpatch **0/0/0**（70 行） |
| `v3-0002-…video…patch` | 前缀 + **unwind 改法**：`camss_video_subdevs_set_stream()` 只在 enable 步 `ret==0` 时记入 `enabled[]`（上限 `CAMSS_VIDEO_MAX_SUBDEVS=8`；实际链最长 5：vfe line / ispif line / csid / csiphy / sensor\|tpg），失败时只对这些 `v4l2_subdev_disable_streams()`（`camss_video_subdevs_disable()`）；`video_start_streaming()` 删除无条件二次 disable walk。RDI0 在跑时 RDI1 的 csiphy/sensor enable 回 `-EALREADY` ⇒ 不入表 ⇒ unwind 不碰它们；单流部分启动反解语义不变 | msg-style **OK**；checkpatch **0/0/0**（154 行）；`git apply --check` 通过（v7.3-rc7 pre-image） |
| `SEND.conf` | `SERIES_NAME=m4-camss-v3-20261215`、`PATCH_VERSION=3`、TO = `bryan.odonoghue@linaro.org,linux-media@vger.kernel.org`、CC = `mchehab@kernel.org,loic.poulain@oss.qualcomm.com,vladimir.zapolskiy@linaro.org,vijay.tumati@oss.qualcomm.com,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org`、`PATCH_GLOB="v3-0*.patch"` | — |
| `BASELINE.tsv` | v7.3-rc7（pre-image 与 v2 相同；post-image `camss-video.c 4da5195571` / `camss-csid.c 592c1dfc97`） | — |

**未编译**：备料阶段只跑文字/应用门；放行前请补一次 camss 模块编译。

### §4.1 编译门（r108 lane，2026-12-15T04:50Z，**PASS**）

独立树 `~/elden-cache/trees/active/camss-v3-20261215`（`tree-lease take y700-elden:r108-camss-v3`，`--base ~/elden-cache/src/geekidos-linux --sha 24a19b953e2a3`，HEAD `24a19b953e2a3` = v7.3-rc7；未污染 send-preflight 树；收尾已 `release`，rc=0）。
日志目录：`reports/artifacts/camss-v3-compile-20261215/`（`apply-check.txt`、`apply-and-post-image.txt`、`olddefconfig.txt`、`modules-prepare.txt`、`baseline-camss-modules*.txt`、`v3-camss-modules.txt`、`v3-camss-modules-W1.txt`、`compile-summary.txt`）。

| 步 | 读数 |
|---|---|
| apply 门 | pre-image blob = BASELINE.tsv（`48459b46a9` / `0852eb6f13`）；`git apply --check` v3-0001/v3-0002/累积 **rc=0**；真应用 **rc=0/0**；post-image blob = `592c1dfc97…` / `4da5195571…`（与 BASELINE.tsv 一致） |
| 配置 | 树内无 `.config`；复制 `~/elden-cache/build/daily/.config`（`CONFIG_VIDEO_QCOM_CAMSS=m`）→ `olddefconfig` rc=0 → `modules_prepare` rc=0；工具链 aarch64-linux-gnu-gcc 15.2.0-16ubuntu1（ccache）；`slots run --jobs 12 --mb 6000`（MAKEFLAGS 注入，不手写 `-j`） |
| 基线对照（未打补丁） | `M=drivers/media/platform/qcom/camss modules`：27 个 `CC [M]`（含 camss-csid.o / camss-video.o）+ `LD qcom-camss.o`，**零编译 warning**；modpost rc=2 因树无全量 `Module.symvers`（与补丁无关）→ 加 `KBUILD_MODPOST_WARN=1` 重跑 **rc=0**、`LD qcom-camss.ko` |
| v3 应用后 | 重编 camss-csid.o + camss-video.o → `LD qcom-camss.ko`（787616 B），**rc=0**，零编译 warning |
| W=1 复核 | `W=1` 下 27 个 `CC [M]` 全重编，**零额外 warning**，rc=0 |

结论：v3 两枚补丁的编译门 **PASS**（v7.3-rc7 树、camss 整模块、W=0/W=1 无 warning；基线对照同为 PASS）。未做整树链接/上机。

### §4.2 投递门预检（`send-gate check`，2026-12-15T04:53:34Z，**rc=1 / PREFLIGHT_FAIL**）

命令：`timeout -k 20 300 bash scripts/send-gate.sh check --series patches/upstream/camss-20261209 --tree ~/elden-cache/trees/active/send-preflight-apply-24a19b953e2a3 --base v7.3-rc7`（**只 check**，未 request/approve/send、未 override）。
原文 `reports/artifacts/camss-v3-compile-20261215/gate-check.txt` + `gate-check-summary.txt`；脚本 receipt = `reports/artifacts/send-gate/camss-20261209-20261215T045334Z.txt`、`reports/artifacts/send-preflight/camss-20261209-20261215T045334Z.txt`（外部 tree 事后仍 clean）。

- **preflight 段 = `VERDICT: OK`**：G1 apply 累积 2 枚 clean、G2 patch-claim rc=0、G3 checkpatch 无 ERROR、G5 msg-style 绿、G1 外部 tree 2 路径已回退 pristine。
- **卡点只在 G8 频率闸**（同 §5 读数）：`PACE family:m4-camss`（`m4-camss-v2-20261031` 记在 `2026-12-14T00:44:42Z` ⇒ 48 h 未满）+ 4 键在 2026-12-15 已用满（`family:m4-camss`, `kernel.org`, `linux-arm-msm@vger.kernel.org`, `linux-kernel@vger.kernel.org`，后三键来自 `wcn7861-bt-v5-20261208` `2026-12-15T00:43:21Z`）。`linux-media@vger.kernel.org` 窗口 1/2（12-14），不阻塞；`linaro.org`/`oss.qualcomm.com` clear。
- **最早可发窗口**：family 48 h 间隔 ⇒ `2026-12-14T00:44:42Z + 48h` = **2026-12-16T00:44:42Z = 2026-12-16 08:44:42 CST**；日限三键 `2026-12-16T00:00:00Z` 起 clear；瓶颈 = family 间隔。重试前仍须 `send-gate.sh check` 按真实 now 复跑确认。
- 实现观察（非阻塞）：preflight 内部 G8 调 `rate.py --check --from-send-sh`，SEND.sh 已退役成 shim ⇒ rc=2 按 warn 不计 verdict；真正拦下的是 `gate.sh` 自己按 `SEND.conf` 跑的频率门。

## §5 待批申请卡点：`--request` 被频率闸拒（rc=2）

```
$ bash scripts/send-approval.sh --request --series patches/upstream/camss-20261209
  PACE  family:m4-camss：同系列族 m4-camss-v2-20261031 已发过（2026-12-14T00:44:42Z）⇒ 两版间隔 ≥2 天
  ❌ 拒发：4 个频率键在 2026-12-15 已用满（family:m4-camss, kernel.org,
     linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org）   rc=2
```

- 根因：① `family:m4-camss` 48 h 间隔未满（12-14 的 ping 记在 `m4-camss-v2-20261031` 名下，`2026-12-14T00:44:42Z`）；② 今日 `2026-12-15T00:43:21Z` 的 `wcn7861-bt-v5-20261208` 已用 `kernel.org`/arm-msm/lkml。
- 副作用：**无**（`versions/send-approvals.tsv` 无 camss 新行；未生成 `out/mail-20261215/APPROVAL-REQUEST.md`——08:43 那份属 wcn7861 批次）。
- 未用 `--override-reason` 绕过（无「对方要求加快/急修」理由；Vijay 来信 11 天间隔、已回信解释）。
- 下一步：最早 **2026-12-16T00:44Z** 之后，父会话/用户：
  `bash scripts/send-gate.sh check --series patches/upstream/camss-20261209`（需 pristine 树/`--base`；check 会把 receipt 写到 `reports/artifacts/send-gate/`，不在本 lane 写面）
  → `request` → `approve --by <user>` → `send --dry-run` → `send --yes`。

## §6 复跑命令

```sh
cd /home/xuqianhui/y700-elden
# 取信 / 归档
python3 scripts/mailctl.py --account ustc show 14038 | tail -60
python3 scripts/mailctl.py lore linux-media 179730876205.3750818.10757791282486815026@mail.ustc.edu.cn
# 回信门
python3 scripts/msg-style-check.py --reply out/mail-r107-camss/reply-vijay.txt
python3 scripts/mail-style-audit.py --thread out/mail-r107-camss/vijay-20261214-raw.eml out/mail-r107-camss/reply-vijay.txt
# v3 门（v7.3-rc7 树）
A=~/elden-cache/trees/active/send-preflight-apply-24a19b953e2a3
python3 scripts/msg-style-check.py patches/upstream/camss-20261209/
for p in patches/upstream/camss-20261209/v3-000[12]*.patch; do perl $A/scripts/checkpatch.pl --no-tree --strict - < "$p"; done
# v3 待批（等 2026-12-16T00:44Z 后）
bash scripts/send-approval.sh --request --series patches/upstream/camss-20261209
```

## §7 残余风险 / 缺口

1. **v3 编译门已补（PASS，§4.1），仍未上机**：v7.3-rc7 独立树上 camss 整模块 `M=` 编过（基线对照 + v3 后 rc=0，W=0/W=1 无 warning）；局部 `M=` modpost 因树无全量 `Module.symvers` 用 `KBUILD_MODPOST_WARN=1` 通过（非代码问题），未做整树链接。本机没有双 RDI 并发的用户态管线可复现，故「v3 后 RDI0 不受影响」是代码级推演（证据见 §2 表 + `code-evidence.txt`）。
2. **v3 只修 start-failure unwind 一面**；teardown 时停一条 RDI 仍会停共享 CSIPHY/sensor（旧代码亦然）。真正支持多 RDI 并发需 CAMSS 侧按 subdev 计数（或实现 `.enable_streams()/.disable_streams()` 并处理单 source pad 多使用者），**不在本系列范围**；回信已明说未改。
3. **`--request` 未落 pending 行；`send-gate check` 预检已做（§4.2）**：preflight 全绿、仅频率闸红；最早可发窗口 **2026-12-16T00:44:42Z（08:44:42 CST）**，届时先 `send-gate.sh check` 复跑 → `request` → `approve --by <user>` → `send --dry-run` → `send --yes`；期间若线程有新回复需复看。
4. 主线 `v7.4-rc6` 的 `camss-vfe.c` 已把 `vfe_reset` 挪到 `stream_count==0` 才做（v7.3-rc7 是每 line `vfe_disable` 都 reset）——VFE 侧正朝多 line 流走；**共享 CSIPHY/sensor 的问题在主线更值得讲清**，但本报告不改 TASKS/对方系列。
