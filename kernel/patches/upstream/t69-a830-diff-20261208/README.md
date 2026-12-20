# patches/upstream/t69-a830-diff-20261208 — T69 a830 三枚草案（重建）

日期：2026-12-08　全账：`reports/t69-a830-drafts-20261208.md`
重建依据：`archive/20261219-reports-old/t69-gpu-rc4-replay-20261203.md`（A/B/C 三表）、`archive/20261219-reports-old/a830-upstream-diff-20261129.md`

## 目录性质（先读这一段）

**A/B 两枚不是 upstream 系列**，它们是 `replay 动作清单的可执行形态`：宿主是本仓本地 replay 树
（v7.3.6 + elden payload），用途是「重放到 v7.4 时不得把这些本地件带过去」。
**上游候选只有 C 那一枚里的三处**（`gdsc` flag / `dispcc` 两处 / `gcc` PCIe ACTIVE_WAKEUP），
将来要发就另起系列走 `TASKS/README.md` §7，并先把 `0003` 用 `git format-patch` 重出件（checkpatch E 会落在
补丁文件空上下文行尾空格上，源树 `git diff --check` 干净）。

⇒ **不要把 0001/0002 接进 `SEND.sh` / `BASELINE.tsv`**；那两张表只收上游件。

## 三枚

| 文件 | 类别 | Host（宿主树） | Purpose | 改动面 | 门禁 |
|---|---|---|---|---|---|
| `0001-A-class-drop-local-a830-duplicates.patch` | A | `build/replay-20261129/pristine-7.3.6`（`eafc1e5b4cb8`） | replay 时不得带过去 | 3 文件，`−315`：`a6xx_catalog.c` −309、`adreno_gpu.h` −5、`gcc-sm8750.c` −1 | `git apply --check` OK；`a6xx_catalog.o` 编过 |
| `0002-B-class-align-gpu-gmu-nodes-with-upstream.patch` | B | 同上 | replay 时不得带过去 | 1 文件 `sm8750.dtsi`，`+107 −87` | `git apply --check` OK；`sm8750-lenovo-elden.dtb` 编过 |
| `0003-C-class-gdsc-hwctrl-skip-dis-pcie-active-wakeup.patch` | C | `v7.4-rc5`（`fe6ff8d5d675c`） | **上游候选**（要发走 §7） | 4 文件，`+25 −2`：`gdsc.h` +2 / `gdsc.c` +19 / `dispcc-sm8750.c` +2−2 / `gcc-sm8750.c` +2 | `git apply --check --cached` OK；`gdsc.o`/`gcc-sm8750.o`/`dispcc-sm8750.o` 编过 |

`C` 的板级两项（C4 zap `firmware-name`、C5 gpuss 分级冷却）在 rc5 树里**没有宿主文件**（上游无 elden dts），
写在 `0003` 的说明段里；片段件仍在 `patches-userland/gpu-rc4-20261203/0004-elden-board-gpu-wiring.dtsi`。

## 复跑（各自宿主，别混）

```sh
R=/home/xuqianhui/y700-elden
git -C $R/build/replay-20261129/pristine-7.3.6 apply --check $R/patches/upstream/t69-a830-diff-20261208/0001-*.patch
git -C $R/build/replay-20261129/pristine-7.3.6 apply --check $R/patches/upstream/t69-a830-diff-20261208/0002-*.patch
git -C ~/elden-cache/trees/active/<rc5树> apply --check --cached $R/patches/upstream/t69-a830-diff-20261208/0003-*.patch
```

`_tree-final.diff` = 两棵租用树 release 前的 `git diff` 合订（A+B 一份、C 一份），产物不只活在树里
（PITFALLS #875）。

## 边界

未上机、未跑 `dtbs_check`（只 `-W=1` 编 dtb）、未发信、未碰设备、未改 `versions/` 台账。
