# 仓库精简审计（2026-12-30）

> 范围：`/home/xuqianhui/y700-elden` 全仓（工作树 + `.git`）。
> 边界：**只读审计**，未删除任何文件、未执行 `git gc`、未提交；仅新增本报告与 `device/reports/artifacts/repo-slim-audit-20261230/` 下的候选清单。
> 口径：`git ls-files` 已跟踪件 = 323.35MB / 13,318 文件；`.git` = 2.8G；被 `.gitignore` 排除的运行态目录 ≈ 93G（脚本/缓存/产物，可再生成）。

## 0. 数字结论

| 档 | 目标 | 体量 | 风险 | 建议 |
|---|---|---:|---|---|
| A | 未跟踪运行态/缓存（`.gitignore` 内） | **≈ 93G** | 低（可再生成，`device/backup` 除外） | 确认后按目录清；保留 tracked manifest |
| B | 已跟踪旧 artifacts（≤ 2026-11-30） | **108.38MB / 358 目录**（全 artifacts 212MB / 4,896 文件） | 中（删需 `git rm`，历史可找回） | 逐目录核引用后删，保留当前报告引用的 |
| C | 已跟踪完全重复文件（同 sha256） | **10.66MB / 1,298 个多余副本**（585 组） | 低 | 去重（保留一份） |
| D | `*/archive/` 归档 | **26.61MB / 2,082 文件** | 低（已 `.ignore` 排除检索） | 可整体移出工作树（git 历史仍在） |
| E | 杂项（旧 manifest / 空文件 / 临时文件） | **≈ 0.62MB** | 低 | 随手清 |
| F | `.git` 松散不可达对象（含 8×~80MB blob） | **≈ 1.03GB 松散对象** | 中（不可逆丢 reflog/悬空历史） | `reflog expire + gc --prune=now`（需确认） |
| G | 未跟踪 WIP 文件（非 ignore） | 124.03MB / 360 路径 | — | **不是垃圾**，属在飞 ATL 工作，勿删 |

- 最大单笔磁盘收益在 A 档（`device/out` 57G + `kernel/cache` 21G + `device/backup` 14G + 根 `out/` 1G）。
- 最大 git 内收益在 B 档（108MB 旧 artifacts）+ C 档重复（10.66MB）+ F 档 `.git`（≈1GB）。
- 候选明细已落盘：
  - `device/reports/artifacts/repo-slim-audit-20261230/candidates-artifacts-old.tsv`
  - `device/reports/artifacts/repo-slim-audit-20261230/candidates-duplicates.tsv`
  - `device/reports/artifacts/repo-slim-audit-20261230/candidates-scripts-unreferenced.tsv`

## 1. A 档：未跟踪运行态/缓存（≈93G）

| 目录 | 体量 | 性质 | 建议 |
|---|---:|---|---|
| `device/out/` | **57G**（483 个顶层目录） | 构建/设备运行产物；`.gitignore` 仅放行 `*.manifest` | 整目录可删；保留 271 个 tracked manifest（0.61MB）即可 |
| `kernel/cache/` | **21G**（trees 12G / build 4.1G / src 3.8G / models 522M / trim 491M / out 248M） | 内核源码树+ccache+构建缓存 | 可删但**重建成本高**；优先清 `trim/` `out/` `models/`（~1.2G），`trees/src/build` 视是否还要开发决定 |
| `device/backup/` | **14G**（official-rom-15.10.259 11G / HA2EXB0E 2.4G / fw 782M / rawdump 257M / stock-259 247M …） | 出厂包与刷机备份；`linux-state-audit.sh`、`linux-gpt-apply.sh`、`backup-triage.sh` 显式依赖 `official-rom-15.10.259` 做回退/审计 | **勿盲删**；挪外部盘或只删未被引用的旧件（corrupt-20261103 81M、artifacts-bundle 44M、不再用的 `boot_b-live-vk184` 97M 等需逐个确认） |
| `out/`（仓根） | **1014M**（`atl-mech-20261228` 1013M） | `.gitignore` 注释已写“根 out/ 已清理”的遗留 | 可删 |
| `pkgs-x86/` | 37M（ubuntu-base tar 29M + box64 deb + Packages） | 可重下包缓存 | 可删 |
| `device/wt/` `device/logs/` `device/runs/` `logs/` `phosh/out/` `.cache/` | 14M + 3.6M + 1.8M + 68K + 612K + 8K | 临时运行态 | 可删 |

补充：`device/out` 内 dated 目录中 `<=20261210` 的 28 个 = 5.1GB，`>20261210` 的 57 个 = 32.9GB，其余 398 个无日期目录 ≈ 19GB；另有三个相邻 coverage 轮次 `atl-coverage-r137/r138/r139` 合计 **12.5G**（r137 5.0G + r138 5.2G + r139 2.3G），属同族重复轮次，可只留最新一轮。

## 2. B 档：已跟踪旧 artifacts（≤2026-11-30，108.38MB / 358 目录）

全仓 tracked artifacts：212.0MB / 4,896 文件（另有 56 个无日期目录 2.75MB）。
按主题旧件：uefi 63.34MB/1,503 文件、droidloom 20.51MB/68、device 16.28MB/190、kernel 3.80MB/248、phosh 2.30MB/25、ime 2.23MB/23、gaming 1.42MB/57。

最大 TOP 目录：
- `droidloom/reports/artifacts/droidloom-real-ime-20261126` 18.80MB（含 17MB `org.fossify.keyboard_14.apk`）
- `uefi/reports/artifacts/uefi-retest2-20261114-220325` 16.63MB（含 9.1MB `grubaa64-arming-v7.efi` + 多张照片）
- `uefi/reports/artifacts/uefi-pc1m-20261115` 8.05MB（6 张 1.4–1.8MB 截图）
- `device/reports/artifacts/t38-20261128` 6.35MB
- `uefi/reports/artifacts/uefi-readback-20261103-184958` 4.89MB
- `device/reports/artifacts/coolapk-20261123` 3.95MB（1 张 3.9MB 桌面截图）
- `uefi/reports/artifacts/uefi-daily-v8-20261116` 3.91MB

判据与建议：
- 仓库已有「报告 md >14 天进 `*/archive/20261219-reports-old/`」的归档先例，但 artifacts 未同步归档；这些 ≥30 天的 artifacts 多数只服务于旧轮次。
- 建议保留：`git grep` 反查到被当前报告/脚本引用的目录；其余按目录 `git rm -r`（历史保留，可随时 `git checkout <sha> -- <dir>` 取回）。
- 大二进制（apk/jar/efi/tar/大图）可优先清：`org.fossify.keyboard_14.apk` 17MB、`grubaa64-arming-v7.efi` 9.1MB、coolapk 3.9MB 等（均只有 1–3 处文本引用，且属旧轮次证据）。

## 3. C 档：重复文件去重（10.66MB / 1,298 多余副本）

585 组同 sha256，多留的副本：
- artifacts/evidence：8.86MB / 909 文件（截图、a11y dump、log 在 `logs/` 与 `out/` 各存一份等）
- patches/drafts：1.25MB / 121 文件（如 `kernel/audio/patches/kernel-history/elden_vk42-audio-thermal/` 多个 patch 与同目录/相邻快照重复；若干 `6–7×` 副本）
- other：0.28MB / 87（如 `distro/packaging/elden-userland/files/usr/local/bin/ssc-udp-relay.py` 与 `waydroid/patches/waydroid-sensord-udp/ssc-udp-relay.py`）
- archive：0.27MB / 181

最大单组：stevia 两张 900KB 截图、phosh fixture 多组 `pre-*.png/after-*.png`、`kernel/dts/reports/artifacts/t86-nt36536-v3-20261203/dtboa-entry51.dts` 778KB ×2、`uefi` `BootShim.bin` ×2、`kernel/audio/patches/kernel-history/elden_vk42-audio-thermal/0001-elden-vk40.patch` 323KB ×2 等。
明细见 `candidates-duplicates.tsv`（含 keep/duplicate 两列），去重前请确认不是脚本按路径名分别取用的两份固定件。

## 4. D 档：`*/archive/`（26.61MB / 2,082 文件）

- 其中 `20261219-reports-old`（5 个主题）合计 14.87MB / 1,103 文件；`device/archive` 9.70MB / 713；`kernel/dts/archive` 6.36MB / 292；其余主题各 <1.1MB。
- 各 `archive/.ignore` 已 `*` 排除检索，归档件只作沿革证据，不作当前结论。
- 若目标是压缩仓库体积：可整体移出 git 工作树（保留 `ARCHIVE-MANIFEST.tsv` 或外部副本），git 历史里仍可取回；若目标是保留可检索沿革，则维持现状即可（26MB 属可接受）。

## 5. E 档：杂项

- `device/out/*.manifest` 271 个 tracked / 0.61MB（日期多为 2026-10-17 起的历代 boot manifest）——旧件可清，保留最近几版。
- 82 个 0 字节 tracked 文件（占位/空证据）——可抽查清理。
- 临时文件 3 个：`uefi/reports/artifacts/uefi-grub-vk213-20261226/grub.cfg.orig`、`device/archive/2026-12-25-rootfs-legacy/init.bak-20260930`、`init.bak-beforedbus-20260930`。
- 99 / 958 个非 archive `.sh`/`.py` 在已跟踪文本中 0 引用（见 `candidates-scripts-unreferenced.tsv`）；含 fixture/入口脚本误报，**需人工过筛，不自动删**。

## 6. F 档：`.git` 体积/不可达对象（≈1GB 可回收）

- `.git` 合计 **2.8G**：pack 1.64GiB（13 packs）+ 松散 1,076.6MB（2,704 对象）。
- `git fsck --unreachable` 检查到松散不可达 blob 620 个 / **1,030.2MB**，其中 8 个约 80MB 的 blob（如 `0d369c4d…`、`6453fb45…`），均为历史残留（不可从 refs 到达）。
- 建议（需确认后执行）：`git reflog expire --expire=now --all && git gc --prune=now`，可回收约 1GB+ 并重打包；注意这是不可逆地丢弃悬空历史（也顺带清掉 README 提到的早期历史片段残留）。

## 7. 明确不建议删

- `device/backup/official-rom-15.10.259`（11G）：被 `device/scripts/linux-state-audit.sh`、`linux-gpt-apply.sh`、`backup-triage.sh`、`Android/scripts/gpt-audit-tb322fc.py` 依赖，是回退/审计输入。
- `kernel/cache/trees`、`src`、`build`（≈20G）：删了要重拉内核树+全量重编。
- 未跟踪非忽略文件 124.03MB / 360 路径（`atl/*/drafts`、`atl/reports/artifacts/...` 等 12-28~12-30 在飞工作）与仓根未跟踪 `reports/`（368K，12-29 传感器验证产物）：属活跃工作，不是精简对象（应决定入库或归档）。

## 8. 建议执行顺序

1. A 档零风险：清 `out/` `logs/` `device/logs` `device/runs` `device/wt` `pkgs-x86` `.cache`（≈1.1G），再清 `device/out/`（57G，保留 tracked manifest）。
2. C 档去重 + E 档杂项（≈11MB，低风险）。
3. B 档旧 artifacts 逐目录核引用后 `git rm -r`（≈108MB）。
4. D 档确认是否移出工作树（≈27MB）。
5. F 档 `.git` gc（≈1GB，需确认是否保留悬空历史）。
6. `kernel/cache` 与 `device/backup` 另开一轮人工决策（保留策略/外部盘）。

## 9. 执行记录（2026-12-30）

> 用户指示：活跃线（会话 `8b683190`，`integrity/` AppSealing/ZUXOS 线）不动，其余先提交推送再清理。

### 已提交并推送（github/main）

- 非活跃线未提交内容按主题分批提交并推送：atl / sensors-userspace / phosh / droidloom / kernel-usb+dwc3 / kernel-build daily vk214-vk215 / kernel-general / forensic / kernel-upstream+cpg+send receipts / device scripts / gaming / upstream+AGENTS / 审计报告 / `.gitignore`（补 `/logs/`）。
- 留在工作树未提交：`integrity/`（活跃线全部产物 + `integrity/README.md` 修改）、仓根 `reports/`（12-29 传感器旧误放证据，368K，报告明示不作结论依据）。

### 已清理（A 档，未动 active-line 依赖）

| 目标 | 释放 | 说明 |
|---|---:|---|
| `device/out/` | **57G → 1.9G** | 保留 273 个 tracked `*.manifest`；按活跃线 handoff brief 保留 `sysroot-trixie-arm64`(1.7G)、`droidloom-74-e8f`(9.3M)；剩 `denial-rootfs` 141M + 2 个 phoc 目录 8M 为 root 属主（rm 权限不足、本会话 sudo 不可用，留人工门） |
| `out/`（仓根） | 1014M | 遗留 `atl-mech-20261228` + `x86-probe-x86_64` |
| `pkgs-x86/` | 37M | 可重下包缓存 |
| `device/wt/` `phosh/out/` `device/logs/` `device/runs/` `logs/` `.cache/` | ≈21M | 临时运行态；`.gitignore` 已补 `/logs/` |

- 合计释放约 **56G**；当前 `device/` 17G（backup 14G + out 1.9G + 其余 1G）、`kernel/` 21G（cache 未动）、磁盘可用 287G。
- **人工门（已实证）**：`device/out/denial-rootfs`（141M，`stage-merged` root:root 775）与 `device/out/phoc{,-046}-edge-swipe-arm64-20261128`（8M，root 属主）需人工 `sudo rm -rf`。

### 尚未执行（待确认）

- B 档旧 artifacts（108.38MB）逐目录核引用后 `git rm -r`。
- C 档重复件去重（10.66MB / 1,298 副本，清单已落盘）。
- D 档 `*/archive/`（26.61MB）是否移出工作树。
- F 档 `.git` gc（≈1GB 松散不可达对象）。
- `kernel/cache`（21G）与 `device/backup`（14G）保留策略、仓根 `reports/`（368K）去留。

## 10. 第二批执行记录（2026-12-30，用户已允许）

- **B 档旧 artifacts：已执行**。按引用重分类：删除 **216 个目录 / 1,033 文件 / 55.97MB**（仅被 `archive/` 文档引用或全仓零引用）；保留 **142 个目录 / 52.41MB**（被当前 docs/pitfalls/scripts 引用）。提交 `71323978b9`。
- **C 档重复件：未执行**。复核发现多数「重复」是同一 run 的逐帧截图（`pre-1/pre-2/pre-3.png`）或逐版本补丁快照（`kernel-history/<ver>/0001-*.patch`），按 glob/版本目录被消费，删副本会破坏证据集完整性；仅 10.66MB 收益，不值得。清单 `candidates-duplicates.tsv` 保留供人工挑拣。
- **D 档 `*/archive/`：未执行**。全仓 1,708 个文本文件引用 `archive/` 路径（文档/台账/脚本），移出工作树会造成大量悬空引用；26.61MB 保留。
- **E 档杂项：未执行**。3 个 `.bak/.orig` 文件均被引用（已还原）；91 个 0 字节文件多为 fixture/占位（如 `empty.kv.txt`、`trace-empty.txt`、`.gitkeep`）；273 个 manifest（0.61MB）为可复现指纹；均不建议删。
- **F 档 `.git` gc：已执行**。`git reflog expire --expire=now --all && git gc --prune=now`：`.git` **2.8G → 1.6G**（松散对象 6,283→0；pack 对象 834,474→611,207；不可达历史已丢弃）。
- **device/out root 属主残留**：按用户指示暂留忽略（`denial-rootfs` 141M + 2 个 phoc 目录 8M，均 <1G）。

## 11. 保留决策（2026-12-30，用户）

- `kernel/cache`（21G）：**保留** —— 近期在 kernel 频繁工作，需保留 trees/build 缓存。
- `device/backup`（14G）：**本轮跳过**，下次可能删。
- `*/archive/`（26.61MB）、重复件候选、root `reports/`（368K）：均维持现状。

## 12. 工作树与分支整合记录（2027-01-01）

- **脏工作树清零**：12-30 以后产出的未提交内容按主题分 8 个提交入库（integrity、kernel/audio、phosh/stevia-353、phosh artifacts、kernel/build、Android、device、sensors-userspace），共 2,679 文件；随后合并 `agent-extras-p2/y700-elden`（README 补宿主/平板路径耦合章节并修复未闭合代码块）。
- **仓根遗留**：删除未跟踪 `.config`（仅两行 PSTORE 片段，非构建入口）；root `reports/artifacts/`（368K 旧误放证据，原报告明示不作结论依据）内容未改，移入 `sensors-userspace/archive/2026-12-29-root-reports-misplaced/`，并更新 `sensors-userspace/reports/iio-442-20261229.md` 引用。
- **分支清理**：删除 22 个本地分支。经 `git cherry` / 对应提交核对，migrate/*、pi-subagents/*、review/* 均已由等抄提交集成于 main（仅补丁/计数差异）；`wip/pc`、`wip/xuqianhui` 为重组前自动快照，内容已在 main 相应主题目录。无额外 worktree（`git worktree list` 仅主树）。
- **验收**：`git status --short` 无输出；`git branch -vv` 仅 main；提交已推送 `github/main`（`ee63b8ec07..170de80a65`）。

## 13. 近期实验与归档复核（2027-01-01 午间）

**1 个本地分支、1 个工作树、0 个 stash。** 上轮整合后新增的 [H2-C1 串口断开与重绑先导](../../forensic/reports/h2-c1-ufs-acm-20270101.md)由原会话在 `904491d058` 收束。其余变更按主题归档，不删除运行目录、备份或远端分支。

- **取证与 USB**：复核 5 份本地 QEMU 原始输出，4 轮取得严格 LINE 和复位事件，1 轮截止时仍为 ARM。每种条件仅一轮；[UFS2 健康配对](../../kernel/reliability-next/usb-recovery/reports/h2-c1-ufs-healthy-20270101.md)仍是合成数据，真机 0/2，根因未证实。
- **桌面与音频**：核对 Stevia 两批共 7 个中止窗口的原行和摘要，补回 [12-30 排除样本](../../phosh/stevia/reports/artifacts/stevia-353-device-20261230/aborted/excerpts.txt)、[12-31 中止窗口](../../phosh/stevia/reports/artifacts/stevia-353-maskcap-20261231/aborted-windows.txt)和[正式窗口恢复摘要](../../phosh/stevia/reports/artifacts/stevia-353-maskcap-20261231/restore/invariants.sha256)。[HPH / TX3 机检](../../kernel/audio/reports/audio-headset-fixture-20261231.md)区分 Git 可校验的 94 项和仅本地留存的 87 项。未将原始日志、采集波形或设备镜像补入 Git。
- **离线验收**：从 `904491d058` 的 Git 归档提取相关脚本与证据，不带本机产物，H2/UFS 单测 75/75、隔离用例 40/40、音频夹具自测 36/36。新增[索引与证据检查](../scripts/test-report-links.py)：仓根运行 `python3 -B device/scripts/test-report-links.py`，核对 16 个主题入口及设备 28、取证 8、USB 恢复 10、Stevia !353 12 篇正文的唯一直链，避免只在本机存在的附件被当成已归档。
