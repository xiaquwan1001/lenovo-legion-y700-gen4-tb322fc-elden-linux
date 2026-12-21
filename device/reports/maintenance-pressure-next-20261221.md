# 维护压力下一轮（P2，2026-12-21）

> 依据：`device/reports/maintenance-pressure-audit-20261221.md` §3（未删除、下一批候选）。
> 范围：本仓库活跃树（分仓后新布局）；**零设备写、未外发、未 push**；不动 `kernel/audio`、`kernel/sensors`；不碰 `kernel/cache` / `device/backup` / `device/out`。

## §0 一句话结论

**归档 22 个文件（226,664 B，`device/archive/2026-12-21-maintenance-next/`，逐件 sha256 见同目录 `MANIFEST.tsv`）＋ 删除 6 个 kbuild 生成副产（806 B）＋ 给 20 个 `*/archive/` 目录加 `.ignore`（默认检索可见 archive 文件 1,622→91，少 1,531 个）；重算新布局脚本入口 481 个 `.sh/.py`：LIVE 406 / HIST-ONLY 73 / ZERO 2（归档前 HIST-ONLY 74；见 §1.2 自引用注）。**
`bash -n` 656 个在役 `.sh` 全过；MANIFEST 22 条 sha 复核 0 错；`device/scripts/cache-audit.sh --check` 主仓 PASS（worktree 因 git-ignored 大件未随检，见 §4 说明）；`reports-orphan-check.py` 与 `static-scan.py` 已随元数据/分仓出仓，本轮用等价零引用扫描替代（§4）。

## §1 新布局重算（改动前→后）

### 1.1 口径

- 扫描面 = 受跟踪的 `*/scripts/**` 下 `.sh/.py` 入口（排除 `archive/`、`reports`、`reference/`、`backup` 路径；含各主题 `scripts/` 子目录 `probes/tools/dev/...`）。rootfs 脚本另算（`device/rootfs/**`，本轮 ad-hoc 判 3 件，见 §2）。
- `live` = 在 `docs/`、`scripts/`、`patches/`、`packaging/`、`rootfs/`、`pitfalls/`、根 `README/AGENTS` 等非历史面出现文件名；`hist` = 只在 `reports/`、`archive/`、`drafts/` 出现（沿用旧 `scripts-inventory.tsv` 口径）。
- 计数差异（旧 48 HIST-ONLY → 新 74）：① `TASKS/`、`INDEX.md`、`SESSIONS/` 已移出仓库，原靠它们判 LIVE 的条目（如 `kernel/upstream/scripts/upstream-*.py`）降到 HIST-ONLY；② 分仓把 `scripts/` 拆到 26 个主题目录，子目录/探针首次纳入；③ rootfs 5 条不再计入 `*/scripts`。

### 1.2 计数

| 面 | 前（HEAD c29700f316） | 后（本提交） |
|---|---:|---:|
| `*/scripts/**` `.sh/.py` 入口 | 483 | 481 |
| ├ LIVE | 406 | 406 |
| ├ HIST-ONLY | 74 | 73 |
| └ ZERO | 3 | 2 |
| `device/scripts` 顶层文件 / 全树受跟踪 | 190 / 230 | 188 / 224 |
| `device/reports` 受跟踪文件 / 字节 | 1,626 / 50,332,816 | 1,610 / 50,123,297 |
| `device/pitfalls` 文件 / 字节 | 300 / 1,205,192 | 300 / 1,205,398 |
| `*/archive/**` 受跟踪文件 | 2,177 | 2,221 |
| 默认 `rg` 可检的 archive 文件 | 1,622 | **91**（仅 `kernel/audio/archive` 61 + `kernel/sensors/archive` 30，本轮边界不动） |
| 全仓受跟踪文件 / 字节 | 11,654 / 272,422,015 | 11,671 / 272,448,626（本报告 16,174 B 计入后） |

> 注：上表「后」列含本报告自身在 `reports/` 的引用——`device/scripts/probes/ab-slot-mark.sh` 由 ZERO 归 HIST-ONLY；报告落盘前实测为 LIVE 406 / HIST-ONLY 72 / ZERO 3。

复算命令（改动前/后各跑一次；实跑脚本见 §7 附录）：

```bash
# 把 §7 附录脚本存为 /tmp/scan_scripts.py 后执行：
python3 /tmp/scan_scripts.py
# 一次跑完打印 LIVE / HIST-ONLY / ZERO 计数与逐条清单（基线 HEAD c29700f316 = 483/406/74/3；本轮后 = 481/406/72/3）
```

### 1.3 本轮归档的脚本/配置（高置信）

| 原路径 | 字节 | 依据 |
|---|---:|---|
| `device/scripts/lib-dump-verdict.sh` | 1,860 | 零 source 消费者；仅自身头注/过时 inventory 提及；现行判定走 `dump-verdict.py`；audit §3 明列 |
| `device/scripts/lib-gate-report.sh` | 2,901 | 零 source 消费者；仅自身头注/过时 inventory 提及；audit §3 明列 |
| `device/rootfs/debian/import-waydroid.sh` | 4,863 | 一次性 Alpine→Debian Waydroid 迁移；Alpine 根退场、现根 mobian；零在役调用；audit §3 明列 |
| `device/rootfs/debian/install-overlay.sh` | 4,103 | 旧 Debian/linux17 根 overlay 推送；现根为 `/opt/elden/mobian-rootfs-20261219`；零在役调用；audit §3 明列 |
| `device/rootfs/fix-image-adsp.sh` | 970 | 硬编码旧机路径 `/home/xuqianhui1001/y700-elden/rootfs`（不存在）；零引用；audit §3 明列 |
| `device/versions/shell-hygiene-baseline.txt` | 2,448 | 对应检查器 `check-shell-hygiene.py` 已不在仓、全仓零引用、条目全是分仓前旧路径 |

### 1.4 未归档（列候选，未动）

- `device/scripts/trim2-20261205-rollback.sh`：仍是 12-05 精简的回滚凭证（`device/versions/trim2-20261205.tsv` + `kernel/cache/trim2` 出仓件仍在），移动会破坏其 `REPO=$(dirname "$0"/../..)` 解析与 61 行 `doc-assets-allowlist.txt` 文案；**保留原位**，audit 也允许「保留作回滚凭证」。
- `droidloom/scripts/droidloom-{54,55,57}-upgrade.sh`、`droidloom-58-vendor-only.sh`、`droidloom-67-upgrade.sh`：HIST-ONLY，属 52→67 升级链组（9 版）；`58/59` 已带 `ELDEN_ALLOW_RETIRED` 守卫，整链裁撤需 owner 裁定（旧 audit B 类）。
- 探针/Denial/构建器类：`ime/scripts/probes/ime/*`、`kernel/*/scripts/probes/*`、`device/scripts/probes/*`、`phosh/scripts/ux-*.sh`、`kernel/upstream/scripts/upstream-*.py` 等——被 reports/pitfalls 当手工工具或可复现配方引用，未删；3 个零引用（`device/env-pass/scripts/{backup-linux,gaming-mode}.sh`、`device/scripts/probes/ab-slot-mark.sh`；后者因本报告引用计入 HIST-ONLY）是设备侧手工入口（由 autotest/人工传参，非静态引用），保留。
- 退役头与活引用冲突 4 例：`device/scripts/eldroid-bootctl`（packaging 镜像+docs）、`device/scripts/fix-ab-mark-successful.sh`（`deploy-desktop-shell.sh:504,521`、`slot-switch.sh` 在用）、`device/scripts/openrc-enable.sh`（packaging/MANIFEST+initramfs）、`kernel/wifi-bt/scripts/ath12k-load.sh`（MANIFEST/CAPABILITIES）；**不得按头注归档**，留待下一轮改头注/口径。
- 旧 `device/versions/scripts-inventory.tsv`（692 行，全旧根 `scripts/` 路径；生成器 `static-scan.py` 已删）与 `device/reports/README.md`（写 628 篇，现 364 篇；生成器 `reports-index.py` 已删）：**过时生成物**，列下一轮重生成或归档候选，本轮未手改。

## §2 本轮归档 / 删除清单

### 2.1 归档到 `device/archive/2026-12-21-maintenance-next/`（22 件 / 226,664 B）

- 报告/旧轮（16）：`device/reports/dual-dm-20261204/`（1）、`device/reports/lanes-20261014/`（8）、`device/reports/m8ab-build-20261029-provenance/`（1）、`device/reports/{asset-inventory-20261101,integrity-audit-20261105,gate-matrix-20261201,gate-matrix-20261202,mail-status-20261111,pitfalls-body-backfill-20261120}.tsv`（6）。判据 = 日期 ≤2026-12-04 + 全仓零引用（`reports/archive` 之外无文件名命中）；2026-12-20 后活跃证据未动。
- 脚本/配置（6）：§1.3 五件 + `device/versions/shell-hygiene-baseline.txt`。
- 逐件：`device/archive/2026-12-21-maintenance-next/MANIFEST.tsv`（`action=archive` 22 行，含 bytes/sha256/reason）；回滚说明：同目录 `README.md`（按 `orig_path ← archive_path` `cp -a` 或 `git revert`）。
- 指针同步（3 文件）：`device/pitfalls/sessions/102-*`（2 处）、`140-*`（1 处）改指归档 `install-overlay.sh`；`waydroid/pitfalls/sessions/104-*`（1 处）改指归档 `import-waydroid.sh`；`device/pitfalls` 字节 +206。

### 2.2 删除（6 件 / 806 B，均为 kbuild 生成副产）

| 路径 | 字节 | 说明 |
|---|---:|---|
| `device/scripts/ramoops-forensics/pstore_pat.mod` | 15 | 生成副产（`.mod`） |
| `device/scripts/ramoops-forensics/pstore_pat.mod.c` | 373 | 生成副产（`.mod.c`） |
| `device/scripts/ramoops-forensics/pstore_probe.mod` | 17 | 生成副产 |
| `device/scripts/ramoops-forensics/pstore_probe.mod.c` | 373 | 生成副产（与 pat 同内容） |
| `kernel/build/scripts/ramoops-forensics/Module.symvers` | 0 | 生成副产 |
| `kernel/build/scripts/ramoops-forensics/modules.order` | 28 | 生成副产 |

- 上一轮 `2026-12-21-residual-paths-cleanup.md` §6 明确「同两目录余下构建副产未动，留待判」；本轮清完（上一轮已清 11 个 `.cmd`）。源 `.c`/`Makefile` 全在，可重编。
- `.gitignore` 同步加 4 条通用规则：`*.mod`、`*.mod.c`、`Module.symvers`、`modules.order`（防再入库）。

### 2.3 检索面收口：20 个 `*/archive/.ignore`

- `atl/archive`、`device/archive`、`droidloom/archive`、`gaming/archive`、`ime/archive`、`phosh/archive`、`waydroid/archive`、`kernel/{build,camera,display,dts,haptics,interconnect,power,storage,thermal,uefi,usb,virtualization,wifi-bt}/archive` 各加 `.ignore`（内容 = `# 归档目录：默认检索跳过本目录全部内容` + `*`，与 `device/archive/20261219-reports-old/.ignore` 同形）。
- 未加：`kernel/audio/archive`、`kernel/sensors/archive`（本轮边界「不动这两目录」）；两者共 91 文件仍可被默认 rg 命中，列入下一轮。
- 实测：`rg -l dwc3 kernel/usb/archive` 改动前 112 → 0；`rg --no-ignore -l dwc3 kernel/usb/archive` 仍 112（历史可查）。默认可检 archive 文件 1,622 → 91。

## §3 报告 / 踩坑去重与过时处理

- **踩坑去重**：对 487 篇主题 pitfalls `sessions/*.md` 重跑规范化（去日期/编号/path）24-char shingle 候选 + `SequenceMatcher`：**0 组相似度 >0.55 的近重复**；上轮 51 处重复回填块已是指针（79 个「## 索引回填」块保留）。本轮零删改，不制造锚点风险。
- **报告精确重复**：`*/reports/**.md` 768 篇按 sha256 **0 组完全重复**；`*/reports/artifacts|trials` 151 组 sha256 相同（冗余 4,886,751 B，如 3×1.19MB `dmesg.txt`、重复 `grab.png`/`dmesg`），因是同批次独立试验原样证据，本轮**不删**，列入下一轮去重候选（建议只去「同目录内可见重复」并留 sha 账）。
- **旧轮零引用归档**：§2.1 的 16 件（3 个目录 + 6 TSV），满足「旧日期 + 全仓零引用 + 非 12-20 后活跃证据」。
- **过时生成物（未动，见 §1.4）**：`device/versions/scripts-inventory.tsv`、`device/reports/README.md`。`reports-orphan-check.py` 已出仓，无孤儿门可跑；用零引用扫描替代（§4）。

## §4 验证

| 命令 | 结果 |
|---|---|
| `bash -n` 在役全部 `.sh`（`git ls-files '*.sh'` 排除 `*/archive/*`） | **656/656 通过，FAIL=0**；归档内 `.sh` 另跑 0 错 |
| `MANIFEST.tsv` 逐行校验（22 archive 行 bytes+sha256） | **22/22 一致，0 错** |
| `bash device/scripts/cache-audit.sh --check`（主仓 `~/y700-elden`，同 HEAD，只读） | **PASS：缓存台账一致（20 条已核对；cache zone = 5 项）** |
| 同上（worktree） | rc=1：9 条 `台账登记但磁盘不存在`（`kernel/cache/*`、`device/out/*`、`.pi/sessions`、`device/logs|runs|wt`）——**worktree 未物化 git-ignored 大件**，非本轮引入；改动前后同态 |
| `rg -l dwc3 kernel/usb/archive` vs `--no-ignore` | 0 vs 112（`.ignore` 生效） |
| 旧路径残留扫描（移动 5 脚本 basename，排除 `archive/`、`reports/` 历史行） | 0（`device/versions/scripts-inventory.tsv` 与历史报告行除外，已标过时） |
| 脚本重算（附录 §7 实跑） | 481 `.sh/.py`：LIVE 406 / HIST-ONLY 73 / ZERO 2（归档前 74；见 §1.2 注） |
| `git status --porcelain` | 工作区无未跟踪大件；改动仅本轮项（含本报告） |

> `reports-orphan-check.py --check`、`static-scan.py --inventory` **已不在仓**（随 `scripts/` 元数据移出到 `~/backup/y700-meta-20261221`，见 `2026-12-21-compat-links-and-script-paths.md` §4），本轮不伪造其输出。

## §5 剩余压力与下一轮候选

- 持久大件（主仓 `du -sh`，只读实测、未动）：`device/out` **54G**、`kernel/cache` **58G**、`device/backup` **30G**（任务背景 69G/56G/30G 为时点读数；此三面本轮零触碰）。
- 报告面：`device/reports` 受跟踪 50,123,297 B（`du -sh` 主仓含 ignored 72M）、`droidloom/reports` 23,480,513 B（主仓 du 37M）；`phosh/reports` 3.6M、`atl/reports` 4.8M。
- 高价值下一轮：
  1. **>14 天报告归档批**：以 2026-12-21 计（cutoff < 2026-12-07）尚有 **102 篇 md**（device 45 / droidloom 14 / atl 19 / gaming 12 / phosh 2 / kernel dts 4 / wifi-bt 6）；需重写 references（旧 `reports-archive-old.py` 已出仓，得先重造归档器或手工 manifest）——**建议单独一轮，不混入本轮**。
  2. `droidloom/reports/artifacts/.../org.fossify.keyboard_14.apk` **17,098,779 B**（单件最大，可重下）；`kernel/display/scripts/probes/q28latch/{dsidump,dsistat}` 各 709,280 B ELF；`kernel/uefi/reports/artifacts/uefi-retest2-20261114-220325/grubaa64-arming-v7.efi` 9.5M —— 建议出「大二进制出库/压 zstd」清单 + 批准后再动。
  3. **重复证据去重**（151 组 / 4.89MB，§3）与 `device/reports/artifacts`/`trials` 加 `.ignore`（先裁再减检索面）。
  4. `droidloom` 升级链 9 脚本整组裁撤；`trim2-20261205-rollback.sh` 去留（需 owner 拍板是否仍保回滚）；4 例「RETIRED 头注 vs 活引用」改口径。
  5. `device/versions/scripts-inventory.tsv`、`device/reports/README.md` 过时生成物重生/归档；`kernel/audio/archive`、`kernel/sensors/archive` 补 `.ignore`（待该两目录 worker 放开）。
  6. `device/versions/retired-scripts.tsv` 47 条 `archived_to` 指 `archive/2026-12-21-retired-scripts/`（该目录已随分仓迁 `~/backup/y700-meta-20261221/archive/`，仓内不存在）——只做台账/指针勘误，不恢复大档案。

## §6 回滚与边界

- 提交：本文件所在提交（单提交，仅本 worktree；未 push）。
- 回滚：`git revert <commit>`；归档件按 `MANIFEST.tsv` 的 `orig_path ← archive_path` 可逐件 `cp -a` 回位；删除件 `git checkout <commit>^ -- <path>`；`.ignore` 20 件直接 `git rm`；`.gitignore` 4 行回退。
- 未做：未 push；未碰设备；未动 `kernel/audio`、`kernel/sensors`（含其 archive）；未删/清 `kernel/cache`、`device/backup`、`device/out`；未 .gitignore 大二进制/缓存；未手改生成物。

## §7 附录：脚本重算实跑脚本

```python
import subprocess, os, re, collections, json
files=[f for f in subprocess.check_output(['git','ls-files','-z']).decode('utf-8').split('\0') if f]
def is_script_dir(f):
    parts=f.split('/')
    if '/reports/' in '/'+f or '/archive/' in '/'+f or '/reference/' in '/'+f or '/backup/' in '/'+f or '/out/' in '/'+f:
        return False
    return 'scripts' in parts[:-1]
scripts=[f for f in files if is_script_dir(f) and not f.startswith('device/reports/')]
text={}
for f in files:
    try:
        if os.path.getsize(f)>2_000_000 or os.path.islink(f): continue
        b=open(f,'rb').read()
        if b'\0' in b[:4096]: continue
        text[f]=b.decode('utf-8','ignore')
    except Exception: pass
def scope(p):
    if '/reports/' in '/'+p or '/archive/' in '/'+p or '/drafts/' in '/'+p: return 'hist'
    if '/versions/' in '/'+p or p.endswith('scripts-inventory.tsv'): return 'meta'
    return 'live'
base_map=collections.defaultdict(list)
for s in scripts: base_map[os.path.basename(s)].append(s)
report=[]
for s in scripts:
    base=os.path.basename(s); same=base_map[base]; live=[]; hist=[]
    for p in files:
        if p==s: continue
        t=text.get(p)
        if t is None or base not in t: continue
        if len(same)>1 and os.path.basename(os.path.dirname(s)) not in t: continue
        sc=scope(p)
        if sc=='live': live.append(p)
        elif sc=='hist': hist.append(p)
    report.append(dict(path=s, bytes=os.path.getsize(s), live=len(live), hist=len(hist)))
json.dump(report, open('/tmp/script_scan.json','w'), ensure_ascii=False, indent=1)
ent=[x for x in report if x['path'].endswith(('.sh','.py'))]
c=collections.Counter('LIVE' if x['live'] else ('HIST-ONLY' if x['hist'] else 'ZERO') for x in ent)
print(len(ent), c)
for x in sorted(ent, key=lambda x:x['path']):
    if not x['live']: print('HIST-ONLY' if x['hist'] else 'ZERO', x['path'], x['bytes'])
```
