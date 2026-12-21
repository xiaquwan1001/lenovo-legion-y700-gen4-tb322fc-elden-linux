# 平板 Linux 逐层对齐最新上游 —— 路线（2026-11-29，父代理）

> 用户 2026-11-29 追加需求：「如何把平板的 Linux 逐渐对齐最新？不是必须但会带来方便，需要规划一条路线」。
> 本文 = **路线与判据**，不重复事实盘点。事实来源（本轮 4 条只读 lane，数字都可回查）：
> - 内核：`archive/20261219-reports-old/align-kernel-inventory-20261129.md`
> - 用户态/发行版：`archive/20261219-reports-old/align-userland-inventory-20261129.md`
> - 固件与引导链：`archive/20261219-reports-old/align-firmware-inventory-20261129.md`
> - 上游化现状：`archive/20261219-reports-old/upstream-status-20261125.md`、`TASKS/UPSTREAM.md` §7、`archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md`

---

## 0. 一句话结论

**「对齐最新」不是一次大跳跃，而是四层各有一条节奏**：
内核跟 **stable 点版本**（或长期落 LTS 线）、用户态跟 **upstream release**、发行版跟 **Debian stable**（2 年一跳）、固件走**清单化 + 上游/ vendor 两分**。
当前唯一真正卡住的不是版本号，而是**两处载体**：① 内核的下游 payload 挂在一个**历史断裂的 fork** 上（无法合上游 tag）；② 固件 100% 手工注入、无包管台账。
⇒ 路线的第一优先 = **把这两处载体做成可重放的资产**（一次性成本 1–2 人日 + 一次夜间全量编），之后每次对齐都是脚本 + 台账，而不是重新移植。

---

## 1. 四层现状（一页表，数字见三份盘点报告）

| 层 | 现在的值 | 最新上游 | 真实差距 | 硬卡在哪 |
|---|---|---|---|---|
| **内核** | `7.3.1-debug-vk189-suspend`（= `build/daily` 产物；payload v2 = 148 文件 +15513/−700 + 16 文件 dirty） | mainline **v7.4-rc4**、stable **v7.3.6**、longterm **v7.2.15** | 5 个 stable 点 + 整个 7.4 merge window | 下游 `build/daily` 父链断裂（`git log` 第 3 层 rc=128）；M1 干净资产树 MIGRATION-LOST ⇒ **没有可合并的基点** |
| **发行版** | Debian **13 trixie**（1650 包） | trixie 就是当前 **stable**；forky = 下一 stable（未冻结） | **0**（已是 stable） | 不是版本落后，而是 **trixie 的 phosh 系包只到 0.46** |
| **桌面用户态** | phosh/phoc 0.46 系（phoc 自编件 `500e32cd…`）、stevia 0.46（+9 补丁）、gmobile **0.7.5（2026-11-29 今日升，含 elden 面板条目）** | phosh/phoc/stevia **v0.59.0**、gmobile **v0.7.5** | 13 个小版本（gmobile 已 0 差距） | phosh 0.59 `Breaks: gsd (<<49)` + GNOME49 运行时链 ⇒ sid/forky 才能整栈齐 |
| **固件** | `/lib/firmware` 43 M，**`dpkg -S` 零命中**（100% 手工/vendor 注入） | linux-firmware tag **20261124**；Debian forky `firmware-qcom-soc 20261019-1` | 部分域上游有更新（ADSP/CDSP/GPU） | PEACH/tmel_peach/Lenovo tplg/awinic **上游根本没有** ⇒ 永久 vendor；且无清单台账 |
| **引导链** | `boot_b` 自签 AVB + `/lib/modules` **5 套** UTS 树 | —（自管） | — | 每次内核升级要整套重做（模块树 + boot.img + selftest + manifest），目前靠手工 |

---

## 2. 设计原则（四条，决定后面每条路线都长这样）

1. **上游优先、delta 最小化**：每层都维护一份「上游 + 我们的增量」清单（内核 = payload patch 库；用户态 = `patches-userland/` 22 件；固件 = vendor 清单）。**不允许**用「整树 fork」当代替品——`build/daily` 的断链就是代价。
2. **分层独立节奏**：内核 6 周 / 用户态随 release（约半年 1–2 次）/ 发行版 2 年 / 固件按需。不要让一层拖住另一层（phosh 0.59 的 gsd 依赖不该阻塞 phoc/stevia/gmobile 升级）。
3. **对齐必须可回滚**：内核一律 `fastboot boot` 零写盘先验 + `boot_b` 回退；用户态一律 `dpkg-divert` + `apt-mark hold` + 原件备份（PITFALLS #654）；固件换前留原件目录。
4. **产物是脚本与台账，不是镜像**：每次对齐的出口是「一条能重跑的命令 + 一张版本表」，镜像只是副产品。

---

## 3. 路线

### R1 内核：先建可重放资产，再按 stable 点版本对齐（P1，最高优先）

现状问题不是「落后 5 个点版本」，而是**没有基点**：`build/daily` 是 GEEKiDoS fork 的 partial clone，父链断裂；M1 干净树已 MIGRATION-LOST。

**R1.0 一次性：重建「pristine 基点 + payload 补丁库」**（按技能 `kernel-downstream-replay` 步骤 2–3、7）
- 做法：down 一份 **release tarball**（`mirrors.ustc.edu.cn/kernel.org/linux/kernel/v7.x/linux-7.3.6.tar.xz`，镜像实测有；rc tarball 镜像 404 需走 kernel.org）→ `git init && git add -A && commit && tag v7.3.6-base` → 把 `patches/replay-2026-10-17/0001`（payload v2）+ 16 文件 dirty（iris×12 / 板 DTS×2 / coresight×2）+ `patches/local/` 12 目录重组为**有序 payload 序列** → `git am` 全新基点，人工裁决冲突。
- 判据：① `git fsck --connectivity-only` 无 broken link；② payload 序列在干净 worktree 里 `git am` 全绿；③ `make dtbs` 后板 DTB 与在机 `boot_b` 的 DTB 反编译 diff **只剩已知有意差异**（phandle 重编号按 SKILL 规则过滤）。
- 回滚：不动在机任何东西（纯主机侧新建目录 `build/replay-<date>/`）。
- 成本：脚本 0.5 人日 + 冲突裁决 0.5–1 人日 + 一次全量编（`build-slot` -j26，约 40–60 min）。

**R1.1 每次对齐：一条 `scripts/kernel-replay.sh` 五段式**（现在没有，要新建）
```
kernel-replay.sh fetch  <tag>     # tarball → pristine 基点 tag
kernel-replay.sh apply            # payload 序列 git am + 冲突报告
kernel-replay.sh config           # 拷在机 .config → apply-kernel-fragment.sh → olddefconfig → 断言 ARCH_QCOM/DRM_MSM/DSI
kernel-replay.sh build            # build-kernel.sh + .ko 数对照在机模块树
kernel-replay.sh verify <boot.img># mkbootimg --selftest + qemu-full-chain-smoke.sh + manifest
```
- 判据（出口门，全部机器可判）：`dtbs_check` 该板 DTB **0 诊断**；`Image.gz`/modules rc=0 且 **0 error/warning**；`.ko` 数量 = 在机 ±0；`out/boot-elden-vkNNN.img --selftest` 过；`qemu-full-chain-smoke.sh` 过；manifest `kernel_release_matches_image=yes`。
- 上机门（QEMU 判不了的面）：`fastboot boot` 零写盘 → `uname -r` = 目标 UTS + payload 后缀、`systemctl --failed` 空、屏亮 + `grim` >60 KB。
- 回滚：`fastboot boot` 形态天然零写盘；写盘前 `qbootctl -s` 记录，失败用备份 boot.img 回 b 槽。

**R1.2 节奏抉择（建议，需用户一句话确认）**
- **建议跟「stable 点版本」而不是 -rc**：-rc 每 7 天一发，收益只是「更早上游」，代价是每次都要重新裁决 payload 冲突（iris +364 行是最大冲突面）。stable 点（7.3.6 → 7.4.1 …）6 周左右一跳，且带上游修复。
- **例外条款**：当某个上游修复直接解我们的阻塞（Q28/DSI、iris、USB/charger）时，允许借一次 -rc 快照做**实验件**（不进日常核）。
- **长期基线建议落 LTS**（kernel.org longterm 现 = 7.2.y）：理由有二 —— ① Mobian 只收 LTS（`archive/20261219-reports-old/distro-upstream-feasibility-20261121.md` 已定案，Mobian 路线硬前置），② LTS 周期长 ⇒ payload 冲突裁决次数减半。代价 = 放弃「版本号最新」的观感。
  ⇒ 推荐组合：**日常核跟 LTS（7.2.y）+ 旁挂一条主线 worktree（7.4/7.5）做上游化 rebase**。这样「对齐最新」拆成"日常稳定"和"上游化"两件事，互不拖累。

### R2 发行版：现在不动，为 forky 迁移预演（P4）

- **事实**：设备已是 Debian 13 = 当前 stable，发行版维度**没有落后**。所谓「发行版旧」实际是「trixie 的 phosh 系包版本上限 = 0.46」。
- **R2.1 本轮：维持 trixie + 自建组件件**（divert/hold），把「自建件台账」做成 SSOT（gmobile 今日已入台账，下一步 stevia/phoc 同法）。
- **R2.2 forky 冻结后做一次迁移演练**：QEMU rootfs 先跑通 → 平板**第二分区/b 槽并行**装 → 双启动对照一周 → 才切。判据 = 包闭包 `apt-get -s dist-upgrade` 0 删 + 桌面 9 条判据（`ime-single-stack.sh --check` 等）全绿。
- **R2.3 Mobian 线**：前置 = 内核落 LTS（与 R1.2 同向）+ `droid-juicer` 固件表 + `sm8750.toml`（现查无 sm8750，我们是第一个）。在 R1 未落 LTS 前**不启动**。

### R3 桌面用户态：分层升，先 gmobile → stevia → phoc → phosh（P2）

分层顺序已被 T60 结论支持（依赖链方向从松到紧），本轮已完成第一级：

| 级 | 件 | 状态 | 阻塞 |
|---|---|---|---|
| 1 | **gmobile 0.7.5 + elden 面板条目** | ✅ **2026-11-29 已上机**（`archive/20261219-reports-old/gmobile-075-elden-deploy-20261129.md`） | 无（soname `libgmobile.so.0` 不变、导出符号只增不减，实测 29→33 个、0 删除） |
| 2 | **stevia 0.59** | 待决策：`rime/0003`（597 行）能否被上游新 **pipe completer** 顶替（实验 lane 本轮已派） | 若 pipe 不可行则需 350–450 行重放 + 9 枚补丁 rebase |
| 3 | **phoc 0.59**（静态嵌 wlroots 0.20.2） | 件已交叉编出（GLIBC 2.38、NEEDED 缺失 0） | 需设备侧 sid 版 libdrm/xkbcommon/wayland（trixie 旧库会缺符号）⇒ 随包携带或同批升 |
| 4 | **phosh 0.59** | 件未编 | `Breaks: gsd (<<49)` + GNOME49 栈（gnome-desktop 51 / edataserver 3.62）⇒ 要么等 forky，要么自建 gsd 49（待评估） |

- **每次升级的固定五步模板**（写进台账，逐件复用）：① 补丁 rebase（A/B/C 分类，见 rebase 矩阵）→ ② 交叉编 + 门（aarch64 / max GLIBC ≤ 2.41 / NEEDED 缺失 0 / 导出符号零删除）→ ③ `dpkg-divert` + `apt-mark hold` 装 + 原件备份 → ④ 9 条行为判据（`ime-single-stack.sh --check`、`deploy-desktop-shell.sh --check`、`systemctl --failed` 空、屏亮截图、cell ready…）→ ⑤ 台账 + 回滚件留档。
- **连带项（别漏）**：schema 从 `sm.puri.phosh*` 迁到 `mobi.phosh*`，仓内 15 个脚本/判据引用旧名，升 phosh/stevia 当天必须同批改（`archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md` §B5）。

### R4 固件与引导链：清单化优先（P3）

- **R4.1 建 `versions/firmware-manifest.tsv`**：`path | sha256 | 大小 | 来源（Android 分区/路径 or 上游 tag+commit）| 注入日期 | 可替换性（上游有/vendor-only）`。判据 = 设备现盘每个文件都能在表里查到，反向每条表项在盘上存在（双向闸）。
- **R4.2 分两类处理**：
  - **上游有**（ADSP/CDSP/GPU gen80000）：跟 linux-firmware tag 快照（现 tag `20261124`，ADSP 有 2026-11-24 更新）；**换前留原件目录**，换后 `remoteproc stop/start` + 音频/触觉/fastrpc 回归（注意 PITFALLS #773：`remoteproc stop` 曾触发整机复位，按该条流程做）。
  - **vendor-only**（PEACH 目录、`tmel_peach_20.elf`、Lenovo tplg、awinic 功放/触觉、novatek 触屏、`vpu35_p4.mbn` 裸名）：表里标 `vendor-only`，**不随对齐动作更换**；上游化路径 = 向 linux-firmware 提 PR（按 §7 投递口径逐件走）。
- **R4.3 引导链脚本化**：内核升级的连带固定为四件（模块树整套 `/lib/modules/<UTS>` 部署 / `boot.img` 重打 + `--selftest` / AVB 自签 / manifest 记账），包进 R1.1 的 `verify` 与一个 `scripts/deploy-kernel-b.sh`（若已存在则补 `--check`）。

---

## 3.5 用户裁决（2026-11-29，本节压过上面所有「待裁」字样）

| 项 | 裁决 | 落地动作 |
|---|---|---|
| P5 内核长期基线 | ~~**落 LTS**（日常 7.2.y + 主线 worktree 旁挂做上游化）~~ **2026-11-29 晚用户更正**：**日常开发走最新内核**（当前 = latest stable 点版本），**LTS 只在往 Mobian 提 MR 时切换并验证一次**；LTS 不是日常基线 | 日常 = 7.3.6 重放补齐（Image/modules/零写盘上机）；Mobian MR = `archive/20261219-reports-old/kernel-lts-replay-20261129.md`（7.2.15 重放，仅在 MR 前验证） |
| R3 用户态路线 | **走 B：尽量能升就升**（gsd 49 / schemas / phosh 0.59 / stevia 0.59 / phoc 0.59 逐个上） | `reports/phosh059-stage-*.md`、`archive/20261219-reports-old/phosh-059-build-20261129.md`、`archive/20261219-reports-old/stevia-059-build-20261129.md`、`archive/20261219-reports-old/phoc-059-device-bundle-20261129.md` |
| droidloom 54 换系统镜像 | **允许**（安卓侧无用户数据） | `scripts/droidloom-54-upgrade.sh`、`archive/20261219-reports-old/droidloom-54-pkg-prep-20261129.md` |

## 4. 优先级与工作量（建议执行顺序）

| 序 | 动作 | 值 | 成本 | 需设备 |
|---|---|---|---|---|
| P0 | gmobile 0.7.5 + elden 条目上机 | 桌面栈第 1 级清零 | 已完成（本轮） | 是（已完成） |
| **P1** | **R1.0 重建可重放资产 + 三个 replay 脚本** | 解开「内核无法对齐」的根结，一次投入长期复用 | 1–2 人日 + 1 次夜间全量编 | 否 |
| P2 | stevia pipe completer 实验 → stevia 0.59 决策 | 桌面栈第 2 级；同时决定 RIME 597 行去留 | 0.5–1 人日 | 否 |
| P3 | `versions/firmware-manifest.tsv` + `scripts/firmware-audit.sh` | 固件从「黑盒手工」变可审计 | 0.5 人日（纯只读采集） | 是（只读） |
| P4 | phosh 0.59 前置评估（gsd 49 能否在 trixie 库上编） | 决定「等 forky」还是「自建 gsd」 | 0.5 人日 | 否 |
| P5 | ~~内核长期基线落 LTS~~ **已裁：日常走最新，LTS 仅 Mobian MR 期验证** ⇒ 动作改为「7.3.6 重放补齐 + 每次 MR 前跑一次 LTS 验证」 | 日常不被 LTS 拖住；MR 期仍符合 Mobian LTS 要求 | 7.3.6 一次全量编（复用 P1 资产） | 否（日常）/ 是（仅上机验证） |

---

## 5. 判据与自证（每层一个门，且门必须能红）

| 层 | 门（脚本） | 判据 | 阴性对照（证明会红） |
|---|---|---|---|
| 内核 | `scripts/kernel-replay.sh verify` | `git fsck` 无断链 + dtbs_check 0 诊断 + .ko 数 = 在机 + selftest 过 + QEMU smoke 过 | 故意删 payload 中 1 个补丁 ⇒ dtbs_check/模块数判红 |
| 用户态 | `scripts/ime-single-stack.sh --check`、`scripts/deploy-desktop-shell.sh --check` | C1–C9 全绿 + MISS=0 + `systemctl --failed` 空 | 装回 0.46 原件 ⇒ 判据应报差异（历史已实测） |
| 固件 | `scripts/firmware-audit.sh --check`（待建） | manifest ↔ 盘上双向零差异 + 上游可替换项版本表 | 手动改一个文件 sha ⇒ 判红 |
| 发行版 | `apt list --upgradable` + `sysroot-trixie.lock`（已有 `check-doctor §35`） | 0 待升级 / lock 双向一致 | 已实测（删 lock 行 ⇒ 红） |

---

## 6. 明确不做（边界，写死以免被"对齐"绑架）

- **不追 `-next`**：快照每天变，无法复现；只在我们需要某上游件落地时作一次性证据。
- **不用 `git merge` 把上游 tag 合进下游 fork**：会产生不可复现历史（`build/daily` 断链的教训），payload 一律走 patch 序列。
- **不为「对齐」把实验性 DT（Q24 H2/FIX-1 一类）带进日常核**（SKILL Pitfall）。
- **不整机换发行版**（除 forky 迁移演练）；**不在 R1 未落 LTS 前启动 Mobian 主线**。
- **不为了版本号好看而升级**：每次升级必须有一个「解某个具体阻塞或拿某个具体上游修复」的理由，写进台账。

---

## 7. 台账与后续

- 任务行：`TASKS/NEXT.md` **T61**（本路线 + 四层盘点）、**T62**（gmobile 0.7.5 上机结果）。
- 事实底稿：`reports/align-{kernel,userland,firmware}-inventory-20261129.md`。
- 下一步（可按 P 序直接派发）：P1 建 `scripts/kernel-replay.sh` + 重建资产（夜间窗）；P2 视本轮 pipe completer 实验结论定 stevia；P3 固件 manifest。
