# PLAN — 第八十七轮（2026-12-12，三 lane：G2 功能面回归 / ATL OpenXR 桩 fail-fast / cell-net 超时加固）

> 依据 = 第八十六轮交接单（`reports/t130-rust-binder-r4-20261212.md`、`reports/g2-open-items-20261212.md`、
> `reports/atl-gap-r86-20261212.md` §4、`reports/droidloom-cellnet-r86-20261212.md` §3「另一条独立小改」）。
> 用户已授权「自行决定派发子代理」。零外发；设备 lane **只读**（不改 `boot_b`、不清数据、不装包）。

## 0 现查基线（L0 本轮现跑）

| 读数 | 值 | 命令 |
|---|---|---|
| 设备 | 在线（Linux），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g06781135fc2d` | `scripts/device-ctl who` |
| cell | `Android is ready` 计数 = **1**（本 boot）、`systemctl --failed` = 0 单元、`adb` 见 `10.177.0.2:5555 device` | `ssh root@192.168.7.1 'journalctl -b \| grep -c "Android is ready"'` |
| 工作区 | clean，HEAD `3846e9c6cd`（已推 `github/main`） | `git status --short` |

## lane 表

| lane | 角色 | 写面（互斥） | gate | 依赖 | 资源 |
|---|---|---|---|---|---|
| **G G2 功能面回归**（L0 自己跑） | physical-readonly | `reports/g2-func-r87-20261212.md`、`out/g2-func-r87/**` | 每项判据必须有原始输出：`/dev/binderfs` 五节点、`service list` 计数、`am start -W` 的 `Status: ok` + `mCurrentFocus`、`pm list features \| grep -ic drm`、`ls /vendor/lib64/mediadrm`、N6 四键、`dumpsys sensorservice`、`dumpsys media.camera`；**零设备写**，整笔持 `scripts/device-lock.sh` | 无 | 设备 10 min 串行 |
| **W1 ATL OpenXR 桩 fail-fast** | worker | `out/atl-gap-r87/**`、`patches-userland/atl-openxr-failfast-20261212/**`、`reports/atl-openxr-failfast-r87-20261212.md`；源树 `out/atl-20261204/src/android_translation_layer/**` 只读（改前先 `cp -a` 到 `out/atl-gap-r87/src/`） | 同一枚 `oculus_vr_gl2hittestOXR.apk` 改后 `atl_rc != 139` 且 `raw/atl.log` 出现 `XR_ERROR_RUNTIME_UNAVAILABLE`；改前读数（`atl_rc=139`，`bionic_xrCreateInstance+581 rip=0x0`）必须作为阴性对照保留 | 无（x86_64 本机构建，需 slots 申请） | slots ─ 4–8 核，≤30 min |
| **W2 cell-net 超时加固** | worker | `scripts/droidloom-cell-net.sh`、`reports/cellnet-timeout-r87-20261212.md` | step 1 的 `adb` 调用套 `timeout`；预算按挂钟（`date +%s`/`SECONDS` 而非迭代计数）；**负例** = 把 adb 换成 `sleep 200` 后脚本仍能在 300 s 内 `[skip]` 退出（`--selftest` 要含这条）；`bash -n` 干净 | 无 | 1 核 |

## 验收口径

- **G**：读数落到报告表格，每行带命令；`Widevine` 判据 = `pm list features` 的 drm 行 + `/vendor/**/mediadrm` 插件 + `service list` 的 drm 服务三处同时取值；Play Integrity **明确写「未验 + 阻塞（GApps/egress/SPIC 三重现场需人放行）」**，不伪造。
- **W1**：必须先证明「改前复现 139」再改；只为 `dlopen`/`dlsym` 失败补错误码，**不改**成功路径语义；构建产物落 `out/atl-gap-r87/`，前缀只作加法（不改 `~/.local/atl-r74-chain`）。
- **W2**：判据是**挂钟**；`--selftest` 必须含负例；不得改变 `[skip]`/`[ok]` 的语义与退出码含义。

## 不派（本轮）

- `versions/**`、`TASKS/**`、`INDEX.md`、`DEVICE/**`：L0 收口时写。
- 任何设备写（`droidloomctl start/stop`、`reset-failed`、装 APK/GApps、`waydroid init`、写 `boot_b`）。
- 外发邮件：日期门按 `out/mail-20261209/CALENDAR.tsv`，本轮零外发。
- cgroup 告警（`blkio EBUSY` / `cpuset EINVAL`）：本轮**只记读数与影响面**，不立项。
