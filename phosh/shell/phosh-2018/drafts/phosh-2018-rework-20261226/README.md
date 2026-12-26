# phosh!2018 rework 备料（2026-12-26）

- 工作树：`/tmp/phosh-2018-rework-20261226`，branch `rotation-suggestion-rework`（基于 main `cff8ab46`，head `b92b97a5`，未 push）。
- `patches/`：`git format-patch main..HEAD` 的 4 个补丁（claim/release+模式语义、sensor-suggest+helper、rotate-button UI、shell fullscreen inhibit）。
- `mr-description-draft.md`：精简后的 MR 描述（含 `Draft:` 前缀、Signed-off-by、Assisted-by；已回填 head `b92b97a5` 实机读数与未上机/未证实边界，22 行 / 1191 字符，在 gitlab/mr 软线 1200 字符内）。
- `note-2975580-reply-draft.md`：note 2975580 线程简短英文回复草稿（已加一行 on-device 读数与“传感器注入、非手转”边界）。
- `await-approval-commands.md`：待放行 push / MR 改 Draft+描述 / 发评论命令与 upstream-gate preflight 结果（含 receipt 路径、TTL 4 h 与 dedup 404 记录）。
- `receipt-mr2018.json`、`receipt-note2975580-reply.json`、`latest.json`：2026-12-26 preflight receipt（`--offline`，TTL 4 h；**外发前过期须重跑**）。
- 报告：`phosh/shell/phosh-2018/reports/phosh-2018-rework-20261226.md`（离线/构建/MR 面）。
- 设备测试报告：`phosh/shell/phosh-2018/reports/phosh-2018-rework-device-20261226.md`；原始产物 `phosh/reports/artifacts/phosh-2018-rework-device-20261226/`。

## 设备证据（2026-12-26，head `b92b97a5` 已上机）

- 自动阶段 **7/7 PASS**（基线 / 传感器建议 hold+expire / 建议接受 / 全屏 inhibit / 关闭恢复 / phosh 进程唯一 / `critical=0`），`RESULT=PASS` rc=0；恢复 stock **8/8 项校验通过**（stock sha `8f6dc44b…`、pids=1、divert=0、hold=0、debugenv=0、无残留件、greetd active、orientation-lock 复原 true）。
- **未上机**：物理旋转（人工转机身）、按钮真实触摸 tap。
- **未证实**：锁屏/overview/竖屏全屏/maximized/`SENSOR` 档 inhibit 边界、app 切换瞬间一帧抖动、物理方向滞后。
- **未解**：MR 侧 `check-style` 既有行格式、`asan` 失败归因、`upstream-gate dedup` 404（U4/U20 未过）；note 2975580 锁屏默认策略仍等下维护者。
- 全程未 push、未改 MR/issue/评论；设备侧未写分区/GPT/boot 槽/固件（本轮设备写仅限 `phosh-install.sh` 部署被测件并已恢复 stock）。
