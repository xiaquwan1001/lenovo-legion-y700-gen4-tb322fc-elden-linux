# driver-warnings-20261201 — W=1/sparse/smatch 驱动静态审计零风险修

日期：2026-12-01。审计报告：`archive/20261219-reports-old/driver-w1-sparse-audit-20261201.md`。

**结果：W=1 在当前树（HEAD `a6726a2de`）与基线（v7.3.6-base）上，对全部审计对象均为 0 告警，因此本目录不产任何 patch。**

- 审计对象与命令原文见报告「总表 / 方法」节；日志留存 `/tmp/drvq/w1*.log`（/tmp，重启即失，如需归档另行 out-archive）。
- sparse / smatch 未安装，未跑；待装清单见报告「未跑的道」节。装好后补跑，若出告警再按报告「哪些告警必须等驱动上游化一起修」的口径决定是进在飞系列 v+1 还是落在本目录作独立主题。
- 本目录定位：**只放「系列已发完、与 series 主题无关」的零风险修**（缺 `static`、未使用变量、`%zu` 类），每枚一个主题，不投递、不 commit。
