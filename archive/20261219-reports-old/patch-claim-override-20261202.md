# `--consumer-property` 的 `&label {}` 跨文件 override 解析 — 修复（2026-12-02）

> 承接 `archive/20261219-reports-old/patch-claim-consumers-20261201.md` §3 的唯一缺口、`TASKS/UPSTREAM.md` §7 恢复条件 ③。
> 只改 `scripts/patch-claim-check.sh`（未动 `scripts/send-preflight.sh`、未跑 `gen-scripts-index.py`、未改 TASKS/INDEX）。
> 证据树 = `build/elden-tree`（git 干净，`v7.4-rc3`，只读），补丁本体 = `patches/upstream/board-dts-conformance-20261201/`。

## 0. 判定：缺口**已闭**（但形态要说准）

| 项 | 结果 |
|---|---|
| §3 记的缺口名 | 「`&label { }` override 跨文件不解析」 |
| 实测根因 | **include 闭包只走一跳**（不是 `&label` 分支没写——该分支存在且一跳内可用）：pass A 写的 include 边 key 是**全路径**，闭包队列里第二跳之后装的是 **basename**，`base in inc` 恒不命中 ⇒ 板 dts → pmic/modem dtsi → SoC dtsi 这条上游常态三段链断在第二跳 |
| 修法 | 两行：include 边 key 归一成 basename；闭包队列起点用 basename（保证与 key 同一口径） |
| 0001 `vdda-supply` + `qcom,pcie-sm8550` | 修前 rc=**1** → 修后 rc=**1**（不动；机器仍复现 Konrad 的判决） |
| 0003 `widgets` + `qcom,apq8016-sbc-sndcard` | 修前 rc=**1**（误红）→ 修后 rc=**0**，scoped **5** 条真实消费者（idol347 / wt86518 / wt86528 / l8910 / wt88047） |
| `--self-test` | **12/12**（原 9 例语义零退化 + 新增 3 例：多跳正例 / 不串台负例 / 注释负例） |
| 新增判定语义 | 无放宽：三条新分支都能被坏样本喂红（§3.2 给了「换回旧码即红」的实证）；另**收紧**一处——注释行不再计作消费者（§2.2） |

## 1. 根因取证（原始输出）

最小复现树 `/tmp/pcc-min`（只拷 `msm8916-alcatel-idol347.dts` + `msm8916-pm8916.dtsi` + `msm8916-modem-qdsp6.dtsi` + `msm8916.dtsi` + `pm8916.dtsi`），
跑**修前**脚本并在 `scoped()` 里加打印（`include_closure` / `def[<label>]`）：

```
$ bash dbg-orig.sh --patch pcc-min.patch --tree /tmp/pcc-min \
      --consumer-property widgets --consumer-compatible qcom,apq8016-sbc-sndcard
DBG ff=arch/arm64/boot/dts/qcom/msm8916-alcatel-idol347.dts n=1 h=&sound include_closure=[ msm8916-alcatel-idol347.dts msm8916-pm8916.dtsi msm8916-modem-qdsp6.dtsi gpio.h input.h common.h ]
DBG label=sound def[sound]=[arch/arm64/boot/dts/qcom/msm8916.dtsi|qcom,apq8016-sbc-sndcard;;arch/arm64/boot/dts/qcom/msm8916-modem-qdsp6.dtsi|qcom,msm8916-qdsp6-sndcard;;]
[FAIL] [explicit] consumer-property 'widgets': 0 in-tree consumers on [qcom,apq8016-sbc-sndcard] nodes (no matching board DT actually uses it)
== RESULT: FAIL (rc 1)
```

读法：`&sound { widgets = … }` 的 label 解析**本身是对的**（`def[sound]` 命中了 `msm8916.dtsi|qcom,apq8016-sbc-sndcard`），
但 `include_closure` 里**没有 `msm8916.dtsi`** —— 它只展到了 `idol347.dts` 的**直接** include 列表。
`msm8916-pm8916.dtsi:11` 再 `#include "msm8916.dtsi"`，这一跳丢了。所以 §3 的「override 跨文件不解析」真正坏在**闭包深度**；
把这一跳接上后同一命令 rc=0：

```
$ bash scripts/patch-claim-check.sh --patch pcc-min.patch --tree /tmp/pcc-min \
      --consumer-property widgets --consumer-compatible qcom,apq8016-sbc-sndcard
[ok]   [explicit] consumer-property 'widgets' scoped to [qcom,apq8016-sbc-sndcard]: 1 in-tree consumer hit(s), first 5:
       arch/arm64/boot/dts/qcom/msm8916-alcatel-idol347.dts:278:	widgets =
== RESULT: PASS (rc 0)
```

## 2. 改动（`scripts/patch-claim-check.sh`，唯一代码改动）

### 2.1 闭包按 basename 传递求多跳（判定面）

```diff
         } else {
-          df = $1; sub(/^I/, "", df); to = $2
+          df = $1; sub(/^I/, "", df); sub(/.*\//, "", df); to = $2
           inc[df] = inc[df] " " to " "
         }
       ...
       function closure(ff,   seen, todo, out, base, a, k, i) {
         b = ff; sub(/.*\//, "", b)
-        out = " " b " "; todo = ff "\n"; seen = " " b " "
+        out = " " b " "; todo = b "\n"; seen = " " b " "
```

不动判定条件：消费者仍要求「命中行的节点 compatible 匹配」**或**「`&label`/节点名在**该文件 include 闭包内**解析到 matching compatible」。
闭包仍是「按 basename、每条 include 边只展一次」的传递闭包，**没有**放宽成「全树同名 label 都能解」——
这正是新增自检 case 11 守的性质（无 include 边的 override 文件必须 0 命中）。

### 2.2 注释行不计作消费者（判定面，顺带收紧）

修前 0003 的 scoped 列表里混进了一条**注释**（`msm8916-longcheer-l8910.dts:271:  * Provide widgets/pin-switches to allow enabling speaker separately.`）。
那类行在「属性只出现在注释里」时会把 verdict 顶成绿，属于 §7 明令禁止的「恒 ok 路径」，故一并收紧：

```diff
 dts_grep() {
+  # 注释行不算消费者：属性名只出现在 /* … */ 或 // 注释里时不得计入（否则花体字注释能给绿判）
   find $(dts_dirs "$1") … \
-    | xargs -r grep -H -n -F -e "$2" 2>/dev/null | sed "s#^$1/##"
+    | xargs -r grep -H -n -F -e "$2" 2>/dev/null \
+    | grep -vE '^[^:]*:[0-9]+:[[:space:]]*(//|/\*|\*)' \
+    | sed "s#^$1/##"
 }
 …
-      index($0, prop) && scoped(file) { print file ":" FNR ":" $0 }
+      index($0, prop) {
+        cl_t = $0; sub(/^[[:space:]]+/, "", cl_t)
+        if (cl_t ~ /^(\/\/|\/\*|\*)/) next
+        if (scoped(file)) print file ":" FNR ":" $0
+      }
```

该收紧对两条真实案例**只减不增**：0003 的全局命中 7 → 5（剔掉的两条全是注释行：`msm8916-longcheer-l8910.dts:271`、`msm8916-wingtech-wt88047.dts:225`），scoped 数与判定不变仍是绿；0001 仍是 0。

### 2.3 文档头（`usage()` 同步 2 行偏移）

新增两行口径说明：include 闭包按 basename 求多跳、override 文件必须经 include 链真的包含定义文件；`usage()` 的 `sed -n '2,25p'` → `'2,27p'`。

## 3. 自检（`--self-test` 完整原始输出）

```
$ bash scripts/patch-claim-check.sh --self-test
---- self-test case 1: pristine real file+line => rc 0
== patch-claim-check: good.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
       (resolved: drivers/foo/real.c)
[ok]   ref drivers/foo/real.c:2 exists in pristine:
       | upstream_symbol_here
== RESULT: PASS (rc 0)
rc=0 (expect 0)
---- self-test case 2: nonexistent file ref => rc 1
== patch-claim-check: bad-file.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
[FAIL] ref drivers/foo/ghost.c:10: file missing in pristine tree
== RESULT: FAIL (rc 1)
rc=1 (expect 1)
---- self-test case 3: --grep token only in local tree => rc 1 + hint
== patch-claim-check: good.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
       (resolved: drivers/foo/real.c)
[ok]   ref drivers/foo/real.c:2 exists in pristine:
       | upstream_symbol_here
[FAIL] [explicit] grep 'local_only_property': ZERO hits in pristine tree
       -> but found in LOCAL tree /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/local (circular self-verification):
       local /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/local/drivers/foo/real.c:1:local_only_property
== RESULT: FAIL (rc 1)
rc=1 (expect 1)
---- self-test case 4: --grep real upstream symbol => rc 0
== patch-claim-check: good.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
       (resolved: drivers/foo/real.c)
[ok]   ref drivers/foo/real.c:2 exists in pristine:
       | upstream_symbol_here
[ok]   [explicit] grep 'upstream_symbol_here' found in pristine:
       /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine/drivers/foo/real.c:2:upstream_symbol_here
== RESULT: PASS (rc 0)
rc=0 (expect 0)
---- self-test case 5: consumer-property with in-tree DTS consumer => rc 0
== patch-claim-check: good.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
       (resolved: drivers/foo/real.c)
[ok]   ref drivers/foo/real.c:2 exists in pristine:
       | upstream_symbol_here
[ok]   [explicit] consumer-property 'vdda-phy-supply': 1 in-tree DTS consumer hit(s), first 5:
       arch/arm64/boot/dts/qcom/board.dts:1:vdda-phy-supply = <&pm8550_l1>;
       (note: unscoped count on a generic prop can be masked by false positives; binding patches should pass --consumer-compatible)
== RESULT: PASS (rc 0)
rc=0 (expect 0)
---- self-test case 6: consumer-property with NO DTS consumer => rc 1
== patch-claim-check: good.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
       (resolved: drivers/foo/real.c)
[ok]   ref drivers/foo/real.c:2 exists in pristine:
       | upstream_symbol_here
[FAIL] [explicit] consumer-property 'vdda-supply-does-not-exist': 0 in-tree DTS consumers in /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine/arch/*/boot/dts (no board DT actually uses it)
== RESULT: FAIL (rc 1)
rc=1 (expect 1)
---- self-test case 7: same + --allow-no-consumer => rc 0 with [warn]
== patch-claim-check: good.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
       (resolved: drivers/foo/real.c)
[ok]   ref drivers/foo/real.c:2 exists in pristine:
       | upstream_symbol_here
[warn] [explicit] consumer-property 'vdda-supply-does-not-exist': 0 in-tree DTS consumers (--allow-no-consumer: test waiver: no board uses it yet)
== RESULT: PASS (rc 0)
rc=0 (expect 0)
---- self-test case 8: scoped no consumer (global [info] >0 but other nodes) => rc 1
rc=1 (expect 1)
---- self-test case 9: scoped consumer via &label override form => rc 0
== patch-claim-check: good.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
       (resolved: drivers/foo/real.c)
[ok]   ref drivers/foo/real.c:2 exists in pristine:
       | upstream_symbol_here
       (info: global 'vddpe-3v3-supply' hits in ANY DTS node: 1 — informational only, not the verdict)
       info  <- arch/arm64/boot/dts/qcom/extra.dts:4:	vddpe-3v3-supply = <&vreg_nvme>;
[ok]   [explicit] consumer-property 'vddpe-3v3-supply' scoped to [qcom,sm8550-pcie]: 1 in-tree consumer hit(s), first 5:
       arch/arm64/boot/dts/qcom/extra.dts:4:	vddpe-3v3-supply = <&vreg_nvme>;
== RESULT: PASS (rc 0)
rc=0 (expect 0)
---- self-test case 10: &label override through 2-hop include chain => rc 0
== patch-claim-check: good.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
       (resolved: drivers/foo/real.c)
[ok]   ref drivers/foo/real.c:2 exists in pristine:
       | upstream_symbol_here
       (info: global 'widgets' hits in ANY DTS node: 1 — informational only, not the verdict)
       info  <- arch/arm64/boot/dts/qcom/link-board.dts:4:	widgets = "Speaker", "Speaker Top";
[ok]   [explicit] consumer-property 'widgets' scoped to [fake,sndcard]: 1 in-tree consumer hit(s), first 5:
       arch/arm64/boot/dts/qcom/link-board.dts:4:	widgets = "Speaker", "Speaker Top";
== RESULT: PASS (rc 0)
rc=0 (expect 0)
---- self-test case 11: &label override in a file that includes nothing => rc 1
== patch-claim-check: good.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
       (resolved: drivers/foo/real.c)
[ok]   ref drivers/foo/real.c:2 exists in pristine:
       | upstream_symbol_here
       (info: global 'pin-switches' hits in ANY DTS node: 1 — informational only, not the verdict)
       info  <- arch/arm64/boot/dts/qcom/orphan-board.dts:2:	pin-switches = "Speaker Top";
[FAIL] [explicit] consumer-property 'pin-switches': 0 in-tree consumers on [fake,sndcard] nodes (no matching board DT actually uses it)
== RESULT: FAIL (rc 1)
rc=1 (expect 1)
---- self-test case 12: prop name only in a comment inside a matching node => rc 1
== patch-claim-check: good.patch
== pristine tree: /home/xuqianhui/.cache/pi-tmp/tmp.Rwqw17gfNy/pristine
       (resolved: drivers/foo/real.c)
[ok]   ref drivers/foo/real.c:2 exists in pristine:
       | upstream_symbol_here
       (info: global 'spkr-vdd-supply' hits in ANY DTS node: 0 — informational only, not the verdict)
[FAIL] [explicit] consumer-property 'spkr-vdd-supply': 0 in-tree consumers on [fake,sndcard] nodes (no matching board DT actually uses it)
== RESULT: FAIL (rc 1)
rc=1 (expect 1)
---- self-test: all 12 cases OK
```

`rc=0`。用例数 9 → **12**，原 9 例的期望值与输出语义未变。

### 3.1 新增夹具（`mktemp -d` 临时目录，随 trap 清理）

上游真实形态的三段链，等价物写成自检夹具：

```
soc-snd.dtsi           : snd: sound@7702000 { compatible = "fake,sndcard"; };
mid-layer.dtsi         : #include "soc-snd.dtsi"
link-board.dts         : #include "mid-layer.dtsi"   +   &snd { widgets = … }
orphan-board.dts       : &snd { pin-switches = … }        （不 include 任何定义文件）
comment-only-board.dts : #include "soc-snd.dtsi"     +   &snd { /* spkr-vdd-supply … */ }
```

### 3.2 「新分支能喂坏样本变红」实证（不是恒 ok）

把 2.1 的两行、2.2 的两处**换回旧码**再跑自检，新用例必须红：

```
$ bash oldcode.sh --self-test        # 只回退 2.1
---- self-test case 10: &label override through 2-hop include chain => rc 0
[FAIL] [explicit] consumer-property 'widgets': 0 in-tree consumers on [fake,sndcard] nodes (…)
rc=1 (expect 0)
SELF-TEST FAILED

$ bash nofilter.sh --self-test       # 只回退 2.2
---- self-test case 12: prop name only in a comment inside a matching node => rc 1
[ok]   [explicit] consumer-property 'spkr-vdd-supply' scoped to [fake,sndcard]: 1 in-tree consumer hit(s), first 5:
       arch/arm64/boot/dts/qcom/comment-only-board.dts:4:	/* spkr-vdd-supply would go here, but the codec is self-powered */
== RESULT: PASS (rc 0)
rc=0 (expect 1)
SELF-TEST FAILED
```

case 11（不 include 定义文件的 override ⇒ 必须 0 命中）在旧码下同样 rc=1 —— 它的作用是**挡住「干脆删掉闭包检查」这种廉价修法**，所以两种码下都必须红。

## 4. 两条真实案例（证据树 `build/elden-tree`，`v7.4-rc3`，git clean）

### 4.1 0001 `vdda-supply` + `qcom,pcie-sm8550`：修前 rc=1，修后 rc=1（不变）

修后：

```
== patch-claim-check: 0001-dt-bindings-pci-qcom-pcie-sm8550-document-vdda-supply.patch
== pristine tree: build/elden-tree
[ok]   [auto-backtick] grep 'vdda' found in pristine:
       build/elden-tree/Documentation/devicetree/bindings/power/supply/stericsson,ab8500-charger.yaml:27:  vddadc-supply:
       build/elden-tree/Documentation/devicetree/bindings/power/supply/stericsson,ab8500-charger.yaml:60:  - vddadc-supply
       build/elden-tree/Documentation/devicetree/bindings/power/supply/stericsson,ab8500-charger.yaml:122:        vddadc-supply = <&ab8500_ldo_tvout_reg>;
       build/elden-tree/Documentation/devicetree/bindings/pci/qcom,pcie-apq8064.yaml:64:  vdda-supply:
       build/elden-tree/Documentation/devicetree/bindings/pci/qcom,pcie-apq8064.yaml:67:  vdda_phy-supply:
       ... (5014 hits total)
       (info: global 'vdda-supply' hits in ANY DTS node: 96 — informational only, not the verdict)
       info onnn,nb7vpq904m <- arch/arm64/boot/dts/qcom/qcs6490-thundercomm-minipc-g1iot.dts:674:	vdda-supply = <&vreg_l6b_1p2>;
       info qcom,wcn3990-bt <- arch/arm64/boot/dts/qcom/sda660-inforce-ifc6560.dts:251:	vdda-supply = <&vreg_l1a_1p225>;
       info qcom,pm8005-rpmh-regulators <- arch/arm64/boot/dts/qcom/sdm845-mtp.dts:440:	vdda-supply = <&vdda_mipi_dsi0_1p2>;
       info truly,nt35597-2K-display <- arch/arm64/boot/dts/qcom/sdm845-mtp.dts:448:		vdda-supply = <&vreg_l14a_1p88>;
       info truly,nt35597-2K-display <- arch/arm64/boot/dts/qcom/sdm845-mtp.dts:486:	vdda-supply = <&vdda_mipi_dsi1_1p2>;
[FAIL] [explicit] consumer-property 'vdda-supply': 0 in-tree consumers on [qcom,pcie-sm8550] nodes (no matching board DT actually uses it)
== RESULT: FAIL (rc 1)
FINAL rc-0001=1
```

修前（`git show HEAD:scripts/patch-claim-check.sh`）：

```
== patch-claim-check: 0001-dt-bindings-pci-qcom-pcie-sm8550-document-vdda-supply.patch
== pristine tree: build/elden-tree
[ok]   [auto-backtick] grep 'vdda' found in pristine:
       build/elden-tree/Documentation/devicetree/bindings/power/supply/stericsson,ab8500-charger.yaml:27:  vddadc-supply:
       build/elden-tree/Documentation/devicetree/bindings/power/supply/stericsson,ab8500-charger.yaml:60:  - vddadc-supply
       build/elden-tree/Documentation/devicetree/bindings/power/supply/stericsson,ab8500-charger.yaml:122:        vddadc-supply = <&ab8500_ldo_tvout_reg>;
       build/elden-tree/Documentation/devicetree/bindings/pci/qcom,pcie-apq8064.yaml:64:  vdda-supply:
       build/elden-tree/Documentation/devicetree/bindings/pci/qcom,pcie-apq8064.yaml:67:  vdda_phy-supply:
       ... (5014 hits total)
       (info: global 'vdda-supply' hits in ANY DTS node: 96 — informational only, not the verdict)
       info onnn,nb7vpq904m <- arch/arm64/boot/dts/qcom/qcs6490-thundercomm-minipc-g1iot.dts:674:	vdda-supply = <&vreg_l6b_1p2>;
       info qcom,wcn3990-bt <- arch/arm64/boot/dts/qcom/sda660-inforce-ifc6560.dts:251:	vdda-supply = <&vreg_l1a_1p225>;
       info qcom,pm8005-rpmh-regulators <- arch/arm64/boot/dts/qcom/sdm845-mtp.dts:440:	vdda-supply = <&vdda_mipi_dsi0_1p2>;
       info truly,nt35597-2K-display <- arch/arm64/boot/dts/qcom/sdm845-mtp.dts:448:		vdda-supply = <&vreg_l14a_1p88>;
       info truly,nt35597-2K-display <- arch/arm64/boot/dts/qcom/sdm845-mtp.dts:486:	vdda-supply = <&vdda_mipi_dsi1_1p2>;
[FAIL] [explicit] consumer-property 'vdda-supply': 0 in-tree consumers on [qcom,pcie-sm8550] nodes (no matching board DT actually uses it)
== RESULT: FAIL (rc 1)
```

### 4.2 0003 `widgets` + `qcom,apq8016-sbc-sndcard`：修前 rc=1（误红）→ 修后 rc=0

修后：

```
== patch-claim-check: 0003-dt-bindings-sound-qcom-sm8250-document-widgets.patch
== pristine tree: build/elden-tree
       (resolved: sound/soc/qcom/common.c)
[ok]   ref sound/soc/qcom/common.c:198 exists in pristine:
       | 	if (of_property_present(dev->of_node, "widgets")) {
[ok]   [auto-backtick] grep 'widgets' found in pristine:
       build/elden-tree/Documentation/sound/hd-audio/notes.rst:179:The HD-audio codec has usually "pin" widgets, and BIOS sets the default
       build/elden-tree/Documentation/sound/hd-audio/notes.rst:500:    power down the unused widgets, a subset of power_save_node, and
       build/elden-tree/Documentation/sound/hd-audio/realtek-pc-beep.rst:7:route audio between pins but aren't themselves exposed as HDA widgets. As far
       build/elden-tree/Documentation/sound/hd-audio/realtek-pc-beep.rst:9:for codecs that don't have mixer widgets in their output paths. Why it's easier
       build/elden-tree/Documentation/sound/hd-audio/realtek-pc-beep.rst:35:  by h and S bits. Does not affect the level of 1Ah exposed to other widgets.
       ... (3383 hits total)
       (info: global 'widgets' hits in ANY DTS node: 5 — informational only, not the verdict)
       info si-en,sn3190 <- arch/arm64/boot/dts/qcom/msm8916-alcatel-idol347.dts:278:	widgets =
       info kionix,kxcj91008 <- arch/arm64/boot/dts/qcom/msm8916-wingtech-wt86518.dts:57:	widgets = "Speaker", "Speaker",
       info invensense,mpu6880 <- arch/arm64/boot/dts/qcom/msm8916-wingtech-wt86528.dts:98:	widgets = "Speaker", "Speaker",
       info himax,hx8527e, himax,hx852es <- arch/arm64/boot/dts/qcom/msm8916-longcheer-l8910.dts:276:	widgets =
       info awinic,aw2013 <- arch/arm64/boot/dts/qcom/msm8916-wingtech-wt88047.dts:229:	widgets =
[ok]   [explicit] consumer-property 'widgets' scoped to [qcom,apq8016-sbc-sndcard]: 5 in-tree consumer hit(s), first 5:
       arch/arm64/boot/dts/qcom/msm8916-alcatel-idol347.dts:278:	widgets =
       arch/arm64/boot/dts/qcom/msm8916-wingtech-wt86518.dts:57:	widgets = "Speaker", "Speaker",
       arch/arm64/boot/dts/qcom/msm8916-wingtech-wt86528.dts:98:	widgets = "Speaker", "Speaker",
       arch/arm64/boot/dts/qcom/msm8916-longcheer-l8910.dts:276:	widgets =
       arch/arm64/boot/dts/qcom/msm8916-wingtech-wt88047.dts:229:	widgets =
== RESULT: PASS (rc 0)
FINAL rc-0003=0
```

修前：

```
== patch-claim-check: 0003-dt-bindings-sound-qcom-sm8250-document-widgets.patch
== pristine tree: build/elden-tree
       (resolved: sound/soc/qcom/common.c)
[ok]   ref sound/soc/qcom/common.c:198 exists in pristine:
       | 	if (of_property_present(dev->of_node, "widgets")) {
[ok]   [auto-backtick] grep 'widgets' found in pristine:
       build/elden-tree/Documentation/sound/hd-audio/notes.rst:179:The HD-audio codec has usually "pin" widgets, and BIOS sets the default
       build/elden-tree/Documentation/sound/hd-audio/notes.rst:500:    power down the unused widgets, a subset of power_save_node, and
       build/elden-tree/Documentation/sound/hd-audio/realtek-pc-beep.rst:7:route audio between pins but aren't themselves exposed as HDA widgets. As far
       build/elden-tree/Documentation/sound/hd-audio/realtek-pc-beep.rst:9:for codecs that don't have mixer widgets in their output paths. Why it's easier
       build/elden-tree/Documentation/sound/hd-audio/realtek-pc-beep.rst:35:  by h and S bits. Does not affect the level of 1Ah exposed to other widgets.
       ... (3383 hits total)
       (info: global 'widgets' hits in ANY DTS node: 7 — informational only, not the verdict)
       info si-en,sn3190 <- arch/arm64/boot/dts/qcom/msm8916-alcatel-idol347.dts:278:	widgets =
       info kionix,kxcj91008 <- arch/arm64/boot/dts/qcom/msm8916-wingtech-wt86518.dts:57:	widgets = "Speaker", "Speaker",
       info invensense,mpu6880 <- arch/arm64/boot/dts/qcom/msm8916-wingtech-wt86528.dts:98:	widgets = "Speaker", "Speaker",
       info himax,hx8527e, himax,hx852es <- arch/arm64/boot/dts/qcom/msm8916-longcheer-l8910.dts:271:	 * Provide widgets/pin-switches to allow enabling speaker separately.
       info himax,hx8527e, himax,hx852es <- arch/arm64/boot/dts/qcom/msm8916-longcheer-l8910.dts:276:	widgets =
[FAIL] [explicit] consumer-property 'widgets': 0 in-tree consumers on [qcom,apq8016-sbc-sndcard] nodes (no matching board DT actually uses it)
== RESULT: FAIL (rc 1)
```

修后 5 条 scoped 命中全部落在 `&sound` 的板级 override 里，与 `archive/20261219-reports-old/patch-claim-consumers-20261201.md` §3 人工查得的消费者（idol347:278、wt86518:57 …）**逐条对上**。

### 4.3 附带回归（同系列其余三枚，默认参数）

```
0001 rc=0   0002 rc=1   0003 rc=0   0004 rc=0   0005 rc=0
```

`0001/0005` 用 `orig.sh`（HEAD 版）复跑结果完全相同 ⇒ 本次改动对「文件/行 + backtick grep」路径零影响。
`0005` 加上 `--consumer-property vdda-supply --consumer-compatible qcom,pcie-sm8550` 才是 **rc=1**（修前修后都是 rc=1）——
`TASKS/UPSTREAM.md` §7 里「0002/0005 判红」指的是这个带选项的跑法，默认参数下 0005 是绿的，两者不矛盾。

## 5. 残余：还解析不了的形态 + 复核口径

按「scoped=0 时要人工复核什么」逐条写清（都存在，**都不影响 0001/0003 的判定**）：

1. **`&label { … }` 内再嵌子节点里的属性**：`n` 取最内层节点头，子节点（如 `&sound { backend2-dai-link { widgets = … } }`）不会回退到父 `&sound` 的 compatible ⇒ **偏保守（少算）**。
   复核口径：`grep -n -B200 -A5 '<prop>' <file>` 手工确认该子节点属于哪个 `&label` 块。
   *故意不改*：属性挂在子节点上、却按父节点 compatible 判绿，会变成真正的放宽（子节点有各自 binding）。
2. **`&{/path/to/node} { … }`（按路径而非 label 引用）**：未解析。上游 qcom 现有 5 处（`qcs8550-ayntec-odin2mini.dts:12`、`-odin2portal.dts:12`、`-thor.dts:13`、`qcs8550-retroidpocket-nova.dts:9`、`-rp6.dts:12`，均为 `&{/} { model/compatible/regulator-fixed 子节点 }`）——**不载带 `*-supply`/`widgets` 类板级属性，故当前不影响任何 consumer 判定**，但新增这种写法后会少算。复核口径：`grep -rn '&{' arch/arm64/boot/dts/qcom/*.dts*`。
3. **include 用宏/条件拼出的路径**：只认 `#include "x"` / `/include/ "x"` 字面量。
4. **basename 级闭包**：`DTS_SUBDIRS` 同时给多个目录时，同名 dtsi（两架构各一个 `foo.dtsi`）会互相串边。默认值只有 `arch/arm64/boot/dts/qcom`；**多目录时请分次跑**（每次只给一个 `DTS_SUBDIRS`）。
5. **`.dts.S` 文件**：全局 `dts_grep` 扫，scoped 扫描（`dts_grep_scoped`）不扫（只 `*.dts`/`*.dtsi`）⇒ 可能少算。
6. **属性名以字符串值出现**（`widgets = "<prop-name>"`）仍算命中：纯文本判据的固有噪声；它只影响全局 [info] 数，scoped 判定还要求位于 matching 节点内。
7. **性能**：一次 scoped 扫描在整棵 `arch/arm64/boot/dts/qcom` 上约 **33–42 s**（含全局 grep）。仍是「一次性判据」，**未接进逐枚 preflight**（`send-preflight.sh` 未改，父代理决定是否重接）。

## 6. 对 §7 恢复条件 ③ 的结论

- ③ 的**机判缺口已闭**：`&label {}` 跨文件 override 现在经 include 传递闭包解析到定义文件，0003 由误红转绿、0001 保持红（Konrad 判决仍可复现）。
- ③ 的**表述待父代理改写**：`TASKS/UPSTREAM.md` §7 ③ 现写「缺口 = `&label {}` 跨文件 override 未解析 ⇒ 通用属性 scoped=0 时必须人工复核」——该句已过期（本 lane 按要求不改 TASKS/INDEX，留给父代理）。
- **建议**：③ 由 🟡 升 ✅ 时同时写清「§5 第 1/2 条仍需人工复核」；`--self-test` 计数 9/9 → **12/12**。
