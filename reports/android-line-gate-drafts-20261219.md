# 安卓线五条 E 门：最小可评审草案（2026-12-19）

> 性质：**纯主机侧只读核对 + 新写草案**。不改现有 `scripts/` / `.githooks` / `scripts/check-doctor.sh` / INDEX / TASKS / PITFALLS；不碰设备；不外发。
> 依据：`reports/android-linux-destroyed-20261218.md:138-147`（五条 E 门建议）+ `reports/android-line-history-retrospective-20261219.md`（L3 复盘）+ `reports/android-line-evidence-audit-20261219.md`（本批复核）。
> 产物目录：`reports/artifacts/android-gates-20261219/`（5 个草案壳脚本 + `selftest/` 日志）。
> 口径：每门 `rc 0 = PASS`、`1 = FAIL`、`3 = SKIP`（空夹具/无法判定）、`2 = 用法/解析错误`。**SKIP ≠ PASS**：接线后调用方必须把「非 0」一律视为不放行；本批未接线。

---

## 0. 回执（≤1 页）

- **五门草案已出**（各带 `--selftest`，全部 rc=0；语法检查全部 rc=0）：
  1. `E-GPT-COVERAGE` → `e_gpt_coverage.py`（10 cases：好=绿/坏=红/空=SKIP）
  2. `E-BACKUP-SUFFICIENCY` → `e_backup_sufficiency.py`（10 cases）
  3. `E-RC-PROPAGATION` → `e_rc_propagation.sh`（7 cases）
  4. `E-POST-STATE` → `e_post_state.py`（7 cases）
  5. `E-HIGHRISK-REGISTRY` → `e_highrisk_registry.py`（13 cases）
- **自测结果**：`selftest/selftest-summary.log` = `SUMMARY_RC=0`；`selftest/syntax.log` 全 rc=0。
- **对现有脚本的实读更正（与 L3 §4 不同，接线必须按现态）**：
  - `scripts/t2-stock-lun45.sh` 已不是 12-18 事故时的原样：现已在 `:112-158` 接入 `make-stock-guarded-xml.py`（剥掉 LUN0 GPT 写 + patch0）+ 写后 `elden-gpt-guard.py` 对 canonical `DEVICE/gpt-denial-limbus64/`；`rc` 用 `PIPESTATUS`（`:97,124`）；`exit 4` 在 `:184-185`（L3/报告引用的 `:164` 是旧版）。
  - `scripts/elden-gpt-guard.py` 已存在（LUN0 canonical 比对，**写后**）；`scripts/linux-gpt-apply.sh:163-175` 已有 `gpt-preflight.py compare`（**只查新表是否删基线分区**，不是「目标写区 vs 当前设备 GPT 的逐 LBA 覆盖」）。
  - `scripts/android-linux-coexist-check.py` 的契约仍硬编码 **旧双轨表**（`EXPECTED={'super':…,'userdata':…,'linux17':73277435..123871226}`；`FORBIDDEN` 含 `eldenesp`，`:27-32`），唯一调用者 `scripts/android-v3-bringup-walkthrough.sh:2` 已标 **RETIRED** ⇒ 以它做覆盖门会在当前 Denial+Limbus canonical（16 项：`denial` 22651904..123869178、`userdata` 5874688..22651903、`pstoreblk`，**无 `linux17`**）上假红。新门必须由「当前 GPT + allowlist」驱动，不硬编码布局。
- **结论**：五门可评审；**最小接线顺序建议** `E-RC-PROPAGATION`（纯调用侧/静态）→ `E-HIGHRISK-REGISTRY`（收据登记）→ `E-GPT-COVERAGE`（覆盖预测，先 LUN0/rawprogram）→ `E-BACKUP-SUFFICIENCY`（会强制停手，需人裁）→ `E-POST-STATE`（需 handoff/next-step 消费 blocker）。**本批未改任何现有文件**。

---

## 1. 现状实读（接线前必须知道）

| 现有件 | 接口 / 现状（文件:行号） | 与五门的关系 |
|---|---|---|
| `scripts/gpt-dump.sh` | 从设备 Linux dump LUN0 主/备表（`gdpt` 校验 4096 扇区/EFI PART，`:17-45`），无覆盖/冲突判断 | E-GPT-COVERAGE / E-BACKUP 的**当前 GPT 输入提供者** |
| `scripts/t2-stock-lun45.sh` | 头注仍写「先过 rawprogram-preflight + 六 LUN dump」(`:5-7`)；`0.5)` dump 当前主表只落盘不判冲突(`:60-86`)；`0b)` 几何预检(`:88-99`)；`step2` 现在走 guarded XML(`:112-132`)；写后读回+guard(`:134-158`)；`poll` 收尾判据 + `exit 4`(`:170-186`) | E-GPT-COVERAGE 的**主接线点**（step 0.5 之后/step 2 之前）；E-RC 静检对象；E-POST-STATE 的现成 consumer |
| `scripts/linux-gpt-apply.sh` | `set -euo pipefail`(`:32`)；写前 `gpt-preflight.py compare`（拒删分区，`ALLOW_DROP` 才放，`:163-175`）；写前 dump 回退基线(`:160-199`)；写后双 sha+设备端 sha(`:213-235`) | E-GPT-COVERAGE 次要接线点（GPT-only 写）；E-BACKUP 可复用其 `pre-write-primary.bin` |
| `scripts/gpt-preflight.py` | `check`/`snapshot`/`verify`/`compare`；`compare` 拒「新表少掉基线现有分区」（`:24-28,327-346`）；`--selftest` rc=0（本批复跑） | E-GPT-COVERAGE 的**部分先例**；不覆盖「rawprogram 写入区 vs 当前表」 |
| `scripts/elden-gpt-guard.py` | LUN0 canonical 护栏（`DEVICE/gpt-denial-limbus64/`，三态 0/1/2，`__doc__`:1-22）；`restore` 走 `linux-gpt-apply.sh`（`:231`） | 已经是「LUN0 写后 canonical」门；与 E-GPT-COVERAGE 互补（写前 vs 写后、任意目标 vs 单一 canonical） |
| `scripts/android-linux-coexist-check.py` | 硬编码旧 `linux17` 布局（`:27-32`）；只读 GPT；唯一调用者 `android-v3-bringup-walkthrough.sh:553-556` | **不可直接用**（当前布局已变，walkthrough 已 RETIRED） |
| `scripts/android-v3-bringup-walkthrough.sh` | RETIRED（`:2`）；`live_gpt_gate()` `:549-580` 是「写前读 live GPT → 调检查器 → 不符 die」的现成模式 | E-GPT-COVERAGE 的**结构先例**（写法参考，不再挂线） |
| `scripts/device-job.sh` | 设备窗事务：spec `pre`/`steps`/`judge`（`:18-29`），逐步 `timeout -k`、journal、`--resume`、`expect_rc` | E-HIGHRISK 的 `pre` 钩子面；E-POST-STATE 的 `judge` 消费面 |
| `scripts/check-shell-hygiene.py` | H1 timeout / H2 fastboot 接 head|grep -q / H5 管道后取 `$?`（`:8-12,127`） | E-RC-PROPAGATION 的静态规则面（H5 抓不到「后续不读 `$?`」的 `bash x | tee`） |
| `scripts/close-txn.sh` | 收尾事务（preflight/gens/counts/pending/doctor/device/git），三态 rc（`:10-37`） | 未来可把 E-POST-STATE blocker / 门禁结果纳入收尾；本批**未接** |
| `scripts/check-doctor.sh` | 门调度器；§17 shell hygiene、§21 write-precheck（委派 `scripts/gpt-preflight.py`/`dump-verdict.py`） | 未来挂载点；本批按要求**未接** |

---

## 2. 五门草案逐条

### 2.1 `E-GPT-COVERAGE`

- **目的**：任何会写盘的 qdl/rawprogram/patch、`fastboot flash`/`-w`/`--set-active`、`linux-gpt-apply`、`t2-stock-lun45.sh` 之前，拿「当前设备 GPT」与「目标写入 LBA 区间 / 目标表」逐 LBA 求交；触及 allowlist 外分区或会让现有分区块消失 ⇒ 拒绝。
- **防的历史事故**：12-18 `patch0.xml` 把 `userdata` 扩到 `NUM_DISK_SECTORS-6` 吞并 `linux17` 193 GiB（`reports/android-linux-destroyed-20261218.md:44-57,91-97`；L3 R1）；11-20/11-21 `--set-active` 搬 GUID 的半完成态（`archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md:39-55`；L3 R2，GUID 判据由 E-HIGHRISK/专用检查覆盖，覆盖门先管 LBA）；12-18 报告建议原文（`destroyed:140-143`）。
- **接入点**：
  1. `scripts/t2-stock-lun45.sh`：`0.5)` 已把 `pre-gpt0-lba0-33.bin` 落盘（`$SNAP/gpt0-lba0-33.bin`，`:62-86`），在 `step2`（`:112`）之前读它 + guarded XML 的写区间调本门；已有 `elden-gpt-guard.py` 管写后。
  2. `scripts/linux-gpt-apply.sh`：`compare`（`:171-175`）之后追加「目标表几何 vs 当前表」；非必需（GPT-only 写不直接覆盖数据区，但 `--lun 0` 换表可能改变 userdata 边界 ⇒ 可作 warning/FAIL）。
  3. `fastboot -w` / 裸 rawprogram：目前无统一入口 ⇒ 先用 preflight 脚本/手工调用本门，未来挂 `scripts/device-job.sh` 的 `pre`。
  4. 当前 live GPT 输入来自 `scripts/gpt-dump.sh`（设备 Linux）或 EDL `qdl read 0/0+34`（`t2` 已有）。
- **输入**：`--current-gpt`（LUN0 主表 dump 6 扇区=24576 B）；`--write-range LUN:START:END`（可重复）；`--allow label[,label]`；`--target-gpt`（可选，目标表用于检出删分区）。
- **PASS/FAIL/SKIP 判据**：
  - PASS：所有写入区间与现有分区交集全部命中 `--allow`，且（若给目标表）不删除 allowlist 之外分区。
  - FAIL：任一交集分区不在 allowlist；写区间越过 `last_usable`；目标表会删除非 allowlist 分区；`LUN≠0`（当前草案未建模，fail-closed）。
  - SKIP：当前 GPT 缺失/0 字节/无条目，或既无 `--write-range` 也无 `--target-gpt`（空计划）。**SKIP 在接线侧必须阻断写**。
  - 解析错误（坏表/非 GPT）：rc 2，不当作空表。
- **阴性对照**（`e_gpt_coverage.py --selftest` 已跑，10 cases 全过）：
  - 好：覆盖 `super` 且 allow `super` → PASS；显式 allow `linux17` 才放行 → PASS。
  - 坏：模拟 12-18 `userdata` 200..999 撞 `linux17` 600..999 → FAIL（报相交 400 扇区）；模拟 11-17 目标原厂表删 `linux17` → FAIL；越界写 → FAIL；LUN4 未建模 → FAIL；非 GPT 坏件 → 抛错 rc2。
  - 空：空 GPT / 缺文件 / 空写入计划 → SKIP。
- **迁移/接线成本与风险**：
  - 成本：中。需在 `t2-stock-lun45.sh` 前把 `rawprogram*.xml`/`patch0.xml` 展开成 `--write-range`（可用 `scripts/rawprogram-preflight.py` 的 XML 解析器抽出 `start_sector/num_partition_sectors`；**本草案未实现 XML 解析，TODO**）；LUN4 当前表建模与 `--set-active` GUID 专门判据不在本门范围（另案/另门）。
  - 风险：当前 LUN0 canonical 是 Denial+Limbus（`denial` 386 GiB，无 `linux17`），allowlist 必须按**当前设备表/现布局**生成（不能照抄 L3 的 `linux17` 示例）；误报会阻断合法修复（需显式 `--allow` + 人工 receipt）；空输入返回 SKIP，若接线方把 SKIP 当 PASS 会重演缺口 ⇒ 文档与调用方都必须 fail-closed。
- **草案**：`reports/artifacts/android-gates-20261219/e_gpt_coverage.py`（TODO：XML/patch 展开、LUN1-5 建模、`--set-active` GUID 判据、live GPT 自动取数）。

### 2.2 `E-BACKUP-SUFFICIENCY`

- **目的**：将被覆盖/删除的分区要有**本体**备份（路径存在 + 字节数 ≥ 分区大小 + sha256 匹配），或带理由/批准人的显式 waiver；只备份 GPT 表 = 不充分 ⇒ FAIL/停机上报。
- **防的历史事故**：12-18 只备份 6 LUN GPT（12 件/约 270 KiB，`backup/android-restore-20261218/gpt/`，`destroyed:20,98-103`），`linux17` 193 GiB 无本体备份且主机仅 67 GiB 可用（`destroyed:13`），被 mke2fs 覆盖后只能重建；`RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:38,313-314` 明写「rootfs 无全量归档 + 两条铁律」；规则见 `.pi/AGENT-OPS.md:55`。报告中第 2 条 E 门（`destroyed:144`）。
- **接入点**：`scripts/t2-stock-lun45.sh` 的 `0.5)` 之后（写前，配 `pre-gpt` 与 `rawprogram` 写区）；`linux-gpt-apply.sh` 的 GPT-only 写一般不需要分区本体备份（可 SKIP/跳过），但若 `--lun 0` 改 `userdata` 边界则应要求本体；`fastboot -w` 前置（无统一入口，同 2.1）。manifest 可由写前备份脚本产出（约定 TSV）。
- **输入**：`--current-gpt`、`--write-range`（同 2.1 求受影响分区）、`--manifest TSV`（`partition<TAB>path<TAB>bytes<TAB>sha256`）、`--waiver TSV`（`partition<TAB>reason<TAB>approver`）。
- **PASS/FAIL/SKIP 判据**：
  - PASS：所有受影响分区均有 manifest 备份且文件存在、字节数=manifest、字节数 ≥ 分区容量、sha256 匹配；或有 waiver 且 reason/approver 非空。
  - FAIL：缺备份、件不存在、字节数不符、容量不足、sha 不符、waiver 缺字段、manifest 行字段不足。
  - SKIP：当前 GPT 缺失/0 字节/无条目、无 `--write-range`、写区间不落任何现有分区。
- **阴性对照**（`e_backup_sufficiency.py --selftest`，10 cases 全过）：
  - 好：`super` 覆盖 + 本体备份（40960 B 匹配 sha）→ PASS；`linux17` 本体备份 + `super` → PASS；带 reason/approver waiver → PASS。
  - 坏：模拟 12-18「只备份 GPT、`linux17`/`userdata` 无本体」→ FAIL（列为缺本体备份）；备份 100 B < 分区 40960 B → FAIL；sha 不符 → FAIL；空字段 waiver → FAIL。
  - 空：空 GPT / 空写入计划 / 写区间不落分区 → SKIP。
- **迁移/接线成本与风险**：
  - 成本：中高。需要先约定备份 manifest 生成（`dd`/qdl 读回 + O_DIRECT sha）；**193 GiB 无法在 67 GiB 主机备份本身就是要暴露的硬冲突**（gate 会 FAIL，正确行为是停机/用户裁定，而不是放行）。
  - 风险：默认拒绝会挡住历史恢复流程；大文件 sha 在正式版应走 `scripts/odirect-sha.py`（草案用普通 sha256，TODO）；waiver 是人为逃生口，需登记到报告/台账。
- **草案**：`reports/artifacts/android-gates-20261219/e_backup_sufficiency.py`（TODO：O_DIRECT sha、自动挑备份路径/空间核验、与 `versions/backup-manifest.tsv` 关联）。

### 2.3 `E-RC-PROPAGATION`

- **目的**：执行包装不吞子进程 rc（不用会被 SIGPIPE/管道截断的 `| tee/head` 形状），并把「脚本自判不得判成功」转成同批后续写操作的硬阻断；同时静态扫描危险管道。
- **防的历史事故**：12-18 `bash scripts/t2-stock-lun45.sh 2>&1 | tee t2-stock.log` 未 pipefail ⇒ 脚本 `exit 4` 被吞成后台 `rc=0`，随后 `fastboot flash vbmeta_a` + `fastboot -w` 继续（`destroyed:22,104-107`；`process-regression:22`）；`fastboot getvar all | head -120` 截断响应致 ABL USB 栈挂死（`process-regression:30`；`PITFALLS/README.md:272` #584；`PITFALLS/sessions/27-Q24台架工具链教训.md:3-8` #199）。报告中第 3 条 E 门（`destroyed:145`）。
- **接入点**：
  1. **调用侧**：任何 `bash <高危脚本> | tee` 改为 `e_rc_propagation.sh run --log FILE -- <cmd>`（内部重定向取 rc 再 cat，不走管道）；或最小改法 `set -o pipefail` + `${PIPESTATUS[0]}`。
  2. **静态规则**：`scripts/check-shell-hygiene.py` 的 H2 已管 fastboot 接 head/grep -q；H5 只抓「下一行取 `$?`」（`:127`），抓不到「`bash x | tee log` 后续不读 `$?`」的 12-18 形状 ⇒ 未来加规则；`scripts/doctor/17-shell-hygiene.sh` 是挂载点（本批未改）。
  3. **事务 runner**：`scripts/device-job.sh` step 包装（`:18-29`）可直接 `run` 语义。
- **输入**：`run --log FILE -- CMD...`；`scan --file SCRIPT`。
- **PASS/FAIL/SKIP 判据**：
  - run：原样返回子进程 rc（0→PASS；非 0→FAIL 并由调用方停止后续写）；日志写入 `--log` 并在 stdout 回放 + `[E-RC] rc=…` 行。
  - scan PASS：无 `fastboot … | head|grep -q`、无「有管道接 tee/head/tail 但全文件无 `pipefail` 且同行无 `PIPESTATUS`」；FAIL：命中任一条。
  - SKIP：目标文件缺失或 0 字节（空夹具）。
- **阴性对照**（`e_rc_propagation.sh --selftest`，7 cases 全过）：
  - 好：`run -- true` rc=0；好脚本（`set -uo pipefail` + `${PIPESTATUS[0]}`）scan PASS。
  - 坏：`run -- sh -c 'echo bye; exit 4'` 返回 rc=4 且日志打印 `[E-RC] rc=4`（不是 0）；12-18 形状脚本（`bash scripts/t2-stock-lun45.sh 2>&1 | tee …` 无 pipefail）scan FAIL；`fastboot getvar all | head -120` scan FAIL。
  - 空：0 字节脚本 → SKIP。
- **迁移/接线成本与风险**：
  - 成本：低（run 可直接用；scan 作为新规则需处理现有脚本豁免，如 `t2-stock-lun45.sh:34,52` 的 `| tee`；`linux-gpt-apply.sh:160-162,201-208` 有 `pipefail` 且 `tail` 读尽输入不早退）。
  - 风险：静态规则误报（`tail` 接管道不会 SIGPIPE，但 `$?` 仍可能是最后一段；需按 `pipefail`/`PIPESTATUS` 精确豁免）；`run` 不能防内部再嵌套管道（只保顶层 rc）。
- **草案**：`reports/artifacts/android-gates-20261219/e_rc_propagation.sh`（TODO：与 `check-shell-hygiene.py` 合并规则；设备侧 `timeout -k` 包装需调用方叠加）。

### 2.4 `E-POST-STATE`

- **目的**：写盘/重启后，按**写前声明的**落地判据（slot/分区 sha/启动态/adb 枚举）核对实测；判据不成立 ⇒ FAIL + 写 blocker 标记，禁止 next step / handoff 推进（brief 必须把未收口设为卡人项）。
- **防的历史事故**：12-18 交接单把「全量线刷已完成」当既定事实、无卡人项，下一会话继续写设备（`destroyed:26-28,114-119`；`process-regression:38`）；E-I 观测只写到 +14 s、无 `post/result.txt` 就未收口（`android-aslot-rawdump-rootcause-20261218.md:83-88`）；`t2-stock-lun45.sh` 收尾自判失败（`:184-185`）。报告中第 4 条 E 门（`destroyed:146`）。
- **接入点**：`scripts/device-job.sh` 的 `judge`（`:27`，`expect_rc`）；`scripts/t2-stock-lun45.sh:170-186` 的 poll 判据；`linux-gpt-apply.sh:213-235` 的写后读回/sha 判据；未来 handoff brief 生成器/session 收尾（`.pi/AGENT-OPS.md:64`）；`scripts/close-txn.sh` 可消费 blocker。**本批未接**。
- **输入**：`--expect FILE`（key=value）、`--actual FILE`（key=value）、`--blocker-out FILE`（可选）。
- **PASS/FAIL/SKIP 判据**：
  - PASS：所有 expect key 在 actual 存在且值相等。
  - FAIL：值不等 / key 缺失 / 声明了期望但 actual 缺失或为空 ⇒ 写 blocker 文件（含 FAIL 行）。
  - SKIP：expect 缺失或为空（空夹具）；**SKIP 仍不得推进 next step**（文档化）。
- **阴性对照**（`e_post_state.py --selftest`，7 cases 全过）：
  - 好：`current_slot=a`、`gpt0_sha=abc123` 全匹配 → PASS。
  - 坏：值不符、actual 缺 key、12-18 形态（expect `adb_HA2EXB0E=device`/`linux_boot_id_changed=1`，actual 只有 `fastboot`）→ FAIL；有期望但 actual 空 → FAIL；blocker 文件写出已验证。
  - 空：空 expect（或两者皆空）→ SKIP。
- **迁移/接线成本与风险**：
  - 成本：中。需要写前把判据落成 key=value（可从报告/命令模板生成）；实测值采集仍靠调用方/`device-job judge`；要真正「禁止 next step/handoff」必须插件或 L0 收尾消费 blocker（依赖 `reports/plugin-exec-acceptance-gaps-20261218.md:50-54` 的插件裁定）。
  - 风险：key 命名不统一会造成误 FAIL；空 expect 返回 SKIP 有被误当 PASS 的风险（故文档明确 SKIP=阻断）。
- **草案**：`reports/artifacts/android-gates-20261219/e_post_state.py`（TODO：设备读数采集器、与 handoff/taskboard/close-txn 集成）。

### 2.5 `E-HIGHRISK-REGISTRY`

- **目的**：把不可逆高危动作登记成机读表；触发前要求命中「已读规定文档 + 有效 receipt（risk_id + cmd_sha256 + docs_read + evidence + approver）」；否则 FAIL 并打印必读清单。作为回归夹具：12-18 的调用必须被拦。
- **防的历史事故**：12-18 `t2-stock-lun45.sh`（全 LUN 线刷）+ 原厂 `rawprogram`/`patch0` + `fastboot -w` + `--set-active` 一路无门执行（`destroyed:10-14,138-147`；L3 R1/R2）；11-21 砖触发条件「`--set-active` 连做两次半完成态」注释里早记录但无门（`bootloader-slotguid-brick-20261121.md:40-41`）。报告中第 5 条 E 门（`destroyed:147`）。
- **接入点**：无统一「命令拦截层」⇒ 近期先做**调用侧 pre-check**：在 `scripts/device-job.sh` 的 `pre`（`:24`）或候选包装里对 `steps[].argv` 调 `check`；静态面可挂 `scripts/check-shell-hygiene.py`（新规则：高危命令出现需同脚本带 receipt 标记）；规则面写进 `.pi/AGENT-OPS.md:63` 已有「入口优先/少走 EDL」段附近。**本批未接**。
- **输入**：`check --cmd STRING [--receipt FILE]` 或 `check --cmd-file FILE`；`list`。
  - 登记表（内置 5 条）：HR-001 `scripts/t2-stock-lun45.sh`；HR-002 `rawprogram*.xml`+`patch*.xml`；HR-003 `fastboot -w/--wipe/erase`；HR-004 `fastboot --set-active`；HR-005 `qdl write`。
- **PASS/FAIL/SKIP 判据**：
  - PASS：命令未命中登记表；或命中且 receipt 的 `risk_id` 命中、`cmd_sha256` 精确匹配当前命令、`docs_read`/`evidence`/`approver` 三段非空。
  - FAIL：命中但无 receipt / risk_id 错 / cmd_sha256 不符 / receipt 缺字段（打印必读：RUNBOOK §S2/§S3、PITFALLS #673/#706、`destroyed` 报告）。
  - SKIP：空命令或空 cmd-file（空夹具）。
- **阴性对照**（`e_highrisk_registry.py --selftest`，13 cases 全过）：
  - 好：`fastboot devices` / `git status --short` / `rawprogram-preflight.py rawprogram0.xml`（预检工具）→ PASS；带有效 receipt 的 `fastboot -s HA2EXB0E -w` → PASS。
  - 坏（无 receipt）：`fastboot -w`、`fastboot --set-active=a`、`bash scripts/t2-stock-lun45.sh`、`qdl … write …`、`qdl … rawprogram0.xml patch0.xml` 全部 FAIL；receipt cmd_sha 不符 → FAIL；receipt 缺字段 → FAIL。
  - 空：空命令、空 cmd-file → SKIP。
- **迁移/接线成本与风险**：
  - 成本：低到中（登记表+校验脚本简单；难点在「每条设备命令都过 pre-check」没有统一入口，短期靠 `device-job`/包装，长期需插件/壳层钩子）。
  - 风险：正则误报/漏报（如 `fastboot flash` 未单列——`destroyed:140` 的 E-GPT-COVERAGE 管它，登记表可按需要扩展 HR-006）；receipt 是自证文本，需人工/门禁侧核文档阅读；`cmd_sha256` 会因空格/引号变化失配（接线应规范 argv 数组再 hash）。
- **草案**：`reports/artifacts/android-gates-20261219/e_highrisk_registry.py`（TODO：`fastboot flash` 是否入表、与 upstream-gate receipt 统一格式、device-job pre 集成、shell-hygiene 静态规则）。

---

## 3. 自测与语法验证

命令（全部在 `reports/artifacts/android-gates-20261219/` 下执行）：

| 检查 | 命令 | rc | 日志 |
|---|---|---|---|
| bash 语法 | `bash -n e_rc_propagation.sh` | 0 | `selftest/syntax.log` |
| py 语法 ×4 | `python3 -m py_compile e_{gpt_coverage,backup_sufficiency,post_state,highrisk_registry}.py` | 0 ×4 | `selftest/syntax.log` |
| E-GPT-COVERAGE 自测 | `python3 e_gpt_coverage.py --selftest` | 0（10 cases） | `selftest/e_gpt_coverage.py.selftest.log` |
| E-BACKUP-SUFFICIENCY 自测 | `python3 e_backup_sufficiency.py --selftest` | 0（10 cases） | `selftest/e_backup_sufficiency.py.selftest.log` |
| E-RC-PROPAGATION 自测 | `bash e_rc_propagation.sh --selftest` | 0（7 cases） | `selftest/e_rc_propagation.sh.selftest.log` |
| E-POST-STATE 自测 | `python3 e_post_state.py --selftest` | 0（7 cases） | `selftest/e_post_state.py.selftest.log` |
| E-HIGHRISK-REGISTRY 自测 | `python3 e_highrisk_registry.py --selftest` | 0（13 cases） | `selftest/e_highrisk_registry.py.selftest.log` |
| 汇总 | — | `SUMMARY_RC=0` | `selftest/selftest-summary.log` |

每门自测均含三类：**好样本必须 PASS/绿；坏样本必须 FAIL/红（含 12-18 真实形态夹具）；空夹具必须 SKIP**。未出现「空样本 PASS」。

---

## 4. 迁移/接线成本与风险总表

| 门 | 接线点（实际文件:行号） | 输入来源 | 成本 | 主要风险 | 建议批次 |
|---|---|---|---|---|---|
| E-RC-PROPAGATION | 调用侧包装 + `scripts/check-shell-hygiene.py:8-12,127` | 命令/脚本文件 | 低 | 既有脚本豁免/静态误报 | **先接**（纯工具层，零设备） |
| E-HIGHRISK-REGISTRY | `scripts/device-job.sh:24` pre / 包装 | 命令行 + receipt | 低-中 | 无统一拦截层；receipt 自证 | **先接**（先跑 list/check 于新设备窗） |
| E-GPT-COVERAGE | `scripts/t2-stock-lun45.sh:60-112` 之间；`scripts/linux-gpt-apply.sh:171-175` 之后 | `scripts/gpt-dump.sh` / EDL live GPT + rawprogram 展开 | 中 | 需展开 XML/patch + 当前布局不是 L3 的 `linux17` | 第二批 |
| E-BACKUP-SUFFICIENCY | `t2-stock-lun45.sh` step0.5 之后；`fastboot -w` 前置 | 备份 manifest | 中-高 | 193 GiB 备份物理不可行 ⇒ 门会 FAIL（预期停手）；大件 O_DIRECT sha | 第二批（配用户裁定） |
| E-POST-STATE | `device-job.sh` judge / `t2:170-186` / handoff 收尾 | expect/actual key=value | 中 | 需插件消费 blocker 才能「禁止 next step」 | 第二批（随插件裁定） |

---

## 5. 未完成项 / 明确边界

1. 五门**均未接入** `scripts/check-doctor.sh`、`.githooks`、`scripts/close-txn.sh` 或任何现有刷写脚本（按任务要求只出草案）。
2. `e_gpt_coverage.py`：不解析 `rawprogram*.xml`/`patch0.xml`（需调用方展开 `--write-range`）；不建模 LUN1–5 当前表与 `--set-active` GUID 判据；不自动读设备。
3. `e_backup_sufficiency.py`：sha 用普通 SHA-256（未走 `scripts/odirect-sha.py`）；不做空间/路径自动规划。
4. `e_rc_propagation.sh`：静态规则未合并进 `check-shell-hygiene.py`；不含 `timeout -k` 包装（调用方叠加）。
5. `e_post_state.py`：不采集设备读数；未与 handoff brief / taskboard acceptance / close-txn 集成。
6. `e_highrisk_registry.py`：receipt 未与 upstream-gate receipt 统一；不含 `fastboot flash` 条目（按 12-18 清单只收 5 条）；命令规范化（argv 数组 hash）未做。
7. 所有「当前布局」结论以 `DEVICE/gpt-denial-limbus64/`（16 项，含 `denial`、无 `linux17`）为准；若之后 GPT 再变，allowlist 必须动态取当前设备表。

---

## 6. 产物清单

- 本报告：`reports/android-line-gate-drafts-20261219.md`
- 证据归因复核：`reports/android-line-evidence-audit-20261219.md`
- 草案脚本（`reports/artifacts/android-gates-20261219/`）：
  - `e_gpt_coverage.py`
  - `e_backup_sufficiency.py`
  - `e_rc_propagation.sh`
  - `e_post_state.py`
  - `e_highrisk_registry.py`
- 自测/语法日志（`reports/artifacts/android-gates-20261219/selftest/`）：
  - `syntax.log`、`selftest-summary.log`
  - `e_gpt_coverage.py.selftest.log`、`e_backup_sufficiency.py.selftest.log`、`e_rc_propagation.sh.selftest.log`、`e_post_state.py.selftest.log`、`e_highrisk_registry.py.selftest.log`
