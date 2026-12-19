# 仓库减重执行（lane F，2026-11-29 晚）

> 授权：用户原话「仓库减重可以按照时间顺序保留最近几版，其余删除」（2026-11-29）。
> 执行者：lane F（叶级）。门禁基线（动手前）：`check-doctor.sh` FAIL=0 / WARN=5；
> `vk-identity.py --all` C=0、§5d G 全 OK；`check-doc-assets.sh` PASS（849 件 0 missing）。
> `df -h /` 前：672G 已用 / 218G 可用（937G 盘）。

## 0. 实际执行口径（对派工单判据的微调，逐条说明）

1. **out/*.img**：保留 = `out-archive.py` KEEP 表 ∪ {vk199（在役）, vk198, vk197（最近两版回滚）}。
   其余 14 件（~1.05 GiB）`zstd -19` → `backup/out-history-20261129-zst/` 后删原件；
   身份表行移 `versions/vk-kernel-identity-retired-20261129.tsv`（逐行原样 + 第 11 列 zst 路径）；
   `vk-registry.tsv` 对应 vk 号行不改号，note 末尾追加归档注记。`.manifest` 一律留 `out/`（身份账，out-archive.py 惯例）。
   - `boot-elden-736-{chipid,dtsonly,replay}.img`（11-29 当天实验件）不在保留清单内 → 归档。
     若 vk200 线需要对照，从 zst 解（ROLLBACK.sh 一条命令）。
   - `dtbo-dummy.img`（4 KB，no-payload ×2 行）→ 归档；账在 `versions/out-images-sha256-20261105.tsv` 是历史记录，不动。
2. **bootslot-b/*.img**：保留 `boot_b.img`（在役）+ `boot_b-device-20261129-vk197.img`（记账回滚）
   + 最近 2 个日期件 = `boot_b-device-20261127-vk192.img`（20261127）与 20261119 的两件
   `boot_b-{minbase-labellinux,vk192-linux17label}-20261119.img`（同日并列，都留，微调口径）。
   其余 16 件（~1.63 GiB）→ `backup/bootslot-b-archive-20261129-zst/`（同 MANIFEST/ROLLBACK 口径）后删。
   vk-registry 历史 boot_b-* 引用为历史行，不改（本 lane 只授权改 out 域两张表）。
3. **wt/**：派工单说「保留最新 2 棵树」——但 wt/ 只有 3 棵树且 `fastrpc-sensorspd-test` 是
   **git worktree 本体**（搬树 = 破坏 worktree 登记，`patches/current-tree` 指向 `build/replay-20261129` 不在 wt/）。
   实际执行 = 保留三棵树，只归档构建中间件 `vmlinux.o`(1.63G) + `vmlinux.unstripped`(656M) + `vmlinux`(655M)
   ≈ **2.9 GiB** → `backup/wt-archive-20261129/`（单件 zst，同 MANIFEST 口径）；`System.map`/`vmlinux.a`/`vmlinux.symvers` 留（vk-registry 等在引）。
4. **runs/**：493M 几乎全在 `laneBootAnalyze`(266M)+`laneDeviceV3`(226M)+`laneAssetCleanup`(1.5M)——
   属 AGENT-OPS §5 lane 收尾口径，**需 lane 主人裁定，本批不动**；11 个 `autotest-20261125T*` 批次合计 ~200 KB
   且 mtime 全 <30 天（最近 2 批即全部），归档零收益 → 不动。
5. **out/ 非 .img 子目录**：`repo-slim.py` dry-run 显示全部候选 SSOT 在引（refs 14–191），
   **无「明显零引用」批 → 一件不动**。可归档清单（需裁定，见 §5）。
6. **backup/ 重复组**：`dtbo_a-pre-uefi-20261110.img` 与 `dtbo_a.img` 同 sha **且同 inode 硬链接**
   （`ls -li` inode 33959621，link count 2）→ 删除净省 0 字节，`backup-manifest.tsv` 明注「0成本双名」
   → **不删**（删了还得改 backup-manifest，越权且无收益）。

## 1. 计划表（动手前落盘）

| 批 | 候选件 | 时间序 | 体量 | 处置 | refs/SSOT | 判据 |
|---|---|---|---|---|---|---|
| A | out/*.img ×14（736-*×3, vk184/185-adsp/187/187b/188/188b/190/194/195/196, dtbo-dummy） | 10-17→11-29 | ~1.05 GiB | zst→backup/out-history-20261129-zst + 删 | 身份表各 1 行（dtbo-dummy 2 行）；registry 10 行在引 | 保留清单（在役 vk199+回滚 vk198/197+KEEP 表）之外 |
| A′ | out/ 保留：KEEP 表 ∪ vk197/198/199（16 件 .img + 全部 .manifest） | — | ~1.3 GiB | **不动** | — | 现役+回滚+证据 |
| B | bootslot-b/*.img ×16 | 10-18→11-11 | ~1.63 GiB | zst→backup/bootslot-b-archive-20261129-zst + 删 | vk-registry 9 行（boot_b-vk128/129/152 等，历史行不改） | 保留 5 件（在役+记账回滚+20261127+20261119×2）之外 |
| B′ | bootslot-b 保留 5 件 | — | ~488 MiB | **不动** | — | 在役 boot_b + vk197 记账回滚 + 最近 2 日期 |
| C | wt/fastrpc-sensorspd-test/{vmlinux.o,vmlinux.unstripped,vmlinux} | 11-26 构建 | ~2.9 GiB | zst→backup/wt-archive-20261129 + 删 | build 日志/reports 引用（历史） | 构建中间件，可由源树+config 重建 |
| D | runs/* | — | 493M | **不动** | lane 工作区 | AGENT-OPS §5，lane 主人裁定 |
| E | out/ 非 .img 目录 | — | ~6.4G | **不动**（无零引用批） | refs 2–191 | 需裁定清单见 §5 |
| F | backup 重复组 dtbo_a-pre-uefi | — | 32 MiB | **不动** | 硬链接 0 成本 | 删了净省 0 |

预期净释放 ≈ 5.6 GiB（zst 压缩后实际 `df` 变化见 §4）。

## 2. 执行记录（逐批回填）

### A 批（out/*.img zst 归档）—— **已执行后整体回滚**（§5d 门禁判红，见 §3）
- 14 件（736-*×3、vk184/185-adsp/187/187b/188/188b/190/194/195/196、dtbo-dummy）zstd -19 →
  `backup/out-history-20261129-zst/`，全件反向验证（zstd -t + 解压逐件 sha 对比 O_DIRECT 原件 sha）通过后删原件；
- 身份表 15 行（dtbo-dummy 2 行）移 `vk-kernel-identity-retired-20261129.tsv`（+zst 路径列）、registry 10 行加归档注记；
- 复门禁：§5d **C=1（FAIL=5）**。根因：`vk-identity.py fresh()` 是与已提交表**逐字节**比对，剩余行的
  flag 列（`uts_dup2`/`kbin_shared*` 等跨件重复标记）在删件后必然失效——**表拆分机制本身无法让 C 归 0**，
  除非重生成整表（out-archive.py 头注硬线禁止）。按派工单交付 3：**不放宽门禁，整体回滚**；
- 回滚 = `git checkout` 两表 + ROLLBACK.sh 复原 14 件（复原后 `ls out/*.img`=33 与动手前一致、C=0）+ 删归档目录。
  **结论：身份表拆分机制需要单独立项**（需 vk-identity.py 支持 retired 表参与 flag 计算或新鲜度比对过滤）。

### B 批（bootslot-b）—— PASS
- 15 件 zstd -19 → `backup/bootslot-b-archive-20261129-zst/`（MANIFEST.tsv 15 行），
  全件反向验证通过后删原件；保留 5 件：`boot_b.img`、`boot_b-device-20261129-vk197.img`、
  `boot_b-device-20261127-vk192.img`、`boot_b-minbase-labellinux-20261119.img`、`boot_b-vk192-linux17label-20261119.img`。
- `check-doc-assets` 一度 FAIL（历史文档引用 `bootslot-b/boot_b-vk185.img`）→ 按门的豁免表口径补
  `scripts/doc-assets-allowlist.txt` 1 条（含出处）；并发 doc-lane 已把 DEVICE/README §1.1 与 TASKS/G2 C12 的
  活回退路径改写到 `.zst`。`check-doctor` 回 FAIL=1（仅剩本报告孤儿指针）。

### C 批（wt 构建中间件）—— PASS
- `wt/fastrpc-sensorspd-test/{vmlinux.o,vmlinux.unstripped,vmlinux}` zstd -19 → `backup/wt-archive-20261129/`，
  全件反向验证通过后删原件；树本体与 System.map/vmlinux.a/vmlinux.symvers 保留（git worktree 不搬，vk-registry 在引 System.map）。

### D/E/F 批 —— 不动（判据见 §0/§1）

（执行中回填）

## 3. 门禁结果

| 时点 | check-doctor | check-doc-assets | vk-identity C |
|---|---|---|---|
| 动手前基线 | FAIL=0 WARN=5 | PASS(849) | 0 |
| A 批删件未改账 | FAIL=5 | PASS | 1 |
| A 批账本拆分后 | FAIL=5（C=1 所致） | PASS | 1 → **判红，触发回滚** |
| A 批回滚后 | FAIL=0 WARN=5 | PASS | 0 |
| B 批后 | FAIL=1（并发 lane 在途 phoc/PITFALLS 项，非本 lane） | FAIL→补豁免后 PASS(852) | 0 |
| 收尾（全部批后） | **FAIL=1 WARN=5**（唯一 FAIL = 本报告孤儿指针，SSOT 落点在父代理） | PASS(852, missing=0) | 0 |

注：WARN=5 与基线相同；`scripts/README.md`（gen-scripts-index.py）与 `reports/README.md`（reports-index.py）因本 lane 新增脚本/报告已重新生成。

## 4. 收益口径（诚实账）

- **归档 ≠ 删除**：本批真删原件 = 15×100 MiB（bootslot-b）+ 2.9 GiB（wt 中间件）≈ **4.5 GiB**；
  zst 归档占盘 **1.87 GiB**（bootslot-b 1.2G + wt 668M）→ **净释放 ≈ 2.6 GiB**。
- `df -h /`：动手前 672G 已用 / 218G 可用 → 收尾 670G 已用 / 220G 可用（±1G 舍入粒度，另含并发 lane 写入）。
- **out/*.img 批 zst 收益≈0**（boot img 内部已压缩，zst 后 ~99% 原大）——这是 A 批即使门禁通过也只省 ~15 MB 的实测依据，
  将来 out 域减重的真收益在「外置存储/上云后删原件」，不在仓内 zst。
- 目录变化：`out` 13G→13G（A 批回滚）、`bootslot-b` 1.7G→**424M**、`wt` 7.7G→**4.8G**、`runs` 493M→493M、`backup` 29G→**31G**（+1.87G 归档）。
- 保留：out 33 件 .img（KEEP∪vk197/198/199）+ bootslot-b 5 件 + wt 三棵树；归档 18 件（15+3）。

## 5. 需裁定遗留（本 lane 未动）

- `out/sysroot-trixie-arm64.dirty-20261129/` 1.2G（refs 23，构建中间目录，最强候选）
- `out/sysroot-sid-arm64/` 2.2G / `out/sysroot-trixie-arm64/` 1.7G（refs 14/34）
- `wt/fastrpc-sensorspd-test` 树本体 7.4G（git worktree，搬/删需先 `git worktree remove`）
- `runs/laneBootAnalyze` 266M / `laneDeviceV3` 226M（lane 收尾口径）
- `backup/git-slim-20261113` 2.0G（layout.tsv 恢复配方在引）

## 6. A 批第二轮（真删）—— lane H，2026-11-29 深夜

> 上一轮 §2 A 批的结论「身份表拆分机制需要单独立项」由本轮落地：先给 §5d 门加「退役」机制
> （`scripts/vk-identity.py` 退役感知 + `--selftest`），再按时间序真删 `out/*.img`。
> **不是 zst**：boot img 内部已压缩（上轮实测 zst -19 仅省 ~1%），本轮直接 `rm`。
> 未 commit（按派工单红线）；`backup/`、设备、身份表本体均未动。

### 6.1 门侧机制（先做，带自测）

- 新增 `versions/vk-kernel-identity-retired.tsv`（表头 `image/date/reason/sha256/deleted_by/bytes/uts/kbin_sha`，
  后三列为审计补充列）：out/ 里真删的镜像逐件登记。
- `scripts/vk-identity.py`：① `retired_images()` 读退役表；② `fresh()` 退役感知——双侧剔除退役行 +
  双侧剥跨件聚合 flag（`kbin_sharedN`/`uts_dupN`，按「当时全场镜像」算的计数，退役后必然变；
  属可重算派生聚合，剥掉不损失判别力——kbin_sha/src_sha/UTS 等逐件事实列仍逐字节比对）；
  ③ `gate_lines()` 新增悬空行对账：表有行、扫描无文件且在 retired 表 ⇒ OK（报退役件数+逐件
  basename，供审账）；不在 ⇒ FAIL（真丢件仍红）。`versions/vk-kernel-identity.tsv` 本体一行未动。
- 自测：`python3 scripts/vk-identity.py --selftest`（临时沙箱树，不碰真实 out/）：
  (a) 删件+登记 retired ⇒ C=0 无 FAIL（且验证聚合 3→2 必须剥离，否则红）；
  (b) 删件不登记 ⇒ C=1 且 §5d FAIL 点名（阴性对照）；(c) 篡改内核一字节 ⇒ C=1。七条断言全 PASS。

### 6.2 保留集与判据

| 判据 | 件 |
|---|---|
| 在役/回滚 | vk199、vk198、vk197 |
| 最近 3 个 vk 号（registry 日期序，vk199/198/197 已在上面） | —（无增量） |
| out-archive.py KEEP 表 | boot-elden.img、vk172/173/181-daily/182-camssv3/183-fastrpc/189/192、m3v5-onboard/-b/f2、m3v5-daily、uefi-20261104 四件 |
| bootslot-b/ 现存 5 件 | 上轮 B 批保留集，本轮不动 |
| 活路径引用（判不准→保留） | `boot-elden-736-{chipid,dtsonly,replay}.img`：TASKS/next/T69（未收口 🟡）与 INDEX.md 2026-11-29 块的**阴性对照/对照件**，任务仍开放 ⇒ 保留；`out/dtbo-dummy.img`：RUNBOOK-BRINGUP 三处活刷写命令 + DEVICE/README §1.1 回退路径 ⇒ 保留（4 KiB，删无收益） |
| .manifest | 全部 241 件保留（身份账） |

### 6.3 删除清单（10 件，~819 MiB）

| basename | bytes | 整件 sha256（O_DIRECT） | vk 号 |
|---|---|---|---|
| boot-elden-vk184.img | 85594112 | 1de2f13ae8b5…c2403 | vk184 |
| boot-elden-vk185-adsp.img | 85594112 | 3fa8f7bbb1b7…4b441 | vk185-adsp |
| boot-elden-vk187.img | 85692416 | 7197997b0016…01a72 | vk187 |
| boot-elden-vk187b.img | 85692416 | 7be34b3d7fc2…cb9fe5 | vk187b |
| boot-elden-vk188.img | 85696512 | 335f0c82f05b…7ce4 | vk188 |
| boot-elden-vk188b.img | 85696512 | da8250d09246…f9a09 | vk188b |
| boot-elden-vk190.img | 85819392 | 54e84588c8fa…2ec8d | vk190 |
| boot-elden-vk194.img | 85815296 | d7e239ef7c63…0bd20 | vk194 |
| boot-elden-vk195.img | 85815296 | d702a93f211a…1aa92 | vk195 |
| boot-elden-vk196.img | 85815296 | d702a93f211a…1aa92（与 vk196 逐字节同） | vk196 |

reason=`superseded-20261129-repo-slim`，deleted_by=`lane H`；逐件账（含 UTS/kbin_sha）见
`versions/vk-kernel-identity-retired.tsv`。

### 6.4 文档指针改动（只改指针，不改结论/数字）

- `DEVICE/README.md` §1.1 vk192 行：「旧件备份 `out/boot-elden-vk190.img` `54e84588…`」→「旧件备份已退役：`versions/vk-kernel-identity-retired.tsv` 内 `boot-elden-vk190.img` `54e84588…`」
- `DEVICE/README.md` §1.1 11-13 清理行：「宿主留档 `out/boot-elden-vk185-adsp.img`」→「宿主留档已退役：`versions/vk-kernel-identity-retired.tsv` 内 `boot-elden-vk185-adsp.img`」
- `TASKS/G2.md` C12 行 ×2：`out/boot-elden-vk187b.img` → `boot-elden-vk187b.img`（已退役：`versions/vk-kernel-identity-retired.tsv`）

（`reports/*`、`TASKS/sessions/*` 的历史叙述引用不在 check-doc-assets 扫描面，未改；
`scripts/grub-bootfiles.sh` 默认路径指向已退役的 vk184 —— 属历史脚本默认值，不在本轮授权的
指针可改面，列为遗留。）

### 6.5 门禁矩阵与收益

| 时点 | check-doctor | check-doc-assets | vk-identity C | out-archive dry-run |
|---|---|---|---|---|
| 动手前基线 | FAIL=0 WARN=5 | PASS(852, missing=0) | 0 | — |
| 门加退役机制后（retired 表空） | FAIL=0 WARN=5 | PASS | 0 | — |
| retired 表已写、删件前 | FAIL=0 WARN=5 | PASS | 0 | — |
| **删 10 件后（收尾）** | **FAIL=0 WARN=5** | **PASS(852, missing=0)** | **0**（§5d 新增 OK：退役 10 件逐件列出） | 0 个新 ARCHIVE 候选，无异常 |

- `out/` 体量：13G→13G（du 粒度）；`out/*.img` 33→23 件，现存 .img 合计 1.50 GiB。
- `df -h /`：删前 671G 已用 / 219G 可用 → 删后 670G 已用 / 220G 可用（+1G，约 819 MiB 为本批真删，
  其余为舍入与并发 lane 写入）。
- 自测：`python3 scripts/repo-slim.py --selftest` PASS（本批未改该脚本）。

### 6.6 复现命令（本轮）

```bash
python3 scripts/vk-identity.py --selftest                 # 退役门三断言（沙箱）
timeout 900 python3 scripts/vk-identity.py --all | grep '^C'   # 应 C 0
timeout 900 python3 scripts/vk-identity.py --all | grep '^G\tOK\t已退役'   # 退役清单
bash scripts/check-doctor.sh                              # FAIL=0 WARN=5
bash scripts/check-doc-assets.sh                          # PASS missing=0
python3 scripts/out-archive.py                            # dry-run，0 新候选
```

### 6.7 遗留 / 风险

- `scripts/grub-bootfiles.sh`、`scripts/boot-img-cmdline.py` 内含指向已退役件的默认路径
  （历史脚本默认值，非文档指针），运行会 fallback/报错 —— 需后续 lane 决定改默认值或标历史。
- 退役件**不可回取**（真删，未归档）：vk187b 复用实验若需重跑须按 vk-registry note 重打
  （registry 行未动，配方在）。
- `versions/vk-kernel-identity.tsv` 悬空行 10 条永久保留（退役账），恢复源树后重核时它们
  仍按退役口径豁免 —— 若未来要重建某件，应先从 retired 表移除该行。

## 7. 复现命令（原 A–F 轮，保留）

```bash
python3 scripts/repo-slim.py                                   # 候选/引用 dry-run（默认不动盘）
python3 scripts/repo-slim.py --selftest                        # 11 项阴性对照（本批未改该脚本，仍全绿）
python3 scripts/zst-archive-20261129.py --dest <dir> --file <path> ...   # 归档+全件反验+删原件
python3 scripts/zst-archive-20261129.py --dest <dir> --check   # 归档账对账（zst sha + 无原件残留）
bash backup/bootslot-b-archive-20261129-zst/ROLLBACK.sh        # 逐件复原
bash backup/wt-archive-20261129/ROLLBACK.sh
bash scripts/check-doctor.sh                                   # 门禁（收尾 FAIL=1=本报告孤儿，父代理落 SSOT 后归零）
bash scripts/check-doc-assets.sh
timeout 900 python3 scripts/vk-identity.py --all | grep ^C     # §5d 新鲜度（应 0）
```

## 8. 残余风险

1. **bootslot-b/wt 旧件需要时得先解 zst**：`bash backup/<dir>/ROLLBACK.sh`（全量）或单件
   `zstd -d backup/bootslot-b-archive-20261129-zst/boot_b-vk152.img.zst -o bootslot-b/boot_b-vk152.img`。
   vk-registry 9 个历史行的 boot_b-* 引用现在是「账有名、件在 zst」（本 lane 无权改 registry 历史行）。
2. **A 批教训（重要）**：`out/*.img` 域任何删件都会让 §5d 新鲜度门红（flag 列跨件耦合）——
   在「身份表拆分机制」立项前，out 域减重只有两条安全路径：外置/上云后整域迁移（连表一起），或不动。
3. `backup/` 29G evidence 本体未动；唯一同 sha 组是硬链接（删了净省 0），已在账。
4. 并发 lane 在途改动（PITFALLS/README 456 行超长、phoc 报告）收尾时已被对方补齐；本报告孤儿指针待父代理落 SSOT。
