# PLAN: 2026-12-04 第十一轮 — 音频自愈验收 + vk200 落账 + 「设备部署最新最全」检测门

需求原文（交接 brief）：
1. 【设备窗·父代理串行】重启并验收音频自愈（wait-alsa + alsa-selfheal）。
2. 【lane K】把 preserve-mask 补丁作为生产件 `vk200` 落账（出件、manifest、模块 delta、assert-kernel-sane）。
3. 【设备窗·父代理串行】刷 boot_b 并验功能。
4. 【lane G】新建 `scripts/check-device-deployed.py` + `scripts/doctor/46-device-deployed.py`。

## 0. 开工实测（父代理）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `e99134d9bc`，worktree clean | `git log --oneline -1` / `git status --porcelain` |
| 设备 | 在线 Linux，`7.3.6-debug-vk189-suspend-ga6726a2def8f`（生产 boot_b） | `scripts/device-ctl who` |
| 已有件 | `out/boot-elden-t82-preserve-mask-20261204.img`（85 848 064 B，sha `4947b447…`），`fastboot boot` 零写盘已 PASS（`archive/20261219-reports-old/t82-preserve-mask-device-20261204.md`） | `ls -l out/`、报告 §0 |
| vk 账 | 末行 = `vk199`；**无 vk200** | `tail -6 versions/vk-registry.tsv` |
| 资源 | build-slot 已占 12（他人 lane），可用 -j14 | `build-slot avail` |

**关键判据（父代理定）：lane K 不需要重编**——lane I 的件与树 HEAD `a6726a2def8f` + 单补丁逐字节对应，
UTS 与在机 `/lib/modules` 同名（零模块部署），已上机 PASS。lane K 的活 = **独立核验该件的出处链 + 落 vk200 账**
（重建会把 sha 变掉、多花 20 min，不产生新信息）。若核验发现出处链断（补丁不在树里 / 段哈希不符 / 模块集合不符），
才回退到「按 `scripts/build-kernel.sh` 重建」并如实记录。

## 1. lane 表

| lane | 角色 | 文件边界 | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| K | worker | `versions/vk-registry.tsv`、`versions/kernel-src-archive.tsv`、`versions/vk-kernel-identity.tsv`、`out/boot-elden-vk200.img`（符号链接或硬拷贝）、`out/boot-elden-vk200.manifest`、`archive/20261219-reports-old/vk200-preserve-mask-20261204.md`；**只读** `build/replay-20261129/pristine-7.3.6` | `bash .pi/plans/2026-12-04-第十一轮-派发/gate.sh --lane k` | — | 无（不重编） |
| G | worker | `scripts/check-device-deployed.py`、`scripts/doctor/46-device-deployed.py`、`scripts/check-doctor.sh`（只加 46 到 ALL + 头注一行）、`archive/20261219-reports-old/device-deployed-gate-20261204.md`、`TASKS/NEXT.md`（指针一行）、`scripts/README.md`（重生成） | `bash .pi/plans/2026-12-04-第十一轮-派发/gate.sh --lane g` | — | 无 |
| P（父代理） | 设备窗 | 设备 boot_b | 见 §3 | K | 设备串行锁 |

## 2. 不改动声明

- K **不**改内核树工作区（含 assume-unchanged 位）、**不**重建、**不**碰设备、**不**发信；不改 vk199 及更早行。
- G **不**碰设备（只写探针脚本 + `--selftest` 桩数据），不改 `check-doctor.sh` 的 FAST 档，不改既有 04–45 节。
- 两 lane 都不碰 `TASKS/README.md`（父代理收口时同步）。

## 3. 父代理本面（串行，设备）

1. `scripts/device-ctl who` 复核 → `echo b > /proc/sysrq-trigger` 重启 → 等 ssh。
2. 音频自愈判据：无人工干预下 `wpctl status` 同时有 `内置音频 Speaker playback`^1 与 `Internal analog microphone`
   （WCD939x AMIC1）；`journalctl --user -b` 有 `[wait-alsa] ready` 与（若触发）`[alsa-selfheal]`；card0 存在。
3. 刷 `out/boot-elden-vk200.img` 到 boot_b（`bash scripts/flash-b.sh … --reboot`，用户已批准写盘）。
4. 新核判据：`SMR mask … out of range` 计数 **0**、`--failed`=0、`card0-DSI-1 connected`、`phoc`=1、
   `device-regression --quick` 7P0F/3S、音频+传感器五项回归、`iommu group` 34。
5. 跑 lane G 的真机读（设备在线时），确认门判绿。

^1 名称以实际 `wpctl status` 输出为准，出现「Speaker」+「Microphone」两条硬件 PCM 即可。

## 4. 复核安排（规则 7）

| 产出 lane | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| K | 父代理（L0 四锚点）+ lane G worker 交叉读 manifest | 独立重跑 `gate.sh --lane k`、sha256sum、`mkbootimg.py read_image` 自拆 | 退出码 + 段哈希表 |
| G | 父代理独立重跑 `--selftest` 与真机读 | 同 gate | 退出码 + 真机 JSON |

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-04 | K | 采用「核验既有件 + 落账」而非重建 | 报告 §1 段哈希 + 树 HEAD 一致 |
