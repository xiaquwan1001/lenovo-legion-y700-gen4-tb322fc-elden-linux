# droidloom「61 包 + base-49」vs 在机 55 组合三路只读比对（第二十四轮 lane c，2026-12-05）

> **四态结论：差异面定位到 X —— X = Android 侧（vendor.raw.img 内 + image 包 runtime/ 树）一组 55↔59/61 重建/新增件；init/servicemanager 二进制逐字节不变；#67 的 health-interface 修未进任何发布包**。
> 但「55→59/61 改动面」内有 ~50 个重建件，包内证据无法进一步收窄到单文件 ⇒ 定位到**候选集合**（§4 表），单文件级判定需真机读数（§5，本轮 SKIP）。
> 手法：宿主侧对本地已下载的发布包直接解包比对（`/tmp/droidloom-55`、`/tmp/droidloom-59`、`~/.cache/pi-tmp/dl61/pkg`，均为此前轮次 `gh release download` 原件）；全部外部命令 `timeout -k`；零设备写入。

## 1. 三路面 ①：文件清单 / 大小 / sha256

清单位于 `out/droidloom-61-base-diff-20261205/manifest-{55,59,61}-{image,runtime}.tsv`（每行 `sha256 \t size \t path`；image 250/252/252 行，runtime 401/416/417 行）。

关键不变件（55 = 59 = 61 逐字节相同）：

| 文件 | sha256 | size |
|---|---|---|
| `usr/lib/droidloom/runtime/bin/droidloom-android-init` | `cdaa2fe4fe2812c04747aa8ae42bb6bbf7ea1ffeb536fea6daf45e9dcac79d4a` | 2 606 456 |
| `usr/lib/droidloom/runtime/bin/servicemanager` | `b02cda0f72d7a8d4496a1ef1b89521ac97b481c9409e8edd4e47b214fa94b21a` | 137 288 |

⇒ **init（property_service 所在二进制）与 servicemanager 在 55/59/61 三版完全一致**；「property service 不响应」不可能是这两个二进制本身的包内差异。包内也**不存在**独立的 `libpropertyinfoparser*` / `property_contexts`（这些在 base-49 system 与 vendor.raw.img 内）。

vendor.raw.img（三个版本 sha 全不同，size 恒 1 073 741 824）：

| 版本 | sha256 |
|---|---|
| 55 | `c2750e008cf286ab80c14fe5c0decf6529f7ef0f0e6868f83560fac8a15c6ba8` |
| 59 | `e9815bd83619bbfd688b912539569a5c48b5829c17181307e2816a1a51ae01ed` |
| 61 | `33894388d071f6f136a96a79c56f98d0bbbefd3f6cda85a910a5955002158b88` |

55↔61 image 包差异面（`image-diff-55-59-61.tsv`，50 件同改；0 件「59 已回退到 55 值」）要点：

- **61（与 59）新增、55 没有的文件**：`runtime/bin/installd`（490 312 B，`accb029f435f2136d9e048c3b71c87462603c4e72684870143a327eec1684ff1`）、`runtime/lib64/libgui.so`（1 947 560 B，`5045d33d120cc8f8b8515c06e028a776de34514b18e25c2e0f1bd54c2620ec1a`）。
- 重建（55≠59=61）：`surfaceflinger`（9 985 840 B，59=61 sha `217f4767…`，55 `f4497fcf…`）、`services.jar`（34 350 375 B，59=61 `887b979a…`，55 `7d394af7…`）及整套 framework oat、`libinputflinger.so`。
- 59↔61 真差异仅 9 件（`image-diff-59-61.tsv`）：`vendor.raw.img`、`libgallium_dri.so`（Mesa 重建）、`services.art` + 4 个 16 KB 级 `.art`（重建噪声）、`.BUILDINFO/.PKGINFO`。runtime 59↔61 差 10 件 = 全部宿主二进制 + `package.json` + service 单元（`runtime-diff-59-61.tsv`）。

## 2. 三路面 ①b：vendor.raw.img 内部（debugfs 只读取数）

用 `debugfs -R` 对三个 vendor.raw 做树比对（`vendor-{55,59,61}-{bin,etc-*,lib64}.txt`）：

- `/etc/init/`、`/etc/selinux/`、`/etc/permissions/`、`/vintf` 内容 55↔61 **零差异**；`/build.prop` 逐字节相同。
- **唯一内容差异** = `/etc/init/droidloom-power.rc`（55 `d2a47ffa…` 390 B → 61 `5e1eab8e…` 581 B）：新增 `socket droidloom-power seqpacket+listen 0600 system system`（power HAL 的宿主 socket 通道，#58 线）。
- `/lib64/` droidloom dylib 重建：`libdroidloom_power.dylib.so` 88 616→122 976 B、`libdroidloom_surface_bridge.dylib.so` 19 640→35 816 B、composer 两件微增；`/bin/hw/` 里 `power-service` 103 336→86 840、`composer3-service` 237 392→253 936。**health HAL（二进制与 rc）55↔61 完全相同**（221 712 B / 534 B）。

## 3. 三路面 ③：上游 #67 与 release notes 原话（只读，未回帖）

- **#67 正文**（`upstream-67-body.txt`）：标题 = 「Boot hangs: system_server waits forever for `android.hardware.health.IHealth/default` (barbet, base 0.1.0-49)」，仍 **open**。根因指认 = `android.hardware.health-service.example.rc` 无 `interface aidl android.hardware.health.IHealth/default` 行 ⇒ servicemanager 懒启动找不到服务；修法 = 一行 `interface` 声明（patch 0040，分支 `bit-shift-io/droidloom@barbet-health-hal-interface`）。
- **包内核对**：55 与 61 的 vendor.raw 内 `android.hardware.health-service.example.rc`（534 B）**都没有**该 `interface` 行 ⇒ **「已被上游修」= 否**；修只存在于社区分支，未进任何 release 包。
- **#67 维护者回帖**（synthia-si 2026-12-04）：「Base 49 alone isn't the cause: release 59 boots on it on one of our x86_64 machines. … Could you try release 61?」+ 5 份取证清单（android/crashes/presenter/droidloomd/dmesg，挂起 ~2 分钟再取）。
- **release notes v0.1.0-60/61/63**（`release-notes-60-61-63.txt`）：无一条提及 base 版本、health 或 property service；61 条目全是窗口/Mesa/logs 面。
- **packages release 现查**：aarch64 base 仍只有 `droidloom-base-0.1.0-49-aarch64.pkg.tar.zst`（62 只有 x86_64/rpm/deb）⇒ aarch64 侧「61 包 + base-49」这一组合是上游当前唯一可装的 aarch64 组合。

## 4. 启动链二进制度比对（面 ②）与差异面候选集合

启动链各环节在包内的载体：

| 环节 | 载体 | 55 vs 59/61 |
|---|---|---|
| init → property_service | `runtime/bin/droidloom-android-init` | **逐字节相同** ⇒ 排除 |
| servicemanager（lazy ctl） | `runtime/bin/servicemanager` | **逐字节相同** ⇒ 排除 |
| vendor init rc / selinux / build.prop（vendor.raw 内） | `images/images/vendor.raw.img` | 仅 `droidloom-power.rc` +socket 一行；selinux/build.prop 零差异 |
| vendor HAL 二进制 | vendor.raw `/bin/hw/` | power/composer3/vibrator 等重建（不直接在 property 链上） |
| apexd / zygote / system_server | base-49 的 apex（**三版同源，包内不含**）+ image 包 `framework/services.jar`(+oat) | services.jar/oat 55≠59=61（重建） |
| 新进程 | — | 59/61 起多出 `installd` 与 `libgui.so`（55 无） |

**差异面候选集合 X**（包内可证、55 有 ↔ 59/61 无-或有，且无法再用包证据收窄）：

1. `vendor.raw.img` 内 droidloom dylib/HAL 重建（power +surface_socket、surface_bridge +83 %、composer 两件）；
2. `framework/services.jar` + oat 全套重建（system_server 侧）；
3. `surfaceflinger` / `libinputflinger.so` / `composer3-service` 重建；
4. **新增 `installd` + `libgui.so`**（55 镜像里不存在）；
5. `overrides/vendor/build.prop`：`+debug.sf.luma_sampling=0`、`+debug.sf.enable_transaction_tracing=0`、`+ro.config.alarm_alert`（其余逐行同）。

**包内不可证的部分**：property service 实际挂在 base-49 的 system/apex 侧（`libpropertyinfoparser`、`property_contexts` 都不在 runtime/image 包内）——即三版共享、不可能构成 55↔61 差异；宿主 journal 无 error + ctl 停在 waiting（r22 证据）说明是 Android 侧某一 HAL/service 初始化不回，与 #67 的「system_server 等某 HAL 注册」形态同构（#67 点名 health，但 health rc/二进制 55↔61 相同且 55 能起 ⇒ barbet 的 health 指认对 aarch64 本机**不必然**成立，属同构猜测而非已证）。

## 5. 最小上机读数清单（本轮 SKIP：等 lane a marker 10 min 未落，rc=124）

按硬线等 `/tmp/elden-r24-laneA.done`（600 s 轮询）未出现 ⇒ 设备只读查询 **SKIP**。设备现态 55 的 sha 证据引用第二十二轮 `out/droidloom-61-r22/device/rollback-verify.txt`（release=55、三件 55 sha、helper 我方件）。下一设备窗按 #67 口径最小清单：

1. `droidloomctl logs -n 2000 > android.txt`（挂起 ~2 min 后取；61 下 `fc1042f` 已证可用）；
2. `droidloomctl crashes > crashes.txt`；
3. `journalctl --user -b -u droidloom.service --no-pager > presenter.txt`；
4. `sudo journalctl -b -u droidloomd.service --no-pager > droidloomd.txt`；
5. `sudo dmesg > dmesg.txt`（**前两件为空时最关键**：Android init 写这里）；
6. 针对本报告候选集合的定向加测：`dmesg | grep -iE 'installd|servicemanager|health|interface_start'` 与 `journalctl --user -b | grep 'property service'`（把候选 3/4 与 #67 health 假设二选一）。

## 6. 结论（判据四态落点 + 下一步）

- **四态 = 「差异面定位到 X」**：X 如 §4（5 项候选；init/servicemanager/base 侧被包证据排除；health 修**未被上游收进任何包**）。
- 包证据无法把 X 收窄到单文件 ⇒ 「继续投」路径 = 下一设备窗按 §5 取证回帖 #67（外发另批，本轮零外发）；「换 base」路径 = 等上游 aarch64 base ≥50，或本地以 x86_64 base-62 思路自编 aarch64 base（大工程，另立项）。
- 可复用资产：本目录四个 manifest + 三个 diff tsv + vendor 内部树读数；下次上游发包只需重跑 `sha256sum`-清单比对（§1 命令即可复现）。

## 7. 卫生

只读主机；零设备写入（设备查询 SKIP）；零外发（gh 只读）；未碰 `TASKS/**`；`timeout -k` 全覆盖；未 git commit。
