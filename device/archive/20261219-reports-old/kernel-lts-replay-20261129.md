# 内核 LTS 基线重放（R1.2，7.2.15）— 2026-11-29

一页结论。**纯主机侧**：未碰设备写操作（ssh 仅只读查 `/lib/modules`）、未改 `build/daily`（只读拷 `.config`）、未推远端、未派子代理、未发信。build-slot `143004-168265-y700-elden_replay-7215`（-j4）已 take/drop 配平。

## 1. 基点

- `linux-7.2.15.tar.xz`（`https://mirrors.ustc.edu.cn/kernel.org/linux/kernel/v7.x/`，一次下载成功）
- sha256 = `d0f6b1d7324c937ccaeb5c4ca7084bfcf71db2edb3e2d3a31f0ad83a681809ab`（与镜像 `sha256sums.asc` 逐字一致）
- 解到 `build/replay-20261129/pristine-7.2.15/`（symlink → `~/elden-cache/build/replay-20261129/`），`git init` 全量 commit `cd0d1cb04`，tag **`v7.2.15-base`**，`git fsck --connectivity-only` rc=0。

## 2. payload 重放与冲突裁决

对 pristine 依次 `git am`（0001 用 **3-way**：从 7.3.6 重放仓 fetch blob 作 preimage）：

- 0001 payload v2 → **8 处冲突**，逐个裁决（理由表见 `patches/replay-20261229-lts/README.md`）：
  - **取 elden / 整取 7.3.6-elden 版**（4）：gcc yaml（7.2.15 无 power-domains 属性）、dpu_encoder_phys_vid（丢旧 DSC 公式）、msm_iommu（ARM_DMA 块 + alloc/attach 拆分，arm64 无副作用）、panel-nt36536（7.2.15 无此文件，新建）。
  - **双方保留 union**（3）：ath12k/qmi.h、rpmhpd（skip_retention_level + presync_floor 并存）、sound/soc/codecs/Makefile。
  - **取 elden 按 7.2.15 API 适配**（1）：dsi_manager —— 7.2.15 无 `atomic_*_state` helpers，改「一参 `.pre_enable/.post_disable` + 两参 `.atomic_enable/.atomic_disable`」混合形态；已核对 `drm_bridge.c` 核心回退语义（pre_enable 缺 atomic 时走一参；atomic_enable 存在即走 atomic 路径），sm8750 bonded-cmd 晚使能行为不变。
- 0002 DSI PLL → 干净 rc=0。0003 dirty-16 → 干净 rc=0。
- **编译驱动出的 4 文件 iris API 适配**（7.2.15 vs 7.3-elden）：`iris_buffer.c`（采用上游 `iris_get_int_buf_tbl` helper 重构）、`iris_buffer.h`（`iris_destroy_internal_buffer` → void）、hfi gen1/gen2 各去一处 `ret =`/补 `return 0`。均与 7.3.6-elden 逐文件同构。
- 最终态 162 files **+16334/−719** vs v7.2.15-base；分支 `freeze-lts` HEAD `b3cf537fb`。

## 3. 编译校验

- `build/daily/.config`（只读拷）→ `olddefconfig` → 断言 **CONFIG_ARCH_QCOM=y / CONFIG_DRM_MSM=y / CONFIG_DRM_MSM_DSI=y** 全过。
- `make -j4 qcom/sm8750-lenovo-elden.dtb` rc=0，**149098 B**。
- `make -j4 Image.gz` rc=0，**20781190 B**；`make -j4 modules` rc=0，0 error。
- `modules_install` 计 **1494 .ko**；在机 `/lib/modules/7.3.1-…-dirty` = **1505 .ko**（ssh 只读）。差 11 项全可解释：7.3.1 独有新模块 11+（nord/glymur/hawi/maili 时钟、qcom_pas_tee、qcom-rng、v4l2-isp、audiocorecc-shikra、dct-rpp-x1 —— 7.3 新 SoC/子系统，7.2.15 无源）+ 2 项 =m/=y 形态差（drm_vram_helper、gpio-regmap）+ 1 项 config 改名（rc-videomate-m1f↔k100）。非 ±0，属跨大版本（7.2↔7.3）预期差异，已逐项登记。

## 4. 「LTS 重放 vs 7.3.6 重放」对比表

| 项 | LTS（7.2.15）本轮 | 7.3.6（R1.0） |
|---|---|---|
| 基点 sha256（已验） | `d0f6b1d7…809ab` | `8183d475…45723` |
| 冲突数（0001） | **8**（+iris API 适配 4 文件，编译驱动） | 8（7 处 0001 + 1 处 0003） |
| 裁决分布 | 取 elden 4 / union 3 / API 适配 1 | 上游优先 5 / 取 elden 4 / 双方保留 1 |
| 特有适配面 | dsi_manager 混合 bridge ops；iris ×4 | q6apm `gdev->svc.id` API 适配 |
| 板 DTB | **149098 B** | 153136 B |
| Image.gz | **20781190 B** | 未编（R1.0 只到 DTB） |
| .ko 数（对照在机 1505） | **1494**（−11，全解释） | 未编 |
| 净 diff vs 基点 | +16334/−719（162 files） | +15815/−709（162 files） |
| 固化 | `patches/replay-20261229-lts/`（3 patch + README，干净树 am 复验 0 diff） | `patches/replay-20261229/` |

## 5. 残留与上机项

1. LTS 树**未上机**：`fastboot boot` 零写盘先验（屏亮/`uname -r`/suspend）留待下一轮；本轮产物不含 boot.img（打包属 R1.1 `verify` 段）。
2. dsi_manager 的混合 bridge ops 是本轮唯一"手写适配"（非逐字重放），QEMU/上机首验重点盯 DSI 使能时序。
3. ath12k qmi.c/h 按 3-way 保留 7.2.15 底座，WCN7861 面未运行时验证（本轮无设备操作）。
4. `.ko` 差 11 项 = 7.2.15 源码本无（非配置丢失）；若 Mobian/日常需要 7.3 新驱动，属 7.3 旁挂线职责，不回灌 LTS。

---

**结论**：R1.2 LTS 重放完成——7.2.15 pristine 基点（sha256 已验、fsck 干净）+ 3 枚 payload（8 处冲突逐条裁决 + iris 4 文件 API 适配）+ Image.gz/modules/DTB 全编译 rc=0（1494 .ko vs 在机 1505，差项逐条解释）+ 最终态固化并在干净树 `git am` 复验 0 diff。日常基线从此可落 7.2.y；主线 worktree（7.3.6 已有，7.4/7.5 旁挂）继续做上游化。

**绝对路径**：
- 基点树 `/home/xuqianhui/y700-elden/build/replay-20261129/pristine-7.2.15/`（tag `v7.2.15-base`，freeze-lts HEAD `b3cf537fb`；物理目录 `~/elden-cache/build/replay-20261129/`）
- 补丁库 `/home/xuqianhui/y700-elden/patches/replay-20261229-lts/`（3 patch + README.md）
- 本报告 `/home/xuqianhui/y700-elden/archive/20261219-reports-old/kernel-lts-replay-20261129.md`

**Verify**：
```sh
git -C ~/y700-elden/build/replay-20261129/pristine-7.2.15 log --oneline   # 4 commits（squash 后 freeze-lts 分支 3），tag v7.2.15-base
git -C ~/y700-elden/build/replay-20261129/pristine-7.2.15 fsck --connectivity-only   # rc=0
ls -l ~/y700-elden/build/replay-20261129/pristine-7.2.15/arch/arm64/boot/Image.gz    # 20781190
ls -l ~/y700-elden/build/replay-20261129/pristine-7.2.15/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb  # 149098
git -C ~/y700-elden/build/replay-20261129/pristine-7.2.15 worktree add /tmp/ltsv v7.2.15-base --detach && \
  for p in ~/y700-elden/patches/replay-20261229-lts/0*.patch; do git -C /tmp/ltsv am "$p"; done && \
  git -C /tmp/ltsv diff freeze-lts --stat | wc -l; git -C ~/y700-elden/build/replay-20261129/pristine-7.2.15 worktree remove --force /tmp/ltsv
```
