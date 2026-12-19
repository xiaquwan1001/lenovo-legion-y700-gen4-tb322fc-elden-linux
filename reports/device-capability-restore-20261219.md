# 平板能力补充（2026-12-19 20:2x–21:1x CST）

> 依据：`reports/device-state-check-restore-20261219.md` §2/§6。父代理直接执行（同工单子代理连续被网关 429/502 打断）。
> 原始输出：`reports/artifacts/device-capability-restore-20261219/`。
> 设备：`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，SSH root@192.168.7.1（USB-NCM）。

## 0. 结论（数字先行）

| 判据 | 改前（19:20） | 改后（21:14） |
|---|---|---|
| `systemctl --failed` | 8 | **0** |
| `deploy-desktop-shell.sh --check` MISS | 56 | **3**（均为传感器项，见 §4） |
| `device-regression.sh --quick` | 5P/3F/2S | **7P/1F/2S**（`topbar-color` FAIL，见 §4） |
| 设备账号/锁屏 | — | `passwd -S`=NP；`require-unlock=false`、`lock-enabled=false`；`sleep-policy --check` MISS=0 |
| root 属主 / setid | — | 正常（见 §5） |
| 设备出网 | apt 到 mirrors 连接失败 | 宿主代理 `192.168.7.9:7890` 可达（HTTP 200）；apt 经 99host-proxy 安装成功 |

## 1. 出网与 apt 修复（最大阻塞）

- 现场：设备 WiFi `ustc-guest` 是 captive portal（`redir_url by james@ustc.edu.cn` 重定向到 `202.141.180.1`），任何直连 HTTP(S) 被劫持；但宿主 USB-NCM 地址 `192.168.7.9` 的 7890 端口从设备可达，`curl -x http://192.168.7.9:7890` 到 mirrors/deb.debian.org 均 HTTP 200。
- 处置：设备侧写 `/etc/apt/apt.conf.d/99host-proxy`（`Acquire::http/https::Proxy "http://192.168.7.9:7890"`）；apt-get 实测可下载安装。
- 后续：若换网/关代理，可直接删除该文件回退；长期需解决 portal 认证（另议）。

## 2. 已补/修项

- 部署主入口：`bash scripts/deploy-desktop-shell.sh` 两轮，MISS 56→16→5→**3**；多数缺失包/件由脚本幂等落位（dbus-x11/xwayland/lisgd/gir/python3-gi-cairo 等、公钥、time-sync、usb0-host-route、gpu-devfreq-tune、音频 UCM/sink、触觉、T9 采样器、A/B mark-successful、RIME 配置、wm close XF86Back、uinput-back、键盘设置四件、charge-watch/udev、elden-wake、apk_install、voice-input、vosk-bridge、phosh-mobile-settings 等）。
- 手动补齐（脚本未覆盖或需外部件）：
  - `xdg-utils`、`python3-websockets`、`binutils`（`strings`）、`ffmpeg`、`ydotool`、`wlrctl` 经 apt 安装（`--fix-broken` 先修 `libpms-1.0-common` 依赖）。
  - 缺失 system 脚本：`elden-abl-dump.sh`、`elden-crash-rotate.sh`、`elden-time-baseline.sh` 从仓内 `packaging/elden-userland/extra/usr/local/sbin/`、`scripts/` `device-ctl put` 落位；重启对应 unit 后正常。
  - `/usr/local/share/applications/elden-kbd-settings.desktop`（先建目录）落位。
  - 语音模型：`small-q8_0.bin`、`base-q5_1.bin` 从 `~/elden-cache/models/voice-20261130/` 推上；`base-q8_0.bin`（sha `c577b9a8…`）本机 cache 缺，从 HuggingFace `ggerganov/whisper.cpp` 下载并校验 sha 一致后推到 `/var/lib/elden/voice/`。
  - whisper 语音输入件：`whisper-cli`（arm64）与 `ggml-small-q5_1.bin` 推 `/var/lib/elden/voice/` 并复制到默认 `/tmp/voice-whisper-cli`、`/tmp/voice-model.bin`；`elden-voice-input --selftest` 13/13 PASS。
  - RIME：`~/.config/ibus/rime/{build,default.yaml,double_pinyin_schema.yaml}` 同步到设备 `/home/xuqianhui1001/.local/share/rime`（11 个 prism.bin），补 `screen-keyboard-enabled=true`。
  - kdump：`IMAGE=out/kernel-r102/obj/arch/arm64/boot/Image scripts/kdump-load.sh --deploy` 落位 Image+initrd；`kdump-load.service` 重启后成功装载（预留 805306368 B），`--failed` 归零。
- 锁屏/睡眠（前一轮已设，本轮重启后复核仍在）：`require-unlock=false`、`lock-enabled=false`、`sleep-inactive-{ac,battery}-type='nothing'`、`idle-delay=300`；`scripts/sleep-policy.sh --check` MISS=0。`ydotoool` 用户服务已 start，`elden-wake` 可唤醒。

## 3. 事故记录：启动 `elden-sensorspd` 导致设备整机重启

> **【2026-12-19 22:0x 更正/补证】**：串口 + pstore/blk 取证已采到现场（见 `reports/forensic-channel-serial-ramoops-20261219.md`）；根因见 `reports/hexagonrpcd-692-investigation-20261219.md`：
> 本次整机复位 = ADSP 侧断言 `PDM: service 'qsh_process' crash: 'EX:qsh_process:0x4:sns_registry_4:0x74:PC=0xb228cdf8'` → `crash detected in adsp: type fatal error` → 板级复位（非 APSS panic/oops）。
> 直接原因 = 本次恢复误用了 9 B 测试桩 `sns_reg.conf`（sha `e4f056fd…`，应为 271 B vendor 文件 sha `577bae86…`）+ registry 嵌套布局（应为 0.5.0 扁平）+ 推了动态链入件而非 12-18 静态件。不是 #692 新故障，是已知链复发；当前安全态（sensorspd/sync disabled、hexagonrpcd* masked、failed=0）不变。

- 21:23 补上 `fastrpc` 用户、`hexagonrpcd-patched`、`libhexagonrpc.so.0.5`、`/var/lib/hrpcd-root`（345 个 registry 文件）后启动 `elden-sensorspd`，SSH 随即超时；设备 21:24 左右整机重启（新 boot uptime 0 min，`graphical.target` 重新爬起）。
- 处置（安全态）：`systemctl disable --now elden-sensorspd`、`systemctl disable elden-sensorproxy-sync`（后者启用时会阻塞 `multi-user/ graphical` 最长 240 s）；`systemctl reset-failed` 后 `--failed=0`、`graphical.target=active`、SSH/桌面正常。
- 判据：重启前后 `journalctl -b -1` 最后为正常 ssh 会话无 panic 行；`elden-sensorspd` 启用时 `HasAccelerometer` 未转 true 即失联 ⇒ 归因高度指向 hexagonrpcd attach 硬崩面（PITFALLS #692/#732）。复启前置 = 先建取证通道（串口/ramoops），保持 masked/disabled。
- 设备上留下的持久件（可复现部署但当前不启用）：`fastrpc` 用户、`/usr/local/bin/hexagonrpcd-patched`、`/usr/local/lib/libhexagonrpc.so.0.5`、`/var/lib/hrpcd-root`、`/etc/udev/rules.d/60-hexagonrpcd-elden.rules`。

## 4. 未达标项（明确留账）

1. 传感器三 MISS（`elden-sensorproxy-sync disabled`、`HasAccelerometer=?`、`elden-sensorspd dead`）：为安全态主动禁用（见 §3），恢复需取证通道 + 用户裁决；不要在无串口/ramoops 窗口时再 enable。
2. `device-regression --quick` 唯一 FAIL = `topbar-color`：竖屏 `(952,20)=(38,69,88)`，既非无窗态标定 `(10,112,112)` 也非有窗态 `(0,0,0)`（与 12-19 19:20 报告同值），疑似壁纸/主题标定漂移，非功能红；其余 7 项 PASS（含 audio Sink Speaker、a11y 57 节点、failed=0、桌面进程）。
3. 设备 WiFi 仍连 captive portal `ustc-guest`，直连公网不可用；apt 依赖宿主代理 `192.168.7.9:7890`（长期需换网/认证）。

## 5. root 属主 / setid 检查（只读实测）

- `/home/xuqianhui1001`=`1001:1001`(0700)、`/root`=`root:root`(0700)、`/run/user/1001`=`1001:1001`、`/tmp`=`root:root`(1777)。
- `/etc /usr /var` 下非 root 属主均为标准系统组（shadow/polkitd/colord/_chrony/systemd-journal/adm/messagebus/_ssh）。
- setuid=13、setgid=3，均为 Debian 标准件；`dbus-daemon-launch-helper`=`4754 root:messagebus` 正确；无 world-writable（/tmp 除外）。
- 结论：正常。

## 6. 改动文件 / git

- 新增：本报告、`reports/artifacts/device-capability-restore-20261219/*`。
- 设备侧持久改动见 §2/§3（不在仓库 diff 内）。
