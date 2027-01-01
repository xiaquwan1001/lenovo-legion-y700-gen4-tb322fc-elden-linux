# kernel/ —— 内核补丁、配置与子系统（SSOT 规则）

## 路线与目录（2026-12-31）

[路线报告与验收依据](upstream/reports/elden-kernel-roadmap-20261231.md) · [日用验收原表](build/drafts/vk214-daily-acceptance.md) · [现行构建入口](build/scripts/build-kernel.sh) · [上游发信入口](upstream/README.md)

本轮增量（2027-01-01）：26 个目标叶均已填入原件、0 个仍占位（8 个 `.gitkeep` 已移除）。日用 [D03](daily-next/audio-haptics/README.md)、[D06](daily-next/media/README.md)、[D08](daily-next/suspend/README.md) 与 [boot](daily-next/boot/README.md)、[acceptance](daily-next/acceptance/README.md)、[usb-power](daily-next/usb-power/README.md)、[wireless](daily-next/wireless/README.md) 补齐入口，[日用直链回归](upstream/scripts/tests/test-daily-next-links.py)覆盖 11 篇正文。[生产 vk212 硬解](daily-next/media/reports/iris-vk212-20270101.md)两轮 H.264、HEVC 各 90/90 帧一致，不代签新核或双摄。保护线新增 [battmgr 限流重放](reliability-next/charge-limit/reports/icl-replay-decision-20261231.md)、[闪光灯关断重试与 NTC 在机核对](reliability-next/flash/reports/flash-stop-decision-20261231.md)、[GPU 冷却档在机核对](reliability-next/gpu-thermal/reports/gpu-bindings-20261231.md)、[USB、UFS 板级供电对照](reliability-next/board-power/reports/rails-decision-20270101.md)和 [SCMI 调频重试与带宽投票对照](reliability-next/cpu-opp/reports/scmi-decision-20270101.md)；主线对齐新增 [AW99706 四版本对照](mainline-next/display-input/reports/aw99706-probe-decision-20261231.md)；本批补齐 [watchdog APSS 归属](reliability-next/watchdog/reports/apss-decision-20270101.md)、[整树基线与 26 枚取舍](mainline-next/baseline/reports/repin-decision-20270101.md)、[板级节点/消费者矩阵](mainline-next/board/reports/board-nodes-decision-20270101.md)与 [WCN7861 四项拆分](mainline-next/wireless/reports/wcn7861-decision-20270101.md) 上游备料。不迁移冻结项，不改投递或日用准入。

**下表是迁移目的地，不是新的构建搜索路径。** [flash](reliability-next/flash/README.md) 已迁入 B18 备料和配套说明；26 个目标叶均已填入入口或原件，不再使用 `.gitkeep` 占位。日用补丁、脚本、台账和历史证据仍以原路径为准。`-next` 表示并行布局，不指 Linux 的 `linux-next` 树。下表左列链接到目标，右列是后续各轮需要检查的来源，不能整目录照搬。

| 目标 | 负责的问题 | 优先核对的现有来源 |
|---|---|---|
| **A · [daily-next](daily-next/) 日用稳定性** | 同一候选在板上能否使用、失败后能否恢复 | [构建与验收](build/)继续记录 RUN、身份和签收 |
| [boot](daily-next/boot/) · [acceptance](daily-next/acceptance/) | D00/D01 启动与回生产；D09/R00 性能和放行复核 | [启动记录](build/reports/)、[配置边界](MODULAR-BOUNDARY.md) |
| [display-input](daily-next/display-input/) · [audio-haptics](daily-next/audio-haptics/) | D02 内屏、GPU、触控；D03 音频与双马达 | [显示](display/)、[音频](audio/)、[触觉](haptics/) |
| [wireless](daily-next/wireless/) · [usb-power](daily-next/usb-power/) | D04 蓝牙启动、无线并发；D05 双口、充放电、DP | [无线](wifi-bt/)、[USB](usb/)、[电源](power/) |
| [media](daily-next/media/) · [platform](daily-next/platform/) · [suspend](daily-next/suspend/) | D06 双摄和解码；D07 传感器、存储、平台服务；D08 真挂起 | [相机](camera/)、[传感器](sensors/)、[存储](storage/)、[虚拟化](virtualization/)、[通用平台](general/) |
| **B · [reliability-next](reliability-next/) 保护与恢复** | 不换主线也要验证的失效路径 | 保留触发条件、故障注入、负例和恢复读回 |
| [flash](reliability-next/flash/) · [charge-limit](reliability-next/charge-limit/) · [pstore](reliability-next/pstore/) | 首批：关断、服务恢复重放、initrd 页重叠 | [灯控复核](upstream/reports/artifacts/vk216-p12-20261231/p2-f/README.md)、[电池](power/patches/)、[内核态草稿](general/drafts/)；取证通道仍归 [forensic](../forensic/) |
| [gpu-thermal](reliability-next/gpu-thermal/) · [board-power](reliability-next/board-power/) | 按 speedbin 验证散热绑定；父电源和消费者 | [温控](thermal/)、[板级描述](dts/)、[互连](interconnect/) |
| [watchdog](reliability-next/watchdog/) · [cpu-opp](reliability-next/cpu-opp/README.md) | APSS 归属和 CPU 带宽回退分开验证 | [启动对照](dts/drafts/elden-wdt-scmi-b3-20261231/)、[SoC 系列](sm8750/) |
| [iris-shutdown](reliability-next/iris-shutdown/) · [usb-recovery](reliability-next/usb-recovery/) | Iris 暖启退出；USB 停机、隔离失败和恢复 | [Iris 暖启](reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md)、[USB 故障实验](usb/reports/)、[UFS2 健康对照](reliability-next/usb-recovery/reports/h2-c1-ufs-healthy-20270101.md)、[ACM 断开与重绑](../forensic/reports/h2-c1-ufs-acm-20270101.md) |
| **C · [mainline-next](mainline-next/) 主线对齐** | 哪项能复用，撤什么，保留什么 | [上游投递](upstream/)仍独立于替换验收 |
| [baseline](mainline-next/baseline/) · [backports](mainline-next/backports/) · [board](mainline-next/board/) | 整树试迁、单项回移、板级节点与绑定分开 | [窗口重放](build/scripts/probe-vk216-window.py)、[对齐证据](upstream/reports/)、[板级系列](dts/drafts/) |
| [display-input](mainline-next/display-input/) · [audio](mainline-next/audio/) | 面板、触控、振动等价性；功放和 DSP 服务 | [NT36536](nt36536/)、[MDSS](m8-mdss/)、[AW86927](aw86927/)、[AW88461](aw88461/)、[Hexagon RPC](hexagonrpc/) |
| [media](mainline-next/media/) · [usb](mainline-next/usb/) · [wireless](mainline-next/wireless/) | 镜头、CAMSS、Iris 解码；双口仲裁；WCN7861 分层替换 | [CAMSS](camss/)、[相机](camera/patches/)、[DWC3](dwc3/)、[无线系列](wifi-bt/drafts/) |

**一件只存一处。** 例如 USB 日用插拔记录归 A，失败隔离对照归 B，替换 mux 的差异归 C。跨线直接链接同一原件，不按进度在三棵树间搬运补丁。获准填充后才在主题下按需建 `reports/`、`patches/`、`drafts/` 等，首件入库时移除该叶的 `.gitkeep`。

### 迁移顺序

1. **盘点依赖。** 按文件列旧路径、唯一目标、读写方、内容摘要和回滚路径。区分固定文件名、相对目录层级、通配扫描和冻结清单；[重放脚本](build/scripts/probe-vk216-window.py#L12)按原路径与 SHA 取件，不能批量改名或重写历史 RUN。
2. **先试一个主题。** 优先选无运行依赖的报告。移动与更新直接引用同一提交，验证附件、链接、复现脚本、工作区外调用；有未迁消费者就保留原件原位，不建副本或兼容软链。通过后 A/B/C 才按互不重叠的文件清单分批扩展。
3. **最后处理路径消费者。** [init 挂钩查找](../distro/scripts/check-init.sh#L105)、[草稿发现](upstream/scripts/upstream-blob-drift.sh#L73)、[发信日志发现](upstream/scripts/send/rate.py#L295)已随 `0dc5999e13` 合入 main，2027-01-01 [切换复核](upstream/reports/kernel-layout-consumer-switch-20270101.md)确认 0 笔待合入、勿重复拣选；approve 路径与历史冻结台账仍单独验收，未在新目录写运行输入，保留 `-next` 后缀。

[构建工具与版本账](build/)、[发信工具与回执](upstream/)、[树指针](general/patches/current-tree)、本地缓存和源码软链不参加本轮迁移。历史快照、引用源码和带哈希的验收原件不因分类变化重排。

2026-12-31 布局迁移阶段收尾：从 `c24fd58d7a` 到 `0dd4d87bc7` 共迁移 27 篇一级报告到目标叶（另有 2 篇叶内新增报告、9 篇叶 README，B18 6 件备料与 pstore 5 件草稿/8 件证据随迁），14 个目标叶已有原件，12 个仍只有 `.gitkeep` 占位，剩余 60 篇一级报告（59 篇 c24 基线 + 基线后新增 vk218）保留原位冻结。第二、三、四批范围与冻结反例见[布局迁移第二批](upstream/reports/kernel-layout-wave2-20261231.md)、[第三批](upstream/reports/kernel-layout-wave3-20261231.md)、[第四批](upstream/reports/kernel-layout-wave4-20261231.md)，逐项数字核对、未迁边界、验证与回滚入口见[迁移阶段收尾盘点](upstream/reports/kernel-layout-closeout-20261231.md)。2027-01-01 复核：草稿、发信日志和 init 挂钩的发现候选已在 main（`main` 相对审查分支 56/0、`git cherry` 空），逐路径差异、边界审核及未证实项见[消费者发现候选](upstream/reports/kernel-layout-consumers-20261231.md)、[边界复核](upstream/reports/kernel-layout-consumer-audit-20261231.md)与[切换复核](upstream/reports/kernel-layout-consumer-switch-20270101.md)；旧路径原件和历史台账不重写，并用[离线夹具](upstream/scripts/tests/test-kernel-layout.py)（9 项）保留正反例。

活动文档旧路径字面量清理的逐文件分类与冻结边界见[旧路径清理报告](upstream/reports/kernel-layout-reference-cleanup-20261231.md)。

## 现行布局

> **2026-12-21 分仓布局**：补丁按子系统分散在 `kernel/<子系统>/patches/`（`audio/` `display/` `dts/` `wifi-bt/`
> `camera/` `usb/` `power/` `thermal/` `haptics/` `sensors/` `storage/` `interconnect/` `virtualization/` `general/`；UEFI/引导链已独立为顶层 `uefi/`）；
> 上游系列草稿/备料在 `kernel/<子系统>/drafts/` 与 `kernel/upstream/`；内核配置/构建脚本与配置快照在 `kernel/build/`
> （`kernel/build/scripts/`、`kernel/build/patches/`）。
> 本文档沿用原 `patches/` README 口径；下文旧路径按上面对应新位置理解。
>
> **2026-12-26 主题内细分（跨子系统系列收拢）**：同一上游系列横跨多个子系统时，补丁/草稿统一收进 `kernel/<系列>/<子系统>/{patches,drafts}/`（保留原版本目录名，不做拍扁）：
> `kernel/aw86927/`（haptics/power/dts）、`kernel/aw88461/`（audio/dts）、[B18 闪光灯](reliability-next/flash/README.md)（camera/dts/thermal，12-31 迁入）、
> `kernel/camss/`（camera/dts）、`kernel/dwc3/`（usb/dts）、`kernel/hexagonrpc/`（sensors/dts）、
> `kernel/nt36536/`（display/dts）、`kernel/m8-mdss/`（display/dts）、`kernel/sm8750/`（audio/dts/sensors/interconnect/power/general）。
> 子系统目录保留 `reports/` `scripts/` `pitfalls/` `reference/` `archive/` 与 `patches/{kernel-history,local,replay-*,...}`；
> `kernel/build/`、`kernel/upstream/` 为共享锚点未动；`reference/` 与 `patches/kernel-history/` 上游形状未动。
> 本次未删除版本序列内重复哈希文件（同系列各版本快照/reference 快照按上游形状保留）。
>
> 迭代流程本身不在这里写，见 `kernel/build/scripts/build-kernel.sh`、`device/scripts/iterate.sh`、`device/scripts/mod-loop.sh`
> 的头部注释与设备上机手册（`git ls-files 'device/docs/RUNBOOK-BRINGUP/*'`）。

## 0. 内核树指针

[日常线内核树指针](general/patches/current-tree)只有一行有效内容，按仓库根解析，不从上面的路线目录推断。
[env-build.sh](../device/scripts/env-build.sh#L47) 的 `KDIR` 默认值从它读；`device/scripts/iterate.sh` / `device/scripts/mod-loop.sh` / `kernel/build/scripts/build-kernel.sh` /
`kernel/build/scripts/apply-kernel-fragment.sh` 全部经它取树。**裸跑脚本编错树是历史事故**（PITFALLS #162 同类），
换树只改这一行，临时覆盖用 `KDIR=`。

## 1. 补丁从哪来、放哪

改动**只在树里做**，然后导出成补丁入库，不给「工作只在树里」留欠账：

```bash
# 在目标树里（build/daily 或一次性验证树）提交后导出
git -C build/daily format-patch -o ../../kernel/<子系统>/drafts/<系列名>/ <base>..HEAD
```

- 一个逻辑改动一个提交；`From`/`SoB` 与投递版一致（`git format-patch` 生成，不手写）。
- 投递过的系列进 `kernel/<子系统>/drafts/<系列名>/`（总则复核 `git log -3 -- kernel/upstream/README.md`），同目录 `README` 记：投递日期、Message-ID/URL、
  reviewer 意见、v2/v3 变更、是否 superseded。**状态以各主题 `reports/upstream-status-*` 为准**。
- 候选/未实施补丁（`candidate-*.patch`、`draft-*.patch`）**保留备查**，文档里明确写「保留备查，不实施」。

## 2. 目录索引

| 目录 | 装什么 | 权威文件 |
|---|---|---|
| `kernel/upstream/` + `<子系统>/drafts/` | 向上游投递过的系列备料 + 状态 | 各系列 `README`；各主题 `reports/upstream-status-*` |
| `<子系统>/patches/kernel-history/`、`kernel/build/patches/kernel-history/` | 内核历史增量补丁集（浅克隆仓的权威文本记录） | `git log -3 -- device/docs/RESOURCES/README.md` |
| `local/`、`dt/`、`extmod/` | 本地驱动/DT/外部模块改动 | 各目录 README（无则看补丁头） |
| `distro/mobian/`（在顶层 `distro/`） | Mobian 下游内核打包（debian 脚手架/quilt 系列）与配方/CI 备料 | `distro/README.md` |
| 各特性目录（`aw86927-*`、`m4-camss-*`、`gunyah/`、`phoc-*`、`waydroid-camera-*` …） | 一次性系列的备料与产物说明 | 目录内 `README` |
| `kernel/build/patches/config-history-20261113/` | 历史 `.config` 快照归档（tar.zst + 逐件 sha） | 该目录 `README` |
| `kernel/MODULAR-BOUNDARY.md` | 哪些驱动能 `=m`、哪些必须 `=y`、判据 | `git log -3 -- kernel/MODULAR-BOUNDARY.md` |

## 3. 内核配置：fragment 是源，快照是记录

- **不要手改 `.config`**。新增/调整符号写进 `kernel/build/patches/fragment-*.config`，每条附一行理由。
- 合并与解析：`FRAG="kernel/build/patches/fragment-a.config kernel/build/patches/fragment-b.config" SNAP=kernel/build/patches/config-<名> bash kernel/build/scripts/apply-kernel-fragment.sh`
  - 脚本会备份当前 `.config` 到 `kernel/build/patches/config-before-fragment-<时间>.bak`（**不入库**，整理轮删盘）；
  - 在**副本**上跑 `make olddefconfig` 解析依赖，并把 `ARCH_QCOM` 等锚点回钉；
  - 逐条核对片段里每个符号的最终取值（被 `bool`/依赖拉回会点名）；
  - 导出新快照。
- **门禁**：`bash kernel/build/scripts/check-modular-config.sh`（锚点不回退 + `olddefconfig` 两遍幂等 + tristate 自洽），
  已接进构建前检查（`kernel/build/scripts/kbuild-sanity.sh`）。`kernel/build/scripts/build-kernel.sh` 另查 `ARCH_QCOM` 与 `System.map` 关键符号。
- **ABI 参考**：`kernel/build/scripts/check-abi-config.sh` 取最新 `config-daily-*`；没有时才退回 `config-vk127-working-*`。
  改了直接影响 ABI 的符号（suspend/KVM 等）必须**整套重编模块树**，不能复用同名 UTS 的旧模块。

### config 快照的留/走

- **留在 `kernel/build/patches/` 平铺**：现役 SSOT（`config-daily-c1/c2/c3`）、脚本硬编码件
  （`config-vk40-bringup`、`config-vk127-working-*`、`config-vk163-modular-v2-*`、`config-m3v2-suspend-*`）。
- **进归档包**：被取代的历史快照，攒到整理轮打进 `config-history-<date>.tar.zst`，
  附逐件 `SHA256SUMS` 与索引 `git log -3 -- kernel/build/patches/config-history-20261113/README.md`（清单与取回命令）。
- 同一内容不另存第二份：先 `sha256sum` 比对（历史上出现过 3 件逐字节相同的模块化快照）。

## 4. 硬约束

- `boot.img` ≤ **96 MiB**（`boot_a` = 0x6000000）。
- 内核一律用 `kernel/build/scripts/build-kernel.sh`（`ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-`）；裸 `make` 会按宿主 x86 重写 `.config`。
- 作者自定义资产（如 `awinic/y700-gen4-speakers.bin`）不要等上游：直接改我们的 DTS/驱动或自造 profile。
