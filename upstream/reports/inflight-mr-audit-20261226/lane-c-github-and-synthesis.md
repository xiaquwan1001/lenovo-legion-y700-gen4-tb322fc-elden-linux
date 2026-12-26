# Lane C — GitHub PR 在途审计 + 全仓在途线索复核 + 跨 lane 汇总（2026-12-26，只读）

> 范围：本文件只做三件事 —— ① GitHub open PR/issue 现查审计（作者=本账号）；② 全仓在途线索复核（找出 `upstream/versions/upstream-watch.tsv` 未覆盖的在途 MR/PR/issue，含其它 host）；③ 跨 lane 统一风险口径 + 「!838 类整改前先自查」优先级清单 + 未证实/需上机清单。
> Lane A/B 报告路径 `upstream/reports/inflight-mr-audit-20261226/lane-a-*.md`、`lane-b-*.md` **本轮尚未生成**（目录不存在），故本文件不引用 A/B 结论；gitlab MR 的 diff 级审计仍由 A/B 负责，本文件只给出状态枚举与优先级（明确标注「仅状态枚举，未做 diff 审计」的项）。
> 全程只读：未改代码/补丁/MR/远端/设备，未打印 token，只新增本报告文件。

## 0. 数字结论（先数字）

- **本轮审计范围（GitHub，作者本人）**：`xiaquwan1001` 名下 open PR 共 **31** 条（跨 16 仓）；其中属于本项目上游的 **2** 条（`linux-msm/hexagonrpc #31`、`linux-msm/audioreach-topology #99`），另 29 条为非本仓个人项目 PR（只计数，不逐条 diff 审计）。两条本仓 PR 均已完成 **diff（全量 patch）/commits/reviews/review threads/issues comments/checks/Actions runs/branch 状态** 现查。
- **命中风险**：`hexagonrpc #31` 命中 **R1+R2+R3+R4+R5（全中）**，其中 **P0 级**问题 = 12-24 评论声称「Reworked the series」+「On device (TB322FC, PR head)」，但 **PR/fork head 仍为 7eeb885（12-21 旧代码），重构 72e90cb 未 push**；`audioreach-topology #99` 命中 **R1（上游源码夹中文注释）+R2（备用第二路）+R4（dirty/落后 main 41 提交/CI 0 运行）+R5**。
- **全仓在途线索复核**：按 4 个 host 现查「作者本人 open MR」得 **gitlab.gnome.org 6 / gitlab.freedesktop.org 0 / gitlab.com 9 / salsa 0 = 15 条 open MR**，而 `upstream-watch.tsv` 只覆盖其中 **6 条**（phoc!838、phosh!2018、pms!418、stevia!350、atl!383、mobian1/droid-juicer!46）——**tsv 未覆盖 9 条：phoc!829、GNOME/gtk!10837、ATL !368/!369/!373/!374/!375/!376/!379**，其中 `phoc!829` 有 guidog 12-15 六条评审意见且承诺 rework 未落地（最需先自查）；`GNOME/gtk!10837` 是 ready 的 open MR（tsv note 仍写「仓内无证据未采用」）。另 GitHub open issue 里 **`hexagonrpc #33`（我方 12-24 新开，0 评论）不在 tsv**；audioreach-topology 在 tsv **整行缺失**。
- **`upstream-watch.py --check --json`**（2026-12-26 跑）：rc=10，checked=18 / actionable=6 / error=0 / skipped=3；github 三项 `droidloom-issue130`(issue closed)、`gtk4-layer-shell-134`(open)、`hexagonrpc-pr31`(pr#31 open)。
- **需上机实测/未证实项**：8 条（见 §7）。

---

## 1. 统一风险分级口径（跨 lane，对齐 guidog 2026-12-25 两条 note）

**基准原文（phoc !838，2026-12-25）**
- note `2976364` guidog：「unrelated indent changes (remember what we talked about on the Phosh side)?」
- note `2976365` guidog：「…but you also change behavior. I'd make the MR really about one thing only: making transactions per output.」

**R 类定义与判据（可机械核对）**

| 类 | 口径 | 判定证据位点 |
|---|---|---|
| R1 | diff 夹带无关缩进/空白/格式/类型/注释重排（如 `gint64→int64_t`、列对齐、空行、花括号、纯风格 list 重写） | `diffs` 逐 hunk；纯空白/等价改写行；与功能无关文件的 1 行 `malloc→calloc` 之类 |
| R2 | 范围不聚焦：同一 MR/同一 commit 混「行为改动 + 机械重构 / 多主题」 | commit 拆分与 hunk 主题聚类；「one thing only」判据 |
| R3 | review 未闭环：维护者已提意见未回复/线程未 resolve/最新维护者表态未实质处理；commit message/trailer/AI 披露问题（含**描述/评论与已推送代码不符**） | review threads `isResolved=false`、最新非我方 note、commit trailers（Signed-off-by/Assisted-by） |
| R4 | CI 失败或 `action_required`/未运行被当通过、Draft 与就绪度不符、分支过时/rebase 冲突、`mergeable=false/dirty` | check-runs / workflow runs、`draft`、`mergeable_state`、`behind_by`、`blocking_discussions_resolved` |
| R5 | 行为改动无上游背书/与维护者口径冲突；需上机实测但未证实（或被说成已验证） | 行为 diff 语义、维护者口径、上机证据与声称是否一致 |

**跨 lane 严重度（整改优先级用）**
- **P0（发布前必须先改，成本极低）**：对外声称与已推送 diff/PR head 不一致（R3/R4 交叉）、维护者最新明确不满且未实质回应/线程未 resolve。
- **P1（低到中成本即可自查/整改）**：R1/R2 命中、`dirty`/落后/rebase、CI 未跑或 failed 未处理、Draft 与状态不符、上游源码夹非英文注释/无依据的备用路径。
- **P2（等维护者/持有观察）**：已有维护者互动且无新动作、等设计回复/等回复，按现状持有即可。

---

## 2. GitHub open PR 逐条审计（项目上游，作者=本账号）

账号确认：`GET https://api.github.com/user` → `login=xiaquwan1001`（id 205101505，Qinghuan Xia）。
枚举：`GET /search/issues?q=author:xiaquwan1001+type:pr+is:open` → total **31**（跨 16 仓；分仓：bi-box/Median 7、Redminote11tech/kirin-tool-linux 4、GopeedLab/gopeed 3、KIYI671/AhabAssistantLimbusCompany 3、nicobailon/pi-subagents 2、mkckr0/audio-share 2、linux-msm/audioreach-topology 1、linux-msm/hexagonrpc 1、其余 8 个非本仓个人项目仓 8）。**本仓上游只有 2 条**：

| MR/PR | 作者 | 状态/Draft | head | 变更量 | CI/checks | 维护者互动 | 命中风险 | 建议动作 |
|---|---|---|---|---|---|---|---|---|
| `linux-msm/hexagonrpc #31` [URL](https://github.com/linux-msm/hexagonrpc/pull/31) | xiaquwan1001 | open / **ready(非 Draft)**；created 11-27T02:14:39Z，updated 12-24T08:10:05Z；mergeable=True / **mergeable_state=unstable** | `writable-overlay` 7eeb885ebd5c（fork 同 sha，12-21 起未变） | 8 commits / 14 files / +1411 −82 | DCO success（12-21T02:37:30Z）；**Build+test 全部 `action_required`（run 50715563195，12-21T02:37:33Z，从未真正跑）** | flamingradian（review 11-28 + 评论 12-23）、gabin8（12-20）、beebono（12-19） | **R1 R2 R3 R4 R5（P0）** | 先 push 重构 72e90cb 或更正 12-24 评论；resolve 线程 4728000684；请求 Build+test 审批跑一次；更新 PR body |
| `linux-msm/audioreach-topology #99` [URL](https://github.com/linux-msm/audioreach-topology/pull/99) | xiaquwan1001 | open / **ready**；created=updated 2026-12-11T03:57:09Z（15 天零活动）；**mergeable=False / mergeable_state=dirty / rebaseable=False** | 9f4c0a4596ad（1 commit，父 993a17dcb6） | 1 commit / 2 files / +78 −0 | DCO success；**Actions runs = 0**（`ci.yml` "Builds" on pull_request 未对 9f4c0a 产生任何 run） | **0 评论 / 0 review** | **R1 R2 R4 R5（P1，R4 为 blocker）** | rebase 到 main（落后 41 提交、merge-base 2026-09-18）；翻译/去掉中文注释；去掉或论证「备用第二路」；确认目录约定；触发 CI；核对二进制 hash/上机 |

### 2.1 `linux-msm/hexagonrpc #31` 详细证据

**A. diff/commits 事实（API：`/pulls/31/files|commits`）**
- 8 commits（sha / 主题）：
  1. `70010ccc9d` interface/apps_std: declare the file methods the sensors PD uses
  2. `4808b99f06` hexagonrpcd: listener: survive signature mismatches and larger inbufs
  3. `6f2c09bf59` hexagonrpcd: serve DSP writes from a copy-up overlay
  4. `4e435de6a6` hexagonrpcd: add -O DIR for the writable overlay
  5. `0bc0abb21f` hexagonrpcd: rpcd_builder: map sns_reg_version and parsed_file_list.csv
  6. `c922801f1b` tests: cover the writable overlay and registry mappings
  7. `096dcab32c` hexagonrpcd: serve the overlay through the existing mapped file type（回应 flamingradian 11-28）
  8. `7eeb885ebd` hexagonrpcd: reject ".." in overlay paths（回应 gabin8 12-20）
- 14 文件：`apps_std.c +194/−63`、`hexagonfs.c +491/−8`、`hexagonfs.h +21/−0`、`hexagonfs_mapped.c +77/−1`、`hexagonfs_virt_dir.c +1/−1`、`hexagonrpcd.1 +15/−0`、`interface/apps_std.c +77/−0`、`interface/apps_std.h +7/−0`、`listener.c +40/−6`、`rpcd.c +13/−1`、`rpcd_builder.c +19/−2`、`tests/meson.build +20/−0`、`tests/test_overlay.c +363`（新）、`tests/test_rpcd_builder.c +73`（新）。

**B. R3/R4（P0，最紧要）：评论声称的 rework 未进 PR**
- 最新维护者意见：note `8010205481` flamingradian 2026-12-23T21:51:07Z：「Are you satisfied with this change? **This still integrates poorly with the existing code.** I honestly don't like LLM use…」[链接](https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-8010205481)
- 我方回应：note `8026085275` 2026-12-24T08:10:05Z：「**Reworked the series per the review**…（writable overlay 落到 mapped 后端、删 vpath/overlay 层、`/vendor/etc/sensors/registry/config` alias 去掉…）**On device (TB322FC, PR head)**: attach PASS, 4 declared + 7 undeclared registry entries…restore manifest 491/491.」[链接](https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-8026085275)
- **现查事实**：`GET /repos/linux-msm/hexagonrpc/pulls/31` head=`7eeb885ebd5c30413efa5a6d9d158eb420e1df41`；`GET /repos/xiaquwan1001/hexagonrpc/branches/writable-overlay` 同 sha；fork 分支列表只有 `main/rdacayan-*/writable-overlay`，无重构分支。本地证据：`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md` 记重构 HEAD `72e90cba…`（在 `/tmp/hexagonrpc-pr31-refactor`，**未推**；`kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-20261127/SENT.md` 最后一次 push 只到 7eeb885，12-21）。**⇒ 12-24 评论把未推送的本地重构（72e90cb）与「PR head」上机结果混写成已进 PR，且「On device (TB322FC, PR head)」的上机对象是 72e90cb 而非 PR head 7eeb885**（本地报告的 attach 数据 4 declared + 7 undeclared 与重构后形态一致，7eeb885 旧形态为 5 文件含 `fstempfile`）。这与 guidog 对 !838 的「描述/评论与提交不符/范围漂移」同类但更硬伤（上游拿到的是「已改」的假象，代码没变）。
- **review thread 未 resolve**：GraphQL `reviewThreads` → 线程 `isResolved=false, isOutdated=false, path=hexagonrpcd/hexagonfs.c, line=478, originalLine=275`；首条 review comment `4728000684` flamingradian 11-28（「…you want a new file type (`hexagonfs_overlay_ops`)…Can you maybe look at the existing file types instead?」），我方回复 `4729400857`（11-29，称已改 `hexagonfs_mapped_ops`）。线程状态仍 open（当前行 478 处仍在）。两轮 review 记录：`6099151896` flamingradian COMMENTED（11-28）、`6100713197` 我方 COMMENTED（11-29）；**无任何 APPROVED**。
- **PR body 仍描述旧 head**（body 最后更新仍是 12-20 文案）：「Verified on TB322FC…Review fixes were hardware-tested on 2026-12-20…meson test 5/5, aarch64 build warning-free」——与 12-24 评论声称的「Reworked」互相矛盾，上游看到 body 与 comment 两套状态。
- **辅助披露/trailer**：8 个 commit 全带 `Assisted-by: pi` + `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`（`70010ccc9d`… `7eeb885ebd`；前 7 个另有正文「This change was prepared with AI assistance (pi)…」，`7eeb885ebd` 只有 trailer）；PR body 带 `Assisted-by: pi`；12-24 评论带 `Assisted-by: pi coding agent (LLM) — reviewed and edited by the author.`。DCO check success。**披露格式本身合规，R3 的问题在「声称已完成 vs 代码未推」**。

**C. R4（CI）**
- `GET /repos/linux-msm/hexagonrpc/commits/7eeb885…/check-runs`：仅 `DCO completed success`；`/status`：`state=pending, total_count=0`。
- Actions：`/repos/linux-msm/hexagonrpc/actions/runs` 中所有 `writable-overlay` 的 `Build+test` run（最新 `50715563195` 2026-12-21T02:37:33Z，event=pull_request）结论均为 **`action_required`**（fork 首次贡献需维护者点同意才跑）；同一工作流在 `main` push 是 success（run `47433989991`）。**⇒ 上游 CI 从未对该 PR 跑过编译/测试，PR 的「build warning-free/meson test 5/5」只是本地结果；`mergeable_state=unstable` 与此一致。**
- 分支新鲜度：main tip `3702396f3ef6`（2026-11-22）与 PR base 相同 ⇒ **分支不过时**（非 R4 stale）。
- Draft 状态：open/ready，非 draft；但 PR body 与 comment 不一致（见 B）。

**D. R1/R2（机械重构/多主题混入，P1）**
1. **R1/R2 — `hexagonrpcd/apps_std.c` 整表风格重写**：commit `70010ccc9d` 把原有 `apps_std_procs[]` 位置式初始化（旧文件 411–474 行，30+ 行 `{ .def = NULL, .impl = NULL, }` padding + `{ .def = &…_def, .impl = … }`）**整体改为 C99 指定索引** `[2]=… [36]=…`（新文件行 **581–599**，diff hunk `@@ -405,70 +543,63 @@`）。新增方法只需追加表项即可，这一整段属机械风格改写与本 PR 无关的既有代码 -> 符合 guidog 说的「unrelated … changes」口径（类型：formatting/mechanical refactor 混入行为 PR）。
2. **R1（空白噪声）**：同 hunk 在 `};` 与 `const struct fastrpc_interface apps_std_interface` 之间**多插入 1 个空行**（新文件 `hexagonrpcd/apps_std.c:600`，diff 行 `+`）。
3. **R2（无关文件/无关硬化）**：`hexagonrpcd/hexagonfs_virt_dir.c:77` `fd = malloc(sizeof(struct hexagonfs_fd))` → `calloc(1, …)`（该文件与 overlay 无关，diff 仅此 1 行）；同类改动另见 `hexagonrpcd/hexagonfs_mapped.c:97`（该处有新增 `bool writable` 字段，理由成立）。`hexagonfs_virt_dir.c` 这一行属独立硬化夹带。
4. **R2 — `hexagonrpcd/listener.c` commit `4808b99f06` 混两个主题**：
   - (a) inbuf 256B→512 KiB：`listener.c:35` `#define HRPC_INBUFS_MAX (512 * 1024)`、`listener.c:455` `inbufs = malloc(HRPC_INBUFS_MAX)`（每次 invoke 一次 512 KiB 分配）、`listener.c:470` 报错文案改；这是 fwrite 大 registry blob 所需，属功能相关。
   - (b) **signature mismatch 语义改动**：`invoke_requested_procedure()` `listener.c:554–582`，`count_sizes4` 失败时由原来「`fprintf` + `return 1`（终止监听/连接）」改为「打印 `Method %u invoked with %u/%u buffers, signature mismatch` + `calloc` 出 `n_out` 个 `sizeof(uint32_t)` 占位 outbuf + `*result = AEE_EBADPARM` + `return 0`（继续服务）」。这与「copy-up overlay」没有直接关系，属单独行为改动，且是本 PR 最易被 reviewer 质疑「integrates poorly / 改变协议栈容错语义」的点（同 commit 内主题混杂 = R2；行为变更无上游背书 = R5）。
5. **R5（行为改动待上游背书，均为「已在本地说明、上游未表态」）**：
   - `w` 打开不截断（偏离 POSIX O_TRUNC 语义；本地有 TB322FC 实测 `fstempfile` 6851→699 B + accelerometer/proximity 丢失作依据，属合理但需维护者拍板）；
   - `registry/registry` 保持目录、当文件写返回 `-EISDIR`；
   - 不加 whiteout：只存在于 `-R` 的文件 remove/rename 返回 `-EPERM` 并 log `Refusing … read-only tree`（引 #21 lumag/z3ntu 口径）；
   - overlay 镜像路径 `<ovl>/persist/sensors/...`、未声明 registry 条目（`fstempfile`、`cam_registry_dump.txt`）可写；
   - 每 request 512 KiB `malloc` 的性能影响未评估；
   - **R5 + 既有缺口**：本地 `kernel/sensors/reports/hexagonrpc-pr31-malformed-rpc-20261224.md` 发现协议栈既有（3702396 起）两处 OOB（`n_in=0` → `count_sizes4` `listener.c:107` 越界读；`n_out` 少于 def 所需 → `alloc_outbufs4` `listener.c:364` 越界写，设备 rc=139 SIGSEGV），**本 PR 未修**，已另开 issue #33；**该问题的真机 DSP 端到端畸形 RPC 注入仍无法验证（仅 stub + ASan）**。
   - 本地 release 交叉构建有 16 条 warning（含本 PR 新测试 `tests/test_overlay.c` 2 条 `-Wstringop-truncation`，本地报告 §4.2），与 PR body「aarch64 build warning-free」的表述需按当前 head 重新核对。

### 2.2 `linux-msm/audioreach-topology #99` 详细证据

**A. 状态/分支（R4，blocker）**
- `GET /repos/linux-msm/audioreach-topology/pulls/99`：`state=open, draft=False, mergeable=False, mergeable_state=dirty, rebaseable=False`；base ref `main` sha `592149f12d16`（main tip，commit date 2026-11-27T15:30:59Z），head `xiaquwan1001:sm8750-lenovo-y700-gen4` = `9f4c0a4596ad`。
- `GET /compare/592149f12d16...9f4c0a4596ad` → `status=diverged, ahead_by=1, behind_by=41`，**merge_base = `993a17dcb6`（2026-09-18，"glymur: Add Asus Zenbook A14 (UX3407NA) (#78)"）**。⇒ 分支基于 9 月的 main，落后 41 提交，且与 main 冲突（dirty，rebaseable=False）。
- main 在 2026-11-26 做了 **per-SoC 目录重组**（`c63fc87cbb "topology: reorganize board sources into per-SoC directories (#94)"`）：现在 SM8750 的 TPLGS 全部复用 `sm8550/SM8550-HDK.m4`（main `CMakeLists.txt:28-29` `"sm8550/SM8550-HDK\;SM8750-MTP\;qcom/sm8750\;"`、`SM8750-QRD`），**main 根目录无 `sm8750/` 目录**（`contents/sm8750?ref=main` → 404；根目录列表 = audioreach/glymur/hawi/maili/molokai/nord/qcm6490/qcs615/qcs6490/qcs8300/sa8775p/sc7180/sc8280xp/shikra/sm8250/sm8450/sm8550/x1e80100…）。同仓库新开的 #100 把新板文件放在 `sm8550/Samsung-Galaxy-Tab-S9.m4`。⇒ **本 PR 新增 `sm8750/SM8750-Lenovo-Y700-Gen4.m4` 的落点与现 main 目录约定不一致**（需在 rebase 时决定：改路径或用 `sm8550/` 基模；无论哪种都是 R4+R5 需与维护者确认的口径）。
- **CI 0 运行**：`GET /repos/linux-msm/audioreach-topology/actions/runs`（total 116）按 head sha `9f4c0a45` 过滤 **0 条**；`created=2026-12-10..2026-12-14` 窗口也 0 条；`/commits/9f4c0a4596ad/check-runs` 只有 `DCO completed success`。同仓其它 fork PR #100/#98/#96 的 `Builds` run 是 `action_required`，本 PR 连 run 都没有（原因**未证实**；可能与 dirty/冲突导致 merge ref 不可建或 fork 首次贡献审批有关，需 rebase 后重看）。上游有 `ci.yml`（Builds：cmake build，on pull_request）却从未对该提交执行 ⇒ **不能声称 CI 通过**。

**B. R1/R2/R5（源码内容）**
- diff 全量（`at99.diff` 95 行，2 文件）：`CMakeLists.txt +1`、`sm8750/SM8750-Lenovo-Y700-Gen4.m4` 新文件 77 行。
- **R1 类（上游源码夹非英文注释/注释重排级噪声）**：新文件第 **4–9** 行与第 **24** 行是中文注释（`# 目标：…`、`# 参考：…`、`# 设备 DT：…`、`dnl Stream SubGraph for PCM Playback (MultiMedia2) — 备用第二路`）。上游项目注释为英文，维护者大概率要求译为英文/删减（与「格式/注释」类风险同源）。
- **R2（备用/无硬件需求的多余路径）**：第 24–27 行新增 **MultiMedia2 前端（注释写「备用第二路」）**及其 `STREAM_SG_PCM_ADD(... FRONTEND_DAI_MULTIMEDIA2 ...)`、两条 `STREAM_DEVICE_PLAYBACK_MIXER(... ``MultiMedia1'', ``MultiMedia2'')` 与 route（新文件第 54–57 行）。「备用」= 无线下硬件需求；reviewer 通常会要求去掉（"one thing only"）。同时该文件还含 WCD939x RX_CODEC_DMA_RX_0 播放、TX_CODEC_DMA_TX_3 采集（模拟麦克风）等—属板级拓扑必需，但需在 PR 说明/提交信息里与 MultiMedia2 区分。
- **R5**：PR body 称「hash matches the binary currently running on the device」（sha256 `c6fffdbc86fbc063d609ecbd8adddc232d07d246cbc00d15cfb466166b73eb42`、18236 B）是**自述未复证**（本轮只读，未重编/未上机）；rebase 后须重编重核 hash 与真机播放（AW88461）——**需上机实测**。alsatplg 三条 route warning 已自述（比对 SM8750-MTP）。linux-firmware 撤回的提交（body 引用 Dmitry Baryshkov message-id `<ati2wpebhaxwo3p3a7gwmhyflj62oblhalcqc3wtqr5unq3vru@m5ydtynk7ihh>`，「will not be resent」）是否仍在 lore/patchwork 队列**未证实**（本轮未查该 mbox）。
- **R3**：0 评论/0 review ⇒ **没有维护者反馈**（也意味着 15 天无人理；可按需 ping，但不宜无新信息骚扰）；commit `9f4c0a4596` 带 `Signed-off-by: Qianhui Xu`，body 有 AI 披露文字（"The topology was drafted with an AI assistant; I checked every line…"）但**未带 `Assisted-by:` trailer**（与 hexagonrpc 做法不一致；该仓无既有 trailer 约定可查，记为披露格式一致性观察项，不判违规）。

### 2.3 其余 29 条 GitHub open PR（非本仓上游，仅计数）

按仓库：`bggRGjQaUbCoE/PiliPlus 3773`、`appshubcc/Bettbox 785`、`openrse/OpenRSE 9 (draft)`、`nicobailon/pi-subagents 3600/3601`、`bi-box/Median 58/59/60/61/62/66/67`、`GopeedLab/gopeed 1827/1831/1833`、`flutter/flutter 198945`、`Redminote11tech/kirin-tool-linux 9/10/11/12`、`KIYI671/AhabAssistantLimbusCompany 1069/1070/783(draft)`、`mkckr0/audio-share 197/198`、`gmg137/netease-cloud-music-gtk 423`、`eacn-sdk/eacndev 10`、`eacn-sdk/model 14`、`xiaquwan1001/AhabAssistantLimbusCompany 2`。均为个人/其它项目 PR，本仓无引用（`git grep` 无本项目主题关联），**未做 diff 审计**（不在本项目在途上游范围）。

---

## 3. GitHub open issue / 非 PR 项（作者=本账号，本仓相关）

| Issue | 状态 | 现查 | 是否在 tsv | 备注 |
|---|---|---|---|---|
| [hexagonrpc #33](https://github.com/linux-msm/hexagonrpc/issues/33) | open | 创建 2026-12-24T10:03:17Z，0 评论，updated 同一天 | **否（tsv 缺）** | 我方 12-24 开：malformed listener RPC validation gaps（OOB read/write，3702396 起既有）；对应本地 `kernel/hexagonrpc/sensors/drafts/hexagonrpc-listener-malformed-issue-20261224.md` + `receipt-hexagonrpc-listener-malformed-issue.json`；建议在 tsv 的 `hexagonrpc-pr31` 行 watch_refs 加 `issue#33` |
| [wmww/gtk4-layer-shell #134](https://github.com/wmww/gtk4-layer-shell/issues/134) | open | created=updated 2026-12-17T14:47:44Z，0 评论 | 是（`gtk4-layer-shell-134`，upstream-pending） | 维持等回复 |
| [linux-msm/hexagonrpc #19](https://github.com/linux-msm/hexagonrpc/issues/19) / [#29](https://github.com/linux-msm/hexagonrpc/issues/29) | open | #19 5 评论（最后 11-06）、#29 2 评论（最后 11-27） | 间接（PR #31 body Related） | 非我方开；PR #31 引用 |
| [denialwm/droidloom #130](https://github.com/denialwm/droidloom/issues/130) | **closed 2026-12-23T15:10:16Z** | 3 评论：我方 7912576868（12-21）→ synthia-si[bot] 7997656369（12-23，确认音频链路 OK，静音源于 Android 对无 media foreground service 的播放器在灭屏时静音） | 是（`droidloom-issue130`，watch；watch 输出 ACTIONABLE） | 可收口（已 closed）；建议更新 tsv notes |
| denialwm/droidloom #121 | open | 1 评论（12-13） | 否 | 我方 12-12 开（传感器 HAL 缺口）；宽泛观察 |
| denialwm/denial #460、denial-apps #16/#17/#18、website #5 | open（4 仓 5 条） | 0 评论 | 否（记于 `droidloom/archive/20261219-denial-line/denial-issues-20261219.md`） | 12-19 批量开的 UI/i18n issue，等作者 |
| sunflower2333/mu_wide_platforms #12 | open | 8 评论（最后 2026-11-13） | 否（device/archive 旧扫描记录） | UEFI UFSDxe，维护者无新答（我方已解冻走 #13 路线） |

---

## 4. 全仓在途线索复核（跨 host，现查枚举）

**方法**：对 4 个 host 用各自 token 调 `GET /api/v4/user` 确认用户名（gitlab.gnome.org=`xuqianhui1001`、gitlab.freedesktop.org=`xuqianhui`、gitlab.com=`xiaquwan1001`、salsa 用 `GITLAB_TOKEN_SALSA`），再 `GET /api/v4/merge_requests?scope=all&state=opened&author_username=<u>` 与 `issues?...` 穷举作者本人 open MR/issue；与 `upstream/versions/upstream-watch.tsv` 逐行比对。

### 4.1 现查所有「作者本人 open MR」（15 条）与 tsv 覆盖差

| host / MR | 状态 | 现查要点 | tsv | 初步风险（**仅状态/discussion 级枚举；gitlab MR 的 diff 级审计留给 A/B lane，TODO**） |
|---|---|---|---|---|
| gnome `World/Phosh/phoc!838` | opened / **Draft** / head 9311df36 / pipeline success / blocking_discussions_resolved=True / notes 2 | guidog 12-25 两条 note（2976364 缩进、2976365 范围） | 是 | **已知 R1+R2（P1，A/B lane 详审）** |
| gnome `World/Phosh/phoc!829` | opened / **Draft** / head c2d2bf38 / pipeline success / notes 10 / updated 2026-12-15T14:48Z | **guidog 12-15 六条评审 note（2966911–2966917：版权署名、class doc、gesture 阈值、generic all screen edges、属性而非硬编码、layering「A gesture is about being detected and emitting state, not about the action taken」）+ 总评「can't move until there's a generic protocol unless you want to work on the gesture itself」；我方 2967057 答「Keeping !829 Draft and reworking it as the gesture alone」** | **否（tsv 缺）** | **R3+R5（P1）：最大未登记在途；承诺 rework 后 11 天无更新/未推（head 仍 12-15 c2d2bf38）** |
| gnome `World/Phosh/phosh!2018` | opened / **ready（非 Draft）** / head 7da0e3d7 / pipeline **manual** / notes 1 | 唯一 note 2975580 是我方 12-24 提问（锁屏仍 claim：「Should that stay the default? Options we see: A…」），维护者未答 | 是（`phosh-2018-intent-claim`） | R4（ready+manual+自问未答，就绪度可疑）+R5（P1，可转 draft/等答） |
| gnome `World/Phosh/phosh-mobile-settings!418` | opened / **Draft** / head 5915b106 / pipeline success / blocking_discussions_resolved=True / notes 12 | 已在 tsv 记 9/9 resolvable 已 resolved、等 guidog 复核 | 是 | P2 持有（A/B lane 复核 diff） |
| gnome `World/Phosh/stevia!350` | opened / **Draft** / head d9e43aa6 / pipeline success / notes 17 | 最后 note 我方 12-20；等 guido 设计答复 | 是 | P2 持有 |
| gnome `GNOME/gtk!10837` | opened / **ready** / head 640a0634 / pipeline success / notes **0** / changes 1（`gtk/deprecated/gtkentrycompletion.c` +12/−1） | 12-09 起 17 天 0 评审；关联我方 issue `GNOME/gtk#8610`（只有我方 note 2961500）；diff 现查很小且聚焦（改 `_gtk_entry_completion_resize_popup` 用 natural height） | **否（tsv gtk 行 notes 写「种子 mr!10837/issue#8610 仓内无证据未采用」——现查这是真实我方 open MR，需更正）** | 低风险 R4（ready 久等）；建议登记 tsv 并考虑礼貌 ping |
| gnome `GNOME/gtk!10010`（Draft，head 4718cff0，pipeline **failed**，notes 22） | opened / Draft | 同 12-23 报告（v0.4 自家源码 3 阻断） | 是 | **R4（CI failed；等 v0.5）**，A/B lane 复核 |
| gnome `GNOME/gtk!9851` | opened / Draft / head dc7d0e2b / pipeline success / notes 15 | 依赖 | 是 | P2 |
| com `android_translation_layer!383` | opened / Draft / head 2bde3cc0 / pipeline success / notes 0 | tsv 已记 | 是 | P2 |
| com `ATL !379` | opened / **Draft** / head 6f34527d / pipeline success / notes 0 / changes 6 | 12-22 推 | **否（tsv 缺）** | 待评审；补 tsv |
| com `ATL !368` | opened / ready / head a8abcf5d / pipeline success / notes 2 / changes 1 | Mis012 4418760836（12-07，`LINKER_DIE_AT_RUNTIME=` 建议）；我方 4421398970（12-08）已答 | **否** | 低风险 |
| com `ATL !369` | opened / ready / head e1de0b74 / pipeline success / notes 0 / changes 1 | 无互动 | **否** | 低风险 |
| com `ATL !373` | opened / ready / head c123b762 / pipeline success / notes 4 / changes 1 | Mis012 4521411055 → julianwi 4522377895 建议简化 + 4522386684「Looks technically correct」；我方 4526598676（12-19）已应用 | **否** | 低风险（已闭环 julianwi 建议） |
| com `ATL !374` | opened / ready / head df703178 / pipeline success / notes 2 / changes 2 | Mis012 4521406221「overly verbose commit message」；我方 4526598856 已 reword + force-push | **否** | 低风险（已整改） |
| com `ATL !375` | opened / ready / head e3c7efba / pipeline success / notes 3 / changes 1 | **Mis012 4521436271「again, overly verbose commit message, also commit messages must be fully human-written」**；我方 4521535982 / 4526599062（已 reword） | **否** | **维护者口径（R3/R5 口径记录）：ATL commit message 须简短且 human-written** |
| com `ATL !376` | opened / ready / head 184d2a7a / pipeline success / notes 0 / changes 2 | 无互动；本地有 send receipt（16 Dec） | 否 | 低风险 |
| com `mobian1/droid-juicer!46` | opened / ready / head b8795b9c / blocking_discussions_resolved=True / notes 1 / updated 12-03 / detailed_merge_status=mergeable | 2 周多无新活动 | 是 | P2 持有 |

> 说明：ATL 的 7 条 open MR 在 `atl/reports/artifacts/`（r116/r127 等 receipt）与 `atl/reports/atl-upstream-send-r*.md` 有本地记录，但 `upstream-watch.tsv` 只有 1 行 `atl-alertdialog-dismiss`；`phoc!829`/`gtk!10837` 在仓内无 tsv 行（`git grep` 仅见 10837 未采用 note）。

### 4.2 现查「作者本人 open issue」（非 MR，未证实/等待类）

- `gitlab.gnome.org`：`phoc#438`（notes 2，本次待办根 issue）、`phoc#437`（0）、`GNOME/gtk#8610`（1，仅我方 note 2961500）。
- `gitlab.freedesktop.org`：`wayland/wayland-protocols#343`（21 notes，最后我方 12-20 note 3869271，等维护者/agx）、`pipewire/pipewire#5659`（0 notes，updated 12-21；无代码补丁）。
- `gitlab.com`：`android_translation_layer#129/#130/#131`（0 notes，12-20 前）；`gitlab.freedesktop.org/hadess/iio-sensor-proxy#441` 现查 open、2 notes（**非我方开**，12-21 已裁定重复不投）。
- `salsa.debian.org`：0 open MR；我方 open issue `Mobian-team/devices/kernels/qcom-linux#61`（3 notes，created 12-07）。
- `lore`：`aw88461` v3 已合入 sound for-7.5（12-24T00:27:38Z b4-ty），v4 增量 1 枚 12-24 发（MID `<20261224044129.2437022-1-xiaqinghuan@mail.ustc.edu.cn>`）——非 MR/PW，patchwork 状态**未证实**（本轮未查）。

### 4.3 tsv/本地引用与现查的缺口（建议补登记）

1. `upstream-watch.tsv` 缺行/缺 ref：`audioreach-topology#99`（整行缺）、`phoc!829`、`GNOME/gtk!10837`+`gtk#8610`、`ATL !368/!369/!373/!374/!375/!376/!379`、`hexagonrpc#33`（建议挂到 `hexagonrpc-pr31` 行 watch_refs）、`denialwm` 5 条 issue（低优先）。
2. `droidloom-issue130` 现查 **closed（12-23）**，tsv notes 仍写 open（watch 输出 ACTIONABLE）→ 更新 notes/state。
3. tsv `gtk-gtk4-shell-api` 行 note 里「种子 mr!10837/issue#8610 仓内无证据未采用」需更正为真实 open MR/issue。

---

## 5. 跨 lane 统一判定口径补充（写给 A/B lane 的核对清单）

对 gitlab open MR，建议按同一张表逐项取证（本 lane 已按此审 github 两条）：
1. **R1**：`changes` 逐 hunk 找「纯缩进/空白/等价改写/类型重命名/注释重排」，给 `file:line`（新文件行号）+ 是否可由新增功能解释。
2. **R2**：按 commit 与「主题聚类」检查是否行为+机械重构混装、是否多主题（参考 `hexagonrpc #31` 的 `listener.c` 混装、`apps_std.c` 整表风格重写）。
3. **R3**：`discussions` 里 `resolvable && !resolved` 逐条 + 每个 thread 最后一条非我方 note；最新维护者 note 是否在我们最新 push 之后未回；commit `Assisted-by`/`Signed-off-by`；**描述/评论里声称的改动是否真在 head（对比 `sha` + diff）**。
4. **R4**：`head_pipeline.status`（failed / manual / success）、是否仅 `action_required`（fork 审批，实际没跑）、`draft` 与「是否 ready」、`detailed_merge_status` / `has_conflicts` / `diverged_commits_count` / `rebaseable`（gitlab `merge_statuses`）。
5. **R5**：行为变更是否已有维护者明确认可；维护者口径冲突（如 ATL Mis012「commit messages must be fully human-written」、guidog「one thing only」/ PHOSH AI 政策链接）；「需上机实测未证实」是否被写成已验证。

---

## 6. 「类似 !838 整改前先自查」优先级清单（按撤回/整改成本从低到高排序）

> 排序逻辑：**成本最低、且不立即改会继续放大上游不信任的先做**。全部只在本地/评论层面，不涉设备。

| # | 项 | 成本 | 为什么在前 | 最小动作（供主 agent/用户裁决） |
|---|---|---|---|---|
| 1 | **hexagonrpc #31** | **最低（1 次 push / 1 条更正评论）** | 12-24 评论声称 rework 已进 PR 且「PR head 上机」，实际 head 未动（P0 诚信级，比 !838 缩进/范围问题更硬）；且 review thread 4728000684 未 resolve | ① 把本地 72e90cb 推到 fork `writable-overlay`（或先发更正评论说明 rework 尚未推、PR head 仍 7eeb885）；② resolve thread；③ PR body 同步为当前 head；④ 请维护者 approve 后让 `Build+test` 真跑一次（现全 action_required）；⑤ 决定是否把 `listener` mismatch 语义改动拆出/单独解释 |
| 2 | **audioreach-topology #99** | 低（1 commit rebase + 文本修改） | 1 commit、+78 行，dirty 且落后 main 41 提交、CI 0 运行、中文注释 + 备用第二路，全部可一次改完 | rebase 到 main；中文注释改英文；删或解释 `MultiMedia2 备用第二路`；按现目录约定落位（参考 #100 `sm8550/…`；`sm8750/` 已不存在）；push 触发 CI；重核 device bin hash（需上机） |
| 3 | **phoc !829** | 低（已是 Draft；不推代码成本≈0） | guidog 12-15 六条意见 + 总评「can't move until generic protocol」；我们 12-15 承诺 rework 后 11 天无更新；**tsv 完全没登记** | 维持 Draft、登记 tsv；要么明确挂起等 #437/wayland-protocols#343，要么按六条意见重做 gesture-only；不要动 #438 主线 |
| 4 | **phosh !2018** | 低（状态切换） | ready 非 Draft、head 只有 1 条我方提问（默认 `suggestion-inhibited` 锁屏仍 claim），维护者未答；pipeline manual | 建议转 Draft 或在 tsv 标注「等维护者答复 2975580」；不抢跑 |
| 5 | **GNOME/gtk!10837 + gtk#8610** | 低（1 文件 diff 已看，聚焦） | ready open 17 天 0 评审、pipeline success；tsv 误标「未采用」 | 补 tsv 行；等评审（可礼貌 ping 一次）；顺带确认 gtk#8610 是否还需补数据 |
| 6 | **ATL 7 个 open MR（!368/!369/!373/!374/!375/!376/!379）** | 低（均已 pipeline success；!374/!375 已按 Mis012 意见 reword） | 全部不在 tsv；维护者口径（human-written commit message、精简描述）已记录 | 补 tsv 行；!379 Draft、其余等评审；新评论/新提交遵守「短且 human-written commit message」 |
| 7 | **droid-juicer !46** | 低（等回复） | mergeable、1 note、2 周无活动 | 持有；补本地状态即可 |
| 8 | **pms !418 / stevia !350 / gtk !10010 / phoc !838 / wayland-protocols #343 / pipewire #5659 / atl !383** | 中（已有既有流程） | 已有维护者互动或等设计回复；gtk!10010 CI failed 待 v0.5 | 按 A/B lane 审计与既有报告执行；!838 按用户 12-26 的拆分/整改计划走 |
| 9 | 非 MR/issue 类（hexagonrpc #33、gtk4-layer-shell #134、droidloom #121、denial* 5 条、mu_wide_platforms #12、salsa qcom-linux #61、lore aw88461 v4 delta、gtk!9851/!10010 等） | — | 等待/未证实类 | 保持观察（droidloom #130 已 closed，更新 tsv） |

---

## 7. 需上机实测 / 未证实项清单（不得写成已验证）

| # | 项 | 类型 | 说明 |
|---|---|---|---|
| 1 | `hexagonrpc` 重构 72e90cb 的上游可见性 | 未证实（代码未推） | 本地有 TB322FC 上机 PASS 记录（`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md`：ATTACH_RESULT=PASS、4 declared+7 undeclared、三属性 true、accelerometer_lines=5、RESTORE_OK 491/491），但 PR head 仍是 7eeb885，**上游无法复核**；push 后建议以 PR head 重新给上机证据 |
| 2 | hexagonrpc PR #31 Build+test 上游 CI | 未运行（action_required） | 需维护者点同意；不能以本地 meson test 5/5 替代上游 CI |
| 3 | `listener` signature mismatch 新语义的真机行为 | 需上机实测（仅 stub 矩阵） | 本地 23/23 stub + ASan；真机 DSP 端到端畸形 RPC 无法从 AP 注入，**未证实** |
| 4 | `count_sizes4`/`alloc_outbufs4` 既有两处 OOB（issue #33） | 未证实/待裁决 | 主机 ASan 确定，设备 probe：n_in=0 侥幸 rc=0、n_out 短缺 rc=139 SIGSEGV；**是否在 PR 内修或另开 PR 未定** |
| 5 | hexagonrpc B variant（deferred truncate） | 未上机（已裁不上机） | 本地 `60b097e` 仅 x86 6/6；按 12-24 报告 §5 判定不上机、条件备料 |
| 6 | audioreach #99 二进制 hash 与真机播放 | 需上机实测 | body 自述「hash matches the binary currently running on the device」未由本轮复证；**rebase 后需重编重核 sha256 并上机**（AW88461 出声） |
| 7 | audioreach #99 CI（Builds workflow）与 linux-firmware 撤回件 | 未证实 | Actions runs=0（原因未查实）；lore/patchwork 上撤回的 linux-firmware 提交是否仍有在途记录未查 |
| 8 | lane A/B 的 gitlab MR diff 级审计（含 phoc!829、phoc!838、phosh!2018 等） | TODO | 本文件只做状态/讨论枚举与跨 lane 合成；A/B 报告未生成，`upstream/reports/inflight-mr-audit-20261226/lane-a-*.md`/`lane-b-*.md` 出来后应合并核对 |

---

## 8. 证据/复现（只读命令与产物）

- 账号确认：`curl -H "Authorization: Bearer $GH_TOKEN" https://api.github.com/user`
- GitHub open PR 枚举：`curl -H "Authorization: Bearer $GH_TOKEN" "https://api.github.com/search/issues?q=author:xiaquwan1001+type:pr+is:open&per_page=100"`（31 条）
- hexagonrpc #31：`/repos/linux-msm/hexagonrpc/pulls/31`（及 `/files`、`/commits`、`/reviews`、`/comments`、`/issues/31/comments`、`/commits/7eeb885…/check-runs`、`/commits/7eeb885…/status`、`/actions/runs`、GraphQL `reviewThreads`）；fork 分支 `GET /repos/xiaquwan1001/hexagonrpc/branches/writable-overlay`
- audioreach #99：`/repos/linux-msm/audioreach-topology/pulls/99`（及 `/files`、`/commits`、`/comments`、`/reviews`、`/commits/9f4c0a4596ad/check-runs`、`/actions/runs?created=2026-12-10..2026-12-14`、`/compare/592149f12d16...9f4c0a4596ad`、`/contents/CMakeLists.txt?ref=main`、`/contents/.github/workflows/ci.yml?ref=main`）
- 跨 host open MR/issue 枚举：`/api/v4/merge_requests?scope=all&state=opened&author_username=…`、`/api/v4/issues?...`（gitlab.gnome.org / gitlab.freedesktop.org / gitlab.com / salsa.debian.org；gnome/freedesktop/salsa 走 `--noproxy '*'`）
- 逐条 note id 见 §2/§4 表格（hexagonrpc notes：785… 见正文 `7876657311/7879353442/7896593575/7899769005/7902989428/8010205481/8026085275`；review comments `4728000684/4729400857`；phoc !838 notes `2976364/2976365`；phoc !829 notes `2949005/2949029/2966911–2966917/2967057`；ATL notes `4418760836/4421398970/4521411055/4522377895/4522386684/4526598676/4521406221/4526598856/4521436271/4521535982/4526599062`）。
- 本地对照证据：`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md`、`kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-refactor-review-20261224.md`（已外发状态与 12-24 评论正文）、`kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-20261127/SENT.md`（最后 push 7eeb885）、`kernel/sensors/reports/hexagonrpc-pr31-malformed-rpc-20261224.md`、`device/reports/upstream-followup-20261223.md`、`upstream/versions/upstream-watch.tsv`。
- `python3 upstream/scripts/upstream-watch.py --check --json` → rc=10，checked=18/actionable=6/error=0/skipped=3（2026-12-26 跑）。
- API 原始响应本轮仅落 `/tmp/lane-c/`（临时，不入库）；所有结论均在上文带 URL/note id 可复现。

---

## 9. 追记（写本报告之后出现 Lane A 报告）

- `upstream/reports/inflight-mr-audit-20261226/lane-a-gnome-phosh.md` 已在本报告落盘后（同目录 09:29）出现，审计 5 条 World/Phosh open MR（phoc!838、phosh!2018、phoc!829、pms!418、stevia!350），全部 5/5 命中风险；并同样确认 `GNOME/gtk!10837` 不在 Lane A 范围、未拉 diff、未证实（与本文件 §4.1 的「tsv 缺、我枚举到」一致）。
- 与 Lane A 的交叉对照（本文件 §4.1/§6 不因 A 而改口径，仅补注）：A 报告给出 phoc!829「6 条 guidog 行内未 resolve、承诺重做但 head 仍 11-28 旧提交、分支/CI 陈旧」与「phoc!838/phosh!2018/stevia!350/pms!418 存在 `allow_failure=True` 失败 job」的更强证据，与本文件 §6 把 !829 排第 3、!2018 排第 4 的优先级一致；guidog 在 phoc!829 note `2949005` 的「reduce the verbosity in MRs, commit messages」口径可并入本文件 §1 的 R3/R5 判据（commit message 冗长度）。
- 仍待生成：`lane-b-*.md`（预计覆盖 phoc 外/gtk/wayland-protocols/ime 等）；其报告出来后再合并本文件 §4.1/§6，勿重复审计。
