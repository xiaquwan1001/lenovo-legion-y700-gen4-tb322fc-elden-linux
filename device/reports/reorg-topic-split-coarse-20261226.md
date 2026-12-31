# 主题拆分粗筛（2026-12-26，v2 修订）

> 判据（用户口径）：一个主题有**多个任务**、**多个被跟踪的上游**、或**一个文档/脚本跨多个目录被引用** ⇒ 单独整理位置；
> 但**以使用频率过滤**（低频/冷备不拆无收益）、**保护 git 历史与上游自身形状**、**不为降深度硬拆主题**（改为主题内细分小板块）。
> 本文件只做**粗筛**，未移动任何文件。

## 0. 数字结论

| 项 | 数 |
|---|---|
| 已跟踪文件总数 | 10,853 |
| 路径深度 ≥5 的文件 | 7,607（70.1%）；深度分布 1–4 层 3,246 / 5 层 4,978 / 6 层 2,197 / ≥7 层 1,192 |
| 被 ≥2 个 topic/sub 目录引用的已跟踪文件 | 330 |
| upstream-watch 在管项 | 30 行 / 6 个 topic（phosh 13、atl 8、kernel 4、device 3、droidloom 2、ime 1） |
| patch/draft 任务簇 | atl 26、droidloom 12、ime 12、waydroid 7；gaming 3、sensors-userspace 3；integrity 2 |
| 子系统级任务簇 | kernel/dts 79、display 74、camera 29、power 28、audio 22、usb 21、wifi-bt 21、sensors 16、haptics 12、interconnect 10；uefi/mu-silicium/patches 188 个目录；phoc 27、shell 23、stevia 21、ux 8、gtk 6、pms 5 |
| 跨 kernel 子系统重复系列 | 9 组（§2） |

## 1. 使用频率闸门（先过滤，低频不拆）

证据口径：主题 README/TRAJECTORY 定位 + upstream-watch 在管/退役状态 + 路径内日期与报告落盘时间（reorg 迁移提交的修改日期不计）。

| 活跃度 | 主题 | 证据 | 处置 |
|---|---|---|---|
| **冷备 / 不拆** | `waydroid/` | README/TRAJECTORY 明示「G2 冷备，主线已切 droidloom」；upstream-watch 0 行；功能报告停在 10/11 月，路径最新 2026-12-20 仅冷备 route-plan（119 文件） | **跳过，内部不再拆** |
| 低活跃 / 单批 | `hostnet/`（20 件·1 篇）、`forensic/`（10 件·5 篇）、`integrity/`（120 件·12-25 单批）、`sensors-userspace/`（30 件·12-24 单批）、`distro/`（407 件·最新路径日期 12-12）、`uefi/`（1990 件·12-25 单批） | 文件少或集中于单批 | 不新增顶层；需要时只在主题内分小节 |
| 中活跃 / 多任务 | `atl/`（8 in-flight MR）、`ime/`（4 支线）、`gaming/`（2 面）、`droidloom/`（12 簇，issue130 已 retired）、`Android/`、`upstream/` | — | 主题内按任务/上游细分小板块 |
| 高活跃 / 多上游 | `phosh/`（13 watch 行/组件已分）、`kernel/`（4 watch 行 + 多系列）、`device/`（3 watch 行、共享锚点） | — | 主题内细分，不拆顶层 |

结论：上一版把 `waydroid` 等列入拆分候选作废；低活跃区（含 waydroid）**保持原状**，省下移动与断链成本。

## 2. 多任务 / 多上游 → 改为「主题内细分小板块」（不新增顶层）

原则：同一任务/上游的补丁+草稿+报告+脚本放同一小板块，避免一个 MR 的 history 被按 artifact 类型拆散；不把主题拆成多个顶层目录。

| 主题 | 建议主题内小板块（示例） |
|---|---|
| `atl/` | `atl/<mr-or-feature>/`：webview（r110/116/121/127/135 + dialogs/bridge/state/js/webchrome）、opensles、openxr、clipboard、compose-stubs、alertdialog、open-mrs-rework-20261226（mr368–383） |
| `gaming/` | `gaming/limbus/`（rootcap r121/r127 + AppSealing 身份）、`gaming/steam-x86/`（G3/Steam/Proton/evidence） |
| `ime/` | `ime/zh-ime/`、`ime/phoc-ime/`、`ime/stevia-formal-ime/`、`ime/wayland-nav/` |
| `droidloom/` | `droidloom/camera/`、`sensors/`、`single-key/`、`vendor-probe/`、`denial-line/` |
| `kernel/` | 按**同一系列**收拢到 `kernel/<系列>/` 内小板块（而非按子系统堆放）；重复系列见下 |
| `phosh/` | 组件内按 MR 收拢（shell：!2005/!2018/gmobile/alpine；phoc：!838/edge-swipe/rotation/osk；stevia：!350/formal-ime；gtk：!10837/!10010/wayland-nav；pms：!418/!26；ux：nav-343/app-grid-jitter） |
| `uefi/` | 主题内分 `mu-silicium/`（188 目录，按 p 世代）、`grub-esp/`、`slot-gpt-bcb/` |
| `distro/` | 主题内已有 `rootfs/ initramfs/ packaging/ mobian/`（不新增顶层） |

kernel 重复系列（优先主题内合并，不拆顶层）：

- `aw86927`：`dts` / `haptics` / `power`
- `aw88461`：`dts` / `audio`
- [B18 闪光灯](../../kernel/reliability-next/flash/README.md)：`camera` / `dts` / `thermal`（12-31 迁入）
- `camss`：`camera` / `dts`
- `dwc3`：`usb` / `dts`
- `hexagonrpc`：`sensors` / `dts`
- `nt36536`：`display` / `dts`
- `m8-mdss`：`display` / `dts`
- `sm8750`：`dts` / `power` / `sensors` / `interconnect`

## 3. 跨多目录被引用 → 已是独立全局锚点（禁止移动）

引用数前 12：`device/scripts/device-ctl`（34 dirs/14 主题）、`device/scripts/device-lock.sh`（26/9）、`upstream/versions/upstream-watch.tsv`（15/5）、`device/docs/DEVICE/README.md`（13/8）、`device/pitfalls/PITFALLS-INDEX.md`（12/7）、`device/scripts/qemu-full-chain-smoke.sh`（9/7）、`device/scripts/pitfall`（9/6）、`upstream/README.md`（8/6）、`device/scripts/odirect-sha.py`（8/5）、`upstream/scripts/upstream-watch.py`（8/4）、`kernel/upstream/scripts/msg-style-check.py`（8/4）、`kernel/build/scripts/build-kernel.sh`（7/5）。
以及 `lib-device-lock.sh`、`lib-soft-bootloader.sh`、`slot-switch.sh`、`lib-ssh.sh`、`phosh/scripts/deploy-desktop-shell.sh`、`kernel/power/scripts/kexec-boot.sh`、`kernel/general/patches/current-tree` 等（均 ≥4 dirs）。

结论：这些是跨主题共享锚点，**保持原路径**，任何搬迁前必须全仓改引用。

## 4. git 历史与上游自身形状（谨慎/不拍扁）

**git 历史考量**
- 单文件 `git mv` 后 `git log --follow -- <file>` 可追；但**目录级 `git log -- <dir>` 会断**，且同一 MR 的 patch/draft/report/script 若分到不同目录，history 会散。
- 因此：① 只做同主题内小板块（同一任务工件同处）；② 不做跨顶层分裂；③ 共享锚点不动；④ 每次迁移用 `git mv`（保留重命名检测），迁移后查断链。

**上游自身形状 / 生成树 / 安装镜像（禁拍扁、禁拆）**

| 路径 | 形状/证据 | 原因 |
|---|---|---|
| `kernel/virtualization/reference/gunyah-refs/DroidVM/` | 完整上游 Android app 源树（LICENSE/.gitmodules/`app/src/main/java/...`），15 层，106 件 | 上游仓库形状，拍扁/拆开下次同步需重克隆 |
| `kernel/camera/dl-cam/gen-src/android/...` | 生成的 Android AIDL/C++ 包路径（10 层，40 件） | 生成代码按包名目录，重建即恢复 |
| `distro/packaging/elden-userland/files/`（153 件）+ `out/units/` | 装机 rootfs 镜像路径（`usr/lib/...`、`etc/...`） | 镜像安装布局，非主题嵌套 |
| `distro/mobian/mobian-*/debian/` | Debian 打包树（`debian/config`、`debian/patches`、changelog） | 上游 debian 包形状 |
| `distro/rootfs/debian/audio-share/` 等 | 源码+`deb/`打包子目录 | 上游项目形状 |
| `waydroid/reference/waydroid-buildtree/`、`waydroid/ota/<system|vendor>/lineage/waydroid_arm64_only/` | AOSP `local_manifests`/构建日志；OTA 资源按 lineage 目录 | 上游 buildtree / 镜像名形状（且 waydroid 冷备不拆） |
| `uefi/reference/upstream-mu-silicium/`、`uefi/mu-silicium/patches/`（188 目录） | Mu/Silicium 上游快照与按 p 世代补丁栈 | 上游基线/历史序列，保持目录 |
| `kernel/*/patches/kernel-history/`（build 59、audio 38 等） | 历史系列 patch 集（`elden_sd-*`） | 历史记录形状，按序列保留 |
| `*/reference/upstream-*/`（display/camera/device/gaming 等） | 上游补丁/参考快照 | 上游形状 |
| `atl/**/probe/java/com/example/atl*probe/`、`waydroid/scripts/wd-audio-test/*.java` | Java 包目录（可编译探针） | 包名与路径耦合；要么整目录搬，要么归档，不拆内部 |

**可安全拍扁的结构性嵌套（非上游形状）**

- `device/archive/2026-12-plans-rounds/<round>/{baseline,checks,lanes/<lane>}/`（197 件）→ 每轮一层扁平命名
- `kernel/*/archive/topics/`、`kernel/dts/archive/topics/`（263）、`kernel/usb/archive/topics/`（125）→ 去掉 `topics/` 一层
- `kernel/*/reports/{artifacts,trials}/<任务>/`（display trials 293 件等）→ 任务目录内拍平
- `uefi/reports/artifacts/<255 任务目录>/`（1,537 件）→ 任务目录内拍平
- `Android/archive/manifests/<任务>/<phase>/`（最深 6 层、77 件）→ 任务+phase 扁平命名
- `device/pitfalls/sessions/` 已是可接受深度；`device/reports/artifacts/<任务>/` 内保持两层

## 5. 下一步

1. 只对 §1 的中/高活跃主题做**主题内小板块**细分（atl/ime/gaming/droidloom/kernel/phosh），不新增顶层、不拆 waydroid。
2. 拍扁只动 §4 末列结构性嵌套；上游/生成/安装形状一律不动。
3. 每次迁移后检查：断链 grep、`upstream-retire-check.py --check`、`upstream-watch.py --validate`。
