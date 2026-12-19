# 2026-11-29 内核对齐最新上游 — 只读盘点（事实清单，不做决策）

> 只读 lane 产物：所有数字均指回本文件 §2 的实跑命令。未改 build/、TASKS/、任何代码或配置；
> 唯一写入 = 本文件。

---

## 1. 一页结论表

| 项 | 现值 | 证据命令 |
|---|---|---|
| 在机内核（U?, ssh elden-root） | `7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty`（#5 SMP PREEMPT Fri Nov 27 19:06:10 CST 2026，aarch64-linux-gnu-gcc 15.2.0 / ld 2.46） | §2.1 |
| build/daily 树 Makefile | `VERSION=7 PATCHLEVEL=3 SUBLEVEL=1`（= 7.3.1） | §2.2 |
| build/daily git HEAD | `4da9a8b69fc8` `drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable`；父链不完整（`Failed to traverse parents of 79a907609d53`） | §2.2 |
| build/daily 工作区 | 非分支 detached-HEAD 态（`## HEAD（非分支）`），**16 文件 dirty（+364 −36）**：eldens 板 DTS×2 + coresight×2 + iris 视频解码 12 文件；untracked = 0 | §2.2/§2.4 |
| build/daily 构建产物 | `.config`（326823 B，CONFIG_LOCALVERSION="-debug-vk189-suspend"）、`vmlinux` 81347888 B、`Image.gz` 21054805 B、`System.map` 12763249 B，均 Nov 27 19:05–19:06 —— 与在机 uname 的 sha/时间一致 ⇒ **在机内核 = build/daily 这棵树的产物** | §2.4 |
| mainline 最新 tag | **v7.4-rc4**（kernel.org 首页 mainline 栏；USTC 镜像 v7.x 目录尚无任何 7.4 tarball，`linux-7.4-rc4.tar.xz` 镜像 404 —— rc tarball 以 kernel.org 首页为准） | §2.3 |
| stable 最新 | **v7.3.6**（USTC 镜像目录列表 + sha256sums.asc 均实查到 `linux-7.3.6.tar.xz`）；longterm = v7.2.15 | §2.3 |
| 版本差距 | 在机 7.3.1 → mainline v7.4-rc4：隔 **7.3.2–7.3.6 五个 stable 点版本 + 7.4 整个 merge window（rc1–rc4）** | §1/§2.3 |
| 下游 payload 规模（最后完整 payload commit） | `88cd0bc0f4f5f` 「elden payload v2: downstream vk64 tree state + cambist upstream parity」= **148 文件，+15513 −700**；此后仅 1 枚单文件补丁（DSI PLL，9 行）+ 当前 dirty 16 文件 | §2.5 |
| 局部补丁库 | `patches/local/` 12 个目录 + `patches/replay-2026-10-17/`（2 枚 patch：payload v2 + DSI PLL）；`patches/` 根另有 13 枚已编号线性补丁（ath12k/dspp-gc/aw86927/wcn7861-ibs/q6apm/dsi/panel/thermal/flash-led） | §2.6 |
| 重放一次的成本面 | 8 步中：建 pristine 基点/下载 = 半自动（curl 可用）；cherry-pick/裁决/dtbs_check = 人工密集；`build-kernel.sh`、`qemu-full-chain-smoke.sh`、`check-doctor.sh`、`apply-kernel-fragment.sh`、`switch-kernel-abi.sh`、`bootimg-replace-kernel.py` 均在盘（§2.7） | §2.7 |

---

## 2. 逐项事实 + 命令 + 原始输出摘要

### 2.1 在机内核身份
命令：`ssh -o ConnectTimeout=8 elden-root 'uname -r; cat /proc/version'`
```
7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty
Linux version 7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty (elden@y700) (aarch64-linux-gnu-gcc (Ubuntu 15.2.0-16ubuntu1) 15.2.0, GNU ld (GNU Binutils for Ubuntu) 2.46) #5 SMP PREEMPT Fri Nov 27 19:06:10 CST 2026
```
（ssh 一次即通；`-dirty` 后缀与 build/daily 的 dirty 工作区一致，见 §2.4。）

### 2.2 build/daily 内核树
命令（cwd = `build/daily`）：`head -5 Makefile`；`git remote -v`；`git status -sb`；`git log --oneline -3`。
```
VERSION = 7
PATCHLEVEL = 3
SUBLEVEL = 1
EXTRAVERSION =
```
remotes：`gh443`/`torvalds` → GEEKiDoS/linux（blob:none）、`mainline` → github.com/torvalds/linux（blob:none）、`stable` → gregkh/linux（tree:0）、另有一条无名的 `ssh://git@ssh.github.com:443/torvalds/linux`。
`git status -sb` 首行 = `## HEAD（非分支）`，随后 16 个 `M`（明细见 §2.4）。
`git log --oneline -3`：
```
4da9a8b69fc85 drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable
88cd0bc0f4f5f elden payload v2: downstream vk64 tree state + cambist upstream parity (H2 experiment reverted)
error: Could not read a2795d9c65bd9d8b863a04dfbf6a05c2e99381d0
fatal: Failed to traverse parents of commit 79a907609d53d5cd645b42c11550d295d43abf99   (命令退出码 128)
```
即：**该仓历史对象不全**（partial clone / shallow 断链），最多只能看清 2 个本地提交 —— 这与
`versions/kernel-src-archive.tsv` 头注「缺 18 个祖先 commit，补齐需要网络（git fetch torvalds）」一致。

### 2.3 上游最新基线
- `timeout 60 git ls-remote --tags https://github.com/torvalds/linux`：rc=0 但**零输出**（GitHub 侧网络不可靠，HEAD 查询直接超时 rc=124）——如实记录，不采信。
- 回退 kernel.org 首页（`curl -sS https://www.kernel.org/`，行号取自输出）：
  - mainline：`https://git.kernel.org/torvalds/p/v7.4-rc4/v7.3` ⇒ **mainline = v7.4-rc4**
  - stable：`https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.6.tar.xz` ⇒ **stable = v7.3.6**
  - longterm：`linux-7.2.15.tar.xz` ⇒ v7.2.15
- 交叉核（USTC 镜像 `kernel/v7.x/` 目录）：目录列表末 = `linux-7.3.6.tar.xz`，`sha256sums.asc` 末行 = `8183d475…  linux-7.3.6.tar.xz`；**镜像上 grep '7\.4' 计数 = 0**，直接 GET `linux-7.4-rc4.tar.xz` = **404**（USTC 未同步 rc tarball；要用 rc 基点需走 kernel.org 或 gregkh tags）。

### 2.4 build/daily 的 config / 产物 / dirty 内容
命令：`ls -la .config vmlinux System.map arch/arm64/boot/Image.gz`；`grep CONFIG_LOCALVERSION= .config`；`git diff --stat`；`git ls-files --others --exclude-standard | wc -l`。
```
.config        326823 B  Nov 27 19:05   CONFIG_LOCALVERSION="-debug-vk189-suspend"
System.map    12763249 B  Nov 27 19:06
Image.gz      21054805 B  Nov 27 19:06
vmlinux       81347888 B  Nov 27 19:06
```
`git diff --stat`（16 files changed, 364 insertions(+), 36 deletions(-)）：
`arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` +10、`sm8750.dtsi` +13、
`coresight-ctcu-core.c`/`coresight-tpda.c` 各 +1、其余 12 个文件全在 `drivers/media/platform/qcom/iris/`（iris_buffer/vb2/vdec/vidc/hfi_gen1_response/hfi_gen2_command/hfi_gen2_response/common/instance.h 等，iris_vdec.c +195 为最大件）。untracked = **0**。
`.config` 抽查：`CONFIG_ARCH_QCOM=y`、`CONFIG_DRM_MSM=y`、`CONFIG_SND_SOC=y`（在机判定无死内核风险）。

### 2.5 下游 payload 规模与内容
- **无法直接对「预期上游基点」做 git diff**：树内父链断裂（§2.2 fatal）且 M1 资产树 2026-10-17 MIGRATION-LOST（`TASKS/UPSTREAM.md` M1 行明示「不再恢复」）。
- 替代证据 1：`git show --stat HEAD`（4da9a8b69fc8）= 1 文件 `drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c` +9。
- 替代证据 2：`git show --stat 88cd0bc0f4f5f`（payload v2）= **148 files changed, 15513 insertions(+), 700 deletions(-)**，其中现查命中的 payload 要件：
  - 板级/SoC DTS 与 binding：`novatek,nt36536-ts.yaml`（触屏 binding，69 行新增）、`qcom,wcn7850-bt.yaml`、`awinic,aw88395.yaml`（+11，功放 binding 扩展）
  - 功放：`sound/soc/codecs/aw88461.c`（**547 行整文件新增**）
  - 触屏：`drivers/input/touchscreen/novatek-nvt36xxx-spi.c`（**926 行新增**）
  - 面板：`drivers/gpu/drm/panel/panel-novatek-nt36536.c`（±132）
  - 相机/cambist/Q24 线：payload 标题明写「cambist upstream parity（H2 experiment reverted）」
  - 无线供电序：`drivers/power/sequencing/pwrseq-qcom-wcn.c`（±698）、`include/linux/pwrseq/qcom_wcn.h`（+36）
  - 电池/battmgr：`drivers/power/supply/qcom_battmgr.c`（±115）、`arch/arm64/configs/qcom-battery.config`（+7）
  - 音频 q6apm：`sound/soc/qcom/qdsp6/q6apm.c`（±58）等
  - M10/fastrpc 非安全域、Q28 显示件不在本 commit 的 diff 里显式命中（它们或走 DTS dirty、或在 patches/local/ 序列里，见 §2.6 与 `archive/20261219-reports-old/upstream-m-series-recon-20261129.md`）。
- 替代证据 3：`versions/kernel-src-archive.tsv` 现查尾部行：`vk180-b5step4b  boot-elden-vk180-b5step4b.img  24223e44ad80-dirty`、`vk181-daily  boot-elden-vk181-daily.img  24223e44ad80-dirty`（历史行的 src 树可核面已随 2026-11-19 清理降级，表头写明）。
- Q28 历史件在 `patches/` 根可见 16+ 枚 `q28-*.patch`（dsi-probe/recover/regdump/round/poweron 等）。

### 2.6 随内核走的补丁库（只列目录与文件数，未读全文）
命令：`ls patches/local/`；`ls patches/`；`for d in patches/local/*/ patches/replay-*/; do ...; done`
- `patches/local/`（12 目录）：20261113-daily-worktree(2)、20261115-dl-cam-hw-interfaces(2)、apss-wdt-20261125(4)、aw86927-chipdata-20261027(2)、b5-resoc-20261027(6)、b5-resoc-20261028(7)、droidloom-local-20261127(5)、droidloom-local-20261128(5)、fastrpc-sensorspd-20261126(2)、psci-vendor-reset-20261123(2)、rpmhpd-drop-presync-floor-20261027(2)、uefi-initrd-probe-20261115(4)。
- `patches/replay-2026-10-17/`（2 枚）：`0001-elden-payload-v2-downstream-vk64-tree-state-cambist-.patch`、`0002-drm-msm-dsi-phy-program-PLL_SYSTEM_MUXES-on-the-firs.patch` —— **payload v2 的固化版就存在**，重放有完整可 `git am` 素材。
- `patches/` 根：13 枚编号补丁（0001-ath12k-shorten-mhi-timeout … 0013-flash-led-ntc-thermal）+ `MODULAR-BOUNDARY.md` + `README.md`，另有大量单文件 candidate/config-fragment/q28-* 历史件。

### 2.7 重放一次的成本口径（SKILL.md 8 步 × 本机现状）
| 步 | 内容 | 本机自动/人工 |
|---|---|---|
| 1 | 定下游 tag（在机 DTB 指纹反查） | **人工**（dtc 反编译 + 指纹对照；本轮在机 uname 已直接给出 `g4da9a8b69fc8`，此步实际可跳） |
| 2 | 建 pristine 基点（下载源码 + git init + tag） | 半自动：curl 到 USTC 可用（7.3.6 tarball 确认存在）；**rc 基点 7.4-rc4 镜像 404，需走 kernel.org 直连** |
| 3 | 下游树解包 + diff -rq + 覆盖成 payload commit | **人工**（但 payload v2 已有固化 patch，或可省） |
| 4 | cherry-pick payload + 冲突裁决（三分类 + API 改名） | **人工密集** |
| 5 | policy 丢弃 out-of-tree 片 + git am 上游件 | 半人工 |
| 6 | config 合并 + olddefconfig + dtbs/dtbs_check + Image.gz/modules | 半自动：`scripts/apply-kernel-fragment.sh`、`scripts/assert-kernel-sane.sh` 在盘；编译走 `scripts/build-kernel.sh`（宿主交叉编译，禁本机平板编译的项目规则不受影响） |
| 7 | 重放 DTB 与在机 DTB 逐行 diff + 固化 patches/replay-* | **人工** |
| 8 | mkbootimg 打包 + selftest + manifest | 半自动：`scripts/bootimg-replace-kernel.py` 在盘；最终门 = `scripts/check-doctor.sh`（FAIL=0 口径）；QEMU 对照 = `scripts/qemu-full-chain-smoke.sh`（单轮 ~35 s，上机前强制） |

---

## 3. 「对齐到最新上游」要动的动作（候选 7 条，每条给前置/判据/风险，**非决策**）

1. **补齐 build/daily 的对象链（或改用新 pristine 树）**
   前置：网络可达 torvalds（本轮 GitHub ls-remote 不可靠，rc tarball 镜像 404）。
   判据：`git fsck --connectivity-only` 无 broken link；`kernel-src-archive.tsv` 恢复契约「源树在盘 ⇒ 本表清空」达成。
   风险：fetch 大；断链处若靠 bundle 补，需先验 `backup/git-slim-20261113/*-all-*.bundle` 覆盖度。
2. **选定基点代次（7.3.6 stable vs v7.4-rc4）**
   前置：动作 1。判据：`git apply --check` / cherry-pick 冲突计数逐 tag 实测（M2 rebase 账已有「mainline 7.4-rc4 五 hunk rc=0」先例）。风险：rc 基点随 rc5/rc6 漂移，需锁 commit。
3. **重放 payload v2 + dirty 增量**
   前置：动作 1、2。判据：`patches/replay-2026-10-17/0001` 可 `git am`；16 文件 dirty（iris/DTS/coresight）单独成 patch 并过 checkpatch。
   风险：iris +364 行与上游 iris 演进冲突面未知；dirty 里的 suspend 相关改动若直接并入会把实验态带进日常镜像（SKILL Pitfall「实验性 DT 混入」）。
4. **在机 DTB 指纹对照（重放第 7 步）**
   前置：新树 `make dtbs` 成功。判据：与在机 boot DTB 字节数 + dtc 反编译 diff 只剩已知有意差异。风险：phandle 重编号噪声需按 SKILL 规则过滤。
5. **config 迁移**
   前置：动作 2。判据：`apply-kernel-fragment.sh` + olddefconfig 后断言 `CONFIG_ARCH_QCOM/DRM_MSM/DSI` 仍在（SKILL 明示 olddefconfig 会静默删）；`.ko` 数量对在机模块树。风险：7.4 merge window 的 Kconfig 改名可能静默丢驱动。
6. **构建 + QEMU 对照 + 上机**
   前置：动作 3–5。判据：`build-kernel.sh` rc=0；`qemu-full-chain-smoke.sh` 过；boot.img selftest 过；manifest UTS 匹配。风险：QEMU 判不了的面（真外设/电源域）仍需上机；b 槽回退预案照旧。
7. **收尾账**
   前置：动作 6。判据：`check-doctor.sh` FAIL=0（WARN 逐条归类）；版本账/身份表更新（**禁重跑 vk-identity.py 生成**）。风险：`kernel-src-archive.tsv` 契约要求源树恢复后清表并复核。

## 4. 已知阻塞（事实，不含解法承诺）
- **M1 干净上游资产树 MIGRATION-LOST**（2026-10-17，`TASKS/UPSTREAM.md` M1 行：树路径失效、不再恢复；方法学存技能 `kernel-downstream-replay`）。
- **build/daily 历史对象不全**：`git log` 第 3 层即报 `Could not read a2795d9c65bd` / `Failed to traverse parents of 79a907609d53`（退出码 128）；`kernel-src-archive.tsv` 头注写明缺 18 个祖先 commit、补齐需网络。
- **在机内核与「基点」的对应只能靠镜像/manifest 列**：§5d 的 src_* 列处于「暂不可核」降级态（C=2 WARN，2026-11-19 处置文）。
- **上游 rc tarball 镜像缺失**：USTC `kernel/v7.x/` 无任何 7.4 件（grep 计数 0、GET 404）；GitHub 直连 `git ls-remote` 本轮不可靠（--tags 零输出、HEAD 超时）。7.4-rc4 基点只能 kernel.org 首页侧证据 + cdn 直下。
- **DTB 指纹判据**：字节相等 ≠ 内容相等（SKILL Pitfall），且 payload v2 固化 patch 与在机 dirty 之间还有 16 文件差，对齐后的「等价性」判据要先定（本 lane 不定）。
