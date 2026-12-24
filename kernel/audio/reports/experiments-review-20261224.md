# kernel/audio 上机/上游进度梳理（2026-12-24）

## 0. 一页结论

| 路线 | 状态 | 关键数字（读数） | 下一步 |
|---|---|---|---|
| aw88461 v3 系列 | 上游已合入 `broonie/sound.git for-7.5`（2026-12-24T00:27:38Z，11/11 commits `9227a99cd9ba..b0a1c8a5ad04`；patchwork 11/11 accepted） | — | 无需再发；本地记录已回填 `SENT.md` |
| aw88461 v4 整包 11 枚 | **作废**（不得发送；v3 已合入） | — | 保留归档 |
| aw88461 v4 增量（1 枚 `recover()` 失败路径改调 `aw88461_down`） | **备料完成；未发送；未排期**（taskboard `t-20261223-0d4d3f` blocked） | checkpatch `--strict --no-tree --ignore=UNKNOWN_COMMIT_ID` 0E/0W/0C rc=0；msg-style GREEN；`git am --3way` rc=0（tree `b592f67f…` = 原 v4 HEAD tree）；W=1 编译 0 warning；基线 for-7.5 与本地 v3 applied blob 同为 `c695ac22…` | 用户核对/批准外发（最早发送窗口 2026-12-24T12:32Z 已过，需重跑 send-gate/频率门） |
| aw88461 v4（旧整包）上机回归 | **已上机 PASS（本机有 RSTN）** | 2 片功放 probe 成功；`aplay hw:0,0` 冷/热 rc=0；播放中两片 `ID=0x2308`、`SYSST=0x0315`；dmesg aw88461 error/fail=0；回程原核 `g0c176e8f` | 仅证明有 RSTN 路径无回归 |
| 无 RSTN 硬件路径（v3 03/11 / 增量） | **未上机 / 未证实**（本机无无 RSTN 板） | 软复位 `ID=0x55aa` 是否能清 SYSST 粘滞位未证实 | 需无 RSTN 硬件；无板则只能保持未证实 |
| pipewire SBC / 其它改动 | 上游 issue #5659 等 watch 中（见 `device/versions/upstream-watch.tsv`） | 无代码补丁 | 等维护者回应 |

## 1. 路径指针

- v3 实发/合入：`kernel/audio/drafts/aw88461-v3-20261221/SENT.md`。
- 已作废 v4 整包：`kernel/audio/drafts/aw88461-v4-20261223/`（不得发送）。
- 增量备料：`kernel/audio/drafts/aw88461-v4-delta-20261224/`（1 枚 patch + 本地门日志）。
- v4 上机回归：`kernel/audio/reports/aw88461-v4-device-test-20261223.md`（含 2026-12-24 追记：整包作废、增量替代）。
- 本地 `audio-alsa-init.sh` 已补 v4 新音量控件名兼容（旧名回退 + 离线自测）。

## 2. 待办分类

1. **外发批准**：aw88461 v4 增量（1 枚）未发；需用户二次核对 + `upstream-gate`/send-rate 重跑（同族 aw88461-followup 间隔≥2 天，窗口已到但未发）。
2. **需硬件/未上机**：无 RSTN 路径（recover 失败路径、软复位清 SYSST）本机无法验证，标 **未上机 / 未证实**。
3. **不做**：08/11 提交信息 Low 项已随 v3 合入，提交信息不可改，记录不做。
4. **其它未上机重测**：pstore/battmgr rebase 见 `device/reports/experiments-review-20261224.md`（taskboard `t-20261224-b84322`）。
