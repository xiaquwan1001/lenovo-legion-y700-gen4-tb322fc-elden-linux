# droidloom sensors HAL 探针（r94 / T131 路 B 最小注入）

**结论（2026-12-13 r94，实测上机）**：cell 的 `devInitCheck : -19` → **`0`，10 台硬件传感器在列、事件按 15 Hz 出流**，
且**零改动既有件**（vendor 镜像只新增 5 件、`e2fsck` clean、其余 230 行树元数据全等）。
数据源仍是 **AOSP 参考实现的合成样本**（accel 固定 `0,0,9.8`），**不是宿主真数据**——宿主桩是下一步（见 §5）。
判据与 A/B 读数 = `reports/sensors-r94-20261213.md`。

## 1. 这条路解决了什么

r93 判词（`reports/sensors-path-r93-20261213.md`）说 cell 缺三层实物：HAL 可执行件 + 它的 AIDL 库 + 注册面（VINTF/rc），
且 `devInitCheck` 只有在 **system_server 起来之前** servicemanager 里已有 `android.hardware.sensors.ISensors/default` 才会翻绿。
本件把三层一次补齐（HAL 自带 AIDL 生成码，不依赖 /system 的 interface `.so`），并用 T131 点名的「镜像 fork 最小 diff」落盘。

r94 新证（改写 r93 的两条前提）：

| r93 说法 | r94 实测 |
|---|---|
| 「A2 手动 HAL 探针需要 cell 内 root / 能 addService 的 uid，未验 ⇒ R1」 | **不需要 root**：`adb root` 不可用（production build）、无 `su`，但把 HAL 推到 `/data/local/tmp` 以 **shell(2000)** 跑，**能成功 `addService android.hardware.sensors.ISensors/default`**（原始输出 `out/sensors-r94/a2-manual-hal-ondata.log`）。R1 只对「先于 system_server」这一条成立，不对「注册」成立 |
| 「镜像要 3 件（HAL + AIDL 库 + VINTF）」 | 实际 **5 件**：HAL + rc + VINTF + `libfmq.so` + `liblog.so`——vendor 镜像里没有 `libfmq/liblog`（droidloom 的 HAL 都是 Rust，不需要它们），而参考实现走 FMQ + log |

## 2. 文件

| 文件 | 作用 |
|---|---|
| `fetch-aosp.sh` | 拉 AOSP android17-release 稀疏源（7 个 repo，符号链接到 `aosp/`）+ 预编译 `aidl`（`/tmp/bt-pre`） |
| `gen-aidl.sh` | 用 `aidl --lang=ndk --stability=vintf` 从 `aidl_api/*/current` 生成 sensors/common/common.fmq 头（45 个 `.h` + 15 个 `.cpp`） |
| `devlibs.sh` | 从在役 cell `/system/lib64` 拉 12 个链接期参考 `.so` 到 `sysroot/`（只读引用） |
| `build.sh` | 交叉编译（NDK r28c，`--target=aarch64-linux-android35`，平台 libc++ 头 + `_LIBCPP_ABI_VERSION=1/__1`） |
| `src/`、`include/` | AOSP `hardware/interfaces/sensors/aidl/default` 参考实现原样（3 个 .cpp + 2 个 .h）+ `hardware_legacy/power.h` no-op shim |
| `libcxx/__config_site` | 手写，对齐平台 libc++ ABI（`__1`） |
| `payload/droidloom-sensors.rc` | `service vendor.sensors-droidloom /vendor/bin/hw/android.hardware.sensors-service`（`class hal` / `user system` / `interface aidl …ISensors/default`） |
| `payload/droidloom-sensors.xml` | VINTF 片段（`android.hardware.sensors` version **3**，`ISensors/default`） |
| `repack.sh` | 在 64 代 `vendor.raw.img` 上用 `debugfs -w` 注入 5 件 + `e2fsck -fn` + 全树元数据对账（断言「恰 5 added / 0 removed」） |
| `deploy.sh` | 上传镜像 → 改 `cell.json.vendor_image` → **`systemctl --user restart droidloom.service`** → 三级判据；`rollback` 恢复基线 |
| `edit-cell-json.py` | 只改 `vendor_image` 一项 |

## 2b. 第二迭代（宿主桩 + 真数据，同日已上机）

| 件 | 作用 |
|---|---|
| `host-stub/droidloom-sensors-stub.py` + `host-stub/droidloom-sensors-stub.service` | 宿主 **system unit**（r95 起；旧 user 版留 `.service.user-unit`）：`User=xuqianhui1001` + `StateDirectory=droidloom-sensors` + `StateDirectoryMode=0775` + `Restart=on-failure`，`enabled` 进 `graphical.target.wants`。accel ← `ssccli --sensor accelerometer`（libssc 原始三轴 ~5 Hz），light/prox ← `net.hadess.SensorProxy`；在 `/var/lib/droidloom-sensors/sensors.sock`（0666）上行文本协议 |
| `src/hoststub_main.cpp` + `build-hoststub.sh` | 桩版 HAL（列表/事件都来自桩）—— **这是默认交付版**（见 `TASKS/next/T131.md`「r95 裁决」） |
| 目录投影 | `enable-sensors-projection.py <cell.json> [--check]`（幂等；r94 是手工加的，回滚 cell.json 时丢过一次）⇒ `cell.json.android_runtime_directories += {"source":"/var/lib/droidloom-sensors","target":"/droidloom/sensors"}`（零 droidloom 代码改动） |

上机读数：3 台传感器（`Droidloom Accelerometer/Light/Proximity`）、事件 5 Hz、cell 值与宿主桩同刻一致、宿主计数 19→24/10 s。
**N1 判据已按框架源码改写**：`devInitCheck :-19` 只能由「服务缺席」得到，而声明了却不注册会因 `AServiceManager_waitForService`（无超时）卡住开机 ⇒
N1 新口径 = 停桩后 `No Sensors on the device` + 0 事件 + 宿主计数不增（PITFALLS #921、`reports/sensors-r94-20261213.md` §5）。

```sh
# 桩（设备 host = root@192.168.7.1，system unit）
ssh root@192.168.7.1 'install -m0755 -' < host-stub/droidloom-sensors-stub.py   # 或 scp 到 /usr/local/bin/ 再 chmod 0755
scp host-stub/droidloom-sensors-stub.service root@192.168.7.1:/etc/systemd/system/
ssh root@192.168.7.1 'systemctl daemon-reload && systemctl enable --now droidloom-sensors-stub'
ssh root@192.168.7.1 'systemctl is-enabled droidloom-sensors-stub; systemctl is-active droidloom-sensors-stub; ls -ld /var/lib/droidloom-sensors'
#   ⇒ enabled / active / drwxrwxr-x xuqianhui1001（**必须 0775**，PITFALLS #924）
# HAL + 镜像
./build-hoststub.sh   # ⇒ out-hoststub/android.hardware.sensors-service（sha 922979a0…2de00）
PAYLOAD=$PWD/payload-hoststub ./repack.sh <64代 vendor.raw.img> <out.img>
./narrow-decl.sh <out.img> <out-narrow.img>            # 5 → 3 条 sensor feature（断言 1 删 1 增）
IMG=<out-narrow.img> REMOTE_IMG=/usr/lib/droidloom/images/images/vendor-r95-sensors-narrow.img ./deploy.sh deploy
python3 enable-sensors-projection.py /etc/droidloom/cell.json   # 投影缺失 ⇒ HAL 列表为空（r95 第一次部署的真因）
```

> 部署后**必核**（L0 一致性）：`pm list features | grep -c 'android.hardware.sensor\.'` 与 `dumpsys sensorservice | grep -o 'Total [0-9]* h/w sensors'` 必须相等（现役 = 3 == 3）。

## 3. 复跑（主机侧）

```sh
# 0) 依赖：AOSP 稀疏源 + NDK r28c（$HOME/android-dev/sdk/ndk/28.2.13676358）
./fetch-aosp.sh
./devlibs.sh                                   # 拉设备侧 .so 到 sysroot/（只读）
./gen-aidl.sh && ./build.sh                    # ⇒ out/android.hardware.sensors-service
sha256sum out/android.hardware.sensors-service # 期望 32f5c0c9…d9e97（同源可复现，已验证两次同 sha）

# 1) 重打镜像（基础镜像 = 设备现役 64 代，sha eb0551fe…a2a3）
BASE=$HOME/elden-cache/…/vendor.raw.img ./repack.sh   # ⇒ vendor-r94-sensors.img（faa50174…bba）
# 2) 部署 + 判据 / 回滚
./deploy.sh deploy     # 上传 → 改 cell.json → 真重启 → L1/L2/L3
./deploy.sh check      # 只跑判据
./deploy.sh rollback   # 恢复 /etc/droidloom/cell.json.r94-baseline + 重启
```

## 4. 判据（r94 实测值，详见报告）

| # | 判据 | 基线（原镜像） | 探针镜像 |
|---|---|---|---|
| L1 | `dumpsys sensorservice \| head -3` | `No Sensors on the device` / `devInitCheck : -19` | **10 h/w sensors**（无 `devInitCheck` 行 = 0） |
| L2 | `service list \| grep android.hardware.sensors` | 0 | **1**（`android.hardware.sensors.ISensors/default`） |
| L3-a | Sensor List | 空 | **10 条**（accel/gyro/ambient/pressure/mag/light/prox/…） |
| L3-c | Recent Sensor events（6 s 两采样） | 0 | **事件按 ~15 Hz 增长**（`ts` 步长 66.7 ms，`0.00,0.00,9.80`） |
| 回归 | 相机台数 / 主机 failed units | — | **1 / 0** |

## 4b. r95 收尾（已全部落地，2026-12-13；21:5x 只读复核通过）

| 项 | 状态 | 读数 |
|---|---|---|
| 声明面收窄 | **已上机** | `payload/app-compatibility.xml`（5 → 3 条，去 `gyroscope`/`compass`）+ `narrow-decl.sh` ⇒ `vendor-r95-sensors-narrow.img`（sha `30e25dda…`，树 diff 恰好 1 改：`/etc/permissions/android.hardware.droidloom_app_compatibility.xml` 3030→2997 B）；`pm list features \| grep sensor` = **3** |
| 桩持久化 | **已做** | user unit → system unit（`StateDirectory` + `StateDirectoryMode=0775` + `Restart=on-failure` + `enabled`）；**坑 = `PITFALLS #924`**（0770 会让 cell 内 `system` 进不去目录）。持久化口径 = **稳定投影目录**，未接 droidloom `devices` 端点（T131 §5b B7） |
| 投影入口 | **已固化** | `enable-sensors-projection.py <cell.json> [--check]` 幂等；cell.json sha `4cb7a14e…` |
| 上机验收 | **已做（21:04–21:13）** | `Total 3 h/w sensors, 3 running` + 事件段在 + 桩 `client connected`；回滚 = `./deploy.sh rollback`（恢复 `cell.json.r94-baseline` + 真重启，`PITFALLS #920`） |
| 设备清理 | **已做** | `/var/lib/droidloom-sensors/hello.txt`（r94 残留）已删，只剩桩的 `sensors.sock` |
| 跨重启 | **未验** | unit 已 enabled、目录由 systemd 建，但没真重启过整机 ⇒ 下次计划内重启（H14）顺带核 |

## 5. 下一步（诚实边界）

1. **跨重启验证**（唯一未验项）：整机重启后核 `systemctl is-active droidloom-sensors-stub` + cell 内 3 台传感器（与 H14 同批）。
2. **正统端点（可选、非阻塞）**：把「稳定投影目录」换成 droidloom `devices` 端点（协议块 112–127 + `Endpoint::Sensors` + `sensors.rs` + socket 一条 + supervisor 白名单），
   形状 = `reports/sensors-path-r93-20261213.md` §1.5 B-i；代价 = 改 `~/y700-elden/droidloom/external/src/droidloom` Rust 侧 + 重编，属上游 PR 面。
3. **上游化**：本件形状 = 「镜像 5 件 + 自编 HAL」，可作为 droidloom 上游 PR 的实物依据（`Android.bp` 需要加 `rust_binary`/`cc_binary`）。
4. **参考实现版（10 台合成）的定位 = 离线探针件**：不部署、不作验收基线；用途见 `TASKS/next/T131.md`「r95 裁决」。
