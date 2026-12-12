# LANE-e：D12 逐 hunk 裁定（只读；产物 `reports/d12-dts-v7-v10-20261205.md`，21210 B）

1. v7 取法：本仓 `linux/` 无 `ca0eb21c`（`git cat-file -t` Not a valid object）⇒ `curl .../qcom/linux.git/patch/?id=ca0eb21c`（5225 B，`3076f3ad…`）；文件体 2749 B / 129 行 / `4586cb3f…`。现态：qcom for-next 同 sha256、Makefile L522 已有 dtb 行、torvalds master 404。
2. v10 侧：`archive/…/elden-dts-v10-20261126/v10-0002-*.patch`（6560 B，`32fc2ac8…` = SHA256SUMS）；文件体 3043 B / 136 行 / `0c3707be…`；patchwork 15024580 仍 `new`、`commit_ref=None`。
3. v7 体 ≡ v8 体 ≡ v9 体（三份 sha256 全 `4586cb3f…`，`diff -q` 无输出）。
4. 尺寸口径：`3708` = **v9-0002** 差异体（`diff --git`→EOF，本仓逐字节复现），非 v7（v7 = 3741）；`4021` = v10-0002 差异体（精确复现）⇒ 台账把「我方 v9 vs v10」标成了「已合入 v7 vs v10」。真 v7→v10 内容差 = **2 个 hunk / 1113 B / +10 −3 行**。
5. 内容 hunk：H1 = `wl2868c_vsys` 注释 3→6 行（不进 DTB，0 功能差）；H2 = `pmic@2f` 加 4 条 `vin12/vin34/vin5/vin7-supply`（同指 `wl2868c_vsys`）。Makefile hunk 已在树。
6. H2 三层取证：binding 只强制 `anyOf vin7|vsys`（散文非 schema）；driver `vsys` 在即短路、`vin7` 分支两边都不走；core `have_full_constraints()` 含 `of_have_populated_dt()` ⇒ 缺 supply 落 dummy、不 `-EPROBE_DEFER`。⇒ 可观察功能差 **0**。
7. 裁定：H0 不做（已在树）· H1 不做（注释）· H2 不单独发（折进下代）。部级 = **不需要独立 delta 系列**；余下内容去处 = 下一版描述真轨（SPMI PMIC / `apps_rsc`）的板 DTS 必含项，如实声明随该系列走。
8. 反证：v10 2/2 对现树 `git apply --check` **rc=1**（`/tmp/applytest` 实测：文件已存在）⇒ 不得重投。
9. 若要现在结清：最小候选 = 只含 H2 的**新主题单件**（基线 qcom for-next），风险 4 条见报告 §6.3（等真轨 / 同条款改两次 / 与在飞 v10 并存须写明 supersedes / 需 send-approval）。
10. 不可核：3708 的「谁在何时算」无命令行留档（对象已定）；linux-next master 该文件 404 属快照滞后（推断，不载重）。
