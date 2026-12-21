# 两件核查 —— 7.2 旧树的私有改动 vs 7.4；backup/ 与云盘对账（2026-12-12 10:0x–10:3x CST）

> 起因：用户「旧的 7.2 的树很可能没用了，先检查我们本地的私有改动是否已经被现在的 7.4 覆盖，然后核验 backup/ 历史归档是不是已经在云盘了」。
> 性质：**只读核查**。零删除、零外发、零云盘写（rclone 只跑 `lsd/lsl/size`）、零设备动作；写面 = 本文件。
> 口径：**7.4 = `~/elden-cache/wt/lts-74`**（HEAD `06781135f`，与在机内核 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d` 同源）；**7.2 = `~/elden-cache/build/replay-20261129/pristine-7.2.15`**（HEAD `ea73ed5609cf`）。

## 0. 结论先行

| 问 | 答 | 判据 |
|---|---|---|
| 7.2 树上的私有改动，7.4 覆盖了吗 | **功能性改动全部有落点**：5 个本地提交里 3 个在 7.4 逐 hunk 命中、1 个被「上游重写」取代、1 个（Debian 7.2.15-1 打包）被 7.2.15-2 取代；唯一「不在了」的 `rpmhpd.presync_floor` 是**我们主动删掉的死码** | §1 表 + §1.4 |
| 7.2 树能删吗 | **可以删，但只删一份**：同内容还有 2 份完整克隆（都含全部 5 个提交），删除前把 `archive/20261219-reports-old/kernel-lts-replay-20261129.md` 加 retire 横幅 | §2 |
| `backup/` 历史归档都在云盘了吗 | **没有**。22 GiB 里只有 **3.05 GiB**（13 项）落在 2026-10-16 那个云包清单内，而且这些项在 10-16 之后还有**增量未覆盖**；**8.23 GiB（34 项）明确无云端副本**；`official-rom`（10.54 GiB）只有同版本 zip 在云端，**逐件等价从未核过** | §3 |
| 能不能用「云盘已有」来减 `backup/` | **不能**。应当先补传，再谈删 | §3.4 |

## 1. 7.2 树的 5 个本地提交 × 7.4 覆盖判定

判定法（可复跑）：对每个提交的**每个文件**，把 `git show <c> -- <file>` 的补丁对 7.4 树做 `git apply --reverse --check`（能反向干净应用 = 7.4 里已经是「改后」状态）；反向失败的文件再逐行比对「新增行」是否在 7.4 文件里出现（容忍上下文漂移）。

| 提交 | 主题 | 覆盖判定 | 7.4 里的落点 |
|---|---|---|---|
| `af711f67d679` | dsi phy: `PLL_SYSTEM_MUXES` 首次 enable 时编程 | **完全覆盖**（1/1 文件反向应用通过） | `drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c`（`PLL_SYSTEM_MUXES` 4 处） |
| `ea73ed5609cf` | 注册 `DRM_PANEL_NOVATEK_NT36536` + 去掉 7.3-only DSC 标志 | **覆盖 + 旧 workaround 已过时** | `panel/Kconfig:693`、`panel/Makefile:69` 在位；`panel-novatek-nt36536.c:532` 直接用 `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`（7.2 里那条“这是 7.3 特性”的注释是当时的降级手段） |
| `fa13c024f59f` | elden dirty-16（iris vdec G4 + board DTS + coresight）+ iris 7.3-API 适配 | **覆盖**（17 文件里 16 个反向应用通过；`iris_vdec.c` 反向失败 = 上下文漂移，但新增 4 行 colorspace 在 7.4 逐行存在） | `iris_vdec.c` 的 `V4L2_COLORSPACE_REC709/XFER_FUNC_709` 组；`sm8750-lenovo-elden.dts` 在树 |
| `48bccc6970e0` | Debian/Mobian 打包（`7.2.15-1`） | **被取代**（7.4 树根不带 `debian/`） | 打包线在 `build/mobian-lts-deb2-20261203/pristine-7.2.15/debian/`，`changelog` 已是 **7.2.15-2** 且第一条就是 panel 注册 |
| `63b111053ec5` | elden payload v2（下游 vk64 状态 + cambist 上游对齐，147 文件） | **120 文件反向应用通过**；27 文件内容有差，逐文件「新增行」覆盖率只有 4 个 <95%，逐个查证见 §1.2 | 见下 |

### 1.2 那 27 个「有差」的文件：4 个需要 adjudicate，全部有解

| 文件 | 新增行覆盖率 | 查证结果 |
|---|---|---|
| `arch/arm64/boot/dts/qcom/sm8750.dtsi` | 93.3%（334/358） | DTS 已随主线演进（`adreno-44050000` 等节点换写法）；板级 `sm8750-lenovo-elden.dts` 在 7.4 树内且已进 qcom for-7.5 |
| `drivers/gpu/drm/msm/adreno/a6xx_catalog.c` | 3.4%（9/263） | **上游重写**：7.4 用 `adreno/a8xx_catalog.c`，`a830_nonctxt_regs`/`a830_pwrup_reglist`/`a830_ifpc_reglist` 逐项在；`adreno_is_a830()` 在 `adreno_gpu.h:615` ⇒ 不需要搬 |
| `drivers/pmdomain/qcom/rpmhpd.c` | 16.7%（1/6） | `presync_floor` 是**本树独有的死码，已被我们主动删除**：`reports/divergence-convergence-20261211.md` §2（K5）判「U3 不可达：`gfx`/`gmxc` 在 `pm_genpd_summary` 里 0 consumer，GPU 走 GMU/AOP 不经 rpmpd」，依据 `archive/20261219-reports-old/u3-rpmhpd-presync-floor-20261027.md`、`patches/local/rpmhpd-drop-presync-floor-20261027/` |
| `drivers/usb/typec/mux.c` | 0%（0/1） | **我的比对假阴性**：7.4 `mux.c:84` 就是 `= { };`（7.2 写 `= {};`，归一化时花括号内空格没抹平） |

其余 23 个文件（bluetooth/btqca、clk、ath12k、camss、aw86927、battmgr、audioreach/q6apm、bindings 等）新增行覆盖率均 ≥95%，逐条都在 7.4 树内。

### 1.3 未提交的两处（`git status`）

`debian/changelog.in` 被改、`pristine-7.2.15/pristine-7.2.15` 是空目录（4 KB 壳）——都不含功能改动。

### 1.4 一句话判定

**7.2 树上的私有改动没有「只在 7.2 上活着」的功能项**：驱动/DTS/iris/panel/GPU 全部在 7.4 有落点，Debian 打包版本前进到 7.2.15-2，`presync_floor` 是我们自己判死后删的。**唯一不能从 7.4 树本身看出来的东西 = 那 5 个提交的 git 历史**，而它有另外两份完整副本（§2）。

## 2. 删之前的副本清点（同一份内容的三个本地拷贝）

| 副本 | 体量 | `.git` | 含 5 个提交 | 备注 |
|---|---|---|---|---|
| `build/replay-20261129/pristine-7.2.15` | 12 G | 7.7 G | 是（本体） | 还带构建产物（`vmlinux.o` 107 M、`drivers/*.o` 等）；**13 处报告/脚本按路径引用它** |
| `build/mobian-mr-20261129/qcom-linux` | 4.9 G | 3.1 G | **是（全部 5 个）** | 分支 `mobian-sm8750-7.2`，`origin/mobian-sm8750-7.2` 在 |
| `build/mobian-lts-deb2-20261203/pristine-7.2.15` | 3.8 G | 有 | **是（全部 5 个）** | 带 `debian/` 7.2.15-2，是打包线的活件 |

远端面：该仓 `git remote -v` **为空**（只剩 remote-tracking ref `fork/mobian-sm8750-7.2`）；5 个提交里 **4 个**曾推到那个 fork，最后一个 `ea73ed5609cf` 只在本地。

⇒ 处置建议（**本轮未执行**）：删 `build/replay-20261129/pristine-7.2.15/.git`（7.7 G，工作树留着 → 报告里的 `文件:line` 引用不断）或整树删（12 G，但需给 `archive/20261219-reports-old/kernel-lts-replay-20261129.md` 加 retire 横幅，它 §复现里 3 条 `git -C …/pristine-7.2.15` 会失效）。**两份 `mobian-*` 至少要留一份**，否则 5 个提交就只剩 4 个在 fork 上。

## 3. `backup/` 与云盘对账（云侧读数全是 2026-12-12 现查）

访问方式（只读、绕代理，与 `versions/offsite-archives.tsv` 头注同一口径）：

```bash
env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone lsd  pan:
env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone lsl  pan:backup
env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone size pan:backup
```

### 3.1 云端实物（全量，不漏项）

| 库 | 对象数 | 体量 | 内容 |
|---|---|---|---|
| `pan:backup/archive-20261203/` | 10 | ≈26.8 GiB | 8 个归档（`y700-out-history-20261105.tar.zst` 7.98 G、`mprime-residues-20261020.tar` 9.79 G、`P40pro-stock-4.2.0.121.tar.zst` 7.03 G、`lobcorp-remake.frozen-2026-11` 1.74 G、`dl-droidloom-49` 0.98 G、`apk-20261125` 0.75 G、`hw-vmcore-20261120` 0.39 G、`lobcorp-remake-rs.runs` 0.083 G）+ `MANIFEST.md` + `SHA256SUMS` |
| `pan:backup/migration-2026-10.tar.xz` | 1 | 490.8 M | 迁移包 |
| `pan:backup/lobcorp-backup/` | 4 | 7.7 M | bundle + 校验 |
| `pan:y700平板zuxos/` | 203 | 36.97 GiB | `TB322FC_15.10.259.zip` 11.46 G、`TB322_ZUXOS_1.5.10.117.7z` 10.12 G、**`cloud-backup-y700-elden-20261016.tar.zst` 5.07 G**、apk/工具等 |
| `pan:LineageOS/` | 2 | 1.25 G | 与本项目无关 |

`rclone size pan:backup` = **18 objects / 28.837 GiB**；`rclone size pan:y700平板zuxos` = **203 objects / 36.971 GiB**。

### 3.2 本地 `backup/` 的 22 GiB 逐项对账

| 类 | 项数 | 体量 | 云端状态（判据） |
|---|---|---|---|
| **A. 落进 2026-10-16 云包清单**（`HA2EXB0E-16+512`、`gpt`、`misc`、`sde-gpt-{head,tail}.bin`、`slot-probe`、`avf`、`rawdump.img`、`stock-elden`、`stock-259`、`fw`、`dtbo_a.img`、`doctor-scripts-wt-20261015`） | 13 | **3.05 GiB** | 在 `cloud-backup-y700-elden-20261016.tar.zst`（5,072,311,446 B，云端 mtime 2026-10-16 09:11）里；清单 = `archive/20261219-reports-old/cloud-backup-manifest-20261016.md` §2/§3 |
| **B. 2026-12-03 批** | 0（本地已删） | — | `pan:backup/archive-20261203/`，**唯一有台账的一件** = `versions/offsite-archives.tsv` 的 `out-history-20261105` 行 |
| **C. 10-16 之后新建、无云端副本** | 34 | **8.23 GiB** | 云盘上没有任何同名/同族对象（§3.1 全量清单比对） |
| **D. 官方 ROM** | 1 | **10.54 GiB**（apparent 16.79 GB，含与 `fw`/`tb322fc-edl` 的硬链接去重） | 只有同版本 zip（11.46 GB）；2026-12-03 判「重复、未上传」并自标「**只比了同版本 ROM，未逐分区对 sha = 未闭合断言**」 |

**A 类还有增量没覆盖**（`versions/backup-manifest.tsv` 原话）：
> `backup/HA2EXB0E-16+512 … 无; 云备份20261016覆盖旧75件(dev-dump-20261117/edl-20261118未覆盖)`

且 `fw` 在 10-16 清单里是 191 M、现在是 **782 M**（11-03 长过）；`stock-259` 清单写 443 M、现在 343 M。⇒ **A 类也只是「部分覆盖」**。

C 类里最大的几件：`tmp-archive-20261208-evidence` 1.52 G、`out-history-20261205` 1.46 G、`git-slim-20261113` 1.18 G、`bootslot-b-archive-20261129-zst` 1.18 G、`git-history-rewrite-20261112` 0.77 G、`wt-archive-20261129` 0.65 G、`out-archive-20261208` 0.45 G。

### 3.3 项目自己的口径怎么说

`scripts/pack-cloud-backup.sh --list`（本轮实跑）给出的「该上云」= **T1 单元件 + `gpt`/`misc`/`sde-gpt*`/`avf`/`rawdump.img`/`slot-probe`/`doctor-scripts-wt` + T2（`stock-elden`/`stock-259`/`fw`/`dtbo_a`）+ T3 `.pi/sessions`（1.2 G）**。
⇒ 机器口径与 §3.2 的 A 类一致；**C 类（8.23 G 的 12-08/12-10 证据归档）不在打包器清单里**，它们是「可再生成/已结项的 out 快照」，属于「要不要留」的判断题，不是「必须上云」。

### 3.4 结论与建议（本轮不做）

1. **`backup/` 不能用「云盘已有」来减**：A 类只覆盖 3.05/22 GiB，且带未覆盖增量；C 类整批不在云上。
2. 建议动作顺序：`scripts/pack-cloud-backup.sh`（硬链接打**当前**快照，实占≈0）→ 上传（`pan:backup/archive-<日期>/`）→ `rclone check` 通过 → 把新批写进 `versions/offsite-archives.tsv` → 之后才允许删本地 A 类原件。
3. `official-rom-15.10.259` 要么**保留**，要么先做一次「云端 zip ↔ 本地 89 件」的逐件 sha 对账（把「未闭合断言」闭合），不要凭 12-03 那句判断删。

## 4. 复现（自上而下）

```bash
# ① 7.2 私有改动 vs 7.4（反向应用 + 新增行覆盖）
T=~/elden-cache/build/replay-20261129/pristine-7.2.15
L=~/elden-cache/wt/lts-74
for c in af711f67d679 ea73ed5609cf fa13c024f59f 48bccc6970e0 63b111053ec5; do
  echo "== $c"; git -C $T show --name-only --format= $c | while read f; do
    [ -e "$L/$f" ] || { echo "  缺文件 $f"; continue; }
    git -C $T show $c -- $f | git -C $L apply --reverse --check - >/dev/null 2>&1 \
      && echo "  已在7.4 $f" || echo "  有差异 $f"
  done
done
# ② 副本清点
for r in ~/elden-cache/build/{replay-20261129/pristine-7.2.15,mobian-mr-20261129/qcom-linux,mobian-lts-deb2-20261203/pristine-7.2.15}; do
  echo "$r"; git -C $r log --oneline -1; git -C $r branch -r --contains ea73ed5609cf
done
# ③ 云盘对账（只读）
env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone lsl  pan:backup
env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone size pan:backup
env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone lsl "pan:y700平板zuxos" --max-depth 1
```

## 5. 执行记录（2026-12-12 10:1x–10:3x CST，用户放行后）

### 5.1 7.2 树：三份全删（用户「可以删 7.2 相关的全部」）

| 路径 | 删除前字节 |
|---|---|
| `~/elden-cache/build/replay-20261129/pristine-7.2.15` | 12,159,758,336 |
| `~/elden-cache/build/mobian-mr-20261129` | 5,182,119,936 |
| `~/elden-cache/build/mobian-lts-deb2-20261203` | 4,072,525,824 |
| **合计** | **21,414,404,096 B = 19.94 GiB**（`df -h /`：168 G → **188 G 可用**） |

删除前先把**文本面**落到仓内 `patches/local/mobian-sm8750-7.2-retired-20261212/`（1.3 MB）：
`git format-patch --no-signature 497791a0a96b..mobian-sm8750-7.2` 的 5 枚逐字 patch + 打包脚本/构建记录
（`build-deb.sh`、`linux_7.2.15-2_arm64.{changes,buildinfo}`、`notes.md`、`pack-serial.sh`）+ README。

**勘误（本轮实测纠正 §2 的一句话）**：§2 写「后两份都含全部 5 个提交」**只对「对象是否存在」成立**：
`mobian-mr-20261129/qcom-linux` 的历史被重建过，5 个提交在该仓里是 **dangling 对象、不在任何分支上**
（`git branch -a --contains` 全空）；`mobian-lts-deb2-20261203/pristine-7.2.15` 里对象在、可达性未逐条验。
**唯一「真分支」= replay 树的 `mobian-sm8750-7.2` @ `ea73ed5609cf`**，因此 5 枚 patch 必须先落盘再删——已落。

### 5.2 云盘：新批 `pan:backup/archive-20261212/`

- 本机包 = `~/cloud-backup-y700-elden-20261212/`（`scripts/pack-cloud-backup.sh` 现跑）：T1 1.03 GiB + T2 1.33 GiB + T3 1.17 GiB = **3.53 GiB / 5959 文件**；`sha256sum -c MANIFEST.sha256` = **0 失败（5960/5960 OK）**。
- 上传：`rclone copy . pan:backup/archive-20261212/ --size-only --transfers 8`（绕代理；WebDAV 不提供哈希，`rclone hashsum` = hash type not supported）；日志 `~/cloud-upload-20261212/upload.log`。
- 核验口径 = 对象数 + 字节数（`rclone check --one-way --size-only`）+ 抽样回取 sha256 比对；读数见 §5.3。

### 5.3 上传核验读数（2026-12-12 10:54 CST，全部实测）

| 项 | 读数 | 判据 |
|---|---|---|
| 上传完成 | **rc=0**，`Transferred 3.730 GiB / 3.730 GiB, 5962 / 5962, Elapsed 39m46.6s` | `~/cloud-upload-20261212/upload.log` 尾 |
| 对象面 | `rclone check --one-way --size-only` ⇒ **5962 matching files, 0 differences** | 云端 `pan:backup/archive-20261212/` |
| 抽样回取 | 3 件（T1 `gpt_main0.bin` / T2 `bdwlan.e40` / T3 `session.jsonl`）回取后 sha256 与本地 `MANIFEST.sha256` **逐件相同** | `/tmp/cloud-spot/` |
| 云端总量 | `rclone size pan:backup` = **5,962 objects + 既有 18** ⇒ 见下条实测 | `rclone size` |
| **效率（经验值，已写进技能）** | 本批 **1.57 MB/s**（3.73 GiB / 39m47s）；12-03 那批 8 个大件 **≈25 MB/s**（28.7 GiB / ≈19 min）⇒ **小文件按字节慢约 16×** | 两批实测 |

> 结论：**云盘不要传小文件**。本批是「按目录树直传」的最后一例；后续按 `tar\|zstd` 一件一批（技能 `ustc-cloud-drive` 已加此节，`RESOURCES/README.md` 列入硬规则）。

> `versions/offsite-archives.tsv` 的语义 = 「本地已删、实物在云盘」；本批**本地未删**，故不登记该表，只在本报告留账。
