# 主题拆分粗筛（2026-12-26）

> 判据（用户口径）：一个主题有**多个任务**、**多个被跟踪的上游**、或**一个文档/脚本跨多个目录被引用** ⇒ 单独整理位置；
> 每个子目录的**深度嵌套拍扁**。本文件只做**粗筛**，未移动任何文件。

## 0. 数字结论

| 项 | 数 |
|---|---|
| 已跟踪文件总数 | 10,853 |
| 路径深度 ≥5 的文件 | 7,607（70.1%）；深度分布 1–4 层 3,246 / 5 层 4,978 / 6 层 2,197 / ≥7 层 1,192 |
| 被 ≥2 个 topic/sub 目录引用的已跟踪文件 | 330 |
| upstream-watch 在管项 | 30 行 / 6 个 topic（phosh 13、atl 8、kernel 4、device 3、droidloom 2、ime 1） |
| patch/draft 任务簇（按 topic） | atl 26、droidloom 12、ime 12、waydroid 7；gaming 3、sensors-userspace 3；integrity 2 |
| patch/draft 任务簇（kernel/phosh 子系统级） | kernel/dts 79、display 74、camera 29、power 28、audio 22、usb 21、wifi-bt 21、sensors 16、haptics 12、interconnect 10；uefi/patches/mu-silicium 188 个目录；phoc 27、shell 23、stevia 21、ux 8、gtk 6、pms 5 |
| 跨 kernel 子系统重复出现的同一系列 | 9 组（见 §2） |

## 1. 多任务 / 多上游 → 建议独立位置（粗筛候选）

| 现主题 | 多任务/多上游证据 | 粗筛候选拆分 |
|---|---|---|
| `atl/` | 26 个 patch/draft 簇；upstream-watch 8 行（MR 368/369/373/374/375/376/379/383） | 按上游 MR/功能面拆：`atl-webview`（r110/116/121/127/135 + dialogs/bridge/state/js/webchrome）、`atl-opensles`、`atl-openxr`、`atl-clipboard`、`atl-compose-stubs`、`atl-api-impl/input`、`atl-alertdialog`、`atl-open-mrs-rework-20261226`（mr368–383） |
| `gaming/` | 两个独立上游/任务面（MIGRATION 自述 Limbus/AppSealing + Steam/Proton/x86） | `gaming/limbus`（rootcap r121/r127 + AppSealing 身份）、`gaming/steam-x86`（G3/Steam/Proton/evidence） |
| `ime/` | 12 簇；4 条支线（zh-ime/rime、phoc-ime、stevia-formal-ime、wayland-nav） | `ime/zh-ime`、`ime/phoc-ime`、`ime/stevia-formal-ime`、`ime/wayland-nav` |
| `waydroid/` | 7 簇（camera-64bit、haptics-aidl、sensord-udp、boardconfig、buildtree/mesa、c2-codecs、ota） | 按功能面拆：`waydroid/camera`、`waydroid/haptics`、`waydroid/sensors`、`waydroid/build-mesa`、`waydroid/ota` |
| `sensors-userspace/` | 2 个被跟踪上游（libssc、iio-sensor-proxy） | `sensors-userspace/libssc`、`sensors-userspace/iio-sensor-proxy` |
| `integrity/` | 3 个独立面（Play Integrity、ZUXOS 风控、Limbus 风控/AppSealing） | `integrity/play-integrity`、`integrity/zuxos-risk`、`integrity/limbus-risk` |
| `droidloom/` | 12 簇；upstream-watch 2 行（issue130、mesa turnip） | `droidloom/camera`、`droidloom/sensors`（含 sensors-hal）、`droidloom/single-key`、`droidloom/vendor-probe`、`droidloom/denial-line` |
| `distro/` | 4 个上游/面（Debian rootfs、initramfs、elden-userland、Mobian/droid-juicer） | 可保持 `distro/<面>`；`mobian/` 下 7 个日期目录按任务收拢 |
| `uefi/` | `patches/mu-silicium` 188 个 p*/recipe 目录；`reports/artifacts` 255 个任务目录（1,537 件） | 拆 `uefi/mu-silicium`、`uefi/grub-esp`、`uefi/slot-gpt-bcb`；mu-silicium 内按 p 世代拍扁 |
| `kernel/<子系统>` | 每子系统多为多个独立上游系列（见下） | 按**同一系列**聚成一个主题位置，而非按子系统堆放 |
| `phosh/<组件>` | 组件内多 MR/任务（phoc 27、shell 23、stevia 21…） | 组件内按 MR/任务收拢（如 shell：!2005 / !2018 / gmobile / alpine；phoc：!838 / edge-swipe / rotation / osk；stevia：!350 / formal-ime；gtk：!10837 / !10010 / wayland-nav） |

`kernel/` 内部系列级粗筛（优先拍扁的重复簇）：

- `aw86927`：`dts` / `haptics` / `power` 三处
- `aw88461`：`dts` / `audio`
- `b18-flash-led`：`camera` / `dts` / `thermal`
- `camss`：`camera` / `dts`
- `dwc3`：`usb` / `dts`
- `hexagonrpc`：`sensors` / `dts`
- `nt36536`：`display` / `dts`
- `m8-mdss`：`display` / `dts`
- `sm8750`：`dts` / `power` / `sensors` / `interconnect`
- 单子系统内大簇：`kernel/audio`（audioreach-topology-99、aw88461-*）、`kernel/sensors`（hexagonrpc-pr31-*、iio-sensor-proxy-*）、`kernel/power`（battmgr-sdp-*、charger-icl）、`kernel/display`（drm-panel-failed-state-*、dispcc-reset、dpu-gamma-lut）、`kernel/usb`（dwc3-v10..v18）、`kernel/wifi-bt`（wcn7861-bt、ath12k-*）

## 2. 跨多目录被引用 → 已有独立位置（应保持为全局锚点，不要埋进子主题）

引用数前 20（被 ≥N 个 topic/sub 目录引用）：

| 引用目录数 | 文件 |
|---|---|
| 34（14 主题） | `device/scripts/device-ctl` |
| 26（9 主题） | `device/scripts/device-lock.sh` |
| 15（5 主题） | `upstream/versions/upstream-watch.tsv` |
| 13（8 主题） | `device/docs/DEVICE/README.md` |
| 12（7 主题） | `device/pitfalls/PITFALLS-INDEX.md` |
| 9（7 主题） | `device/scripts/qemu-full-chain-smoke.sh` |
| 9（6 主题） | `device/scripts/pitfall` |
| 8（6 主题） | `upstream/README.md` |
| 8（5 主题） | `device/scripts/odirect-sha.py` |
| 8（4 主题） | `upstream/scripts/upstream-watch.py` |
| 8（4 主题） | `kernel/upstream/scripts/msg-style-check.py` |
| 7（5 主题） | `kernel/build/scripts/build-kernel.sh` |
| 6（5 主题） | `device/scripts/lib-device-lock.sh`、`device/scripts/lib-soft-bootloader.sh`、`device/scripts/to-fastboot.sh` |
| 6（4 主题） | `device/scripts/slot-switch.sh`、`device/scripts/lib-ssh.sh`、`phosh/scripts/deploy-desktop-shell.sh` |
| 5–6 | `device/scripts/linux-gpt-apply.sh`、`device/scripts/slot-attr.py`、`device/scripts/env-build.sh`、`device/scripts/build-boot.sh`、`kernel/power/scripts/kexec-boot.sh`、`kernel/general/patches/current-tree` |

结论：这些是跨主题共享锚点，**不在本轮拆分范围内**（保持现有路径，避免断引用）。

## 3. 深度嵌套拍扁候选

真需要拍扁（结构性，不含 vendored/生成树/安装 payload）：

- `atl/patches/atl-*/probe/java/com/example/<probe>/`（8 层）→ 拍平探针源码
- `device/archive/2026-12-plans-rounds/<round>/{baseline,checks,lanes/<lane>}/`（5–6 层，197 件）→ 每轮一目录
- `kernel/*/reports/trials/`（display 293 件）与 `kernel/*/reports/artifacts/` → 按任务一层的扁平命名
- `kernel/dts/archive/topics/`（263）、`kernel/usb/archive/topics/`（125）、`kernel/*/archive/topics/` → 去 `topics/` 一层
- `uefi/reports/artifacts/<255 任务目录>/`（1,537 件）→ 任务目录内拍平
- `phosh/pms/reports/artifacts/` 等各主题 artifacts 深层 → 统一「任务目录/文件」两层
- `Android/archive/manifests/<任务>/<phase>/`（最深 6 层）→ 任务+phase 扁平命名
- `distro/packaging/elden-userland/build/all.sh`（4 层，可直接提一层）

**不拍扁**（语义路径必须保留）：

- `kernel/virtualization/reference/gunyah-refs/DroidVM/app/src/main/java/...`（15 层，上游源码包路径）
- `kernel/camera/dl-cam/gen-src/...`（10 层，生成代码包路径）
- `distro/packaging/elden-userland/files/usr/...`（5+ 层，装机路径镜像）
- Java 探针若要保留可编译性，包目录须保留（否则只能归档）

## 4. 下一步（待确认后执行）

1. 先按 §1 做**粗拆分**：`gaming`、`sensors-userspace`、`ime`、`atl`、`waydroid`、`integrity`、`droidloom`、`kernel/*`、`phosh/*`、`uefi`。
2. 再按 §3 做**拍扁**：先做非 vendored 的结构目录，逐个 `git mv` 并同步路径锚点（读 `device/scripts` 与 `upstream` 的引用）。
3. 每次迁移后跑：`git grep` 检查断链 + `python3 upstream/scripts/upstream-retire-check.py --check` + `upstream-watch.py --validate`。
