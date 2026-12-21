# GATES —— elden-dts-v14-20261221（v13 的 v2）

机械门读数 = `kernel/cache/trees/gate-dtbs/elden-dts-v14-20261221-logs/`（`gate-upstream-dtbs.sh` 2026-12-21 跑）。
本文件只放 G5 要用的可判记录（`<32 位 md5>  <路径>.dtb`）。

## G5 记录（带本补丁的 elden DTB）

```
47f19fd383666ac6840aec772d306edc  arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb
```

- 基线 `ca0eb21c2777`，obj = `kernel/cache/trees/gate-dtbs/elden-dts-v14-20261221-obj`。
- 后一代 = v13 的 `130efddd1d910c56e2df4f44437df36b`（同基线、只有 `&iris { status = "okay"; }`）；
  本代多 `firmware-name` 一行 ⇒ md5 变化符合预期。
- G4 dtbs_check：4 条诊断，与 v13 逐条相同（wl2868c / videocc clocks / apss-wdt ×2，全是既有存量），
  新增 0 条 ⇒ `firmware-name` 被 `qcom,venus-common.yaml`（`firmware-name: maxItems: 1`）接受。
