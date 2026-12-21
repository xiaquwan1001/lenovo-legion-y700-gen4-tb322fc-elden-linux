# kernel-736-dev-baseline-20261129 — 在机开发基线跟上 latest stable 7.3.6

任务：T68（口径：2026-11-29 晚用户定 —— **日常开发走最新 stable 点版本**，LTS 只在提 Mobian MR 时切并验证）。在机 7.3.1 → 7.3.6。
lane B（主机侧构建 + 零设备写盘）；槽位 `152900-4022138-y700-elden_kernel-736` / `mem-…4022227` 由父代理占用，收工 drop。

## 1. 基点与重放状态

- 树：`build/replay-20261129/pristine-7.3.6/`（tag `v7.3.6-base` = `41f5cbb1b`，tarball sha256 `8183d475…45723` 已在 R1.0 核对）。
- R1.0 已把 `patches/replay-20261229/` 3 枚 payload 全部 `git am`（README 复验记录：干净 worktree rc 全 0，结果树与裁决树一致）。本轮**复用该重放**，未重复 am。
- 本轮增量：构建后由 gcc 暴露一处 R1.0 裁决漏网（见 §2），追加 1 commit。

```
563bea0f7 battmgr sm8350_callback: merge duplicate USB_ADAP_TYPE cases (elden vs upstream)
cb574daba elden dirty-16: iris vdec G4 + elden board DTS + coresight ctcu/tpda
d729635a4 drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable
3a3f694f2 elden payload v2: downstream vk64 tree state + cambist upstream parity
41f5cbb1b pristine linux-7.3.6 (sha256 8183d475…d45723, USTC mirror)  ← v7.3.6-base
```

## 2. 冲突裁决（本轮新增 1 处）

| 文件 | 裁决 | 理由 |
|---|---|---|
| `drivers/power/supply/qcom_battmgr.c` `qcom_battmgr_sm8350_callback` | **双方保留（合并为一个 case）** | 上游 7.3.6 已把 `USB_ADAP_TYPE`(=7) 解码进 `usb_type`（`POWER_SUPPLY_PROP_USB_TYPE` 路径）；payload v2 又加了同 property 的第二个 case 喂 `adapter_type`（SDP/CDP/PD 输入限流闸 `qcom_battmgr_set_current_limit` 用）。R1.0 只重放到 DTB，C 层重复 case 编译期才暴露（`duplicate case value`）。同一 ADSP property、同一取值空间（`POWER_SUPPLY_USB_TYPE_*`），故合并为单个 case 同时写 `usb_type` 与 `adapter_type`，两边消费者都不丢。commit `563bea0f7`。 |

其余 9 处沿用 `patches/replay-20261229/README.md` 裁决表（7.2.15 的 8 处对照见 `patches/replay-20261229-lts/README.md` 与 `archive/20261219-reports-old/kernel-lts-replay-20261129.md` §4），本轮未再改动。

## 3. 配置

`.config` 只读取自 `build/daily/.config`，`make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig` 后断言：

```
CONFIG_ARCH_QCOM=y  CONFIG_DRM_MSM=y  CONFIG_DRM_MSM_DSI=y   ✅
```

`kernel.release` = `7.3.6-debug-vk189-suspend-g563bea0f74a5`（LOCALVERSION 来自日常 config，git 后缀 = 本树 HEAD，自洽）。
打包闸门 `scripts/assert-kernel-sane.sh` 全绿（ABI 敏感项 27 项一致 / System.map 锚点 / UTS 对齐 / 非陈旧）。

## 4. 构建产物（全部 0 error）

| 产物 | 字节 | sha256 |
|---|---|---|
| `Image.gz` | 21087620 | `40746e4306a71a8255515cae9eaca51f48d67b8994b7125a1807db8eb61749d2` |
| `sm8750-lenovo-elden.dtb` | **153136**（与 R1.0 一致） | `d3d766d2e26b21c784db43815dfdaf11d54dfc968ce037c26f6faf7b13c44657` |
| `boot-elden-736-replay.img`（out/ 与 `build/replay-20261129/out-7.3.6/` 各一份 + manifest） | 22319104 | `71ff60c8d7bb3bc543404e47cb743aee2ed0ed084f809addd70f3b46825a16a0`（O_DIRECT 直读，#513） |

boot.img 走 `scripts/build-boot.sh`（VERSION=736-replay KDIR=本树，未改脚本）；ramdisk 回退 busybox slim（out/ 无 rootfs cpio）——`fastboot boot` 拉起用足够，如需落盘全量 rootfs 载具另打。签名未做（任务允许后置）。

## 5. `.ko` 对照（在机 1505 逐项）

`modules_install` → `build/replay-20261129/out-7.3.6/modules/lib/modules/7.3.6-debug-vk189-suspend-g563bea0f74a5/`

```
本树 .ko：1505   在机 (uname -r) kernel/：1505   diff（相对路径排序逐项）：空
```

清单落盘：`build/replay-20261129/out-7.3.6/{ko-736.txt,ko-device.txt}`；`diff` 为空 = 无一条差异，无需逐条解释。
（设备侧为只读 `find /lib/modules/$(uname -r)/kernel`，未写任何东西。）

## 6. 可复跑判据命令

```sh
# a. 重放 diff
git -C build/replay-20261129/pristine-7.3.6 diff --stat v7.3.6-base..HEAD
#    → 162 files changed, 15813 insertions(+), 709 deletions(-)

# b. 产物身份
cd build/replay-20261129/out-7.3.6 && \
  sha256sum boot-elden-736-replay.img \
            ../pristine-7.3.6/arch/arm64/boot/Image.gz \
            ../pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb && \
  ls -l boot-elden-736-replay.img \
        ../pristine-7.3.6/arch/arm64/boot/Image.gz \
        ../pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb

# c. .ko 计数
find build/replay-20261129/out-7.3.6/modules -name '*.ko' | wc -l      # → 1505
```

## 7. 上机前置（下一轮，本轮零设备未执行）

1. **整套模块树先行**：`scp -r build/replay-20261129/out-7.3.6/modules/lib/modules/7.3.6-debug-vk189-suspend-g563bea0f74a5 elden-root:/tmp/` 后设备侧以 root 移入 `/lib/modules/`（或 rsync 直达）；缺整套 `/lib/modules/<UTS>` 会 modprobe 全空（项目判据）。
2. 零写盘试启：`fastboot boot build/replay-20261129/out-7.3.6/boot-elden-736-replay.img`（bootloader 下），串口/`ttyGS0` 观察起机。
3. 验收判据（设备侧）：`uname -r` = `7.3.6-debug-vk189-suspend-g563bea0f74a5`；`ls /lib/modules/$(uname -r)/kernel | wc -l` 覆盖 1505；`modprobe` 抽查 msm/fastrpc/btqca 无 vermagic 报错；点屏（DSI→DPU 链）与 ADSP 音频抽查。

## 8. 边界与遗留

- 写入面：`build/replay-20261129/`（树内 1 commit + out-7.3.6 产物/清单 + .config）、`archive/20261219-reports-old/kernel-736-dev-baseline-20261129.md`；`out/boot-elden-736-replay.{img,manifest}` 为 build-boot.sh 固定 OUT 所致，副本已收进 `build/replay-20261129/out-7.3.6/`。`TASKS/`、`INDEX.md`、`scripts/build-kernel.sh` 未动（build-kernel.sh 无 bug，本轮未用）。`patches/replay-20261229/` 未改——battmgr 修复以树内 commit 记录而非补丁文件，重组到补丁序列留给 R1.1 `kernel-replay.sh`。
- 遗留风险：① 7.3.6 与 7.3.1 的 `qcom_battmgr`/charger 行为差异未上机验证（SDP 限流路径本轮只保证编译/链接）；② boot.img 签名未做、ramdisk 为 slim 回退；③ LOCALVERSION 沿用 `-debug-vk189-suspend` 名字（含"suspend"字样但本树非 suspend 调试树），上机前如需改名要走一次 `CONFIG_LOCALVERSION` 重编——未自行裁决。
