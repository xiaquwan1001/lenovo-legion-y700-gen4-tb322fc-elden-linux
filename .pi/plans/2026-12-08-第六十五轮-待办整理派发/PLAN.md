# PLAN: 2026-12-08 第六十五轮 — 待办整理 + 域级派发（主机侧 5 lane）

需求原文：`整理待办并派发`。
L0 = 父会话（只写本文件 + `gate.sh` + 裁定 + 派单）；L1 = 域级子代理（自定实施细节与自验，产出落 `reports/`）。
**本批全部主机侧**：不投递、不发信、不碰设备（无放行依赖）。外发/上机留给 `TASKS/HUMAN.md` 对应行。

## 0. 输入与口径

- 待办真源：`reports/backlog-inventory-20261208.tsv`（61 行，`autonomous=yes` 24 条）+ `TASKS/NEXT.md` §4.0a + `.pi/pending/ledger.jsonl`。
- 上一批 top5（T82/D07、T74 XML、T89、T69、G-E3a 研究）**已于 12-08 完成**，本批重排（不复做）。
- 开工三件事已做：工作区脏件（G-E3a 消歧结论）已提交 `8b701ba021`；负载 3.75 / 槽位剩 18 / mem 可用 16.9 GB；设备 `192.168.7.1` **ssh 不通**（本批不需要）。

## 1. lane 表（文件面互斥）

| lane | 域 | 标签:模型 | 允许写的文件面 | gate | 依赖 |
|---|---|---|---|---|---|
| **a** | T82 DTS 合规差集收口（33 条「上游 schema 不足/过严」里可自主的部分） | worker:custom.ustc-pool/ustc-dsf | `patches/local/binding-r65-20261208/**`、`versions/dt-conformance-ledger.tsv`、`reports/t82-r65-*.md`、`out/t82-r65/**` | `gate.sh --lane a` | 无；需 `build-slot` |
| **b** | phoc 补丁栈主机侧出件（T28 P2 三枚 ime-popup 预检 + G-E3a 版本门并入 0.59 链） | worker:custom.ustc-pool/ustc-dsf | `patches-userland/phoc-ime-popup-20261129/**`、`patches/phoc-osk-versiongate-20261111/**`、`reports/phoc-stack-r65-*.md`、`out/phoc-stack-r65/**` | `gate.sh --lane b` | 无；需 `build-slot`（-j8） |
| **c** | stevia 两件起草（#57 completer/pipe MR + layout/0006 投前自检与查重） | worker:custom.ustc-pool/ustc-dsf | `patches-userland/stevia-059-20261129/**`（新件）、`reports/stevia-draft-r65-*.md` | `gate.sh --lane c` | 无 |
| **d** | 外发面备料/复核（N4 tplg 投 linux-firmware 备料 + N2 patchwork 网页复核 + D10 六面巡检） | researcher:custom.ustc-pool/ustc-dsf | `patches/upstream/linux-firmware-sm8750-tplg-20261208/**`、`reports/n4-tplg-r65-*.md`、`reports/n2-patchwork-r65-*.md`、`reports/d10-monitor-r65-*.md`、`out/d10-monitor-r65/**` | `gate.sh --lane d` | 无（只读网络+只读设备命令可选） |
| **e** | 台账/文档口径一致性（盘点撞出的 5 处矛盾 + D4/G-E2 关账 + backlog tsv 刷新） | worker:custom.ustc-pool/ustc-dsf | `TASKS/UPSTREAM.md`、`TASKS/HUMAN.md`、`TASKS/NEXT.md`、`.pi/pending/ledger.jsonl`、`reports/backlog-inventory-r65-20261208.tsv`、`reports/backlog-consistency-r65-*.md` | `gate.sh --lane e` | 无 |
| **f** | ath12k `VHT-only BSS` 降级缺失（WiFi 5 GHz 收口结论的驱动侧取证 + 补丁草案） | worker:custom.ustc-pool/ustc-dsf | `patches/local/ath12k-vht-only-20261208/**`、`reports/ath12k-vht-only-r65-*.md`、`out/ath12k-vht-only-r65/**`、取证用新树（/tmp 或 ~/elden-cache 新克隆） | `gate.sh --lane f` | 无；需 build-slot（单对象） |

**禁止面（全部 lane）**：不 `git push`、不 `git commit`（L0 统一提交）、不建/发 MR、不发信、不写设备、不改 `TASKS/G1.md|G2.md` 的 emoji 计数、不碰其他 lane 的文件面、不删任何 `backup/`。

## 3. lane f 补派（WiFi 5 GHz 收口结论，2026-12-08 夜）

输入 = 用户本轮交办的结论 + 证据正本 `archive/topics/WIFI-BMISS-2026-10-06.md` §14/§15（提交 `208ca52c2d`）。
判责：客户端固件/驱动侧（AP beacon 在空口 → assoc/4-way 完成 → `BEACON_MISS(reason 2)` → 拆链）；首要嫌疑 = `ath12k` 的 phymode 降级只做 EHT→HE、**从不按 BSS 能力降到 VHT**，于是固件以 EHT 模式跑 VHT-only BSS。

归属裁定（L0）：主机侧取证 + 补丁草案归 **lane f (worker)**；「另一客户端连同一热点」的旁路验证与 A/B 上机归**人/设备窗**（写进 lane f 报告，不新增 HUMAN 行直到 f 出件）；固件换版不立项（受 MHI -110 限制，现结论写在 `archive/topics/`）。

## 4. 收口

## 2. lane 任务书要点（详见派单 prompt）

### a — T82 差集收口
1. 读 `reports/t82-dt-diffset-attribution-r60-20261208.md` + `out/t82-r60/diagnostics.tsv`，从 33 条里挑**最小易投**两簇：`qcom.yaml` 板级 enum（`lenovo,elden`）+ sound widgets，各出一枚 binding 草案（不进板 DTS）。
2. 草案必须过：`git apply --check` rc=0、`checkpatch --strict` 0E、`dt_binding_check`（可用 N6 门 `scripts/gate-upstream-dtbs.sh` 或 `make dt_binding_check` 对单 yaml）rc=0。
3. dwc3 5 条 + D18/D19：只写「等 v17 落地后的复测判据」，不改 DT。
4. 台账 `versions/dt-conformance-ledger.tsv` 5 条 `wontfix-binding`（D09/D10 等）补「已登记理由」；行数/列数不得破。
5. 门读数（run A / run C）必须给**命令+原始日志**，不得引用旧值。

### b — phoc 补丁栈
1. `patches-userland/phoc-ime-popup-20261129/0001..0003` 对 phoc 0.59 树（`wt/` 或 chroot 源树）`git apply --check` + 真编（`ninja`）零错；给出三枚的相对顺序与 wlroots 0.20 兼容性结论。
2. `patches/phoc-osk-versiongate-20261111/0001` 并入同一构建链，出「一栈两件」的上机件清单（哪个 bundle、哪几枚、sha256）。
3. 失败要写清失败点（不静默降级）；不做单文件 `install /usr/bin` 方案。
4. 上机判据写成可执行清单（A/B：`sm.puri.OSK0 Visible` + GTK3 探针 / zenity / foot 三窗不双弹），**标「需上机」**。

### c — stevia 两件
1. `#57`（completer 注册表/pipe 协议）：把已有草案 U3 落成可投 MR 描述 + 补丁（或评论稿）；查重（先搜 stevia issue/MR 是否已有人做），查重记录带 URL 与结论。
2. `layout/0006`（`backspace via input-method`，修 #127）：投前自检 = `git apply --check`、构建（若可）、与 0007 的关系说明；出「投哪个」的一句话裁定与理由。
3. 两件都不投递；各给 ≤20 行投递说明。

### d — 备料/复核
1. **N4**：tplg 资产清单（从设备/vendor 分区/manifest 取真实文件名与 sha256）、`WHENCE` 条目草案（`qcom/sm8750/LENOVO/...`）、**许可证判据表**（每件来源/可否再分发/需用户裁的点），落 `patches/upstream/linux-firmware-sm8750-tplg-20261208/`。别声明「已可投」。
2. **N2**：`patchwork.freedesktop.org` 对 `<20261202090911.3987891-1-...>` 系列做网页复核（404 原因、是否已进档、有无评论），落表；做不了要写「为何做不了 + 替代判据」。
3. **D10 六面巡检**：按 `reports/d10-monitor-r64-20261208.md` 的六面命令跑一遍，落 `reports/d10-monitor-r65-20261208.md`（只读；设备面命令失败要标出来，不许伪造读数）。

### e — 台账一致性
1. 5 处矛盾（`reports/backlog-inventory-20261208.md` §二列出）逐条以 `out/mail-20261209/CALENDAR.tsv` 为真源修正：M3/M6 的「未排期」、G-E2 的 12-08 ping、M2/H13 的 12-09/12-15、T86/H6。
2. `D4`：`versions/mail-subscriptions.tsv` coresight 行改 `not-needed` + `mail-sub-check.py --all` 复核；ledger `D4` 转 done。
3. ledger 清理：`B10` 由 `B17` 承载 → 标 done 并写指针；`B13` 已 cancelled（用户裁决）；`B3/B7` 已 cancelled 保持。
4. 刷新 `reports/backlog-inventory-r65-20261208.tsv`：去掉本批已做/已完成 top5 的状态，重算 blocker 分布与 autonomous 计数（数字必须由命令当场跑出）。
5. 文档门：`bash scripts/check-doc-assets.sh` 与 `bash scripts/check-doctor.sh --only 15,39` 必须 FAIL=0。

## 3. L0 验收（gate.sh）

- 静态锚点（默认）：产出文件存在且非空、台账列数/行数不破、`git apply --check` 锚点、ledger JSON 合法、文档门 rc=0、旧口径 grep 为 0。
- `--full`：额外跑 `scripts/gate-board-dts-pure-upstream.sh --whitelist`（lane a）与 lane 日志里的编译 rc 行核对。
- L0 只核 gate + 每 lane 报告「§0 一行结论」+ 数字行，不复跑长编译（规则 7）。

## 3.9 断电恢复（2026-12-09 06:0x，L0 补记）

2026-12-08 23:29:22 非正常掉电（比 `--loop 23:29` deadline 早 ~40 s），丢失形态 = 写未落盘：

- lane a：补丁 0001/0002 在（23:26 已提交），**报告 + 台账 5 条 wontfix 未落盘** → 补做（run `1518fa37`）。
- lane d：**零落盘**（日志停在 patchwork API 往复）→ 从零重做（run `7f7afc72`）。
- lane f：取证结论只在 subagent artifact 的 `LANE-f.md`（已回收进本目录）；补丁在但 `README.md`/`TESTPLAN.md` 为 0 字节、报告未落盘 → 按 `LANE-f.md §7` 补做（run `0ebe5e6f`）。
- lane b/c/e：产物完整，gate 已绿（lane e 之前假红的成因 = `.pi/pending/ledger.jsonl` 尾部 37 字节 NUL，截断即绿）。

过程与 git 修复：`TASKS/sessions/2026-12-09-断电恢复与git修复.md`。验收仍以 `gate.sh --lane all` FAIL=0 为准。

## 4. 收口
- L0 提交（按 lane 分提交）、更新 `reports/backlog-inventory-20261208.tsv` 指针或由 lane e 产出新表、`check-doctor.sh` FAIL=0。
- 本批不新增 HUMAN 行；若 lane 撞出需人的项，写进 lane 报告并以一行「需人」标注，由 L0 决定是否并入 `TASKS/HUMAN.md`。
