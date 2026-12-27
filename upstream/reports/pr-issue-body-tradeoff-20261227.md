# PR / Issue 正文取舍：本地备料旧稿 vs 2026-12-27 实际外发

日期：2026-12-27；规则落点：`upstream/etiquette/SKILL.md` §7。
原则：正文是给「没看过代码的人」的决策材料，不是开发日志。每句问「删掉这句，维护者还能不能判断该不该合？」

## 1. 本轮三个 PR / 相关 Issue 对照

| 件 | 实际外发（回读） | 本地旧备料 | 按 §7 的差别/结论 |
|---|---|---|---|
| hexagonrpc PR #31 | 正文：动机+方案、Behaviour 5 条、Listener（droppable）、Not fixed here #33、Testing 摘要（12:35Z 再压缩）、`Assisted-by: pi`、Related；评论另发当前 head 验证与回复 flamingradian | `drafts/hexagonrpc-pr31-rework-20261226/PR-BODY.md`、`COMMENT.md`（含 force-push/未推树更正、Cleanup 整段、逐项 B 数/sha256、14 warnings、线程判定、拆分细节） | 实际版已删 6 类不该留；12:35Z 再删 Testing 重复 OOB 句与逐项计数；实际文本固化在 `SENT.md`；旧稿仅存档 |
| audioreach-topology PR #99 | 正文：改了什么→为什么→放 `sm8550/` 理由→linux-firmware 撤回说明→验证摘要→限制→AI 披露；评论：rebase+删 MultiMedia2+请批 CI | `PR-BODY.md`、`PING-COMMENT.md`（含 13268 bytes/sha256/main 592149f/旧件哈希、6.47s/8.07s、message-id、重复读数、清理项） | 实际版已删构建产物/时间戳/重复数据/低价值清理；实际文本固化在 `SENT.md` |
| libssc PR #143 / issue #141 | PR 正文（13:30Z 精简版）删首行重复标题、压成现象+修复+测试摘要+Fixes；issue 回复压成两段；issue #141 原始正文（24 日）已是现象+复现+位置 | `pr-141-description.md`、`issue-message-130.md`、`issue-141-reply-draft.md` | 已按 §7 完成精简；实际正文固化在 `SENT.md`；旧稿仅存档 |
| hexagonrpc issue #33 | 现象（OOB read/write）+ 设备/主机 ASan 关键行 + 位置 + 未修声明；12:37Z 已删方案方向句 | `drafts/hexagonrpc-listener-malformed-issue-20261224.md` | 与外部 AI 判定的 Issue 正面样本一致；实际正文固化在 `hexagonrpc-pr31-rework-20261226/SENT.md` |

## 2. 可直接复用的删/留判据

- **PR 正文留**：问题动机、方案概述（放哪/边界）、行为契约、已知未修（指向 issue）、验证摘要（1–3 行）；署名一行 `Assisted-by`。
- **PR 正文删**：force-push/修订史/更正前评；评论已答的逐条复述；commit 拆分细节；sha256/逐项字节数/既有 warning 数/`reviewed by author`/当前设备跑哪版；替维护者判 review 线程失效；LLM 长免责堆叠。
- **Issue 正文留**：现象（设备/固件/关键日志几行）、最小复现步骤、期望 vs 实际、影响、已排查（可选）。
- **Issue 正文删**：解决方案细节、测试数据、commit 计划（放 PR/评论）；只给现象 + 位置 + 未修声明。

## 3. 未解 / 残留

- 本地 `PR-BODY.md` / `COMMENT.md` / `PING-COMMENT.md` 旧稿未删除（保留投前证据/历史）；已用 `SENT.md` 与 README 顶部提示标明现文以实际外发为准。
- libssc PR #143 与 hexagonrpc #31/#33 已按 §7 完成精简并同步实际回读；遗留小项（未改）：hexagonrpc #33 署名仍带 `— reviewed and edited by the author`、libssc #141 第二条回复仍有 `Got it.I` 缺空格。
