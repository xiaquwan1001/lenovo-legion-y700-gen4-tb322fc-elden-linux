# patches-userland/gpu-rc4-20261203 — T69① a830 对表后的「仍需本地」件

日期：2026-12-03　基树：`/tmp/w740` = `v7.4-rc4-512-gfe6ff8d5d675c`
全账与判定：`archive/20261219-reports-old/t69-gpu-rc4-replay-20261203.md`

## 为什么只有 4 枚、且只有 C 类

A 类（本地可删，312 行）与 B 类（10 处适配，收敛为「照抄上游」）的动作**全部是删本地代码**，
写成补丁会把上游代码变成我们的包袱。本目录只放 C 类里**上游确实没有**的东西。

| 文件 | 类别 | 一句话用途 | 状态 |
|---|---|---|---|
| `0001-clk-qcom-gdsc-add-HW_CTRL_SKIP_DIS-flag.patch` | C1 | 新增 `HW_CTRL_SKIP_DIS` flag：交给硬件时序器的 GDSC 不再被软件写 SW_COLLAPSE，disable 只撤 icc/rsupply 票 | `git apply --check` 通过 |
| `0002-clk-qcom-dispcc-sm8750-mark-mdss-gdscs-HW_CTRL_SKIP_DIS.patch` | C1 | 把 flag 挂到 `mdss_gdsc` / `mdss_int2_gdsc`（elden 显示稳定性依赖） | `git apply --check` 通过 |
| `0003-clk-qcom-gcc-sm8750-pcie-gdsc-active-wakeup.patch` | C2 | PCIe 两个 GDSC 的 `.pd` 加 `GENPD_FLAG_ACTIVE_WAKEUP`（genpd 侧，不是 gdsc flags） | `git apply --check` 通过 |
| `0004-elden-board-gpu-wiring.dtsi` | C4 | **不是补丁**：elden 板级片段（`&gpu status okay` + `&gpu_zap_shader firmware-name`）。上游树无 elden dts，等 M3-DTS v11 并入 | 不适用 |

## 复跑

```sh
for p in patches-userland/gpu-rc4-20261203/*.patch; do
  git -C /tmp/w740 apply --check -p1 "$PWD/$p" && echo "OK $p"; done
```

## 未出件（有意）

- **C3** GMU `opp-687500000`：裁决为「跟上游删」，等上机数据推翻时才加回（那时是 3 行 DTS，不值一枚补丁）。
- **C5** gpuss 分级冷却：归 M3-DTS 的 `patches/…/0010-thermal-graded-trips.patch`。
- **B5** GMU 基址：值取上游还是保本地，只能上机定（见报告 §3-B5 与 §6）。

## 边界

未编译、未上机、未跑 `checkpatch`/`dtbs_check`。只有 `git apply --check` 这一道。
