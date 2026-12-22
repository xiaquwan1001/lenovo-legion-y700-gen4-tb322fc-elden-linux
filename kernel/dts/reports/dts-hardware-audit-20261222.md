# 硬件功能支持 × DT 描述完整性审计（2026-12-22）

> 范围：日常线树 `kernel/cache/wt/lts-74`（在机内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` 的源树）、
> 设备只读现态（`root@192.168.7.1`，在机 DT/配置/模块）、`kernel/dts/versions/dt-conformance-ledger.tsv`。
> 改动只落树 + 导出补丁；未刷机。设备侧验证列为「需上机」。

## 0. 先给数字

| 判据 | 改前 | 改后 |
|---|---|---|
| 本树 `CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb` schema 诊断 | **1**（`tn@109ab000: arm,primecell-periphid` 不在 binding） | **0**（仅 2 条既有 dtc W：`splash_region` unit name、`dsi@ae96000` addr_size） |
| 修改的 5 个 binding 定向 `dt_binding_check` | wl2868c 例失败（`anyOf` 缺 `vin7/vsys-supply`）、其余过 | 5/5 `rc=0` |
| 板级 `firmware-name` 显式声明（iris） | ✘（本地板文件缺，依赖驱动默认名） | ✔ `qcom/sm8750/LENOVO/elden/vpu35_4v.mbn` |
| `wl2868c` 输入轨描述 | ✘（本树无 `vsys/vin*`，binding 为 v12 前草稿） | ✔ `vsys/vin12/vin34/vin5/vin7-supply` + 上游 v12 binding |
| 兼容串 fallback（BT 7861 / 触觉 86937） | ✘ 单值自造 binding | ✔ `wcn7861-bt,wcn7850-bt` / `aw86937,aw86927` + v6/v5 binding 形态 |
| 在机设备硬件功能 | iris=`okay` + `qcom_iris` 已加载 + 固件 `vpu35_4v.mbn` 在位；TRNG/CTCU/TPDM/TNOC 模块已加载 | 已重建并以 `fastboot boot` 零写盘上机复验（见 §4）；盘上 boot_b 未刷，仍为旧核 |

## 1. 硬件功能支持完整性（设备只读 + 配置 + 源树）

| 硬件块 | 驱动/配置支持 | DT 描述（lts-74） | 判定/留账 |
|---|---|---|---|
| 视频解码 iris / VPU 3.5 | `CONFIG_VIDEO_QCOM_IRIS=m`，`qcom_iris` 在 `/proc/modules`；`soc@0/video-codec@aa00000 status=okay` | 节点 `disabled` 默认，板级 `okay`；**本轮补板级 `firmware-name`**（设备 `/lib/firmware/qcom/sm8750/LENOVO/elden/vpu35_4v.mbn` 已存在） | 已补齐 DT 合规；硬件解码此前 vk205 实测过 h264/hevc framemd5，新固件路径需重建上机复验（**需上机**） |
| GPU / GMU / zap | adreno + gmu，`renderD128` 在机；`gpu_zap_shader` 板级 firmware-name 已有 | `&gpu`/`&gmu`/`&gpu_zap_shader` okay | 完整。注：板级 `adreno-44050000` 是本机 Mesa/驱动 catalog 降级 workaround，非硬件真相 |
| 显示 MDSS/DPU/DSI×2/PHY/panel/背光 | 驱动全在，card0-DSI-1 connected | 全部节点在；`mdss` iommus 挂 DPU 为本机实测必需（改回上游形状曾 10 条 context fault） | 功能完整；binding 差异属 keep-local（台账 D28/D29） |
| 音频 WCD9395/SWR/VA macro/扬声器/麦克风 | `sound` 声卡在、`aw88461` 功放、wcd939x、vamacro | 节点/路由/电源在；aw88395 binding 已对齐上游 v3 形态 | 完整 |
| 触觉 AW86937 ×2 | `aw86927-haptics` 绑定；本地驱动查 CHIPID | 本轮补 `compatible` fallback 对 `"awinic,aw86937","awinic,aw86927"` | 完整（binding 过） |
| 触屏 NT36536 | `novatek-nvt36xxx-spi`，event4 在机 | SPI 节点 + panel 关联在 | 完整（本地私有 binding 待上游系列合入） |
| 相机栈（CAMSS/CCI/CSIPHY/sensors/lens/wl2868c/flash） | 驱动/模块在，video/media 节点在 | 本轮补 WL2868C 的 VSYS/VIN 输入轨（上游已接受 v10 delta + v12 binding） | 完整；出流回归另账 |
| 蓝牙 WCN7861 | `hci0` 起、`qca/brh*` 固件下载成功 | 本轮补 fallback 对 `"qcom,wcn7861-bt","qcom,wcn7850-bt"`（上游 v6 binding 只认对） | 完整 |
| WiFi WCN7861/ath12k | `wlan0` 在；`CONFIG_ATH12K=y` | pcie/wifi/wcn7861-pmu 节点在 | 完整；`qcom,msi-iova` 属本地 binding 白名单 |
| USB / Type-C / DP altmode | dwc3+ucsi+fsa4480+ptn3222 在 | 节点在；dwc3 binding 修改随 v17/v18 系列 | 完整 |
| UFS / microSD / PCIe / PMIC / regulators / thermal / RTC/PON | 驱动在 | 节点/电源/thermal 在 | 完整 |
| 硬件 TRNG | `CONFIG_HW_RANDOM_QCOM=m`，`qcom_rng` 已加载；`rng_available=smccc_trng qcom_hwrng none`（当前选中 smccc，质量 1024） | `rng@10c3000 okay` | 支持完整（非缺失） |
| Coresight CTCU/TPDM/TPDA/TNOC | `CONFIG_CORESIGHT_CTCU/TPDM/TNOC=m` 均在 `/proc/modules` | 节点在，TNOC 有 `arm,primecell-periphid`；本轮补 binding PrimeCell `$ref` 消 schema 红 | 完整 |
| QCE `crypto@1dfa000` | **未编**：Kconfig `CRYPTO_DEV_QCE` 依赖 `(BROKEN && ARCH_QCOM)`（`drivers/crypto/Kconfig:531`），上游标记 BROKEN（与 secure world 抢硬件/比 CPU 慢）；defconfig 也不开 | 节点 `okay` | **不是缺口**（上游明确 BROKEN，不强行开 `=m`） |
| 内联 ICE | `qcom-ice` 驱动在 | `ice` 节点在 | 完整 |
| Modem `remoteproc@4080000` | 无 modem 固件/`baseband=apq` | 节点 disabled | 无硬件/固件，不投入 |
| IPA | `CONFIG_QCOM_IPA=m`，但**无 DT 节点、设备无硬件证据、无固件** | 无节点 | 非当前需求；不伪造节点 |
| SF21NFC | 无硬件（PITFALLS #108） | `i2c0` disabled | 无硬件，不投入 |
| Gunyah / SPSS / SOCCOP / PMIC hv-haptics / vendor `bl@11` / `bias@3e` / `lpass_bt_swr` | 无上游驱动或无消费方；`bias@3e` 功能已由 `vreg_6v1_vsp/vsn` 固定 regulator + GPIO72/73 覆盖 | 按原厂 DT 审计属未投入块 | 不写入上游件（台账 D 系列/能力表） |

## 2. 本轮修复（`lts-74` 提交 `0d6c406e1` = `elden 0019`）

补丁入库：`kernel/dts/patches/local/dts-audit-20261222/0001-elden-0019-dts-bindings-close-hardware-DT-gaps-and-a.patch`、`0002-elden-0019.1-dts-bindings-restore-AW88461-sync-flag.patch`

1. **iris**：`&iris` 增 `firmware-name = "qcom/sm8750/LENOVO/elden/vpu35_4v.mbn";`，删「不需要 firmware-name」过时注释；对应上游 v14/#951（共享 rootfs 必须板级路径；设备固件新路径已在位）。
2. **WL2868C**：根节点补 `wl2868c_vsys` 固定 regulator 占位；`pmic@2f` 补 `vin12/vin34/vin5/vin7-supply` 与 `vsys-supply`；binding 升到上游 v12 已接受形态（含 `anyOf` vin7/vsys、准确 maintainer/描述/example）。
3. **蓝牙**：`bluetooth` compatible 改 fallback 对 `"qcom,wcn7861-bt", "qcom,wcn7850-bt"`；`qcom,wcn7850-bt.yaml` 升到 v6 fallback `oneOf` + `firmware-name minItems:2`。
4. **触觉**：两个 `haptic-controller` compatible 改 fallback 对 `"awinic,aw86937", "awinic,aw86927"`；`awinic,aw86927.yaml` 改回上游 v5 的 `oneOf` 形状并保留本地 `firmware-name`/`awinic,ram-waveform-index` 声明。
5. **AW88461 binding**：`awinic,aw88395.yaml` 对齐上游 v3（删硬性 reset/firmware 约束，**保留** `awinic,sync-flag: false`，DVDD 允许 aw88261/aw88461）。注：`0d6c406e1` 当时误删 `sync-flag:false`，已由后续本地 commit `573185765`（elden 0019.1）恢复；该 commit 只改 binding（本机 DTS 无 sync-flag），`dt_binding_check` rc=0、`dt-validate` 阴性/阳性对照通过。
6. **Coresight TNOC**：`qcom,coresight-tnoc.yaml` 增 `primecell` `$ref` + `unevaluatedProperties:false`，接受 DTS 已有 `arm,primecell-periphid`；本地 `dtbs_check` 由 1 条诊断归零。

## 3. 门禁与回滚

- 验证（临时 worktree `/tmp/lts74-dts-check` + `O=/tmp/lts74-dts-obj`，均用 `slots run`）：
  - `make ... CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb` → **0 schema 诊断**；`fdtget` 读回 iris `firmware-name` 正确。
  - 5 个改动 binding 定向 `dt_binding_check DT_SCHEMA_FILES=<file>` → **5/5 rc=0**。
- 未做：**未重建内核镜像、未刷设备**。设备仍需按常规 build/deploy 流程重建（DT 改动不影响当前运行内核），上机判据 = `firmware-name` 下 iris probe、WL2868C supplies 绑定、BT/触觉仍绑定。
- 回滚：`git -C kernel/cache/wt/lts-74 revert 573185765 0d6c406e1`（或 `git apply -R` 上述补丁）；无设备写面。
- 留账（未动）：台账 D03（gcc CX+MX，需 0001-only 冷起复验）、D15/D16（q6apm iommus，上机实测 4 条必需）、D28/D29（mdss iommus，改回上游形状实测 fault）、D37/D41（本地驱动语义，需驱动+binding 论证）。

## 4. 上机复验（2026-12-22，零写盘）

- **树状态**：`lts-74` 先合并 T134/r102 遗留链（`0c176e8fd`：PON 复位原因、pstore/blk、ADSP remote heap `no-map`）成 `3ea99c849`，再与 `elden 0019` 叠加；现 HEAD = `573185765`（elden 0019.1，仅恢复 AW88461 `sync-flag:false` binding 约束，不改 DTS）；上机复验内核对应 `3ea99c849`。`.config` = `config-pstore-blk-20261214`（与 vk212 同源，delta 0）。
- **构建**：`build-kernel.sh Image.gz dtbs modules` rc=0、errors=0、warnings=0；符号守卫 OK；UTS = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g3ea99c8493cb`；`Image.gz` sha `9f348665…`、dtb sha `7f4b6555…`。
- **投放**：`device/out/kernel-0019/boot-elden-0019.img`（sha `d03768d3…`，86253568 B）+ `fastboot -s HA2EXB0E boot`（**零写盘**，未改任何分区）；前置 `device/scripts/qemu-full-chain-smoke.sh` 4/4 PASS。
- **读数**（原始输出 = `kernel/dts/reports/artifacts/dts-audit-20261222/device-verify-20261222.txt`）：
  | 判据 | 结果 |
  |---|---|
  | 新 DT 读回 | iris `firmware-name=qcom/sm8750/LENOVO/elden/vpu35_4v.mbn`、`status=okay`；adsp heap `no-map`；wl2868c `vsys/vin12/vin34/vin5/vin7-supply` 5/5 present；BT `qcom,wcn7861-bt qcom,wcn7850-bt`；触觉 ×2 `awinic,aw86937 awinic,aw86927` |
  | iris 硬件解码 | `qcom_iris` 已加载；默认固件路径 `/lib/firmware/qcom/sm8750/vpu35_4v.mbn` 不存在（仅板级路径在位）⇒ 证明用了板级 `firmware-name`；h264/hevc `*_v4l2m2m` 各 **24 帧**，framemd5 与软解 **MATCH（mismatch=0）** |
  | WL2868C / 相机 | 驱动加载（`[camera] loaded wl2868c-regulator`）；`regulator_summary` 见 `wl2868c_vsys` + `camera_ldo1..5,7`；`[camera] done: 1 media, 17 video nodes`；s5kjns/gc08a8/gt9764 加载 |
  | 蓝牙 | `hci0: setting up wcn7850` → `QCA setup on UART is completed`；`hci0 UP RUNNING` |
  | 触觉 | 两路 `input: aw86927-haptics`（event2/3）；FF_RUMBLE `EVIOCSFF rc=0` + play 均成功 |
  | 稳定性 | 冷启 `fastboot boot` 运行 >379 s（uptime 379 s，boot_id `1e4afa31…`），`systemctl --failed` = 0 |
- **边界/教训**：`kexec-boot.sh` 暖启新核 3 次均能到用户态（journal 有完整启动），但约 ~140 s 后设备回旧核（热复位/panic；因 pstore_blk 无 dedicated panic_write 未留下 panic 文本，根因**未证实**；符合 PITFALLS「kexec 暖复位敏感、`fastboot boot` 零写盘首选」）。**上机判据以 `fastboot boot` 冷启为准**；本结论不适用于常驻（盘上 boot_b 未刷，复验后正常 reboot 回旧核 `g0c176e8fd5eb`，其 DT 无 iris `firmware-name`，基线对照成立）。
- **未做/留账**：未刷写 boot_b（如需常驻，按 `flash-b` 流程并备份 boot_b；r102 回滚件在 `device/out/kernel-r102/rollback/`）；`/lib/modules/g3ea99c8493cb` 已整目录预部署（1520 .ko + metadata）留在设备供下次复用。
