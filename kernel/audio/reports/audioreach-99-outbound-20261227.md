# audioreach-topology PR #99 外发回读（2026-12-27）

- 授权：2026-12-27 用户全量外发放行；仅 API/HTTPS fork 推送，未调用已移除 upstream-gate/cpg。
- 读回时间：2026-12-27 07:33 UTC。

## 数字结论

| 项 | 现态（API 回读） |
|---|---|
| PR #99 | `open / draft=false`，标题 `topology: qcom: add Lenovo Legion Y700 Gen4 topology`，head `8237a665`（1 commit，2 files，+74/-0），`mergeable=true / mergeable_state=blocked / rebaseable=true` |
| 行动 | force-push `9f4c0a45 -> 8237a665`（基于最新 main `592149f`）；PATCH 标题+正文（正文与 `PR-BODY.md` 逐字节一致，2385 B）；POST 评论 note `8114595419`（PING） |
| CI | `DCO` success；`Builds` workflow run `52073531338` = `action_required`（fork PR 需维护者批准，测试未运行） |
| 设备验证 | 沿用 2026-12-26 报告：新 tplg 在设备 rootfs 上 `snd-sc8280xp` unbind/bind 实测通过，stock 已还原；**未写入 boot 槽，重启持久化未部署** |
