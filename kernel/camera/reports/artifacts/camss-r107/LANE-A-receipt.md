# LANE-A · CAMSS-HUMAN 回执（r107，2026-12-15 晚版，覆盖父会话 12:31 的中间稿）

> 说明：任务原写面 `.pi/plans/2026-12-15-r107/LANE-A.md` 的目录在 2026-12-15 12:31 被父会话按 doctor §56
> 扁平化为单文件 `.pi/plans/2026-12-15-r107.md`（同目录 PLAN.md/gate.sh 一并移除；§56 要求「每个目录有
> PLAN.md + 可执行 gate.sh」⇒ 本 lane **不重建该目录**，否则会打红 56-plans-hygiene）。四段回执落此处，
> 由父会话摘入 md。原 `gate.sh --lane a` 已不可运行，按 lane `a` 判据逐条内联复跑（见 §3）。

## 1. 结论

**PASS（回信已实发并归档；v3 已备料未发 —— `--request` 被频率闸拒，待批）**。
Vijay 的 multi-RDI 疑问成立：v2 的 start-failure unwind 会 `.s_stream(0)` 停掉 RDI0 的共享 CSIPHY/sensor；
前缀 Nit 成立。回信已发（MID `<179730876205.3750818.10757791282486815026@mail.ustc.edu.cn>`，lore 已归档）；
v3（前缀 + 只反解本次 start 使能的 subdev）在 `patches/upstream/camss-20261209/`，未发新补丁。

## 2. 产物路径

- `reports/camss-human-20261215.md`（覆盖 12:31 中间稿：补全 §2 逐条证据、§4 v3、§5 待批卡点、lore 回读）
- `out/mail-r107-camss/{vijay-20261214-raw.eml,vijay-20261214-original.txt,reply-vijay.txt,SENT.md}`
- `out/mail-r107-camss/logs/sent-reply-vijay-20261215T042602Z.txt`
- `reports/artifacts/camss-r107/{1.raw,code-evidence.txt,gates.txt,LANE-A-receipt.md}`
- `patches/upstream/camss-20261209/{v3-0000-cover-letter.patch,v3-0001-…csid….patch,v3-0002-…video….patch,SEND.conf,BASELINE.tsv}`（新）
- 自动记账：`versions/send-log.tsv` +1 行（`rate.py --record … reply-vijay-camss-20261215 --when 2026-12-15T04:26:02Z`）

## 3. 关键数字 / 证据 / 门

| 项 | 读数 |
|---|---|
| 来信 | Vijay Kumar Tumati，USTC INBOX seq 14038，MID `<2390bf61-4e0a-4316-b147-18beac2b87b3@oss.qualcomm.com>`，`2026-12-14 19:11:15 -0800` |
| 回信实发 | MID `<179730876205.3750818.10757791282486815026@mail.ustc.edu.cn>`，`2026-12-15T04:26:02Z`，To=Vijay/Bryan/linux-media，Cc=Loic/Vladimir/arm-msm/lkml（7 人，来信原面），22 行 / 1202 B / 纯 ASCII，`已发送 OK`（rc=0） |
| Sent Items 回读 | seq 562，Date `Tue, 15 Dec 2026 12:26:02 +0800`，MID 逐字相同 |
| lore 归档 | `mailctl lore linux-media <MID>` rc=0，raw 6619 B `reports/artifacts/camss-r107/1.raw`（sha256 `dbf6cf83…45e5f`）；页面 https://lore.kernel.org/linux-media/179730876205.3750818.10757791282486815026@mail.ustc.edu.cn/ （Title/MID/In-Reply-To 正确）；`lore-search` 索引未收（raw 已证明） |
| 回信门 | `msg-style-check --reply` **GREEN**（10 行 own / 7 行引用）；`mail-style-audit --thread` **GREEN**（强锚点 5 / 附和 0 / 感谢 0 / 过程表态 0） |
| 频率闸（回信） | `rate.py --check --date 2026-12-15 … --series reply-vijay-camss-20261215` rc=0，5 键 clear |
| 判词证据 | VFE line 独立 subdev `camss-vfe.c:2056/2066/2073/2092`；CSID 每 line 一 source pad `camss-csid.h:21-23` + `camss.c:5008-5012`；CSIPHY 单 source pad `camss-csiphy.h:20-22` + `camss-csiphy.c:411/309`；v4l2 fallback `v4l2-subdev.c:2368/2389/2474-2476/2707-2712/475-504`（树 B 行号 `2532/2763`）；v2 后像 `camss-video.c:326` |
| v3 备料 | `msg-style-check` 3/3 **GREEN**；`checkpatch --strict` 两枚 **0 errors/0 warnings/0 checks**（70/154 行）；`git apply --check` 通过（v7.3-rc7 pre-image）；post-image blob `camss-video.c 4da5195571`、`camss-csid.c 592c1dfc97`；**未编译** |
| v3 `--request` | **rc=2 被频率闸拒**：`family:m4-camss` 48h 间隔未满（12-14 ping `2026-12-14T00:44:42Z`）+ 今日 `2026-12-15T00:43:21Z` wcn7861-bt-v5 已用 kernel.org/arm-msm/lkml；无写副作用；未 override |
| lane a 判据内联复跑 | 报告在位 ✅；含 `Vijay` ✅；含 `camss` ✅；含 `MID|已发|待批|send-approval|lore` ✅；原始产物数 **8** ✅ ⇒ rc=0 |

## 4. 未做 / 残余 / 下一步

- **v3 未编译、未上机**；只过文字/应用门。放行前补 camss 模块编译。
- **v3 未申请成功**：最早 `2026-12-16T00:44Z` 后重跑 `send-gate.sh check --series patches/upstream/camss-20261209` → `request` → `approve --by <user>` → `send --yes`（check 的 receipt 落 `reports/artifacts/send-gate/`，不在本 lane 写面）。
- teardown 侧停一条 RDI 仍会停共享 CSIPHY/sensor（旧代码同）——真正多 RDI 并发需 CAMSS 侧引用计数，**不在本系列**；回信已说明。
- 父会话 12:31 写入 `.pi/plans/2026-12-15-r107.md` 的 LANE-A 回执（「v3 尚未备料/lore 待复核」）已被本回执取代：请把 §3–§4 摘入 md，并把 `reports/camss-human-20261215.md` 的新版与 `patches/upstream/camss-20261209/`、`reports/artifacts/camss-r107/` 一并收口提交。
- 未写 `versions/**`（除 `send/rate.py --record` 自动 1 行）、`TASKS/**`、`INDEX.md`；未 git commit 本仓；未碰设备；未重建 `.pi/plans/2026-12-15-r107/`。
