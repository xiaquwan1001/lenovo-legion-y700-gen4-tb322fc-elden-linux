# LANE-B 复核记录（上游化门与基线债，2026-12-04）

L1 = worker lead；L2 = B1/B2/B3 三个 `custom.ustc-pool/ustc-glm` worker，同步收齐后统一复核。

## 产物

| 件 | 路径 | 读数 |
|---|---|---|
| B1 脚本 | `scripts/send-preflight.sh`（唯一代码改动） | BASELINE.tsv `tree_ref` 推导树；无 BASELINE 且未显式给 --tree/--base ⇒ rc=2「undeterminable」，不回落 mainline；显式 --tree 仍最高优先 |
| B1 报告 | `archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md` | self-test 4→5 条 rc=0；v5 系列实测 VERDICT: OK rc=0（drm-misc-next 树，receipt `…T023730Z.txt`） |
| B2 报告 | `archive/20261219-reports-old/upstream-blob-baseline-plan-20261204.md` | 66 系列：可安全钉 5 / 待 rebase 10 / 作废 33 / 无需 16 / 已有 2；全量 --check 204 行实跑入表；BASELINE 现值 4/4 一致 |
| B3 镜像 | `out/t101-dbg-20261204/boot-elden-lts72-dbg-msm-20261204.img` | sha256 `025a317f22ab…dd7ba09`，85,536,768 B；header v2 不变；三段 sha256 与原件相同 |
| B3 报告 | `archive/20261219-reports-old/t101-debug-img-20261204.md` | cmdline 逐字含 `initcall_debug` + `dyndbg="file drivers/gpu/drm/msm/* +p"`；坑：两个 --append 会互相覆盖，已分两次串行 |

## L1 自复核（独立重跑，2026-12-04）

- `gate.sh --lane b`：**rc=0**（8 项全 ok，含在飞补丁冻结）。
- `send-preflight.sh --self-test` 独立复跑：**5/5 ok，rc=0**（新增 5/5 钉住 drm-misc@drm-misc-next ⇒ 不得落 mainline）。
- B3 抽样复跑：`boot-img-cmdline.py --dump` 回读 cmdline 两 token 逐字命中、`header_version=2`；sha256 现算与报告一致，
  且与 12-03 实验 1 件 `boot-elden-lts72-dbg-20261203.img`（T101.md 记 sha `025a317f…`）**逐位相同** =
  确定性重打包交叉印证（同 payload + 同追加 cmdline ⇒ 同字节）。
- B2 抽样复跑：nt36536-ts-v5 判据命令复跑与全量表逐位一致（worker 已做，报告 §L1 复核）。
- 越界 `git status --porcelain`：lane B 足迹 = `M scripts/send-preflight.sh` + 3 份新报告 + 新 receipt
  + `out/t101-dbg-20261204/`（不入库）。其余改动（TASKS/NEXT、droidloom、atl-p0-build.sh 等）= 并发 lane 在飞件。
  零外发 / 零设备 / 零 push / patches/** 冻结 / TASKS 状态行未动 / 未跑 vk-identity.py。

## 待 L0（≤3）

1. 上机（零写盘）：`fastboot boot out/t101-dbg-20261204/boot-elden-lts72-dbg-msm-20261204.img`，按 T101 四类判据读 probe 返回值。
2. 裁定 B2 清单：5 条「可安全 --write-baseline」是否授权执行（本轮未写任何 BASELINE.tsv）。
3. preflight 新语义（无 BASELINE ⇒ rc=2）对存量 SEND 流程的影响：存量系列投递前需补 BASELINE.tsv 或显式 --base/--tree。
