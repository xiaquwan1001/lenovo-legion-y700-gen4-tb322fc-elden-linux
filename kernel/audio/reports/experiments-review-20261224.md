# kernel/audio 上机/上游进度梳理（2026-12-24）

## 0. 一页结论

| 路线 | 状态 | 关键数字（读数） | 下一步 |
|---|---|---|---|
| aw88461 v3 系列 | 上游已合入 `broonie/sound.git for-7.5`（2026-12-24T00:27:38Z，11/11 commits `9227a99cd9ba..b0a1c8a5ad04`；patchwork 11/11 accepted） | — | 无需再发；本地记录已回填 `SENT.md` |
| aw88461 v4 整包 11 枚 | **已作废并删除**（v3 已合入；用户 2026-12-24 指示删除） | — | 无 |
| aw88461 v4 增量（1 枚 `recover()` 失败路径改调 `aw88461_down`） | **已发送**（2026-12-24T04:41:29Z；MID `<20261224044129.2437022-1-xiaqinghuan@mail.ustc.edu.cn>`；lore 200） | checkpatch 0E/0W、msg-style GREEN、`git am --3way` rc=0（tree `b592f67f…`）、W=1 0 warning；send-gate receipt 绿/批准/`Result: 250` 1/1；频率窗口未到按用户指令以 `--override-reason` 放行并留审计 | 等上游回复；不再有发送待办 |
| aw88461 v4（旧整包）上机回归 | **已上机 PASS（本机有 RSTN）** | 2 片功放 probe 成功；`aplay hw:0,0` 冷/热 rc=0；播放中两片 `ID=0x2308`、`SYSST=0x0315`；dmesg aw88461 error/fail=0；回程原核 `g0c176e8f` | 仅证明有 RSTN 路径无回归 |
| 无 RSTN 硬件路径 | 按用户 2026-12-24 裁定**整条删除、不计为待办** | — | 无 |
| pipewire SBC / 其它改动 | 上游 issue #5659 等 watch 中（见 `upstream/versions/upstream-watch.tsv`） | 无代码补丁 | 等维护者回应 |

## 1. 路径指针

- v3 实发/合入：`kernel/aw88461/audio/drafts/aw88461-v3-20261221/SENT.md`。
- 原 v4 整包：`kernel/audio/drafts/aw88461-v4-20261223/`（2026-12-24 按用户指示删除，已作废）。
- 增量备料与发送：`kernel/aw88461/audio/drafts/aw88461-v4-delta-20261224/`（1 枚 patch + 本地门日志 + `SENT.md` + `SEND.conf`/`SEND.sh`）。
- v4 上机回归：`kernel/audio/reports/aw88461-v4-device-test-20261223.md`（含 2026-12-24 追记：整包作废、增量替代）。
- 本地 `audio-alsa-init.sh` 已补 v4 新音量控件名兼容（旧名回退 + 离线自测）。

## 2. 待办分类

1. **已发**：aw88461 v4 增量 1 枚已发送（2026-12-24T04:41:29Z）；等上游回复，无发送待办。
2. **删除路线**：无 RSTN 板路径按用户 2026-12-24 裁定整条删除、不计为待办。
3. **不做**：08/11 提交信息 Low 项已随 v3 合入，提交信息不可改，记录不做。
4. **其它未上机重测**：pstore/battmgr rebase 见 `device/reports/experiments-review-20261224.md`（taskboard `t-20261224-b84322`）。
