# Waydroid 冷备仓 × 本轮路线衔接核对（2026-12-20）

> 性质：**主机侧只读核对 + 文档**。未触碰设备（零 ssh/adb/fastboot）、未刷写、未外发、未 push。
> 范围：仅本仓（armlinux-waydroid，HEAD `14a9661`，main，工作区干净）+ 只读参考仓外 `progress-consolidated-20261220.md`。
> 本轮路线（任务给定）：路线 2 = droidloom 重部署（当前 `droidloomd` inactive、无 `/var/lib/droidloom/package.json`）；
> 路线 3 = GPU Mesa 26.3.2 / Adreno 830 + iris 硬件解码 `/dev/video17` + 音频 + 传感器。
> 冷备现状前提：当前设备未初始化 Waydroid（任务给定），G2 主路线已切 droidloom（README 定位）。

---

## §0 结论（先看）

1. **资产齐全但「可运行性」依赖已不存在的设备侧/主机侧条件**：本仓 111 个跟踪文件（25 scripts / 19 报告 + 2 diff / 37 patches / 20 buildtree 留档 / 1 rootfs 脚本 / 2 tools）。**Mesa 链路依赖 `/mnt/Samsung/waydroid-build`（本机已不存在）**；camera 链路依赖 `dl-cam/` 与设备 `vendor.img`；audio 测试依赖 AOSP `android.jar/d8.jar`。⇒ 目前是**只读留档态**，不是即跑态。
2. **与路线 2/3 的复用点集中在「知识/契约」而非「代码」**：Mesa 的 Adreno 830 chip-id 校验法、camera 四层 ABI 缺陷定位、sensors 的「SSC 数据源 + 内核 IIO 恒空」事实、音频「system_heap 非 cma_heap」是跨路线可读的**结论资产**；但 Waydroid 的 vendor Mesa、audio 四层补丁、HIDL sensors HAL、camera provider 都绑定 LXC/Waydroid 镜像，**在 droidloom 下不适用**（与 2026-10-26 接口裁决一致）。
3. **冲突点集中在设备/内核共享面**：`/dev/video*` 节点编号（相机 loopback 历史用 `video100` vs iris decoder `/dev/video17`）、Mesa 版本双轨（Waydroid 镜像 26.1.8 基线 vs 路线 3 的 26.3.2）、传感器数据源互斥（UDP relay vs 宿主 IIO/传感器服务）、主机音频栈（容器 ALSA pulse → PipeWire 四层修补 vs droidloom 宿主 buffered playback/APEX）。只要 Waydroid 保持「未初始化」，这些冲突**不会被触发**。
4. **明确结论：本条线本轮及后续**默认保持冷备，不建议继续投入**（不排期、不重建树、不做前瞻抽象）。仅在给定**触发条件**（§3）出现并经用户批准后，才按最小范围（先只读审计）重入。

---

## §1 冷备现状与资产/脚本可用性

### 1.1 仓库规模与定位（主机只读实测）

| 项 | 读数 | 来源 |
|---|---|---|
| 当前分支 / HEAD | `main` / `14a9661`（`docs: 更新 README 远端状态与 TRAJECTORY 指引`） | `git branch --show-current`、`git log -1` |
| 跟踪文件 | **111**（`.gitignore`/LICENSE/README/MIGRATION/TRAJECTORY/tools×2 + scripts 25 + patches 19 + patches-userland 18 + reports 21 + reference 20 + rootfs 1） | `git ls-files` 计数 |
| 报告数 | 19 篇 `.md` + `reports/artifacts/userland-drift-20261121` 2 份 diff | `git ls-files 'reports/*.md'`、`ls reports/artifacts/...` |
| 红线基线 | `python3 tools/redline-check.py`：**36 files / 185 hits ≤ frozen baseline（36 allowlisted paths）**，**rc=0**（写作前实测） | 命令输出（见 §5） |
| 远端 | `origin` = `git@git.ustc.edu.cn:xqh/armlinux-waydroid.git`，main 已首推（README）；本轮未 fetch/未 push | README.md |
| 定位 | 通用 ARM Linux 上游跟进仓（**冷备**）；G2 主路线已切 droidloom，本仓不阻塞主线 | README.md §边界/§红线；TRAJECTORY.md §3.6、§4 |

### 1.2 资产清单与可用性判定（只读，未执行任何设备脚本）

| 资产组 | 路径 | 现态可用性 | 判定 |
|---|---|---|---|
| 容器 Mesa 构建/抽取/部署 | `scripts/mesa-build.sh`、`extract-mesa-libs.sh`、`mesa-deploy.sh`、`waydroid-mesa-swap.sh` | 依赖 AOSP 树 `/mnt/Samsung/waydroid-build` + `ccache` + 外置盘；**本机 `/mnt` 下无此目录**；`deploy`/`swap` 默认 `ssh root@192.168.7.1` 且在设备上写 `/root/wd`、改 LXC `config_nodes` | **不可即跑**（缺树；且是设备写脚本）。`extract` 内含 Adreno 830 chip-id（`0xffff44050000`）校验，属可复用知识 |
| 容器控制/网络/代理 | `scripts/wd.sh`、`wd-ctl.sh`、`wd-c1-*.dev.sh`、`wd-net-baseline.dev.sh`、`waydroid-proxy-setup.sh`、`waydroid-headless-start.sh`、`waydroid-cmdline-fix.sh` | 全部默认 ssh 设备或设备端 root 执行；`waydroid-proxy-setup.sh` 含历史 workaround（内核缺策略路由时期），且需 `PROXY_HOST` | **设备写/旧口径**，冷备不跑；C1 结论已由内核配置治本（`reports/c1-noworkaround-20261013.md`） |
| 传感器（HAL 源） | `patches-userland/waydroid-sensord-udp/`（`Makefile`、`Sensors.*`、`SensorFW.*`、`service.cpp`、`ssc-udp-relay.py` + `.openrc`） | 源码在仓、可主机编译（需 `libgbinder-dev`/`glib-2.0`/`libglibutil`）；运行依赖 Waydroid hwbinder HIDL 1.0 与 `ssccli`（libssc）+ hexagonrpcd | **可编译、不可用**（消费者不存在）。仓内**缺** `scripts/build-sensord.sh`、`scripts/deploy-sensord-*.sh`（原在源仓） |
| 触觉（AIDL HAL 源） | `patches-userland/waydroid-haptics-aidl/`（`Vibrator*`、`VibratorManager*`、`main.cpp`、`Android.bp`、vintf xml、rc） | 需放回 AOSP 树 `hardware/waydroid/vibrator-aidl` 用 `mmm` 编；**缺宿主桥 daemon 源码**（`scripts/…hapticd.c` 不在本仓）与 `waydroid-haptics-*` 部署脚本所需设备面 | **可读、不可即编**（缺树）；设备二进制在源仓/设备侧 |
| 容器相机 | `patches/waydroid-camera-64bit-20261018/`、`...-20261019/`、`scripts/waydroid-camera-bake.sh`、`waydroid-cam-restart.sh` | `bake` 需 `dl-cam/vendor-orig.img`（本机不存在 `dl-cam/`）+ 设备 ssh；`cam-restart` 需设备 ssh；loopback 生产者脚本与 `v4l2loopback.ko` 部署脚本在源仓（本仓缺） | **不可即跑**；补丁自身是四层 ABI 缺陷的修复留档 |
| 音频验证 | `scripts/wd-audio-test/`（`TestAudio/TestRecord/TestCodec/ListCodecs.java` + `build.sh`） | `build.sh` 需 AOSP 树 `prebuilts/sdk/.../android.jar` 与 `d8.jar`；产物落设备 `waydroid data/local/tmp` | **不可即跑**（缺树/缺容器）；仅保留「容器内 AudioTrack/Record/Codec 冒烟」方法 |
| Debian 根搬移 | `rootfs/debian/import-waydroid.sh` | 设备端执行（ssh），挂旧 Alpine 根只读、拷 `system.img/vendor.img`/配置/静态二进制（**二进制不在本仓**，T14 债务）、改 `config_nodes`；含设备专用根标签与路径 | **设备写脚本**，冷备只读保留；且当前根为 Debian forky/sid 新根，无旧根可搬 |
| AOSP 构建树留档 | `reference/waydroid-buildtree/`（20 文件：`local_manifests`、`repo-manifest.xml`、构建/续传/守护脚本、日志） | 记录原 `/mnt/Samsung/waydroid-build`（530 G，已清盘/本机无盘）；`device/hardware` 两仓本地提交已推 USTC（留档 INDEX） | **留档可用**（复建参考）；索引里提到的 `patches/waydroid-buildtree-local-*.patch` 与源仓报告未随白名单迁入（见下） |
| OTA/镜像 | `scripts/waydroid-ota-serve.sh`、`scripts/gapps-mirror-setup.sh` | 依赖 `waydroid-ota/` 与 `~/下载/lineage-20.0-…zip`（README 明确二进制留源仓/云盘；本机不存在） | **不可即跑**（资产不在本仓） |
| 报告证据 | `reports/*.md`（19 篇：C1/C3/C4/C5/C10/相机/provider/droidloom 接口/代理/传感器 next/net 基线）+ 2 份用户态漂移 diff | 纯文本，可读可引 | **可用**（冷备主要价值之一） |

### 1.3 仓内引用但缺失的资产（read-only 清单，避免误以为可跑）

- 脚本：`scripts/build-sensord.sh`、`scripts/deploy-sensors-hal.sh`、`scripts/cam-loopback.sh`、`scripts/deploy-v4l2loopback.sh`、`scripts/lib-ssh.sh`、`scripts/device-lock.sh`、宿主桥 daemon 源码（`scripts/…hapticd.c`）。
- 补丁/留档：`patches/waydroid-buildtree-local-20261016.patch`（`reference/waydroid-buildtree/INDEX.md` 引用，未在白名单/本仓）。
- 报告：`reports/container-audio-20261011.md`（迁移白名单只含 `reports/c6-*` 等，未含此名）、`reports/scripts-hardening-4-20261123.md`（`waydroid-headless-start.sh` 头注引用）。
- 目录：`/mnt/Samsung/waydroid-build`（本机不存在）、`waydroid-ota/`、`external/`（含 `mesa-out`）、`dl-cam/`。

> 影响：本仓可独立提供**源码/补丁/方法与结论**，但无法「一键复现」Waydroid 运行态；任何复跑都要先满足 §3 触发条件并接受重建成本。

---

## §2 与路线 2/3 的复用点 / 冲突点

> 路线 2 = droidloom 重部署；路线 3 = GPU Mesa 26.3.2 / Adreno 830、iris 硬件解码 `/dev/video17`、音频、传感器。
> 依据：本仓 `reports/waydroid-droidloom-userland-interface-20261026.md`（接口/X 表/A 表）、`reports/c4-*`、`reports/c5-*`、`reports/c3-*`、`reports/c1-*` 与仓外只读总览 `progress-consolidated-20261220.md`。

### 2.1 逐面矩阵

| 面 | 本仓现状（Waydroid 冷备） | 路线 2/3 要求（现态） | 复用点 | 冲突点 / 结论 |
|---|---|---|---|---|
| **Mesa / GPU** | 容器内 vendor Mesa：`mesa-build.sh` 从 AOSP 树构建 `libgallium_dri`/`libEGL_mesa`/`libgbm_mesa`/`vulkan.freedreno` 等（目标 Mesa ≥26.1，含 freedreno DRM Adreno 830 chip-id `0xffff44050000` 校验）；`waydroid-mesa-swap.sh` 以 bind-mount 覆盖容器 `/vendor/lib64` 并清旧 8 字节 chip-id 补丁 | 路线 3：宿主 GPU Mesa **26.3.2** + Adreno 830（freedreno DRM） | **复用**：① Adreno 830 走 freedreno DRM 的版本判据（≥26.1）与 chip-id 校验法；② `extract-mesa-libs.sh` 的库清单/校验结构可作路线 3 的「宿主库装载清单」参照；③ 「Mesa 用 DRM 路径而非 KGSL」与 droidloom `graphics_backend=drm` 一致 | **冲突**：① 双轨版本（容器 26.1.8 留档 vs 宿主 26.3.2）——冷备不动则无冲突，若复活必须**整体重定基到 26.3.2**，不能把旧 vendor 库混入宿主/新 cell；② 构建树已不存在，重编成本高；③ 两份 Mesa 不可同时进同一 GPU 栈（宿主导出 vs 容器内合成） |
| **音频** | 容器 `AudioTrack→HAL→ALSA pulse→宿主 PipeWire`，历史需 4 层修补：去 `media.omx`、`debug.stagefright.ccodec=4`、C2 codec XML、`/dev/dma_heap`；宿主 `/etc/modules` 需 `system_heap`（不要 `cma_heap`）；`scripts/wd-audio-test/` 为容器内冒烟工具 | 路线 3 音频在宿主侧（PipeWire/ALSA）推进或 droidloom 宿主 buffered playback + APEX audio service | **复用**：① 宿主内核 `system_heap`（非 `cma_heap`）与 `/dev/dma_heap` 一条跨路线共享；② 冒烟方法（AudioTrack/AudioRecord/Codec 列表）与「4 层根因」结论作为排障模板 | **冲突/结论**：4 层补丁**全部是 Waydroid 镜像内部缺陷的修补**（接口报告 X7/A5），droidloom 下天然不存在，**不可复用**；同机同时改 PipeWire/ALSA 会互相干扰，冷备保持不碰；音频资产属「不迁移」类 |
| **传感器** | 路线 C：宿主 gbinder HIDL `android.hardware.sensors@1.0`（`waydroid-sensord-udp`）+ `ssc-udp-relay.py`（`ssccli` → UDP 127.0.0.1:52012）；关键事实：内核 `/sys/bus/iio` 恒空，数据源走 SSC/libssc，上游 sensorfw 无 SSC adaptor | 路线 3 传感器：现态设备三个传感器服务均 inactive（安全态）；droidloom 不走 HIDL HAL，应走宿主 IIO/传感器服务或自有路径 | **复用**：① 「IIO 恒空 ⇒ 数据源必须来自 SSC/libssc」的结论；② `ssc-udp-relay.py` 的多流监督重连/协议解析可作**数据源脚本参考**；③ 「一个消费者只能有一个 daemon（`SO_REUSEADDR` 分流坑）」的排障经验 | **冲突/结论**：① UDP 传输 + HIDL 注册层在 droidloom 下**是死路**（接口报告 A2/X4）；② 若两条线同时起，会争用 SSC/`ssccli` 与传感器服务，故冷备不动；③ 若路线 3 恢复传感器，应走宿主 IIO/新路径，本仓的 HAL 代码不改写成前瞻抽象（按 2026-10-26 裁决「暂不排期」） |
| **相机** | C5：64-bit external camera provider 补丁（四层：`IBinder` 虚函数位、冲突导出符号、hidl manager、`dev_t` 尺寸）+ 烘入 `vendor.img` + U7：`v4l2loopback` `/dev/video100` + MJPEG/YUY2 + HAL gralloc YV12 布局修；尚余 `surfaceflinger` `SkImage` SIGABRT 未收 | 路线 3/相邻线：宿主 libcamera/相机探针（`patches/libcamera-*` 按 README 归另一仓）；iris decoder 是 `/dev/video17` | **复用**：① 容器相机四层 ABI 缺陷报告（`reports/waydroid-camera-provider-*.md`、`reports/c5-*`）是**知识资产**；② 「LXC/config_nodes 漏 bind ⇒ 功能静默消失」的检查法（`/dev/video100` 0 字节文件坑）；③ V4L2 输入接口形态 | **冲突/结论**：① provider 补丁与 `vendor.img` 烧录是 Waydroid 专属，droidloom 走 AOSP 原生 camera HAL（接口报告 A4），**不可直接复用**；② `/dev/video*` 编号共享：历史 loopback 固定 `video100` 是**为避让真实节点**（含 iris `/dev/video17`），冷备保持不动即无冲突；重入时须先核 `/dev/video*` 占用；③ `patches/libcamera-*` 不在本仓边界（README），不改 |
| **硬件解码（iris `/dev/video17`）** | 本仓**无解码实现**；仅历史 AOSP 构建树内的 C2 codec XML / 去 OMX 补丁（属 `device/hardware` 两仓，未随白名单迁入；现仅存 buildtree 留档文字与 `reference/` 记录） | 路线 3：iris decoder `/dev/video17`（宿主 V4L2 硬解） | **复用**：无直接代码复用；仅「容器 C2/OMX 是软件编解码栈，与宿主 V4L2 硬解（iris）是两条路」的边界认识可引 | **冲突/结论**：① Waydroid A13 容器内的 media codec 走软件 C2/Codec2 XML，**不会使用 `/dev/video17`**；不应把 iris 硬解与 Waydroid 软解混为一条线；② 若容器复用需再引 V4L2 硬解，属新工作且超出本仓；③ `video17` 与相机 loopback 的节点号规划须共存，但冷备不初始化即无占用 |
| **容器/网络/身份（路线 2 主面）** | C1：内核 `IP_ADVANCED_ROUTER`/`IP_MULTIPLE_TABLES`/`IPV6_MULTIPLE_TABLES` 治本（已合内核配置，是**两路线共用内核能力**）；C3：Play Integrity 三档全红（`deviceRecognitionVerdict=[]`）、Widevine 本机不存在 | droidloom 重部署：需私有 binderfs、network namespace、宿主合成器 `linux-drm-syncobj`（Phosh 不满足）、aarch64 自构建未验证 | **复用**：① 内核 binder/binderfs 与策略路由配置**两路线共用**；② C3 结论对 PI/Widevine 是**负面且可复用**（属性投影必要不充分）；③ droidloom 接口报告 X5 的属性投影思路与 C3 一致 | **冲突**：① droidloom 不满足 Phosh 合成器前置，属桌面栈选型（非本仓）；② 本仓 `waydroid-ipv6`/桥/LXC 脚本在 droidloom 无对应物；③ 不把 Waydroid 的 netd/桥资产迁去 droidloom |

### 2.2 一句话摘要

- **可跨路线复用的只有「结论/校验/方法」4 类**：Mesa 26.1+ DRM chip-id 判据、SSC/IIO 事实与 relay 源脚本思路、相机 ABI 四层与 V4L2 节点避让法、`system_heap`/dma_heap 与 PI 结论。
- **不可复用的是全部运行时代码**：vendor Mesa 构建/swap、audio 四层补丁、sensors HIDL、camera provider 烘镜像、LXC 配置/网络脚本——它们全部绑 Waydroid/LXC/vendor.img。

---

## §3 是否建议本条线继续投入

### 3.1 结论

**不建议继续投入；默认保持冷备（只读留档，零设备写、零树重建、零前瞻抽象）。**

依据：
1. 与 2026-10-26 既有裁决一致（`reports/waydroid-droidloom-userland-interface-20261026.md` §0-4）：droidloom 已是 G2 主路线，本仓 README 定位冷备「不阻塞主线」；仓外只读总览也把「Waydroid 冷备不动」写入路线表。
2. 本仓资产当前**不可即跑**（§1.2/§1.3）：AOSP 树不存在、镜像/OTA/`dl-cam` 不在仓、多个部署脚本留源仓；复跑成本远高于收益。
3. 路线 2/3 的活跃面（droidloom、Mesa 26.3.2、iris、宿主音频/传感器）与本仓运行时无正向复用（§2），投入不会直接推进主线。
4. 冲突面都源于设备共享资源；保持 Waydroid 未初始化，冲突不触发，是对主线最干净的状态。

### 3.2 触发条件（满足任一且**经用户明确批准**后才重入；否则不启动）

| # | 触发条件 | 重入时的最小范围（仍先只读） |
|---|---|---|
| T1 | droidloom 重部署被**确定性阻塞**，且 G2 需要 Android 容器兜底（如 aarch64 自构建失败、Adreno 830 下 droidloom 实测失败、或宿主合成器前置 `linux-drm-syncobj` 不获批准） | 先做主机侧只读可行性审计（不建树、不写设备）；确认后再谈镜像/树 |
| T2 | 用户明确要求 Waydroid 独有的功能验证（容器相机 external provider、AIDL vibrator 强度档、HIDL sensor 列表）且主线无替代 | 单功能验证窗口；先核 `/dev/video*`（避让 `video17`）、传感器源互斥、音频栈不并行改 |
| T3 | 已具备设备写窗口 + Waydroid 重新初始化批准 + 重建 AOSP 树（或仅注入既有镜像的免构建路径），且 Mesa 基线一次性对齐到 **≥26.3.2 同代** | 按 C1→C4/C6→C5/C10 回归清单；每步可回退（bind-mount/镜像回滚） |
| T4 | 需清理/迁移本仓资产（例如合并到新仓、或退役） | 仅文档/只读审计，不改代码行为 |

> 若出现 T1 但用户未批准：保持冷备，仅把状态更新到报告，不擅自开树/上机。

---

## §4 本轮明确不做事项

1. **不碰设备**：零 `ssh`/`adb`/`fastboot`、不初始化/启动 Waydroid、不写根/分区、不启停传感器或 droidloom 服务、不做传感器取证窗。
2. **不重建环境**：不 `repo init/sync` AOSP 树、不编译 Mesa/vendor/相机 provider/vibrator/sensord、不下载 OTA/镜像。
3. **不改代码与脚本**：本轮只新增本报告；不改 `scripts/`、`patches*/`、`rootfs/`、`reference/`，不改 `README.md`/`TRAJECTORY.md`，不收紧/重生成 `tools/redline-allowlist.tsv`。
4. **不做移植/前瞻抽象**：不把 Waydroid vendor Mesa、audio 四层修补、sensors HIDL、camera provider 移入或适配到 droidloom；不实现 A1/A2/A3 抽象（不排期）。
5. **不碰路线 3 活跃面**：不改宿主 Mesa 26.3.2 配置、不碰 `/dev/video17`/iris、不改 v4l2loopback、不改 PipeWire/ALSA、不改相机/libcamera 界线（`patches/libcamera-*` 归另一仓）。
6. **不跨仓**：不改/不写仓外目录（含只读参考的总览报告所在仓），只读参考。
7. **不外发**：不发邮件、不评论 forge、不 `git push`（若本地 commit 只在本仓、中文标题、不 push）。
8. **不删资产**：不删/退役本仓脚本与报告（冷备保留现状），不补写缺失脚本。

---

## §5 验证读数（本轮只读/文档）

- 主机只读探测：`git branch --show-current` = `main`；`git log -1` = `14a9661`；`git ls-files` 计数（见 §1.1）；`ls /mnt` 无 `waydroid-build`/`Samsung`；`ls waydroid-ota external dl-cam` 均不存在。
- 红线检查（写作前）：`python3 tools/redline-check.py` → `REDLINE OK: 36 files / 185 hits <= frozen baseline (36 allowlisted paths)`，**rc=0**。
- 无任何网络/设备命令执行；无外发；无 push。

（收尾读数见文末追加。）

---

## §6 本轮收尾读数（2026-12-20）

- 新增本报告后：`git add reports/route-plan-20261220-waydroid-coldbackup.md` → `python3 tools/redline-check.py` = **REDLINE OK: 36 files / 185 hits <= frozen baseline (36 allowlisted paths)**，**rc=0**（新增文件零命中，不触动 allowlist）。
- 本报告对红线模式（产品/机型标识，见 `tools/redline-check.py`）的命中检查：**0 命中（rc=1）**；通用口径生效。
- 本地 commit：中文标题、**未 push**（按约束）。
- 设备侧：零命令；仓外：只读参考、零写入。
