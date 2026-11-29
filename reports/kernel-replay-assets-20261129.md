# 内核可重放资产重建（R1.0，P1 lane）— 2026-11-29

一页结论。全程主机侧只读 + 新建目录；未碰 `build/daily`（仅 `git diff`）、`out/`、boot_b、设备；未推任何远端。

## 1. 基点

- `linux-7.3.6.tar.xz`（`https://mirrors.ustc.edu.cn/kernel.org/linux/kernel/v7.x/`，一次下载成功 162613036 B）
- sha256 = `8183d475a76a0faffa92d6cd500af421f589dfd0300a0f1060bb875e11d45723`（与镜像 sha256sums.asc 逐字一致）
- 解到 `build/replay-20261129/pristine-7.3.6/`（实为 symlink → `~/elden-cache/build/replay-20261129/`），`git init` 全量 commit `41f5cbb1b`，本地 tag **`v7.3.6-base`**。`git fsck --connectivity-only` rc=0（对比 build/daily 的断链）。

## 2. payload 落地结果

对 pristine 依次：payload v2（`git apply --reject`，7 文件冲突）→ DSI PLL 0002（干净）→ dirty-16（1 hunk 冲突）。
最终 3 个 commit：`3a3f694f2`（payload v2 重放）→ `d729635a4`（DSI PLL）→ `cb574daba`（dirty-16）。
净效果 162 files +15815/−709 vs v7.3.6-base。

**冲突裁决**（8 处，详见 `patches/replay-20261229/README.md` 表）：
- 上游优先（5）：pcie-qcom iommu-map 解析、q6apm pos_buf/hw_ptr/token、q6apm-dai pointer、panel NT36536 Kconfig select、dirty 的 iris_vidc `plat:`→`platform:`（7.3.6 已改）。
- 取 elden（4 处中的 4）：btqca WCN7861 inband-sleep 守卫、gcc-sm8750 binding CX+MX、dpu DSC 行宽公式、q6apm probe `audioreach_set_apm_src_port()`（**双方保留**：上游 get_apm_state 照留；API 适配 `gdev->svc.id`）。

**复验**：干净 worktree（v7.3.6-base）上三枚补丁 `git am` 全部 rc=0，结果树与裁决树逐文件一致（唯一差异 = 一个未跟踪杂物 `Documentation/.renames.txt`，已删）。

**可选快验**：`make defconfig` rc=0；`make qcom/sm8750-lenovo-elden.dtb` rc=0，产物 **153136 B**（build-slot 141102-3083103 已 drop）。

## 3. 与在机 7.3.1 的差异清单

**已知有意差异**（replay 决策，非漂移）：
1. 基点 7.3.1 → 7.3.6：吃进五个 stable 点版本的全部上游修复。
2. 上游优先裁决的 5 处：payload v2 中被 7.3.6 等价/超集实现取代的 hunk 不再携带（功能面被上游覆盖，含 pcie iommu-map、q6apm 音频位置跟踪重写）。
3. q6apm probe src-port 用 7.3.6 新 API `gdev->svc.id`（旧 `svc_id` 字段已改名）。
4. dirty-16 少 1 hunk（iris_vidc bus_info 字符串，上游已同义修改）：+363/−35 vs 原始 +364/−36。

**待查差异**（本轮无设备/DTB 对照，需上机或取在机 DTB 后核）：
1. `make dtbs` 未跑全量、未做 dtbs_check（0 诊断门未验）；板 DTB 153136 B 未与在机 boot_b DTB 反编译 diff。
2. 7.3.2–7.3.6 stable 对 iris / DSI 的行为面变化（如 dpu 的 `DIV_ROUND_UP` 上游微调）与 elden 补丁的**运行时**相容性未验证——本轮只到「补丁序列干净落地」。
3. `patches/local/` 12 目录 + `patches/` 根 13 枚编号补丁未并入 payload（工单范围外）；完整功能等价 = payload v3 + 这批补丁，R1.1 需重组。
4. gcc-sm8750 binding 允许 CX+MX，但 gcc-sm8750.c 驱动是否真消费 MX 未逐行核（payload 有 +3 行，假定即此）。

## 4. 下一步 kernel-replay.sh 五段式建议接口

```sh
scripts/kernel-replay.sh fetch  <tag>   # tarball（USTC→kernel.org 兜底）→ sha256 校验 → pristine worktree + tag v<tag>-base
scripts/kernel-replay.sh apply          # git am patches/replay-<date>/ 全绿 + 失败时输出 .rej 冲突报告（不自动裁决）
scripts/kernel-replay.sh config         # 拷在机 .config → apply-kernel-fragment.sh → olddefconfig → 断言 ARCH_QCOM/DRM_MSM/DRM_MSM_DSI 仍在
scripts/kernel-replay.sh build          # build-kernel.sh（-j26）+ Image.gz/modules + .ko 数对照在机模块树
scripts/kernel-replay.sh verify <boot.img> # mkbootimg --selftest + qemu-full-chain-smoke.sh + dtb 反编译 diff（phandle 过滤）+ manifest
```

要点：`apply` 段以 `patches/replay-<date>/` 为唯一 payload 真源（本目录即 v3 首版）；`fetch` 段必须记 sha256；`verify` 段出口门沿用 R1.1 判据（dtbs_check 0 诊断 / 0 error / .ko ±0 / selftest / qemu smoke）。

---

**结论**：R1.0 完成——7.3.6 pristine 基点（sha256 已验、fsck 干净）+ 三枚有序 payload 补丁（干净树 git am 全绿）+ 板 DTB 编译 rc=0（153136 B）已固化，后续每次升级只需对新基点重放本序列并按冲突表增量裁决。

**绝对路径**：
- 基点树 `/home/xuqianhui/y700-elden/build/replay-20261129/pristine-7.3.6/`（tag `v7.3.6-base`，HEAD `cb574daba`；物理目录 `~/elden-cache/build/replay-20261129/`）
- 补丁库 `/home/xuqianhui/y700-elden/patches/replay-20261229/`（3 patch + README.md）

**Verify**：
```sh
git -C ~/y700-elden/build/replay-20261129/pristine-7.3.6 log --oneline        # 4 commits, tag v7.3.6-base
git -C ~/y700-elden/build/replay-20261129/pristine-7.3.6 fsck --connectivity-only   # rc=0
git -C ~/y700-elden/build/replay-20261129/pristine-7.3.6 worktree add /tmp/rv v7.3.6-base --detach && \
  for p in ~/y700-elden/patches/replay-20261229/0*.patch; do git -C /tmp/rv am "$p"; done; \
  git -C ~/y700-elden/build/replay-20261129/pristine-7.3.6 worktree remove --force /tmp/rv
ls -l ~/y700-elden/build/replay-20261129/pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb  # 153136
```
