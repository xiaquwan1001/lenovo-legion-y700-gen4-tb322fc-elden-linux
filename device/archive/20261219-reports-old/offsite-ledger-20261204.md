# 第九轮 lane G — 「已删的本地备份其实在科大云盘」入账（2026-12-04）

> 一句话：`backup/out-history-20261105` 在 2026-12-03 被上云后本地删除，但仓内**零记录** ⇒
> check-doctor §5d 把它覆盖的 **109 件 `out/*.img` 判成「真丢件」**。本轮把这句话落成数据 + 改门 + 改文档：
> `05-vk.sh` 的 `[FAIL]` **21 → 20**，新增一条 `[warn] 云盘归档 109 件…`，判别力（未登记 = FAIL）保留。
> 云端读数抄录与恢复方式 = `archive/20261219-reports-old/cloud-archive-20261203.md`（同一批云盘归档的取证件，本报告只记执行账与门读数）。

## 0. 判据与产物对照

| 事 | 判据（可复跑） | 产物 |
|---|---|---|
| 覆盖性核对 | `python3 scripts/vk-identity.py --all` 取「真丢件」行的 109 个 basename，逐个查 `versions/out-images-sha256-20261105.tsv` 中 `path == backup/out-history-20261105/<basename>` 的行 | §1：**109/109 覆盖，未覆盖清单为空** |
| 云盘实物 | `timeout -k 5 180 env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone lsl\|cat pan:backup/archive-20261203`（只读） | `versions/offsite-archives.tsv`（新，1 数据行 / 9 列）+ `archive/20261219-reports-old/cloud-archive-20261203.md` |
| 逐件豁免账 | `versions/vk-kernel-identity-retired.tsv` 追加 109 行（`reason` 以 `offsite:` 开头） | 只追加：数据行 12 → 121，HEAD 的 12 行逐字保留（脚本比对 = 前缀相同） |
| 门三态 | `bash scripts/doctor/05-vk.sh`；`python3 scripts/vk-identity.py --selftest` | §2/§3：FAIL 21→20、WARN 3→4、ok 4→4；selftest 6→12 用例、rc=0 |
| 文档 | 四处旧「它在本地」的说法 | §4 |

## 1. 覆盖性核对 = 109/109（证据链 = ①，未用 ③）

- 取数：`--all` 的 `G\tFAIL\t身份表有行但镜像文件缺失且未登记退役…` 行按空白切词 = **109 个 basename**
  （与 `05-vk.sh` 那条 `[FAIL]` 同源）。
- 核对：对每个 basename，在 `versions/out-images-sha256-20261105.tsv`（2026-11-05 基线，
  sha 为 **O_DIRECT** 读所得，纪律 = `PITFALLS #513`）找 `path` 列 = `backup/out-history-20261105/<basename>` 的行。
- 结果：**109/109 命中，未覆盖清单为空**。附带体检：该表指向该目录的数据行 = **110** 行（多出的 1 行 =
  `dtbo-dummy.img`，它仍在 `out/`，不属缺失集）；`path != 目录+basename` 的行 = 0；sha 非 64 hex 的行 = 0；
  名字重复 = 0；109 件全部有字节数。
- 证据链选择：用 **①**（仓内逐件 sha 账）。**未** 用 ③（`rclone cat | tar --list`）：
  ① 已 100% 覆盖，③ 要全量下载 7.4 GB 且无新增信息。**代价 = 0 字节下载**（除 `lsl`/两个 `cat` 的 4.3 KB）。
- 一致性抽查（口径差异，非错误）：基线的 `kernel_release_normalized` 与身份表 `img_uts` 有 1 行不同
  = `boot-elden-vk163.img`（基线 `…-g24223e44ad80-dirty` vs 身份表 `…-g24223e44ad80-dirty-debug-vk163`），
  属 LOCALVERSION 后缀在两表归一化程度不同；两表的 **sha256/bytes 全部一致**（0 mismatch）。
- 归档内含 141 个 `.img` 而基线只有 110 行指向它（差 31 件，`ARCHIVE.tsv` 本体在归档里、本地无副本）：
  差额**不在本轮 109 件范围**，故不写「已全部对上 141 件」——只登记事实：`covers` 列写 109 件 +
  「归档本体另含 ARCHIVE.tsv + ROLLBACK.sh，共 141 个 .img」。

## 2. 门读数（改前 / 改后，同一条命令）

`bash scripts/doctor/05-vk.sh`（注意：`_lib.sh` 的小写标签是 `[warn]`，不是 `[WARN]`）

| 计数 | 改前 | 改后 |
|---|---|---|
| `[FAIL]` | **21** | **20** |
| `[warn]` | 3 | **4**（+1 = 新的云盘归档条） |
| `[ok]` | 4 | 4 |

新增 WARN 原文（开头，尾部为 109 个 basename）：

```
[warn] 云盘归档 109 件（本地已删，可在 backup/out-history-20261105 ⇒ pan:backup/archive-20261203/y700-out-history-20261105.tar.zst 恢复；台账 versions/offsite-archives.tsv，逐件 sha 账见 versions/vk-kernel-identity-retired.tsv 的 offsite 行）：boot-elden-dtbo1.img …
```

剩余 20 条 FAIL 逐类（**三类都不在本 lane 范围，如实登记为后续债**）：

| 类 | 条数 | 内容 | 归属 |
|---|---|---|---|
| `uts_dup*` 命名硬错 | **18** | `lts72-*`（20261203 系列 8 条）、`t82-*`（20261203/04 系列 7 条）、`m3v5-onboard` / `m3v5-onboard-b` / `vk183-fastrpc`（3 条） | 后续债：这些是当前在盘新件复用同一 UTS 串，需按 `vk-ledger-known-issues.tsv` 逐件裁定或重编改名 |
| 源树缺失未登记 | **1** | `源树缺失且未在 versions/kernel-src-archive.tsv 逐行登记 → t82-*`（6 件，src_sha `a6726a2def8f`） | 后续债：`versions/kernel-src-archive.tsv` 只有 81 行、无 `t82*`；补登记属另一 lane |
| 身份表「过期」 | **1** | `[FAIL] 内核身份表已过期 → 跑 scripts/vk-identity.py > versions/vk-kernel-identity.tsv` | 后续债：`C=1` 的实测根因**不是**本轮改动——现扫盘已不含 22 个名字（`vk172/vk173/vk189/vk192/vk197/vk198/vk199/vk181-daily/vk182-camssv3/m3v5-*/736-*/dtbo-dummy/uefi-20261104R*-r1` 等）而它们仍在身份表里，且**不在** `out/`、也不在 retired 表；解法只能是「退役登记」或「重出镜像」，两者都不是本 lane 授权（重生成整表 = 项目硬禁令）。 |

- 本轮**没有**制造新 FAIL：改前那 21 条里被消掉的**只有**「真丢件 109 件」这一条，其余 20 条改前改后逐字相同。
- **方法学留档（两次弯路，别重犯）**：想拿「改前 G 段状态计数」做前后对照，两条省事的路都是错的——
  ① `git show HEAD:scripts/vk-identity.py` 跑临时副本：退役台账是**磁盘共享状态**，HEAD 副本照样读到我新加的
  109 行（实测输出变成「已退役镜像 119 件」、真丢件条消失）；
  ② `git worktree add --detach /tmp/g-head-wt HEAD` + `VK_ROOT=/tmp/g-head-wt`：数据是真的 HEAD 态，但
  `out/` 也跟着变成 HEAD 的 38 件镜像 ⇒ 那 18 条 `uts_dup` 新构建 FAIL 全部不成立（实测 = G: FAIL 1 / OK 3）。
  ⇒ 结论：**改前 = 本轮改前的实跑存档**（`/tmp/g-05vk-before.txt`：`[FAIL] 21` = 18 命名 + 1 源树 + 1 真丢件
  + 1 身份表过期；`[warn] 3`；`[ok] 4`），**改后 = 现跑**（`[FAIL] 20` = 18 命名 + 1 源树 + 1 身份表过期；
  `[warn] 4`；`[ok] 4`）。`--all` 的 `G` 段与 `05-vk.sh` 的 `[FAIL]` 差 1 条 = 后者多一条脚本自身的
  「身份表已过期」分档（`C=1` 触发，见 §2 第三类）。`--no-cache` 复跑同读数（排除载荷缓存干扰）。

## 3. selftest（改前 / 改后）

入口 = `python3 scripts/vk-identity.py --selftest`（沙箱 = `VK_ROOT` 临时目录，不碰真实 `out/` 与身份表）。

| | 改前 | 改后 |
|---|---|---|
| 用例数（`PASS` 行数） | **6** | **12** |
| rc | 0 | **0** |

新增 6 条（(d) 组）：普通退役⇒OK / `offsite:`⇒WARN（并给出云端位置与台账）/ offsite 件不得混进
「已退役（真删）」的 OK 文案 / 未登记⇒FAIL 且点名 / 三态同时成立 / 台账查不到该键⇒写「未登记」而非编造恢复位置。
旧 6 条（baseline + (a)(b)(c)）全部仍 PASS，文案未改。

**会绿也会红**（变异测试，改的是临时副本，真件未动）：

| 变异 | 期望 | 实测 |
|---|---|---|
| `off = sorted(...)` → `off = []`（退回改前行为：offsite 当普通退役） | 新用例必须红 | `rc=1`，首个红 = `(d) offsite 登记行 ⇒ WARN 且给出云端恢复位置与台账` |
| `outsite_remotes()` 读错列（`cols[1]`→`cols[0]`） | 新用例必须红 | `rc=1`，同上 |

沙箱另补了一份 `versions/vk-registry.tsv`（`vk900`，镜像名改成 `boot-elden-vk900{a..d}.img`）：
否则 §5(L) 的「registry 无任何 vk 行」会让沙箱恒 `rc=1`，(d) 的 OK/WARN 断言只能靠子串猜、抓不到状态错位。

## 4. 文档四处（每处一行 diff 摘要）

| 位置 | 改法 |
|---|---|
| `versions/backup-manifest.tsv:27` | `KEEP-CRITICAL` → **`KEEP-OFFSITE`**；理由列写云端路径 + 7,978,960,432 B + sha256 `52b54974…` + 「本地删除 2026-12-03，恢复见 `versions/offsite-archives.tsv`」+ 绕代理的取法；`alt_source` = 「云盘 …（唯一副本; 本地零副本）」；`sha_or_dirhash` 列改指 `versions/out-images-sha256-20261105.tsv` 的 path 列（原 dir-hash 已无从现算） |
| `TASKS/G1.md:5`（② 那一句） | 「② `backup/out-history-20261105/<件>`（归档目录）」→「② **本地已删、在云盘** `pan:backup/archive-20261203/y700-out-history-20261105.tar.zst`，逐件 sha 见 `archive/20261219-reports-old/out-archive-20261105.md` 与 `versions/out-images-sha256-20261105.tsv`，取回见 `versions/offsite-archives.tsv`」 |
| `RESOURCES/README.md:168 / :332 / :367` | ① f2fs 物料：`backup/out-history-20261105/…img` → 「**云盘归档（本地已删）**」+ `rclone copy` 取回一行 + 注明同名 `.manifest` 仍在本地 `out/`、上机只需 `bootslot-b/` 签名件；② B3：`✅ 2026-11-05 已执行` 前加 `⚠ 2026-12-03 已上云删本地`（原 11-05 文字降级为「历史」）；③ 镜像清点：查全命令去掉已失效的 `backup/out-history-*/` glob，改指两本账 + 明示「`ARCHIVE.tsv` 已随目录上云，本地无此文件」 |
| `INDEX.md` §0 | 追加一行口径：`check-doctor --fast` FAIL=0 不代表 vk 门是绿的——**fast 档不跑 05-vk**（`05-vk.sh` 只在全量档 `ALL` 里），全量档现红 **20** 条（18 `uts_dup` / 1 源树未登记 / 1 身份表 C=1）+ 1 条「云盘归档 109 件」WARN |

`reports/README.md` 由生成器 `scripts/reports-index.py` 重生成（新报告需入索引，§31 门要求）：
1194 篇，diff = +58/−48（**含其它会话未提交的 6 篇报告**：`bot-review-series-backfill-20261204`、
`d10-monitor-20261204-a`、`panel-core-v4-sashiko-20261204`、`preflight-tree-ref-accept-20261204`、
`upstream-blob-baseline-plan-20261204`、`cloud-backup-manifest-20261016`）⇒ 提交时注意归属。

## 5. 未做 / 边界（如实）

- **未下载归档**：覆盖性核对由 ① 完成，③ 无必要 ⇒ 云盘只做了 4 次只读调用。
- **未做回取演练**：`y700-out-history-20261105.tar.zst` 的 `sha256sum -c` 实测仍缺（需 7.5 GB 落盘窗口），
  已登记在 `archive/20261219-reports-old/cloud-archive-20261203.md` §6。
- **未动那 22 个新悬空件**：见 §2 第三类，属「退役登记 vs 重出镜像」裁决，不是本 lane 授权。
- **未碰**：`TASKS/NEXT.md`、`TASKS/UPSTREAM.md`、`TASKS/G2.md`、`patches/**`、`scripts/check-doctor.sh`（lane F）、
  `scripts/atl-run.sh`（lane C）、`reports/d10-*`、`reports/bot-review-*`、`reports/t105-*`；
  设备零接触；无外发；无 `rm/mv` 备份件；云盘零写；无 `pkill -f`/`pgrep -f`。
- **禁令复核**：`python3 scripts/vk-identity.py`（无参全量重生成）**未跑过一次**——本轮只跑过
  `--all` / `--selftest` 与写临时文件 `/tmp/g-freshtable.tsv` 的一次 stdout 重定向（只写 `/tmp`，
  **未** 重定向到 `versions/vk-kernel-identity.tsv`；该文件 git diff 为空，已核）。
- 派生件说明（两件，均超出「只许这些」清单，理由与归属）：① `reports/README.md` = 生成器产物，§31 门要求（不重生成则该门 FAIL）；② `RESOURCES/README.md` 第 381–383 行追加一条指针，让新报告在角度层有合规指针（否则 §33 孤儿门 +1 条 FAIL，本轮新物不让既有门变红）。§33 现仍红 1 条 = **5 篇他人未提交的孤儿报告**（`bot-review-sweep-20261204-d`、`d10-monitor-20261204-d`、`gate-user-display-leak-20261204`、`panel-v3-send-rereview-20261204`、`upstream-rebase-gates-20261204`），**我这两篇都不在孤儿清单里**（已实测）。另：`python3 scripts/reports-index.py` 与 `reports-orphan-check.py --check` 属既有工具，本轮只跑不改。
- 派生件说明（门本体）：`scripts/vk-identity.py` 的改动 = 新增 `_retired_rows()` / `offsite_remotes()` +
  `gate_lines()` 末尾分组 + selftest (d) 组；`retired_images()` 的对外语义不变（仍返回 basename 集合，
  offsite 行同样算「退役」，只是**报法**不同）⇒ 新鲜度门 `fresh()` 的退役感知不受影响。
