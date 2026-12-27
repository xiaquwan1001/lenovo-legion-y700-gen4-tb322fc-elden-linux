# waydroid/ — Waydroid 安卓容器（G2 冷备）

- `patches/`：Waydroid 补丁与相机/音频/输入相关备料。
- `scripts/`：Waydroid 部署/网络/代理脚本。
- `net/` `ota/`：代理与 OTA 资源；`reference/`：参考件。
- `pitfalls/sessions/`：踩坑；`reports/`：报告；`archive/`：归档。

---

## 边界 / 上游 / 溯源（吸收自 armlinux-waydroid，2026-12-22）

通用 ARM Linux 上游跟进仓（冷备）：**Waydroid / Android 容器（含容器相机、传感器、触觉、音频探针）**。
测试机可能是 Lenovo Y700（elden/TB322FC），但本仓补丁/脚本不带产品/机型特例；设备 vendor.img、OTA zip、真机镜像证据留 `xqh/y700-elden`。

## 边界
- `patches-userland/waydroid-*`（sensors UDP / haptics AIDL 等）、`patches/waydroid-camera-*`
- `scripts/{waydroid*,wd-*,mesa-build.sh,mesa-deploy.sh,extract-mesa-libs.sh,gapps-mirror-setup.sh,wd-audio-test/*}`
- `rootfs/debian/import-waydroid.sh`、`reference/waydroid-buildtree/*`
- `reports/{waydroid,wd-,c1-,c3-,c4-,c5-,c6-,c10-}*`
- 不含：`waydroid-ota/` 二进制 zip（留 y700/云盘）、`net/waydroid-proxy` 设备证据、`patches/libcamera-*`（归 `armlinux-hw-support`）、设备 vendor 镜像

## 上游
Waydroid 上游 + AOSP `hardware/interfaces` / `device/*/waydroid*`（详见各补丁 README）。

## 迁移来源
迁移来源见 `git log -3 -- waydroid/MIGRATION.md`：来自 `xqh/y700-elden@05b145253f7a2d29ca3c67936ef5e9cd1417f770`，
**104 文件 / 56 commits**，`git filter-repo` 保留历史；源仓历史未改。远端：https://git.ustc.edu.cn/xqh/armlinux-waydroid（public，main 已首推）；发展轨迹概况用 `git log --oneline -- waydroid/TRAJECTORY.md` 复核。

## 红线
- 通用代码不写产品/机型特例（elden/TB322FC/Lenovo）。
- 当前 G2 主路线已切 droidloom，本仓为冷备跟进，不阻塞主线。

## 收尾屏态终态口径（2026-12-27 增补）

- 根因：2026-12-26 夜夹具收尾后 Linux 显示器留在亮屏过夜 ⇒ 掉电 boot-loop。
- 设备侧 `scripts/wd-ctl.sh`：容器启停/网络操作（start/stop/session/net/route/egress）结束后调
  `screen_teardown_device`（按 phoc 属主降权发 `org.gnome.ScreenSaver.SetActive(true)`）并读回
  `drm_dpms=Off`/`bl_power=4`；无 phoc 桌面会话（headless/Q28 坏发）与只读查询（state/log/elapsed）
  显式 `screen_teardown=N/A` + 原因。
- `scripts/waydroid-cam-restart.sh`（desktop 模式）收尾调 `device/scripts/fixture-screen-teardown.sh`；
  `MODE=headless` 与 `T` 非本机目标显式 N/A + 原因；`waydroid-headless-start.sh`（headless weston
  无物理面板）与 `wd.sh sync/raw` 同样 N/A。
- `scripts/wd-audio-test/build.sh` 为 host-only dex 构建（容器内 app_process 音频测试无前台 UI）→
  输出 `screen_teardown=N/A` + 原因，并在提示中给出 Linux 宿主侧收尾入口
  `device/scripts/fixture-screen-teardown.sh --out <DIR>`。
- 状态：syntax 校验绿；真机重跑**未上机**。
