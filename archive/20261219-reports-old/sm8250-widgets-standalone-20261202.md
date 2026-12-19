# sm8250 widgets：按 Mark Brown 流程异议重投为独立单枚（2026-12-02）

> 产物 = `patches/upstream/sm8250-widgets-20261202/`（1 枚 patch + `SEND.sh` + `README.md`）、
> 回信草稿 `out/mail-20261202/re-widgets-mark-brown.txt`。
> 只新增文件；`board-dts-conformance-20261201/` 与 `out/mail-20261202/patches/`（历史件）未改。
> **未发送任何邮件。**

## 1. 为什么独立发

Mark Brown `<a5939937-5e59-4541-bebd-a3e0bc568365@sirena.org.uk>`（2026-12-01T14:34:35Z）原文：

> You've not copied me on the rest of the series so I don't know what's going on with dependencies.
> … Either copy everyone on the whole series or at least copy them on the cover letter …
> If there are no strong interdependencies then it's generally simplest to just send the patches separately

事实核对（`out/mail-20261202/SENT.md` §0 与 `logs/sent-*.txt`）：2026-12-01 那三枚是**三次独立
`git send-email`**（三份 `Message-ID` 各自成系列：`…120357.2465896-1-…` / `…120403.2467722-1-…` /
`…120404.2467804-1-…`），却各自保留 `[PATCH n/3]` 编号且无 cover letter ⇒ 他的抱怨成立：
收件人只被抄到其中一枚，看到的是一封「3/3 但 1/3、2/3 不见」的邮件。

他给的两条路，本轮走第二条（separately）：

| 路 | 本轮取否 | 理由 |
|---|---|---|
| 整系列全抄 + 有 cover letter | ✗ | 三枚分属 pci / leds / sound 三个不相交子系统，`get_maintainer.pl` 收件人集零重叠；合成跨子系统系列会引入假的合并顺序/归属问题 |
| **各枚单独发（独立 `[PATCH]`，各自全 Cc）** | ✓ | 无相互依赖：不改同一文件、不共享前置、各自可独立合入各自子系统树 |

本枚主体事实（pristine 树可复现，见 §3 G2）：`sound/soc/qcom/common.c:198` 读 `"widgets"`；
`qcom,apq8016-sbc-sndcard.yaml` 已声明同款属性；`qcom,sm8250.yaml` 没有 ⇒ dtbs_check 报
`'widgets' does not match any of the regexes`。

## 2. 收件人怎么算

```
$ cd build/elden-tree      # aebb72744764, v7.4-rc3, 工作区 clean
$ ./scripts/get_maintainer.pl --no-git-fallback --no-rolestats --no-multiline \
      Documentation/devicetree/bindings/sound/qcom,sm8250.yaml
Srinivas Kandagatla <srini@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, Conor Dooley <conor+dt@kernel.org>, linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
```

10 个收件人**全部**落进 `SEND.sh`，按角色分两栏（与历史 0003 投出件一致）：

- **To**：`srini@kernel.org, broonie@kernel.org, lgirdwood@gmail.com`（ASoC / QCom sndcard 维护者）
- **Cc**：`robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org`（binding 维护者）
  `+ linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, linux-kernel@vger.kernel.org`

⇒ 任务要求的六项（linux-sound@vger / devicetree@ / Mark Brown / Rob Herring / Krzysztof Kozlowski /
Conor Dooley）全覆盖，且不缺 get_maintainer 给出的另外四人（srini / lgirdwood / linux-arm-msm / lkml
——即 Mark 说的「copy everyone」）。dry-run `RCPT TO` 实打 10 条（§3 门 6）。

## 3. 逐门原始输出

### 门 1 `git apply --check`（两棵 pristine）

**(a) v7.3.6 = 原系列的验收基线**（`/home/xuqianhui/elden-cache/src/geekidos-linux` 的 `v7.3.6`
= `1a0388846138e`；原件 README 记的 `41f5cbb1b` 在该镜像里不存在，故用 `v7.3.6` tag，与
`send-preflight.sh` 的基线回退口径一致）：

```
$ git worktree add --detach /tmp/widg/wt-736 v7.3.6   # → 1a0388846138e Linux 7.3.6
$ cd /tmp/widg/wt-736 && git apply --check -v .../0001-dt-bindings-sound-qcom-sm8250-document-widgets.patch
正在检查补丁 Documentation/devicetree/bindings/sound/qcom,sm8250.yaml...
rc=0
```

**(b) `build/elden-tree` @ `v7.4-rc3` = `aebb72744764`（clean）**：

```
$ cd build/elden-tree && git apply --check -v .../0001-…-document-widgets.patch
正在检查补丁 Documentation/devicetree/bindings/sound/qcom,sm8250.yaml...
块 #1 成功应用于 76（偏移 3 行）
rc=0
```

⇒ 缺口在最新树上仍在（偏移 3 行 = 7.4-rc3 在那段前面多了 3 行），补丁两边都能干净应用。

### 门 2 `dt_binding_check`（补丁应用后）

```
$ cd /tmp/widg/wt-736 && git apply .../0001-…-document-widgets.patch   # M Documentation/devicetree/bindings/sound/qcom,sm8250.yaml
$ make -j4 O=/tmp/widg/obj DT_SCHEMA_FILES=Documentation/devicetree/bindings/sound/qcom,sm8250.yaml dt_binding_check
  CHKDT   /tmp/widg/wt-736/Documentation/devicetree/bindings
  LINT    /tmp/widg/wt-736/Documentation/devicetree/bindings
  STYLE   /tmp/widg/wt-736/Documentation/devicetree/bindings
  DTEX    Documentation/devicetree/bindings/sound/qcom,sm8250.example.dts
  DTC [C] Documentation/devicetree/bindings/sound/qcom,sm8250.example.dtb
make[1]: 离开目录“/tmp/widg/obj”
rc=0
```

### 门 3 `checkpatch.pl --strict`（stdin 喂，PITFALLS #725）

```
$ cd /tmp/widg/wt-736 && ./scripts/checkpatch.pl --no-tree --strict --no-signoff < .../0001-…-document-widgets.patch
total: 0 errors, 0 warnings, 0 checks, 10 lines checked

"[PATCH] dt-bindings: sound: qcom,sm8250: document widgets" has no obvious style problems and is ready for submission.
rc=0
```

### 门 4 `msg-style-check.py`（Konrad 风格硬线）

```
$ python3 scripts/msg-style-check.py patches/upstream/sm8250-widgets-20261202
== patches/upstream/sm8250-widgets-20261202/0001-dt-bindings-sound-qcom-sm8250-document-widgets.patch
   subject: dt-bindings: sound: qcom,sm8250: document widgets
   长度: 正文 11 行(不含 2 行 trailer) / 最长行 73 列 / 3 段
   OK
VERDICT: GREEN
rc=0
```

### 门 5 `send-preflight`（六门，逐门状态）

```
$ bash scripts/send-preflight.sh --name sm8250-widgets \
      --series patches/upstream/sm8250-widgets-20261202 --no-rcpt
# send-preflight receipt
series: sm8250-widgets
date_utc: 20261202T002156Z
baseline_tag: v7.3.6
tree: /tmp/send-preflight-apply-v7.3.6
patches: 1
  0001-dt-bindings-sound-qcom-sm8250-document-widgets.patch

===== 0001-dt-bindings-sound-qcom-sm8250-document-widgets.patch =====
--G1 git apply --check
[ok]   G1 applies clean on v7.3.6
--G2 patch-claim-check
[ok]   ref sound/soc/qcom/common.c:198 exists in pristine:
       | 	if (of_property_present(dev->of_node, "widgets")) {
== RESULT: PASS (rc 0)
[ok]   G2 claim check rc=0
--G3 checkpatch.pl --no-tree --strict
total: 0 errors, 0 warnings, 0 checks, 10 lines checked
[ok]   G3 checkpatch 无 ERROR
--G5 msg-style-check
VERDICT: GREEN
[ok]   G5 msg-style 绿

===== G6 mail-sub-check（列表订阅状态，#815）=====
== 列表收件人 4 个：linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
[ok]   linux-sound@vger.kernel.org                lore        confirmed  since 2026-11-30
[ok]   linux-arm-msm@vger.kernel.org              lore        confirmed  since 2026-11-27
[ok]   devicetree@vger.kernel.org                 lore        confirmed  since 2026-11-17
[ok]   linux-kernel@vger.kernel.org               lore        confirmed  since 2026-11-27
== 结论：4/4 个列表 confirmed/not-needed
[ok]   G6 列表订阅状态全 confirmed/not-needed

===== verdict =====
VERDICT: OK（全部门绿，可进入 SEND 流程）
PREFLIGHT_OK sm8250-widgets /home/xuqianhui/y700-elden/reports/artifacts/send-preflight/sm8250-widgets-20261202T002156Z.txt 20261202T002156Z 3dd327f58c39fd5089b0b783c5718c077a8ad89e7b894e4e40a75ec2e09efc1b
```

| 门 | 状态 |
|---|---|
| G1 git apply --check（v7.3.6） | **[ok]** |
| G2 patch-claim-check（claim 对 pristine 取证） | **[ok]** rc=0 |
| G3 checkpatch --strict | **[ok]** 无 ERROR（0E/0W/0C） |
| G4 mail-rcpt-check（逐收件人 RCPT） | **未跑**（`--no-rcpt`；见 §5 残留风险 1） |
| G5 msg-style-check | **[ok]** GREEN |
| G6 mail-sub-check（列表订阅） | **[ok]** 4/4 confirmed |
| verdict | **OK**，rc=0 |

### 门 6 `SEND.sh` 两道硬门（dry-run 实测）

```
$ cd patches/upstream/sm8250-widgets-20261202 && bash SEND.sh
✓ preflight receipt 绿且新鲜：/home/xuqianhui/y700-elden/reports/artifacts/send-preflight/sm8250-widgets-20261202T002156Z.txt
❌ 未获用户二次核对批准（send-approval --status rc=1）⇒ 拒发：
  series: sm8250-widgets-20261202
  status: no-approval
  …
SEND_rc=1
```

⇒ 门 0（receipt 存在 + 无 `VERDICT: FAIL` + <24 h）过，门 1（用户二次核对批准）按设计拦下：
**未批准 ⇒ 拒发**。这也顺带证明 `SERIES`（台账键 = 目录 basename）与 `RECEIPT_NAME`
（= 任务规定的 `--name sm8250-widgets`）两处命名都接得上。

发送形态用 `git send-email --dry-run` 单跑验证（不联网、不发送）：

```
Subject: [PATCH] dt-bindings: sound: qcom,sm8250: document widgets
RCPT TO:<srini@kernel.org> / <broonie@kernel.org> / <lgirdwood@gmail.com>
RCPT TO:<robh@kernel.org> / <krzk+dt@kernel.org> / <conor+dt@kernel.org>
RCPT TO:<linux-sound@vger.kernel.org> / <linux-arm-msm@vger.kernel.org>
RCPT TO:<devicetree@vger.kernel.org> / <linux-kernel@vger.kernel.org>
Result: OK
```

⇒ Subject 已是独立 `[PATCH]`，无 `n/m`（`SEND.sh` 里对此有断言：静态 Subject + dry-run Subject
两处，命中 `[0-9]/[0-9]` 即 `exit 1`）。

### 与已投件的差异（逐行）

```
--- out/mail-20261202/patches/0003-…-document-widgets.patch
+++ patches/upstream/sm8250-widgets-20261202/0001-…-document-widgets.patch
-Date: Mon, 1 Dec 2026 20:00:00 +0800
-Subject: [PATCH 3/3] dt-bindings: sound: qcom,sm8250: document widgets
+Date: Wed, 2 Dec 2026 20:00:00 +0800
+Subject: [PATCH] dt-bindings: sound: qcom,sm8250: document widgets
@@
 Document the property with the non-unique string array type, mirroring
 the qcom,apq8016-sbc-sndcard.yaml declaration.  No DT or driver change.
+The patch has no dependency on any other change, so it is sent alone.
```

（AI 披露块、`Found while auditing a qcom,sm8750-sndcard board.`、binding diff 本体逐字保留；
新件 sha256 `c1ffaa3f082d223825aa7923624080d2f036aa6635b3b232e0260a9784662e76`。）

## 4. 回信草稿要点（`out/mail-20261202/re-widgets-mark-brown.txt`）

1. **认账**：三枚是三次独立 send-email，却留着 `n/3` 编号、又没发 cover letter ⇒ 从他那边看到的是
   「缺头系列 + 无依赖信息」，一句 sorry，不辩解。
2. **说明关系**：三枚互不依赖（不改同一文件、不共享前置、各自可独立合入），本枚现在按他给的第二条路
   （separately）重发为独立 `[PATCH]`，带自己的完整收件人表。
3. **lore 链接占位**：`https://lore.kernel.org/all/<LORESLUG-PLACEHOLDER>/` —— 本枚投出后填真 slug；
   草稿不投出前不得替换成假链接。
4. **内容不变**：明说正文/说明与被他回的那枚一致（`common.c:198` 读 `widgets`；apq8016 已声明；
   qcom,sm8250.yaml 没有），避免「重发=偷偷改内容」的猜疑。
5. **AI 披露行**：与既有回信体例一致（LLM 辅助、作者复核、责任在作者）。
6. 头：`To: broonie`，`Cc` = 同上 10 人全表；`In-Reply-To` = 他的 MID，
   `References` = 我方 0003 MID + 他的 MID。**Subject/References 在真发前按他原信逐字复核一次**
   （草稿按「他回的是 3/3」假定，若他实际回的是另一枚，改 Subject 与 References 首项）。

## 5. 残留风险 / 待办

1. **G4（逐收件人 RCPT 预检）未跑**：本命令带 `--no-rcpt`（任务规定的门禁形态）。真发前建议补
   `bash scripts/send-preflight.sh --name sm8250-widgets --series patches/upstream/sm8250-widgets-20261202 --send-sh $PWD/SEND.sh`（会联网做 RCPT 探测）。
2. **lore 链接是占位符**（§4.3）：回信必须在本枚投出、lore 归档可查之后再发。
3. **投递需两道门**：`scripts/send-approval.sh --request --series patches/upstream/sm8250-widgets-20261202 --send-sh $PWD/SEND.sh`
   → 呈摘要给用户 → `--approve --by <user>` → 再 `bash SEND.sh --yes`。本轮**没有**申请批准（任务禁止发送）。
4. **编号口径的历史件仍在**：`board-dts-conformance-20261201/` 与 `out/mail-20261202/patches/` 里的
   `[PATCH 3/3]` 是已发出的事实，不改；`out/mail-20261202/SENT.md` 也没有在本轮追加（保持投递历史原样），
   真发后应追加一节记本枚 MID。
5. **基线 tag 差异**：原件 README 记的 `41f5cbb1b` 在本地镜像不存在，本轮以 `v7.3.6`（`1a0388846138e`）
   + `build/elden-tree`（`v7.4-rc3`）双树验证，均 rc=0。
