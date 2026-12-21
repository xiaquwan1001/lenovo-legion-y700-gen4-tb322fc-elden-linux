# CAMSS-GJORGJI（r111 MAIL-GJORGJI lane）：Gjorgji Rosikopulos 的 streams API 回复 — 2026-12-15

> 来信 = USTC INBOX seq **14094**，`"Gjorgji Rosikopulos (Consultant)" <gjorgji.rosikopulos@oss.qualcomm.com>`，
> `Tue, 15 Dec 2026 10:37:39 +0200`，Subject `[SPAM] Re: [PATCH v2 2/2] media: camss: video: factor pipeline stream on/off into a helper`，
> Message-ID `<16b8daf4-577d-48bc-97fc-80d46a31422a@oss.qualcomm.com>`，In-Reply-To 我方 12-15 回 Vijay 的 MID
> `<179730876205.3750818.10757791282486815026@mail.ustc.edu.cn>`。原文：`out/mail-r111-gjorgji-20261215/incoming-14094.eml`
> （10595 B）+ `incoming-14094.txt`（1713 B）。
>
> 回信：`out/mail-r111-gjorgji-20261215/reply-gjorgji.txt`（**已实发**，MID
> `<179732818987.2283109.9290228283533765433@mail.ustc.edu.cn>`，2026-12-15T09:49:49Z）；报备 `out/mail-r111-gjorgji-20261215/SENT.md`；
> 门/证据 `out/mail-r111-gjorgji-20261215/{gates.txt,thread-evidence.md}`、`lore-gjorgji-series/`、`lore-archive/`。
> 上轮背景：`reports/camss-human-20261215.md`（只读，不改）。

## §0 结论（四行）

1. **他来信说的 v3 尚未投递**：链接指向的是 `[PATCH RESEND v2 00/12]`（2026-11-25，12 枚）；
   2026-12-15T09:34Z 核 lore，Gjorgji 的 12 枚系列截至 12-15 无 v3（其 12 月其余帖子为回帖，非该系列 v3；首查 `d:20261201-` 过滤曾误写「只有本封」，已按 reviewer P2 订正）。v2 现在是 per-SoC `streams_enable`
   仅开 SM8250/SA8775P/SC7280；"去掉 legacy、全 target 用 stream API" 只是邮件里的计划（11-25 与 12-03 两次自述）。
2. **他的 streams 方向确实解决 Vijay 的两面**（start-failure unwind + 停一条 RDI 的 teardown），机制在 06/12 CSID
   `enabled_sink_streams` / `csid_sink_streams_in_use()` 与 04/12/08/12 的自回滚；**但**前提是目标 SoC 走 streams 路径，
   且 mainline v7.4-rc6 的 V4L2 streams API 仍是 `static bool v4l2_subdev_enable_streams_api = false`
   （`v4l2-subdev.c:59`；S_ROUTING 1073/1097 回 `-ENOIOCTLCMD`，QUERYCAP 717 剥 STREAMS cap）——他的多 VC media-ctl
   路由测试需要改树把这个 bool 翻成 true（其 cover 自认）。
3. **与我们 v3 备料的关系**：他的 09/12 改写 `camss-video.c` 的 `video_start_streaming`/`video_stop_streaming`，
   pre-image 与我们 v3-0002 **逐字相同（`0852eb6f1315`）** ⇒ 直接冲突，且 v3 全 target 化后 0002 整段被取代。
   我们的 v3-0001（`csid_set_power()` 泄漏）他系列不碰，在 v7.4-rc6 上 bug 仍在（`:697-699`，`return ret` 在 `:698-699`），仍独立成立。
4. **动作**：回信**已实发**（GREEN/GREEN/rate clear/lore 已归档/Sent Items seq 564 回读）；**v3 未发、未改**，
   建议 hold v3-0002、v3 只留 0001（详见 §5 与 `out/mail-r111-gjorgji-20261215/v3-rework-plan.md`）。

## §1 来信要点（逐句核对原文）

| 他的句子 | 核实 |
|---|---|
| "Stream stream api support address this issue. And i think is proper way to move forward. I plan to remove legacy support and enable stream api in all the targets." | 方向与 11-25/12-03 自回帖一致（drop `streams_enable`、streams 默认）；v2 尚未改（仍带 flag + 3 SoC） |
| "Please check my patchseries, the v3 will be posted soon: https://lore.kernel.org/all/20261125182326.2767771-1-…" | **该 URL 是 RESEND v2（11-25）**；v3 未在 lore（§2） |
| "Concurrent streaming and routing on one CSID with multiple VC was tested and verified." | 测试证据 = RB8/SA8775P TPG 1/2/3 VC（cover）；他给 Hitesh 的 SC7280 实测是「单输出单流、覆盖 MAX9296A 双相机，不同 VC 共享输出不在内」（11-26 Hitesh 自述）；多 VC 路由需用户态 `-R`，受 `v4l2_subdev_enable_streams_api` 门控（§2） |

## §2 他的系列在 lore 的实际状态（判词依据，不据一句话下结论）

- `lore-query.py "…?q=f:gjorgji.rosikopulos@oss.qualcomm.com+d:20261201-"` ⇒ 仅今天这封来信；**无 v3**。
- 系列 = `[PATCH RESEND v2 00/12] media: qcom: camss: add V4L2 subdev streams API support`，2026-11-25 18:23Z，
  linux-media + arm-msm，Cc Bryan/Mauro/Loic/Vladimir/lkml/Hitesh/Atanas/Jigarkumar。12 枚：01 CSID gen3 multi-VC 修、
  02 pad-to-port helper、03 `streams_enable` flag、04 CSIPHY、05 CSID configure_stream per-port、06 CSID subdev、
  07 TPG、08 VFE、09 camss-video、10–12 SM8250/SA8775P/SC7280 开 streams。原件在
  `out/mail-r111-gjorgji-20261215/lore-gjorgji-series/`（共 9 个 raw：7 枚 v2 补丁 + 2 封 12 月回帖）。
- 状态：Hitesh 11-26 给过 SC7280 Tested-by；Gjorgji 11-25 19:09 与 12-03 18:01 自述计划去 flag、streams 默认；
  **未有维护者 review/Review-by 线程**；v3 只是「soon」。
- 关键代码（树 `~/elden-cache/trees/active/send-preflight-apply-v7.4-base`，v7.4-rc6）：
  - `v4l2-subdev.c:59` `static bool v4l2_subdev_enable_streams_api;`（无 module_param）；
    `:717` streams cap 剥除；`:1073/:1097` G/S_ROUTING `-ENOIOCTLCMD`；`:1190` S_CLIENT_CAP 清 STREAMS；
    `:2363` `v4l2_subdev_enable_streams()` 本身不查 flag（内核内部可用默认路由工作）。
  - `camss-video.c` 在 v7.3-rc7 与 v7.4-rc6 都是 `0852eb6f1315`；09/12 的 diff 头 `0852eb6f1315..7f7212996c4a`；
    我们 v3-0002 `0852eb6..4da5195` ⇒ **同两函数硬冲突**。
  - `camss-csid.c` v7.4-rc6 blob `51f20907ffde`；`csid_set_power()` `:680`、`:693` `parent_dev_ops->get()`、
    `:697` `pm_runtime_resume_and_get()` 失败 `:698-699` `return ret` 不 put 父设备（我们 0001 修的 bug 仍在）。他的 05/12 在
    `:783` `csid_set_stream`，06/12 在 `:1432+` 注册/ops —— 不重叠；他的系列无该泄漏修复。

## §3 技术判词：他的 streams 设计是否真解决 Vijay 的两面？

| Vijay 场景 | 他的 streams 路径（06/12 + 08/12 + 04/12 + 09/12） | 判词 |
|---|---|---|
| RDI0 在流，RDI1 start 失败 | 09/12 只对直连 VFE line 调一次 `v4l2_subdev_enable_streams()`；08/12 VFE line 先开本地再调 CSID（失败则 `vfe_disable()` 并返回）；06/12 CSID 把 source pad 映射到 sink stream，`propagate_mask = sink_streams & ~csid->enabled_sink_streams` ⇒ RDI0 已持 sink stream 时 RDI1 **不再向上**（不碰 CSIPHY/sensor）；失败只回滚自己 `hw_ops->configure_stream(..., NULL, 0)` + `enabled_ports`/`enabled_sink_streams`；04/12 CSIPHY `enabled_streams` 首次才开 lane、只对未活动流 propagate，失败回滚 | **解决**（前提：该 SoC 走 streams 路径）。VFE fail 在本地最先，无上游副作用；CSID fail 只撤自己端口；CSIPHY/sensor failure 不会残留半开状态 |
| 停一条 RDI（RDI1 仍在流） | 06/12 `csid_pad_disable_streams()` 先算 `csid_sink_streams_in_use()`（遍历其它 source pad 的 `enabled_ports` 反译），只有无其它 pad 使用才向上 `v4l2_subdev_disable_streams()`；04/12 只有 `enabled_streams==0` 才 `csiphy_streams_set_stream(0)` | **解决**（同上前提） |
| v2 现态边界 | v2 只有 3 个 SoC 开（SM8250/SA8775P/SC7280）；其它 target 仍 legacy + v2 的 legacy fallback **未修 start-failure unwind**（`video_start_streaming_legacy()` 失败仍 `goto error` 不反解已开 subdev；`video_stop_streaming_legacy()` 首个失败即 `return ret`） | v3 若真去掉 legacy 则这两条无关；若保留 legacy fallback，legacy 面仍需我们的 0002 思路 |
| 独立于 his 系列的风险 | `v4l2_subdev_enable_streams_api` 默认 false：用户态 `media-ctl -R`/G_ROUTING 不可用（`-ENOIOCTLCMD`），QUERYCAP 不带 STREAMS cap；他 cover 自述测试要先把该 bool 置 1。**"全 target 默认 streams" 落到主线需先解决这个实验开关**（v4l2 core 补丁或其它机制，他 v3 是否带未知） | 未证实/待他答（已写进回信问） |

## §4 与我们的 v2/v3 的关系（判词）

- **v3-0001**（`media: qcom: camss: csid: unwind the power-on path with one error label`）：修
  `csid_set_power()` 在 `pm_runtime_resume_and_get()` 失败时漏 `parent_dev_ops->put()`；与 streams 方向正交
  （他知道的 06/12 不碰 `csid_set_power`），v7.4-rc6 上仍在；`git apply --check` 在 v7.3-rc7 与 v7.4-rc6 均 OK。
- **v3-0002**（`video: factor pipeline stream on/off into a helper`）：走 legacy `.s_stream()` 回退路径、修 start-failure
  unwind 只反解本次使能。与 09/12 同文件同两函数同 pre-image ⇒ **冲突；v3 全 target streams 后整段被取代**。
- 结论：不改既有备料文件；**建议 v3 改版 = hold 0002，仅保留 0001（1/1）**；若 Gjorgji v3 拖住或放弃，0002 可按
  领导（Loic）建议的原始动机重发（届时需按其新结构 rebase）。

## §5 动作与回执

1. **回信已实发**（回信不属于补丁审批闸；reply 类别只按地址 ≤3/天）：
   - 草稿 `out/mail-r111-gjorgji-20261215/reply-gjorgji.txt`（自有 12 行 / 引用 6 行 / 26 行 1363 B / 纯 ASCII）。
   - 门：`msg-style-check.py --reply` **GREEN**（rc=0）；`mail-style-audit.py --thread incoming-14094.eml` **GREEN**
     （rc=0，强锚点 14，附和/感谢/过程表态 0）；`send/rate.py --check --date 2026-12-15 --series reply-gjorgji-camss-20261215`
     **rc=0**（5 键 clear；oss.qualcomm.com 今日 2/3）。
   - 实发：`~/.local/bin/send-mail-ustc.py … --send` ⇒ rc=0 `已发送 OK`（2026-12-15T09:49:49Z）；
     **MID `<179732818987.2283109.9290228283533765433@mail.ustc.edu.cn>`**；Sent Items **seq 564** 回读逐字相同；
     lore 归档成功（`lore-archive/reply-gjorgji-archived.raw`，6969 B / 121 行，sha256
     `bccf1729810231e6e27ec0f83a2214d285f837b8cbd73efe1ef94f687e7b5fb0`；首次取件时索引未收，45 s 后重试命中）；
     `rate.py --record --when 2026-12-15T09:49:49Z` 追加 `versions/send-log.tsv` 1 行。
   - 收件面 = 来信原样（To 4 / Cc 4，零新增）；逐条回应他的三段 + 一个具体问题（v4l2 core 开关）+ 我方 v3 改版通报。
2. **v3 补丁未发、备料未改**：`patches/upstream/camss-20261209/` 保持 r107 状态；父会话按 §5.1 决策
   （`out/mail-r111-gjorgji-20261215/v3-rework-plan.md`）。
3. 未 `git commit`；未碰设备；未改 `TASKS/**`、`INDEX.md`；未动其它 lane 写面。

## §6 残余风险 / 缺口

1. **v3 是否真发/改成 1/1 需父会话定**：本 lane 未改 `patches/upstream/camss-20261209/`；若要发 1/1，
   `SEND.conf`（`PATCH_VERSION`/`PATCH_GLOB`/cover）与 receipt 指纹要重做，并等 2026-12-16T00:44:42Z 后
   `send-gate.sh check → request → approve --by <user> → send --yes`。
2. **Gjorgji v3 未发布**：上面的「解决」判词基于 lore 上的 RESEND v2 原文；v3 改了 03/12（去掉 flag）后的具体形态未知，
   尤其是否打开 `v4l2_subdev_enable_streams_api`（回信已问，等答）。
3. **多 VC 路由的真实用户态可用性未在主线验证**：受实验开关限制；本机无 camss 硬件，判词基于代码与 lore 证据（未上机）。
4. 若 Gjorgji v3 长期不投：我们的 0002 仍有效（legacy 路径的 start-failure unwind 缺口仍在 v7.4-rc6），可按 §5.1 恢复。

## §7 复跑命令

```sh
cd /home/xuqianhui/y700-elden
cat out/mail-r111-gjorgji-20261215/incoming-14094.txt
# lore 他的 v2 系列状态（只读）
timeout -k 10 90 python3 ~/.local/bin/lore-query.py "https://lore.kernel.org/all/?q=f:gjorgji.rosikopulos@oss.qualcomm.com+d:20261201-"
# 回信门
python3 scripts/msg-style-check.py --reply out/mail-r111-gjorgji-20261215/reply-gjorgji.txt
python3 scripts/mail-style-audit.py --thread out/mail-r111-gjorgji-20261215/incoming-14094.eml out/mail-r111-gjorgji-20261215/reply-gjorgji.txt
# 归档复核（已收）
python3 scripts/mailctl.py lore linux-media 179732818987.2283109.9290228283533765433@mail.ustc.edu.cn -o /tmp/recheck
# v3 适用性（只读 check）
T4=~/elden-cache/trees/active/send-preflight-apply-v7.4-base
git -C $T4 apply --check "$(realpath patches/upstream/camss-20261209/v3-0001-media-qcom-camss-csid-unwind-the-power-on-path-wi.patch)"
```
