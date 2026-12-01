# claim 门禁扩展：`--consumer-property`（in-tree 消费者）— 2026-12-01

> 恢复条件③（`TASKS/UPSTREAM.md` §7）的机判化。判据源头 = Konrad Dybcio 对 0001 的判决
> 「this is slop… brings no practical benefit」—— 事实真，但**上游没有 in-tree 消费者**。
> 本文由父代理接手完成（原 lane `286e3e04` 在长扫描上空转 25 min 后被我 stop，见 §4）。

## 0. 结论

| 项 | 结果 |
|---|---|
| 新增选项 | `--consumer-property <prop>`（可多次）/ `--consumers` 别名 / `--consumer-compatible <compat>`（可多次，命中任一）/ `--allow-no-consumer=<理由>` / `--auto-consumers` |
| 判据 | 给了 `--consumer-compatible` ⇒ 只数「compatible 含该串的节点」里的命中，**scoped=0 ⇒ FAIL**（`--allow-no-consumer` 降 `[warn]` 并原样打理由）；未给 ⇒ 全局计数、0 ⇒ FAIL，并打一行 `note` 提醒通用属性会被假阳性掩盖 |
| 输出双栏 | scoped 数 = 判定；全局数只作 `[info]`，并列前 5 条命中（含所属节点 compatible） |
| 自检 | `--self-test` **9/9**（新增 5 例：有消费者 rc=0 / 无消费者 rc=1 / `--allow-no-consumer` 降 warn rc=0 / scoped 假阳性用例 rc=1 / `&label` override 用例 rc=0） |
| 实跑 | 0001 `vdda-supply` + `qcom,pcie-sm8550` ⇒ **rc=1**（scoped 0）——**机器复现了 Konrad 的判决**；0003 `widgets` + `qcom,apq8016-sbc-sndcard` ⇒ scoped 0（**已知局限**，见 §3） |

## 1. 两条实跑（原始输出节选）

```
$ scripts/patch-claim-check.sh --patch patches/upstream/board-dts-conformance-20261201/0001-*.patch \
      --consumer-property vdda-supply --consumer-compatible qcom,pcie-sm8550
[FAIL] [explicit] consumer-property 'vdda-supply': 0 in-tree consumers on [qcom,pcie-sm8550] nodes
       (no matching board DT actually uses it)
== RESULT: FAIL (rc 1)
```
```
$ ... 0003-*.patch --consumer-property widgets --consumer-compatible qcom,apq8016-sbc-sndcard
[FAIL] [explicit] consumer-property 'widgets': 0 in-tree consumers on [qcom,apq8016-sbc-sndcard] nodes
```
（§3 说明这是 resolver 局限，不是上游真的没有消费者。）

## 2. 性能修复（父代理）

原实现的 `dts_grep`/`dts_grep_scoped` 对 **全树** `arch/*/boot/dts`（≳2000 文件）逐文件起 awk 建 label→compatible 映射 ⇒ 单次调用 >300 s（原 lane 就是卡在这里空转）。
父代理改法：新增 `DTS_SUBDIRS`（默认 `arch/arm64/boot/dts/qcom`，可用环境变量覆盖）与 `dts_dirs()`，`dts_grep*` 只在其中扫描。实测 **34.9 s / 32.8 s**（仍偏慢，但可用于一次性判据；不接入逐枚 preflight，G2 默认路径不启用 consumer 检查）。

## 3. 已知局限（必须人工确认的场景）

- **`&label { }` override 跨文件**：`widgets` 在本板形态里是板文件 `&sound { widgets = … }`，而 `sound` 节点定义在 `msm8916.dtsi:2068`（compatible `qcom,apq8016-sbc-sndcard`）。
  当前 resolver 只解析「块内 compatible」+ include 闭包，对这种「板文件 label override」未解析 ⇒ scoped 数偏低。
- 现成消费者证据（人工查，`v7.3.6`）：`arch/arm64/boot/dts/qcom/msm8916-alcatel-idol347.dts:278`、`msm8916-wingtech-wt86518.dts:57` 等 4 板。
- 规约：**scoped=0 时若属性是通用名（`*-supply`/`widgets`/`*-gpios`），必须人工复核 override 形态再判**；`--allow-no-consumer` 的理由里要写明「人工查了什么」。

## 4. 过程记录（诚实）

原 lane `286e3e04` 在 21:19 起跑，先完成 9 例 selftest（全过），随后进入实跑阶段**连续两次卡在同一 `cd … D=…` 截断命令**上，空闲 14 min / 6 s 反复；按全局规则 21（同工单两次空转 ⇒ 父代理自己做）我 stop 该 run，接手完成：
性能定位 → 改 `DTS_SUBDIRS` → 跑两条实跑 → 写本报告。lane 未留下任何半成品文件（其改动已在我之前的提交 `b89f823e7` 里）。

## 5. 对恢复条件③的判定

- 机判部分 **已具备**：`--consumer-property` + `--consumer-compatible` 能对「binding 声称的消费者是否存在」给出 scoped 判据，0001 这类「事实真、无消费者」会红。
- **缺口**：override 跨文件解析（§3）。因此恢复条件③ = **机判 + 人工 override 复核**，两者都要；已写进 `TASKS/UPSTREAM.md` §7 待父代理更新勾选。
