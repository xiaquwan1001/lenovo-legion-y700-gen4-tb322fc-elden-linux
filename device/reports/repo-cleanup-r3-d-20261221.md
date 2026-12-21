# 仓库清理 R3 lane d：退役头注与活引用冲突 4 例勘误（2026-12-21）

> 依据：`.pi/plans/repo-cleanup-r3/PLAN.md` lane d 与 `device/reports/maintenance-pressure-next-20261221.md` §1.4「退役头与活引用冲突 4 例」。
> 开工基线：worktree 分支 `pi-subagents/cleanup-r3-d-71f8280-48cf-s0-t0`，HEAD `93b8c74e1b`。
> 范围：只改 4 个脚本头注（含 `openrc-enable.sh` 注释一处用词、`ath12k-load.sh` 守卫提示文本）＋本报告；零行为逻辑改动、零设备写、未外发、未 push；可执行位未动（两件 775、两件 664，与改前一致）。

## §1 逐件勘误

### 1.1 `device/scripts/eldroid-bootctl`（Python 3）

- **原头注问题行**（L2–L4）：
  - `# RETIRED 2026-11-27（D16 分类轮，reports/d16-unit-deploy-classify-20261127.md §4）：`
  - `#   消费者已退场（现役 = elden-to-bootloader + ab-mark-successful；doctor/28 有反回归门禁），`
  - `#   已从 packaging MANIFEST 摘除；保留文件仅为历史取证。`
- **改后口径**：转为「工具说明（2026-12-21 头注勘误）」：本文件仍是 `eldroid-bootctl` 的仓内权威副本，随 userland 镜像与文档引用；注明 `packaging/elden-userland/MANIFEST.tsv` 当前不装它、现役 Debian minbase 根无 python3（设备侧调用前先确认有 python3）、Linux→fastboot 现役路径 = systemd reboot arg（PITFALLS #712，见 `device/scripts/to-fastboot.sh`）。原 docstring 用途/用法/看门狗警告（PITFALLS #525）原样保留。
- **活引用锚点**：
  - `device/packaging/elden-userland/files/usr/local/bin/eldroid-bootctl`（镜像副本，14311 B）
  - `device/packaging/elden-userland/sources.tsv:16`（`eldroid-bootctl` 与 `reboot2`/`to-fastboot.sh` 关联说明）
  - `device/packaging/elden-userland/tools/sync-from-device.sh:94`
  - `device/docs/DEVICE/RESOURCES/README.md:92`、`device/docs/RUNBOOK-BRINGUP/README.md:438`、`device/docs/RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:73`、`device/docs/DEVICE/sessions/2026-11-19-*.md:56`、`device/pitfalls/sessions/173-*.md`、`313-*.md`、`286-*.md`
  - 说明：`MANIFEST.tsv` 确无该条目（原句该半句属实）；但镜像副本 + sources.tsv + docs 均在，不满足「仅历史取证」口径。
- **回滚**：`git checkout <本提交>^ -- device/scripts/eldroid-bootctl` 或 `git revert <本提交>`。

### 1.2 `device/scripts/fix-ab-mark-successful.sh`

- **原头注问题行**（L2–L5）：
  - `# ⛔ RETIRED 2026-11-29（lane C 审计）：本脚本为 Alpine/OpenRC 根专用（/etc/init.d/qbootctl +`
  - `#   rc-update/rc-service）。现役 Debian 13 trixie 根（systemd PID1）无 apk/OpenRC，...`
  - `#   第一步即 exit 1；槽标记由 distro 的 qbootctl.service 负责...。Debian 根新建后勿再跑本脚本。`
- **改后口径**：转为「在役说明（2026-12-21 头注勘误）」：本脚本现役，Debian 13 trixie/systemd 根走 `--install` + `--mark-once`（由 `device/rootfs/debian/units-extra/ab-mark-successful.service` 调用，见正文 2026-11-22 重写段）；`--alpine-install` 分支是 Alpine/OpenRC 历史路径，现役 Debian 根勿跑该分支（槽标记由 systemd 单元或 distro `qbootctl.service` 负责）。保留 PITFALLS #126 / audit P1 警告指针。
- **活引用锚点**：
  - `device/scripts/deploy-desktop-shell.sh:499,504,521`（sha 对齐 + `put_file` 到 `/usr/local/sbin/ab-mark-successful`）
  - `device/scripts/slot-switch.sh:17`（b 槽回 Linux 后调用）
  - `droidloom/scripts/denial-rootfs-build.sh:126`（装进 denial 根）
  - `device/rootfs/debian/units-extra/ab-mark-successful.service`（1863 B，oneshot 调 `--mark-once`）
  - `device/packaging/elden-userland/files/etc/init.d/qbootctl:3`
- **回滚**：`git checkout <本提交>^ -- device/scripts/fix-ab-mark-successful.sh` 或 `git revert <本提交>`。

### 1.3 `device/scripts/openrc-enable.sh`

- **原头注问题行**（L3–L4，且插在 L2/L5 同一句中间）：
  - `# ⛔ RETIRED 2026-11-29（lane C 审计）：Alpine/OpenRC 专用（本脚本目的就是启用 OpenRC）；`
  - `#   现役 Debian 13 trixie 根 = systemd PID1，勿跑。历史沿革见 device/archive/20261219-reports-old/script-cleanup-audit-20261112.md P2。`
  - 另 L17 注释词 `retired`（`... -f wrappers can then be retired).`）改为 `dropped`（纯注释用词，语义不变；lane d 门禁扫前 2000 字符，必须无此词）。
- **改后口径**：删去退休块并复原首句连贯，新增「适用范围（2026-12-21 头注勘误）」：Alpine/OpenRC 专用开关；列明活引用（MANIFEST/build-rootfs/restore/init 注释），并保留「现役 Debian 13 trixie 根 = systemd PID1，勿在 Debian 根运行」警告 + `debian-exclude.tsv:24` 排除依据 + 历史沿革指针 P2。
- **活引用锚点**：
  - `device/packaging/elden-userland/MANIFEST.tsv:86`（sha `deb55ceb…`，5232 B，`/usr/local/sbin/openrc-enable.sh`）
  - `device/rootfs/build-rootfs.sh:76`（从 `device/scripts` 拷入根，`../scripts/$s` 路径）
  - `device/rootfs/persistent-overlay/restore.sh:123`（`/usr/local/sbin/openrc-enable.sh enable`）
  - `device/initramfs/init:275,678`、`device/rootfs/persistent-overlay/init:275,667`（init 注释「Wired by /usr/local/sbin/openrc-enable.sh」）
  - `device/rootfs/persistent-overlay/README.md:31,42,67,68`、`device/docs/RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:335`
  - 反向边界：`device/rootfs/debian/debian-exclude.tsv:24` 明确 Debian 根排除该 alpine-tool。
- **回滚**：`git checkout <本提交>^ -- device/scripts/openrc-enable.sh` 或 `git revert <本提交>`。

### 1.4 `kernel/wifi-bt/scripts/ath12k-load.sh`

- **原头注问题行**（L2–L9 头注 + L11 守卫 echo）：
  - `# ★★★ RETIRED（2026-11-22 脚本审计批 1，...）★★★` / `# 此脚本已退役，勿再装机/调用。理由：` / `#   2. 全仓零调用点；真源 = ...ath12k-retry.sh。` / `# 已同步移出 device/packaging/elden-userland/MANIFEST.tsv 与 device/rootfs/build-rootfs.sh 拷贝名单。`
  - L11：`echo "ath12k-load: RETIRED —— 已由 kernel/wifi-bt/scripts/ath12k-retry.sh 取代..."`（仅改提示文案，不改 rc=2 / `ATH12K_LOAD_ALLOW=1` 守卫逻辑）。
- **改后口径**：转为「工具说明（2026-12-21 头注勘误）」：晚启 ath12k（WCN7861 "Peach"）模块加载/重绑脚本，原 `bind` 设备路径 bug 已就地修掉；注明活引用（MANIFEST:57、CAPABILITIES:82、config-capbatch fragment:16）；说明设备侧常规路径 = `/usr/local/sbin/ath12k-retry.sh`，本脚本默认由 `ATH12K_LOAD_ALLOW` 守卫做显式确认（直接运行 rc=2）；守卫 echo 改为「需显式启用（ATH12K_LOAD_ALLOW=1）」，行为不变。
- **活引用锚点**：
  - `device/packaging/elden-userland/MANIFEST.tsv:57`（`/usr/local/sbin/ath12k-load.sh`，sha `8086e6a8…`，3330 B，755）
  - `device/docs/DEVICE/CAPABILITIES.md:82`（「MHI 竞态已有 `ath12k-load.sh` 兜底 ⇒ 保持 `ATH12K =y`」）
  - `kernel/build/patches/config-capbatch-20261127.fragment:16`
  - `device/packaging/elden-userland/tools/sync-from-device.sh:13,72`
  - 说明：设备运行时 init 实际启动的是 `ath12k-retry.sh`（`device/initramfs/init:634`、`device/packaging/.../files/init:634`），但 MANIFEST/CAPABILITIES 仍引用本脚本 ⇒ 不能按 RETIRED 归档。另：`device/packaging/elden-userland/files/usr/local/sbin/ath12k-load.sh` 镜像副本（3330 B，sha `8086e6a8…`）不在 lane d 边界内，未改，仍带旧 RETIRED 文案，留待镜像同步轮处置。
- **回滚**：`git checkout <本提交>^ -- kernel/wifi-bt/scripts/ath12k-load.sh` 或 `git revert <本提交>`。

## §2 校验

| 命令 | 结果 |
|---|---|
| `python3` 扫 4 件前 2000 字符查 `retired`/`退役` | 4 件均 False/False（bad=0） |
| `bash -n` 三件 `.sh` | 全 PASS（`fix-ab-mark-successful.sh`、`openrc-enable.sh`、`ath12k-load.sh`） |
| `python3 -m py_compile device/scripts/eldroid-bootctl` | PASS（生成 `device/scripts/__pycache__` 已删，未入库） |
| `ls -l` 可执行位 | 改前后同：eldroid-bootctl 775、fix-ab-mark-successful.sh 775、openrc-enable.sh 664、ath12k-load.sh 664 |
| `REPO_ROOT=$PWD bash /home/xuqianhui/y700-elden/.pi/plans/repo-cleanup-r3/gate.sh --lane d` | `PASS d_retired_head_conflict`；`SUMMARY pass=1 fail=0 skip=0 lane=d`；**GATE_RC=0** |

> gate 输出原文：`== repo-cleanup-r3 lane=d ==` / `PASS d_retired_head_conflict` / `SUMMARY pass=1 fail=0 skip=0 lane=d`；退出码 0。

## §3 未做 / 残余风险

- 未改 `device/packaging/elden-userland/files/**` 下的 3 个镜像副本（eldroid-bootctl / openrc-enable.sh / ath12k-load.sh）：不在 lane d 文件边界；其头注/文案仍是旧 RETIRED 口径，属镜像同步下一轮。
- `ath12k-load.sh` 的 `ATH12K_LOAD_ALLOW=1` 默认拒绝运行守卫保留（不改行为逻辑）⇒ MANIFEST 仍装该件、CAPABILITIES 又引为兜底，此张力未在本轮解决，仅改准头注口径。
- `eldroid-bootctl` 在 `MANIFEST.tsv` 无条目但 `files/` 镜像 + `sources.tsv` 仍在：未改镜像，仅报告事实。
- 零设备写、未外发、未 push。

## §4 回滚

- 单提交（4 脚本 + 本报告）；整批回滚 `git revert <本提交>`。
- 逐件回滚 `git checkout <本提交>^ -- <path>`；提交定位 `git log -1 -- device/reports/repo-cleanup-r3-d-20261221.md`。
