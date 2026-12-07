# r56 lane A — Konrad 风格批评 P0 三处删改落地（备料树，零外发）（2026-12-08）

> 来源 = `reports/konrad-style-feedback-r55-20261208.md` §2 #1/#2/#3。
> **零外发声明：本轮未发送任何邮件/评论/MR；三个补丁只改备料树，外发仍走 `send-approval` 闸。**

## 0. 备份（可回退）

`cp -a` 原件到 `out/konrad-p0-r56/`（文件名不变），`sha256sum` 表 = `out/konrad-p0-r56/sha256sums.txt`：

| 文件 | 改前 sha256 |
|---|---|
| 0001-arm64-dts-qcom-sm8750-lenovo-elden-describe-camera-PM.patch | `89d083f8588a78c707f31fb450572794b301d38ce930b8a85af5a11491803989` |
| 0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch | `0fac9884fb24996ff5424620a65ad1abdee8ff5e90feacb71221641d50781713` |

**回退一行**：`cp -a out/konrad-p0-r56/0001-*.patch patches/upstream/elden-dts-delta-v2-prep-20261206/ && cp -a out/konrad-p0-r56/0001-dt-bindings-* patches/upstream/wcn7861-bt-v5-prep-20261208/`（逐文件落回原目录；两文件不同名，一条 `cp` 各归各目录，不会串）。

## 1. #1 elden diff 内 6 行注释块 → 一句

- 文件：`patches/upstream/elden-dts-delta-v2-prep-20261206/0001-arm64-dts-qcom-sm8750-lenovo-elden-describe-camera-PM.patch`
- 改前（diff 内 `+` 块，**8 行**含 `/*` `*/`；去掉包围行后 6 行正文）：`/* Always-on input rail of the camera PMIC: VSYS (control logic and I2C) and the four LDO inputs.  The SPMI PMICs that generate it are not described yet, so it is modelled as one fixed regulator without a voltage constraint, standing in for those rails; the board's actual input wiring is not documented in the sources this file derives from. */`
- 改后（**1 行**）：`/* Placeholder for the camera PMIC inputs not described upstream yet. */`
- 行数：6 → 1。保留了「占位（Placeholder）」与「上游未描述（not described upstream）」两个信息；删掉了「sources this file derives from」写作过程元信息与对 commit message 的复述。
- 连带机械修：hunk 头 `@@ -46,9 +46,12 @@` → `@@ -46,9 +46,5 @@`；diff stat `13 ++++++++++--- / 10 insertions, 3 deletions` → `10 +++++----- / 5 insertions, 5 deletions`；post-image blob `5fb094d` → `e76a97b`（按改后内容在干净树上 `git hash-object` 实算）。
- 补丁文件行数：58 → 47。
- 改后 sha256：`74a2ceabdad4842fc7181dd0a38d004c76b0f110fbd8d12ea999e34b762e90ed`

## 2. #2 elden commit message 第 1 段（15 行）→ 3 句

- 同一文件。
- 改前（正文第 1 段，**10 物理行**）：`The binding keeps vin12/vin34/vin5/vin7-supply optional, but only because a board need not describe an input whose outputs it does not use; this board uses LDO1…LDO7, so VIN12, VIN34, VIN5 and VIN7 are now declared.  The SPMI PMICs that generate the rails feeding these inputs are not described yet, so the four inputs are tied to the same fixed-regulator placeholder that vsys-supply already uses; the comment on that placeholder now says which pins it stands in for and which inputs it feeds.  VIN6 is left out together with LDO6, which is not wired out on this board.`
- 改后（**3 句，5 物理行**）：

  ```
  Commit ca0eb21c2777 ("arm64: dts: qcom: sm8750-lenovo-elden: add Lenovo
  Legion Y700 Gen4") added the WL2868C camera PMIC with only its VSYS input
  described.  Declare the VIN12, VIN34, VIN5 and VIN7 inputs used by this
  board, tied to the same fixed-regulator placeholder as vsys-supply.
  VIN6 is left out together with LDO6, which is not wired out on this board.
  ```

- 行数：10 → 5（物理行）；三个事实（补 VIN12/VIN34/VIN5/VIN7、接既有 placeholder、VIN6/LDO6 未引出）全保留；删掉了 binding 可选性语义复述与「the comment on that placeholder now says…」自我描述句。

## 3. #3 wcn7861 commit 正文测试叙述句删除

- 文件：`patches/upstream/wcn7861-bt-v5-prep-20261208/0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch`
- 改前：`Also require two entries there: the driver reads firmware-name as an array of two strings and falls back to the WCN7850 rampatch when only one is given. dt_binding_check passes on qcom,wcn7850-bt.yaml with the pairing in the example.`
- 改后：`Also require two entries there: the driver reads firmware-name as an array of two strings and falls back to the WCN7850 rampatch when only one is given.`
- 行数：整句（2 物理行）删除；补丁文件行数 85 → 84。
- 改后 sha256：`83e0e130b9b1cf2d961b61185770f1876483a09f2d173c6a43c0b55f43c0206a`

## 4. 四道门读数（改后重跑）

1. `python3 scripts/msg-style-check.py <elden 补丁>`：
   `长度: 正文 6 行(不含 3 行 trailer) / 最长行 74 列 / 2 段 — OK`，**VERDICT: GREEN**（rc=0）
2. `python3 scripts/msg-style-check.py <wcn 补丁>`：
   `长度: 正文 10 行(不含 2 行 trailer) / 最长行 74 列 / 3 段 — OK`，**VERDICT: GREEN**（rc=0）
3. wcn7861 `gate.sh /tmp/pf-v4 --selftest`：`'firmware-name' is a required property` ⇒ **SELFTEST PASS**（rc=0）；
   `gate.sh /tmp/pf-v4 --selftest-minitems`：`firmware-name: ['nvm.bin'] is too short` ⇒ **SELFTEST PASS**（rc=0）。树 = `/tmp/pf-v4` @ `fe6ff8d5d675`（v7.4-rc5，README 约定件，跑完 `git status` 干净）。
4. elden 补丁 `git apply --check`：树 = `build/daily` 的 detached worktree @ `8de8a5a52bf46`（= `ca0eb21c2777` 加入 elden dts 的提交，pre-image blob `73f4452` 精确匹配），**rc=0**；随后正向 apply + 反向 apply 均成功，树保持干净。验证用的临时 worktree 已删。

## 5. 范围与纪律

- 只改了上列 2 个补丁文件 + 本报告 + `out/konrad-p0-r56/`（备份）。`wcn7861-bt-v4-*`、已发系列（m8-mdss-v6 等）、外部件（qcom-camss-*）、`TASKS/`、`versions/`、`scripts/msg-style-check.py` 一律未动。
- **零外发**：未发送任何邮件/评论/MR；无 `SENT.md` 条目。
- 附注：本轮 `gate.sh --all` 首跑 A5 误报 FAIL，原因是门脚本自身 shell bug（`grep -c` 已输出 `0`，`|| echo 0` 又追加一行，`[ -eq ]` 收到非整数）；已把该行改为 `n=${n:-0}`，无判据语义变化，复跑 8/8 ok、rc=0。
