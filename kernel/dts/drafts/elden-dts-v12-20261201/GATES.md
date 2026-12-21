# elden-dts-v12 门禁账（2026-12-01）

基线：`build/replay-20261129/pristine-7.3.6` @ `a6726a2de`（v7.3.6-base-5-g…，与 t82-pcie 验证轮同 HEAD）。
一次性 worktree `/tmp/dts12-wt`，构建对象目录 `/tmp/dts12-obj`（复用 `/tmp/pcievd-obj/.config` → `olddefconfig`，`config-prep.log`）。
验证态 = 工作树把 `Documentation/devicetree/bindings/pci/qcom,pcie-sm8550.yaml` 回退到 `v7.3.6-base`（上游原件），**未 commit**。

| # | 门 | 命令 | 结果 |
|---|---|---|---|
| 1 | apply --check（干净树） | `git reset --hard a6726a2de && git apply --check v12-0001-…patch` | **rc=0**，无 offset/fuzz |
| 2 | dtbs_check 前（binding 回退态，补丁未应用） | `make O=/tmp/dts12-obj ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb` | rc=0；`elden.dtb:` 诊断 **2** 条：`pcie@1c00000 … 'vdda-supply' was unexpected`（=D38）+ `tn@109ab000 … 'arm,primecell-periphid'`（既有，无关）。原始输出 `logs/dtbs-check-before.log` |
| 3 | dtbs_check 后（同态 + 应用补丁） | 同上 | rc=0；诊断 **1** 条（仅剩 tnoc）；**净减恰 1，零新增**。原始输出 `logs/dtbs-check-after.log` |
| 4 | checkpatch | `perl scripts/checkpatch.pl --strict --no-signoff v12-0001-…patch` | **0 errors / 0 warnings / 0 checks**（7 行），"ready for submission" |
| 5 | 收件人 | `./scripts/get_maintainer.pl --no-rolestats` | To andersson@；Cc konradybcio@ / robh@ / krzk+dt@ / conor+dt@ / linux-arm-msm@ / devicetree@ / linux-kernel@ |
| 6 | 上机 | — | **未做**（本改动为供电无操作，无上机判据面；见 README「三问门」1） |
