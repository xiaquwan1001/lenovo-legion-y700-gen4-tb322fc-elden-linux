# stevia draft pack — layer surface 在 ack configure 后补 state-only commit（2026-12-28）

> **2026-12-28 备料时未外发；后续发布记录见 [2026-12-29 回执](../../../reports/outbound-20261229-D.md)。**
> **2026-12-29 本人确认**：[Stevia !353](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/353) 保持 Draft；[路线、任务与投递判据](../../reports/stevia-353-history-20261229.md#6-后续路线与投递判据)。本目录直接 commit 稿只作对照，不按旧稿外发。
> - [x] GTK3 同源 A/B/C 主机与嵌套 `t-20261229-80b163`：[单屏 11/44 → 0/44，双屏缺帧与撤屏未解](../../reports/stevia-353-host-20261229.md)。
> - [ ] 设备验证 `t-20261229-5bda9c` 暂不放行；先复核缺帧与撤屏边界。不按本地实验稿更新 !353。
> - [ ] GTK4 只跟踪和下游验证 `t-20261229-7ca443`：复用已有观察项，相关实现变化或征测时再评估；不介入维护者 Draft。
> 任何对外文本发出前须经用户二次核对（send gate）。
> 撰写协助：pi coding agent (LLM)；上游文本已带 `Assisted-by: pi coding agent (LLM)` 披露。

## 文件

| 文件 | 用途 | 状态 |
|---|---|---|
| `issue-draft.md` | 独立 issue 草案：stevia `osk` layer surface ack 第二个 configure 后不 commit，导致 phoc 3 s layout transaction `Timeout (3000ms)` | 草案 / 未外发 |
| `MR-DESCRIPTION.md` | 独立 MR 描述草案（补丁 = `src/contrib/layersurface.c` ack 后补一次 state-only commit，+5 行） | 草案 / 未外发 |
| `phoc-838-correction.md` | 给 phoc !838 描述/评论的短更正建议（3/11 Timeout 归属已查明） | 草案 / 未外发 |

## 事实来源（只引用，不重述为本人新上机）

- 上机报告：`phosh/stevia/reports/stevia-osk-ack-commit-device-20261228.md`
- 补丁与 host 验证：`phosh/stevia/patches/stevia-osk-ack-commit-20261228/`（`0001-contrib-layersurface-Commit-after-ack-configure.patch`、`README.md`）
- host 侧报告：`phosh/stevia/reports/stevia-osk-ack-commit-20261228.md`
- 上机证据归档：`phosh/stevia/reports/artifacts/stevia-osk-ack-commit-device-20261228/`（`MANIFEST.txt`、`data/e0-insvc/`、`data/e1-patched/`、`data/e2-trace/`、`data/e3-trace11/`、`logs/`、`screens/`、`restore/`）
- 归属前提（2026-12-26）：`phosh/phoc/phoc-838/reports/phoc-3s-osk-ack-attribution-20261226.md`、`phosh/phoc/phoc-838/reports/t136-osk-timeout-attribution-20261226.md`

## 一句话数字（摘自上述报告）

stock phoc 0.59.0-1 下同一 11 转 OSK 工况：测前在役件 `13b74d18…` → `Timeout +3 / assertion +3`；
补丁件 `1c22a505…` → `Timeout Δ0 / assertion Δ0`；`WAYLAND_DEBUG=client` 追踪 6/6 二次 configure 全 ack + state-only commit（ack→commit 3–6 µs）；收尾已回滚读回基线，计数增量 `+3/+3` 全部来自测前对照 E0。

## 写域声明

本目录为 D lane 新建；未改 README、旧稿、reports、patches、任务板；未改 DUT 代码。
