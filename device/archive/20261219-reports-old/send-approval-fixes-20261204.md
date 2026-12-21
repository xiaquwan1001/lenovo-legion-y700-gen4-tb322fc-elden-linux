# send-approval.sh：两个 L0 实测缺陷的修法与自测（lane G，2026-12-04）

对象 = `scripts/send-approval.sh`（`--request` 路径两处口径）；现场 = 系列
`patches/upstream/drm-panel-failed-state-v5-20261204`（1 枚，基线 drm-misc-next `a5646fb`）。
**本轮零外发**：没跑 `--approve`、没跑任何 MTA / `git send-email`；`send-preflight.sh` 与
`patches/upstream/**` 一个字节都没动。

## 0. 改前 / 改后一句话

| 面 | 改前（L0 实测 `2026-12-04 00:56Z`） | 改后（本轮实测 `2026-12-04 01:00Z`） |
|---|---|---|
| preflight 结论行 | `…T005544Z.txt（PREFLIGHT_FAIL）` —— 取到了同分钟的**阴性对照** | `…T005541Z.txt（PREFLIGHT_OK）` + 一行警告把更新那份 FAIL 也列出来 |
| 收件人 | `To 0 / Cc 0`（SEND.sh 是 `exit 99` 占位件，且没给 `--send-sh`） | `To 0 / Cc 0`（SEND.sh 真没地址）+ `拟收件人 To 7 / Cc 2`（get_maintainer.pl 现算，标注非权威） |
| 内容指纹 | `957a2ef675652ff5ef4808eb0b4e4c86335229c32df2a1aee7ba039e332134f2` | **同一值**（见 §4） |

## 1. 缺陷 1（receipt 选择）：按 mtime 取最新 ⇒ 挑中阴性对照

**根因**：原第 219–227 行 `receipt=$(ls -1t … | head -1)` + `tail -1` 取「mtime 最新一份」当结论。
阴/阳性对照本身就是**同一分钟**跑的一对（`T005541Z` 绿 / `T005544Z` 红），文件系统里后者更新 ⇒
真绿的系列被显示成 FAIL。`reports/artifacts/send-preflight/` 下两份 receipt 的 `date_utc:`
与 `tree:` 行也证实：绿件 `tree: ~/elden-cache/src/drm-misc-next`，红件 `tree: /tmp/send-preflight-apply-v7.3.6`
（故意回退 mainline 树造 FAIL）。

**修法**（`scripts/send-approval.sh`）：

| 位置 | 内容 |
|---|---|
| `receipt_verdict_of()` :209 | 抽一份 receipt 的 `PREFLIGHT_OK/FAIL` 结论行 |
| `receipt_utc_of()` :211 | 结论时间 = receipt 的 `date_utc:`，缺则退文件名里的 `YYYYMMDDTHHMMSSZ` |
| `age_hours_of()` :218 | 由 UTC 时间戳算年龄（整数小时） |
| `--request` receipt 段 :293 | 按 mtime 新→旧扫同系列全部 receipt，取**首个 `PREFLIGHT_OK`** 为主结论；无绿才退回首个 FAIL（并写明「同系列没有一份 PREFLIGHT_OK ⇒ 本结论行是 FAIL」）；只有一份都没有才写「未找到」 |
| 同上 | 存在比绿件**更新**的 FAIL（`[ "$fail_receipt" -nt "$ok_receipt" ]`）时：两份都进申请单，并打一行 `⚠ 更新的一份是 FAIL（可能是阴性对照），请人工确认` + 该件路径/sha256/UTC |
| 同上 | 绿件必显示 `receipt UTC: …（年龄 N h）`；`N > 24` 时加 `⚠ 已过期（N h > 24 h）⇒ 需重跑 send-preflight` |
| 申请单 :382 | 固定写一行「选择规则: 同系列最新一份 PREFLIGHT_OK（不取 mtime 最新；阴性对照常在同分钟生成）」，避免下次又被读成「随手取最新」 |

不静默只显绿：警告行同时进**申请单**与**stdout 摘要**（两条路径都有，自测第 7 例断言申请单那行）。

## 2. 缺陷 2（收件人面空）：不给 `--send-sh` 就 0/0

**根因**：旧逻辑只用 `--send-sh` 解析地址、缺省按 `/dev/null` 处理；而本系列 `SEND.sh` 是
`exit 99` 占位件（收件人本来规定「发时用 `scripts/get_maintainer.pl` 现取」）⇒ 申请单上
`To 0 / Cc 0`，读起来像「没打算写收件人」。

**修法**：

| 位置 | 内容 |
|---|---|
| `--request` 开头 :272 | 未给 `--send-sh` 时自动探测 `<系列目录>/SEND.sh`，申请单 `send_sh:` 行标「（自动探测）」 |
| `kernel_tree_with_get_maintainer()` :229 | 找一棵带 `scripts/get_maintainer.pl` 的树，顺序：`$SEND_APPROVAL_KTREE` → 仓库根 → receipt 里记录的 `tree:` → `~/elden-cache/src/{drm-misc-next,Y700-elden-linux}` |
| `proposed_recipients()` :239 | 对**每枚投出件**跑 `cd <树> && timeout -k 5 60 ./scripts/get_maintainer.pl --no-tree --no-git-fallback <绝对路径>`；`(… list:…)` 行（open/moderated/subscriber list）进拟 Cc，其余（maintainer/reviewer）进拟 To |
| 申请单 :370 | 仅当 SEND.sh 解析出的 To+Cc = 0 时，追加 `### 拟收件人（未写入 SEND.sh，发时再取，非权威）` 块：来源树、拟 To 数+前 8 个、拟 Cc 数+前 8 个、一行「不构成收件人权威清单」 |
| 同上 | 取不到树 **或** 某枚 rc≠0 ⇒ 如实写 `get_maintainer.pl rc=N（<patch>）；stderr 首行: …`，不伪造地址 |

`--no-tree` 是必需的：DRM 树是 sparse/filtered 件（无 `arch/` `fs/` 等），默认
`top_of_kernel_tree()` 会直接 `die`（本机实测这种树 rc=2）。`--no-tree` 只关掉树形状检查，
仍从树根读 `MAINTAINERS`，所以结论仍来自目标树自己的维护者表。

## 3. 自测：改前 / 改后读数

改前（原脚本副本 `/tmp/send-approval.before.sh`，md5 `927e57fca5c67be3004610021fd1f984`）：

```
$ scripts/send-approval.sh --selftest
selftest ok: 1/4 未 request 就 approve ⇒ rc=1
selftest ok: 2/4 request 后内容改变再 approve ⇒ rc=1（内容已变）
selftest ok: 3/4 正常 request→approve ⇒ rc=0
selftest ok: 3b/4 approve 后 --status ⇒ approved + rc=0
selftest ok: 4/4 approve 后内容再变 ⇒ --status 报 stale（rc=1）
selftest: pass=5 fail=0          rc=0

$ scripts/send-approval.sh --self-test
unknown arg: --self-test  …（打印 usage）   rc=2      ← 改前这个入口不存在
```

改后（现有 `scripts/send-approval.sh`，md5 `5387bbd70a63832aac6e44e9423fe948`）：

```
$ scripts/send-approval.sh --self-test
selftest ok: 1/10 未 request 就 approve ⇒ rc=1
selftest ok: 2/10 request 后内容改变再 approve ⇒ rc=1（内容已变）
selftest ok: 3/10 正常 request→approve ⇒ rc=0
selftest ok: 4/10 approve 后 --status ⇒ approved + rc=0
selftest ok: 5/10 approve 后内容再变 ⇒ --status 报 stale（rc=1）
selftest ok: 6/10 只有 FAIL receipt ⇒ 结论行 PREFLIGHT_FAIL
selftest ok: 7/10 绿 + 更新的红 ⇒ 选绿 + 警告行 + 红件也进单
selftest ok: 8/10 只有新鲜绿 ⇒ 选绿 + 有 UTC/年龄，无警告
selftest ok: 9/10 绿但 >24 h ⇒ 标已过期/需重跑
selftest ok: 10/10 SEND.sh 占位件 ⇒ 自动探测 + 拟收件人（非权威）
selftest ok: 10b/10 取不到 ⇒ 如实写 rc + stderr 首行（不伪造收件人）
selftest: pass=11 fail=0         rc=0
```

- 改前 5 条断言 / rc=0；改后 **11 条断言 / rc=0**，前 5 条语义与判据完全没变（只有题号分母 4→10）。
- `--selftest` 仍可用且等价（同一 `MODE=selftest`）；`budget` 无变化：全部在 `/tmp`
  `mktemp -d` + `git init` 的临时仓里跑，假 receipt / 假 `get_maintainer.pl` 都是夹具造的，
  **不联网、不发信、不碰真台账**（`REPO` 由夹具的 `git rev-parse` 解出，台账落在临时仓）。
- 新增用例对应任务要求：① 只有 FAIL receipt ⇒ 申请单结论行 FAIL（例 6）；② 绿+更新红并存 ⇒
  选绿且输出含警告行（例 7）；正例 = 只有新鲜绿 ⇒ 选绿（例 8）。另加 例 9（>24 h 过期标记）、
  例 10/10b（缺陷 2：自动探测 + 拟收件人 / 取不到如实写 rc+stderr）。

**反例证明这套自测会红**（把选择逻辑临时改回「mtime 最新」，脚本副本跑）：

```
$ bash /tmp/sa-red.sh --self-test      # 只把 receipt 选择改回 receipt=${rcpts[0]}
selftest FAIL: 7/10 期望 结论行 OK + 警告 + 红件进单，得 rc=0
selftest: pass=10 fail=1         rc=1
```

## 4. 指纹不变的证明（`--approve` 语义 / tsv 格式未动）

`内容指纹` 计算、`--approve` 校验、`versions/send-approvals.tsv` 的 9 列格式**一行没改**（diff 里
`fp_of_paths` / `set_row` / `do_approve` 零改动；本轮 `git diff scripts/send-approval.sh`
只落 header、arg-parse、4 个新 helper、`do_request` 的两个块、`do_selftest`）。

改前副本跑同一系列：

```
$ bash /tmp/send-approval.before.sh --request --series patches/upstream/drm-panel-failed-state-v5-20261204
  内容指纹    : 957a2ef675652ff5ef4808eb0b4e4c86335229c32df2a1aee7ba039e332134f2
  preflight   : reports/artifacts/send-preflight/…-20261204T005544Z.txt（PREFLIGHT_FAIL）
  收件人      : To 0 / Cc 0
```

改后脚本跑同一系列：

```
$ scripts/send-approval.sh --request --series patches/upstream/drm-panel-failed-state-v5-20261204
  内容指纹    : 957a2ef675652ff5ef4808eb0b4e4c86335229c32df2a1aee7ba039e332134f2
```

**同一值 `957a2ef6…134f2`**，改前改后逐字相同 —— 自动探测 SEND.sh 没有改变投出件集合
（占位件里没有 `send <glob>` 行 ⇒ 仍按系列目录 `*.patch` 兜底），所以指纹与台账语义不变。

台账行仍 9 个 TAB 字段（`awk -F'\t' '{print NF}'` = 9），`--status` 判据不变：

```
$ scripts/send-approval.sh --status --series patches/upstream/drm-panel-failed-state-v5-20261204
status: pending（待用户核对 ⇒ 拒发）      rc=1
current: 957a2ef675652ff5ef4808eb0b4e4c86335229c32df2a1aee7ba039e332134f2
```

## 5. 改后新申请单摘要（本轮实跑抄录，未批、未发）

`out/mail-20261204/APPROVAL-REQUEST.md`（`requested_utc: 20261204T010013Z`）：

```
  申请单      : out/mail-20261204/APPROVAL-REQUEST.md
  内容指纹    : 957a2ef675652ff5ef4808eb0b4e4c86335229c32df2a1aee7ba039e332134f2
  preflight   : reports/artifacts/send-preflight/drm-panel-failed-state-v5-20261204-20261204T005541Z.txt（PREFLIGHT_OK）
  receipt 龄  : 0 h（UTC 20261204T005541Z）
  ⚠ 更新的一份是 FAIL（可能是阴性对照），请人工确认
    更新的一份: reports/artifacts/send-preflight/drm-panel-failed-state-v5-20261204-20261204T005544Z.txt（PREFLIGHT_FAIL，UTC 20261204T005544Z）
  收件人      : To 0 / Cc 0
  拟收件人    : To 7 / Cc 2（get_maintainer.pl 现算，未写入 SEND.sh，非权威）
    1) [PATCH v2] drm/panel: skip enable after a failed prepare
```

申请单里对应两段：

```
## 收件人
- To（0）:
- Cc（0）:
- 地址总数: 0（To + Cc 去重后）

### 拟收件人（未写入 SEND.sh，发时再取，非权威）
- 来源: /home/xuqianhui/elden-cache/src/drm-misc-next/scripts/get_maintainer.pl（每枚 .patch 现跑，timeout -k 5 60，--no-tree --no-git-fallback）
- 拟 To（7）: airlied@gmail.com, jesszhan0024@gmail.com, maarten.lankhorst@linux.intel.com, mripard@kernel.org, neil.armstrong@linaro.org, simona@ffwll.ch, tzimmermann@suse.de
- 拟 Cc（2）: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org
- 注意: 上表仅作人工核对参考；SEND.sh 里没写地址 ⇒ 真发时必须现取，本单不构成收件人权威清单。

## send-preflight receipt
- 选择规则: 同系列最新一份 PREFLIGHT_OK（不取 mtime 最新；阴性对照常在同分钟生成）
- 路径: reports/artifacts/send-preflight/drm-panel-failed-state-v5-20261204-20261204T005541Z.txt
- sha256: fb12e6cdf1544d4f87046ab3840f2dad500adf69aa1515d732d8b867794c6dc1
- 结论行: PREFLIGHT_OK
- receipt UTC: 20261204T005541Z（年龄 0 h）
- ⚠ 更新的一份是 FAIL（可能是阴性对照），请人工确认
  - 更新的一份: reports/artifacts/send-preflight/…-20261204T005544Z.txt（PREFLIGHT_FAIL，sha256 4a2f8984…afd49，UTC 20261204T005544Z）
```

拟 To 里 `jesszhan0024@gmail.com` 是 `reviewer:DRM PANEL DRIVERS`（get_maintainer 的角色），
是否要留在 To 面由用户发信前定 —— 本单只做「不空着」的事，不做收件人权威判定。

## 6. 边界与残留

- 只改 `scripts/send-approval.sh` + 新建本报告。`send-preflight.sh`、`patches/upstream/**` 未动
  （`git diff --stat` 里没有它们）。
- 副作用（都是任务要求的验证命令产物，不是手改）：`out/mail-20261204/APPROVAL-REQUEST.md`
  重新生成（`requested_utc` 更新）、`versions/send-approvals.tsv` 里该系列的 pending 行
  `requested_utc` 更新（状态仍 pending，指纹不变）。
- 残留风险：`--request` 现在会跑内核树的 `get_maintainer.pl`（每枚 patch 一次，套 5 s/60 s
  超时），没有网也能跑但要有一棵树；树都没有时只写「取不到」并让收件人面保持空 —— 不会静默给假地址。
- 未做、也不该由本 lane 做：`--approve`、任何发信、改 `send-preflight.sh` 的 G1 树选择（那是 lane F/后续立项面）。
