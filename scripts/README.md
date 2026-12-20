<!-- 结构指纹 fp=2c209dee3f307ef7（--check 只比这个；引用计数不进指纹、随生成刷新） -->
<!-- 本文件由 scripts/gen-scripts-index.py 生成；不要手改。
     重新生成：python3 scripts/gen-scripts-index.py
     过期检查：python3 scripts/gen-scripts-index.py --check   (rc=1 = 需要重新生成) -->

# scripts/ 索引

`scripts/` 是「命名即接口」的命令层：**没有统一 dispatch**，每个任务一个脚本。本索引给地图，不是规范。设计与统计口径见 `archive/20261219-reports-old/scripts-index-20261120.md`（arch-audit P1#3）。

- 入口总数：**631**（`scripts/*.sh|*.py` 或带 shebang 的可执行文本 + 一层子目录 `scripts/{doctor,bisect,audio-tplg,audio-ucm,wd-audio-test}/*`）
- 分组：门禁 201 / 设备操作 142 / 造件 96 / 取证 77 / 一次性 5 / 公共库 8 / 其它 102
- 引用数为 0 的孤立件：**0**（判定口径见下）

## 判据（怎么读这张表）

- **引用数** = 仓库受版本控制文本文件里提到该 basename 的**行**数（`脚本↔脚本` + `文档↔脚本`，已扣除脚本自身）。**0 = 没有任何脚本/文档提到它** ⇒ 可疑孤立件（可能是过期一次性工具，也可能是人手跑的入口）。
- **门禁类**：名字或头注释命中 `check-/verify/preflight/assert/sanity`；聚合门禁 = `scripts/check-doctor.sh`（FAIL=0 才收尾）。
- **一次性**：只认**自报**（首个注释行写「一次性脚本/工具/任务」或 one-shot/退役/已过期）或**文件名带日期**（`-YYYYMMDD.py` 这类单次产物）；误判率低于按内容猜。
- **其它**：五类都不贴的主机侧杂项（会话检索 `sess.sh`/`recent-sessions.sh`、并发 `lane.sh`、邮件 `mail-*`、镜像/分区解析小工具 `partlun.py`/`dump-verdict.py` 等）。「其它」多不等于脚本乱，只说明它不属于设备/造件/取证链。
- **公共库**：`lib-*.sh`，只被 `source`，不单独执行。
- 分组靠名字/头注释正则（`gen-scripts-index.py` 的 `GROUPS`），错组就改那条正则，别手改本文件。
- **同名入口**（basename 撞车 ⇒ 引用数是这几条的合计，偏高；别据此判「活」）：
  - `build.sh`：`scripts/audio-tplg/build.sh`、`scripts/wd-audio-test/build.sh`
  - `detect-memory-corruption.py`：`scripts/detect-memory-corruption.py`、`scripts/forensics/detect-memory-corruption.py`
  - `host-mem-build-stress.sh`：`scripts/host-mem-build-stress.sh`、`scripts/stress/host-mem-build-stress.sh`
  - `verify-tree-integrity.py`：`scripts/forensics/verify-tree-integrity.py`、`scripts/verify-tree-integrity.py`

> 本文件由生成器重写，**手改会被下一次生成覆盖**；要改内容就改被索引脚本的头注释，要改分组就改 `gen-scripts-index.py` 的 `GROUPS`。

## 门禁（201）

| 入口 | 用途 | 引用 |
|---|---|---|
| `scripts/doctor/04-retired.sh` | §4 已退场入口不得复辟（2026-10-04 清理）。 | 21 |
| `scripts/doctor/05-vk.sh` | §5 vk 版本账 + §5d 内核身份表（同一次全量扫描产出两节）。 | 29 |
| `scripts/doctor/05e-manifest.sh` | §5e manifest 完整性（构建产物身份可对账）。 | 9 |
| `scripts/doctor/05f-abi.sh` | §5f ABI 敏感项一致性（内核 ↔ 模块树）。 | 13 |
| `scripts/doctor/06-hygiene.sh` | §6 静态卫生（防造轮回退）：设备锁单一真源 + bashism + 死脚本。 | 19 |
| `scripts/doctor/09-sessions.sh` | §9 SESSIONS/ 快照一致性（委托 scripts/check-sessions.sh）。 | 12 |
| `scripts/doctor/10-history.sh` | §10 HISTORY 对账（<0.1 s）。 | 13 |
| `scripts/doctor/11-hooks.sh` | §11 提交钩子生效性（hooksPath 必须指向 .githooks）。 | 12 |
| `scripts/doctor/12-modular.sh` | §12 驱动模块化门禁（锚点不回退 / olddefconfig 幂等 / tristate 自洽）。 | 10 |
| `scripts/doctor/13-assets.sh` | §13 文档引用的资产路径存在性（委托 scripts/check-doc-assets.sh）。 | 14 |
| `scripts/doctor/14-layout.sh` | §14 顶层布局注册表（委托 scripts/check-layout.sh）。 | 12 |
| `scripts/doctor/15-timeline.sh` | §15 时间序健康：INDEX.md §0「现在一页」是否存在且没落后于最新会话证据。 | 29 |
| `scripts/doctor/17-shell-hygiene.sh` | §17 设备命令静态卫生（委托 scripts/check-shell-hygiene.py）。 | 19 |
| `scripts/doctor/18-flashpkg-geometry.sh` | §18 线刷包几何自检（委托 scripts/rawprogram-preflight.py） | 10 |
| `scripts/doctor/19-slotattr-selftest.sh` | §19 槽位属性工具自检（委托 slot-attr.py --selftest） | 10 |
| `scripts/doctor/20-rootfs-image.sh` | §20 磁盘根镜像「起得来 / 登得入」写前门（委托 scripts/rootfs-image-check.py） | 11 |
| `scripts/doctor/21-write-precheck.sh` | §21 写前预检两道门（委托 scripts/gpt-preflight.py / dump-verdict.py） | 13 |
| `scripts/doctor/22-desktop-chain.py` | check-doctor §22：「零到桌面」链路的静态一致性门。 | 36 |
| `scripts/doctor/23-out-manifest.sh` | §23 out/ 造件「报告↔镜像」账本门（委托 scripts/out-manifest-check.py）。 | 13 |
| `scripts/doctor/24-scripts-index.sh` | §24 scripts/README.md 索引新鲜度门（委托 scripts/gen-scripts-index.py --check）。 | 21 |
| `scripts/doctor/25-out-status.sh` | §25 out/ 造件生命周期账本门（委托 scripts/out-status.py --check）。 | 17 |
| `scripts/doctor/26-vbmeta-b-chain.sh` | §26 b 槽自签 AVB 链一致性门（委托 scripts/build-vbmeta-b.sh --check）。 | 10 |
| `scripts/doctor/27-bootimg-cmdline.sh` | §27 boot/vendor_boot cmdline 改写器自检门（委托脚本自带 --selftest）。 | 11 |
| `scripts/doctor/28-soft-bl-selftest.sh` | §28 Linux→bootloader 软路径门（lib-soft-bootloader 自检 + 反作弊 + 反回归） | 11 |
| `scripts/doctor/29-out-candidate-sha.sh` | §29 上机候选件 sha 账目门（委托 scripts/out-candidate-sha.py --check） | 9 |
| `scripts/doctor/30-tasks-routing.py` | TASKS 台账「章节路由」门（2026-11-26 拆分后新增） | 19 |
| `scripts/doctor/31-reports-index.sh` | §31 reports/README.md 新鲜度门（委托 scripts/reports-index.py --check）。 | 17 |
| `scripts/doctor/32-userland-mirror.sh` | 用户态镜像一致性门 + packaging verify.sh --offline 接线 | 16 |
| `scripts/doctor/33-reports-orphan.sh` | §33 reports/ 孤儿真值门（委托 scripts/reports-orphan-check.py --check）。 | 19 |
| `scripts/doctor/34-apk-install.sh` | §34 `tools/apk-install/apk_install.py` 自测门（T51 apk 基础设施的回归保护）。 | 10 |
| `scripts/doctor/35-sysroot-lock.sh` | §35 sysroot lock 一致门（T47：pkgs ↔ lock ↔ sysroot 三方对账）。 | 16 |
| `scripts/doctor/36-firmware-manifest.sh` | §36 设备固件台账双向门（P3 固件清单化 lane，2026-11-29）。 | 10 |
| `scripts/doctor/37-board-dts-pure-upstream.sh` | §37 纯上游 schema 下的板级 DTS 诊断数门（T82 第一件）。 | 18 |
| `scripts/doctor/38-repo-boundaries.sh` | §38 repo 边界账门（versions/repo-boundaries.tsv ↔ 磁盘）。 | 12 |
| `scripts/doctor/39-mail-subscriptions.sh` | §39 邮件列表订阅台账门（PITFALLS #815 的机制化）。 | 13 |
| `scripts/doctor/40-style-calibration.sh` | §40 上游风格校准门（reviewer 批评 → 本地规则，2026-12-01 新要求之一）。 | 12 |
| `scripts/doctor/41-session-archive.sh` | §41 旧会话归档索引一致门（ARCHIVE-INDEX.tsv ↔ 磁盘）。 | 14 |
| `scripts/doctor/42-send-preflight.sh` | §42 投递前组合预检门（send-preflight.sh 的接线与拒发能力）。 | 20 |
| `scripts/doctor/43-desktop-baseline.py` | check-doctor §43：forky 桌面栈基线不变量门（T88/T89 固化成机器判据）。 | 53 |
| `scripts/doctor/44-payload-kconfig.py` | check-doctor §44：payload 拷进树的 `.c` 必须有人编译它（T101 固化成机器判据）。 | 11 |
| `scripts/doctor/45-user-display-leak.py` | check-doctor §45：本项目工具链的 GUI 客户端不得连在用户图形会话上。 | 30 |
| `scripts/doctor/46-device-deployed.py` | check-doctor §46：设备部署门（设备上跑的必须是**进度最新且功能最全**的那一版）。 | 17 |
| `scripts/doctor/47-single-dm.py` | check-doctor §47：只能有一个 display manager，且必须是 greetd。 | 6 |
| `scripts/doctor/48-cell-overrides.sh` | check-doctor §48：droidloom 升级路径必须合并 `cell.json` 的覆盖项。 | 7 |
| `scripts/doctor/49-serial-evidence.sh` | check-doctor §49：设备串口取证通道必须「活着 + 新鲜 + 真跨过一次启动」。 | 15 |
| `scripts/doctor/50-pending-ledger.sh` | §50 待批台账门（`.pi/pending/ledger.jsonl` 是常驻真值，不是当轮报告）。 | 10 |
| `scripts/doctor/51-close-txn.sh` | §51 收尾事务门（`scripts/close-txn.sh` 是收尾的唯一命令版，每条会话都跑）。 | 9 |
| `scripts/doctor/52-host-queue.sh` | §52 只读巡检队列门（`elden-host-queue.timer` 每 15 min 无人值守跑）。 | 8 |
| `scripts/doctor/53-device-job.sh` | §53 设备窗事务门（`AGENTS.md` §2「设备窗 = 一笔事务」的机器面）。 | 8 |
| `scripts/doctor/54-build-slot.sh` | §54 构建资源槽自取自放门（`AGENTS.md`「构建抢槽位」是硬规则，泄漏连累所有 lane）。 | 8 |
| `scripts/doctor/55-lane-scope.sh` | §55 lane 写者边界门（versions/lane-scope.tsv ↔ 工作区真实改动）。 | 11 |
| `scripts/doctor/56-plans-hygiene.sh` | §56 计划目录结构与门禁在位（`.pi/plans/<slug>/`）。 | 15 |
| `scripts/doctor/57-comm-monitor.sh` | §57 通信巡检工具自身不腐（`scripts/comm-monitor.py` + `versions/lore-watch.tsv`）。 | 8 |
| `scripts/doctor/58-doc-sink.sh` | §58 文档下沉「多重集回找」门（真值件 `scripts/doc-sink-verify.py`）。 | 9 |
| `scripts/doctor/59-mail-ledger.sh` | §59 台账阈值表门（versions/mail-ledger-thresholds.tsv ↔ scripts/mail-ledger-check.py）。 | 10 |
| `scripts/doctor/60-no-send-claim.sh` | §60 「自称零外发 ⇒ 正文不得有实发痕迹」门（judge = scripts/no-send-claim-check.py）。 | 10 |
| `scripts/doctor/61-firmware-swap.sh` | §61 A 类固件换装/回滚门（scripts/firmware-swap-a-class.sh）。 | 6 |
| `scripts/doctor/62-tree-lease.sh` | §62 内核树地契门（`/tmp` 新树 / 过期 lease / 未登记 worktree，三判据只 WARN）。 | 32 |
| `scripts/doctor/63-local-ledger.sh` | §63 内核本地件台账门（A 档新增文件覆盖 / M 档改动覆盖 / 台账自检）。 | 10 |
| `scripts/doctor/64-human-ledger.sh` | §64 「人工待办」多入口一致性门（A 格式 / B 归档律 / C 跨入口）。 | 7 |
| `scripts/doctor/65-sessions-window.sh` | §65 会话轨迹保留窗口（`.pi/sessions/` 不得有超过 N 天未归档的件）。 | 9 |
| `scripts/doctor/66-promise-check.sh` | §66 外发「口头支票」台账门（versions/promise-ledger.tsv ↔ scripts/promise-check.py）。 | 14 |
| `scripts/doctor/_lib.sh` | shellcheck shell=bash | 71 |
| `scripts/doctor/ab-bench.sh` | bench.sh — check-doctor 新旧 A/B（2026-11-05 脚本审计的验收装置） | 12 |
| `scripts/android-apk-pkgname.py` | 从 apk 里读 package 名（纯主机侧，无 aapt/jadx 依赖）。 | 5 |
| `scripts/android-ksu-avb-build.py` | 造 KernelSU(LKM) 修补的 init_boot + 与之自洽的 vbmeta_a。 | 14 |
| `scripts/android-launcher-db-check.py` | 校验「桌面默认布局里不再引用已删包」。 | 6 |
| `scripts/android-linux-coexist-check.py` | 安卓/Linux「共存分区契约」核对（纯主机侧，只读 GPT 主表 dump）。 | 32 |
| `scripts/android-slim-v3-build.sh` | RETIRED 2026-11-27：v3 super 已写入并 EDL 读回校验通过（一次性构建器），配方与判据在 archive/20261219-reports-old/android-slim-v3-20261119.md；替代/复核：该报告 §7/§8；可复核：archive/20261219-reports-old/disk-audit-20261126.md | 22 |
| `scripts/send/approval.sh` | send-approval.sh —— 发信前「用户显式二次核对」的申请/批准台账（2026-12-01 用户要求）。 | 11 |
| `scripts/assert-kernel-sane.sh` | 打包前的「内核身份 / 存活」硬门（pack-time gate）。 | 54 |
| `scripts/atl-audio-probe.sh` | T105 能力面 #5：把 ATL「音频出声」变成机判（2026-12-05，第二十三轮 lane c） | 53 |
| `scripts/atl-run.sh` | T105 P1：单个 APK 在 ATL 上的「到哪一阶段」夹具（2026-12-04，lane C） | 152 |
| `scripts/atl-webview-js.sh` | ATL WebView JavaScript 接口判据（第 110 轮 lane C） | 43 |
| `scripts/baseline-cleanup-check.py` | 抬基线清件判据（S3 的「一条命令」）。 | 16 |
| `scripts/bot-review-check.py` | (无头注释) | 257 |
| `scripts/guard/build-sanity.sh` | 构建前后 mandatory 健康门（内核/任意 git 树）。 | 14 |
| `scripts/cam-load-verify.sh` | 在设备上当 root 跑：加载相机模块栈并做前后对拍（Q24 口径：加载后不要燄屏）。 | 11 |
| `scripts/camera-frame-gate.sh` | 相机出图判据门（第七十六轮 lane C，2026-12-11） | 16 |
| `scripts/capability-audit.sh` | 设备能力集合的**只读**现查（DEVICE/CAPABILITIES.md 的复现入口） | 11 |
| `scripts/check-abi-config.sh` | 内核 .config 的 ABI 敏感项门禁（build/pack-time gate）。 | 39 |
| `scripts/check-device-deployed.py` | 「设备部署 = 进度最新且功能最全」自动检测门（纯主机侧 + 一次只读 ssh）。 | 10 |
| `scripts/check-doc-assets.sh` | 文档里用反引号写出的资产路径必须真实存在。 | 119 |
| `scripts/check-doctor.sh` | elden 项目医生 — 机器账自检（只读，不改任何文件） | 683 |
| `scripts/check-ime-candidates.sh` | 中文候选条自检（OSK pipe completer 离线基测，只读设备） | 8 |
| `scripts/check-init.sh` | init 单一真源 / 可运行性自检（主机侧，只读） | 14 |
| `scripts/check-layout.sh` | 顶层布局注册表门（versions/layout.tsv ↔ 磁盘 ↔ INDEX.md） | 41 |
| `scripts/check-modular-config.sh` | 模块化 config 门禁（第二层，2026-10-26） | 39 |
| `scripts/check-phosh-fork-syntax.sh` | 用 chroot 里既有 phosh 构建的 compile_commands 给宿主 gcc 做 -fsyntax-only | 14 |
| `scripts/check-progress-counts.sh` | 从 TASKS/README.md §1/§2 的行内状态标记现算完成度 | 97 |
| `scripts/check-project-memory.sh` | 校验「项目记忆就在仓库里」这条链路没断 | 6 |
| `scripts/check-series-selfcontained.sh` | 补丁系列自足性门禁（派工单 M3-v5 2026-10-31） | 44 |
| `scripts/check-sessions.sh` | 独立校验 SESSIONS/（不依赖 gen-sessions.py 的实现细节） | 29 |
| `scripts/check-shell-hygiene.py` | 设备命令静态卫生门（2026-11-18，来自四板块脚本审查） | 38 |
| `scripts/check-split-kbd-geometry.py` | 横屏分栏软键盘的静态几何门（A1–A6，判据表 = .pi/plans/2026-12-13-横屏分栏键盘草案.md §8）。 | 30 |
| `scripts/check-userland-mirror.sh` | 用户态镜像一致性门（arch-audit-20261127 A9/A10） | 33 |
| `scripts/close-txn-selftest.sh` | scripts/close-txn.sh 的离线自检（绝不连设备、绝不碰真 git 远端） | 8 |
| `scripts/close-txn.sh` | 「收尾」事务：把收尾五项串成一条可回放、可续跑、三态退出码的事务 | 37 |
| `scripts/d23-kdump-run.sh` | D23 崩溃取证通道：kdump 可行性实测的一条链（主机侧驱动，默认 --dry-run） | 27 |
| `scripts/denial-droidloom-install.sh` | 把 droidloom 67 首次装进 Denial Mobile（Debian trixie aarch64）根 | 14 |
| `scripts/denial-sensors-verify.sh` | read-only acceptance for the Denial Mobile SSC sensor stack. | 12 |
| `scripts/deploy-bt-suspend-guard.sh` | 把 BT suspend 保护钩子部署到设备并验证。 | 10 |
| `scripts/deploy-haptic-sound.sh` | 部署/自检「aw86927 震动 + 按键音」两件本地补件。 | 12 |
| `scripts/deploy-tablet-devenv.sh` | 平板开发环境（12-08/12-11 那一套）的**幂等收敛入口** | 17 |
| `scripts/device-ctl` | 平板（TB322FC/elden）宿主机侧统一控制 CLI | 1286 |
| `scripts/device-ctl-selftest.sh` | device-ctl 的离线自检入口（不碰设备；check-doctor / 提交前跑） | 14 |
| `scripts/device-regression-selftest.sh` | scripts/device-regression.sh 的离线自检（绝不连设备） | 5 |
| `scripts/device-regression.sh` | 把已落地的机器判据接成**一条命令**的设备回归入口 | 118 |
| `scripts/doc-sink-verify.py` | 文档下沉「多重集回找」的唯一真值件。 | 26 |
| `scripts/doctor-warn-register.py` | check-doctor 的 **WARN 登记台账**处理器（2026-12-12 立）。 | 9 |
| `scripts/driver-snapshot-diff.sh` | 比对两次 driver-snapshot.sh 的输出，按「变了什么」排序输出。 | 10 |
| `scripts/droidloom-57-upgrade.sh` | droidloom 55→57 整包升级（宿主件 + runtime + images + package.json） | 6 |
| `scripts/droidloom-58-upgrade.sh` | droidloom 55→58 整包升级（宿主件 + runtime + images + package.json） | 29 |
| `scripts/droidloom-59-upgrade.sh` | droidloom 55→59 整包升级（宿主件 + runtime + images + package.json） | 20 |
| `scripts/droidloom-61-upgrade.sh` | droidloom 55→61 整包升级（宿主件 + runtime + images + package.json） | 48 |
| `scripts/droidloom-64-upgrade.sh` | droidloom 61→64 整包升级（宿主件 + runtime + images + package.json） | 25 |
| `scripts/droidloom-66-upgrade.sh` | droidloom 64→66 整包升级（宿主件 + runtime + images + package.json） | 7 |
| `scripts/droidloom-67-upgrade.sh` | droidloom 66→67 整包升级（宿主件 + runtime + images + package.json） | 8 |
| `scripts/droidloom-cell-net.sh` | droidloom cell「出网」保持件（主机侧出件；设备上跑一次 apply，unit 负责跨重启） | 117 |
| `scripts/droidloom-rb-fetch.py` | 用 rayburst/aria2 引擎的 JSON-RPC 下载并校验 sha256（替代手拼 curl/aria2c）。 | 3 |
| `scripts/droidloom-rotation-check.sh` | 「宿主旋转后 Android 是否被非等比拉伸 / 是否留旧方向窗口」的判据脚本 | 15 |
| `scripts/dump-verdict.py` | 「这次 dump 失败了吗？还是分区真的不存在？」的唯一判据。 | 21 |
| `scripts/env-build-slot-selftest.sh` | scripts/env-build.sh 的 kbuild() 资源槽集成自检（不真编译） | 7 |
| `scripts/firmware-audit.sh` | 设备 /lib/firmware 手工注入件台账双向闸（P3 固件清单化 lane，2026-11-29）。 | 31 |
| `scripts/gate-board-dts-pure-upstream.sh` | 纯上游 schema 下的板级 DTS 诊断数门（T82 第一件，2026-12-01） | 68 |
| `scripts/gate-matrix.py` | 仓库门禁分级验收矩阵（2026-12-01 工单 B）。 | 20 |
| `scripts/gate-upstream-dtbs.sh` | 上游补丁系列的 DTS 机械门（缺口 N6，2026-12-01） | 67 |
| `scripts/gate-upstream-series.py` | 主线 Linux 上游化验收门禁（L/G 可机械检查项） | 30 |
| `scripts/send/gate.sh` | scripts/send/gate.sh — 邮件投递唯一入口（TASKS/UPSTREAM.md §7；契约 = .pi/plans/2026-12-12-send-gate-unify/PLAN.md §1）。 | 775 |
| `scripts/gen-scripts-index.py` | 生成 scripts/ 索引（scripts/README.md + 机读 TSV），可重跑、可挂门。 | 127 |
| `scripts/gesture-apk-flows-fs-cases.sh` | fullscreen_state 的判定夹具（唯一一份真值表） | 8 |
| `scripts/gesture-apk-flows-selftest.sh` | scripts/gesture-apk-flows.sh 的离线自检（绝不连设备） | 8 |
| `scripts/gpt-audit-tb322fc.py` | 把设备 GPT 主表 dump（EDL 只读得到）与官方 259 包逐字节对账。 | 22 |
| `scripts/gpt-preflight.py` | 写盘前的 GPT「快照复验」（纯主机、无 USB、不碰设备）。 | 29 |
| `scripts/hide-android-partitions-selftest.sh` | 离线自测（全部在 /tmp 沙盒里跑，不碰 /etc、不碰设备） | 8 |
| `scripts/host-net-proxy.sh` | 把主机的本地代理暴露给设备（USB-NCM 侧），幂等 | 37 |
| `scripts/human-ledger-check.py` | 「人工待办」多入口一致性门（判据本体，2026-12-12 r90）。 | 12 |
| `scripts/ime-candidates-check.sh` | 中文候选窗「可出候选」判据的只读体检（2026-11-15 立） | 34 |
| `scripts/kbuild-sanity.sh` | build-sanity.sh — 构建前后 mandatory 健康门（内核/任意 git 树）。 | 37 |
| `scripts/kernel-local-ledger.py` | `versions/kernel-local-ledger.tsv` 的机检。 | 19 |
| `scripts/lane-scope-check.py` | lane 写者边界的唯一判据（真值表 = versions/lane-scope.tsv）。 | 16 |
| `scripts/lib-dump-verdict.sh` | EDL/`dd` dump 的**三值判定**（present / absent / error）单一真源。 | 7 |
| `scripts/lib-gate-report.sh` | 报告契约（跨轮共用）：字节下限 + N 组必备 pattern（grep -E，可用 \| 交替）。 | 11 |
| `scripts/mail-draft-check.py` | 投递前静态核对 `send-mail-ustc.py` 草稿（离线，零网络）。 | 41 |
| `scripts/mail-ledger-check.py` | 通信台账阈值表的唯一判据（真值表 = versions/mail-ledger-thresholds.tsv）。 | 10 |
| `scripts/mail-rcpt-check.py` | 发信前逐收件人做 SMTP RCPT 预检（空发件人 + 不投数据）。 | 65 |
| `scripts/mail-sub-check.py` | 内核子系统邮件列表的**订阅状态机判**（PITFALLS #815 的机制化）。 | 358 |
| `scripts/make-kdump-initrd.sh` | 生成「崩溃内核」用的最小 capture initrd（T134 ②，kdump） | 7 |
| `scripts/mobian-daily-baseline.sh` | 把 Debian/Mobian 目标根补齐到「日用可用」（幂等；主机侧驱动） | 44 |
| `scripts/msg-style-check.py` | 内核补丁 commit message 风格门（2026-12-03，判据 = Konrad Dybcio 原话， | 1485 |
| `scripts/no-send-claim-check.py` | 「自称零外发 ⇒ 正文不得有实发痕迹」的唯一判据。 | 12 |
| `scripts/osk-flows-selftest.sh` | scripts/osk-flows.sh 的离线自检（**绝不连设备**） | 7 |
| `scripts/osk-flows.sh` | 把 phosh/Stevia 侧四件「真人手指」验收改成**机器判据**（T55 / T49 / T58 / T28） | 37 |
| `scripts/out-archive.py` | out/*.img 归档器 —— out/ 只留在用件与取证件，历史镜像 mv 到 backup/out-history-<date>/。 | 72 |
| `scripts/out-manifest-check.py` | out/ 造件「报告↔镜像」账本门（2026-11-20，arch-audit P0#2） | 19 |
| `scripts/patch-claim-check.sh` | 修前向门禁：补丁 commit message 里的论断必须能在 pristine 上游树里找到。 | 1252 |
| `scripts/pending-queue.py` | 「待人工 / 待外发 / 待设备」台账的求值器（只读，绝不外发任何东西）。 | 38 |
| `scripts/send/preflight.sh` | send-preflight.sh — 投递前组合预检（恢复条件②，TASKS/UPSTREAM.md §7）。 | 92 |
| `scripts/preinstall-soname-check.sh` | 上机**前**查一个交叉编件的动态库依赖能不能在设备上解析（PITFALLS #823） | 21 |
| `scripts/promise-check.py` | 外发「口头支票」台账判据（真值 = versions/promise-ledger.tsv；doctor §66）。 | 20 |
| `scripts/qemu-kdump-initrd-rehearse.sh` | 崩溃内核 initrd 的「挂根 + 写 marker」空跑（QEMU + 真 ext4 盘） | 4 |
| `scripts/rawprogram-preflight.py` | 线刷包 rawprogram XML 的**写前**几何预检（纯主机、无 USB）。 | 25 |
| `scripts/read-mail-outlook.sh` | Outlook 通道只读快照（himalaya envelope list，不改已读态） | 22 |
| `scripts/replay-stable-merge-gate.py` | 重放序列叠到新 stable 基点后的**双向保留**门。 | 9 |
| `scripts/repo-boundary-check.py` | 校验 versions/repo-boundaries.tsv 的路径/HEAD/kind 一致性。 | 23 |
| `scripts/reports-orphan-check.py` | `reports/*.md` 是否被「角度层」指针引用（可复跑判据 + 反作弊 + 自测）。 | 82 |
| `scripts/retire-reboot2.sh` | 把设备上的 `/usr/local/sbin/reboot2` 换成「拒绝壳」（幂等；2026-11-27） | 5 |
| `scripts/rootfs-image-check.py` | 磁盘根 ext4 镜像「能不能起 / 能不能登入」的写前门（主机侧，只读） | 10 |
| `scripts/round-close.sh` | y700 轮次收口三段文本生成器（B1 落地，2026-12-09） | 3 |
| `scripts/round-gate-split.sh` | 把「一轮一坨」的 gate.sh 拆成逐 lane 入口 + 共享库 + 薄调度器 | 7 |
| `scripts/round-new.sh` | 派发轮骨架生成器：一条命令产出 PLAN.md + gate.sh，不再手抄样板 | 8 |
| `scripts/doctor/s07-08-docs.py` | check-doctor §7/§8 入口文档与索引对账（纯文本判据）。 | 59 |
| `scripts/doctor/s16-tasks-counts.py` | check-doctor §16：TASKS §0 手写数字 ↔ 计数脚本自动比对。 | 23 |
| `scripts/doctor/s38-upstream-ledger.py` | check-doctor 子门：TASKS/UPSTREAM.md 上游对象台账的结构门。 | 6 |
| `scripts/send/selftest.sh` | scripts/send/selftest.sh — scripts/send/gate.sh 的离线自测（本地 SMTP sink，零外发、零真台账）。 | 35 |
| `scripts/send-approval.sh` | 已迁移：实件 = scripts/send/approval.sh（投递唯一入口是 scripts/send-gate.sh）。 | 320 |
| `scripts/send-gate.sh` | — 邮件投递唯一入口（薄 wrapper）。 | 212 |
| `scripts/send-preflight.sh` | 已迁移：实件 = scripts/send/preflight.sh（投递唯一入口是 scripts/send-gate.sh）。 | 278 |
| `scripts/send-rate.py` | DEPRECATED：实件 = scripts/send/rate.py（投递唯一入口是 scripts/send-gate.sh）。 | 481 |
| `scripts/serial-console.sh` | 设备串口控制台（/dev/ttyACM0）的**唯一仲裁入口** | 8 |
| `scripts/sleep-policy.sh` | 设备「待机策略」开关：待机（关屏）时是否允许 SSH/网络继续可用 | 5 |
| `scripts/slot-switch.sh` | A/B 槽位「一键往返切换 + 槽属性自检」（../TASKS/README.md §2 C7） | 87 |
| `scripts/t120-drag-probe.sh` | T120 最小修（phosh home.c 展开态 drag_mode）判据探针 | 4 |
| `scripts/t14-rebuild.sh` | RETIRED 2026-11-27：T14 Mobian 换根重建 recipe 可执行化，T14 已收口，配方权威在 archive/20261219-reports-old/t14-userland-recipe-20261111.md §3；配方：archive/20261219-reports-old/t14-userland-recipe-20261111.md；可复核：archive/20261219-reports-old/scripts-index-20261120.md | 8 |
| `scripts/test-bt-guard.sh` | 对 50-elden-bt-guard 做注入式单元测试（不需要真机、不动本机 BT） | 6 |
| `scripts/test-init-preflight.sh` | `initramfs/init` 的 preflight 回归测试（免 root、离线） | 6 |
| `scripts/test-lib-wait.sh` | scripts/lib-wait.sh + lib-ssh.sh 的自检（不需要设备） | 9 |
| `scripts/to-bootloader.sh` | 主机侧「Linux → bootloader」驱动 + 判据（配套设备侧 elden-to-bootloader） | 47 |
| `scripts/touch-calib.sh` | 触摸落点三点标定（T127 D2 / E5，r78） | 13 |
| `scripts/trial.sh` | 统一的「一次设备实验」闸门与记录（无 record 不得写 verdict）。 | 184 |
| `scripts/uefi-fv-strings.py` | 在 UEFI FD 的**内层（LZMA 压缩的）FVMAIN** 里搜 ASCII 字串。 | 20 |
| `scripts/tools/uinput-touch-build.sh` | 构建 tools/uinput-touch.c（虚拟触摸屏注入器）。 | 3 |
| `scripts/upstream-clean-check.py` | 「干净上游补丁」门（2026-12-17，r127 lane A，用户第 1 项定义） | 80 |
| `scripts/upstream-context-mining.py` | 从 GitLab 的 merged / closed MR + 评审 note 里做「语境提取」。 | 57 |
| `scripts/upstream-dup-check.py` | 发前重复性门（G11；2026-12-18 camss v3 撞 e7c03fedf123a 后新增）。 | 57 |
| `scripts/ux-probe.sh` | 真机交互/体验抽检（常驻 lane 的机检入口；只读） | 40 |
| `scripts/forensics/verify-tree-integrity.py` | 校验某个 git 工作树/仓库里所有 tracked 文件的内容完整性。 | 29 |
| `scripts/verify-tree-integrity.py` | 校验某个 git 工作树/仓库里所有 tracked 文件的内容完整性。 | 29 |
| `scripts/wd-c1-verify.dev.sh` | RETIRED 2026-11-27：vk103 netd per-network 路由验证的一次性设备侧执行件，C1 已收口；可复核：archive/20261219-reports-old/stale-alpine-audit-scripts-20261119.md | 10 |
| `scripts/zero-to-desktop-check.sh` | 「起机 → 桌面」这一段（RUNBOOK S5–S12）的一条命令自检 | 43 |
| `scripts/zst-archive-20261129.py` | lane F 一次性减重执行器（zstd -19 归档 + 全件反向验证 + 删原件）。 | 5 |

## 设备操作（142）

| 入口 | 用途 | 引用 |
|---|---|---|
| `scripts/probes/ab-slot-mark.sh` | probes/ab-slot-mark.sh — A/B 槽「启动成功」记账的真机体检（设备侧 POSIX sh） | 1 |
| `scripts/acm-sh.py` | 通过 USB ACM 的 OOB root shell（/dev/ttyACM1）在设备上跑命令。 | 10 |
| `scripts/android-ksu-flash.sh` | 刷/回退「KernelSU(LKM) init_boot + 自洽 vbmeta_a」（TB322FC / elden / 259） | 43 |
| `scripts/arm-window-hunt.sh` | RETIRED 2026-11-27：坏发窗口多臂交替的一次性取证执行器，配方与结论在 reports/ 显示臂相关报告；可复核：archive/20261219-reports-old/scripts-hardening-2-20261121.md | 36 |
| `scripts/as-client-deploy.sh` | 把 Audio Share 的 Linux 客户端（deb 包：as-client + GUI + 图标 + user unit）装到平板 | 42 |
| `scripts/ath12k-load.sh` | ★★★ RETIRED（2026-11-22 脚本审计批 1，archive/20261219-reports-old/scripts-audit-20261122.md §3）★★★ | 62 |
| `scripts/ath12k-retry.sh` | ath12k (WCN7861 "Peach") boot-time re-probe. | 71 |
| `scripts/ath12k-scan-rescue-matrix.sh` | RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md） | 9 |
| `scripts/atl-audio-matrix.sh` | 把「音频到底出声没」变成矩阵的常驻一列（2026-12-05，第二十六轮 lane c） | 19 |
| `scripts/atl-desktop.sh` | T105 P2：per-apk `.desktop` 的生成 / 安装 / 卸载 / 残留判据（2026-12-05，第十六轮 lane c） | 27 |
| `scripts/audio-alsa-init.sh` | put the Lenovo-Y700-Gen4 (TB322FC/elden) sound card into | 26 |
| `scripts/audio-metrics.py` | 把裸 PCM 录音算成可判的声学指标（T80 真空⑤「听见」的机器代理） | 10 |
| `scripts/audio-path-verdict.sh` | 「听见」的机器代理：扬声器 → 空气 → 麦克风这条链真的在工作（T80 真空⑤） | 25 |
| `scripts/autotest-cycle.sh` | 「BL → 零写盘上机 → 跑测试 → 回 BL」的自主循环驱动（可无人值守连跑） | 36 |
| `scripts/bl-preunlock-evidence.sh` | 解锁前（locked 状态）零风险取证 + 解锁申请表所需参数打印。 | 11 |
| `scripts/bl-unlock.sh` | ⚠ 适用前提（2026-10-03 定稿）：**只有 ROM ≤ 1.1.11.073/.076 才存在解锁命令**； | 12 |
| `scripts/bt-link-test.sh` | BR/EDR 数据链路只读诊断（y700-elden / WCN7861 Brahma v2） | 15 |
| `scripts/bt-up.sh` | bring up Bluetooth at boot on the TB322FC (elden). | 27 |
| `scripts/build-hapticd.sh` | 交叉编译 elden-hapticd（Waydroid 马达透传宿主 daemon） | 13 |
| `scripts/cam-loopback.sh` | 把 mainline 相机（libcamera 软 ISP）转发到一个 v4l2loopback 节点。 | 61 |
| `scripts/cam-mode.sh` | elden 上「相机 ⇄ 熄屏」互斥的操作口径（在设备上当 root 跑） | 122 |
| `scripts/camera-modules-load.sh` | bring up the mainline camera stack on TB322FC. | 86 |
| `scripts/camera-stream-up.sh` | 在设备上把 camss 采集链路配置到可出流（幂等）。 | 33 |
| `scripts/charge-ctl.sh` | battery / charger control for TB322FC (elden), qcom-battmgr. | 46 |
| `scripts/charge-watch.sh` | keep the qcom-battmgr charger settings applied. | 83 |
| `scripts/denial-droidloom-stage.sh` | 宿主侧驱动：把 droidloom 67 物料下发到 Denial 根并（可选）跑安装 | 6 |
| `scripts/denial-ime-harden-device.sh` | Denial Mobile (fcitx5 + Rime) 输入法加固，设备侧 root 跑。 | 4 |
| `scripts/denial-ime-harden.sh` | Denial Mobile (fcitx5 + Rime) 输入法加固 host 侧入口。 | 7 |
| `scripts/denial-rootfs-build.sh` | build Debian 13 (trixie) arm64 rootfs with Denial mobile shell + vk212 overlay, | 20 |
| `scripts/denial-x86-steam.sh` | 在 Denial Mobile（Wayland + 自带 rootless Xwayland :0）上启原生 ARM64 Steam | 4 |
| `scripts/deploy-camera-modules.sh` | 收口指针（script-redundancy-audit S15 + B13 §2，2026-11-17）：设备侧模块 tar 的**传输/备份/解包/depmod/读回校验** | 28 |
| `scripts/deploy-desktop-shell.sh` | 把「minbase 根」补成能起 Phosh 桌面的 appliance（主机侧驱动，幂等） | 370 |
| `scripts/deploy-iio-sensor-proxy-patches.sh` | install / verify / roll back the patched | 16 |
| `scripts/deploy-modules.sh` | 把 `<构建树>/lib/modules/<UTS>` 部署到设备 `/lib/modules/<UTS>` | 70 |
| `scripts/deploy-phosh-reclaim.sh` | 把带「SensorProxy 重启后重新 claim 加速度计」补丁的 phosh | 7 |
| `scripts/deploy-sensord-routec-debian.sh` | 在 **Debian/glibc 根**上安装路线 C 的 Waydroid sensor HAL | 17 |
| `scripts/deploy-sensors-hal.sh` | 部署 elden UDP 传感器 HAL 到 Waydroid 容器（C4） | 18 |
| `scripts/deploy-ssc-sensors.sh` | 在 Y700 (TB322FC, Debian trixie) 上部署 SSC 传感器用户态栈 | 27 |
| `scripts/deploy-v4l2loopback.sh` | 为**当前在机内核**（读设备 uname -r）构建并部署 v4l2loopback | 32 |
| `scripts/deploy-wireplumber-alsa-wait.sh` | 把「等 ALSA 就绪」+「起完自愈」两件装到设备的 WirePlumber（用户态服务）。 | 24 |
| `scripts/deploy-zh-ime.sh` | 部署「触屏唤起的中文输入法」到设备（幂等） | 46 |
| `scripts/dev-userdata-relabel.sh` | 设备侧（POSIX sh）：把 Android userdata（sda16）就地转成 Linux 数据分区 | 14 |
| `scripts/limbus-rootcap/device-ftrace-rootcap.sh` | limbus-rootcap device-side ftrace placement/cleanup (POSIX sh) | 38 |
| `scripts/device-job.sh` | 设备窗事务队列：把「一串必须串行的上机动作」变成可排队、可续跑、可回放的一笔事务 | 32 |
| `scripts/device-lock.sh` | serialize exclusive access to the tablet across concurrent agents. | 647 |
| `scripts/limbus-rootcap/device-mem-dump.sh` | limbus-rootcap device-side non-ptrace memory dump + /proc snapshot + read-only report enumeration | 33 |
| `scripts/device-window-collect.sh` | RETIRED 2026-11-27：2026-10-31 执行单配套的一次性窗口取证采集包，产物已在 reports/artifacts/device-window-20261031/；可复核：archive/20261219-reports-old/script-audit-ssh-20261118.md | 22 |
| `scripts/dpms-watch.sh` | Sample the panel / compositor state once a second into /root/dpms-watch.log. | 14 |
| `scripts/driver-snapshot.sh` | 一次上机采集「尽可能多驱动」的状态快照，供两次启动（A/B）之间做 diff。 | 15 |
| `scripts/droidloom-54-upgrade.sh` | droidloom 52→54 整包升级（宿主件 + runtime + images + package.json） | 19 |
| `scripts/droidloom-55-upgrade.sh` | droidloom 54→55 整包升级（宿主件 + runtime + images + package.json） | 20 |
| `scripts/droidloom-58-vendor-only.sh` | droidloom 58 vendor-only 变体（对照实验：只换 runtime + 3 件宿主件 + package.json + vendor.raw.img） | 20 |
| `scripts/droidloom-cell-override.sh` | droidloom cell 文件覆盖（android_file_overrides）受控驱动 —— b2a 定因修复的落地工具 | 32 |
| `scripts/probes/eas-capacity-ab.sh` | EAS `capacity-dmips-mhz` A/B 探针（设备侧 POSIX sh，autotest-cycle.sh --test 投放） | 2 |
| `scripts/edl-peek.sh` | RETIRED 2026-11-27：本机 loader 无 peek 支持必然失败（PITFALLS #486 定案，脚本头已注明），DDR 回读走 archive/20261219-reports-old/uefi-ddr-fallback-plan-20261101.md §1.4 路径；替代：fastboot boot Linux + probes/blackbox；可复核：archive/20261219-reports-old/ltbox-evaluation-20261118.md | 14 |
| `scripts/elden-gpt-guard.py` | LUN0 分区表护栏（Denial + Limbus 最小安卓布局）。 | 30 |
| `scripts/elden-powerlog.initd` | write a durable marker when OpenRC enters the shutdown | 27 |
| `scripts/elden-to-bootloader.sh` | 设备侧「Linux → bootloader(fastboot)」单一入口（POSIX sh，可独立跑） | 21 |
| `scripts/eldroid-bootctl` | Linux 侧刷机控制（reboot reason + A/B 槽位元数据）。 | 230 |
| `scripts/f2fs-migrate.sh` | 路线 A：**缩小 linux17(ext4) + 尾部新建 linux18(f2fs) + 本地复制**（零大文件传输） | 36 |
| `scripts/fix-fstab-samsung.sh` | 给 /mnt/Samsung 的 fstab 条目补 nofail（掉盘不卡开机） | 6 |
| `scripts/fix-logind-poweroff.sh` | make logind's Power Off / Restart helpers actually | 31 |
| `scripts/flash-b.sh` | Flash a mainline boot image into slot b *from inside Linux* — no fastboot needed. | 157 |
| `scripts/flash-recovery.sh` | 从 Linux 里把镜像写进 recovery 分区（默认 recovery_b），无需 fastboot。 | 29 |
| `scripts/g1-22-dpms-test.sh` | 在设备上定量测试「熄屏（DPMS off）→ 回归」。 | 20 |
| `scripts/probes/g7-dwc3.sh` | probes/g7-dwc3.sh — dwc3 双连接器（G7）真机判据采集（设备侧 POSIX sh，只读） | 5 |
| `scripts/gesture-apk-flows-fs-ipc.py` | 设备侧 mpv JSON IPC 客户端（T36b 主来源的取值口）。 | 5 |
| `scripts/gpt-dump.sh` | 在设备（mainline Linux）上 dump LUN0 GPT 主/备表 | 36 |
| `scripts/gpt-minimal-build.py` | 生成「最小可控」GPT（LUN0 减分区 + 单 Linux 大分区；LUN4 只删 Android GKI）。 | 15 |
| `scripts/gpt-restore-tb322fc.py` | REVERSE the dual-boot GPT surgery on TB322FC LUN0: | 29 |
| `scripts/gpt-slot-flip-active.py` | 在一对 GPT 表（主表 6 扇区 + 备表 5 扇区）上只改 boot_a/boot_b 的 | 22 |
| `scripts/gpt-slot-swap-guids.py` | 把 A/B 槽的 **partition type GUID 侧** 搬到指定槽，并按 MarkPtnActive 语义修属性位。 | 9 |
| `scripts/gpt-surgery-tb322fc.py` | shrink `userdata` and append partition(s) on the | 51 |
| `scripts/greetd-initial-session.sh` | TB322FC session "path A": greetd [initial_session] | 25 |
| `scripts/host-arm64-chroot.sh` | 在主机上建一个 **arm64 Debian(sid) 构建 chroot**，并可选在里面编 sensord | 18 |
| `scripts/ime-single-stack.sh` | 把「中文输入法」在设备上收敛成**单一栈**（phosh-osk-stevia（0.59，/usr/local overlay）+ RIME completer） | 80 |
| `scripts/install-serial-logger.sh` | 一次性装一个常驻的串口日志服务（需 sudo）。 | 12 |
| `scripts/keep-awake.sh` | 临时：把会话的熄屏/挂起全部关掉（Q24：相机模块加载后熄屏有硬复位风险）。 | 20 |
| `scripts/kexec-boot.sh` | hot-reload a new kernel WITHOUT fastboot/ABL/AVB. | 46 |
| `scripts/kexec-bs-cycle.sh` | RETIRED 2026-11-27：kexec 掉电二分单轮执行器，二分已收敛，配方与结论在 reports/ kexec 系列报告；可复核：archive/20261219-reports-old/script-redundancy-audit-20261112.md | 29 |
| `scripts/kexec-diag-test.sh` | RETIRED 2026-11-27：vk65-m{0..3} 诊断内核定位 kexec 掉电阶段的一次性执行器，结论已落 reports/；可复核：archive/20261219-reports-old/script-audit-ssh-20261118.md | 11 |
| `scripts/limbus-localversion-ab-arm.sh` | T57 内核 A/B 的单臂判据采集（KERNEL_VER 是不是 AppSealing 判据）。 | 10 |
| `scripts/linux-gpt-apply.sh` | 把一对 GPT 表（主表 6 扇区 + 备表 5 扇区）写进指定 LUN，**写后读回对账**。 | 98 |
| `scripts/linux-gpt-dump.sh` | EDL 只读 dump 六 LUN 的 GPT 主表 + 备表（零写盘），并更新 SHA256SUMS。 | 17 |
| `scripts/lisgd-test-swipe.sh` | **设备侧**：起一只「测试用 lisgd」绑在本次注入建出来的 evdev 节点上， | 8 |
| `scripts/probes/m12-icl-ab.sh` | probes/m12-icl-ab.sh — ICL 档位 → 充电电流的交替 A/B（设备侧，只读+写 ICL 一个属性） | 2 |
| `scripts/make-gpt-only-xml.py` | 从官方 rawprogram*.xml 里**只保留 GPT 两行**，生成「只改分区表」的 xml。 | 10 |
| `scripts/mesa-deploy.sh` | 把 extract-mesa-libs.sh 打好的 Mesa 包推到 Y700 设备并安装 | 18 |
| `scripts/mod-loop.sh` | 收口指针（script-redundancy-audit S15，2026-11-13）：设备侧整目录部署的统一实现 = scripts/deploy-modules.sh | 39 |
| `scripts/n7-vk127-camera-blank.sh` | RETIRED 2026-11-27：N7 vk127 上复跑 Q24 配方的一次性对照执行器，结论已落 reports/；可复核：reports/主机侧-B13-20261117.md | 7 |
| `scripts/ncm-host-up.sh` | 主机侧把「设备的 USB-NCM 网卡」配成 192.168.7.3/24（幂等，需 root）。 | 34 |
| `scripts/net-egress.sh` | 选择上网出口：教育网有线 enp6s0（快）vs wifi 热点 wlp5s0（慢） | 12 |
| `scripts/net-mtu-blackhole-lab.sh` | 在设备上搭「确定性 PMTU 黑洞」，A/B/C 三臂验 G1-39 的根治面 | 7 |
| `scripts/net-selfheal.sh` | 设备侧网络自愈（HTTPS 信任链 + PMTU 黑洞缓解） | 99 |
| `scripts/net-up-manual.sh` | WiFi bring-up without NetworkManager (fallback path). | 34 |
| `scripts/net-up.sh` | net-up.sh (NM) — bring up WiFi at boot via NetworkManager, with the old | 61 |
| `scripts/oob-gs1-activate.sh` | RETIRED 2026-11-27：USB gadget acm.GS1 的一次性激活件（设备侧已激活完成，initramfs/usb-gadget 已含 GS1）；可复核：reports/audit-20261119/A3-scripts-audit.tsv | 8 |
| `scripts/package-camera-modules.sh` | build out/camera-modules-<KV>.tar.gz from a | 14 |
| `scripts/payload-modules-load.sh` | load the modularized payload drivers (ATH12K, QDSP6 | 42 |
| `scripts/phosh-gesture-metrics.sh` | phosh/phoc 手势量化「实测侧」只读采集（设备侧执行） | 13 |
| `scripts/pre-poweroff-snapshot.sh` | 断电前中间产物落盘（幂等，可反复跑；也在明天继续用） | 6 |
| `scripts/probe-camera-sensors.sh` | TB322FC (elden/SM8750) 相机 + 传感器 只读探测 | 11 |
| `scripts/q26-recheck.sh` | Q26 vk62 单变量复核（主机侧，零写盘 fastboot boot）。 | 41 |
| `scripts/recover-lun4-slotguid.sh` | 修「ABL 报 ValidateSlotGuids: BootableSlot _<x> does not have valid guids ⇒ 掉 fastboot」。 | 13 |
| `scripts/rootfs-minbase-build.sh` | 最小 Debian 根（GPT-minimal 路线的 A6 前置件）驱动脚本 | 16 |
| `scripts/serial-capture.sh` | 等 USB 串口节点出现后把内容落盘（给「设备 boot 起来但不知道卡在哪」用） | 11 |
| `scripts/serial-cmd.py` | 通过 /dev/ttyACM0 串口与设备 shell 交互：发一组命令，抓输出存文件。 | 4 |
| `scripts/serial-fanout.sh` | 读一个 tty 并把内容追加到文件（供 systemd 常驻运行）。 | 37 |
| `scripts/serial-log.sh` | ★ STALE 复判（2026-11-23，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：**保留 + 本头注，不归档**。 | 14 |
| `scripts/serial-logger.sh` | ★ RETIRED-for-forensics（2026-11-23，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：**保留文件，但退出「取证工具」序列**。 | 48 |
| `scripts/serial-probe.sh` | 独占串口并「敲一下」：把当前 ttyACM0 的输出与回声抓下来 | 10 |
| `scripts/serial-run.sh` | 通过设备 USB CDC-ACM 串口 (/dev/ttyACM0) 执行一条命令并打印回显 | 20 |
| `scripts/serial-sysrq.py` | 通过 USB 串口控制台发 SysRq（免物理断电复位/取栈）。 | 7 |
| `scripts/serial-tap.py` | 稳定的设备串口落盘（替代 serial-logger.sh 的 cat 循环） | 34 |
| `scripts/sleep-bisect.sh` | ★ LEGACY（2026-11-23 头注落地，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）： | 25 |
| `scripts/sleep-cumulative.sh` | ★ LEGACY（2026-11-23 头注落地，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：同 sleep-bisect.sh | 18 |
| `scripts/sleep-sweep.sh` | 主机侧自动扫掠：设 camera.conf → 反复重启 → 每次真实熄屏 → 记 存活/掉电。 | 31 |
| `scripts/slot-attr.py` | read/patch the A/B slot metadata stored in the GPT | 358 |
| `scripts/slotboot-run.sh` | RETIRED 2026-11-27：P2 槽位正常启动路径单次上机（2026-11-01），产物在 reports/artifacts/uefi-slotboot-20261101；可复核：archive/20261219-reports-old/lanes-consolidated-20261101.md | 23 |
| `scripts/start-desktop.sh` | Phosh (Wayland) desktop on the TB322FC panel. | 81 |
| `scripts/t120-drag-device-probe.sh` | RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md） | 6 |
| `scripts/to-fastboot.sh` | reliable Linux → fastboot（软路径，唯一实现见 scripts/lib-soft-bootloader.sh） | 148 |
| `scripts/uefi-a-slot-prepare.sh` | 让 **a 槽**能跑自研件（G1-29 flashed 形态的前置；幂等） | 40 |
| `scripts/uefi-flashed-trial.sh` | flashed 形态（写 boot_a）一发的**免屏计时判据**取证（G1-29 线） | 42 |
| `scripts/uefi-usb-gap.py` | 用 USB 出现/消失时刻给「fastboot boot 之后到底发生了什么」计时。 | 7 |
| `scripts/wake-screen.sh` | 让 SSH 会话可以直接把平板屏幕从「合成器熄屏」状态叫回来。 | 59 |
| `scripts/waydroid-cam-restart.sh` | restart the Waydroid stack after a vendor.img swap. | 26 |
| `scripts/waydroid-camera-bake.sh` | bake the self-built 64-bit external camera provider into | 20 |
| `scripts/waydroid-cmdline-fix.sh` | 让 Waydroid 容器不受宿主 `androidboot.mode=charger` 影响 | 8 |
| `scripts/waydroid-haptics-aidl-deploy.sh` | 部署 AIDL V2 vibrator HAL（TASKS C10 二期：幅度 + cancel） | 12 |
| `scripts/waydroid-haptics-bake-patch.py` | 幂等打「马达透传固化」的产品配置补丁（TASKS C10 三期） | 8 |
| `scripts/waydroid-haptics-bake-vendor.sh` | 马达透传**固化**进容器 vendor 镜像（TASKS C10 三期） | 7 |
| `scripts/waydroid-haptics-setup.sh` | 部署「Waydroid 马达透传」桥（TASKS §6 ⑤） | 21 |
| `scripts/waydroid-headless-start.sh` | ★ 场景限定头注（2026-11-23，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：**保留 + 本头注，不归档**。 | 10 |
| `scripts/waydroid-mesa-swap.sh` | 在 Y700 设备上把新编的 Mesa/gralloc 库 bind-mount 进 Waydroid 容器 | 16 |
| `scripts/waydroid-ota-serve.sh` | Serve local Waydroid OTA (system+vendor) to the tablet over USB-Net. | 8 |
| `scripts/waydroid-proxy-setup.sh` | 让 Waydroid 容器可访问 Google（复用主机 Clash 代理） | 19 |
| `scripts/wd-c1-noworkaround.dev.sh` | RETIRED 2026-11-27：C1 验收一次性设备侧执行件，C1 已由 vk126+ 内核落地收口；可复核：archive/20261219-reports-old/c1-noworkaround-20261013.md | 9 |
| `scripts/wd-ctl.sh` | Waydroid 设备端控制/查询（**全部快速返回，绝不长等待**） | 37 |
| `scripts/wd-net-baseline.dev.sh` | RUN ON DEVICE (as root). 起 Waydroid 并取容器网络基线(A)。 | 11 |
| `scripts/wd.sh` | 主机侧 Waydroid 快捷控制（**每次 <15s 返回，绝不长等待**） | 13 |
| `scripts/win-x86-rootfs.sh` | 构建/部署 glibc aarch64 rootfs（Win-x86 转译 PoC 阶段A） | 29 |

## 造件（96）

| 入口 | 用途 | 引用 |
|---|---|---|
| `scripts/android-ext4-slim-test.py` | 在**副本**上删掉指定的 Android 分区子树，量出真实可回收块数。 | 7 |
| `scripts/android-img-grepmap.py` | 在 ext4 镜像里按字面串定位「哪个文件含有它」，不需要 root/loop。 | 6 |
| `scripts/android-img-inventory.py` | 只读遍历 Android ext4 分区镜像，输出 TSV 清单（路径/类型/权限/大小）。 | 8 |
| `scripts/android-img-lswalk.py` | 用 debugfs 只读递归列目录，输出 TSV（type/mode/uid/gid/size/path）。 | 16 |
| `scripts/android-min-build.sh` | 「最小安卓全量线刷包」构建器（主机侧；stage 化，可重入） | 10 |
| `scripts/android-rom-segassemble.py` | 把线刷包里「一个分区被拆成多段」的 img 按 XML 拼回整分区镜像。 | 16 |
| `scripts/android-slim-v2-plan.sh` | ★ SUPERSEDED-BY（2026-11-23，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：**保留 + 本头注，不归档**。 | 22 |
| `scripts/android-super-scan.py` | forensic scan of a super partition that was shipped as | 14 |
| `scripts/android-super.py` | read/inspect Android dynamic-partition ("super") images. | 80 |
| `scripts/apply-kernel-fragment.sh` | 把配置片段合并进内核树 .config，并导出新快照 | 48 |
| `scripts/asset-install-linux.sh` | 把 assets/android-20261119/ 里的原厂安卓资产装到 Linux 桌面 | 21 |
| `scripts/atl-opensles-install.sh` | 把上游现成的 libOpenSLES 装成 ATL 前缀里的一等件（T107 真墙①余项的收口，2026-12-06） | 42 |
| `scripts/atl-p0-build.sh` | T105 ATL P0 自编链（2026-12-04，lane D） | 44 |
| `scripts/b3b-session-retry.sh` | RETIRED 2026-11-27：B3-b 用户态重启会话对照，单次实验，判据与结果在 archive/20261219-reports-old/q28-b1-firstsample-20261015.md；可复核：archive/20261219-reports-old/script-cleanup-audit-20261112.md | 13 |
| `scripts/bench-install.sh` | 设备侧：安装可选基准工具（需要网络） | 19 |
| `scripts/boot-img-cmdline.py` | 从一个已存在的 boot.img 里取出 kernel/ramdisk/dtb， | 59 |
| `scripts/bootimg-replace-kernel.py` | 只替换 Android boot image 的内核段，其余逐字节保留。 | 23 |
| `scripts/build-athm-probe.sh` | Q26 Step A probe: CONFIG_ATH12K=m single-shot build. | 7 |
| `scripts/build-boot-slim.sh` | G1-30（= G1-29 路线 C）：最小 initramfs 版 boot.img | 15 |
| `scripts/build-boot.sh` | 打包 fastboot 可启动 boot.img（kernel + Alpine rootfs ramdisk + DTB） | 214 |
| `scripts/build-cursor-capture.sh` | build tools/cursor-capture (T127 G4-a). | 10 |
| `scripts/build-droidloom-userland-crates.sh` | 主机交叉编 droidloom 4 个「C 依赖」件（不走 Arch ARM sysroot） | 28 |
| `scripts/build-ffrumble.sh` | 交叉编译 ffrumble（aw86927 FF_RUMBLE 宿主侧阳性对照工具） | 14 |
| `scripts/build-initramfs.sh` | 可复现地构建 initramfs 资产（唯一真源 = initramfs/init） | 31 |
| `scripts/build-kernel.sh` | rebuild kernel/DTB for TB322FC (elden), with ccache. | 199 |
| `scripts/build-locked-chain.sh` | 为 **BL locked** 单元生成 b 槽 mainline 自洽链（AOSP testkey） | 25 |
| `scripts/build-manifest.sh` | record everything needed to identify/rebuild a boot image. | 32 |
| `scripts/build-modular-overlay.sh` | layer the modularized payload driver bundle | 13 |
| `scripts/build-payload-hook.sh` | RETIRED 2026-11-27：vk77-modular ramdisk 补 payload 钩子的一次性打包器（教训已入 PITFALLS §0 纪律 4），配方在 reports/；可复核：archive/20261219-reports-old/scripts-index-20261120.md | 7 |
| `scripts/build-phoc-arm64.sh` | 产出「广告 wp_linux_drm_syncobj_manager_v1」的 aarch64 phoc（C12 L2） | 26 |
| `scripts/build-phoc-cross.sh` | 交叉编 phoc（0.46 设备版或上游 main）到 Debian-13 arm64，**不需要 root/chroot** | 19 |
| `scripts/build-phoc-mr-arm64.sh` | 在 Debian sid arm64 chroot 里编译 phoc MR 分支（边缘返回手势） | 6 |
| `scripts/build-phoc046-trixie.sh` | 在 Debian trixie arm64 chroot 里编「设备在版 phoc 0.46 + edge-swipe 补丁」 | 3 |
| `scripts/build-phosh-arm64.sh` | 产出带「output power 失败即视为屏亮」修复的 aarch64 phosh | 8 |
| `scripts/build-phosh-fork-tests.sh` | 在 arm64-sid chroot 里真构建 phosh 树并跑单元测试 | 16 |
| `scripts/build-phosh-upstream-fix.sh` | 用「上游 main 源树 + 本地补丁」编 aarch64 phosh（验证上游补丁用） | 17 |
| `scripts/build-sensord.sh` | 编译 eldroid-sensord（C4 数据源 daemon）： | 11 |
| `scripts/build-sim-tools.sh` | cross-compile T127 D1 tools (r78 lane A). | 3 |
| `scripts/build-vbmeta-b.sh` | 重签 b 槽自签 AVB vbmeta（自签链，把 chain `boot` 指向**现役** avb.key） | 18 |
| `scripts/audio-tplg/build.sh` | 构建 TB322FC 的 AudioReach topology (Lenovo-Y700-Gen4-tplg.bin) | 182 |
| `scripts/wd-audio-test/build.sh` | Build the Waydroid container-audio test dexes (TestAudio / TestCodec / ListCodecs). | 182 |
| `scripts/c1-iprule-build.sh` | RETIRED 2026-11-27：C1 策略路由内核（vk95 一发）一次性构建器，C1 已由 vk103/vk126 落地，配方在 TASKS/reports C1 记录；可复核：archive/20261219-reports-old/c1-iprule-vk95-20261011.md | 7 |
| `scripts/compressed-img-manifest.py` | 压缩态官方包的「还原可信性」判据（§18 委托件）。 | 6 |
| `scripts/denial-x86-install.sh` | 把 G3 物料（Steam ARM64 feed + steamrt + Hangover 11.16）推到 | 4 |
| `scripts/detect-memory-corruption.py` | 找出「页缓存里的内容 ≠ 磁盘上的内容」的文件。 | 23 |
| `scripts/forensics/detect-memory-corruption.py` | 找出「页缓存里的内容 ≠ 磁盘上的内容」的文件。 | 23 |
| `scripts/dev-super-relabel.sh` | 设备侧（POSIX sh）：把 Android `super`（sda10，22 GiB 动态分区容器）转成 Linux 分区 | 18 |
| `scripts/droidloom-61-stage.sh` | 61 档升级「物料清单」的唯一入口：校验 → 生成清单 → （可选）下发设备。 | 22 |
| `scripts/droidloom-supervisor-repro.sh` | 逐字节复现在役 `/usr/bin/droidloom-supervisor`（0f175d5c…） | 37 |
| `scripts/env-build.sh` | shared host build environment for the elden kernel tree. | 99 |
| `scripts/esp-apply.sh` | 把主机侧目录树「一条命令」组装成 FAT32 镜像并写进 eldenesp 分区（S5 自动化）。 | 29 |
| `scripts/esp-install-grub.sh` | 把主机侧造好的 standalone GRUB（arm64-efi）装上 ESP 的 \EFI\BOOT\BOOTAA64.EFI | 36 |
| `scripts/extract-avbpubkey.py` | 从带 AVB vbmeta header 的镜像提取 public key blob（.avbpubkey）。 | 6 |
| `scripts/extract-avf-assets.sh` | 从原厂 system 镜像离线提取 AVF（Android Virtualization | 7 |
| `scripts/extract-mesa-libs.sh` | 从 Waydroid AOSP 构建产物里抽出 Mesa/gralloc 动态库（方案 B 用） | 17 |
| `scripts/droidloom-composer-diff/extract2.sh` | extract function instructions; keep immediates, mask only branch-target addresses | 8 |
| `scripts/fetch-drm-misc-next.sh` | 取一棵可复现的 drm-misc-next 树，供 send-preflight.sh 的 G1 用正确基线判。 | 23 |
| `scripts/fetch-x86-assets.sh` | 主机侧下载 Win-x86 转译 PoC 所需离线资产到 pkgs-x86/ | 15 |
| `scripts/ffs-extract.py` | 解厂商 UEFI 固件（FV/FFS/section 递归 + LZMA/GUID 段） | 23 |
| `scripts/gapps-mirror-setup.sh` | 把 GAPPS system 镜像接入本地 OTA 源（生成 GAPPS.json + 软链） | 8 |
| `scripts/gen-history.sh` | 从 git log 机械生成 HISTORY/days/*.md，并现查统计。 | 165 |
| `scripts/gen-pinyin-aux.py` | 给 elden-pinyin-completer 生成「音节切分 + 词频」辅助索引（aux）。 | 9 |
| `scripts/gen-pinyin-lexicon.py` | 从 CC-CEDICT 生成「拼音 → 词」候选词库（供 elden-pinyin-completer 用）。 | 15 |
| `scripts/gen-sessions.py` | 从 git show <REV>:RESOURCES.md 的 §4 会话索引机械生成 SESSIONS/ 角度文件夹。 | 20 |
| `scripts/grub-arm64-arming-build.sh` | 用「嵌入菜单」重打 arm64 GRUB（UEFI 复测用），带自校验 | 13 |
| `scripts/grub-arm64-cjk-font.sh` | 给 GRUB 嵌入菜单造「中文可用」的主字体（pf2） | 5 |
| `scripts/grubfat-build-uefi-bootimg.sh` | 把"可自举 UEFI 卷"包成 Android boot.img（间接引导层·路线 A 的打壳步骤） | 10 |
| `scripts/gunyah-rm-bringup.sh` | 在机内核上把 Gunyah RM 栈拉起来并验证一次真实 RM RPC。 | 16 |
| `scripts/host-mem-build-stress.sh` | 用真实构建压测宿主内存（无 ECC 机器专用） | 19 |
| `scripts/stress/host-mem-build-stress.sh` | 用真实构建压测宿主内存（无 ECC 机器专用） | 19 |
| `scripts/audio-ucm/install.sh` | deploy the ALSA UCM2 config for Lenovo-Y700-Gen4 (TB322FC/elden). | 42 |
| `scripts/lore-fetch-raw.py` | 按 Message-ID 直接从 lore 取 raw（自动过 Anubis PoW）。 | 68 |
| `scripts/make-stock-guarded-xml.py` | 生成「护栏版」原厂 LUN0 刷写 XML（不写 GPT、不 patch DISK）。 | 13 |
| `scripts/manifest-from-image.py` | 从**镜像本身**重建 `.manifest`（源树已删/丢失时用）。 | 13 |
| `scripts/mesa-build.sh` | 只构建 Waydroid vendor 需要的 Mesa/gralloc 模块（比 make vendorimage 快得多） | 18 |
| `scripts/mkbootimg.py` | minimal AOSP boot image v2 builder (elden project vendored copy). | 89 |
| `scripts/pack-cloud-backup.sh` | ★ STALE 头注（2026-11-23，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：**保留 + 本头注，不归档**。 | 20 |
| `scripts/payload-kconfig-coverage.py` | 「payload 拷了 .c，却没人编译它」的机检。 | 12 |
| `scripts/phoc-059-rebase-install.sh` | phoc 0.59.0-rebase 件安装/回滚（T92 上机，2026-12-03） | 17 |
| `scripts/phoc-build-launch.sh` | 以 root 在**独立 session** 里启动 build-phoc-arm64.sh（脱离调用者的进程组， | 6 |
| `scripts/phoc-install.sh` | 把自编 phoc 装到设备并**钉住**，防 apt 覆盖（PITFALLS #654） | 83 |
| `scripts/phosh-install.sh` | 把自编 phosh 装到设备并**钉住**，防 apt 覆盖（同 PITFALLS #654 的 phoc 做法） | 11 |
| `scripts/pitfalls-index.py` | 由 `PITFALLS/sessions/*.md` 的条目定义重建 `PITFALLS/README.md` 索引表。 | 23 |
| `scripts/rambuild.sh` | 内存盘构建区（RAM build scratch）辅助（见 .pi/plans/2026-10-15_081500-内存盘构建区规划.md） | 23 |
| `scripts/rebuild-vk64-image.sh` | 重建 Q24/N5b 台架镜像 out/boot-elden-vk64.img | 34 |
| `scripts/repo-slim.py` | 通用「仓库减重归档器」（dry-run 默认，**绝不 rm**）。 | 68 |
| `scripts/reports-index.py` | 由文件名 + 首个 `# ` 标题生成 `reports/README.md`（只读报告，只写这一个文件）。 | 117 |
| `scripts/sd-variant-build.sh` | RETIRED 2026-11-27：sleep-death 候选内核/boot.img 一次性构建器（wt-sleepdeath worktree 口径），实验已完成；可复核：reports/artifacts/tablet-offload-20261030/l2a-offline-packages.md | 9 |
| `scripts/setup-session-greetd.sh` | switch the TB322FC Alpine session between the | 33 |
| `scripts/sign-boot-b.sh` | Sign a mainline boot image for slot b (self-signed AVB, see bootslot-b/README.md). | 54 |
| `scripts/sysroot-add-droidloom-deps.sh` | 给 trixie arm64 sysroot 补 droidloom 4 个 C 依赖件的 -dev 包 | 15 |
| `scripts/uefi-bootimg-dump-v0.py` | dump Android boot image v0 header fields (one line per field) + summary. | 8 |
| `scripts/uefi-build-variant.sh` | 在 7-mu-lenovo 树上构建一个 **可追溯的 UEFI 变体**（G1-29 线） | 39 |
| `scripts/uefi-r21-p7-ladder.sh` | UEFI R21「p7 / preamble7」一族镜像的**唯一重建入口**（G1-29 线，纯主机侧） | 153 |
| `scripts/uefi-repack-v2aligned.py` | 把 UEFI payload（BootShim + FD）打成一个 **ABL 会真跳进去** 的 boot.img。 | 23 |
| `scripts/tools/uinput-back-build.sh` | 构建 tools/uinput-back.c（D13 边缘侧滑返回 PoC 注入器） | 5 |

## 取证（77）

| 入口 | 用途 | 引用 |
|---|---|---|
| `scripts/abl-log.sh` | 从在机 Linux 读 ABL/PBL 启动日志（logfs 分区里的 UEFILOG1.TXT） | 37 |
| `scripts/android-lpdump.py` | 只读解析 Qualcomm 线刷包里的「分段 super」（LP metadata + extents）。 | 20 |
| `scripts/arm-console-run.sh` | 零写盘启动一个显示臂，用串口内核控制台取证（不依赖 SSH）。 | 38 |
| `scripts/atl-pthread-probe.sh` | ATL 残留 `fault addr 0xd8` 的复现夹具（2026-12-05，第二十一轮 lane b） | 12 |
| `scripts/atl-webview-state.sh` | ATL WebView 状态访问器（getUrl/getOriginalUrl/getTitle/getProgress）判据（第 127 轮 lane B） | 32 |
| `scripts/atspi-probe.py` | read/act on the device's AT-SPI accessibility tree (runs ON the device). | 25 |
| `scripts/atspi-probe.sh` | host-side wrapper for scripts/atspi-probe.py (AT-SPI tree on the tablet). | 53 |
| `scripts/b5-u2-atomic-timeline.sh` | RETIRED 2026-11-27：B5/U2 原子回调时序取证门，一次性取证，判据在 archive/20261219-reports-old/b5-per-soc-cfg-design-20261027.md；可复核：reports/artifacts/tablet-offload-20261030/l2a-dep-grep-3.log | 11 |
| `scripts/backup-triage.sh` | backup/ 去重与分级处置（默认 dry-run） | 8 |
| `scripts/bb-magic-scan.py` | DDR 窗口魔数扫描（0xA5A5A5A5 连续段）。 | 6 |
| `scripts/bench-run.sh` | 设备侧 CPU/GPU/内存/磁盘 基准（task-7，工具自适应，缺少的自动跳过） | 28 |
| `scripts/blackout-passive-scan.sh` | RETIRED 2026-11-27：黑屏期 wlan0 beacon 被动扫描，单次诊断，结论已落 reports/；可复核：reports/audit-20261119/A3-scripts-audit.tsv | 9 |
| `scripts/blankspy.sh` | one-second forensic heartbeat around screen blank (G1-22/Q24). | 18 |
| `scripts/c0-android-evidence.sh` | C0「真 Android 对照取证」采集器 | 12 |
| `scripts/cache-audit.sh` | 缓存/工作区台账核对（versions/cache-ledger.tsv ↔ 磁盘 ↔ 软链指向） | 6 |
| `scripts/cc-page-switch-visual.sh` | 机器判据：gnome-control-center「切页面」的**视觉**耗时（T76② 第二步） | 8 |
| `scripts/denial-droidloom-evidence.sh` | RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md） | 6 |
| `scripts/deskstack-sample.sh` | RETIRED 2026-11-27：A 臂熄屏状态机单次采样包，2026-11-14 对照已做完，配方在 reports/ 桌面栈对照报告；可复核：archive/20261219-reports-old/scripts-index-20261120.md | 6 |
| `scripts/devlogs.sh` | runtime log capture for feature bring-up/verification. | 17 |
| `scripts/display-drop-forensics.sh` | 设备侧「桌面显示栈自发掉线」一次抓全 | 6 |
| `scripts/tools/elden-unblank` | 用户活动时唤醒输出（phosh 没有 shell 侧 unblank 路径的补偿件）。 | 48 |
| `scripts/f2fs-host-bench.sh` | f2fs vs ext4 的主机 loop 台架（G1，零设备写盘） | 5 |
| `scripts/fb-survey.py` | 事后从 DRAM 读回 splash_region，还原 shim 的「整屏纯色」执行轨迹。 | 7 |
| `scripts/forensic-channel.sh` | 取证通道「先起记录再操作」的唯一入口（串口 / ramoops / pstore-blk / kdump） | 86 |
| `scripts/g7-mux-probe.sh` | 读「USB HS 数据 mux 的选择线（TLMM GPIO29）」，给 G7 的「换口 → mux 切换」判据用 | 12 |
| `scripts/grubfat-inspect.sh` | 引导链取证（四代 TB322FC / 三代 TB321FU 通用，可参考 BOOTCHAIN-2026-10-05） | 13 |
| `scripts/gtk4-row-probe.sh` | 机器判据：用「真指针点击」或「键盘导航 + Enter」激活 gnome-control-center | 40 |
| `scripts/gui-freeze-watch.sh` | 抓 PITFALLS #106「进 GUI 后整机卡死」的现行。 | 10 |
| `scripts/gui-stress.sh` | 给 PITFALLS #106「进桌面后整机卡死」造**真实** GUI/GPU 负载。 | 8 |
| `scripts/limbus-rootcap/host-diff-props.py` | limbus-rootcap: diff two property read sets (baseline vs captured). | 13 |
| `scripts/limbus-rootcap/host-parse-trace.py` | limbus-rootcap: ftrace trace -> in-window / dump-window / out-of-window. | 21 |
| `scripts/limbus-rootcap/host-scan-memory-strings.py` | limbus-rootcap: scan a memory dump (or strings list) for known keywords. | 16 |
| `scripts/tools/ime-bind-version-probe.py` | GTK3 客户端（3 s 窗口），用来在 `WAYLAND_DEBUG=1` 下观察 | 5 |
| `scripts/tools/ime-text-input-capture.sh` | tools/ime-text-input-capture.sh — IME 链路运行时取证件（客户端发出的 zwp_text_input_v3 请求 vs OSK 收到的 | 15 |
| `scripts/iterate.sh` | 统一迭代入口（日常用它；已于 2026-11 取代并删除根目录 build.sh/pack.sh/cycle.sh）。 | 69 |
| `scripts/kdump-load.sh` | 把「panic 时跳进崩溃内核」的镜像装到设备上并登记（T134 ②，kdump 路线） | 18 |
| `scripts/kmsgspy.sh` | capture kernel log to disk with line buffering + frequent sync, so the last | 12 |
| `scripts/linux-state-audit.sh` | ★ STALE 头注（2026-11-23，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：**保留 + 本头注，不归档**。 | 39 |
| `scripts/lisgd-swipe-config-probe.sh` | **设备侧**：起一只「测试用 lisgd」，注入指定几何的滑动， | 9 |
| `scripts/logfs-decode.py` | 解析 `logfs` 分区（8 MiB = 10 × 64 KiB 环形 ABL 日志）。 | 15 |
| `scripts/mail-style-audit.py` | 回信「像不像人写的」审计（2026-12-10，判据 = Marco Giunta 投诉原文） | 50 |
| `scripts/n5b-vk64-death-rate.sh` | N5b：在 vk64（7.2 血统）RAM 内核上重复 | 50 |
| `scripts/osk-retrigger-probe.sh` | 「T114 / phoc issue #436：拖拽滚动时 OSK 反复弹起」诚实复现探针 | 14 |
| `scripts/out-candidate-sha.py` | 「上机候选件」的 sha 账目门（out/ 生命周期账本 ↔ 件 ↔ 记录）。 | 12 |
| `scripts/out-status.py` | out/ 造件生命周期账本门（2026-11-20，arch-audit P1#6） | 58 |
| `scripts/q28-clkdiag.sh` | 设备侧**只读**取证：一次冷起后立刻跑，用来区分 | 20 |
| `scripts/q28-coldboot-collect.sh` | RETIRED 2026-11-27：等一次真 POR 冷起并归档 q28-clkdiag 的一次性取证执行器，产物已在 reports/artifacts/；可复核：reports/主机侧-B13-20261117.md | 14 |
| `scripts/q28-devprobe.sh` | 设备端三态判定 Q28 冷起显示结果。POSIX sh。 | 63 |
| `scripts/q28-devprobe2.sh` | device-side Q28 classification, L1/L2-separated (POSIX sh). | 58 |
| `scripts/q28-disp-ab-sample.sh` | RETIRED 2026-11-27：Q28 显示初始化补丁 A/B 冷起采样执行器，各臂样本已做完，配方在 archive/20261219-reports-old/q28-disp-init-ab-20261022.md；可复核：archive/20261219-reports-old/q28-v2-mdss-reset-20261023.md | 14 |
| `scripts/q28-por-rounds.sh` | 取 N 发**真实 POR 冷起**的 Q28 同口径样本（每发 = 用户一次断电开机）。 | 38 |
| `scripts/q28-watchdog.sh` | 主机侧管理：把 Q28 运营兜底看门狗装到设备/开关/查状态。 | 72 |
| `scripts/q32-boot-evidence.sh` | Q32（暖起 vs 冷起）**只读取证**：把「本次启动的复位深度」与 | 11 |
| `scripts/qemu-full-chain-smoke.sh` | QEMU 复刻「AAVMF → GRUB → EFI-stub → vk188 内核 → 串口 dmesg」全链 | 42 |
| `scripts/qemu-kdump-crashkernel.sh` | T134 ② kdump 路线的 QEMU 预检（真机上机前的闸） | 9 |
| `scripts/qemu-kdump-initrd-smoke.sh` | 崩溃内核 capture initrd 的 QEMU 预检（T134 ② kdump） | 3 |
| `scripts/skewcal-frame-stats.sh` | RETIRED 2026-11-27：M4 SKEW_CAL A/B 帧统计一次性测量件，结论已落 reports/ 相机系列报告；可复核：reports/audit-20261119/A3-scripts-audit.tsv | 8 |
| `scripts/skewcal-measure.sh` | RETIRED 2026-11-27：M4 SKEW_CAL A/B 出流测量执行器（同上一轮一次性测量），结论已落 reports/；可复核：reports/audit-20261119/A3-scripts-audit.tsv | 7 |
| `scripts/static-scan.py` | check-doctor §6 的静态卫生扫描（bashism / 死脚本）。 | 61 |
| `scripts/suspend-boot-panic-capture.sh` | 把「CONFIG_SUSPEND=y 后启动即死」(vk128/vk129) 变成可判定的 panic 栈 | 9 |
| `scripts/suspend-resource-sample.sh` | 待机/唤醒的「间接资源测量」采样器（设备侧，POSIX sh） | 32 |
| `scripts/t115-alt-tab-probe.sh` | 真机无外接键的 Alt+Tab 行为探针（T115 二阶） | 9 |
| `scripts/t2-stock-lun45.sh` | ★ STALE 头注（2026-11-23，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：**保留为取证指针，不归档**。 | 93 |
| `scripts/t5-q24-capture.sh` | RETIRED 2026-11-27：给 Taniya Das 的三件套一次性采集（2026-10 交付完成），产物已随上游线程存档；可复核：archive/20261219-reports-old/script-cleanup-audit-20261112.md | 10 |
| `scripts/tf-stress.sh` | TF 卡（SDHCI/SDC2）写稳定性压测（在设备上以 root 运行） | 7 |
| `scripts/thermal-stress.sh` | 温控压测驱动（在设备上运行） | 16 |
| `scripts/thermal-watch.sh` | 用户态温控监控守护 (SM8750 / TB322FC "elden") | 26 |
| `scripts/uefi-ddr-trial.sh` | RETIRED 2026-11-27：DDR 黑匣子上机循环，该轮取证已完成，配方与判据在 reports/uefi-ddr-* 系列报告；可复核：archive/20261219-reports-old/doc-slim-20261102.md | 28 |
| `scripts/uefi-grubcfg-arming.sh` | 把设备 /boot/grub/grub.cfg 的「默认臂」改成可诊断的 UEFI 复测臂 | 7 |
| `scripts/uefi-logfs-read.py` | 经 fastboot `oem sbread` 读回 UEFI 持久化诊断日志（logfs 尾部 16 KiB 窗口）。 | 13 |
| `scripts/uefi-r21-sbstop-ladder.sh` | R21 诊断阶梯：**宿主侧**定位 DXE→BootLinux 的随机同步异常落点 | 15 |
| `scripts/uefi-sbstop-patch.py` | 把 boot.img v2 头里的 cmdline 换成 `sbstop=N`，用于 R21 诊断阶梯。 | 10 |
| `scripts/ux-capture.sh` | 「录屏式」UX 采样：把「输入动作 → 程序响应 → 页面变化」按帧存成可对比的 PNG 序列。 | 56 |
| `scripts/ux-probe-timer.sh` | 真机 UX 抽检的定时器装卸（常驻 lane 的「定期」那一半） | 8 |
| `scripts/wait-alsa-card-ready.sh` | 等 ALSA 声卡注册完成（**不打开任何 PCM**）再放 WirePlumber 起。 | 21 |
| `scripts/wifi-assoc-scan-rescue.sh` | 草案（未上机定稿）：关联后做一次短离频（或全频段 scan trigger）， | 68 |
| `scripts/wifi-scan-refresh.sh` | 连通态周期扫描：让「可用 WiFi 候选榜」不掉成只剩已连接那一项 | 35 |

## 一次性（5）

| 入口 | 用途 | 引用 |
|---|---|---|
| `scripts/android-assets-extract-20261119.py` | ★ STALE 复判（2026-11-23，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：**保留 + 本头注，不归档**。 | 18 |
| `scripts/clean-mobian-rootfs-20261219.sh` | 清理 2026-12-19 r140 事故遗留的主机半成品根（需 root）。 | 9 |
| `scripts/mailbox-cleanup-20261102.py` | ★ STALE 复判（2026-11-23，D5 批 4 / archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：**保留 + 本头注，不归档**。 | 18 |
| `scripts/mailbox-quota-reclaim-20261125.py` | 邮箱到 2 万封上限后的「按规则回收」（2026-11-25 用户授权）。 | 5 |
| `scripts/mailctl.py` | 统一读信 / 查归档入口（替代每次现写一次性脚本）。 | 224 |

## 公共库（8）

| 入口 | 用途 | 引用 |
|---|---|---|
| `scripts/lib-boot-ready.sh` | 「复位/进 fastboot 前的系统就绪门」（host 侧，经 SSH 判定当前运行的系统） | 34 |
| `scripts/lib-device-lock.sh` | the SINGLE source of the tablet device lock. | 96 |
| `scripts/lib-fastboot.sh` | fastboot / ssh 设备调用的安全封装（2026-11-09 工具挂死调查产物） | 64 |
| `scripts/lib-hosttools.sh` | 主机侧外部工具（fastboot / adb）落点解析（2026-11-21） | 28 |
| `scripts/lib-serial-source.sh` | 串口日志的唯一采集实现（被 suspend/n5b 等采集脚本 source）。 | 13 |
| `scripts/lib-soft-bootloader.sh` | Linux → bootloader 软路径（唯一实现；2026-11-24 按 PITFALLS #712 重写） | 54 |
| `scripts/lib-ssh.sh` | 设备 SSH 调用的单一实现（选项统一 + 一次往返批量取状态） | 57 |
| `scripts/lib-wait.sh` | 「等设备到某个状态」的单一实现（check-first + 指数退避 + 换代判据） | 41 |

## 其它（102）

| 入口 | 用途 | 引用 |
|---|---|---|
| `scripts/a11y-click.py` | AT-SPI node extents → `device-ctl tap` coordinates (host side, no device needed to self-test). | 39 |
| `scripts/android-launcher-db-trim.py` | 裁剪 /system/etc/launcher.db 的默认桌面布局（纯主机侧、不用 root）。 | 8 |
| `scripts/android-v3-bringup-walkthrough.sh` | RETIRED 2026-11-27：v3 首启验证 S1–S5 执行包，只服务 2026-11-19 那轮 bring-up，配方在 archive/20261219-reports-old/android-slim-v3-20261119.md；可复核：archive/20261219-reports-old/android-a-slot-mech-rejudge-20261121.md | 42 |
| `scripts/atl-api-impl-patch.sh` | 把 api-impl 的 Java 补丁重编进 ATL 前缀的 api-impl.jar（第七十四轮立） | 8 |
| `scripts/atl-clipboard.sh` | ATL 剪贴板读路径判据（第 109 轮 lane A） | 56 |
| `scripts/atl-func-mediacodec.sh` | ATL 功能面：MediaCodec「解码可见性」判据（T105 决策④ 的兑现场） | 17 |
| `scripts/atl-gles-surface.sh` | 真墙②「GLES/SurfaceView 呈现」的两件事（2026-12-05 第十八轮 lane c） | 21 |
| `scripts/atl-opensles-shim.sh` | T107 + r24：ATL 前缀里缺失的 OpenSLES 面（7 枚符号）的真实现（2026-12-05，第二十四轮 lane b） | 28 |
| `scripts/atl-sandbox-matrix.sh` | T107 沙箱档矩阵：同一批 APK 在 bwrap 沙箱里的「到哪一阶段」对照表（2026-12-05，第十七轮 lane a） | 24 |
| `scripts/atl-sandbox-tmpdir.sh` | ATL 功能面判据：沙箱必须固定 TMPDIR=/tmp（宿主 TMPDIR 不得泄漏进 bwrap） | 15 |
| `scripts/atl-sandbox.sh` | T105 P2：把 ATL 跑进 bwrap 沙箱（2026-12-05，第十六轮 lane c） | 228 |
| `scripts/atl-vulkan-wsi.sh` | 真墙③「Vulkan WSI」的复现夹具 + 5 枚矩阵（2026-12-05 第十九轮 lane b） | 18 |
| `scripts/atl-webchrome-client.sh` | ATL WebView WebChromeClient 回调判据（第 121 轮 lane A） | 26 |
| `scripts/atl-webview-bridge.sh` | ATL WebView JavaScript 桥（addJavascriptInterface）判据（第 116 轮 lane A） | 40 |
| `scripts/atl-webview.sh` | ATL 功能面判据：WebView 双档（T105 决策⑤ 的兑现场） | 36 |
| `scripts/atl-wrap-repro.sh` | 重建「APK 里的 libgame.so 未解析符号 ⇄ bionic_translation wrap/导出表」的证据（2026-12-05，lane d） | 41 |
| `scripts/tools/avbtool.py` | Copyright 2016, The Android Open Source Project | 48 |
| `scripts/dev/aw88461-i2c.py` | aw88461 register access via /dev/i2c-N (raw I2C_RDWR, 8-bit reg / 16-bit value). | 5 |
| `scripts/blackbox.py` | UEFI 早期可见性「DDR 黑匣子」读写/解码工具（主机侧，经 ssh 走设备）。 | 25 |
| `scripts/droidloom-composer-diff/calls.sh` | for each symbol defined in both: diff the multiset of bl callees (normalized to last path segment) | 2 |
| `scripts/droidloom-composer-diff/calls2.sh` | RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md） | 6 |
| `scripts/cc-panel-open-time.sh` | 机器判据：gnome-control-center 每次切面板的**重建耗时**（T76②） | 11 |
| `scripts/cell-egress-proxy.sh` | droidloom cell 受控出网通路（T113, 2026-12-09 第七十轮 lane a） | 13 |
| `scripts/comm-monitor.py` | D10 七面通信巡检的机械读数器（只读；不发信/不回帖/不碰设备）。 | 95 |
| `scripts/coolapk-publish.py` | 通过本机 coolapk-desktop 的 Agent Bridge（MCP over HTTP）发布动态。 | 3 |
| `scripts/cycle.sh` | Helpers for TB322FC mainline bring-up. | 80 |
| `scripts/deskstack-switch.sh` | RETIRED 2026-11-27：0.58 vs 0.59 桌面栈整档 A/B 对照执行器，对照已完成，配方在 reports/；可复核：archive/20261219-reports-old/scripts-index-20261120.md | 7 |
| `scripts/droidloom-symbol-matrix.sh` | RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md） | 11 |
| `scripts/elden-backlight-floor.sh` | 背光下限守护（防止「看起来像黑屏」） | 24 |
| `scripts/elden-net.sh` | Configure the host side of the TB322FC USB-NCM link (tablet is 192.168.7.1). | 15 |
| `scripts/elden-time-baseline.sh` | 时间基线自愈（D1-④ / q28-DOSSIER §t T1，2026-11-23） | 25 |
| `scripts/bisect/eldtest.sh` | vk34→vk40 回归的「渐进触发」自动化测试（2026-10-03） | 15 |
| `scripts/esp-put-loader.sh` | 把一份 Loader.efi（Mu LinuxLoader 变体）放到设备 ESP 的 /EFI/elden/， | 21 |
| `scripts/fake-pkg-droidloom-58/fake-droidloomctl-never-ready` | selftest 夹具：模拟 cell 未 ready 时 droidloomctl status 阻塞 250 s（2026-12-04 实测行为） | 14 |
| `scripts/fake-pkg-droidloom-58/fake-droidloomctl-ready` | selftest 夹具：模拟 cell ready 时 droidloomctl status 的正常输出 | 8 |
| `scripts/fake-pkg-droidloom-58/fake-droidloomctl-waiting` | selftest 夹具：模拟启停窗口内 droidloomctl status 一直打等待提示（L0 2026-12-04 实测行为） | 7 |
| `scripts/fake-pkg-droidloom-58/fake-helper-no-runuser` | selftest 夹具（判据 8 阴性）：模拟缺 runuser 路径修的 helper，strings 不应命中目标串 | 8 |
| `scripts/fake-pkg-droidloom-58/fake-helper-with-runuser` | selftest 夹具（判据 8 阳性）：文本件模拟 58 官方 helper，strings 可命中 runuser 的 sbin 路径串 | 8 |
| `scripts/fake-pkg-droidloom-58/fake-journalctl-notready` | selftest 夹具：journal 里没有 'Android is ready'（判据 1 主信号红） | 7 |
| `scripts/fake-pkg-droidloom-58/fake-journalctl-ready` | selftest 夹具：journal 里出现 'Android is ready'（判据 1 主信号绿） | 7 |
| `scripts/feature-registry.py` | `versions/feature-registry.tsv` 的机检与大版本生命周期管理。 | 43 |
| `scripts/firmware-swap-a-class.sh` | T83「A 类零成本减负」三件的可回滚换装脚本（2026-12-01）。 | 32 |
| `scripts/fix-ab-mark-successful.sh` | ⛔ RETIRED 2026-11-29（lane C 审计）：本脚本为 Alpine/OpenRC 根专用（/etc/init.d/qbootctl + | 64 |
| `scripts/gesture-apk-flows.sh` | 三件「真人/目视」验收的机器判据（T36a / T36b / T51） | 59 |
| `scripts/glycin-bwrap-shim.sh` | let glycin run its image loaders without the bwrap sandbox. | 7 |
| `scripts/grub-arm64-standalone.sh` | 主机侧造 arm64-efi 的 standalone GRUB（G1-29「启动菜单」载荷） | 21 |
| `scripts/grub-bootfiles.sh` | 从 Android boot.img 取出「GRUB 直接启动」所需三件，并（可选）落到设备 /boot | 18 |
| `scripts/grubenv-set.sh` | 在**设备**上直接改 GRUB 的 grubenv（不依赖设备装 grub-editenv） | 16 |
| `scripts/gtk4-row-tap-interval.sh` | 机器判据：在 gnome-control-center 侧栏上以固定间隔连点两行 A→B， | 13 |
| `scripts/hide-android-partitions.sh` | 让 GNOME/GTK 文件管理器（Nautilus、GTK 文件选择器、Phosh 栈里的任何 | 14 |
| `scripts/hk-save-decrypt.py` | decrypt/encrypt Hollow Knight user*.dat saves. | 7 |
| `scripts/host-nat-up.sh` | 给 USB-NCM 平板（192.168.7.0/24）开宿主 NAT 出口（幂等，需 sudo）。 | 6 |
| `scripts/host-queue.sh` | 主机侧「只读巡检队列」：把机械可判的定期检查变成一条队列 + 一个 timer 出口 | 18 |
| `scripts/limbus-rootcap/host-r1-readonly.sh` | R1 read-only baseline for the rooted Android target (device-equivalent; no per-unit SN whitelist). | 27 |
| `scripts/host-touch-play.py` | 在**宿主**（平板本机）用 uinput 造一台虚拟多点触摸屏，按下发的时间轴回放手势。 | 2 |
| `scripts/lane.sh` | **兼容外壳**（2026-12-08 仓库重整 C1 收窄；只剩 alloc/install 转发）。 | 51 |
| `scripts/lf2-expected.py` | 复算 GRUB LoadFile2 补丁（elden_lf2_*）对同一份 initrd 的期望值。 | 11 |
| `scripts/probes/m12-icl-upstream.sh` | probes/m12-icl-upstream.sh — 用**上游已合入实现**（be5e7367bceb）测 USB 输入限流是否真能写 | 1 |
| `scripts/mail-append-sent.py` | 把「已发出但 Sent Items 没有账」的邮件补写进 IMAP `Sent Items`。 | 16 |
| `scripts/mail-rcpt-dedup.py` | 投递前**收件人集合防重**静态核对（离线、零网络、零发送）。 | 15 |
| `scripts/mailbox-cleanup-weekly.sh` | 每周邮箱整理（2026-11-02 用户批准）：只删「非我方线程 + 非直接发我 + 早于 7 天」的列表流水。 | 8 |
| `scripts/odirect-sha.py` | 绕过页缓存（O_DIRECT）算 sha256 的硬门工具。 | 100 |
| `scripts/openrc-enable.sh` | switch the TB322FC (elden) persistent root from the ad-hoc | 55 |
| `scripts/osk-face-run.sh` | phoc issue #436 的 A/B/C 三面实测驱动（r73 接管版，2026-12-10） | 9 |
| `scripts/partlun.py` | TB322FC 分区名 → UFS LUN 的**静态归属表** + 「同名歧义拒绝」。 | 31 |
| `scripts/pitfalls-id.sh` | PITFALLS 条目号分配器 / 校验器（不写任何文件）。 | 2 |
| `scripts/q28-reboot-until-good.sh` | Reboot the tablet until the panel actually inits (Q28 GOOD boot) — bounded. | 15 |
| `scripts/q32-arm.sh` | RETIRED 2026-11-27：Q32 暖起 vs 冷起三臂实验单发执行器，实验已完成，配方在 archive/20261219-reports-old/q32-warm-vs-cold-preresearch-20261023.md；可复核：reports/主机侧-B13-20261117.md | 26 |
| `scripts/qemu-ramoops-initrd-ab.sh` | RETIRED 2026-11-27：ramoops 盖 initrd 的 QEMU 单轮回归，根因与守卫已定案 archive/20261219-reports-old/uefi-grub-initrd-rootcause-20261115.md；可复核：archive/20261219-reports-old/pstore-ram-initrd-guard-20261116.md | 11 |
| `scripts/send/rate.py` | rate.py（旧名 send-rate.py 已降为 deprecated wrapper）— 发信频率/节奏闸：每域/列表/系列族每天 ≤1；目标子系统列表 7 天 ≤2；同系列族间隔 ≥2 天；答复只按地址 ≤3/天。 | 332 |
| `scripts/real-vs-ladder.sh` | RETIRED 2026-11-27：VS_STOP 阶梯旧版执行器，已被现役 uefi-r21-sbstop-ladder.sh（宿主可读判据）取代；替代：scripts/uefi-r21-sbstop-ladder.sh；可复核：archive/20261219-reports-old/script-cleanup-audit-20261112.md | 8 |
| `scripts/recent-sessions.sh` | 列出最近 N 轮会话的收尾结论与证据指针。 | 29 |
| `scripts/droidloom-composer-diff/rel.sh` | RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md） | 6 |
| `scripts/reports-archive-old.py` | 把超过 N 天的旧报告归档出 `reports/`（默认 dry-run）。 | 6 |
| `scripts/rotate-suggest-test.sh` | T84 MVP machine-check for the phosh rotation-suggest state machine. | 21 |
| `scripts/limbus-rootcap/run-selftests.sh` | run every limbus-rootcap script's --self-test, capture raw logs + summary. | 25 |
| `scripts/droidloom-composer-diff/run.sh` | 一键复跑第三十一轮 lane A（纯主机离线，<60 s） | 21 |
| `scripts/scale.sh` | Live scale change for DSI-1 via wlr-randr (no phoc restart needed). | 24 |
| `scripts/sd-run-variant.sh` | RETIRED 2026-11-27：sleep-death 候选零写上机执行器，该轮变体实验已完成，配方在 reports/ sleepdeath 系列报告；可复核：reports/主机侧-B13-20261117.md | 18 |
| `scripts/send-upstream-report.py` | RETIRED 2026-11-27：cambistmclkcc 上游报告+patch 的一次性发送件（已发出），存档在 mail.ustc 与 reports/；可复核：reports/audit-20261119/A3-scripts-audit.tsv | 7 |
| `scripts/sess.sh` | 本项目（y700-elden）的会话检索入口。 | 27 |
| `scripts/session-archive.py` | 旧会话「抽标签 + 归档」机制（dry-run 默认，**绝不 rm**）。 | 14 |
| `scripts/sessions-archive-old.sh` | 把 `.pi/sessions/` 里 **N 天以前**的会话轨迹归档成一件 tar.zst（2026-12-12 立）。 | 10 |
| `scripts/send/smtp-sink.py` | 本地 SMTP sink（scripts/send/selftest.sh 用；零外发）。 | 5 |
| `scripts/tools/stevia-osk-alternatives-align.sh` | 把自编 stevia overlay 的安装方式对齐 Debian/Mobian 的 | 5 |
| `scripts/style-calibration.py` | 定期抽检 reviewer 对补丁的批评反馈 → 本地风格校准（2026-12-01）。 | 19 |
| `scripts/droidloom-composer-diff/surface.sh` | For every symbol defined in both 55 and 61 composer dylib: compare instruction | 2 |
| `scripts/suspend-drain-rate.sh` | 量化「相机栈在位 + 真 suspend」的掉电率（%/h） | 19 |
| `scripts/switch-kernel-abi.sh` | 在内核「ABI 变体」之间原子切换（内核镜像 + 模块树一起换） | 15 |
| `scripts/sysroot-add-debs.sh` | 通用：把 trixie arm64 的 deb 解进 sysroot（供交叉编） | 11 |
| `scripts/sysroot-add.sh` | 给交叉编 sysroot 加依赖：**零 root**、闭包自动解析、版本落 lock（T47 第 2/3 步，2026-11-28） | 39 |
| `scripts/t134-reset-repro.sh` | T134 ⑤ 单变量复位复现：`cell` 启停 ×N（每循环记 boot_id）+ 静置对照 | 20 |
| `scripts/time-sync.sh` | wait for network, step the clock from NTP, then keep chronyd | 101 |
| `scripts/tree-lease.sh` | 一次性内核/上游树的「地契」登记簿（take / list / renew / release / gc；额外租约根 `--path`）。 | 53 |
| `scripts/trim2-20261205-rollback.sh` | 2026-12-05 精简第二轮回滚：把 ~/elden-cache/trim2/20261205/ 下的出仓件按 versions/trim2-20261205.tsv 逆序 mv 回仓根。 | 79 |
| `scripts/uefi-oneshot.sh` | 真载荷单档一发：换新 UEFI 会话 → 载 preamble → 打一个 stage → 判读 | 21 |
| `scripts/upstream-blob-drift.sh` | 「上游件基线漂移 ⇒ 强制 rebase」机械门（缺口 = 12-03 报告 §3 #10 / §5） | 48 |
| `scripts/ux-keybindings.sh` | 真机 UX 键位口径（可复跑、幂等）：外接键盘 Alt+Tab 走「phosh 抽屉里的窗口切换器」 | 15 |
| `scripts/vk-alloc.sh` | vk 号分配 + 提交钩子安装（项目特有，pi-subagents 原生无对应）。 | 15 |
| `scripts/vk-identity.py` | (无头注释) | 158 |
| `scripts/win-x86-run.sh` | 在设备 glibc-rootfs chroot 内运行 Win-x86（Box64+Wine）命令 | 26 |
| `scripts/wireplumber-alsa-selfheal.sh` | 用户会话内的音频自愈：WirePlumber 起完若「没有真 sink/source」就重启它。 | 17 |
