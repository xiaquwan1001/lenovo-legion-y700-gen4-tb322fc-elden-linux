# 平板现态检查与「恢复历史最优」尝试（2026-12-19 19:2x–19:4x CST）

> 角色：physical-exec（L1）。性质：只读探测 + 一次收敛尝试（幂等入口 `phosh/scripts/deploy-desktop-shell.sh`）+ 设备失联事故记录。
> 证据落盘：`reports/artifacts/device-state-check-20261219/`（逐条命令原始输出）、`backup/device-root-pre-converge-20261219/`（改前备份）。

## 0. 结论（数字先行）

- **设备在 19:20–19:24 实测**：Linux 在线（SSH 通），内核 **`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`**，`boot_b` sha **`d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`**（= vk212 签名件，**与历史最优一致**）；
  根 = **Debian forky/sid**（`/dev/sda17` 189G，已用 **3.0G / 2%**，**959** 包）；桌面最小态已起（`greetd=active`、`phoc=1`/`phosh=1`/`phosh-osk-stevia=1`、`/dev/dri/card0`+`renderD128`+`/dev/fb0`、`/dev/video*`=19、THP=`[always]`、tainted=0、截图 643,082 B）。
- **与历史最优（2026-12-16 vk212 全量桌面态）差异**：`systemctl --failed` **8**（最优 0）；`device-regression --quick` **5P/3F/2S**（最优 **8P/0F/2S**）；`deploy-desktop-shell.sh --check` **MISS=56**（最优 **0**）；`mobian-daily-baseline --check` **未跑**（设备上无该脚本，主机入口未跑）。
- **尝试恢复**：先取改前备份（1,250,694 B / sha `7643aa41…` / 1631 条），再跑幂等入口 `phosh/scripts/deploy-desktop-shell.sh`；
  **未改到设备** —— 第 2 步 `apt-get install dbus-x11` **下载失败**（`连接失败 [IP: 202.38.95.110 80]`），脚本在 900 s 超时（rc=124）被打断。
- **设备随后失联（超预期，已停手保现场）**：宿主内核 **19:39:14** 记 `usb 1-11.2: USB disconnect, device number 60`（`cdc_ncm … unregister`），之后
  `lsusb` 无 `1d6b:0104`（TB322FC mainline）、无 `/dev/ttyACM*`、`ssh 192.168.7.1` 超时、`device-ctl who` = **SSH 不通**；到 **19:42:41** 仍无重新枚举。
  **原因未证实**（宿主侧无 USB 过流/错误日志；设备侧日志不可取）。恢复需**用户物理动作**（见 §5）。

## 1. 历史最优定义（实测证据指针，不凭印象）

判据集（2026-12-16 13:2x 实测，`DEVICE/README.md` §1.1 顶部「历史现态 2026-12-16」条）：

| 项 | 值 | 证据指针 |
|---|---|---|
| 在机内核 | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212） | `DEVICE/README.md` §1.1（12-16 条）；`versions/phosh-inservice-manifest-20261219.tsv` |
| `boot_b` sha | `d7265948…e46b41` | 同上；回滚件 `out/denial-step2-20261219/boot_b-rollback-vk212.img` |
| `systemctl --failed` | 0 | `reports/abrupt-reset-adsp-remote-heap-thp-20261216.md` §8 |
| `device-regression --quick` | **8P/0F/2S** | 同上 |
| 桌面/外设 | phoc/phosh/stevia=1；droidloomd active；音频卡/renderD128/19 video；THP=[always]；tainted=0 | 同上 |
| 收敛门（回切验收口径） | `deploy-desktop-shell.sh --check` MISS=0；`mobian-daily-baseline.sh --check` MISS=0；`zero-to-desktop-check.sh` rc=0；`check-doctor.sh` FAIL=0；`--quick` 8P/0F/2S；`--failed`=0 | `reports/phosh-mobian-return-prep-20261219.md` §2.4 |

## 2. 现态逐项探测（19:20–19:24 实测）

原始输出：`reports/artifacts/device-state-check-20261219/probe{1,2,3}.txt`、`quick-regression.txt`、`deploy-desktop-check.txt`；
回归日志目录 `out/device-regression/20261219-192044/`。

| 项 | 现态实测 | 历史最优 | 差 |
|---|---|---|---|
| SSH/在机 | `ssh elden-root` 通；uptime 11 min（boot ~19:09） | 通 | ✓ |
| 内核 | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` | 同 | ✓ |
| `/lib/modules` | 单一目录 `7.4.0-rc6-…g0c176e8fd5eb`（与 UTS 一致） | 同 UTS 全套 | ✓ |
| 槽 | cmdline `androidboot.slot_suffix=_b`；`boot_b` sha `d7265948…e46b41` | `_b` / `d7265948…` | ✓ |
| 根 | Debian **forky/sid**，959 包，`/dev/sda17` 189G/3.0G | trixie 基线全量桌面 | ✗（新根，待收敛） |
| phosh/phoc/stevia 版本 | `phosh 0.59.0-1+b1` / `phoc 0.59.0-1` / `phosh-osk-stevia 0.59.0-1`（sid 官方件） | fork 件 `elden8` / phoc r119 / stevia D5 / PMS T138（trixie 期） | ✗（未覆盖 fork 件；`phosh-mobile-settings` 未装） |
| `systemctl --failed` | **8**：`ab-mark-successful` `abl-dump` `elden-crash-rotate` `elden-resource-sample` `elden-sensorproxy-sync` `elden-time-baseline` `kdump-load` `net-up` | 0 | ✗ |
| 桌面进程 | greetd active；phoc=1 phosh=1 stevia=1 | 同 | ✓ |
| DRM/GPU | `/dev/dri/card0` + `renderD128` + `/dev/fb0`；systemd-udevd active；DPU 聚合 bound | 同 | ✓ |
| 截图 / a11y | grab 643,082 B；a11y 动作节点 19 | PASS | ✓ |
| `--quick` | **5P/3F/2S**（FAIL：failed-units 8 / windows「缺 wlrctl」/ topbar-color 竖屏 (952,20)=(38,69,88) 不符两标定态） | 8P/0F/2S | ✗ |
| `--failed`/video/THP/tainted | 8 / 19 / `[always]` / 0 | 0 / 19 / `[always]` / 0 | 仅 failed ✗ |
| 音频 | `deploy --check` §10：MISS 2 件，Sink 只有 `35. Dummy Output` | 声卡 `sm8750 - Lenovo-Y700-Gen4` + `pw-play` rc=0 | ✗ |
| 触觉 | §11 MISS（haptics 节点 2，ffrumble=0） | 两侧马达可震 | ✗ |
| 传感器 | §19/§20 MISS：`elden-sensorproxy-sync.service` 缺、`elden-sensorspd` SubState=dead、`HasAccelerometer=?` | active + true | ✗ |
| 网络 | wlan0 默认路由 `via 202.141.189.1 src 202.141.189.213`；**apt 到 `mirrors.ustc.edu.cn` 下载 TCP 连接失败**（DNS 已解析 202.38.95.110） | 出网正常 | ✗ |
| 其他门（`deploy --check` MISS=56） | 缺包 dbus-x11/xwayland/lisgd/gir1.2-gtk-4.0(gir1.2-adw-1)/python3-gi-cairo/pms；缺件 time-sync、usb0-host-route、gpu-devfreq、RIME 3 项、wm close XF86Back、uinput-back、charge-icl-fix+udev 规则、elden-wake 4 项、apk_install.py、voice/kbd-settings/PMS/vosk 段、droidloom-cell-net selftest 红（主机侧） | MISS=0 | ✗ |
| 其它 | `/var/lib/elden` 不存在；无 droidloom；`xuqianhui1001` 无主机公钥（`ssh elden` 会被拒，`sudo -n` 通） | 齐全 | ✗ |

## 3. 本轮已做动作 + 验证输出

1. **改前备份（主机侧留档，可回退锚点）**：`backup/device-root-pre-converge-20261219/`
   - `pre-deploy-state.tar.zst` **1,250,694 B**，sha256 **`7643aa4117920a9579ecbaa949e79a83a9062face69605a6df1c55eaffb54ee1`**，`tar -t` **1631 条**（`/etc` `/usr/local` `/home/xuqianhui1001`）
   - `dpkg-selections.txt` **960 行**（改前 959 包的完整清单）
   - 回退：设备侧解开该 tar 覆盖同名路径即可（本轮没有成功写设备，实际无需回滚）。
2. **尝试收敛**：`bash phosh/scripts/deploy-desktop-shell.sh`（幂等入口，900 s 超时）
   - 日志 `reports/artifacts/device-state-check-20261219/deploy-desktop-apply.txt`：第 1 步可达性通过；第 2 步 **`MISS dbus-x11 安装失败（/tmp/apt-dbus-x11.log）`** —— 原因为
     `忽略:1 http://mirrors.ustc.edu.cn/debian sid/main arm64 dbus-x11 … 连接失败 [IP: 202.38.95.110 80]`
   - 脚本在 `apt-get install xwayland` 处卡住，宿主 `timeout` 到点返回 **rc=124**；设备侧那个 apt 进程当时**仍在跑**（pid 32511/32526）。
   - **本轮未成功写入任何设备文件**（下载失败 ⇒ 无包安装）；设备上只多出 `/tmp/apt-*.log`。

## 4. ⚠ 设备失联事故（超预期，已停手）

| 时点（宿主 CST） | 事件 | 读数 |
|---|---|---|
| 19:09:18 | 设备 USB 枚举（`1d6b:0104` TB322FC mainline，`enx021e5eede102` + `ttyACM0/1`） | 与设备 boot ~19:09 一致 |
| 19:20–19:24 | 只读探测（§2）+ 取备份 + 跑 `deploy-desktop-shell.sh` | 见 §3 |
| 19:39:0x | 宿主 `timeout` 收掉脚本（rc=124） | 设备侧 apt 进程仍在 |
| **19:39:14** | 宿主内核：`usb 1-11.2: USB disconnect, device number 60` + `cdc_ncm … unregister` | 之后**无重新枚举** |
| 19:41–19:42:41 | `lsusb` 无 `18d1/05c6/1d6b:0104`；`/dev/ttyACM*` 无；`ssh 192.168.7.1` 超时；`device/scripts/device-ctl who` = **SSH 不通** | 设备不可达 |

- **未证实**：是设备断电/过热断电、内核 panic（cmdline 有 `panic=15`）后未起 USB、还是别的。宿主侧无 USB 错误/过流日志；设备侧日志取不到。
- **切口对照**：设备在 19:09 冷起（uptime 11 min @19:20）；19:39 正好是启动后 30 min。**没有文档证据**表明 30 min 有定时器/看门狗（`q28-boot-watchdog.service` 上一条会话记录为 masked）。
- **未做**：不改 `boot_b`/GPT、不重试 SSH 轮询、不进 EDL/fastboot（无 USB 设备枚举；`fastboot devices` 空）。

## 5. 需用户物理操作（agent 无法代做）

1. **看屏幕**：若黑屏/无反应 → **长按电源键 10 s 断电**；等 3 s。
2. **正常开机**：按电源键 → 预期 **~25 s 后** USB-NCM 枚举（宿主 `lsusb` 见 `1d6b:0104 TB322FC mainline`，`/dev/ttyACM0` 出现），`ssh elden-root` 回；`uname -r` 应为 `7.4.0-rc6-…g0c176e8fd5eb`、`boot_b` sha `d7265948…e46b41`（vk212 未动）。
3. **若仍无 USB/SSH**：长按电源 10 s 断电 → **音量下 + 电源** 进 fastboot（预期：屏显 fastboot 图标；宿主 `fastboot devices` 见 `HA2EXB0E`），告我进 fastboot 即可停。
4. 若开机后在桌面但 SSH 不通：确认 USB-C 线插牢（宿主 `ip -br a` 应出现 NCM 口），或有终端时跑 `sudo scripts/ncm-host-up.sh`。

## 6. 建议下一步（设备回网后，按序）

1. 先只读复核：`device/scripts/device-ctl who` + `uname -r` + `sha256sum /dev/disk/by-partlabel/boot_b` + `systemctl --failed --no-legend | wc -l`（确认 §2 的 8 个 failed 与 root 状态未变）。
2. **先修设备出网**（`apt` 到 `mirrors.ustc.edu.cn:80` 连接失败 = 当前收敛的最大阻塞）：查 `curl -v http://mirrors.ustc.edu.cn/...`、`ip r`、MTU（PITFALLS #49 手机热点 PMTU 黑洞）、AP 是否需认证。
3. 网络通后按既有幂等入口收敛：`device/scripts/mobian-daily-baseline.sh`（检查/装 P0/P1）→ `bash phosh/scripts/deploy-desktop-shell.sh`（MISS→0）→ `bash device/scripts/zero-to-desktop-check.sh` → `device/scripts/device-regression.sh --quick`（目标 8P/0F/2S）+ `systemctl --failed`=0。
4. **fork 件口径需用户裁**：历史最优的在役 5 件（phosh `elden8` / phoc r119 / stevia D5 / PMS T138）是 **trixie 期**构建，现根是 **sid**（官方 0.59.0-1 蛋已能起桌面）。是否强行 `dpkg-divert` 覆盖 fork 件（需先验依赖 ABI），还是以 sid 官方件为新基线，留给总管/用户裁决（本报告不代决）。
5. `~/elden-cache/models/voice-20261130/` 语音模型与 `out/tools/uinput-back` 等主机资产在（`deploy` 会用到），无需重造。
6. 新报告引用：本文件须由 `DEVICE/README.md` 或 `TASKS/README.md` 指针链过去（孤儿门 §33），由总管收口。

## 7. 本轮改动文件 / git 状态

- 新增（未入库，L1 留待总管收口）：`reports/device-state-check-restore-20261219.md`、`reports/artifacts/device-state-check-20261219/*`（7 个日志）、`backup/device-root-pre-converge-20261219/{pre-deploy-state.tar.zst,.sha256,dpkg-selections.txt}`、（设备侧不可取）
- **未改** `DEVICE/` `TASKS/` `INDEX.md` `PITFALLS/` 等 SSOT；**未改** 任何脚本。
- 工作树里其它 dirty（`.pi/plans/*` 删除、`.pi/skills/*`、`PITFALLS/sessions/15-*` 等）= 并行 worker 的清理 lane（非本轮我所致），未触碰。
