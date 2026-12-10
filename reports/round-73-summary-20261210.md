# 第七十三轮 一页读数（2026-12-10，6 lane + 1 补派，零外发）

> 派单 = `.pi/plans/2026-12-10-第七十三轮/{PLAN.md,gate.sh}`；用户交办逐字见 PLAN 首行。
> 收口门 = `gate.sh --all` = **PASS=58 FAIL=0 SKIP=1**（SKIP = 「未 push」离线不可证，由 L0 用 `ls-remote` 核）；
> `check-doctor` **FAIL=0**；本轮 **零外发**（邮件/MR/issue 全零）、**零推仓**、**零设备写入**。

## 0 用户点名的五件事 → 结论

| # | 事项 | 结论 | 读数出处 |
|---|---|---|---|
| 1 | **Mobian 上游动向** | per-device 分支已整体迁 **7.3**（4 个 SoC 到 **7.3.8**，12-06/07；7.2 线停 11-01/02）；新设备 `milos` 走「新切 `mobian-<soc>-7.3` + `wip/<user>/7.3-<soc>` + draft MR（`!65`）」；**形态 = quilt + 4 层 fragment**（`Source: linux-7.3-<soc>`、目标分支不含 `debian/`）。issue **#61 仍零回复 6 天**。我们已把「7.3 rebase」与「quilt 化」两件都做实（见下两行） | `reports/mobian-upstream-survey-r73-20261210.md` |
| 1b | 迁移可做性 | 树内分支 `wip/mobian-sm8750-7.3`（base **`upstream/7.3.8` = `5c986616`**，6 枚提交全重放、**8 处冲突逐条裁决**）⇒ `183 files +40710 −655`（7.2 期 184/41197/719） | `reports/mobian-7.3-rebase-preflight-r73-20261210.md` |
| 1c | quilt 化 | `debian/` 脚手架（`Source: linux-7.3-sm8750`、`config/sm8750.config` 660 行）+ **11 枚 quilt patch**；硬判据 = 干净 `upstream/7.3.8` 树按 series 打完后与分支**非 debian 路径 0 差异**（`77decb3f…` vs `b18ebb72…`，L0 独立复跑） | `reports/mobian-7.3-quilt-pack-r73-20261210.md` |
| 2 | **Pipeline #1161145 failed** | **陈旧件，无需动作**：那是旧 sha `ba689419f4` 的 `commit-log-check`（错误原文「Commit description … should be properly Capitalized」，r70 已修）；当前 MR 头 `aed8d787f6` / 管线 **1161994** = 18 success、0 failed、2 manual。`abi-compliance-checker` 虽 `manual+allow_failure:false`，但**不阻塞合并**（本项目最近 5 个已合 MR 的管线状态全是 `manual`，`!2007` 建管线 8 秒后被合）⇒ **不 play** | `reports/phosh-pipeline-r73-20261210.md` |
| 3 | **上一轮「T114 要上游化」的草案** | 成品包已备好：补丁 **+91/−3**（`cursor.c` + `input-method-relay.{c,h}`）、issue 正文 27 行、MR 正文 28 行、`SEND-PLAN.md`。L0 复核 = 被改文件与 `v0.59.0` **逐字节相同**、`patch --dry-run` 全过、引用 `#409`/`#430` **真实同题**、三态 MR **无同修法**、编译用阴性对照证明「失败来自环境 wlroots 头，不是补丁」 | `reports/phoc-t114-upstream-r73-20261210.md` |
| 4 | **邮件 I/O** | **无新的我方线程来信**（1159 封；关键词最新命中仍 12-08 那批）；12-10 只 1 封实发（B14 `01:14:13Z`）⇒ 今日名额已用，本轮零外发。逐日频门 12-11…12-21 现跑：**除 12-15 外全 rc=0**（12-15 的 `B17` 今天跑 rc=1 是**时钟口径**，`--date` 不移动节奏层 `now`；按 12-15 判定日复算 rc=0）。aw88461 整包齐备度 = 只差 `BASELINE.tsv` + `SEND.sh` + 放行 | `reports/d10-monitor-r73-20261210.md` |
| 5 | **其他待办** | T120（外接鼠标拖不动抽屉）**部分修**：展开态 `drag_mode=NONE` 降级删掉（**+5/−7**，718/718 编译 PASS），未部署；「放宽折叠态 15 px 把手」经几何复算是**无效路径**（surface 只有 15 px 在屏），顶栏抽屉/Esc/Alt+F4 仍未修。T115 剩 H34 人肉门。T124（GPU 挂死）需 ≥30 min 真实使用守候，本轮未开 lane | `reports/phosh-t120-drag-r73-20261210.md`、`TASKS/next/T120.md` |

## 1 本轮新增/变化的判据与坑

- **`send-rate.py --date` 不移动节奏层 `now`**：`scripts/send-rate.py:721` 是 `now = datetime.now(timezone.utc)`，`--date` 只作用于「同一 UTC 日 ≤1 次」与 reply 按地址计数 ⇒ 用 `--date` 预演「未来某天」会得到假红。复算脚本 = `out/mail-r73/repro-pace-asof.py`。
- **salsa 上 `v7.3.8` 不存在**：7.3.8 的唯一 tag 是 **`upstream/7.3.8` = `5c986616`**（`upstream/*` 是 tag 不是 branch，`branches?search=upstream` = 0 条）。
- **共享 phosh 树被并发 lane 还原**（r73 lane f 撞到两次）：需要稳定基线时用私有副本（`rsync` 同基线 + `patch -p1`），别在共享树上长时间驻留改动。
- **chroot 构建的编译错误会被 `tail -20` 吃掉**：定位单文件编译错误时，用 `compile_commands.json` 里那条命令改写（`-I/usr` → `-I<chroot>/usr`，`QEMU_LD_PREFIX=<chroot>`）在宿主跑，才能看到真错误。

## 2 本轮没做的事（照实说）

- **零外发**：T114 的上游 issue/MR、Mobian issue #61 追评、aw88461 回信/补丁 —— 全部只备料，等 `TASKS/HUMAN.md` 的 H25 / H35 与 §7 放行口径。
- **零推仓**：`wip/mobian-sm8750-7.3` 只在本机工作树；salsa fork 未新增分支。
- **T120 未部署**、**T118(4b)** 未部署、**T124** 未守候、**T122** 待用户裁定是否立项。

## 3 第七十三轮续（10 日 17:00–18:30，OSK 事件收口 + 设备回退）

| 事项 | 结论 | 读数出处 |
|---|---|---|
| **phoc issue #436 的 A/B/C 三面实测** | 发行版原件 `0f2b6bd8` **不复现**（拖拽期 Visible 恒 false，稠密采样 0）；T98 `82c0c595` **复现**（采样 8、drag-end true）；T114 `345d1e64` **不复现**（0）。A 面「收起后再点文本区」= **能请回**（true）⇒ 窄缺口也不成立 | `reports/osk-repro-stock-r73-20261210.md`（含设备重启时刻与每面 sha）；驱动 `scripts/osk-face-run.sh`；原始 `out/osk-r73-manual/{A,B,C}/` |
| **前三封 aw88461 回信** | 已实发（07:38–07:39Z），lore `linux-sound` 三封均在档 | `patches/upstream/aw88461-followup-20261210/SENT.md` |
| **12-11 发信窗口预演** | 用固定时钟跑 `send-rate`（`out/mail-r73/sim-now-sendrate.py`）：按 **12-11T00:05Z** 判 = **9 键全 clear、rc=0**；今天 12-10 判是 7 键 BLOCKED（当日已发 3 封 reply-marco）。定时器 `pi-auto-aw88461-send-1211` 在（12-11 08:05 CST） | 同左脚本 `--check --from-send-sh …/SEND.sh` |
| **baseline 持久化** | `/tmp/r73-aw88461-base`（1.9 G，`f8943fa8851c`，dirty=0）→ **`~/elden-cache/src/sound-for-7.5`**（rsync 校验 rc=0） | `out/r73-persist-sound-for-7.5.log` |
| **T120 决策 = 回滚 elden6** | T120 补丁判**死代码**（展开态走不到 HANDLE 分支）⇒ `dpkg -i` elden6 两枚 + `apt-mark hold` 四包；现态：phosh/phosh-common=`+b1+elden6`（`/usr/libexec/phosh`=`aadd2167`）、phoc=`345d1e64`（T114）、stevia `0.59.0-1`，`dpkg -V` 空，会话 phoc 200404/phosh 200556 | `TASKS/next/T120.md` 末节 |
| **设备侧两连坑（新坑）** | ① root 建 fifo = 0644 ⇒ 会话用户写入 EACCES，tap/drag 全空操作；② uinput 重建复用 event9 ⇒ 旧 phoc 抱死 inode。变成 `PITFALLS #893` | `PITFALLS/sessions/893-…md`、`out/osk-repro-r73/session-restarts.log` |
| **收尾门** | `check-doctor` **FAIL=0**（WARN 21，存量 C 类）；`reports-orphan-check` 100%（2 篇新报告已补指针）；`scripts/README.md`/`reports/README.md` 已重生成 | — |

**未做/等用户一句**：`#436` 的撤回式回帖（稿 = `out/gitlab-r73-phoc/reply-guidog-draft-v3.md`，含 A/B/C 读数）—— 属撤回性质的外发，按任务书**发前问用户**；窄 issue 已判不立项（草稿 `narrow-issue-draft.md` 顶部已标作废）。
