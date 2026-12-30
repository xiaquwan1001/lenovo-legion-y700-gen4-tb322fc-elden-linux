# phoc !838 多输出夹具证据草案（证据边界版）— 2026-12-27

> **本目录仅为草案备料。未外发、未 push、未改 GitLab MR/issue/评论、未碰设备。**
> 发出前须经用户二次核对。撰写协助：pi coding agent (LLM)。

## 文件

| 文件 | 用途 | 状态 |
|---|---|---|
| `MR-evidence-boundary.md` | 可粘贴的 !838 证据更新/回复草案：只写多输出软件夹具证据边界 | 草案 / 未外发 |

## 事实来源（只引用）

- 上机报告：`phosh/phoc/phoc-838/reports/t136-mr838-multioutput-20261227.md`
- 证据归档：`phosh/phoc/reports/artifacts/phoc-838-multioutput-sw-20261227T075952Z/`
  （`summary.json`、`logs/`、`screens/`、`wlr-randr/`、`probes/`、`controls/`、各 `S*/`、`P0-*/`）
- 拆分与 0002b 背景：`phosh/phoc/phoc-838/drafts/phoc-838-rework-20261226/README.md`
- 单输出设备验证（前序）：`phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md`

## 三条硬边界（先写在前面）

1. **不是纯 !838 的验证**：482 PASS 的主测件是 `0001 + 0002b`（`bd29f397…103d`），`0002b` 是另行拆分的后续行为补丁，**不随 !838 推送**；不能把 482 PASS 说成 !838（纯 `0001`）单独通过的证据。
2. **不是物理 DP**：全程 headless / nested-wayland 软件夹具（L2）；没有 USB-C/DP 外接屏、没有 EDID、没有真 GPU 多 CRTC；H1/H2 HIL **未上机**。
3. **live 会话未替换**：`/usr/bin/phoc` 仍是 stock `0f2b6bd8…c882`，nested 进程用独立 XDG/私有 bus 从宿主提供二进制启动；所有结论限于嵌套/无头夹具。

## 写域声明

本目录为 D lane 新建；未改 README、旧稿、reports、patches、任务板。
