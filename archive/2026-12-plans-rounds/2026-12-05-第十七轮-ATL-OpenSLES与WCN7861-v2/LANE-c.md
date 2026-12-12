# lane c — 设备侧 WCN7861 速率取证（只读）

- gate：`bash .pi/plans/2026-12-05-第十七轮-ATL-OpenSLES与WCN7861-v2/gate.sh --lane c` ⇒ **rc=0**（A1/S1/S2/X 全 ok）
- 报告：`reports/wcn7861-baud-evidence-20261205.md`（10.2 KB）；原始日志 `out/wcn7861-evidence-20261205/`
- 设备：`7.3.6-debug-vk189-suspend-ga6726a2def8f`（`build/replay-20261129/pristine-7.3.6` @ `a6726a2def8f`），全程持 `device-lock`
- **结论①（推翻）**：现役内核上「主机与控制器都落 115200」不成立 —— tracefs `geni_serial_set_termios` 实测终态
  `baud=8000000`；控制器侧由外设命令 `31 00 f1 ff 02 02 15`（= `QCA_BAUDRATE_8000000`）切 8 Mbps。
  `115200` 只出现在外设固件下载阶段（阶段值）。
- **结论②（缺陷仍真，口径要改）**：mainline v7.4-rc5 基线 `qca_get_baudrate_value()` 无 8000000（blob `158f294:1341-1343`）
  ⇒ 控制器收 115200、主机被 `serdev` 切 8 Mbps 且 rc 被丢弃 ⇒ **两侧不一致**（推断为 hard failure，非「静默慢 69×」）。
  该推断**未上机**（需写槽位干净 mainline，越界）。
- **关键差异**：本机内核 = 本地 D07/Peach 形状（`qca_peripheral_*` + `qca_wcn7861_uses_current_baudrate()`，:2156/:2178/:2348），
  **不是**已投 v1 补丁形状 ⇒ v1 的 `max-speed=8000000` 在干净 mainline 上的行为不能用本机实测代表。
- 恢复：dyndbg `-p` 复核 0 行；trace enable/tracing_on = 0；第二道 = 重启自然恢复；设备态 `UP RUNNING errors:0`。
- 零写盘：仅 `/tmp` 脚本 + debugfs/tracefs 临时位；未写分区/槽位/DTS/持久配置。
- 父代理待办：① v2 是否仍改 `3200000`（lane b 已按此做）与本实测不冲突，但答复 sashiko 时不宜引用「实测 115200」；
  ② 若要把本机这种已工作的 8 Mbps 路径上游化，需要单独立项（当前主线没有 `qca_peripheral_*` 这一大块）。
