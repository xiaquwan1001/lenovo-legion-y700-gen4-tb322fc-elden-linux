# M8 mdss v8 —— 门读数摘要（2026-12-15 r108）

**状态：备料，未外发，待发/待批（最早发信日 2026-12-18 UTC）。未 request/approve/send。**

原文与命令见 `reports/artifacts/mdss-krzysztof/gates.txt`；原始日志在
`reports/artifacts/mdss-krzysztof/`、`out/upstream-r108-mdss/`、`out/mail-r108-mdss/dt-logs/`。

| 门 | 读数 |
|---|---|
| G1 apply（lts-74，只读） | 1/3 / 2/3 / 3/3 全 rc=0 |
| G2 claim | cover/0001/0002/0003 全 PASS (rc 0) |
| G3 checkpatch --strict | 1/3 0E/0W/0C (281 行)；2/3 0E/0W/0C (16 行)；3/3 0E/0W/0C (9 行) |
| G5 msg-style | cover/0001/0002/0003 全 OK → VERDICT: GREEN |
| dt meta（dt-doc-validate） | mdss-common + 29 平台 = 30/30 rc=0，0 字节 |
| dt 全套（make dt_binding_check） | 0 条 meta error；唯一 example 诊断 = display/imx 既有噪声 |
| dt 数据层正例 | 29/29 mdss example dtb rc=0 / 0 字节 |
| dt 负控 | sm8650 两枚 → is too long（own schema）；sm8750 一枚 → is too short；三枚 → is too long；父还原单枚上限后 sm8750 两枚 → is too long |
| 发前 send-gate | 本轮未跑（不发 v8） |

未做：未改 `TASKS/**`、`versions/**`、`INDEX.md`、v7 冻结目录；v8 未实发。
