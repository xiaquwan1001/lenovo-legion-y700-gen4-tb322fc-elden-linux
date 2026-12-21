# 仓库精简执行报告（A 类，2026-12-08）

> 执行者：worker（叶级）。依据 = `.pi/plans/2026-12-02-仓库精简清单.md` §5「A 类」表。
> 只动 A 类指定面；产物 = `logs/archive-20261208/**` + 本文件。**未 `git commit`、未 `gc`/`prune`、未跑任何设备命令**。

---

## 0. 一页结论

| 项 | 数字 |
|---|---|
| 本轮回收（`du -sh`，MiB） | **706 M** = logs 113 M + `packaging/debian` 496 M + `backup/.triage-trash-20261118-171303` 97 M |
| 本轮回收（apparent bytes，可复算部分） | 120 065 959 B（logs 侧 5 目录 + 57 小目录）+ 516 294 801 B（`.work`）= 636 360 760 B，另 triage 97 M（已删，`du` 值） |
| 归档件数 | **5 个 tarball**（`logs/archive-20261208/*.tar.zst`，合计 2 472 127 B）+ 1 张 `SHA256SUMS` |
| 直接删除件数 | 5 个大目录（转 tarball 后删）+ **57 个 <1 MB 零活引用小目录**（2 324 287 B）+ A8 + A9 |
| 跳过件数 | **4**：A1、A2（目标已在前轮清掉）、A10（清单要求先跑上云包）、A11（无动作） |
| **与判据的差额（须评审知悉）** | 任务书要求「§2 前后差 ≥ 800 MB」，实测 **706 M**（-94 M）。原因见 §3.1：**A1/A2（计划 147 M + 135 M）本轮开工时已不存在**（`logs/` 基线 346 M，而 2026-12-02 审计为 635 M ⇒ 前轮已回收 ≈289 M）。A 类合计跨两轮 ≈ **995 M**，与计划「1 170 MB → 回收 1.0–1.1 GB」一致。**没有为凑数去动 B/C 类或禁区**。 |

---

## 1. 逐件表

`du -sh` = 删除前实测（十进制兆，`du` 输出原样）；tarball = `zstd -T4 -12` 后体积；「验证」= 表里指定的命令或其等价检查的一行结果。

| # | 目标 | 原 `du -sh` / apparent | tarball | sha256 首 16 | 验证（一行） |
|---|---|---|---|---|---|
| A1 | `logs/a-slot-forensics-20261121/` | **开工时已不存在** | — | — | `rg -l -F 'logs/a-slot-forensics-20261121' --glob '!logs/**' .` = 5 命中（`archive/20261219-reports-old/android-a-slot-mech-rejudge-20261121.md` 等，均为结论承接；现为 6 = 加上本报告自身 1 处）；关键件现存 `reports/artifacts/android-a-slot-forensics-20261121/`（736 K，含 `SHA256SUMS.txt`）⇒ 无新增回收 |
| A2 | `logs/uefi-flashed-20261121/` | **开工时已不存在** | — | — | `rg -l -F 'logs/uefi-flashed-20261121' --glob '!logs/**' .` = 2 命中（`archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md`、`archive/20261219-reports-old/disk-audit-20261126.md`；现为 3 = 加上本报告自身）⇒ 无新增回收 |
| A3 | `logs/uefi-esp-probe-20261121/` | 23 M / 24 063 903 B | 2 290 843 B | `019958a36d6d0208` | `zstd -t` 通过（24 074 240 B 解压）；`tar -tf` = 8 entries，首条 `uefi-esp-probe-20261121/BOOTAA64.EFI` |
| A4 | `logs/restore-20261121/` | 9.1 M / 9 437 184 B | 17 921 B | `73ace6c822c6352e` | `zstd -t` 通过（9 441 280 B）；`tar -tf` = 3 entries |
| A5 | `logs/recover-slotguid-20261121-164208/` | 8.3 M / 8 626 176 B | 27 687 B | `da010e3d749a7656` | `zstd -t` 通过（8 642 560 B）；`tar -tf` = 12 entries |
| A6 | `logs/android-s1-20261121-0915/` | 8.2 M / 8 504 788 B | 86 224 B | `317e965c69d6073a` | `zstd -t` 通过（8 509 440 B）；`tar -tf` = 5 entries |
| A7-a | `logs/device-s2-133003/`（清单 B14；零活引用且 ≥1 MB，按本任务 A7 口径归档） | 65 M / 67 109 621 B | 49 452 B | `84ffc3b2ca3daed6` | `zstd -t` 通过（67 123 200 B）；`tar -tf` = 6 entries；`rg` live=0；结论一行：Android s2 133003 观察轮仅含 `observe.log` + `metadata-before-64M.img`，无异常结论 |
| A7-b | `logs/` 其余 **57** 个零活引用 **<1 MB** 小目录（`android-v3-S{1..5}-2026112*`、`arm-t/l-*`、`fastboot-20261121-*`、`h5-*`、`g7-flight2-*`、`recover-slotguid-*-16{2037,2158}`、`device-s2-114432` …） | 合计 2 324 287 B | 不打包（<1 MB，按指令直接删） | — | 逐个 `rg -q -F <path> --glob '!logs/**' .` 零命中后 `rm -rf`；复检后 `logs/` 条目数 229 → 168 |
| A8 | `packaging/debian/.work/` | 497 M / 516 294 801 B | 不打包（scratch，可重建） | — | `git check-ignore -v packaging/debian/.work` → `packaging/debian/.gitignore:2:/.work/`；删除后 `packaging/debian` 509 M → 13 M |
| A9 | `backup/.triage-trash-20261118-171303/` | 97 M（`du`） | 不打包 | — | `sha256sum` 两行同 sha：`d4772c1189b5d438…1705886` = `backup/.triage-trash…/boot_a-pre-uefi-20261108.img` **且** `backup/fw/tb322fc-edl/boot.img` ⇒ 唯一件另有副本，允许删 |

**归档清单（`logs/archive-20261208/SHA256SUMS`）**：

```
019958a36d6d02085f6bca84e94ec6c83ca35b9d4e5e4b1f92ceabbc4e08bd8c  archive-20261208/uefi-esp-probe-20261121.tar.zst
73ace6c822c6352ef00e88acb04abab89c57508d96c3e265efc4ec1dc5ec99ae  archive-20261208/restore-20261121.tar.zst
da010e3d749a76566847a6e7cbad9b90b69498d2b8b113672c767327094d30fa  archive-20261208/recover-slotguid-20261121-164208.tar.zst
317e965c69d6073a1334c64f54bdb33fcb45387951c70225009f244ba4554f43  archive-20261208/android-s1-20261121-0915.tar.zst
84ffc3b2ca3daed630e88a26d3161b7e4de4eb839e8d6a679436419140669789  archive-20261208/device-s2-133003.tar.zst
```

---

## 2. 前后体量与磁盘

| 指标 | 前 | 后 | 差 |
|---|---|---|---|
| `du -sh logs` | **346 M** | **233 M** | **−113 M** |
| `du -sh packaging/debian` | **509 M** | **13 M** | **−496 M** |
| `du -sh backup/.triage-trash-20261118-171303` | **97 M** | 不存在 | **−97 M** |
| **合计** | | | **−706 M** |
| `df -h /` | `937G 779G 111G 88%`（09:0x 基线）… `779G` 已用 / `111G` 可用 | `937G 776G 114G 88%` | 可用 **+3.0 G** |

> `df` 的 3.0 G 增量**大于**本轮的 706 M：同窗口还有仓库外的其它写盘活动（`~/elden-cache` 等），本轮**只归属 706 M**，其余不认领。
> logs 侧「apparent 回收 120 065 959 B − tarball 保留 2 472 127 B = 117 593 832 B（112.1 MiB）」，与 `du` 的 −113 M 互相印证。

---

## 3. 跳过项与理由

| # | 目标 | 状态 | 理由 |
|---|---|---|---|
| A1 | `logs/a-slot-forensics-20261121/` | **跳过（已不存在）** | 2026-12-02 审计时 147 M；2026-12-08 开工实测 `du -sh` = `MISSING`。`logs/` 总基线 635 M → 346 M 与之吻合 ⇒ 前轮已归档/清掉；关键件仍在 `reports/artifacts/android-a-slot-forensics-20261121/`（736 K + `SHA256SUMS.txt`）。本轮无从回收，**不重建、不重复归档**。 |
| A2 | `logs/uefi-flashed-20261121/` | **跳过（已不存在）** | 同上（计划 135 M，实测 MISSING）；结论仍在 `archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md` 两处引用。 |
| A10 | `.pi/sessions/subagent-artifacts/`（245 M） | **跳过** | 清单对该条的前置条件是「**先跑一次上云包**（`scripts/pack-cloud-backup.sh` 引它）」——本轮未被授权跑上云包，故按任务书跳过。 |
| A11 | `archive/artifacts/*.tar.zst`（8 件 / 45 M） | **无动作** | 已是 zstd 态，清单本身标「无动作，只登记」；再压 0 收益。 |

**另注（未动、非本轮授权面）**：`logs/archived-20261204/forensics-20261120-21.tar.zst`（112 M）有活引用，保留；`logs/a-slot-analysis-20261121/`（9 M）有活引用，保留。

---

## 4. C 类未动声明

以下按清单 C 类与任务书硬禁区**一律未动**（无读取以外操作、无 mv/rm/tar）：

- `out/**`、`backup/fw/**`、`backup/official-rom-15.10.259/**`、`backup/stock-259/**`、`reports/artifacts/**`
- `.git/**`、`wt/**`、`bootslot-b/**`、`assets/**`
- `TASKS/**`、`INDEX.md`、`PITFALLS/**`、`.pi/pending/ledger.jsonl`
- 任何 git 写操作（`commit`/`gc`/`prune`/`add`）；任何设备命令（`ssh 192.168.7.1`/`adb`/`fastboot`/`device-job.sh`）

`git status --porcelain` 复核：仅两条 untracked（`.pi/plans/2026-12-08-第六十三轮/`、`TASKS/sessions/2026-12-08-第六十三轮.md`，均为 harness 会话件），**不含任何被删件**（被删面全在 `.gitignore` 内：`.gitignore:54:/logs/`、`packaging/debian/.gitignore:2:/.work/`、triage 目录亦未跟踪）。

---

## 5. 复现 / 校验命令

```sh
cd /home/xuqianhui/y700-elden
ls logs/archive-20261208/*.zst | wc -l            # 5  = §1 tarball 行数
for f in logs/archive-20261208/*.tar.zst; do zstd -t "$f"; done   # 全通过
(cd logs && sha256sum -c archive-20261208/SHA256SUMS)            # 5 行全 OK（路径前缀 = archive-20261208/）
git status --porcelain | grep -E 'logs/|debian/.work|triage-trash' || echo "no deleted-scope entries"
du -sh logs packaging/debian
```
