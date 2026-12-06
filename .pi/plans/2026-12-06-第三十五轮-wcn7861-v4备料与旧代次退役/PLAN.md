# 第三十五轮 PLAN（2026-12-06）：wcn7861 v4 备料 + 旧代次升级脚本退役

报告：`reports/r35-wcn7861-v4-prep-and-legacy-retire-20261206.md`

## Lane 表

| lane | 边界（文件） | gate | 状态 |
|---|---|---|---|
| A wcn7861 v4 系列 | `patches/upstream/wcn7861-bt-v4-20261206/**`（0001 + README/BASELINE/GATES/gate.sh/SEND.sh） | `./gate.sh <pristine>` + `--selftest`；`send-preflight.sh --base t86-7.4-rc5`；`SEND.sh --dry-run` | DONE（全绿；未发送=人工闸） |
| B 旧代次退役 | `scripts/droidloom-57-upgrade.sh`、`scripts/droidloom-58-upgrade.sh`、`scripts/droidloom-59-upgrade.sh` | `--apply` 默认拒（rc=1）；三脚本 `--selftest` 9/9·7/7·9/9 | DONE |
| C 门禁 | `scripts/doctor/48-cell-overrides.sh` A7 + `scripts/README.md` 三行 | `48-cell-overrides.sh` 全绿（13 项） | DONE |
| D 61 转正窗口 | `out/droidloom-r35-20261206/`（`window.sh`+`probe.sh`+55 基线读数） | apply→audio/ime/camera/persist 3×→回滚 | **BLOCKED**：apply 后 20 s 整机 abrupt 复位（色带、零 panic 标记）⇒ 证据交 `~/hw-stability/evidence/inbox/20261206-y700-elden-abrupt-reset-color-bands/`，PITFALLS #859 |

## 下一批

0. **61 重跑前置（人工）**：55 健康态只 `systemctl --user stop droidloom.service`（不换文件）看色带/复位是否复现；
   在此之前不要重试 61 apply（#859）。
1. **61 转正评估**（窗口已备）：四组判据同 55 口径 —— audio（audible）/ 相机（IPA+AE）/ 输入法（stevia+osk）/ 持久性
   （3 次 cell 重启 + 1 次主机重启）。窗口沿用 `out/droidloom-r34-20261206/window2.sh` 模式（`droidloom-61-stage.sh --push`、
   boot_id 守卫、串口切片、回滚核实），结果落 `reports/droidloom-61-promotion-*.md`。**主机重启项会打断会话 ⇒ 单独批 + 预约收尾**。
2. 机器人评审按用户 12-06 裁定：同一系列 ≥30 min（`--cache-ttl 1800`），只扫 `logs/sent-*` 或 SENT.md 的真投系列。
3. b2b（14:0x abrupt 复位）只在复现时取 `out/*/serial-window*.log`。
4. wcn7861 v4 发送 + 回信正文 = 人工门（v3 冻结 + #847 频率门；回信 To/Cc 必须带三个列表）。
