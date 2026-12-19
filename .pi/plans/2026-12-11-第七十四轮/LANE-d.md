# LANE-d — iris（0003/0004 面）语义静态核查 + framemd5 备料（只读）

角色：researcher。父会话 = 第七十四轮 L0。立 2026-12-11。
背景：S2 把下游 payload 重贴到 7.4-rc6，`patches/replay-20261210-74/0003`（iris）**零冲突**，
零冲突 ≠ 语义对。上游 7.4 在 `drivers/gpu/drm/msm/` 的 iris 一带改了「`formats[]` 去索引 + `iris_hw_caps.ubwc` 门控」
这个主题 ⇒ 必须在真机上用 `framemd5` 证。设备窗口由 L0 持有，本 lane **只做主机侧静态核查与备料**。

## 边界

- 只读：`~/elden-cache/wt/lts-74`、`patches/replay-20261210-74/`、`patches/replay-20261210/`、
  `archive/20261219-reports-old/iris-backport-1222157-20261127.md`、`build/replay-20261129/pristine-7.3.6`。
- 写：`reports/iris-static-s274-20261211.md`、`out/iris-r74/**`。**不碰**设备、不碰 `versions/`、不改内核树。

## 要回答的三件事（每条给命令 + 原始读数）

1. **7.4 上游 iris 改了什么**：`git -C ~/elden-cache/wt/lts-74 log --oneline v7.3.6-base..v7.4-base -- drivers/gpu/drm/msm/` 里 iris/fmt 相关提交，
   逐条说清「formats[] 去索引」「ubwc 门控」落在哪个函数；我们 0003 的 diff 与它们是什么关系（重合 / 平行 / 冲突已裁）。
2. **我们的 0003 在 7.4 上语义是否等价**：把 0003 改动的每个符号在 7.4 树里定位（`rg`），指出
   ① 已被上游原生覆盖（⇒ 留着是重复/风险）、② 仍是我们独有（⇒ 必须验）、③ 签名/字段被上游改过（⇒ 编译过也可能跑错）。
3. **framemd5 备料**：给出一条可直接执行的 `framemd5` 90/90 对照命令序列（软解 vs 硬解，90 帧），
   期望比对方式与判据（逐帧 md5 全等 / 允许差异说明），落到 `out/iris-r74/framemd5-procedure.sh`（**只生成不执行**）。

## 判据（父会话独立复跑）

- `gate.sh --lane d` 全绿。
- 报告里三个问题各有「命令 + 读数 + 判定」三段，不许只给结论。

## 汇报格式（≤20 行）

数字结论（改动提交数 / 我们独有符号数 / 已覆盖数）→ 三个问题的判定 → framemd5 命令一行 → 上机时该看哪几个 dmesg 串。
发现「0003 在 7.4 上语义已变、必然出图错」这种结论时**立刻**在报告首行标 `★BLOCK 上机` 并说明，父会话据此决定是否先改树再打包。
