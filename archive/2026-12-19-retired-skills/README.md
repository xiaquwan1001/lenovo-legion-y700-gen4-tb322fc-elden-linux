# 2026-12-19 退役技能归档（1 项）

> 证据层 · 只增不改。权威登记条目在 `../../PITFALLS/sessions/15-过时废弃功能缺陷登记.md` §15.1。
> 技能目录从 `.pi/skills/` 移出 ⇒ pi 不再把它当项目技能加载（不自动注入，也不在任何技能索引检索面）；
> 索引同步改 `.pi/skills/README.md`。

| 旧路径 | 归档后 | 为什么退役（判据） |
|---|---|---|
| `.pi/skills/wifi-link-flap-triage/` | `archive/2026-12-19-retired-skills/wifi-link-flap-triage/` | 见下 §退役判据 |

## 退役判据（`wifi-link-flap-triage`）

1. **解决的题已结项**：技能面向 `TASKS/GAPS.md` §5 **Q26「WiFi 到可用 ~2 min」**（WiFi 慢/掉线/flapping 分诊）。
   `TASKS/GAPS.md:41` 记 **Q26 ✅ 已结**（原文已下沉 `TASKS/sessions/2026-12-15-§5已结Q行下沉.md`），
   `TASKS/GAPS.md:86` 记「WiFi 到可用 ✅ 已关闭（2026-10-10 用户确认正常）」。
2. **Procedure 第 5 步用已作废路径**：`reboot2 bootloader` 进 fastboot 的软路径口径已作废
   （PITFALLS #690/#701 曾经的「无钩子 ⇒ 软路径不存在」已被推翻；现行口径 = `.pi/AGENT-OPS.md` §2
   「`reboot2 bootloader` … 仍不使用」，唯一实现 = `scripts/lib-soft-bootloader.sh` 的 systemd 软路径）。
3. **固化的版本/环境前提已过时**：正文硬写设备串号 `HA2EXB0E`、`/sbin/reboot` 为 busybox 包装、
   `out/boot-elden-<candidate>.img` + `vk47clean-*` 命名；设备根 2026-10-26 起换 Debian/systemd，
   2026-12-19 已回到 phosh+mobian 重建线（`reports/incident-20261219-mobian-rootfs-mistake.md`）。
4. **零活引用**：全仓活跃面（`INDEX.md` / `TASKS/*` / `DEVICE` / `RESOURCES` / `PITFALLS/README.md` / `scripts/` / `versions/`）
   无 `wifi-link-flap-triage` 引用（唯一出现是 `.pi/skills/README.md` 的分区表），且 `reports/agent-degradation-audit-20261219.md` §3.1
   实测近 10 天 4 个项目技能 0 次 read。

## 保留的邻近资产（不归档）

- `PITFALLS/sessions/09-WiFiath12k装包.md`、`PITFALLS/sessions/52-WiFi候选榜塌成1项-连通态NM不复扫.md` 等 WiFi 经验条目
  **仍在 `PITFALLS/` 原位**（经验 SSOT，不一并搬）。
- 复原：`git mv archive/2026-12-19-retired-skills/wifi-link-flap-triage .pi/skills/`（反向补回 `.pi/skills/README.md` 行）。
