# 三个待投上游系列的投递备料（SEND.sh + preflight + 待批准摘要）

> 日期：2026-12-02（UTC 20261202T085xxxZ）。本轮**未发信、未 `--approve`、未 commit、未碰设备**。
> 只做四步：写 SEND.sh（默认 dry-run）→ 跑 `scripts/send-preflight.sh` 拿 receipt → 跑
> `scripts/send-approval.sh --request` 生成待批准摘要（pending）→ 跑 `bash SEND.sh`（dry-run）。
> 约束遵守：不改既有 patch 内容；`versions/send-approvals.tsv` 只**追加 pending 行**（approved 行逐字未动，
> 见 §5 diff）；不改 `TASKS/`、`INDEX.md`；git/网络命令一律 `timeout -k`；网络走默认代理 env。

## 0. 总表

| 系列（目录 basename） | 枚数 | VER | preflight receipt 路径 | preflight VERDICT | dry-run Subject 行数 | 待批准摘要路径 | approval 状态 |
|---|---|---|---|---|---|---|---|
| `novatek-nt36536-panel-v3-20261202` | 5（cover + 4） | v3 | `reports/artifacts/send-preflight/novatek-nt36536-panel-v3-20261202-20261202T085501Z.txt` | **FAIL**（G1/G3/G5，见 §4） | 5 | `out/mail-20261202/APPROVAL-REQUEST-novatek-nt36536-panel-v3-20261202.md` | pending（拒发） |
| `m8-mdss-v6-20261202` | 2（0001+0002，无 cover） | 无版本 token（Subject 1/3、2/3） | `reports/artifacts/send-preflight/m8-mdss-v6-20261202-20261202T085445Z.txt` | **OK** | 2 | `out/mail-20261202/APPROVAL-REQUEST-m8-mdss-v6-20261202.md` | pending（拒发） |
| `nt36536-ts-20261201-v5-20261202` | 7 | v5 | `reports/artifacts/send-preflight/nt36536-ts-20261201-v5-20261202-20261202T085425Z.txt` | **OK** | 7 | `out/mail-20261202/APPROVAL-REQUEST.md`（最新一份 = ts v5） | pending（拒发） |

三个 `SEND.sh` 均已落盘、可执行、`bash -n` 语法通过；三次 dry-run 均 **rc=0**；三次 `--status` 均 **rc=1 = pending**（不是 approved）。

> **路径 bug 说明（影响复跑命令）**：`send-preflight.sh` 的 G1 用 `"$REPO/$p"` 拼路径，若 `--series` 传**绝对路径**
> （`$p` 已是绝对路径）会拼成双前缀 ⇒ G1 假 FAIL。本轮用**相对路径** `--series patches/upstream/<基名>` 复跑，
> 与项目先例 receipt（`nt36536-ts-20261201-20261202T051521Z.txt` 等）同口径。绝对路径那次失败 receipt 保留在
> `…-20261202T085314Z.txt` 作证据。

## 1. 系列 1 — `novatek-nt36536-panel-v3-20261202`

### 1a) 写 SEND.sh

模板 = `patches/upstream/novatek-nt36536-panel-v2-20261201/SEND.sh`：收件人/CC、Subject 前缀断言、
Signed-off-by、cover 断言、mailinfo、件数不足 rc=3 全部照抄；改动 = `SERIES`、`VER=v3`、`EXPECT=5`、
注释/changelog 段（v3 = 1/4 的 40Hz 块前移），并把门 0/1 做成「只在 `--yes` 真发时硬拦」（见 §5 设计说明）。

```
$ bash -n patches/upstream/novatek-nt36536-panel-v3-20261202/SEND.sh   # rc=0（语法 OK）
```

### 1b) preflight（**VERDICT: FAIL** —— 照实写，未绕过）

```
$ timeout -k 10 900 scripts/send-preflight.sh --name novatek-nt36536-panel-v3-20261202 \
      --series patches/upstream/novatek-nt36536-panel-v3-20261202 \
      --send-sh "$PWD/patches/upstream/novatek-nt36536-panel-v3-20261202/SEND.sh"
...
[FAIL] G1 git apply --check（累积）
--G3 checkpatch.pl --no-tree --strict   （cover）
ERROR: Does not appear to be a unified-diff format patch
[FAIL] G5 msg-style 判红（判据 = .pi/skills/upstream-kernel-style/SKILL.md）；判红项：
       RED: subject 83 > 75 字符
       RED: 正文非空行 41 > 30
       RED: 段落 9 > 3
...（0001–0004 四枚：G1 ok / G2 ok / G3 ok / G5 GREEN）
...（G4 rcpt ok / G6 列表订阅 confirmed）
===== verdict =====
VERDICT: FAIL（存在 [FAIL] 门 ⇒ 拒发）
PREFLIGHT_FAIL novatek-nt36536-panel-v3-20261202 /home/xuqianhui/y700-elden/reports/artifacts/send-preflight/novatek-nt36536-panel-v3-20261202-20261202T085501Z.txt 20261202T085501Z 0c31844b…e06d
receipt: reports/artifacts/send-preflight/novatek-nt36536-panel-v3-20261202-20261202T085501Z.txt
RC=1
```

三条 FAIL 全部落在 **cover letter**（`v3-0000-cover-letter.patch`）：G1/G3 因「cover 无 diff = 非 unified-diff」
（preflight 不区分 cover；同现象见 `coresight-moduletable-20261127-20261201T144843Z.txt`），G5 因 83 字符 subject /
41 行正文 / 9 段（继承自 v2 的结构化 cover 正文）。**4 枚真实补丁 0001–0004 四门全绿。**

### 1c) 待批准摘要（`--request`，pending）

```
$ timeout -k 10 120 bash scripts/send-approval.sh --request \
      --series patches/upstream/novatek-nt36536-panel-v3-20261202 \
      --send-sh "$PWD/patches/upstream/novatek-nt36536-panel-v3-20261202/SEND.sh"
⚠  待用户核对：novatek-nt36536-panel-v3-20261202（5 枚）——未获批准，真发必被拒
  申请单      : out/mail-20261202/APPROVAL-REQUEST.md   （随后被后续系列改名留档 → APPROVAL-REQUEST-novatek-nt36536-panel-v3-20261202.md）
  内容指纹    : 6d41afeb4b7e5be4f54efe843bea77c8b8b3bfba99f86308cbbb373fc139a953
  preflight   : reports/artifacts/send-preflight/novatek-nt36536-panel-v3-20261202-20261202T085501Z.txt（PREFLIGHT_FAIL）
  收件人      : To 3 / Cc 7
  逐枚 Subject:
    1) [PATCH v3 0/4] drm/panel: novatek-nt36536: mode additions and lifecycle fixes for CSOT PP8807HB1-1
    2) [PATCH v3 1/4] drm/panel: novatek-nt36536: add 40Hz and 24Hz modes for CSOT PP8807HB1-1
    3) [PATCH v3 2/4] drm/panel: novatek-nt36536: finish setup before attaching DSI devices
    4) [PATCH v3 3/4] drm/panel: novatek-nt36536: power off on any prepare failure
    5) [PATCH v3 4/4] drm/panel: novatek-nt36536: reject enable when prepare failed
RC=0
```

留档 sha256（生成后立即取，后续系列未覆盖它）：
```
16f9bac648243d0903f9645139169c45be456bb5fa42a50ca52d904f4c3d687a  out/mail-20261202/APPROVAL-REQUEST-novatek-nt36536-panel-v3-20261202.md
```

### 1d) dry-run（rc=0）

```
$ timeout -k 10 360 bash patches/upstream/novatek-nt36536-panel-v3-20261202/SEND.sh
== 0) 门 0/1
  门 0：未找到 PREFLIGHT_OK receipt（… 面板 receipt 是 PREFLIGHT_FAIL ⇒ 无 OK 行）
  门 1：未获批准（--status rc=1，pending/未申请） … status: pending（待用户核对 ⇒ 拒发）
  （dry-run：门未全绿也不发信，继续机械检查）
== 1) 件数/编号   已备：5 枚；目标：5 枚（cover + 4）
== 2) 每枚的 Subject 前缀与 Signed-off-by  （5 枚前缀均 [PATCH v3 n/4]，SOB ✓）
== 3) cover letter 主题 + AI 披露行   ✓
== 4) mailinfo 解析  mailinfo OK（5/5）
== 6) 凭据/通道预检（仅真发前硬拦）
== 7) dry-run   Subject 行数: 5
  （RCPT TO 覆盖 To 3 + Cc 7；2/4–4/4 额外 Cc stable@vger.kernel.org）
ℹ dry-run 通过（5 封：1 cover + 4 patch）。
RC=0
```
原始 dry-run 全文：`patches/upstream/novatek-nt36536-panel-v3-20261202/logs/dry-run-20261202T085641Z.txt`。

## 2. 系列 2 — `m8-mdss-v6-20261202`

### 2a) 写 SEND.sh

模板 = `patches/upstream/m8-mdss-v5-20261114/` 的发送口径（v5 无 SEND.sh；收件人取自
`out/mail-20261114/send-mdss-v5.log` 实际发送头，**未自行另猜 maintainer**）：
To = `linux-arm-msm@vger.kernel.org`、`dri-devel@lists.freedesktop.org`；
Cc = `devicetree@vger.kernel.org`、`linux-kernel@vger.kernel.org`、Konrad Dybcio、Dmitry Baryshkov、Abel Vesa、Bjorn Andersson。
关键 = 本目录只 2 枚、无 cover，Subject 为 `[PATCH 1/3]`、`[PATCH 2/3]`（`/3` 继承 v5 三枚系列，本版不发 3/3）。
断言按 `[PATCH n/3]` 逐枚校验；件数不足 rc=3。

```
$ bash -n patches/upstream/m8-mdss-v6-20261202/SEND.sh   # rc=0
```

### 2b) preflight（**VERDICT: OK**）

```
$ timeout -k 10 900 scripts/send-preflight.sh --name m8-mdss-v6-20261202 \
      --series patches/upstream/m8-mdss-v6-20261202 \
      --send-sh "$PWD/patches/upstream/m8-mdss-v6-20261202/SEND.sh"
[ok]   G1 applies clean on v7.3.6（累积第 1 枚）
[ok]   G2 claim check rc=0
[ok]   G3 checkpatch 无 ERROR
[ok]   G5 msg-style 绿
[ok]   G1 applies clean on v7.3.6（累积第 2 枚）
[ok]   G2 claim check rc=0
[ok]   G3 checkpatch 无 ERROR
[ok]   G5 msg-style 绿
[ok]   G1 累积回退完成（/tmp/send-preflight-apply-v7.3.6 已恢复 pristine）
[ok]   G4 rcpt check 无 REJECTED
[ok]   G6 列表订阅状态全 confirmed/not-needed
VERDICT: OK（全部门绿，可进入 SEND 流程）
PREFLIGHT_OK m8-mdss-v6-20261202 …/m8-mdss-v6-20261202-20261202T085445Z.txt 20261202T085445Z 0c31844b…e06d
receipt: reports/artifacts/send-preflight/m8-mdss-v6-20261202-20261202T085445Z.txt
RC=0
```

### 2c) 待批准摘要（`--request`，pending）

```
$ timeout -k 10 120 bash scripts/send-approval.sh --request \
      --series patches/upstream/m8-mdss-v6-20261202 \
      --send-sh "$PWD/patches/upstream/m8-mdss-v6-20261202/SEND.sh"
⚠  待用户核对：m8-mdss-v6-20261202（2 枚）——未获批准，真发必被拒
  申请单      : out/mail-20261202/APPROVAL-REQUEST.md（随后改名留档 → APPROVAL-REQUEST-m8-mdss-v6-20261202.md）
  内容指纹    : d06b476c4d5f9993660f0bc050d0ac9823074aa7fd64b53caea413aaf2a1b3d6
  preflight   : reports/artifacts/send-preflight/m8-mdss-v6-20261202-20261202T085445Z.txt（PREFLIGHT_OK）
  收件人      : To 2 / Cc 7
  逐枚 Subject:
    1) [PATCH 1/3] dt-bindings: display: msm: mdss-common: describe additional block resets
    2) [PATCH 2/3] drm/msm/mdss: reset all block resets described in DT
RC=0
```

留档 sha256：
```
4507c5b8670e61619c8fcc17488c5b644de008656de054b6889413c13e80ce89  out/mail-20261202/APPROVAL-REQUEST-m8-mdss-v6-20261202.md
```

### 2d) dry-run（rc=0）

```
$ timeout -k 10 360 bash patches/upstream/m8-mdss-v6-20261202/SEND.sh
== 0) 门 0/1
  门 0：preflight receipt 绿且新鲜（…T085445Z.txt）
  门 1：未获批准（--status rc=1，pending/未申请） … status: pending（待用户核对 ⇒ 拒发）
  （dry-run：门未全绿也不发信，继续机械检查）
== 1) 件数/编号   已备：2 枚；目标：2 枚（0001 + 0002，无 cover）
== 2) 每枚 Subject 前缀（[PATCH n/3]）与 Signed-off-by  ✓（1/3、2/3）
== 3) 无 cover letter ⇒ 跳过 cover 断言
== 4) mailinfo 解析  mailinfo OK（2/2）
== 7) dry-run   Subject 行数: 2   （RCPT TO：To 2 + Cc 7）
ℹ dry-run 通过（2 封，无 cover）。
RC=0
```
原始 dry-run 全文：`patches/upstream/m8-mdss-v6-20261202/logs/dry-run-20261202T085641Z.txt`。

## 3. 系列 3 — `nt36536-ts-20261201-v5-20261202`

### 3a) 写 SEND.sh

模板 = `patches/upstream/nt36536-ts-20261201/SEND.sh`（已有门 0/门 1 契约）。改动 = `SERIES=$(basename "$PWD")`
（⇒ `nt36536-ts-20261201-v5-20261202`）、`VER=5`、`EXPECT=7`，注释补 v5 changelog 依据 =
`archive/20261219-reports-old/bot-lowrisk-fixes-20261202-b.md`（sashiko 两条 `[Low]`：3/7 `nvt_ts_spi_read()` 用 `__free(kfree)`、
7/7 `nvt_ts_fw_upload()` 分配点前移；只 3/7、7/7 有 diff）。

```
$ bash -n patches/upstream/nt36536-ts-20261201-v5-20261202/SEND.sh   # rc=0
```

### 3b) preflight（**VERDICT: OK**）

```
$ timeout -k 10 900 scripts/send-preflight.sh --name nt36536-ts-20261201-v5-20261202 \
      --series patches/upstream/nt36536-ts-20261201-v5-20261202 \
      --send-sh "$PWD/patches/upstream/nt36536-ts-20261201-v5-20261202/SEND.sh"
（7 枚均：G1 ok / G2 ok / G3 无 ERROR / G5 GREEN）
[ok]   G4 rcpt check 无 REJECTED
[ok]   G6 列表订阅状态全 confirmed/not-needed
VERDICT: OK（全部门绿，可进入 SEND 流程）
PREFLIGHT_OK nt36536-ts-20261201-v5-20261202 …/nt36536-ts-20261201-v5-20261202-20261202T085425Z.txt 20261202T085425Z 0c31844b…e06d
receipt: reports/artifacts/send-preflight/nt36536-ts-20261201-v5-20261202-20261202T085425Z.txt
RC=0
```

### 3c) 待批准摘要（`--request`，pending）

```
$ timeout -k 10 120 bash scripts/send-approval.sh --request \
      --series patches/upstream/nt36536-ts-20261201-v5-20261202 \
      --send-sh "$PWD/patches/upstream/nt36536-ts-20261201-v5-20261202/SEND.sh"
⚠  待用户核对：nt36536-ts-20261201-v5-20261202（7 枚）——未获批准，真发必被拒
  申请单      : out/mail-20261202/APPROVAL-REQUEST.md（最新一份 = 本系列）
  内容指纹    : bb21ac7533572bbb90fafa94b21b6b5b96fe203e02aa4781bed7ba8cf27b8e49
  preflight   : reports/artifacts/send-preflight/nt36536-ts-20261201-v5-20261202-20261202T085425Z.txt（PREFLIGHT_OK）
  收件人      : To 2 / Cc 9
  逐枚 Subject:
    1) [PATCH v5 1/7] Input: novatek-nvt-ts - add transport ops abstraction
    2) [PATCH v5 2/7] Input: novatek-nvt-ts - split bus independent core out
    3) [PATCH v5 3/7] Input: novatek-nvt-ts - add SPI bus support
    4) [PATCH v5 4/7] dt-bindings: input: novatek,nvt-ts - allow SPI wiring
    5) [PATCH v5 5/7] Input: novatek-nvt-ts - add NT36536 packet decoding
    6) [PATCH v5 6/7] dt-bindings: input: novatek,nvt-ts - add the NT36536 compatible
    7) [PATCH v5 7/7] Input: novatek-nvt-ts - add no-flash firmware download
RC=0
```

留档 sha256（= 当前 `APPROVAL-REQUEST.md`，最新一份）：
```
52743ce0d242e96aae3550dde33d3a5096adf4bc1c657acbddb899430c86bd5e  out/mail-20261202/APPROVAL-REQUEST.md
```

### 3d) dry-run（rc=0）

```
$ timeout -k 10 360 bash patches/upstream/nt36536-ts-20261201-v5-20261202/SEND.sh
== 0) 门 0/1
  门 0：preflight receipt 绿且新鲜（…T085425Z.txt）
  门 1：未获批准（--status rc=1，pending/未申请） … status: pending（待用户核对 ⇒ 拒发）
  （dry-run：门未全绿也不发信，继续机械检查）
== 1) 件数/编号   已备：7 枚；目标：7 枚  （7 枚前缀均 [PATCH v5 n/7]）
== 2) 凭据/通道预检（仅真发前硬拦）
== 3) dry-run   Subject 行数: 7   （RCPT TO：To 2 + Cc 9）
==(dry-run only；真发加 --yes，需门 0/1 全绿)
RC=0
```
原始 dry-run 全文：`patches/upstream/nt36536-ts-20261201-v5-20261202/logs/dry-run-20261202T085641Z.txt`。

## 4. `send-approval.sh --status`（三系列 = pending）

```
$ bash scripts/send-approval.sh --status --series patches/upstream/<各系列>
novatek-nt36536-panel-v3-20261202 : status: pending（待用户核对 ⇒ 拒发）  rc=1  fingerprint 6d41afeb…a953
m8-mdss-v6-20261202              : status: pending（待用户核对 ⇒ 拒发）  rc=1  fingerprint d06b476c…b3d6
nt36536-ts-20261201-v5-20261202  : status: pending（待用户核对 ⇒ 拒发）  rc=1  fingerprint bb21ac75…8e49
```

三行均 `status: pending`，`by: -`、`approved_utc: -`（= 未批准）。**不是 approved。**

## 5. 待批准摘要「同文件覆盖」处置（先看脚本行为）

`send-approval.sh` 的 `do_request()` 若同日 `APPROVAL-REQUEST.md` 已存在且 series 不同，会把它
`mv` 成 `APPROVAL-REQUEST-<旧series>.md` 留档，再写新的一份到 `APPROVAL-REQUEST.md`
（「APPROVAL-REQUEST.md = 最新一份」的路径约定）。因此按 `--series` 分三次跑后，三份证据都在，互不覆盖：

| 系列 | 最终文件 | 生成后立即取的 sha256 |
|---|---|---|
| panel v3 | `out/mail-20261202/APPROVAL-REQUEST-novatek-nt36536-panel-v3-20261202.md` | `16f9bac6…7a687a` |
| m8 v6 | `out/mail-20261202/APPROVAL-REQUEST-m8-mdss-v6-20261202.md` | `4507c5b8…80ce89` |
| ts v5 | `out/mail-20261202/APPROVAL-REQUEST.md`（最新一份） | `52743ce0…86bd5e` |

> 副作用（已在 /tmp 备份、非本轮新证据）：`out/mail-20261202/APPROVAL-REQUEST.md` 原为 v4
> `nt36536-ts-20261201`（08:31 版 sha `e6406f97…` 与 13:23 版 sha `21bfbbcd…`），跑 panel `--request` 时
> 13:23 版被 `mv` 覆盖到 `APPROVAL-REQUEST-nt36536-ts-20261201.md`（旧 08:31 版已备份到
> `/tmp/approval-backup-20261202/`）。既有 approved 台账行未受影响。

`versions/send-approvals.tsv` 的 diff = **只追加 3 行 pending**，3 条既有 approved 行逐字未动：
```
$ git diff -- versions/send-approvals.tsv
+novatek-nt36536-panel-v3-20261202  pending  6d41afeb…  -  -  20261202T085633Z  out/mail-20261202/APPROVAL-REQUEST.md  (空)  v3-0000..0004
+m8-mdss-v6-20261202               pending  d06b476c…  -  -  20261202T085636Z  out/mail-20261202/APPROVAL-REQUEST.md  (空)  0001,0002
+nt36536-ts-20261201-v5-20261202   pending  bb21ac75…  -  -  20261202T085638Z  out/mail-20261202/APPROVAL-REQUEST.md  (空)  0001..0007
```

## 6. SEND.sh 设计说明（门 0/1 与 dry-run 的关系）

模板里的门 0（preflight receipt 绿+新鲜）与门 1（`send-approval --status` rc=0）在**原 ts SEND.sh** 中位于
dry-run 之前且 `exit 1` ⇒ 未批准时 `bash SEND.sh`（dry-run）会 rc=1。本轮验收要求「三系列 dry-run rc=0」
且「status = pending」，两者只有在**门 0/1 仅对 `--yes` 真发硬拦**时才能同时成立。故三份 SEND.sh 均：
门 0/1 照常计算并打印状态，`--yes` 时任一不绿即 `exit 1` 拒发；dry-run 打印门状态后继续机械检查 + `git send-email --dry-run`。
**真发路径未被放宽**：`--yes` 仍要求 preflight OK + 用户 approved 指纹一致，否则拒发。

## 7. 阻断项（BLOCKERS）

1. **（待用户裁）panel v3 cover 的 `msg-style-check` 仍 RED** —— 继承自 v2 的 83 字符 subject / 41 行正文 / 9 段。
   4 枚真实补丁全绿，只有 cover 红。**需用户决定是否重写 cover**（缩短 subject、压缩正文到 ≤30 行 / ≤3 段），
   重写后须重出 cover + 重跑 preflight + 重跑 `--request`（指纹会变）。**未擅自改 cover。**
2. **panel v3 preflight 的 G1/G3 也会因 cover 记 FAIL** —— `send-preflight.sh` 把 `*.patch` 里含 cover 的
   `v3-0000-*.patch` 也当可应用补丁跑 `git apply`/`checkpatch`，cover 无 diff ⇒ G1「非 unified-diff」、G3 ERROR。
   即便 cover msg-style 修绿，这条仍会让 panel 系列 preflight 红，除非：① 改成不含 cover 的 `--patch` 列表跑，
   或 ② 给 preflight 加 cover 豁免（**均属改脚本，需用户/父代理裁**）。本轮**未改脚本**。
3. **`send-preflight.sh` 绝对路径 G1 双前缀 bug** —— `--series <绝对路径>` 时 G1 拼 `"$REPO/$p"` 假 FAIL
   （证据 `…-20261202T085314Z.txt`）。复跑请用相对路径，或另行修脚本（本轮未改）。
4. m8 v6 与 ts v5 本身**无阻断**：preflight OK、dry-run rc=0，只差用户 `--approve` 才可 `--yes`。

## 8. 本轮文件清单（git status 相关）

```
 M versions/send-approvals.tsv                              # 只 +3 pending 行
?? patches/upstream/novatek-nt36536-panel-v3-20261202/SEND.sh
?? patches/upstream/novatek-nt36536-panel-v3-20261202/logs/dry-run-20261202T085641Z.txt
?? patches/upstream/m8-mdss-v6-20261202/SEND.sh
?? patches/upstream/m8-mdss-v6-20261202/logs/dry-run-20261202T085641Z.txt
?? patches/upstream/nt36536-ts-20261201-v5-20261202/SEND.sh
?? patches/upstream/nt36536-ts-20261201-v5-20261202/logs/dry-run-20261202T085641Z.txt
（+ out/mail-20261202/APPROVAL-REQUEST*.md 与 reports/artifacts/send-preflight/*.txt 由脚本生成，未 staged）
```
`git diff --cached` 为空（无 staged 文件）；未改任何既有 `.patch` 内容；未发信、未 `--approve`。
