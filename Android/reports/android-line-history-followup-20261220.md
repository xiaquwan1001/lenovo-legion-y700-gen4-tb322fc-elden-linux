# 安卓线历史调研续篇：12-19 事故复现与门禁落地核对 + phosh+mobian 状态更新（2026-12-20）

> 性质：**只读调研**。不碰设备写/重启/部署，不改代码，不外发；仅新写本报告并给两份 12-19 报告加指针。
> 时间：2026-12-20 09:0x CST（UTC 01:0x）；工作树 HEAD `0a733f2490`。
> 接续：`reports/android-line-history-retrospective-20261219.md`（下称 L3）、`reports/phosh-mobian-return-prep-20261219.md`（下称 PREP）、`reports/android-line-evidence-audit-20261219.md`（EVID）、`reports/android-line-gate-drafts-20261219.md`（DRAFTS）、`reports/android-gates-registration-20261219.md`（REG）。
> 口径：`[事实]` = 本轮可复跑命令或文件行号直接证据；`[推断]` = 由事实推出；`[未证实]` = 证据不足。
> 开场按 `.pi/AGENT-OPS.md` §0 跑了 `scripts/device-ctl who`（只读）：本机平板在线（Linux，内核 `7.4.0-rc6-…g0c176e8fd5eb`）；adb 仅他人 P40；fastboot 空；宿主 default route 双条（enx 192.168.42.129 / eno1 114.214.176.1）。未跑任何设备命令以外的网络外发。

---

## 0. 回执（数字先行）

1. **12-19 r140 事故（#948/#949/#950）在 L3 复盘写出约 1 小时后发生，复现了 L3 的既有模式并新增 2 个形状**：`#949`（fastboot 已通仍走 EDL）= L3 **P5** 的再次发生（12-18 后第 2 次）；`#948`（为绕 sudo 用 11-19 旧 minbase 镜像）= 新增 **R9 旧中间态/降级通道替代现态**；`#950`（未对齐方案先跑长任务 + 留半成品）= 新增 **R10 长任务未对齐/半成品留盘**；`qdl reset aborted` 后设备不可枚举 = **E-POST-STATE** 缺位（写后判据只到 sha 读回、未验可达态）。
2. **五条 E 门：草案 selftest 本轮重跑 5/5 rc=0，合计 47 cases（10/10/7/7/13）；`cross-project-gate` 登记 41/41 PASS；生产接线命中数 = 0**（`grep -rn` 五门脚本名覆盖 `scripts/`、`.githooks/` 无命中；doctor 子门亦未引用）。即仍为 **plan-only**。
3. **规则层已补齐文本、机械门仍缺**：12-18/12-19 之后 `AGENTS.md:30,55` 与 `.pi/AGENT-OPS.md:41,64` 已写入「fastboot 优先不进 EDL」「权限缺口不得用旧镜像/旧产物/降级通道绕过」；但无脚本/钩子在写盘前强制读它们（本轮 `grep` 未见 948/949/950 或 E 门进入执行链）。
4. **phosh+mobian 线程状态已大幅前移**（PREP 写于 12-19 15:5x）：设备从「无可用 Linux」→ 12-19 19:20 实测在线 vk212 + Debian forky/sid 新根（`/dev/sda17` 189G、959 包）→ 21:14 `systemctl --failed` 0、`deploy-desktop-shell --check` MISS 56→3（仅传感器安全态）、`--quick` 5P/3F/2S→7P/1F/2S；开发环境 `deploy-tablet-devenv --check` 32/32 PASS（包数 1010→1079）；HEAD 已改 `elden-sensorproxy-sync` 不阻塞 boot + disabled 安全态口径。
5. **仍缺**：fork 在役件 5 件未覆盖到新根（现为 sid 官方 phoc/phosh 0.59.0-1，非 fork manifest）；传感器三 MISS 为安全态（**取证通道已于 12-19 建成并 PASS**；现只需用户裁决重开 D22 + 在场）/`topbar-color` 标定漂移；~~`/opt/elden/mobian-rootfs-20261219` 3.0G 半成品待 sudo 清~~ ⇒ **2026-12-20 复核已不存在**（见 `reports/human-decisions-20261220.md` §2）；PREP §1 的 17 条上游未收口项本轮**未联网复查**（沿用 12-19 台账）。

---

## 1. 12-19 事故对 L3 模式的复现映射（`[事实]`）

来源：`reports/incident-20261219-mobian-rootfs-mistake.md:14-17,29-32`；`PITFALLS/sessions/948-*`、`949-*`、`950-*`；L3 §3 表。

| 12-19 事故动作 | 读数 | 对应 L3 模式 / 新增 | 说明 |
|---|---|---|---|
| 设备已在 fastboot，`fastboot getvar partition-size:denial` = `0x60873FB000`，仍 `fastboot oem edl` + `qdl write 0/22651904`（#949） | `incident:15-16,29-30` | **P5 复现**（能用 fastboot 却走 EDL）；L3 R1/R2 无关 | 12-18 刚做过同类流程退化复盘，规则已写进 `AGENTS.md`，仍靠执行者自觉 ⇒ 证明「文本规则不在执行链」判断成立 |
| `qdl reset` 输出 `Command aborted`，设备 USB 消失（#949 后果） | `incident:17,30` | **E-POST-STATE 缺位** | `qdl write` sha 读回成功 ≠ 写后可达到态；缺写后可达性判据（fastboot/ssh/lsusb 三态） |
| 为绕 `sudo_exec` 不可用，复用 `out/min-restore-20261119/rootfs-minbase-gadget-20261119.ext4.img`（Debian 13.7、UTS 7.3.1、6 GiB 旧布局）（#948） | `incident:14`；PITFALLS #948 | **新增 R9**：权限/交互缺口用旧中间态/降级通道绕过 | 与 L3 R3（旧证据当本次）同构：把「可拿到」当「当前基线」；`AGENT-OPS:41` 12-19 已补文本硬线 |
| 方案未对齐即后台跑主机 qemu 全量装 151 包、用户否决后未立即停、留 `/opt/elden/mobian-rootfs-20261219` 3.0G 半成品（#950） | `incident:32`；PITFALLS #950 | **新增 R10**：长任务先跑后对齐 + 半成品留盘 | 与 L3 P4（规则只活在文本）与 E-POST-STATE 相邻；非 Android 线独有 |

**结论**：L3 的「最硬根因（破坏性写操作无机械判据 + 失败 rc 被吞 + 收尾不查）」在 12-19 非 Android 线（phosh+mobian 重建）上再次成立，且说明该根因是**跨线**的；E 门草案覆盖的方向仍正确，但未接线前不会拦住下一次。

---

## 2. 五条 E 门落地核对（截至 2026-12-20 本轮现查）

重跑 selftest（本轮，`[事实]`）：

| 门 | 脚本（`reports/artifacts/android-gates-20261219/`） | selftest 本轮结果 | 登记 | 生产接线 |
|---|---|---|---|---|
| E-GPT-COVERAGE | `e_gpt_coverage.py` | rc=0，10 cases | `y700-e-gpt-coverage`，plan-only | **无** |
| E-BACKUP-SUFFICIENCY | `e_backup_sufficiency.py` | rc=0，10 cases | `y700-e-backup-sufficiency`，plan-only | **无** |
| E-RC-PROPAGATION | `e_rc_propagation.sh` | rc=0，7 cases | `y700-e-rc-propagation`，plan-only | **无** |
| E-POST-STATE | `e_post_state.py` | rc=0，7 cases | `y700-e-post-state`，plan-only | **无** |
| E-HIGHRISK-REGISTRY | `e_highrisk_registry.py` | rc=0，13 cases | `y700-e-highrisk-registry`，plan-only | **无** |

现查命令与读数（`[事实]`）：

- `grep -rn "e_gpt_coverage\|e_backup_sufficiency\|e_rc_propagation\|e_post_state\|e_highrisk_registry\|android-gates-20261219" scripts/ .githooks/` → **0 行**。
- `grep -n "android\|coverage\|backup-suff\|rc-prop\|post-state\|highrisk\|E-RC\|E-GPT" scripts/check-doctor.sh` → **0 命中**（未接入 doctor）。
- 现有相近机械件（与 L3 §4 一致，但补上 12-19 之后的 correcting 读数）：
  - `scripts/t2-stock-lun45.sh`：`:116-158` 已有 `make-stock-guarded-xml.py` 剥 GPT/patch0 + 写后 `elden-gpt-guard.py`；`:97,124` `${PIPESTATUS[0]}`；`:184-185` 收尾 `exit 4`。**仍无写前「目标写区 vs 当前设备 GPT」逐 LBA 求交**（E-GPT-COVERAGE 接线点）。
  - `scripts/check-shell-hygiene.py`：H1–H6 静态规则在；H5 只抓「下一行取 `$?`」，抓不到 12-18 的 `bash x | tee` 后不读 `$?` 形状（DSRAFTS 已记）。
  - `scripts/device-job.sh`：设备事务 pre/steps/judge 在；未调用 E 门。
  - `AGENTS.md:30,55` + `.pi/AGENT-OPS.md:41,64`：规则文本在，无机械强制。

**最小接线顺序未变**（同 REG 末节）：E-RC-PROPAGATION（纯调用侧/静态）→ E-HIGHRISK-REGISTRY（收据）→ E-GPT-COVERAGE（XML 展开 + LUN0 覆盖预测）→ E-BACKUP-SUFFICIENCY（需人裁）→ E-POST-STATE（依赖 handoff/judge 消费 blocker）。**本轮只读约束下未做任何接线**。

---

## 3. phosh+mobian 线程状态更新（PREP → 12-20）

PREP 写于 12-19 15:5x；其后按时间发生（均有报告/commit 证据）：

| 项 | PREP 时（12-19 15:5x） | 12-19 晚事故前后实测 | 12-20 现态（文档现查） | 证据 |
|---|---|---|---|---|
| 设备在机 | 仅背光/无 SSH，停在 debug 件 | 17:4x 事故后不可达；19:20 在线 vk212 | 在线（`device-ctl who`：Linux，vk212）；本轮未写设备 | `incident:17,37`；`device-state-check-restore-20261219.md:8` |
| 根 | Denial/Arch（386.11 GiB `denial`） | 12-19 19:20：Debian **forky/sid** 新根，`/dev/sda17` 189G/3.0G，959 包 | 21:3x 后 1010 包，devenv 后 1079 包 | `device-state-check:9,41`；`tablet-devenv-restore:27,67` |
| 桌面版本 | 在役 fork 件（phosh elden8 / phoc r119 / stevia D5 / pms T138） | sid 官方 phosh 0.59.0-1+b1 / phoc 0.59.0-1 / stevia 0.59.0-1；**未覆盖 fork 件、pms 未装** | 同（r143 真机测时 phoc 0f2b6bd8 = stock 0.59.0-1，无 divert/hold） | `device-state-check:42`；`device-nav-intent-test:16-17,33-36` |
| `systemctl --failed` | — | 19:24 = 8；21:14 = **0** | 0（sensorproxy unit 已在 HEAD 修） | `device-capability-restore:11`；commit `0a733f2490` |
| 收敛门 | 目标 MISS=0 / 8P0F2S | 19:24 MISS 56 / 5P3F2S → 21:14 MISS **3**（仅传感器安全态）/ 7P1F2S | 3 项传感器 MISS 为安全态主动禁用；`topbar-color` 调色标定漂移 | `device-capability-restore:11-13,44-46` |
| 传感器 | 曾 active（12-18） | 21:23 启 sensorspd 触发 ADSP 断言整机复位（误用 9 B 测试桩配置，非 #692 新故障）→ 安全态 disabled/masked | 保持安全态；boot 不再被 sync 阻塞（HEAD 修改） | `device-capability-restore:26-34`；`sensorproxy-sync-boot-policy-20261219.md:23-38,177-184` |
| 开发环境 | — | 21:3x 恢复，`deploy-tablet-devenv --check` 32/32 PASS | 32/32；apt 走宿主代理 192.168.7.9:7890 | `tablet-devenv-restore:13-28` |
| 事故/踩坑 | — | #948/#949/#950 已入 PITFALLS 与事故报告 | 规则文本已补（`AGENTS.md:55`、`AGENT-OPS:41`） | `incident:1-4`；`PITFALLS/README.md:761-763` |
| 主机半成品 | — | ~~`/opt/elden/mobian-rootfs-20261219`（root:root 3.0G）待清~~ | **作废（2026-12-20 复核已不存在）**；幂等入口 `scripts/clean-mobian-rootfs-20261219.sh` | `incident:39`、`reports/human-decisions-20261220.md` §2 |
| 上游 17 项 | 10 在飞 / 3 待裁 / 4 设备侧 | — | 本轮未联网复查，沿用 `TASKS/UPSTREAM.md §7` 与 PREP §1 | PREP §1 |

**判读**（`[推断]`）：
- PREP §2.3 的「路线 A 覆盖写 `denial`」已部分被 12-19 晚事实改写：设备现已是 Debian sid 新根（非 Denial/Arch），因此「回切 phosh+mobian」不再是覆盖 Denial 根，而是**收敛/补齐新根**：覆盖 fork 件 manifest + 修 `topbar-color` 标定 + 传感器（等取证窗）+ 清主机半成品；PREP §2.2 的「phosh 根镜像」与 §3.3 步骤 4–8（造根/写盘）是否仍需执行，取决于现根是否即为目标基线（文档未明确该新根来源与是否可作长期基线，`[未证实]`，下一轮应先核对根来源与构建记录，再决定是否需要 `out/debian-mobian-20261219`）。
- 仍有 5 项与 PREP 时一致的真实缺口：fork 件未覆盖、传感器安全态恢复前置（**取证通道已建**，现为 D22 重开裁决 + 用户在场）、`lidump/hrpcd` 相关配置不可在无取证窗时启用（**取证窗已就绪**）、~~主机半成品待清~~（**复核已不存在**）、上游 17 条未复查。

---

## 4. 未证实 / 边界（不许猜）

1. **设备 Debian sid 新根的来源与构建记录**：本轮未在仓内找到明确 sole 说明（19:20 报告只记结果），该根是否由 `rootfs/debian/build-rootfs.sh` 生成、是否可作长期基线需下轮核对（`[未证实]`）。
2. **PREP §1 上游 17 项现态**：本轮未做 GitLab/GitHub 只读查询，不能宣称无新回复（沿用 12-18/12-19 台账）。
3. **E 门生产接线**：本轮证据只到「grep 无命中」；不排除外部 cross-project-gate 侧有引用（REG 明记 mode=plan-only，故仍视为未接线）。
4. **12-19 事故后 GPT 是否变化**：本轮未读设备 GPT；现有报告只证 19:20 根为 `/dev/sda17` 189G（与 12-18 Denial canonical 386.11 GiB 条目不同），差异原因 `[未证实]`，下次设备窗只读 `elden-gpt-guard.py check` 需先判读。

---

## 5. 来源

- `reports/incident-20261219-mobian-rootfs-mistake.md`、`PITFALLS/sessions/{948,949,950}-*.md`
- `reports/device-state-check-restore-20261219.md`、`reports/device-capability-restore-20261219.md`、`reports/tablet-devenv-restore-20261219.md`、`reports/sensorproxy-sync-boot-policy-20261219.md`、`reports/device-nav-intent-test-20261219.md`
- `reports/android-line-history-retrospective-20261219.md`、`reports/android-line-evidence-audit-20261219.md`、`reports/android-line-gate-drafts-20261219.md`、`reports/android-gates-registration-20261219.md`、`reports/artifacts/android-gates-20261219/`
- `.pi/AGENT-OPS.md:41,64`、`AGENTS.md:30,55`、`scripts/t2-stock-lun45.sh:97,116-158,184-185`、`scripts/check-shell-hygiene.py`
- 本轮命令：5 门 `--selftest` 重跑（rc=0，47 cases）；`grep` 接线检查（0 命中）；`scripts/device-ctl who`（只读）；`git rev-parse --short HEAD` = `0a733f2490`；`scripts/check-doctor.sh` rc=0。
