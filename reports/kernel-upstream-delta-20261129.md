# 最新上游内核源码增量调研（对齐我们的工作面）— 2026-11-29

## §0 一行结论

**需要我们行动的 ≈ 6 条**：① a8xx/Adreno 830 GPU 驱动 + sm8750 GPU/GMU/dispcc DTS 已全部进 mainline（大件，本机 GPU 线要与上游对表）；② `be5e7367bceb`（charger ICL，M12 上游件）**仍不在 mainline 7.4-rc4**，日常线继续用本地可写 ICL、等 7.5；③ Thinh 的 dwc3 gadget End Transfer 重构（7 枚）与 dwc3-qcom 多端口回调进树，我们在飞的 dwc3 v16 系列 rebase 前必须重验；④ battmgr 又进 3 枚修复（含 Joonhoe Kim 的 USB type 上报）——我们 A2 的 rebase 基线要从 7.3-rc7 换到 7.4-rc4（已验证 apply rc=0）；⑤ pstore 本窗 3 枚均不与 M11 冲突，M11 判「仍无」；⑥ ath12k QMI target-memory 3 枚修复值得跟（WCN7861 固件装载面）。**我方 8 条在飞补丁本窗被上游合入数 = 0**。

## §1 版本与范围

- 本地 `linux/`（torvalds/linux blob:none 部分克隆，remote `mainline` + `stable`）。
- 任务口径基点 = v7.3.6（stable），但该 tag 经 `stable` remote 补取后**祖先对象不完整**（`a2795d9c65bd` 读不出，`v7.3.6..v7.4-rc4` 会退化为全史遍历，已实测）。
- 修正口径：mainline 侧真实基点 = **v7.3 `c03c1a14507df`（Linux 7.3）**；v7.3.6 相对 v7.3 只有 stable 修复、不影响 mainline 判定。本报告全部范围断言均按：
  - **范围 = `v7.3..v7.4-rc4` = 7.4 合并窗口 + rc1–rc4，共 22 643 commit**；
  - 终点 = **v7.4-rc4 `b6a9fa34ce418`（Linux 7.4-rc4）**。
- 标签补取命令（已执行）：`git fetch --filter=blob:none --no-tags mainline 'refs/tags/v7.4-rc4:refs/tags/v7.4-rc4'`；`git fetch --filter=blob:none --no-tags stable 'refs/tags/v7.3.6:refs/tags/v7.3.6'`。
- 复跑命令见 §5。逐文件 blob 只用单文件 `git show <tag>:<path>`（已验证可控，未拉大量 blob）。

## §2 主题表

| 主题 | 关键 commit（sha + 一行 subject + 作者/树） | 与我们的关系 | 动作 |
|---|---|---|---|
| **sm8750 SoC DTS** | `ee35c132956f4` sm8750: Add GCC CX power domain（Abel Vesa）；`f695831a7af1f`/`9e39531ce39a9`/`c9cf34cb19f87`/`d5eee07a7818e` sm8750 GPU clock&IOMMU + GPU/GMU 节点 + mtp/qrd Enable Adreno 830（Konrad Dybcio/Jie Zhang）；`c4dc1775c7723` GPU cooling（Gaurav Kohli）；`eec036783b2e6` Fix PCIe WAKE# GPIO polarity | elden 板 v10 在飞；sm8750.dtsi 本窗新增 GPU 全套 + GCC CX pd —— 我们 elden 2/2 的 GPU 依赖面/合并顺序表述要更新 | **跟**；elden v11+ cover 引用新事实 |
| **sm8750 pinctrl/interconnect/clk** | 本窗 `sm8750` pinctrl/interconnect **零新增**（驱动 7.3 前已进）；`4423afe852dff` gcc-sm8750: common probe data、`ff2531978f12b` gcc-sm8750: Tie CX pd to controller、`2e2f4ac16a366` dispcc-sm8750: always-on probe handling（Abel Vesa） | 本地日常线 dispcc/gcc 改动要与这批重构对表 | 跟（rebase 时注意） |
| **drm/msm GPU (a8xx)** | `2c94d177a927a` a8xx: Add Adreno 830 GPU（Jie Zhang，= 我们这颗 A830！）；`d024361c631b3` split a7xx/a8xx device tables；`efbda69d92e6a` GMEM size of active slices；另 845/850/Mahua/X2-85 | 本机 GPU 若还靠本地 a830 补丁，上游已原生支持 ⇒ 逐段对表、能删则删 | **改我们的实现**（对表去重） |
| **drm/msm DPU/DP/DSI** | `3389406e6a032` dpu: Fix GAMMA LUT for sm8750 DPUs（Rob Clark，= M2-A1 撤稿原因，已在树）；`32d04280ddebb`/`6b93e8b453fa2`/`480ba24aa3403` dpu 编码器/带宽修正（Joonhoe Kim）；`ac12c30bc556c` 等 dp MST stream_id 系列（15 枚，Abhinav Kumar 等）；dsi 仅 2 枚小修（`ab91ba61871a8` VM leak、`8b7a90dbdfb1b` indent）—— **`dsi_7nm_phy_enable()` 无 PLL_SYSTEM_MUXES 改动** | M6（DSI-PHY v3）观察点不变；P3（gamma LUT 长度校验）未受影响；DP MST 大改暂不影响我们（无外接 DP 需求） | 跟；M6 观察点续盯 |
| **panel nt36536** | 驱动 `75a5dbd1f4f71`（Pengyu Luo，2026-07-09）**v7.3 前已进 mainline**，本窗零改动；另 NT36532 新驱动进树 | 我们的 165Hz/force-hz 钩子仍是纯本地；上游面板驱动基线已稳 | 忽略（本窗无增量） |
| **iris (vdec)** | Agatti 平台支持系列（`e53f8feb2e40e` Dmitry Baryshkov 等）+ AR50_Lite（`92b9674e47541` 等）+ `a9ff615278057` Gen2 fw autodetect（**随后被 `6f4eb91fa2764` revert**）+ 一批 fix（instance refcount `af5f7df6c8b33`、uc_region `f301102c17f22`、iova restrict `200473c198b20`）；`94d3305d990b0` iris Switch to generic PAS TZ APIs | sm8750 VPU v3.5 DTS 7.3 前已在（`c0d11ff904753`）；我们 dirty-16/iris API 适配要跟这批 PAS API 切换 | **跟**（本地 iris 补丁 rebase 风险中） |
| **ath12k (WCN7861)** | `f7f05c443361e`/`a1af8645cf2dc`/`4e286c780d758` QMI target memory：64 KB 对齐 + chunk 清理 + per-device max chunk（Baochen Qiang）；`c3bace8584ca7` multiPD shared firmware；RXDMA ring 按 memory profile 可配（`643f0bf936176`/`15f7603b69a83`）；`5949d1910f13c` Surface 跳过 rfkill | WCN7861 固件装载/QMI 内存面有实质变化，可能影响本机 wifi 稳定性；`qmi.h` API 无变更 | **跟**（下轮日常内核升级验证 wifi） |
| **remoteproc/ADSP** | `8eef721027127`/`586a2fadadb16`/`a6e0c839f9990` pas: TMD thermal cooling（Gaurav Kohli 等）；`2eb7702db31d4` per-PD proxy perf states（Hawi CDSP）；`9db31edf92dde` pas_stop error masking fix | 我们 ADSP v3（sm8750-adsp-nonsecure）在飞内容本窗**无冲突也无同类合入**；`qcom,non-secure-domain` 对 sm8750 仍缺 | 忽略（无冲突）；M1-U6 pas-dtbfw 仍未见同类件 |
| **fastrpc** | `9e47ad9c562e8` Audio PD reserved memory 全量分配（Jianping Li）；`9476a5c39937b` devm_of_reserved_mem_device_init（Mukesh Ojha）；`23d612cf3d3de` 降噪 | 与 sm8750 ADSP fastrpc 节点（7.3 前已进）配套；我们的 ADSP v3 系列若动 fastrpc DT 需对表 | 跟 |
| **power/supply（battmgr/smbx）** | `a49f86cd1333c` qcom_battmgr: report USB type from USB_ADAP_TYPE（**Joonhoe Kim**，= M12 ICL 同作者）；`87fd20da8ca8b` Notify charger supplies of online changes；`6c8098e04ee4d` report full batteries；smbx 6 枚健康位/浮压修复；**`be5e7367bceb`（ICL 可写）不在 rc4**（`git show v7.4-rc4:drivers/power/supply/qcom_battmgr.c` 无 `input_current_limit`） | A2（battmgr 上报）评审基线漂移；M12 上游件要等 7.5 合并窗口 | **改我们的实现**（A2 rebase 到 7.4-rc4）；**跟**（等 be5e7367bceb 进 mainline） |
| **dwc3** | Thinh Nguyen End Transfer/gadget 重构 7 枚（`61575534fb05d` Recover from End Transfer timeout、`1338410c21a57` Wait for End Transfer completion on ep disable、`af91c6322e633` Track a timed out End Transfer 等）；dwc3-qcom：`21188e8d6d759` glue callbacks for runtime suspend、`aeb0169217ebf` Remove extcon from glue、`784ad808ae864` shutdown handler、`be7b1c68cd3e4` 后被 `bb4f62bfaa3fe` revert；`snps,dwc3.yaml` 本窗仅 treewide 改动 | **我们在飞 dwc3 v16（two connectors sharing one HS data）**：绑定文件未被别人动、无同类「双连接器共享 HS」竞争系列 ⇒ 仍独占；但 gadget 侧 7 枚重构成 rebase 上下文风险 | **跟 + 重验**（rebase 后重跑 apply--check/编译/上机） |
| **typec/PD** | `89aaaa26f6985` fsa4480: Keep USB 2.0 switch on in DP-only modes（Joonhoe Kim）；ps883x/ucsi 一批 fix；`include/linux/usb/pd*` 无 API 变更 | elden 的 Type-C/DP 复用面（fsa4480 形态）值得下轮上机验证 | 跟（上机验证项） |
| **pstore/ramoops** | `1b30df8662ac8` reject zones too small for buffer header、`70fec428c8452` don't leave ERR_PTR in zone pointer、`7c756181175d5` publish big_oops_buf after max_compressed_size | 均不触碰「跳过与 initrd 重叠的 zone」逻辑 ⇒ M11 无冲突、也未被覆盖 | 忽略（M11 维持在飞） |
| **iio（qcom）** | `25d15b4192b9a` adc5-gen3: Reuse IIO device ID for ADC_TM aux（Loic Poulain）；iadc devm_spmi 迁移 2 枚 | 我们 ADSP/SSC 传感器面无大增量 | 忽略 |
| **sound/soc/qcom（audioreach/q6apm）** | q6apm 共享内存/unmap 修复族（`6977822f9daca`/`a51c5dd7f7fc7`/`43c69604271d8`/`4b832a2af523c`，Shawn Guo/Mark Brown）；`562b2cc2aa88e` audioreach mixer route 断连修正；`feb416ba626e9` S24_LE 32-bit container；`f3c7bee984aa0` q6afe clk vote response type fix | 本地 `0005-q6apm-gpr-downstream-client-ports`/`0009-q6apm-apm-cmd-header` 与这批修复**不同文件语义**（无同主题合入），但同文件改动多，rebase 需逐 hunk | 跟 |
| **固件名/linux-firmware 引用** | ath12k WCN7861 固件名/路径无变更；iris Gen2 autodetect 提出又被 revert（固件名决策回退）；a8xx GPU 固件名无变更；adsp/cdsp 名无变更 | 无需动设备侧固件布局 | 忽略 |
| **容器面（binder/dma-buf/heaps）** | `a3bbbd68bf2a4`/`5542d17a216df` binder: remove mmap_lock fallback / shrinker per-VMA lock（Dave Hansen）；rust_binder 修一批（Alice Ryhl）；dma-buf 新增 file I/O 基建（`0d3120db2cbe0`）；heaps 目录无变更；ashmem 无变更 | droidloom 走 binder 的进程/内存语义有两处行为变化（mmap_lock 回退删除）；dma-buf io_uring 化对图形栈中性 | 跟（droidloom 回归时关注） |
| **pmic_glink** | `c7c56b6ec077c` Fix device access from worker during suspend（Abel Vesa）；`0c79a829af36a` Avoid losing early rpmsg probe（Konrad Dybcio） | 直接影响 battmgr/altmode 在 suspend 期的行为，上机值得验充电唤醒 | 跟 |
| **elden / TB322FC 板级** | `lenovo,elden`/TB322FC 在 mainline **仍 0 命中**（v7.4-rc4 树 `arch/arm64/boot/dts/qcom/` 无对应文件） | M3-DTS v10 在飞判定维持 | 跟（观察 `qcom.yaml` 的 elden 计数） |

## §3 我方 8 条在飞补丁逐条裁定

| # | 我方补丁 | 裁定 | 依据（本窗内 mainline 事实） |
|---|---|---|---|
| 1 | **battmgr SDP（M2-A2，五 hunk）** | **仍无合入、无同类覆盖；基线漂移需 rebase** | `qcom_battmgr.c` 本窗 3 枚（USB type 上报/full/notify online）与我们五 hunk 零重叠（`input_current_limit` 在 rc4 该文件 0 命中）；12-09 静默到点后 rebase 到 7.4-rc4 重投 |
| 2 | **dpugamma（M2-P3 undersized gamma LUT + A1 撤稿件）** | **仍未合入、未被覆盖** | `dpu_crtc.c` 本窗无长度校验类 commit；`3389406e6a032`（GC LUT 修复）7.3 前已进且是我们 A1 撤稿的既知原因；P3 维持在飞 |
| 3 | **elden 板 DTS v10（M3-DTS）** | **仍无** | v7.4-rc4 无任何 `elden`/TB322FC 文件；但 sm8750.dtsi 本窗新增 GPU 节点/CX pd ⇒ v11+ 的依赖描述与合并顺序表述需引用新事实 |
| 4 | **dsi-phy v3 PLL_SYSTEM_MUXES（M6）** | **仍无合入** | 本窗 `drivers/gpu/drm/msm/dsi/` 仅 2 枚无关小修；`dsi_7nm_phy_enable()` 无新增该写；Dmitry R-b 已在手，观察点不变 |
| 5 | **dwc3 v16（two connectors sharing one HS data）** | **仍无合入、无竞争系列；但 gadget 基座被大改** | `snps,dwc3.yaml` 本窗零实质改动；Thinh 的 End Transfer 7 枚 + dwc3-qcom glue callbacks/extcon 删除进树 ⇒ rebase 后必须重跑门禁 + 上机回归 |
| 6 | **pstore initrd-overlap（M11）** | **仍无合入、无冲突** | 本窗 3 枚 pstore 均为 zone 大小/ERR_PTR/big_oops_buf 发布时机，不触碰我们改的逻辑；ping 已发，等到点 |
| 7 | **adsp v3（sm8750-adsp-nonsecure）/ M1-U6 pas-dtbfw** | **仍无合入、无同类件** | remoteproc 本窗 qcom 面只有 TMD cooling/Hawi proxy perf/stop 修复；`dtb_firmware` 成员仍在；sm8750 无 non-secure-domain 增补 |
| 8 | **charger-icl（M12，已结项）** | **上游件仍未进 mainline** | `be5e7367bceb` 在 sre 树/next，不在 v7.4-rc4（battmgr.c 无 `input_current_limit`）⇒ 日常线维持本地可写 ICL；等 7.5 合并窗口收件后再撤本地件 |

## §4 需要父代理决策的清单（≤10）

1. **a8xx/Adreno 830 已进 mainline** —— 本机 GPU 补丁是否启动「与上游逐段对表去重」专项？（判据：本地 a830 改动行数 vs `2c94d177a927a`）
2. **A2 battmgr rebase 时机** —— 12-09 到点后 rebase 到 7.4-rc4 重投，还是现在就 rebase？（上游基线已漂移，mainline apply rc=0 已由 11-29 备料验证）
3. **dwc3 v16 是否趁 gadget 重构窗口发 v17** —— Thinh 7 枚已进 rc1–rc4，等 7.4 正式版做基线更稳？（判据：rebase 冲突量实测）
4. **ath12k QMI 内存 3 枚是否进下轮日常内核升级验证单**（WCN7861 wifi 回归项）？
5. **`be5e7367bceb` 未进 mainline** —— 本地可写 ICL 继续保留到 7.5-rc1 确认收件，是否登记为观察行？
6. **pmic_glink suspend 修复（`c7c56b6ec077c`）是否加入上机验证清单**（充电/唤醒回归）？
7. **fsa4480 DP-only 修复是否加入 Type-C/DP 上机验证清单**？
8. **v7.3.6 stable tag 在本地 partial clone 中祖先不完整** —— 是否补 `git fetch stable v7.3.6 --deepen` 或长期改用 mainline tag 做基点？
9. **M2-A2/P3 双双 12-09 到点** —— 到点后是发第二封 ping 还是直接判废重做（现行规则二选一）？
10. **iris PAS API 切换（`94d3305d990b0`）** —— 本地 iris/dirty-16 适配是否安排一轮对表？

## §5 复跑命令

```sh
# 标签与端点
git -C linux log --oneline -1 v7.4-rc4   # b6a9fa34ce418 Linux 7.4-rc4
git -C linux log --oneline -1 v7.3       # c03c1a14507df Linux 7.3
git -C linux merge-base v7.3 v7.4-rc4    # = v7.3（v7.3 是 v7.4-rc4 祖先）

# 范围总量
git -C linux log --oneline v7.3..v7.4-rc4 | wc -l          # 22643

# 主题命中（数量断言）
for p in 'arch/arm64/boot/dts/qcom/sm8750*' drivers/gpu/drm/msm \
         drivers/media/platform/qcom/iris drivers/gpu/drm/panel \
         drivers/net/wireless/ath/ath12k drivers/remoteproc drivers/misc/fastrpc \
         drivers/power/supply drivers/usb/dwc3 drivers/usb/typec fs/pstore \
         sound/soc/qcom drivers/iio drivers/soc/qcom; do \
  echo "$p $(git -C linux log --oneline v7.3..v7.4-rc4 -- $p | wc -l)"; done

# elden 仍 0 命中（应无输出）
git -C linux log --oneline v7.3..v7.4-rc4 -- 'arch/arm64/boot/dts/qcom/' \
  | grep -Ei 'elden|tb322'
git -C linux ls-tree v7.4-rc4 --name-only arch/arm64/boot/dts/qcom/ | grep -i elden

# M12 上游件不在 mainline rc4（应输出 0）
git -C linux show v7.4-rc4:drivers/power/supply/qcom_battmgr.c \
  | grep -c 'input_current_limit'

# M6 观察点：dsi phy 无 PLL_SYSTEM_MUXES 新写（本窗 dsi 提交仅 2 枚小修）
git -C linux log --oneline v7.3..v7.4-rc4 -- drivers/gpu/drm/msm/dsi

# a830 GPU 已进
git -C linux log --oneline v7.3..v7.4-rc4 -- drivers/gpu/drm/msm \
  | grep -i 'Adreno 830'   # 2c94d177a927a
```

## §6 边界与方法声明

- 只读；唯一写入 = 本文件。未动 `TASKS/`、`scripts/`、`INDEX.md`、任何源码。
- 网络：标签经 mainline/stable remote 补齐成功；逐 commit 作者/日期取自本地 `git log --format`，未逐条走 lore 复核（本报告不含网络查不到的臆测 commit；§2 所有 sha 均本地可复跑验证）。
- `drivers/misc/fastrpc` 计数为目录级；`drivers/iio` 265 枚中 qcom 相关仅上表 3 枚（grep 过滤）。
