# lane e — phosh 自动旋转失效分层定位（2026-12-09，设备只读）

> 设备：TB322FC/elden，ssh root@192.168.7.1，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`（全程未变），
> boot 起点 2026-12-09 19:00:08。全程 `scripts/device-lock.sh` 持锁、每条命令 `timeout -k` 套壳、零持久写盘
> （探针脚本 scp 到 /tmp 用后已删；唯一瞬时动作 = 19:47:29 一支 12 s 的 root `monitor-sensor` claim，断开即释放）。
> 授权边界：E1/E2 只读；**未 enable/start/restart 任何 hexagonrpcd\***（D22 挂起、#692 硬禁令）、未改内核/DT/udev、未重启任何服务/会话。

## 0. 判词（一页）

**断点在 ④/claim 层（phosh 进程内），不在传感器链。** 自动旋转失效 = **「带 reclaim 补丁的 phosh 在 12-02 被 forky 大刷新降级覆盖」+「本 boot phosh 先于 SSC discovery 就绪，rotation manager 全程从未 ClaimAccelerometer」** 的组合，属 12-02 §2 已登记独立缺陷（mode 卡 OFF / 不 claim，PITFALLS #767 同族）的**复发**——但**不是** 12-02 的 `orientation-lock=true` 根因（本轮实测 = false，未复发）。传感器链①②③全绿：accel 数据真实在流（19:47:29 claim 对照 `Accel sent by driver: 0,-1,9` 连续出数、tilt=face-up、ssccli Z≈-9.5）。

关键新事实：apt history 实锤 **2026-12-02 19:47:20 `apt-get -y -t forky install --allow-downgrades phosh=0.59.0-1+b1 …` 把 `0.59.0-elden1`（含 reclaim 0001/0002 + report-scale 补丁，见 `archive/20261219-reports-old/phosh-059-build-20261129.md`）降级换成 Debian forky 原生件**；`dpkg -V phosh` rc=0、无 divert ⇒ 在跑 `/usr/libexec/phosh` 是原生二进制，reclaim 补丁已丢失。而 phosh 0.59.0 上游 rotation-manager 的 claim 路径要求「claim 时刻 has_accelerometer=true 且 mode=SENSOR」：本 boot phosh 19:00:11 ready，accel discovery 19:00:11 才完成（19:00:14 sync 服务才确认 true）⇒ 原生代码在此竞态窗口内决策后**再无重试/直读**（0001/0002/0003 修的正是这个），进程内 rotation-manager 零 debug 日志、proxy 侧本 boot 唯一一次 ClaimAccelerometer 是我方探针触发 ⇒ phosh 从未 claim ⇒ 不自动旋转。

## E1. 加固脚本定位（用户记忆中的「驱动/服务完整性体检」）

| 判据 | 结果 |
|---|---|
| 脚本 | **`scripts/deploy-ssc-sensors.sh --check`** = 15 项只读体检矩阵（hexagonrpcd 状态、三包版本、libssc ldconfig、qrtr svc400、udev 规则+两属性、D-Bus 三 Has\*、apt pin/hold），文件头注释与 D22 权威指针一致 |
| 命令行 | `TARGET=root@192.168.7.1 bash scripts/deploy-ssc-sensors.sh --check` |
| 其他候选核实 | `scripts/check-doctor.sh` 无传感器节；`scripts/device-regression.sh` 无传感器项（且非纯只读，含 tap）；`RUNBOOK-BRINGUP/` 无该脚本引用 ⇒ 唯一命中 = 上者 |
| 本轮实测 | **13 PASS / 2 FAIL**，rc=1。FAIL 全在**防回滚面**：`/etc/apt/preferences.d/elden-iio-sensor-proxy.pref` 缺 + `apt-mark showhold` 中 iio-sensor-proxy/libssc\* 数=0（应 hold 3）——包本身（3.9-3elden / libssc2 0.4.4-2.1）都在位且工作正常，但 **apt upgrade 会把它们滚回无 SSC 后端的 3.7-3** |
| 输出 | `out/sensor-r71/hardening-check.log` |

## E2. 五层读数（原始输出 = `out/sensor-r71/ro.log` + `ro.log.probe2/3/4` + 追加节）

| 层 | 命令（代表） | 读数 | 判定 |
|---|---|---|---|
| ① 内核/DT | remoteproc state；`ls /dev/fastrpc-adsp`；`qrtr-lookup`；`dmesg` | adsp/cdsp 均 `running`；fastrpc-adsp 在（fastrpc:fastrpc）；svc 400 在册；ssc 报错计数=0 | **PASS** |
| ② 用户态守护 | `systemctl is-active/is-enabled`；udev 规则；`dpkg -l` | `elden-sensorspd`=active（19:00:08 起，NRestarts=0，hexagonrpcd-patched -R 树正常）；`iio-sensor-proxy`=active（3.9-3elden）；`hexagonrpcd`=**masked**（安全态未动）；`81-libssc-elden.rules` 在位；udev 读回 `IIO_SENSOR_PROXY_TYPE` 含 ssc-accel、`ACCEL_MOUNT_MATRIX=-1,0,0; 0,1,0; 0,0,-1`（11-28 终值） | **PASS** |
| ③ D-Bus 面 | `busctl get-property`；claim 对照；`ssccli` | HasAccelerometer/AmbientLight/Proximity 全 **true**；19:47:29 root claim 后 accel 连续出数 `0,-1,9`、Tilt=face-up（释放后缓存）；`ssccli` Z≈-9.52 连续 | **PASS**（代理与数据链完好） |
| ④ phosh 面 | gsettings/dconf；`dpkg -V`；`dpkg-divert`；apt history；proxy 日志 claim 计数 | `orientation-lock`=**false**（dconf 同值；12-02 根因未复发）；`ambient-enabled`=true；phosh **0.59.0-1+b1**（**非**我方 elden1，见 §0）；`dpkg -V` rc=0、无 phosh 二进制 divert ⇒ 原生件；phosh 本 boot **零次 ClaimAccelerometer**，rotation-manager 零 debug 日志（`G_MESSAGES_DEBUG=phosh-rotation-manager` 已在进程 environ 中，`/etc/profile.d/99-phosh-debug.sh`） | **FAIL**（claim 层断） |
| ⑤ 合成器面 | `su xuqianhui1001 … wlr-randr` | DSI-1 enabled，1904x3040@165，**Transform: 270**，scale 3（竖屏正常显示中） | PASS（当前 transform 本身无故障） |

**与 12-02 基线（`archive/20261219-reports-old/triage-20261202.md` §2）逐项对照**：HasAccelerometer true=true；proxy active=true；qrtr svc400 在=在；启动时序（proxy 先于 phosh）=同为 OK；`orientation-lock` 当年 true（根因）⇒ 本年 **false**（未复发）；**当年有 ClaimAccelerometer（MODE_SENSOR 证明）⇒ 本年零 claim** ⇒ **判「新断点」，不是同一处复发**——但新断点是 12-02 已写补丁待根治的**同一独立缺陷家族**（mode/claim 竞态，PITFALLS #767 + #1320 评论），触发方式变为「补丁件被 12-02 forky 刷新降级掉 + 本 boot 竞态窗口命中」。

竞态时序实锤（`ro.log` 追加节）：19:00:09 proxy 起 → 19:00:10 gnome-session/mobi.phosh.Shell 起 → 19:00:11 phosh ready(0.77s) 且 accel discovery 才完成 → 19:00:14 elden-sensorproxy-sync 确认 HasAccelerometer=true（未触发重启，因 proxy 侧已自愈）。上游 v0.59.0 `src/rotation-manager.c`（存档 `out/sensor-r71/phosh-v0.59.0-rotation-manager.c`）：`on_has_accelerometer_changed` 只在 notify 时重估 mode，`set_mode` 读的是 **GDBusProxy 缓存**——与 #767 ③ 同构。

## E3. 处置边界执行情况

- **未做任何设备持久改动**（见「设备改动」= 空）。`orientation-lock` 已是 false，无需复位；udev 规则在位且属性正确，`udevadm reload/trigger` 无必要。
- **未 restart iio-sensor-proxy**：证据显示断点不在 proxy（数据在流、三属性 true），且 #767 实测「重启代理 + 无 reclaim 补丁的 phosh = 会话内永不重 claim」——重启不仅无效反而清掉现有正常 claim。**不满足「断点就在 proxy」的唯一放行条件。**
- 未碰 hexagonrpcd\*（D22 挂起）、未动内核/DT、未重启会话（Q28）。

## 设备改动

本轮**零持久设备改动**。瞬时项（无需回退）：① 19:47:29 一支 12 s `monitor-sensor` root claim（断开自动释放，proxy 无状态残留）；② 探针脚本 /tmp/ro-probe\*-r71.sh 已删净。**若用户放行重建件后需回退**：`apt-mark unhold phosh phosh-common && apt-get install phosh=0.59.0-1+b1 phosh-common=0.59.0-1 && rm -f /usr/libexec/phosh.dpkg-dist 2>/dev/null; dpkg-divert --remove --divert /usr/libexec/phosh.dpkg-dist /usr/libexec/phosh 2>/dev/null; true`（恢复 forky 原生件）。

## 需 user 放行的命令草案（按序，均涉会话/持久面）

1. **零命令先试（无风险，1 秒判定）**：设备上**长按**快捷设置「方向锁定」tile 切到 auto 档（= set_mode(SENSOR)）。若缓存 has_accelerometer 为活值会立即生效（横置画面跟随）；若被静默拒绝 = 缓存陈旧 false，正是 0003 补丁针对的场景 ⇒ 走第 2 步。
2. **持久修复（需重启 phosh 会话，Q28 背光风险自担）**：装回我方补丁件并钉住——
   `scp out/phosh059-stage/phosh_0.59.0_arm64.deb root@192.168.7.1:/tmp/`（sha256 `76de2b55902a33b7eb76715962516edb47b9d66acc19051eeebc7779955d5b8b`，= 0.59.0 + reclaim 0001/0002 + report-scale，`archive/20261219-reports-old/phosh-059-build-20261129.md`）→ 设备 `apt-get install -y --allow-downgrades /tmp/phosh_0.59.0_arm64.deb && apt-mark hold phosh phosh-common` → 重启会话（建议整Reboot 由用户择时）→ 判据：`journalctl -b -u iio-sensor-proxy | grep -c ClaimAccelerometer` ≥1（非探针触发）+ 物理横置画面跟随。
3. **补 0003（直读 Properties.Get，防缓存陈旧拒绝长按）**：0003 只对 0002 树 apply-check 过（12-02 记录），0.59 树重打需重编 —— 建议随第 2 步一起做或另立 lane。
4. **体检矩阵 2 条 FAIL 收口（无会话风险）**：`apt-mark hold iio-sensor-proxy libssc2 libssc-bin` + 恢复 pin 文件（`deploy-ssc-sensors.sh` 装包路径会写），防 apt upgrade 把 SSC 链滚回 3.7-3。

## 产物

- `reports/sensor-autorotate-r71-20261209.md`（本文件）
- `out/sensor-r71/hardening-check.log`（E1 体检矩阵）
- `out/sensor-r71/ro.log`（E2 五层 + 竞态时序 + apt 历史 + 终态回读）
- `out/sensor-r71/ro.log.probe2/3/4`（claim 对照、版本来源、进程/日志深查）
- `out/sensor-r71/ro-probe*.sh`（设备侧探针脚本存档）、`out/sensor-r71/phosh-v0.59.0-rotation-manager.c`（上游判据源码存档）
