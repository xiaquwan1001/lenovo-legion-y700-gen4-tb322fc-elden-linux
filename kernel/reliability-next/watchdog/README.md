# Watchdog · Elden APSS 归属与启动对照

**4/4 项离线复核符合预期；本板 `reserved` 未上机，复位原因和固件归属未证实。** 旧 vk215 到候选 SSH 的 0/1 → 3/3 只比较默认可用和 `disabled`。保留日用板级禁用；验证上游方案时必须先解除这层覆盖，再核最终 DTB。

- [归属决策、三板对照、上游评审提纲与复跑命令](reports/apss-decision-20270101.md)
- [离线复核脚本](scripts/test-apss.py) · [原线程英文回稿](../../dts/drafts/elden-wdt-scmi-b3-20261231/apss-wdt-reply.txt)（备料，不另造同题补丁）
- [CPU OPP / ICC 对照](../cpu-opp/reports/scmi-decision-20270101.md)单独验收；本项固定 CPU 回退，不用调频结果判定 watchdog 归属。
