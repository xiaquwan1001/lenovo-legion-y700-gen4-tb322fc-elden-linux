# 上游件基线漂移门 · `scripts/upstream-blob-drift.sh`（2026-12-03，worker lane）

> **性质**：纯只读。全部外部动作 = 匿名 HTTPS GET（`git.kernel.org` cgit `plain/`）+ 本地
> `git hash-object` / `git rev-parse`。零 `git push`、零 `git send-email`、零 patchwork/lore 写、
> 零设备操作、零 `curl -X POST`。
> **改动面**：只新增两个文件 —— `scripts/upstream-blob-drift.sh`、
> `archive/20261219-reports-old/upstream-blob-drift-gate-20261203.md`。未碰 `scripts/check-doctor.sh`、
> `scripts/send-preflight.sh`、`patches/**`（`--write-baseline` 已实现但**本轮一次都没跑**在
> 仓内系列上，只在 `/tmp` 的副样本上验证过）。
> **取数时刻**：`2026-12-03T14:1xZ – 15:0xZ`（≈ 22:1x – 23:0x CST）。
> **缺口来源**：`archive/20261219-reports-old/upstream-ready-check-20261203.md` §3 第 10 条（「12-08/12-09 定稿前重跑
> §R0 + §R1 的 blob 比对」）与 §5（「每次投递前都要人工拿 cgit blob 比对，没有门」）。

## §1 这个门判什么、不判什么

**判**：某个系列「记录的 pre-image blob」与「目标树当前 blob」是否还逐字节相同。
不同 ⇒ 在途件不能原样落到该树上，**必须先 rebase**。

**不判**（划清楚，免得被当万能闸）：

1. **不判 diff 能不能 apply**。blob 相同只保证 pre-image 没动；`git apply` 还受行偏移、
   相邻 hunk 影响。反向也成立：blob 变了但 `apply --check` 仍 rc=0（§5 R2 的 m8 就是活例，
   与 12-03 报告 §R10「不同（但 apply --check 仍 rc=0，纯上下文）」完全一致）。
2. **不判上游有没有用别的写法把功能做掉**（内容级判定，仍是人活）。
3. **不判该不该发**（发信政策 `TASKS/UPSTREAM.md` §7 是另一道闸）。

## §2 设计

### 2.1 recorded 从哪来（两处，优先 BASELINE.tsv）

| 优先级 | 来源 | 说明 |
|---|---|---|
| 1 | `<series>/BASELINE.tsv` | `file<TAB>tree_ref<TAB>blob_id`，`#` 注释、空行忽略。可逐文件 pin 不同的树（mainline / 维护者 `for-next`） |
| 2 | `*.patch` 的 `index <old>..<new>` 行 | **复用系列目录里本来就有的写法**：每枚补丁的 `index` 行第一个 sha 就是它切出来时的 pre-image。12-03 报告 §R1/§R9/§R10 人肉抓的也正是这一列 |

选 2 的理由：仓里 123 个系列目录**没有任何一个**写过 `BASELINE.tsv`（`find -name BASELINE\* -o
-name '\*.tsv'` 零命中），而 `index` 行是 100% 覆盖的既有记录 ⇒ 门必须能吃它，否则一上线就
「全部无记录」全红。`BASELINE.tsv` 是给「要核维护者树 / 要换基线 / 要脱离 index 行」的场景用的加法。

### 2.2 current 从哪来

- cgit 树：`GET <url>/plain/<path>?h=<branch>` → 落 `/tmp` → `git hash-object` 现算。
  Linux 是 sha1 仓，cgit 给的内容算出的 blob id 与树里的 blob 是同一个值（12-03 报告 §R1 就是这么
  做的人肉比对，本轮脚本把它自动化，读数逐位相同 —— 见 §5 R1）。
- gitlab 树（`drm-misc`）：`GET <url>/<branch>/<path>`，本仓匿名取件会 302 到登录页。
- `local:<repo>@<branch>`：`git -C <repo> rev-parse --verify <branch>:<path>`。生产上可对着本地内核
  克隆离线核；`--self-test` 靠它造样本（不需要联网也能证明门会红）。

已登记的树（`tree_url()`，只收 12-03 报告里真出现过的几棵）：`torvalds`、`next`、`gregkh-usb`、
`sre-power-supply`、`broonie-sound`、`broonie-regulator`、`dtor-input`、`remoteproc`、`qcom`、
`lee-leds`、`drm-misc`。未登记的名字一律 `unverified:unknown-tree`（**不猜 URL**）。

### 2.3 三条「不许含混」的机制

1. **分支探活**（每个 `tree_ref` 一次 `plain/Makefile`）：分支名写错时 cgit 对每个路径都回 404，
   若直接当 `absent` 就会把「打错字」报成「一整批 pre-image 全没了 = 假 drift」。探活失败 ⇒
   该树所有行 `unverified:branch-unreachable`。
2. **HTTP 非 200 不算漂移**（302/403/429/5xx ⇒ `unverified:http=<code>`），**200 还要嗅 HTML**
   （gitlab 登录页会以 200 返回完整 HTML；不嗅就会把登录页的 sha 当成 blob ⇒ 稳定的假 drift，
   实测见 §5 R4）。空 body 同样记 `unverified:empty-body`。
3. **degraded 不许当绿**：curl 超时/`unknown-tree`/`no-record`/`html-body`/`total-timeout` 全部
   ⇒ 该行 `unverified:*` ⇒ 整轮 rc=2（有真漂移时 rc=1，但两侧计数都打印）。

### 2.4 超时

- 单次 GET：`curl --connect-timeout 5 --max-time 8`，外面再套 `timeout -k 2 10` ⇒ **单路径 ≤10 s**。
- 整轮：`--max-seconds`（**默认 900 s**），到点后剩余行记 `unverified:total-timeout`（rc=2）。
  12-03 全量实测：193 行 / 64 系列 = **172–303 s**（三次样本），默认值留了 ~3× 余量。

### 2.5 扫哪些系列

默认扫 `patches/upstream/` 下 **depth 1 与 depth 2** 两层里「真有 `*.patch` 或 `BASELINE.tsv`」的目录。
depth 2 必须扫：`rebase-20261201/<件>/` 这种「重做备料」目录里的副本才是**现役**件（12-03 报告
§R1/§R15 就是按这套副本核的），只扫 depth 1 会把它们整批漏掉。

**不猜「在飞」**：脚本不做在飞判定（那是 `TASKS/UPSTREAM.md` 台账的事），默认全扫；投递前用
`--series` 精确点名现役件。

## §3 退出码语义

| rc | 含义 | 触发条件 | 处置 |
|---|---|---|---|
| **0** | 全绿 | 每一行都 `same` / `new-file` | 可以进下一步（≠ 可发，还要 apply/checkpatch/策略） |
| **1** | 有漂移 | 任一行 `drift` / `gone` | **强制 rebase**：先对目标树重切，重过门，再谈投递 |
| **2** | 不可核 | 无漂移但有 `unverified:*` | **不是绿**：重跑 / 修树名 / pin `BASELINE.tsv` 后再判 |

`drift` 与 `unverified` 同时存在时 rc=1（漂移是更响的信号），但汇总里两类计数与名单都打出来。

verdict 词表：`same`（未漂）、`new-file`（记录是 0{7,} 且上游确实没有 ⇒ 未漂）、
`drift`（记录非零且现值不同，或记录 0 而上游新出现）、`gone`（记录的 pre-image 在上游树里根本
不存在）、`unverified:<原因>`（`unknown-tree` / `branch-unreachable(http=)` / `http=` / `curl-rc=` /
`html-body` / `empty-body` / `hash-object-failed` / `local-branch-missing` / `local-absent` 的失败面 /
`no-record` / `total-timeout`）。

## §4 `--self-test`：证明这个门会红

构造 = `/tmp` 里两个本地 git 仓样本（`local:<repo>@<branch>`，与生产同一条 `fetch_blob` 路径，
只是不走网络）：上游仓先提交 `a.c=v1` 再提交 `a.c=v2`；「漂移样本」记 v1 的 blob，「一致样本」记 v2。

原始输出（完整照抄，`bash scripts/upstream-blob-drift.sh --self-test`）：

```
$ bash scripts/upstream-blob-drift.sh --self-test
----------------------------------------------------------------
[self-test] 上游仓 /tmp/upstream-blob-drift-selftest/upstream  master:a.c 旧=1e82c583ca69978494a65e4c1e22d22315f6b2ff 现=a5a4b92d4f32363e174cdf275fc931bf9881f65a
[self-test 1/3] 一致样本 /tmp/upstream-blob-drift-selftest/series-same 期望 rc=0
   实际 rc=0
     | series	file	tree_ref	recorded	current	verdict
     | series-same	a.c	local:/tmp/upstream-blob-drift-selftest/upstream@master	a5a4b92d4f32363e174cdf275fc931bf9881f65a	a5a4b92d4f32363e174cdf275fc931bf9881f65a	same
     | series-same	b.c	local:/tmp/upstream-blob-drift-selftest/upstream@master	f02a68a8839057cd38e5b1df4411ae4ca9bf5c74	f02a68a8839057cd38e5b1df4411ae4ca9bf5c74	same
   判定行: a.c=same b.c=same
[self-test 2/3] 漂移样本 /tmp/upstream-blob-drift-selftest/series-drift（记录旧 blob）期望 rc=1
   实际 rc=1
     | series	file	tree_ref	recorded	current	verdict
     | series-drift	a.c	local:/tmp/upstream-blob-drift-selftest/upstream@master	1e82c583ca69978494a65e4c1e22d22315f6b2ff	a5a4b92d4f32363e174cdf275fc931bf9881f65a	drift
   判定行: drift
[self-test 3/3] 不可核样本（树没登记）期望 rc=2
   实际 rc=2
     | series	file	tree_ref	recorded	current	verdict
     | series-unv	a.c	nosuch-tree@master	a5a4b92d4f32363e174cdf275fc931bf9881f65a	-	unverified:unknown-tree
   判定行: unverified:unknown-tree
----------------------------------------------------------------
ASSERT 一致样本 => rc=0 : PASS (rc=0)
ASSERT 漂移样本 => rc=1 : PASS (rc=1)
ASSERT 不可核   => rc=2 : PASS (rc=2)
----------------------------------------------------------------
SELF-TEST PASS：三条断言全中（会红、会绿、不可核不给绿）
rc=0
```

三条断言分别钉住：
1. **会绿**：记录 == 现值 ⇒ `same` 且 rc=0（顺带断言「绿样本里不许出现 unverified 行」）。
2. **会红**：记录 ≠ 现值 ⇒ `drift` 且 rc=1，还要求 stderr 里真有 `VERDICT: DRIFT` 字样
   （防止「rc 对了但判定行没印」的假红）。
3. **不可核不给绿**：树没登记 ⇒ `unverified:unknown-tree` 且 rc=2。

## §5 实跑断面（真数据，命令原样可复现）

### R1 · 在飞 8 件对 mainline `torvalds@master`：15 行未漂 / 5 行漂（rc=1）

```sh
S=patches/upstream
bash scripts/upstream-blob-drift.sh --check --series $S/battmgr-sdp-20261129-v17 \
  --series $S/dpu-gamma-lut-v2-20261113-sent-20261117 --series $S/m1-pas-dtbfw-20261027 \
  --series $S/m4-camss-v2-20261031 --series $S/dwc3-v17-20261130 \
  --series $S/m6-dsi-phy-v3-20261126 --series $S/m8-mdss-v6-20261202 \
  --series $S/aw88461-20261201-v3
```
```
汇总: 系列 8 / 行 20 = same+new 15 | drift/gone 5 | unverified 0
 需 rebase（drift/gone）:
    dpu-gamma-lut-v2-20261113-sent-20261117:drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c        42d0a529b4 → 77a2d1f6700d0
    m1-pas-dtbfw-20261027:drivers/remoteproc/qcom_q6v5_pas.c                                 a005546c2    → e7dfad27e5263
    m4-camss-v2-20261031:drivers/media/platform/qcom/camss/camss-csid.c                     48459b46a9   → 51f20907ffde6
    m8-mdss-v6-20261202:drivers/gpu/drm/msm/msm_mdss.c                                       9087c4b290dba→ 259d362475c81
    m8-mdss-v6-20261202:arch/arm64/boot/dts/qcom/sm8750.dtsi                                 dd738d13df   → cf947acc5760
VERDICT: DRIFT（rc=1）
```
读数与 12-03 报告逐位互证：`m8` 的 `259d362475c81f6a…` / `cf947acc57602aed…` = 报告 §R10 的
「mainline」列；`m4-c` 的 `51f20907ffde6ad2…` 与 `0852eb6f13154cfa…`（后者本轮判 `same`）
= 报告 §R1 的两行；`aw88461` 的 `aw88461.c` = `new file`（记录 `000000000000`，上游 404）判
`new-file`，与报告 §R11「mainline HTTP 404」一致。

**这里最值得记的一条**：`dpu-gamma` / `m1-u6` / `m4-c` 的**已发原件**（`-sent-`、`20261027`、
`20261031` 目录）记录的是**更早基线**的 pre-image ⇒ 对当前 mainline 判漂；而 12-01 重做的现役副本
一个都不漂：

```sh
bash scripts/upstream-blob-drift.sh --check --series $S/rebase-20261201/p3-dpu-gamma \
  --series $S/rebase-20261201/m1-u6-pas-dtbfw --series $S/rebase-20261201/a2-battmgr \
  --series $S/rebase-20261201/m4-c-camss-v2
```
```
rebase-20261201/p3-dpu-gamma     dpu_crtc.c       77a2d1f6700d0 → 77a2d1f6700d0a956b95785c40e3f0eabf0ba967 same
rebase-20261201/m1-u6-pas-dtbfw  qcom_q6v5_pas.c  e7dfad27e5263 → e7dfad27e526331f1fb9debe9ef3294ed723b8fd same
rebase-20261201/a2-battmgr       qcom_battmgr.c   58e238e6fb2a1 → 58e238e6fb2a157c7c8b94ab10bcef90332df075 same
rebase-20261201/m4-c-camss-v2    camss-csid.c     51f20907ffde6 → 51f20907ffde6ad2a40b787fdee6d6525e7603a2 same
rebase-20261201/m4-c-camss-v2    camss-video.c    0852eb6f13154 → 0852eb6f13154cfae7147ce39d22de64d14a5cba same
汇总: 系列 4 / 行 5 = same+new 5 | drift/gone 0 | unverified 0   ← rc=0
```
5/5 与报告 §R1 的 `patch_old` 列**逐位相同** ⇒ 门与人肉口径一致，且**门必须核现役副本**，
拿已发原件去核会得到「全是漂移」的误导性结论（这也是 depth-2 扫描存在的理由，§2.5）。

### R2 · 真漂类（换目标树后同一件立刻变红）

```sh
bash scripts/upstream-blob-drift.sh --check --series $S/dwc3-v17-20261130 --tree gregkh-usb@usb-next
```
```
dwc3-v17-20261130  drivers/usb/roles/class.c   edec139b68b5 → 8ea703e63ffbd38c500f69a63fcfd01c25a021df  drift
dwc3-v17-20261130  drivers/usb/dwc3/core.h      267c922ca11b → f635a9fbc151de7f5cf34472fb48370c0400b437  drift
dwc3-v17-20261130  （其余 4 行 same）
汇总: 系列 1 / 行 6 = same+new 4 | drift/gone 2 | unverified 0   ← rc=1
```
`class.c` 的 `8ea703e63ffb…` = 报告 §R9 的 `usb-next` 读数，**逐位相同**。
§R9 只点了 `class.c`；本轮多出一条 **`core.h` 在 `usb-next` 上也漂了**（报告没记，属本轮新增读数，
不改任何判定 —— 报告的口径是「v18 要对 `usb-next` 重切」，这条只是把范围从 1 个文件扩到 2 个）。

```sh
bash scripts/upstream-blob-drift.sh --check --series $S/battmgr-sdp-20261129-v17 --tree sre-power-supply@for-next
```
```
battmgr-sdp-20261129-v17  drivers/power/supply/qcom_battmgr.c  58e238e6fb2a1 → 0789303a59650d93e807eb5a2c335eb236159047  drift   ← rc=1
```
同一件对 mainline 是 `same`（§R1）。这就是 12-03 报告 §R2 的结论在机器门里的形状：**「漂不漂」
先取决于你拿哪棵树当基线**，所以 `tree_ref` 必须是记录的一部分，不能是全局默认值。

### R3 · 未漂类（rc=0）

- `dwc3-v17-20261130` 对 mainline：6/6 `same`（§R2 同一件换树即红，说明不是恒绿）。
- `m6-dsi-phy-v3-20261126`：`dsi_phy_7nm.c` `ce86dbf618` → `ce86dbf618893021…` `same`（= §R8）。
- `aw88461-20261201-v3`：binding `b9abb10942ba…`、`Kconfig ba59dabeeccd…`、`Makefile 3826f9e4fce8…`
  三行 `same` + 新文件 `new-file`（= §R11）。

### R4 · 不可核类（rc=2，不是绿）

```sh
bash scripts/upstream-blob-drift.sh --check --series $S/dpu-gamma-lut-v2-20261113-sent-20261117 \
                                     --tree drm-misc@drm-misc-next
```
```
dpu-gamma-lut-…-sent-20261117  drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c  drm-misc@drm-misc-next  42d0a529b4  -  unverified:html-body
汇总: 系列 1 / 行 1 = same+new 0 | drift/gone 0 | unverified 1   ← rc=2
```
`drm-misc` 匿名取件 302 到 gitlab 登录页（12-03 报告 §4.6 的同一个坑）。**若不做 HTML 嗅探**，
`git hash-object` 会把登录页算成一个稳定 sha ⇒ 每次跑都报同一个「漂移」⇒ 门会变成不可信的狼来了。
其它不可核样本本轮实测：
- 分支写错：`--tree sre-power-supply@nosuchbranch` ⇒ `unverified:branch-unreachable(http=404)`，rc=2
  （不是「一整批 pre-image 消失」）。
- cgit 对某些非文本路径回 HTML：全量扫里 `m6-b5-v2-20261102:.../registers/display/dsi.xml` ⇒
  `unverified:html-body`，rc 里算不可核。
- 网络抖一下：本轮真遇到过一次（`torvalds` 探活 `curl-rc=124`）⇒ 193 行全 `unverified`，rc=2。
  **这是刻意的 fail-closed**：宁可整批「不可核」也不给绿。代价是网络抖动会把一次运行放大成整批
  不可核 —— 处置 = 重跑（一次探活失败会进 `BRANCH_OK` 缓存，所以只白花 10 s，不是 193×10 s）。

### R5 · 全量断面（默认扫法，rc=1）

```sh
bash scripts/upstream-blob-drift.sh --check > drift.tsv      # 5m03s（含 193 次 GET）
```
```
汇总: 系列 64 / 行 193 = same+new 116 | drift/gone 76 | unverified 1
```
其中 `drift 66 / gone 10 / new-file 20 / same 96`；不可核 1（上面那条 `dsi.xml`）。
**断面时刻 `2026-12-03T14:58Z`**，系列数/行数会随并发 lane 的工作面变动（本轮亲眼看它从 57 系列 /
176 行 → 58 / 178，因为另一个 lane 当时新建了 `patches/upstream/drm-panel-failed-state-20261203/`）
⇒ 重跑的行数不必与这里逐行相同，**判定分布**才是可比的。
说明**不要**把全量 rc=1 当成「现在有 76 处要 rebase」：全量扫包含大量**已作废 draft**、更早基线的
已发原件（§R1 的规律）、以及 `patches/upstream/` 里混着的 **userland 系列**（`phoc-*`、
`wayland-navigation-intent`，它们的树是 wayland/freedesktop 仓，拿内核树核必然 404）。脚本对
「一个系列全部文件都 404」会打一条点名提示（本轮命中：`elden-dts-v12-20261201`、
`phoc-im-keyboard-grab-2026-10-18`）：
```
 提示: 下列系列「全部文件在上游均不存在」⇒ 记录的前像不是内核上游（自带前像 / userland 系列）;
       要对着它们自己的树核，请在各自 BASELINE.tsv 里 pin tree_ref: elden-dts-v12-20261201 phoc-im-keyboard-grab-2026-10-18
```
投递前的正确用法是 `--series` 点名（§R1 那样），全量扫的用途是「周期性体检 / 找被忘掉的件」。

## §6 基线记录格式 + 怎么给已有系列生成

**格式**（最小三列，现行唯一写法）：

```
# <系列名> 基线记录（<UTC> 生成）
# 格式: file<TAB>tree_ref<TAB>blob_id（blob_id = 生成时刻目标树里的 blob）
# 由 scripts/upstream-blob-drift.sh --write-baseline 写；手工改前先跑 --check 对照
drivers/power/supply/qcom_battmgr.c	torvalds@master	58e238e6fb2a157c7c8b94ab10bcef90332df075
```

- `blob_id` 写全 40 位；门对「缩写 vs 全长」按**前缀**比对，所以手工写 13 位也能用。
- **一个文件可以 pin 不同的树**：要核 `usb-next` 的件就把那几行写成 `gregkh-usb@usb-next`；
  其余行留 mainline。这样一次 `--check` 就能同时核两条基线（`--tree` 只覆盖「从 index 行派生」的行）。

**给已有系列生成**（本轮**未**执行，只是操作口径）：

```sh
# 1) 先看不漂不漂（不许盲写基线：把漂掉的现值写进去 = 自己给自己发合格证）
bash scripts/upstream-blob-drift.sh --check --series patches/upstream/<系列>
# 2) 确认记录值与你要核的树一致后，再落盘（覆盖写，按 file 排序）
bash scripts/upstream-blob-drift.sh --write-baseline patches/upstream/<系列> --tree torvalds@master
# 3) 落盘后复跑，必须 rc=0；rc≠0 说明写的时候取的树和你以为的不一样
bash scripts/upstream-blob-drift.sh --check --series patches/upstream/<系列>
```

不批量写的理由（写给 L0）：`--write-baseline` 的语义是「把**现在**的现值定成基线」，
对 76 个漂移行批量执行等于**把漂移合法化**（它们本来就该 rebase，不该被重新钉到新基线上）。
只有「已确认要换基线」的件才该写。另外 `--write-baseline` 是脚本里**唯一**会动仓库的选项，
而且任何一行不可核 ⇒ rc=2 且**一个字节都不写**（不许半张表冒充基线，本轮已在 `/tmp` 副样本上验过）。

## §7 已知局限（诚实清单）

1. **cgit 代理 / TLS / 限流**：`git.kernel.org` 走匿名 HTTPS，网络抖动、429、公司代理都会变成
   `unverified:*`（rc=2）。本轮的处置是 fail-closed + 重跑，不做自动重试（重试会把总时长预算吃掉）。
2. **`tree_ref` 可能过期**：`master` / `for-next` 是移动靶。`BASELINE.tsv` 里写死 `torvalds@master`
   只表示「对着主干当前头」，不锁定某个 commit。要锁 commit 目前做不到（cgit `plain/` 不接 commit id
   的等价取法一致路径，需另加 `git ls-remote` 取 ref→sha 再比对，本轮不在范围内）。
3. **blob 相同 ≠ diff 可应用**（§1）。门的 rc=0 只说明「pre-image 没动」；`apply --check` /
   `checkpatch` / `dtbs_check` 仍是 `send-preflight.sh` + `gate-upstream-dtbs.sh` 的活。
   反向也真发生过（§5 R2 的 m8：blob 变了但 apply rc=0）。
4. **多枚系列里 patch N>1 的 pre-image 是「系列内中间态」**：脚本对每个文件取**系列里最先提到它的
   那枚**补丁的 `index` 旧值（`find|sort` ⇒ 0001 起）。这是对的（没被前序补丁碰过的文件，其 pre-image
   就是上游内容），但**前提是系列目录里的补丁顺序正确**；目录里混进跨系列/乱序补丁时该行会判错，
   症状是「莫名 drift」，此时该文件应在 `BASELINE.tsv` 里显式 pin。
5. **rename 的路径取 a 侧**（pre-image 侧）。取 b 侧会核到补丁自己产出的新路径（上游当然 404），
   本轮就是这么踩了一次（`nt36536` 的 `novatek-nvt-ts-core.c` 假 `gone`），已修并写进脚本注释。
6. **非内核系列不可判**：`patches/upstream/` 里混着 userland 件（wayland/phoc）。默认树是内核树 ⇒
   它们只会得到 `gone`（被算进 drift）。脚本用「全 404 系列」提示点名，但**根治靠各自 pin `tree_ref`**，
   本轮不动它们的目录（禁改 `patches/**`）。
7. **`recorded = 0{7,}` + 上游 404 ⇒ `new-file`（判未漂）**。这是有意的：新文件补丁的 pre-image
   本来就是「不存在」。代价是「上游已有同名但内容不同的文件」这一种漂移会被判成 `drift`（正确），
   而「上游刚把该文件删了」也会落到 `gone`（正确）。
8. **`dsi.xml` 之类非文本路径** cgit 回 HTML ⇒ 恒 `unverified`（rc=2 噪音源）。这类文件应改用
   `local:` 树核（对着本地内核克隆）。
9. **不认「在飞」**：默认全扫，全量 rc=1 是常态（§R5）。判定职责留给台账 + `--series`。
10. **性能**：每次运行 ~1.4 s/路径（193 行 ≈ 3–5 min）。要更快只能并发（本轮没做：并发会把
    「总超时」语义复杂化，且 cgit 侧不友好）。

## §8 要不要接进 `scripts/check-doctor.sh`（本轮**不接**）

结论：**本轮不接，接线由 L0 决策**。给出接线前后的判断依据：

**该接的理由**：这是 §3 第 10 条的机器化；`check-doctor.sh` 是仓里唯一「全仓体检」入口，
把门放在那里最容易被每个 cycle 顺带跑到，人肉 blob 比对就能真正退休。

**接之前必须先解决的三个问题**：

1. **rc 语义不同构**。doctor 的既有门大多是「本地事实」，秒级、确定；本门要联网、要 3–5 min、
   并且**会因为网络给出 rc=2**。直接把 rc=2 塞进 doctor 的聚合判定，会让「断网」看起来像
   「仓库不健康」。建议接线形状：doctor 里作为 **可跳过项**（`--no-net` 时 SKIP 并印原因），
   且 rc=2 记 **WARN 不记 FAIL**（但**不许记 PASS**），rc=1 才是 FAIL。
2. **默认扫法要先换**。doctor 应只跑「在飞清单」（`--series` 点名，或用台账派生），
   不能跑默认全扫 —— 否则 76 行历史 drift 会让 doctor 长期红，红久了就没人看了（= 门失效）。
   在飞清单从哪来（`TASKS/UPSTREAM.md` §3 表 / `patches/upstream/rebase-20261201/*`）需要 L0 定，
   本 lane 不猜。
3. **超时预算**。doctor 目前是快体检；本门默认 900 s 上限、实测 3–5 min（全量）。
   接进去要么只跑在飞子集（秒级–30 s），要么给 doctor 加「慢门」分段。

**给 L0 的一行建议**：先在 `send-preflight.sh` 的 SEND 模板侧用（投递前 rc=1 即拒发、rc=2 即
「先修网络/树名再投」），doctor 侧等 §8.1/§8.2 的形状定下来再接。

## §9 交付自验（三个 rc 原样抄录）

```sh
$ bash -n scripts/upstream-blob-drift.sh
rc=0

$ bash scripts/upstream-blob-drift.sh --self-test
...
SELF-TEST PASS：三条断言全中（会红、会绿、不可核不给绿）
rc=0                       # 完整输出见 §4

$ bash scripts/upstream-blob-drift.sh --check            # 默认全扫（64 系列 / 193 行 / 5m03s）
汇总: 系列 64 / 行 193 = same+new 116 | drift/gone 76 | unverified 1
VERDICT: DRIFT（rc=1）—— 上列系列原样重投会被拒/冲突，先 rebase 再谈可发
rc=1
```
> 全量 rc=1 的构成见 §R5：包含已作废 draft 与 userland 系列，**不代表** 76 处今天要 rebase。
> 在飞子集（§R1）的读数是 15 未漂 / 5 漂，且其中 4 行是「已发原件 vs 现役副本」的基线差，
> 现役副本（`rebase-20261201/*`）是 5/5 未漂。

产物：`scripts/upstream-blob-drift.sh`（665 行，sha256
`0b1da0d55cbce3a611c08a3324882740c57cf657e58b88ad7f606194ad83d939`，`bash -n` rc=0）。
本报告 sha256 见交付回报。

**未**改动 `check-doctor.sh` / `send-preflight.sh` / `patches/**`（本 lane 的全部写盘
= 上面两个新文件）。`git status --porcelain` 里属于本 lane 的只有这两行：

```
?? archive/20261219-reports-old/upstream-blob-drift-gate-20261203.md     ← 本 lane
?? scripts/upstream-blob-drift.sh                   ← 本 lane
```

同一份状态里另有若干**并发 lane**的改动（`scripts/send-preflight.sh`、`TASKS/NEXT.md`、
`archive/20261219-reports-old/pending-approvals-20261203.md`、`reports/artifacts/send-preflight/g7-*.txt`）——
不是本 lane 的产物，也不在本 lane 的改动面内；工作区在收工期间一直在变，故不逐行照抄。

**跨 lane 观察（只报告，不介入）**：收工前发现另一个 lane 已在 `scripts/send-preflight.sh` 里加了
**G7 = upstream-blob-drift（opt-in `--with-blob-drift`）**，调用形状 =
`bash scripts/upstream-blob-drift.sh --check --series "$SERIES" --max-seconds 240`，rc=1 判红、
rc=2 默认只 `[warn]`、`--blob-drift-strict` 才判红 —— **与本脚本的 CLI 和退出码语义一致**（§3），
参数对得上，没有接口冲突。由此产生的两条新约束，请后续维护者注意：

1. **本脚本的 stdout 必须保持「干净 TSV」**（诊断/汇总一律走 stderr）。G7 用
   `awk -F'\t' 'NF>=6 && $6=="drift"'` 从合并流里挑行；一旦往 stdout 塞人话，G7 的漂移清单会取空。
2. `--max-seconds 240` 是单系列调用的预算，对单系列（1–14 个文件）足够；**全量扫别用它**（§R5 实测
   3–5 min）。

该 lane 的实现本 lane **未验证**（不在本次授权范围内，也不在我的改动面内）。
