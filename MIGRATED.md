# MIGRATED — 通用 ARM Linux 组件分仓总表（2026-12-18）

基线：`y700-elden@05b145253f7a2d29ca3c67936ef5e9cd1417f770`（tag `pre-split-20261218`）。
原则：**未重写 y700 历史、未删旧文件、不 force push**；新仓使用独立历史，旧路径暂留观察期（建议 ≥2 周）。

| 新仓（USTC，public） | 新仓首 commit | 迁移基线 | 文件数（manifest） | 保留 commits | 保留面 | 验收日期 |
|---|---|---|---:|---:|---|---|
| [xqh/armlinux-atl](https://git.ustc.edu.cn/xqh/armlinux-atl) | 90c5393 | `05b1452` | 289 | 48 | ATL 补丁/探针/上游 MR 台账 | 2026-12-18 |
| [xqh/armlinux-phosh](https://git.ustc.edu.cn/xqh/armlinux-phosh) | a606c15 | `05b1452` | 414 | 190 | phoc/phosh/stevia/gmobile/pms/wayland-protocols/zh-ime 桌面通用面 | 2026-12-18 |
| [xqh/armlinux-ime](https://git.ustc.edu.cn/xqh/armlinux-ime) | ae11a31 | `05b1452` | 108 | 83 | zh-ime（fcitx5/Rime/OSK） | 2026-12-18 |
| [xqh/armlinux-droidloom](https://git.ustc.edu.cn/xqh/armlinux-droidloom) | 7ee73db | `05b1452` | 404 | 140 | droidloom/limbus/droid-juicer 与 debian 打包 | 2026-12-18 |
| [xqh/armlinux-waydroid](https://git.ustc.edu.cn/xqh/armlinux-waydroid) | 2b95f38 | `05b1452` | 104 | 57 | Waydroid 冷备与 mesa/音频辅助 | 2026-12-18 |
| [xqh/armlinux-gaming](https://git.ustc.edu.cn/xqh/armlinux-gaming) | 51e2d99 | `05b1452` | 192 | 44 | Limbus/AppSealing 反作弊研究 + Steam/Proton/x86 路线（另含平板 2026-12-18 落地件） | 2026-12-18 |

## 说明

- 各仓根目录均有 `TRAJECTORY.md`（发展轨迹概况：分阶段历程/关键决策/现状/证据指针，不搬运会话）。
- 红线 ratchet 已首次收紧并推送（atl 98→95、phosh 928→927、ime 447→441、droidloom 619→606、waydroid 187→185 行）；复核 PASS。

- 各仓已包含迁移 provenance（`MIGRATION.md`）、`README.md`、`LICENSE` 与 tag `migrated-from-y700-elden@05b1452`。
- 验收：manifest 文件集合与基线 blob 逐条一致（missing=0 / mismatched=0），新仓 `git fsck` 通过，工作树 clean。
- 旧内容仍在 y700-elden（观察期）；`reports/` 全量历史证据库仍以 y700 为准，新仓只带组件前缀报告。
- 未建：`armlinux-hw-support`（用户裁决不需要）；`armlinux-uefi`/`armlinux-gunyah`/`armlinux-mobian` 暂缓（见 `/home/xuqianhui/.pi/plans/y700-repo-split/`）。`armlinux-gaming` 已按 2026-12-18 用户要求拆出（Limbus + Steam/Proton）。
- 通用红线：5 仓均已加 ratchet（`python3 tools/redline-check.py` + `tools/redline-allowlist.tsv` 冻结 2026-12-18 基线），只许减不许增；存量清理后续逐步收紧（用户裁决先推后清，见 `LOCAL-CLONES.md`）。
- 备份：`~/backup/y700-elden-pre-split-20261218.bundle`（546M）+ `~/backup/y700-armlinux-6-tablet-20261218.tgz`（65M）。

## 旧路径指针

- `patches-userland/MOVED-TO-<repo>.md`
- `scripts/MOVED-TO-<repo>.md`
- `reports/MOVED-TO-<repo>.md`
- `packaging/debian/MOVED-TO-armlinux-droidloom.md`
