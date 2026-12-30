# libssc disable 应答 PR（新 main 基线）本地备料与实测（2026-12-29）

**结论：最新 main = `3b90734`（#143 已合入），邀请在 #143 comment 30889577 仍有效；已在最新 main 上做出干净两提交分支（树 `27384e1a…`，与 12-28 COMBINED 树逐字节一致），隔离 VM 实测通过（x86_64 全套 20/20、ARM64 qemu-user 20/20，阴性对照 3 轮 6/6 复现误报成功）。查重无重复件（B/C 均为 `new:`）。未推送、未开 PR、未发评论、未上机、未提交本仓；本件是供本人复核/改写/签字/对外用的本地成果与待办。**

## 0. 本轮未对外（门禁与人工门）

| 门 | 现态 | 判据 |
|---|---|---|
| 维护者人工要求 | 未满足（待本人） | issue #141 [30773708](https://codeberg.org/DylanVanAssche/libssc/issues/141#issuecomment-30773708)：“Pull request and issues should be written and tested by a human as Codeberg does not accept LLM projects…”；[30825323](https://codeberg.org/DylanVanAssche/libssc/issues/141#issuecomment-30825323)：“The main issue I have with the LLMs is the descriptions, they are longer then they should be to convey the message…” |
| 平台门禁覆盖 Codeberg | **不支持** | `upstream-gate check --channel` 仅 `{github,gitlab,kernel-mail}`，无 codeberg；规划 [dedup-and-gate-plan.md](../drafts/libssc-followup-plan-20261229/dedup-and-gate-plan.md) §4.3 明文“若不支持则停止，不能用其他平台的回执替代”。本轮以 gitlab 通道仅做草稿文本预检（见 §5），不生成对外回执 |
| DCO / 本人签字 | 缺 | 两提交无 `Signed-off-by`（不代签）；`--reviewed-by` 未填（本人自述“不看 AI 也能口述每处改动”） |
| 候选正文 | 1 项门禁失败待本人改 | U18：正文含 `Follow-up to …` 被判“超前承诺”；改成 `Context:`/`Related:` 类措辞即可（本人改写） |
| 真机（最新 main 基线） | 未做 | 现有真机证据 [libssc-disable-device-20261228.md](libssc-disable-device-20261228.md) 基于 `61d3f467`+补丁树 `c95ed9c3…`，非本轮 `27384e1a…`；本轮禁上机，重测由本人决定 |

## 1. 最新主线与维护者原话核对（2026-12-29 07:40 UTC 现查）

- 上游 `main`：`git ls-remote https://codeberg.org/DylanVanAssche/libssc.git` → `3b90734dfee3207632d0450d044b8e5aecd4a4c9`；API `pulls/143`：`state=closed, merged=true, merged_at=2026-12-28T15:55:38+01:00, merge_commit_sha=3b90734…, head=3b90734…, base=main`。分支仅 `main`、`pages`。
- #143 线程（HTML 回读，API `/issues/143/comments` 对 PR 返回空）：
  - `30889577`（DylanVanAssche，2026-12-28 13:49:43 +01:00）：“…maybe we should fix this as well? Would you mind to spin up a patch as well for this given you know in depth the root cause of this? If so, will this be in this PR or a separate one?”（针对“close() ignores a nonzero SSC response status”）
  - `30896198`（xuqianhui，2026-12-28 15:54:47 +01:00，维护者 👍1）：“Yes, happy to. I’ll send a separate PR with a regression test. The status comes back in the disable reply itself, so this doesn’t need the message 130 handling in #143.”；同线程 `30871718` 已含更正段（“Correction: the samples were before the extra 514 request. In three repeats, 514 was followed by two 130s and no samples in the next 3 s, versus 75 samples each time without 514.”）
  - 合并/批准：`30896243` / `30896261`（2026-12-28 15:55:38 / 15:55:58 +01:00）。
- **旧线程更正核对：无需再更正、不再发评**。30871718 已现场更正“measurements continued”错误；30848483 的追问已在同一回复中答完；再发评论属重复。

## 2. 干净最小分支（最新 main 基线）

- 工作树：`/tmp/libssc-b-20261229`（clone 自上游 `main`），分支 `client-disable-response-status`，`main..HEAD` 两提交：
  - `ab2061b` `client: report nonzero SSC status on disable`
  - `8a8be30` `mocking: test the SSC response to disable requests`
- 基线树 `f8e89df64c486545214fae8f081d0e65019cda0b`（= `3b90734`，= 旧 PR #143 head）；补丁后树 `27384e1ae9d934116c249bb1c8ab3f48f898f819`（= 12-28 COMBINED 树）。
- `git diff --stat main..HEAD`：7 文件，+79/−7（`src/libssc-client.c` `src/libssc-client-private.h` `src/libssc-sensor.c` `mocking/ssc_server/ssc-server.in` `mocking/ssc_server/ssc.py` `tests/disable-response.c` `tests/meson.build`），无无关缩进/格式/空白（`--whitespace=error` 通过）。内容与 [patches/libssc-disable-main-20261228](../patches/libssc-disable-main-20261228/) 逐字一致，仅因 parent 变化生成新提交号。
- 对外用补丁副本（本人推送时可 `git am`）：[patches/libssc-disable-pr-main-20261229/](../patches/libssc-disable-pr-main-20261229/)。**无 `Signed-off-by`、无 `Fixes:` 误关**。
- 重复 close（C）补丁在最新 main 上 `git apply --check` 通过（6 文件 +12/−18，树 `22ce55b9…`），未做 PR：【语义仍需维护者先确认（幂等 no-op 还是发第二次 disable），本轮不建 PR】。

## 3. 实测回归（最新 main 基线，隔离私有 QRTR VM）

入口 [scripts/libssc-disable-pr-main-20261229/replay.sh](../scripts/libssc-disable-pr-main-20261229/replay.sh)（`--vm`，需 KVM；只读 clone + 本地 deb 解包，不装宿主包、不碰宿主 QRTR 总线）；原始输出 [artifacts/libssc-disable-pr-main-20261229/replay.txt](artifacts/libssc-disable-pr-main-20261229/replay.txt)。本轮实跑命令（仓根）：

```bash
LIBSSC_SRC=/tmp/libssc-upstream-main-20261229 SSC_DEBS=/tmp/ssc-debs-20261229 \
  QEMU_SYSROOT=/tmp/libssc-close-main.UcsnOE1X/armroot \
  bash sensors-userspace/scripts/libssc-disable-pr-main-20261229/replay.sh --vm
# --check 只校验树哈希：BASE f8e89df6… / PATCHED 27384e1a…；--vm 末尾 JOB_RC=0
```

本地 deb 来源（未装宿主包）：`apt-get download libqmi-glib-dev libmbim-glib-dev libqrtr-glib-dev libprotobuf-c-dev libqrtr1 protobuf-c-compiler`（1.38.0/1.32.0/1.2.2/1.5.1/1.1/1.5.1）。

| 用例 | 结果 |
|---|---|
| 阴性对照（main 原库 + 补丁测试，4 项 ×3 轮） | 3/3 轮 `rc=1`、`TAP_OK=2 TAP_FAIL=2`：状态 1、7 在原库误报成功（`'success' should be FALSE`） |
| 补丁库新测试（4 项 `--repeat 3`） | 12/12 通过 |
| ASan+UBSan（同上） | 12/12 通过 |
| main 全套（`b0`） | 16/16 通过，无跳过 |
| main+补丁 全套（`n`，`-Dwerror=true`） | 20/20 通过，无跳过 |
| ARM64 qemu-user（补丁树 `a`） | 20/20：general 4、disable-response absent/0/1/7、light/proximity/compass/magnetometer 各 2、accelerometer 3、no-service 1 |
| ARM64 qemu-user（main 基线 `b0arm`） | 16/16 通过 |
| 导出符号 | x86_64 与 ARM64 各 69 项，补丁前后一致（不等同完整 ABI 证明） |

## 4. 查重（Codeberg 全历史，2026-12-29 07:55 UTC）

证据：[dedup-b-c.json](artifacts/libssc-disable-pr-main-20261229/dedup-b-c.json)（原始分页快照 [dedup-raw.json](artifacts/libssc-disable-pr-main-20261229/dedup-raw.json)）：`issues` 116 条（含 PR）、`pulls` 57 条、`state=all`、`limit=50` 全分页；分支仅 `main`/`pages`。

- **B（disable 非零应答）8 组同义词** → 4 条命中：#124（s390x 测试，无关）、#98（proximity 无样本，无关）、#72（X13s，无关）、#50（测试清单，无关）。**无独立 issue/PR**；唯一起点是 #143 `30889577` 邀请 → `new:`。
- **C（重复 close）8 组同义词** → 1 条命中：#120（ADSP crash 日志含 `has no handler with id`，非同一问题）。`#129`/`#33` 只作相关项引用 → `new:`（issue 先行）。
- D（busy-spin）按任务跳过，不准备。

## 5. 草稿门禁文本预检（非 Codeberg 回执）

对 [pr-disable-response-status.md §2 正文](../drafts/libssc-followup-plan-20261229/pr-disable-response-status.md)（抽出：[artifacts/libssc-disable-pr-main-20261229/pr-body.md](artifacts/libssc-disable-pr-main-20261229/pr-body.md)，9 行 / 914 字符）运行：

```bash
python3 kernel/upstream/cpg/cpg/upstream_gate.py check --draft <pr-body.md> --channel gitlab --kind pr \
  --repo DylanVanAssche/libssc --offline --no-receipt --placement … --motivation … --dedup-evidence … \
  --attach-decision … --env … --repro … --changes …
```

结果：`rc=1`，**仅 U18 失败（“Follow-up”触发超前承诺）**，其余硬线通过（U7 长度 9 行/914 字符、U9 披露、U4 查重证据、U8/U16/U17/U18 改动面）；WARN U1/U3/U10/U15 与 SKIP U6/U12（离线）。**注意：这不是 Codeberg 通道回执；门禁不支持 codeberg ⇒ 按规划 §4.3 停止对外。**

## 6. 明确待办（本人）

1. 读 diff 与 [报告 §3 证据](artifacts/libssc-disable-pr-main-20261229/replay.txt)，确认可逐处口述（`--reviewed-by`）。
2. 改写正文：把 `Follow-up to …` 改成 `Context:`/`Related:` 类措辞（消 U18）；按维护者 30825323 偏好再压一次；`Assisted-by` 保留，`Signed-off-by` 由本人决定并加到 commit 与描述（当前两提交无 SOB）。
3. 决定是否在最新 main 树 `27384e1a…` 上补一次真机 A/B（现真机证据为旧基线树 `c95ed9c3…`；本轮未上机）。
4. 推 fork 分支（如 `client-disable-response-status`）并开 PR（不写 `Fixes:`、不分叉评论 #143）；本轮无任何推送。
5. 若要做 C：先按 [issue-duplicate-close.md](../drafts/libssc-followup-plan-20261229/issue-duplicate-close.md) 开 issue 问幂等语义（不在 B 的 PR 里混）。
6. 若要对外，必须由本人确认 Codeberg 通道不受 `upstream-gate` 覆盖时的处置口径（换门禁补 Codeberg 或用户裁定），不得以 gitlab 回执替代。

## 7. 本轮未践行/禁止项确认

未上机、未强推（本地无推送）、未用明文凭据、未改共用监测表、未 `git add/commit` 本仓、未对外发帖/开 PR、未派单/交接；未对上位仓做非授权改动。
