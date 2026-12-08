# wcn7861-bt-v5-20261208 门禁账（2026-12-08，备料态，**零外发**）

基线：mainline `v7.4-rc5` = `fe6ff8d5d675c`（`build/daily` tag `t86-7.4-rc5`）。
纯净树 = `/tmp/pf-v4`（`git -C build/daily worktree add --detach /tmp/pf-v4 fe6ff8d5d675c`；本轮跑前跑后
`git -C /tmp/pf-v4 status --porcelain` 均为空）。并行度取 `build-slot free`（gate.sh 内置）。

## 1) dt_binding_check（apply → check → reverse）

```
$ ./gate.sh /tmp/pf-v4
== dt_binding_check rc=0  诊断(本文件)=无
GATE PASS
rc=0
```
判据 = `rc==0 && 本文件零诊断 && DTEX 行存在`（内核对 schema 诊断恒 rc=0，#470/#471）。

判别力（NEG）：
```
$ ./gate.sh /tmp/pf-v4 --selftest           # 例子整行删掉 ⇒ required 红
Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.example.dtb: bluetooth (qcom,wcn7861-bt): 'firmware-name' is a required property
SELFTEST PASS（门能判红）                     rc=0

$ ./gate.sh /tmp/pf-v4 --selftest-minitems  # 例子只写 1 条 ⇒ minItems 红（机械修②的钉子）
Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.example.dtb: bluetooth (qcom,wcn7861-bt): firmware-name: ['nvm.bin'] is too short
SELFTEST PASS（门能判红）                     rc=0
```

## 2) checkpatch --strict

```
$ perl /tmp/pf-v4/scripts/checkpatch.pl --strict --no-signoff 0001-*.patch
total: 0 errors, 0 warnings, 0 checks, 51 lines checked

0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch has no obvious style problems and is ready for submission.
rc=0
```

## 3) msg-style-check（patch 档 + cover 档）

```
$ python3 scripts/msg-style-check.py patches/upstream/wcn7861-bt-v5-20261208/0001-*.patch
   subject: Bluetooth: dt-bindings: qcom,wcn7850-bt: add WCN7861
   长度: 正文 8 行(不含 2 行 trailer) / 最长行 74 列 / 3 段
VERDICT: GREEN          rc=0
```
- **cover 档**：本系列是单补丁，`0000-cover-letter.patch` **不存在**（加了会把投递单元变成 2 封）。
  同判据（≤30 非空行 / ≤3 段 / ≤75 列）在唯一的另一份 prose 交付物 `reply-luiz.txt` 的正文上跑：
```
$ python3 scripts/msg-style-check.py /tmp/reply-body.txt     # = reply-luiz.txt 的 ## BODY 段
   长度: 正文 10 行(不含 0 行 trailer) / 最长行 71 列 / 3 段
VERDICT: GREEN          rc=0
```
- 过程：初稿 commit message 写了 `btqca.c` ⇒ `WARN: R4 binding/DT 正文提 drivers/ 符号`（rc=2）；
  改成 `the driver` 后 **GREEN**（rc=0）。

## 4) send-preflight（七门，`--tree` 取从 tag 起的干净 worktree，#867 口径）

```
$ bash scripts/send-preflight.sh --series patches/upstream/wcn7861-bt-v5-20261208 \
      --tree /tmp/pf-v4 --base t86-7.4-rc5 --send-sh patches/upstream/wcn7861-bt-v5-20261208/SEND.sh
[ok]   G1 applies clean on t86-7.4-rc5
[ok]   G2 claim check rc=0
[ok]   G3 checkpatch 无 ERROR
[ok]   G5 msg-style 绿
[ok]   G4 rcpt check 无 REJECTED
[ok]   G6 列表订阅状态全 confirmed/not-needed（linux-bluetooth/devicetree/linux-arm-msm/linux-kernel）
[FAIL] G8 今日已给同一域/列表/系列族发过 ⇒ 拒发（等下一个 UTC 日）
VERDICT: FAIL（存在 [FAIL] 门 ⇒ 拒发）
PREFLIGHT_FAIL wcn7861-bt-v5-20261208 …/wcn7861-bt-v5-20261208-20261208T050808Z.txt 20261208T050808Z 182fc7ab…
```
- **G8 红是「当日」性质，不是内容红**：判定日 = 2026-12-08，`aw86927-v5-prep-20261207` 已于
  `2026-12-08T00:39:32Z` 用掉 `devicetree@ / gmail.com / kernel.org / linux-kernel@` 四键；
  `family:wcn7861-bt / holtmann.org / quicinc.com / linux-arm-msm@ / linux-bluetooth@ / mail.ustc.edu.cn`
  当日全 `clear`。收件人**不为绕门改动**；真发日重跑即应转绿（与 v4 的 12-06→12-07 同一形态）。
- 收据：`reports/artifacts/send-preflight/wcn7861-bt-v5-20261208-20261208T050808Z.txt`。

## 5) SEND.sh --dry-run

```
$ bash SEND.sh --dry-run
== 1) 件数 1/1
== 2) Subject → [PATCH v5] Bluetooth: dt-bindings: qcom,wcn7850-bt: add WCN7861
== 3) 内容断言（只改 binding / minItems: 2 / 例子裸名两枚）
  mailinfo OK
  Subject 行数: 1（期望 1）
  RCPT TO ×13（To 3 + Cc 10）
ℹ dry-run 通过（1 封）。真发：bash SEND.sh --yes      rc=0
```
- 门 0（无 `PREFLIGHT_OK` receipt）/ 门 1（`no-approval`）/ 门 2（当日频率拒）在 dry-run 里**只打印不拦**，
  真发 `--yes` 会被三门硬挡 —— 本轮**没有** `--yes`，也没有 `send-approval.sh --request`。
- 修一处自家断言：原 `! grep -q 'qca/'` 会被 commit message 里的 `"qca/"` 误伤 ⇒ 改判
  `^\+ *firmware-name = "qca/`（例子行）与 `^\+ *firmware-name = "nvm.bin", "rampatch.bin";$`。

## 6) 频率门逐日（12-09 → 12-19，只算不发）

```
$ python3 scripts/send-rate.py --check --date 2026-12-<d> --series wcn7861-bt-v5-20261208 --to <To> --cc <Cc>
2026-12-09…12-19：逐日 rc=0（9 键全 clear），唯一输出是
  WARN 冷却：family:wcn7861-bt 在 2026-12-07T05:22:22Z 已发过（wcn7861-bt-v4-20261206）⇒ 建议 ≥24h 间隔
```
台账里没有未来件 ⇒ 排期碰撞必须另与 `out/mail-20261209/CALENDAR.tsv` 对表，结论见报告 §5。

## 仍需人工

- **发送日**（报告 §5：12-09..12-17 无空日；建议 12-15 让位 ping-07 或 12-18）。
- 门 1 `send-approval`（`--request` 也留给人）、真发当日 preflight 重跑。
- H19：第三条 Medium 的设计取舍（本目录不改代码，答在 `reply-luiz.txt`）。
