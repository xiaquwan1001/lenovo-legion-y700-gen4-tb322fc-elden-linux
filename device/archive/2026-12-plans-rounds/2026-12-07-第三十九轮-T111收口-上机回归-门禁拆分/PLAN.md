# PLAN: 2026-12-07 第三十九轮 — T111 收口 / 上机回归 / 门禁拆分

> 生成器：`scripts/round-new.sh`（骨架）；判据已逐条填写（见 §1 与 `gates/*.sh`）。
> 本轮需求口径（pi-auto 项目 prompt）：**可以上机；不要发邮件；一个子代理用于拆分门禁**。
> ⇒ 零外发（不碰 `SEND.sh --send`、`send-approval`、`mailctl` 实发路径）；设备只做**非破坏性**动作（只读 + 截图 + 一次唤醒）；
> 子代理**只派 1 个**，任务 = 本轮门禁的拆分与自证（`gates/<lane>.sh` 形态 + 阴性对照）。

## 0. 开工实测（父代理）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | `61bdf090ac`（2026-12-06 23:03），**工作区非 clean** = 第三十七轮类 C 落地件未提交 | `git log --oneline -1`、`git status --short` |
| 设备 | 在线 Linux，`7.3.6-debug-vk189-suspend-ga6726a2def8f`；屏幕 **DPMS Off**（首跑回归抓不到帧） | `scripts/device-ctl who` |
| bot-review | **rc=2 / 未核 1 / 未投递 24 / 未处理 0** | `python3 scripts/bot-review-check.py --series-dir patches/upstream --offline` |
| 资源 | 本轮无编译、无大内存任务 ⇒ 不取 build-slot / mem-slot | — |

## 1. lane 表

| lane | 角色 | 文件边界 | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| a | 父代理 | `patches/upstream/v4l2-compliance-iris-20261127/V3-SEND.md` + `reports/t111-close-r39-20261207.md` | `bash .pi/plans/2026-12-07-第三十九轮-T111收口-上机回归-门禁拆分/gate.sh --lane a` | — | 无 |
| b | 父代理 | `scripts/device-regression.sh` + `reports/device-regression-r39-20261207.md` + `out/device-regression/20261207-*` | `…/gate.sh --lane b` | 设备串行（`device-ctl` 锁） | 无 |
| c | **唯一子代理** | `gates/**`、`gate.monolith.sh`、`gate.sh`、`gate-proof/**` | `…/gate.sh --lane c` | a、b 的判据已填 | 无 |

**lane 内容与判据**

- **a｜T111 收口**：`v4l2-compliance-iris-20261127` 的假 MID 占位串（`V3-SEND.md` §6，`2026…-xiaqinghuan@…`）修掉 —— 它是人话占位串，
  被 `patch_mids()` 当候选 MID ⇒ lore 404 ⇒ 恒「未核」⇒ 全树 `rc=2`。判据 = ① `--offline` 摘要 `未核 0` 且 rc=0；
  ② 该系列 `patch_mids()` 不再产出含 `…` 的候选；③ 阴性对照 = 临时目录写回占位串 ⇒ 未核 ≥1 / rc=2。**不改工具口径**（T111 验收第 3 条）。
- **b｜上机回归**：`device-regression.sh` quick 10 项 + G1-39 持久化只读读数 + droidloom 现态；顺带修 `c_screenshot()` 的重定向错误泄漏
  （grab 失败时 `wc -c <"$shot"` 的 shell 错误打穿 stderr）。判据 = ① 报告含 `9 PASS / 0 FAIL / 1 SKIP`、G1-39 四项读数、`Android is ready`；
  ② `--selftest` rc=0；③ 旧 `wc -c <"$shot" 2>/dev/null || echo 0` 形态不再存在。
- **c｜门禁拆分与自证**：把本轮单体门禁拆成 `gates/_common.sh` + `gates/<lane>.sh` + 薄调度器（退出码 0/1/2 契约不变），
  并给每条 lane 造一条「故意造坏 ⇒ 必须红」的阴性对照。判据 = ① `round-gate-split.sh --check` rc=0；② `gate.sh --list` = `a b c`、
  非法 lane ⇒ rc=2；③ 删 `gates/b.sh` 的临时副本 ⇒ `--check` rc=1。

## 2. 不改动声明

- 各 lane 不碰领域层 SSOT（`INDEX.md`/`TASKS/README.md`/`TASKS/UPSTREAM.md`）；父代理收口时统一同步。
- 设备动作一律串行（`scripts/device-ctl` 内部 `device-lock`），不并行上机；**白名单** = 只读命令 + `device-ctl grab` +
  `/usr/local/bin/elden-wake`（一次微小指针移动）。**不**改 boot/槽位/系统件、**不**重启、**不**改真实网络配置。
- 外发一律不做（本轮零外发，含 issue/MR 评论）。
- 任何 lane 都不 `git commit` / `git add`（父代理收尾统一提交）。

## 3. 复核安排（全局规则 7：不压 L0）

| 产出 lane | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| a | 父代理（L0 四锚点） | 独立重跑 `gate.sh --lane a` + 手跑一次 `--offline` | 退出码 + `未核` 数字 |
| b | 父代理（L0 四锚点） | 独立重跑 `gate.sh --lane b` + 抽查 `out/device-regression/<ts>/` 原始件 | 退出码 + PASS/FAIL/SKIP |
| c | 父代理（L0 四锚点） | 独立重跑 `gate.sh --lane c` 与 `--all`、独立重做一次「删 gates/b.sh ⇒ 红」 | 退出码 + 阴性对照读数 |

**阴性对照（门必须会红）**：未填判据时必须红（生成器已保证）；填完后每条 lane 各有一条 `X` 分支故意造坏 ⇒ 必须红。

## 4. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-07 06:0x | — | 骨架生成 | `scripts/round-new.sh` |
| 2026-12-07 06:1x | a | 假 MID 修文档、**不改工具**（工具行为正确：看到像 MID 的串就该求证） | `TASKS/next/T111.md` 验收第 3 条 |
| 2026-12-07 06:2x | b | 首跑 2 FAIL 判「屏熄」不判「桌面坏」；唤醒后复跑转绿，不记回归 | `device-ctl` 错误原话 `#464 DPMS Off` |
| 2026-12-07 06:2x | b | 顺手修 `c_screenshot()` 重定向泄漏（行为不变，只去掉误导性 stderr） | 首跑 stderr 实测 |

## 5. 结果（2026-12-07 06:5x 收口）

| lane | 结果 | 关键读数 |
|---|---|---|
| a | **T111 结项** | 全树 `bot-review-check` **rc=2 → rc=0**；`未核 1 → 0`、未投递 24（自述不计 rc）、未处理 0；离线+联网两次实跑一致；`--selftest` 88/88 未改口径 |
| b | **上机回归绿** | `device-regression.sh` **9 PASS / 0 FAIL / 1 SKIP**（rc=0）；首跑 2 FAIL 定因 = 屏 DPMS Off（唤醒后转绿）；G1-39 四项读数全绿（`tcp_mtu_probing=1` / `mtu 1400` / dispatcher 在位 / `problems=0`）；droidloom `Android is ready` |
| c | **门禁拆分绿** | `round-gate-split selftest 20/20`、`--write` rc=0、`--check` rc=0、`--list` = a b c、`--all` rc=0、删入口阴性对照 rc=1；父代理独立复跑一致 |

- 门禁：`gate.sh --all` **rc=0 / 14 ok / 0 FAIL**（连跑 3 次一致）。日志临时文件已改 `$$` 唯一名（PITFALLS #863：并发跑同一轮门会互相覆盖 `/tmp` 固定名日志，曾造成一次 `48/49` 假红）。
- 收尾门：`check-doctor` **FAIL=0 / WARN=19**、`docs-health` **0/0/0**、`reports-orphan-check` **0 孤儿**、`check-progress-counts` G1 36/38 · G2 10/13。
- 同轮额外修 §49 A4 常态假红（改三态 + A5 夹具标定），详见 `TASKS/sessions/2026-12-07-第三十九轮.md` §4.1。
- 零外发、零设备写入（仅只读 + 一次唤醒屏 + 一次 `device-ctl grab`）。
