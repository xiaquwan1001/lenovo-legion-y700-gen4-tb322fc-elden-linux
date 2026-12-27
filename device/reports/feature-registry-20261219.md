# 功能注册表（feature-registry）落地与自证 — 第 141 轮 lane C（2026-12-19）

> **历史归档（2026-12-25）**：文中引用的 `versions/feature-registry.{tsv,md}` 已迁至 `device/archive/2026-12-25-ledgers/`，`scripts/feature-registry.py` 已不在当前 `device/scripts/`。正文为当时记录，未改。

> 写面：仅 `versions/feature-registry.tsv`、`versions/feature-registry.md`、`scripts/feature-registry.py`、`reports/feature-registry-20261219.md`。
> 零外发、零 git commit、零设备动作。属主机侧实现 + 自证。

## 0 结论（数字先行）

- **功能注册表已落地**：`versions/feature-registry.tsv` 共 **19 行**（active=19 / deprecated=0 / retired=0；major=2026.12），
  逐条绑定「功能 → 仓内代码产物 → 验证报告/判据 → 真实 git 提交」，覆盖 G1（内核/音频/相机/传感器/UEFI/桌面栈）、
  G2（droidloom/Limbus）、G3（ATL）。
- **机检通过**：`python3 scripts/feature-registry.py --check` → `CHECK PASS: 19 行，0 FAIL`（rc=0）。
- **自检全绿**：`--selftest` → **13/13 例 PASS**（rc=0）；`--help` rc=0。
- **负向注入实测必红**：真实表临时副本改不存在产物路径 → rc=1；改假 hash → rc=1；空表 → rc=1（读数见 §3）。
- **配套说明**：`versions/feature-registry.md`（人读用法/轮换入口）；脚本支持 `--list`/`--show`/`--retire`/`--prune`，
  写操作默认干跑，必须显式 `--apply` 才落盘。
- **C1 门**：`bash .pi/plans/2026-12-19-r141.gate.sh --lane C` → `ok C (rows=19)` rc=0（注：实际文件名小写 `c1-`；数据行 19（门已修，排除表头））。

## 1 表设计

### 1.1 列口径（9 列，TSV；`#` 开头为注释）

| 列 | 口径 |
|---|---|
| `id` | 唯一标识（小写字母/数字/`._-`），不复用 |
| `feature` | 功能名（人读一行） |
| `major` | 所属大版本周期（`YYYY.MM`；本轮种子全为 `2026.12`） |
| `state` | `active`（在役）→ `deprecated`（已淘汰待退役）→ `retired`（已退役） |
| `code_artifacts` | 仓内真实存在的代码产物相对路径，`;` 分隔（文件或目录） |
| `verify_refs` | 可考证证据路径（报告/判据脚本/trial JSON），`;` 分隔；必须存在 |
| `git_refs` | 引入/修改该产物的真实 40 位 git commit hash，`;` 分隔；可解析且至少改动一个 `code_artifact` |
| `upstream` | 上游状态/指针（`local` / PR/MR / cherry-pick hash 等） |
| `notes` | 诚实边界、读数、仓外构建树/浅克隆限制 |

### 1.2 机检判据（`--check`，只读；任何 FAIL ⇒ rc=1）

- **C0** 表头必须正好 9 列且每条数据行恰好 9 列；不能吞坏行；至少 1 条数据行（空表必红）。
- **C1** `id` 非空、格式合法、唯一。
- **C2** 9 字段全部非空；`major` 形如 `YYYY.MM`；`state` ∈ `active|deprecated|retired` 中的合法三态（`retired`）。
- **C3** `code_artifacts` 每个路径在 `--root` 下真实存在（禁绝对路径、禁 `..`）。
- **C4** `verify_refs` 每个路径在 `--root` 下真实存在。
- **C5** `git_refs` 每个 hash 为 7–40 位小写十六进制，`git rev-parse --verify <hash>^{commit}` 可解析，
  且 `git show --name-only <hash>` 的改动文件至少命中一个 `code_artifact`（目录按前缀匹配）——防「合法但无关的 hash」假绿。
- **C6** `--check`/`--list`/`--show` 只读；`--retire`/`--prune` 默认干跑，只有加 `--apply` 才写盘。

### 1.3 大版本周期淘汰政策（写在 TSV 文件头注释 + md）

1. 进入新大版本（新 `major = YYYY.MM`）先 `--prune --major <新 major>` 干跑列候选；
2. 加 `--apply` 把旧 major 的 `active` 行置 `deprecated`（不碰 `deprecated`/`retired`）；
3. 人工逐条复核：本周期仍在用则改 major 并重新验证；确认不再用/被取代则 `--retire <id> --apply` → `retired`；
4. **`retired` 行保留在表中，不删行、不改 id、不抹 `git_refs`**；如确需 archived 归档，保留原 id 与 git_refs 并在 notes 写归档位置；
5. 淘汰判据：旧 major 过轮换期且无本周期验证读数 / 被新实现或上游版本取代 / 硬件或路线退役 / 产物消失或迁移；
6. 每次状态变更后必须重跑 `--check` rc=0。

## 2 命令读数

```text
$ python3 scripts/feature-registry.py --help
usage: feature-registry.py [-h] [--tsv TSV] [--root ROOT] [--check]
                           [--selftest] [--list] [--show ID] [--retire ID]
                           [--prune] [--major YYYY.MM] [--apply]
...
(rc=0)

$ python3 scripts/feature-registry.py --check
[feature-registry] 表=versions/feature-registry.tsv root=/home/xuqianhui/y700-elden
行数=19 active=19 deprecated=0 retired=0 major=2026.12:19
CHECK PASS: 19 行，0 FAIL
(rc=0)

$ python3 scripts/feature-registry.py --selftest
  PASS 阳性：合法夹具（active+retired）全绿
  PASS 阴性：坏 code_artifact 路径必红
  PASS 阴性：假 commit hash 必红
  PASS 阴性：合法但未关联 code_artifact 的 commit 必红
  PASS 阴性：空表必红
  PASS 阴性：缺列必红
  PASS 阴性：id 重复必红
  PASS 阴性：state 非法必红
  PASS 阴性：verify_ref 不存在必红
  PASS 干跑 --retire 不改文件
  PASS --retire --apply 置 retired 且仍全绿
  PASS 干跑 --prune 不改文件且列出候选
  PASS --prune --apply 旧 major 置 deprecated 且新 major 不动
SELFTEST PASS: 13/13 例通过
(rc=0)

$ bash .pi/plans/2026-12-19-r141.gate.sh --lane C
ok C (rows=19)   # 数据行 = 19
(rc=0)
```

干跑/查询命令（只读，不改表）：

```text
$ python3 scripts/feature-registry.py --retire phoc-rotation-anim
retire id=phoc-rotation-anim: state active -> retired
DRY-RUN：未写盘（加 --apply 才改表）

$ python3 scripts/feature-registry.py --prune --major 2027.01
prune --major 2027.01: 候选 19 行（active 且 major < 2027.01）
  phoc-rotation-anim major=2026.12 state=active ...
  ...
```

## 3 负向自证（真实表临时副本，未改仓库表）

| 注入 | 命令结果 | 读数 |
|---|---|---|
| 把一个 `code_artifact` 改成不存在路径 | `--check --tsv /tmp/.../bad-path.tsv` | rc=1；`FAIL C3 code_artifact 不存在/非法 ... DOES_NOT_EXIST_20261219` + `FAIL C5 git commit 未改动任何 code_artifact`（共 2 FAIL） |
| 把一个 `git_ref` 改成 40 个 `0` | `--check --tsv /tmp/.../bad-commit.tsv` | rc=1；`FAIL C5 git commit 不可解析: id=phoc-rotation-anim -> 0000...`（1 FAIL） |
| 只留注释+表头、零数据行 | `--check --tsv /tmp/.../empty.tsv` | rc=1；`FAIL C1 表为空：至少需 1 条数据行`（1 FAIL） |

结论：坏路径、假 commit、空表均不得 PASS；注入过程仅在 `mktemp -d` 副本进行，已删除临时目录。

## 4 每条功能取证方法（19 条）

取证方法 = 每条用现查真实路径 + 现查真实 commit：
- `code_artifacts`：逐条 `test -e` 且 `git ls-files` 非空（本轮 28 个产物路径全部命中 tracked 文件）；
- `verify_refs`：逐条在仓内存在（报告/脚本/trial JSON）；
- `git_refs`：从 `git log --format=%H -1 -- <code_artifact>` / 该路径的实质变更提交现查，逐条 `git show --name-only` 确认提交改动了该产物；
- 19 条行全部无编造 hash/path；短 hash 仅为本表可读缩写，TSV 内均为 40 位全长。

| id | 功能 | 仓内代码产物（节选） | git_ref（短） | 验证/报告（节选） |
|---|---|---|---|---|
| `phoc-rotation-anim` | phoc 旋转过渡动画 r119 | `patches-userland/phoc-rotation-anim-r119-20261216` | `d9a1833750` | `reports/phoc-rotation-transition-r113-20261215.md` |
| `phoc-extkbd-isolation` | phoc 物理键盘检测 | `patches-userland/phoc-extkbd-virtual-kbd-20261211` | `21c7b34488` | `reports/phoc-extkbd-isolation-r77-20261211.md` |
| `stevia-split-kbd` | stevia 分栏键盘 D5/D6 | `patches-userland/stevia-split-kbd-r117-20261216` | `e264d25e09` | `reports/stevia-split-kbd-d5d6-r116-20261216.md` |
| `pms-applications-panel` | PMS Applications/gcc-panels | `patches-userland/pms-applications-panel-26` | `6d3e3bfc8a` | `reports/t138-pms-gcc-panels-20261217.md` |
| `zh-ime-rime` | 中文输入法栈（Rime+OSK stub） | `patches-userland/zh-ime-rime-20261123;patches-userland/zh-ime` | `c1ce61461c` | `reports/ux-ime-line-r72-20261210.md` |
| `camera-frame-gate` | 相机取帧门 | `scripts/camera-frame-gate.sh;patches-userland/camera-gralloc-20261028` | `62d084f877` | `reports/camera-frame-r76-20261211.md` |
| `aw88461-codec` | AW88461 扬声器 codec | `patches/upstream/aw88461-followup-fix-20261213` | `8c84336abc` | `reports/aw88461-v2-0003-fix-r78-20261211.md` |
| `sensors-autorotate` | 自动旋转/ALS | `patches-userland/iio-sensor-proxy-20261128` | `31dbf1f9d6` | `reports/sensor-autorotate-r71-20261209.md` |
| `droidloom-67` | droidloom 容器 v67 | `scripts/droidloom-67-upgrade.sh;packaging/debian` | `3668b37527` | `reports/droidloom-67-land-r128-20261217.md` |
| `limbus-rootcap` | Limbus rootcap/appsealing 工具 | `patches-userland/limbus-rootcap-r127-20261217` | `eadce2989e` | `reports/limbus-rootcap-baseline-r127-20261217.md` |
| `atl-webview-bridge` | ATL WebView JS 桥 | `patches-userland/atl-webview-bridge-r116-20261216;scripts/atl-webview-bridge.sh` | `e2f02e1140` | `reports/atl-func-r116-20261216.md` |
| `atl-opensles-audio` | ATL OpenSLES 音频 shim | `patches-userland/atl-opensles-audio-20261205;scripts/atl-opensles-shim.sh` | `1fa7b0a66c` | `atl-audio-r24-20261205.md`（旧报告已删除，见 git 历史） |
| `uefi-indirect-boot` | UEFI 间接引导补丁集 | `mu-silicium/patches;scripts/uefi-build-variant.sh` | `927b01d16f` | `reports/trials/20261108T150553Z-uefi-p60-r63-both-fixed.json` |
| `kernel-vk212-adsp-nomap` | 内核 vk212 ADSP no-map | `patches/local/adsp-heap-nomap-20261216;versions/vk-registry.tsv` | `d9aab412ec` | `reports/abrupt-reset-adsp-remote-heap-thp-20261216.md` |
| `turnip-vulkan-a830` | Turnip/Mesa 830 chip-id | `patches-userland/mesa-a830-20261203;patches-userland/gpu-rc4-20261203` | `f47f569e50` | `reports/turnip-upstream-r71-20261209.md` |
| `phosh-reclaim-rotation` | phosh 旋转状态回收 | `patches-userland/phosh-reclaim-20261128` | `62f83745ce` | `reports/phosh-reclaim-reinstall-r71-20261209.md` |
| `droidloom-sensors-hal` | droidloom 传感器 HAL | `patches-userland/droidloom-sensors-hal-20261213` | `2d4917658c` | `droidloom/archive/2026-12-21-decisions/droidloom-sensors-project-r89-20261212.md` |
| `audio-tplg` | AudioReach TPLG/UCM | `scripts/audio-tplg;scripts/audio-ucm` | `1f02feea7e` | `reports/audioreach-tplg-pr99-20261211.md` |
| `phosh-docked-osk` | phosh docked 保留屏幕键盘 | `patches-userland/phosh-osk-swipe-r77-20261211` | `b3da55bf78` | `reports/phosh-elden8-r77-20261211.md` |

> 注：本表为排版摘要，完整路径/多值/全长 hash 以 `versions/feature-registry.tsv` 为准；TSV 内所有路径与 hash 均经 `--check` 逐条校验。

## 5 诚实边界（不装绿）

1. **仓内可考 vs 仓外产物**：本仓大量实际构建树/安装件在仓外（`out/`、`~/elden-cache/wt/`、设备 `/usr`），
   本表 `code_artifacts` 只收仓内真实存在的补丁目录/脚本/台账/打包定义；仓外件逐条写入 `notes` 声明，
   不把仓外路径冒充为 `code_artifacts`。例如：vk212 构建树 `out/kernel-r102/wt`、UEFI EDK2-Mu 树/固件、
   droidloom rootfs/镜像、ATL APK/运行树、phoc/phosh/stevia 构建树、相机帧文件、Limbus 设备侧 U 系列基线。
2. **浅克隆/大件**：仓外浅克隆或大件不可强绑定 git；仓内保留 patch/ledger + 报告作为可考证锚点，已在 notes 标注。
3. **脚本能机检的范围**：`--check` 只做字段/路径存在/commit 解析+关联/state 等机检，不判语义（例如「补丁是否真修好了」只能读报告/上机读数）。
4. **tracked 性**：脚本只看路径存在，本轮人工另核了 28 个 `code_artifacts` 路径的 `git ls-files` 非空（全部通过）；
   后续若产物变成 untracked 或移走，`--check` 会红/notes 需更新。
5. **upstream 列不是外部实时复核**：状态取自本仓报告（如 aw88461 for-7.5 accepted、audio-tplg PR #99、
   stevia MR350、ATL MR !376、pms#26），外部变动时不重查；由轮换复核更新。
6. **本次未改索引/台账**：按白名单未改 `versions/scripts-inventory.tsv`、`scripts/README.md`、`INDEX.md`、
   `TASKS/README.md`、`scripts/check-doctor` 等；是否登记到脚本索引/门禁交父会话决定（见 §6）。

## 6 后续建议

1. **脚本索引登记**（父会话后补）：`scripts/feature-registry.py` 是新可执行入口，建议登记到 `versions/scripts-inventory.tsv` 与 `scripts/README.md`（本轮白名单禁止改）。
2. **可选接 doctor/门禁**：低风险可把 `python3 scripts/feature-registry.py --check` 接入 `check-doctor`（WARN/FAIL 级别待父会话裁定）；
   若接入需考虑仓外盘迁移/浅克隆下 `verify_refs` 路径搬迁会红，故建议先作为周期性人工门，待稳定后再入 doctor。
3. **轮换节奏**：下次进入新大版本（如 `2027.01`）执行 `--prune --major 2027.01` 干跑 → 人工复核 → `--apply` → 对退役条目 `--retire --apply`；
   本轮种子全 `2026.12`，无需立即 prune。
4. **增补新功能**：新增功能必须同时补真实 `code_artifacts`/`verify_refs`/`git_refs` 并通过 `--check`，才允许入表；`notes` 写清仓外边界。
