# 本仓技能目录（2026-12-04 拆分后；2026-12-19 起现存 3 项均 disable-model-invocation：不自动注入，需 `/skill:<名>` 或 read）

本目录现在**只放设备专属技能**（y700/TB322FC/elden 绑定）：

| 技能 | 说明 |
|---|---|
| `kernel-downstream-replay` | 下游内核树重放到新上游基线（7.2-elden → 7.3-rc7，payload/M1 实验线） |
| `vk-ledger-audit` | elden 的 vk 版本账目四列对账 |
| `y700-adsp-ssc-sensors-bringup` | 本设备 ADSP/SSC 传感器 bringup |

**已退役（2026-12-19，移出 `.pi/skills/` ⇒ 不再被技能加载/检索）**：

- `wifi-link-flap-triage` → `archive/2026-12-19-retired-skills/wifi-link-flap-triage/`
  （判据 = Q26 ✅ 已结 + Procedure 用已作废的 `reboot2 bootloader` + 硬写串号 `HA2EXB0E`；见该归档 README 与 `PITFALLS/sessions/15-*` §15.1）


**已上提全局 `~/.pi/agent/skills/`（通用知识，任何项目可见）**：

- `android/`：`qualcomm-edl-flashing`、`qualcomm-android-flashing`、`qbootctl-slot-management`、`gsi-device-adaptation`、`waydroid-image-bake`、`waydroid-sysfs-hal-bridge`
- `software-development/`：`upstream-kernel-style`、`upstream-pr-etiquette`、`upstream-mail-ustc`

迁移时已把它们引用的本仓相对路径改成绝对的 `~/y700-elden/...`（`scripts/mailctl.py`、`scripts/msg-style-check.py`、`reports/`、`patches-userland/`、`versions/` 等）。

> 历史报告、`PITFALLS/`、脚本注释里仍写 `.pi/skills/<名>/SKILL.md`，那是迁移前的写法，按上表到全局目录找同名技能即可；**不要按旧路径新建副本**（同名会触发 pi 技能冲突告警，本机优先、全局整份被跳）。
