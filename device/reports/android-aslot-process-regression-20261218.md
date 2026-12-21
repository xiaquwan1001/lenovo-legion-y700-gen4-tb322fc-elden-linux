# 安卓 a 槽专线流程退化复盘（2026-12-18 三会话）

> 问题 = 用户 2026-12-18 报：最近 2–3 个 a 槽会话执行流程明显退化（手写脚本、能用 fastboot 的地方走 EDL 拼分区、收尾门禁缺位）。
> 结论先行（**2026-12-18 用户裁定后订正**：与模型无关，两后端同一模型，不要再归因模型）：根因 = **执行与验收两端的考核标准与工作流缺口** = `pi-agent-handoff` brief 自由文本无结构必填（验收命令/未收尾项/门禁状态） + `pi-taskboard` 无验收字段且 `done` 默认 pass、与 handoff 零集成 + 无任何收尾闸（脏工作区/未跑门禁/无 trial record 都不阻断 handoff/done/off）；
> 叠加上轮次同主题对照（12-17 r128 check-doctor×7 / git commit×10 vs 12-18 三会话全 0）只说明「门禁不在执行链里」，**不是模型差异证据**。插件证据另存 `reports/plugin-exec-acceptance-gaps-20261218.md`（已投递 `~/pi-plugins` peer `f1b10e40`）。
> 模型切换记录（`rule 41` / `AGENTS.md.bak-20261218-deepseek`）仅作为同期的环境事实保留，不作因果。
> 本报告同时记录复盘中发现的**归档件被原地改写事故**（已恢复）与已补的防复发条款。

## 0. 对照证据（同主题，切点前后，**非因果**）

| 指标 | 12-17 r128（`ustc-dsf`）<br>`.pi/sessions/2026-12-17T12-19-19-738Z_d56c5ea4…jsonl` | 12-18 三会话（`deepseek-flash`）<br>`05-31-53-469Z_92bee1be` / `07-15-38-480Z_dc9b123e` / `07-48-51-252Z_9a8602ec` |
|---|---|---|
| `scripts/check-doctor.sh` 调用 | 7 | **0 / 0 / 0** |
| `scripts/close-txn.sh` | 0 | 0 / 0 / 0 |
| `git commit` | 10 | **0 / 0 / 0** |
| 读 `.pi/AGENT-OPS.md` | 2 | **0 / 0 / 0** |
| 产出提交 | `05b145253f`（r128 a 槽 E-A） | **无**；`reports/android-aslot-rawdump-rootcause-20261218.md` 至 12-18 16:xx 仍 untracked |
| `scripts/` 既有入口复用 | `linux-gpt-apply.sh`、`slot-switch.sh` 等 | 在 `out/android-aslot-invest-20261218/` 新写 7 sh + 1 py；只间接调了 `linux-gpt-apply.sh`(2)、`to-fastboot.sh`(1)；`slot-switch.sh`/`gpt-slot-*.py`/`edl-peek.sh` 0 次 |
| `scripts/trial.sh` record | 有 | **0**（违反 AGENT-OPS「无 record 不得写 verdict」） |

## 1. 时间线（切点）

- 12-17 21:40 r128 提交 `05b145253f`：a 槽 E-A（用户批 EDL），当轮收尾过门禁、有 commit。
- **12-18 12:45**：`~/.pi/agent/AGENTS.md` 新增规则 41（`2026-12-18 ~ 12-19` 优先 DeepSeek 官方 API），备份 = `AGENTS.md.bak-20261218-deepseek`；`~/.pi/agent/settings.json` `defaultProvider/defaultModel` = `deepseek/deepseek-flash`。
- 12-18 13:31 起：`92bee1be`（「开始专线调查安卓槽位为什么起不来」）、`dc9b123e`、`9a8602ec` 三个会话全部 `deepseek-flash`（jsonl 内 model 统计可回查），无门禁、无提交、无 trial record。

## 2. 具体流程异常（逐条可回查）

1. **EDL 替代 fastboot**：`out/android-aslot-invest-20261218/{05-restore-b-and-log-linux,07-reset-ei,07b-reset-gpt}.sh` 在已处于 fastboot 时先 `fastboot oem edl` 再 `linux-gpt-apply.sh` 写 LUN4 GPT 双表；常规切槽/属性已有 `scripts/slot-switch.sh`（且 `--set-active` 本身是 fastboot 命令）。为改 4 KiB misc/BCB 也走 EDL。每次 EDL 往返 1–2 分钟，并引入 E-I 误写两段进 `system_ext_a` 的二次复位（`07-reset-ei.sh` 头注自认）。
2. **违反 PITFALLS #3**：`dc9b123e` 里 `fastboot getvar all | head -120` 截断响应，使 ABL fastboot USB 栈不响应 OUT，只能用户长按电源 10–15 s 物理复位。
3. **归档件被原地改写（本轮新发现，已修）**：12-18 13:34 会话对 `out/android-v3-bringup-20261120/metadata_stock.img` 直接跑 `fsck.f2fs -l`（该工具 1.16 的 `-l` 会改写镜像；报告 §0 自己已注明"别对归档件直接跑"）。该件与 `out/android-min-avb-20261118/metadata.img` 是硬链接（同 inode，link=2），两件同时被改成 `8024c326…`，与两份记录（`metadata_stock.img.sha256` / `versions/out-candidate-sha.tsv` 均记原厂 `a735fbc7…`）不符 → check-doctor FAIL×2。已用 `out/android-aslot-invest-20261218/metadata_stock_rebuilt.img`（= 原厂 `a735fbc7…`）恢复两件、**断开硬链接**、坏件副本留 `out/android-aslot-invest-20261218/quarantine/metadata_stock.img.polluted-8024c326`。
4. **收尾门禁整体缺位**：12-18 16:0x 前 `scripts/check-doctor.sh` = **FAIL=7 / WARN=8**：`out/android-aslot-invest-20261218` 与 `out/phosh-gtk4-1563-20261217` 未入 `versions/out-artifacts.tsv`（2 条）、候选件 sha 不一致（上述 2 条）、孤儿报告 9 篇；工作区 dirty（5 modified + 6 untracked，含 a 槽报告）。**本复盘已修**（见 §4）。

## 3. 根因（三条叠加）

- **交接 brief 无结构与验收要求（插件缺口）**：`session_handoff` 只校验 brief 长度（`minBriefChars=40`），无"验收命令/未收尾项/门禁状态"必填字段；`renewBrief` 只采 git log/status + 固定指针，不采 taskboard/门禁/record；`kickoffMode:pointer` 无验收骨架 ⇒ 执行与验收都靠叙述。实例 brief 把"收尾总闸还没跑"写进 brief 推迟（`reports/plugin-exec-acceptance-gaps-20261218.md` §1）。
- **任务板无验收字段且完成不校验（插件缺口）**：`taskboard` create/update 无 `acceptance` 字段；`done` 的 `gate` 默认 `pass`（`core.mjs:971`）、`evidence` 可选不校验、无 hook；与 handoff 零集成；pointer/brief 输出不含验收标准 ⇒ 判据只活在项目 AGENTS.md 文本里。
- **会话链无收尾节点 + 无收尾闸**：链 = 用户一句调查 → handoff×2；每轮都在等用户物理按键/看屏后接力，收尾被无限推迟到"设备复位后"；而 handoff/taskboard done/`auto_switch off` 三处都不检查脏工作区/未跑门禁/未建 record。
- **项目规则层缺口（已补）**：AGENT-OPS 有"刷写/EDL 命令拆单条""先查 PITFALLS"，但没有"能用 fastboot/既有脚本完成的不进 EDL、不得在 `out/` 手写一次性写盘脚本、归档件禁原地改写"的硬判据（本轮已补进 AGENTS.md + `.pi/AGENT-OPS.md` §2）。

## 4. 本轮已做（防复发 + 存量收尾）

- 恢复两个被污染的归档 metadata 件（`a735fbc7…`，断硬链接）。
- `versions/out-artifacts.tsv` 补 `out/android-aslot-invest-20261218`（active）、`out/phosh-gtk4-1563-20261217`（superseded）两行。
- `TASKS/README.md` 指针段补 9 篇孤儿报告合规指针（`scripts/reports-orphan-check.py --check` = 100.0% / 0 孤儿）。
- 一次性脚本留档入库：`reports/artifacts/android-aslot-invest-20261218/scripts/`（7 sh + 1 py，原样拷贝，含 `07-reset-ei.sh` 事故记录）。
- `.pi/AGENT-OPS.md` 设备操作段新增硬判据：**设备写操作先查 `scripts/` 既有入口；能用 fastboot 完成的不进 EDL；一次性刷写脚本禁只落 `out/`；`out/`/`backup/` 下归档 `.img` 禁跑原地改写工具（`fsck.f2fs -l` 等）**。
- 工作区 dirty 收尾：本批复盘报告 + 12-18 各会话未提交产出统一过门禁后提交。

## 5. 仍待用户裁定

- **handoff 前收尾闸与 taskboard 验收字段**：已投递 `~/pi-plugins` peer（session `f1b10e40-fe12-4257-b957-ff41d508b4c3`，2026-12-18 16:5x），证据 = `reports/plugin-exec-acceptance-gaps-20261218.md`；待其裁定/方案。
- **设备态**：12-18 16:2x `ssh 192.168.7.1` 不通、无 fastboot；设备停在 a 槽 Android 还是已关机未判（需用户看屏/物理复位）。下一变量 E-I（换入完好 `com.android.ondevicepersonalization.capex`）未执行。
