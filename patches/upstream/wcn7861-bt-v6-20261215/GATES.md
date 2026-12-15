# wcn7861-bt-v6-20261215 门禁账（2026-12-15，备料态，**零外发 / 未审批**）

基线：mainline `v7.4-rc5` = `fe6ff8d5d675c`。
纯净树 = `~/elden-cache/trees/active/wcn-bot-v6-20261215`
（`scripts/tree-lease.sh take y700-elden:r106-wcn-bot wcn-bot-v6-20261215 --base ~/elden-cache/src/geekidos-linux --sha fe6ff8d5d675c --ttl 14400`；
跑前跑后 `git -C <tree> status --porcelain` 均为空）。
补丁 = `0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch`，sha256
`de060aa31c110df0abf2176216334a4f14d843e20cb9b14b4b1c3af350de792a`，90 行，1 文件 +22/−4。
原始日志全部落 `reports/artifacts/wcn-bot-20261215/`。

## 0) git apply --check（基线树 rc=0）

```
$ git -C ~/elden-cache/trees/active/wcn-bot-v6-20261215 apply --check \
      patches/upstream/wcn7861-bt-v6-20261215/0001-*.patch
apply_check_rc=0
$ … apply --stat
 .../bindings/net/bluetooth/qcom,wcn7850-bt.yaml    |   26 +++++++++++++++++---
 1 file changed, 22 insertions(+), 4 deletions(-)
```

## 1) dt_binding_check（apply → check → reverse）

```
$ GATE_DTBC_LOG=reports/artifacts/wcn-bot-20261215/dtbc-v6-positive.log \
  bash patches/upstream/wcn7861-bt-v6-20261215/gate.sh \
      ~/elden-cache/trees/active/wcn-bot-v6-20261215
== dt_binding_check rc=0  诊断(本文件)=无
GATE PASS
rc=0
```

判据 = `rc==0 && 本文件零诊断 && DTEX 行存在`（内核对 schema 诊断恒 rc=0，见 PITFALLS #470/#471）。
`dtbc-v6-positive.log` 尾：`DTEX Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.example.dts`
+ `DTC [C] Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.example.dtb`（门非空跑）。

### 阴性对照（NEG，证明门有牙）

| # | 突变 | 命令 | 原始诊断 | 判定 |
|---|---|---|---|---|
| NEG① | 例子里的 `firmware-name` 整行换成空行 | `gate.sh <tree> --selftest` | `bluetooth (qcom,wcn7861-bt): 'firmware-name' is a required property` | **SELFTEST PASS** rc=0（门判红） |
| NEG② | 例子 `firmware-name` 只写 1 条 `"nvm.bin"` | `gate.sh <tree> --selftest-minitems` | `firmware-name: ['nvm.bin'] is too short` | **SELFTEST PASS** rc=0（门判红） |
| NEG③ | 例子 `compatible` 改成裸 `"qcom,wcn7861-bt"`（无 fallback） | `gate.sh <tree> --selftest-standalone` | `compatible: 'oneOf' conditional failed … ['qcom,wcn7861-bt'] is too short` / `'qcom,wcn7861-bt' is not one of ['qcom,wcn7850-bt']` | **SELFTEST PASS** rc=0（门判红） |

日志：`gate-v6-neg-selftest.log`、`gate-v6-neg-selftest-minitems.log`、
`gate-v6-neg-selftest-standalone.log`（含 NEG③ 全诊断）。
NEG③ 同时是「当前驱动不认 standalone 7861」的 binding 侧钉子：不吃 fallback 的组合是 schema 红线。

## 2) checkpatch --strict --no-signoff

```
$ perl <tree>/scripts/checkpatch.pl --strict --no-signoff \
      patches/upstream/wcn7861-bt-v6-20261215/0001-*.patch
total: 0 errors, 0 warnings, 0 checks, 51 lines checked
… has no obvious style problems and is ready for submission.
checkpatch_rc=0
```

NEG（阴性对照）：同一 checkpatch 跑 `out/wcn-bot-20261215/neg-checkpatch.patch`
（在新增行里塞 >100 列 + 行尾空白）⇒ `total: 1 errors, 0 warnings, 0 checks, 51 lines checked`，
`neg_checkpatch_rc=1`。日志：`checkpatch-v6.log`。

## 3) msg-style-check（patch 档）

```
$ python3 scripts/msg-style-check.py patches/upstream/wcn7861-bt-v6-20261215/0001-*.patch
   subject: Bluetooth: dt-bindings: qcom,wcn7850-bt: add WCN7861
   长度: 正文 11 行(不含 2 行 trailer) / 最长行 72 列 / 3 段
   OK
VERDICT: GREEN          msgstyle_rc=0
```

NEG（阴性对照）：同脚本跑 `patches/upstream/wcn7861-bt-v4-20261206/0001-*.patch`（旧版含测试叙述句）
⇒ `WARN: R3 测试叙述句 …:11`，`VERDICT: WARN`，`rc=2`。日志：`msg-style-check-v6.log`。

## 4) 门禁汇总

| 门 | 正跑 | 阴性对照 |
|---|---|---|
| `git apply --check` | rc=0 | —（NEG③ 即「改 YAML 语义」红线） |
| `dt_binding_check` | **GATE PASS**（rc=0，零诊断，DTEX 在） | 3/3 `SELFTEST PASS`（required / minItems / standalone） |
| `checkpatch --strict --no-signoff` | **0 errors / 0 warnings / 0 checks**（rc=0） | 1 error（rc=1） |
| `msg-style-check.py` | **GREEN**（11 行 / 72 列 / 3 段，rc=0） | v4 回放 WARN（rc=2） |

## 5) 外发状态

- **未外发 / 待审批**：没有 `git send-email`、没有 `scripts/send-gate.sh request/send`、没有 `SEND.sh`、
  没有写 `versions/send-log.tsv`、没有改 `versions/bot-review-handled.tsv`。
- 真发走 `scripts/send-gate.sh`（`SEND.conf`/`SEND.sh` 本目录未建；待父会话/用户批准后按 v5 形态补齐）。
