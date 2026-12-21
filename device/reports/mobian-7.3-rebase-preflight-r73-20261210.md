# Mobian sm8750 内核包 7.2.15 → 7.3.8 本地 rebase 预演（R73, lane b）

日期：2026-12-10　工作树：`~/elden-cache/build/replay-20261129/pristine-7.2.15`
新分支：`wip/mobian-sm8750-7.3`（HEAD `122410ba15e9`）。**未 push、未动 `mobian-sm8750-7.2`（仍 `ea73ed5609cf`）、未整核编译。**

## 0 结论

**能迁。** 6 枚自有提交全部重放到 salsa 7.3.8 之上，8 处冲突全部按 7.3 现状裁决完毕（无一倒退 7.3 API）；diffstat 与 7.2 期基线同量级（差项全部可解释）；风险集中在「未编译验证」（本轮明令禁编）与 ath12k qmi.c/qmi.h 混合态，push 前应先过一轮编译。

**任务书勘误（以 supervisor 裁决为准）**：原任务书写「三枚自有提交」，实际 7.2 分支 tag 之后有 **6 枚**（含 payload 基座 `63b111053ec5`、已 push 的 `064079b8` watch 修正、本地面板注册 `ea73ed5609cf`）；7.2 期基线 diffstat「184 files, 41197+/719−」恰好 = `salsa-v7.2.15..48bccc69`（含 63b、不含 ea73ed）。本轮按 supervisor 指示全量 6 枚重放。

## 1 tag 与 fetch 读数

- **salsa 无 `v7.3.8` tag**（fork `xuqianhui/qcom-linux` 与上游均无；`?search=v7.3.8` = []）。等价 tag = **`upstream/7.3.8`**（annotated，PGP "This is the 7.3.8 stable release"）：
  - tag 对象 target（peeled commit）：**`5c986616994475d0e5f56f22dfddd2fadcd2c07b`**（"Linux 7.3.8"，GKH，2026-12-06）。
- 取 tag：fork 的 ssh 远端无此 tag（`无法找到远程引用`），改从上游公开仓
  `https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux.git` fetch
  `refs/tags/upstream/7.3.8 → refs/tags/salsa-v7.3.8`，**一次成功**（7.2.15 同源，增量小，未触发 300 s 打包超时坑；`timeout -k 30 2400` 仍按规程套着）。另建同名别名 tag `salsa-upstream/7.3.8`（指向同一 tag 对象 `53df84e4`），与 L0 取数口径的 ref 名对齐。
- 远端分支头 `064079b8` 另经 `ssh://git@salsa.debian.org/xuqianhui/qcom-linux +refs/heads/*` 取回。
- 附带核实：salsa 7.3.8 tag 树里 `Documentation/.renames.txt` 判据沿用（`git show salsa-v7.3.8:Documentation/.renames.txt` 存在）；**7.3.8 tag 树无 `debian/`**（pure upstream tag）。

## 2 分支形状

读数：`git log --oneline -6 wip/mobian-sm8750-7.3`（留档 `out/mobian-r73/rebase/wip-branch-log.txt`）：

```
122410ba15e9 panel: enable DRM_PANEL_NOVATEK_NT36536 in the elden config fragment  ← ea73ed5609cf 重放（改写，见 §4-⑥）
7986c08d286a debian/watch: look for 7.x releases on kernel.org                     ← 064079b8 原样
269514be73f4 debian: add Mobian-style packaging for sm8750 (7.2.15-1)              ← 48bccc69 原样
12c8f6ed00a0 elden dirty-16 (iris vdec G4 + board DTS + coresight) + iris 7.3-API… ← fa13c024 重放（16 files +363/−35）
897deb83333c drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable     ← af711f67 原样（+9）
d287b2e01bc0 elden payload v2: downstream vk64 tree state + cambist upstream parity← 63b111053ec5 重放（8 冲突裁决，见 §4）
5c9866169944 Linux 7.3.8                                                           ← salsa-v7.3.8
```

- 每枚均带 `-x` 標記 `(cherry picked from commit …)`；改写的两枚在 message 里注明裁决。
- `mobian-sm8750-7.2` 指针前后均 `ea73ed5609cf`，未动；期间临时 stash 的 7.2 脏文件（`debian/changelog.in` 未提交的 7.2.15-2 条目）已原样 pop 回。

## 3 diffstat 对比表

| 项 | 7.2 期（tag..ea73ed5609cf） | 7.3 本轮（salsa-v7.3.8..wip） | 差值与解释 |
|---|---|---|---|
| files changed | 186 | **183** | −3：① `panel-novatek-nt36536.c` 在 7.3.8 已上游（A→M）；② `panel/Kconfig`、`panel/Makefile` 7.3.8 已注册该驱动，重放成 no-op；③ `iris_hfi_gen1_command.c` 的 ret 适配 7.3.8 已有，重放成 no-op |
| insertions | 41212 | **40710** | −502：主项 = panel 文件 A→M（整文件 +486 变成 elden 增量 ~+30）；其余小幅漂移见下 |
| deletions | 719 | **655** | −64：iris gen1/gen2 适配在 7.3.8 上游已就位（fa13c024 重放净额从 +398/−131 变 +363/−35） |
| 逐文件增量（7.2−7.3，insertions） | panel −456、qmi.h +31（union 补回上游字段）、msm_iommu −22、iris_buffer.c −30、gcc.yaml −4、其余 ≤±3 | | 全部为跨版本漂移，无内容缺失 |
| 任务书基线（tag..48bccc69） | 184 files, 41197+/719− | — | 与本轮口径差 = ea73ed 面板提交（4 files +16/−1）＋上述 no-op 差 |

- `debian/` 文件清单 **22 文件，与 7.2 期逐文件一致**（`git ls-tree` diff 为空）；`debian/watch` 内容 = 7.2 期推送版（v7.x + `7\.2\.?\d*` 匹配）。
- `debian/changelog` 版本串仍为 **`linux (7.2.15-1)`**（我们自带 packaging 原样重放；7.3.8 tag 无 debian/ 模板可对齐）。**下一手需出 `7.3.8-1` 新条目**。
- `debian/watch` 去重裁决：salsa 7.3.8 tag 树无 `debian/watch`（无 7.3 模板），`064079b8` 原样保留，无重复。

## 4 冲突清单与裁决（8 处，全在 `63b111053ec5` 重放；其余 5 枚干净或 no-op）

总口径：payload 内容源自 7.3.6-elden 整体版；凡 7.3.8 已吸收的 elden 适配一律不再重放（不倒退 7.3 API）。

| # | 文件:位置 | 裁决 | 理由 |
|---|---|---|---|
| ① | `Documentation/.../qcom,sm8750-gcc.yaml` power-domains | **取 payload（整文件）**：minItems:1 + CX/MX，去掉 required/example 的 power-domains | 同 7.2 期：payload 的 sm8750.dtsi 给 gcc 挂 CX+MX，binding 须自洽；7.3.8 上游仍只有 CX |
| ② | `dpu_encoder_phys_vid.c` drm_mode_to_intf_timing_params | **取 payload（整文件）**：丢 `drm_dsc_get_bpp_int` 旧行宽公式，用 `dce_bytes_per_line*8` 推导 + disable() master 提前 return 重构 | 7.3.8 仍是旧公式；elden 修 DSI/DPU 每行差一拍，为待上游化内容 |
| ③ | `dsi_manager.c` bridge funcs 表 + pre/post 签名 | **取 payload 主体 + 按 7.3 API 重接**：恢复 `.atomic_create_state/destroy/duplicate` helpers；`.pre_enable/.post_disable`→`.atomic_pre_enable/.atomic_post_disable`（签名补 `struct drm_atomic_commit *`）；保留 `.atomic_enable/.atomic_disable`（7.3.8 `drm_bridge.h:244/261` 仍两参 hooks）；bonded-DMA 全套保留 | 7.2 期因 7.2.15 无 atomic_*_state 才用混合形态；7.3.8 有全 atomic 面，按「不倒退 7.3 API」回全 atomic 形态，sm8750 bonded-cmd 晚使能语义不变 |
| ④ | `msm_iommu.c` alloc/new 拆分 + splash 区 | **取 payload（整文件）**：`linux/of_address.h`、`splash_iova/splash_size`、destroy unmap、`msm_iommu_record_boot_framebuffer`、`msm_iommu_disp_get_splash` | 同 7.2 期「整体取 7.3.x-elden 版」；7.3.8 上游仍单函数形态，无 7.3.7/7.3.8 stable 改动会丢（:2 vs :3 全 diff 只有 elden 增量） |
| ⑤ | `ath12k/qmi.h` 大面积 | **union**：以 payload 为底，补回 7.3.8 上游的 `dynamic_mem_support(_valid)`、`dynamic_ddr_support`×2、`enum ath12k_qmi_firmware_mode`（弃 payload 的 `#define ATH12K_FIRMWARE_MODE_OFF` 宏形态）、`fw_start` enum 原型、`qmi_wlanfw_fw_ready_ind_msg_v01` | 7.3.8 的 dynamic-DDR 面 + enum 是上游 API 不得倒退；payload 的 QDSS/caldb/PMU/tme_lite 下游定义保留（合并后 qmi.c 两侧符号都引用）；**qmi.c/h 混合态未编译验证，push 前必编** |
| ⑥ | `rpmhpd.c` struct + corner 逻辑 | **取 7.3.8 为底 + presync_floor**：不恢复 `skip_retention_level`（7.3.8 已把 retention 跳过改为无条件，恢复即倒退）；只加 `@presync_floor` doc、bool 字段、`gfx/gmxc .presync_floor=true`、`set_corner` 的 presync 分支（`max(corner, pd->enable_corner)`，`enable_corner` 7.3.8 仍在）；descriptor 顺序差异取 7.3.8 | 同 7.2 期 union 的 7.3 化改判 |
| ⑦ | `sound/soc/codecs/Makefile` | **union**：7.3.8 底 + `snd-soc-aw88461-y` 与 `obj-$(CONFIG_SND_SOC_AW88461)` 两行（`aw88461.c` 由 payload 新增，在树） | 与 7.2 期同 |
| ⑧ | `panel-novatek-nt36536.c` | **取 payload（整文件）**：`to_primary_dsi`→DSI0、init 重试 ×3、`power_off` 标签、`.enable` hook、`force_hz` module_param、165 Hz preferred + 模式重排、backlight 前置解析 | 7.3.8 上游已收该 panel（与 7.3.6-elden 版仅 elden 增量之差），elden 增量照带 |

**非 63b 的两处改写重放：**
- `064079b8`（watch）：原样重放，无 7.3 模板冲突（见 §3）。
- `ea73ed5609cf`（panel 注册）→ `122410ba15e9`：Kconfig/Makefile 两 hunk 在 7.3.8 已上游成 no-op 被自动丢弃；**「drop MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT」半句按裁决撤销**（该 flag 是 7.3 DSI 特性，7.3 上存在且应保留），改写 message 说明；仅保留 `debian/config/arm64/config.elden` 的 `CONFIG_DRM_PANEL_NOVATEK_NT36536=y`。对照：7.2 期删了 flag + 补 Kconfig/Makefile/config 三处；7.3 期 flag 留、只补 config 一处。
- `fa13c024f59f`（dirty-16）：首次单独试放时 `sm8750-lenovo-elden.dts` 报 modify/delete（当时 payload 基座未放）；按 6 枚顺序重放后干净，iris 适配 4 文件中 3 处在 7.3.8 已上游化（净 −96 deletions），无手工裁决。

## 5 下一手（push + MR 的清单与风险）

1. **先编译再 push**（本轮禁编未验证）：`olddefconfig` + `Image.gz`/`modules`/DTB，重点盯 ③ dsi_manager 全 atomic 形态、⑤ ath12k qmi.c↔qmi.h 符号一致性（`fw_init_done` vs `fw_ready` 双轨、`FIRMWARE_MODE` enum/宏）、`aw88461` Kconfig 条目是否在 payload 的 Kconfig 里。
2. `debian/changelog` 出 `7.3.8-1` 条目（现仍是 7.2.15-1）；`debian/watch` 的匹配串 `7\.2\.?\d*` 顺手放宽为 `7\.3` 系或通用 `7\.`。
3. push 顺序：`git push salsa wip/mobian-sm8750-7.3`（或按惯例推 `mobian-sm8750-7.3`），MR 目标 Mobian `qcom-linux`；MR 描述附本报告 §3/§4。
4. 风险：a) 未编译 —— 语法/符号错误风险全未排除；b) `upstream/7.3.8` 是 Mobian 打的 upstream tag，非 kernel.org `v7.3.8` 原对象（内容一致性建议 push 前 `git diff 5c986616… <kernel.org tag>` 抽验或核对 tag PGP）；c) ath12k qmi 下游 QMI 消息与 7.3.8 上游服务端语义漂移（tme_lite/PMU）需上机验 Wi-Fi；d) 7.3.8 的 `arch/arm64/boot/dts/qcom/sm8750*.dtsi` 上游演化与 payload dtsi 覆盖面需 `dtbs_check` 复核。

## 6 对 quilt 化的意义

lane a 现查（`reports/mobian-upstream-survey-r73-20261210.md`）：Mobian 7.3 线打包形态是 **quilt**（`debian/source/format = 3.0 (quilt)`、`debian/patches/<vendor>/` + series、设备 kconfig 在 `debian/config/<soc>.config`、`Source: linux-7.3-<soc>`），不是我们现在的「树内 payload 重放」形态。对重放后的 diff（183 files，+40710/−655）按「上游已有文件上的增量 vs 下游独有文件」分组的初判（未真拆）：

| 分组 | 文件数（M/A） | 内容 | quilt 初判 |
|---|---|---|---|
| `debian/**` | 22 A | 打包本体（changelog/rules/config/watch…） | **不算 patch**：quilt 形态下这就是 debian/ 分支目录本身；我们的 `config.elden` 片段改写为 `debian/config/sm8750.config` 类形态 |
| 下游独有非 debian 文件 | 26 A（+8502 行） | 板 DTS 1 + arch config 片段 10 + 新驱动 9（nvt36xxx-spi、gc08a8、gt9764、s5kjns、csid-980、vfe-gen4、wl2868c、aw88461、qcom_wcn.h 头）+ 绑定 7 + `README.sm8750-linux` | **~15–20 枚**：每个新驱动 1 枚（绑定 yml 并入对应驱动 patch），板 DTS 1 枚，config 片段合并 1–2 枚，README/杂项 1 枚 |
| 上游已有文件上的增量 | 135 M（净 −3152 行，即在上游基础上回退/改写） | drm-msm ~30 文件、iris 12、camss 10、ath12k 10、dwc3 9、sound/qdsp6 5、clk 4、smm-iommu 3、其余零散（usb/phy/pci/leds/coresight/bindings…） | **~30–40 枚**：drm-msm 拆 5–8 枚（dpu/、dsi/、panel/、iommu 分开），iris、camss、ath12k 各 1–2 枚，dwc3 1 枚，sound 2 枚，每子系练 1 枚；bindings 逐个并入对应驱动 patch |
| **合计** | 183 | | **约 45–60 枚 quilt patch** |

**必须拆开（不可并枚）的边界**：① 有独立上游化评审价值的（DSI PHY PLL_SYSTEM_MUXES、DPU 行宽公式、dsi_manager bonded-DMA、msm_iommu continuous-splash、rpmhpd presync_floor）各自成枚；② 板级/下游 hack（elden DTS、config 片段、`is_sm8750` 分支、ath12k 下游 QMI 消息、panel elden 增量）归 `<vendor>/`（如 `debian/patches/elden/`）与上游化候选分开；③ 与 Mobian 自带 `debian/patches/debian/` series 的衔接：我们 22 文件 debian/ 里已含 `debian/patches/debian/0122-wireless-…regdb` 与 `series`，quilt 化时要与 Mobian 模板的 series 合并去重（本轮未做，列为 MR 前动作）。
