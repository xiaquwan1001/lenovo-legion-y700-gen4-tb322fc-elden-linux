# Denial Mobile 传感器 / 自动旋转（lane S）— 2026-12-18

> 设备：TB322FC/elden，`root@192.168.7.1`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，
> 根 = Denial Mobile（Debian trixie，denial 0.7.4）。全程 `scripts/device-lock.sh` 持锁 + `timeout -k`；
> 未改 Mesa / `/etc/denial/session.conf` / greetd / 显示会话；idle suspend 未动。
> 原始日志全部在 `out/denial-sensors-20261218/`。

## 0. 结论

| 项 | 结果 |
|---|---|
| `iio-sensor-proxy` D-Bus 三属性 | **HasAccelerometer / HasAmbientLight / HasProximity = true** ✅ |
| SSC 真数据 | **`ssccli --sensor accelerometer` 连续出值**（X≈-0.04，Y≈-1.4，Z≈-9.5 m/s²；`samples=199`/8 s） ✅ |
| `elden-sensorspd`（hexagonrpcd-patched attach） | **active (running)**，`NRestarts=0`；attach 后**无** DIR 写失败；overlay 落 4 个文件 ✅ |
| 防回滚 | `/etc/apt/preferences.d/elden-iio-sensor-proxy.pref` 在位 + `apt-mark hold` 3 包；`scripts/deploy-ssc-sensors.sh --check` = **ALL-PASS 14/14** ✅ |
| 安全态 | `hexagonrpcd` / `hexagonrpcd-adsp-sensorspd` 仍 **masked**；`systemctl --failed` = **0** ✅ |
| 自动旋转（端到端） | **未证实**：Denial 回退路径 `net.hadess.SensorProxy` 数据面已通；但用户设置 `rotationLock={"enabled":true,"orientation":0}`（旋转锁开），且**无物理旋转动作**；steinerd 未装（可选） → 见 §5 |

**本轮的关键新发现（根因）**：上一段部署的 `/var/lib/hrpcd-root/sensors/registry` **多套了一层 `registry/`**
（实际文件在 `sensors/registry/registry/DIR` + 343 文件）。hexagonrpcd 0.5.0 的 `rpcd_builder.c` 把 DSP 路径
`/mnt/vendor/persist/sensors/registry/registry` 映射到 `-R/<R>/sensors/registry/` ——所以必须是**扁平**
`<R>/sensors/registry/DIR`。嵌套布局下 DSP 读不到 registry 条目、且第一次写 `.../registry/registry/DIR` 走
`hexagonfs_openat_write` 时 copy-up 找不到源 ⇒ `open(O_CREAT)` 父目录不存在 ⇒ `No such file or directory`
⇒ overlay 0 文件 ⇒ DSP 放弃 registry 重建 ⇒ SSC 只留 `registry` 传感器、`accel/ambient_light/proximity/gyro/mag/rotv`
全 `No ... sensor available` ⇒ `iio-sensor-proxy` 报 `No sensors or missing kernel drivers`。
**拍平后一次 attach 即全绿。**

## 1. 现状（开工时，只读）

- `out/denial-sensors-20261218/pre-install-baseline-2.log`：`elden-sensorspd` disabled/inactive；`iio-sensor-proxy` inactive；
  `hexagonrpcd` masked；`/var/lib/hrpcd-root` 在（config 139 / registry 345）；`60-hexagonrpcd-elden.rules`（fastrpc 0660）+
  `81-libssc-elden.rules` 在位，`udevadm` 两属性已打；qrtr svc 400 在；`/dev/fastrpc-adsp` fastrpc:fastrpc 0660；
  `/usr/local/bin/hexagonrpcd-patched` sha256 `55ac86a0…` = 主机 `out/.../build/hexagonrpcd-patched.static` 逐字节一致；
  `elden-sensorspd.service`（Type=simple，User=fastrpc，`ExecStart=/usr/local/sbin/elden-sensorspd-start` → `-R /var/lib/hrpcd-root/ -O /var/lib/hexagonrpc`）在位。
- 本 boot（`7f0507d0…`）从未 attach（`journalctl -u elden-sensorspd` 无条目、无 `/tmp/attach.log`）。
- `apt`：`iio-sensor-proxy 3.9-1`、`libssc2 0.4.4-2.1`、`libssc-bin 0.4.4-2.1`；**无** pin 文件、`apt-mark showhold` 空。

## 2. 步骤（串行，命令+输出均落盘）

1. **本 boot 首次 attach（22:52:44）** — `systemctl start elden-sensorspd`（`out/.../start-sensorspd.log`）：
   `active (running)`、PID 86221、`NRestarts=0`、无 `Could not register ADSP default listener`。
   但日志出现 `Could not open /mnt/vendor/persist/sensors/registry/registry/DIR for writing: No such file or directory`；
   `find /var/lib/hexagonrpc -type f` = 0；`iio-sensor-proxy` 起后立刻 `No sensors or missing kernel drivers for the sensors. Exiting`；
   `ssccli` 报 `Unable to initialize accelerometer sensor: UNKNOWN`。
2. **定位** — `G_MESSAGES_DEBUG=all ssccli`（`ssccli-debug-all.log`）：SSC 回 `'registry' sensor available` 但
   `No 'accel' / 'ambient_light' / 'proximity' / 'gyro' / 'mag' / 'rotv' sensor available`（6/6 全无）。
   用**同一份源码**在主机侧编译最小探针（`out/.../hosttest/test-map.c`，调 `construct_root_dir` + `hexagonfs_openat[_write]`）：
   - **FLAT** 树（DIR 在 `sensors/registry/DIR`）：`open(DIR)=1`、`open_write(DIR)=1`，overlay 自动生成
     `mnt/vendor/persist/sensors/registry/{sns_reg_version,parsed_file_list.csv,registry/DIR}`；
   - **NESTED** 树（DIR 在 `sensors/registry/registry/DIR`，= 上一段部署态）：`open(DIR)=-2`、`open_write(DIR)=-2`。
   ⇒ 与设备日志逐字吻合。
3. **修树（持锁，先备份）** — `out/.../fix-tree-flat.log`：`cp -a /var/lib/hrpcd-root /var/lib/hrpcd-root.bak-20261218`；
   `mv sensors/registry/registry/* sensors/registry/ && rmdir sensors/registry/registry`；结果
   `count_top=345 subdirs_left=0`、`DIR=3 B`、`sns_reg_version="version=1"`、fastrpc 可读（`verify-tree-flat.log`）。
4. **计划内 reboot（一次）** — 同 boot 只能 attach 一次（PITFALLS #741），故 `systemctl stop elden-sensorspd; sync; systemctl reboot`
   （`reboot-issue.log`）。SSH ~14 s 回来（`post-reboot-state.log`）：新 `boot_id=b0761d91-a609-4b9f-9c34-a798cd753c49`
   （23:01:30 起）、`failed=0`、greetd active、deniald 在跑、两 rproc running、dmesg 无 ADSP 报错。
5. **重新 attach（23:01:55）** — `systemctl start elden-sensorspd`（`postboot-attach.log`）：PID 3867 fastrpc、`active`、
   `NRestarts=0`；**无** DIR 写失败日志；overlay 出现 4 个文件（与 11-27 工作态同形）：
   `cam_registry_dump.txt 18628 B`、`fstempfile 6851 B`、`sns_reg_version 9 B`、`registry/DIR 3 B`。
   同刻 `elden-sensorproxy-sync`（enabled）自动 `ready after 10s (HasAccelerometer=true)` 并 restart 代理一次。
6. **验收** — `out/.../verify-sensors.log` + `out/.../verify-script.log`：三属性 true、ssccli accel 出值、
   `scripts/denial-sensors-verify.sh` **ALL-PASS**。
7. **防回滚** — `out/.../pin-hold.log`：`device-ctl put` 写 pin 文件（sha `231c8045…`，63 B）；
   `apt-mark hold iio-sensor-proxy libssc2 libssc-bin`；`apt-cache policy iio-sensor-proxy` = **3.9-1 优先级 1001**（3.7-3 = 500）；
   `TARGET=root@192.168.7.1 bash scripts/deploy-ssc-sensors.sh --check` = **ALL-PASS**（`deploy-ssc-check.log`）。
8. **持久化** — `systemctl enable elden-sensorspd`（`final-state.log`；创建 multi-user.wants 链接；**不碰** hexagonrpcd*）。
   同轮清理了调试期临时文件 `/tmp/ms*.log /tmp/proxy-debug.log`。

## 3. 原始读数（代表）

```
# 三属性（verify-sensors.log）
HasAccelerometer = b true
HasAmbientLight  = b true
HasProximity     = b true

# ssccli（verify-sensors.log）
Accelerometer sensor measurement: X=0.043096 Y=-1.331176 Z=-9.504981 m/s²
Accelerometer sensor measurement: X=0.038307 Y=-1.331176 Z=-9.509769 m/s²

# 服务（final-state.log）
elden-sensorspd active=enabled      iio-sensor-proxy active=enabled(static)
hexagonrpcd masked (inactive)       hexagonrpcd-adsp-sensorspd masked (inactive)
greetd active                       ssc-udp-relay active (enabled)
systemctl --failed -> 0             boot_id=b0761d91-a609-4b9f-9c34-a798cd753c49

# overlay（final-state.log）
18628 /var/lib/hexagonrpc/mnt/vendor/persist/sensors/cam_registry_dump.txt
6851  /var/lib/hexagonrpc/mnt/vendor/persist/sensors/registry/fstempfile
9     /var/lib/hexagonrpc/mnt/vendor/persist/sensors/registry/sns_reg_version
3     /var/lib/hexagonrpc/mnt/vendor/persist/sensors/registry/registry/DIR

# 体检矩阵（deploy-ssc-check.log）= ALL-PASS
PASS hexagonrpcd masked / 3 pkg / libssc.so.2 / qrtr-svc-400 / udev 3 项
PASS HasAccelerometer / HasAmbientLight / HasProximity = b true
PASS apt-pin 在位 / apt-hold hold 数=3
```

## 4. 改动清单与回退

### 设备侧（本轮）

| 改动 | 值 | 回退 |
|---|---|---|
| `/var/lib/hrpcd-root/sensors/registry` 拍平 | 345 文件（DIR+342+`sns_reg_version`+`parsed_file_list.csv`），无子目录 | 用备份还原：`rm -rf /var/lib/hrpcd-root/sensors/registry && cp -a /var/lib/hrpcd-root.bak-20261218/sensors/registry /var/lib/hrpcd-root/sensors/` |
| 树备份 | `/var/lib/hrpcd-root.bak-20261218`（~600 KB） | `rm -rf /var/lib/hrpcd-root.bak-20261218`（确认无需回退后） |
| `/etc/apt/preferences.d/elden-iio-sensor-proxy.pref` | 63 B，sha `231c8045…`（`Pin: version 3.9*` / `Pin-Priority: 1001`） | `rm -f /etc/apt/preferences.d/elden-iio-sensor-proxy.pref` |
| `apt-mark hold iio-sensor-proxy libssc2 libssc-bin` | 3 包 | `apt-mark unhold iio-sensor-proxy libssc2 libssc-bin` |
| `systemctl enable elden-sensorspd` | multi-user.target.wants 软链 | `systemctl disable elden-sensorspd` |
| 重启设备一次 | boot_id `7f0507d0…` → `b0761d91…` | —（无持久副作用） |
| 调试期瞬时操作 | 起/停 `iio-sensor-proxy`、`ssc-udp-relay`（已恢复 active）；`/tmp/ms*.log`、`/tmp/proxy-debug.log` 已删 | 无残留 |

### 整栈卸载（设备侧，如用户要完全撤回传感器栈）

```sh
systemctl disable --now elden-sensorspd
systemctl stop iio-sensor-proxy
apt-mark unhold iio-sensor-proxy libssc2 libssc-bin
rm -f /etc/apt/preferences.d/elden-iio-sensor-proxy.pref
rm -f /etc/udev/rules.d/60-hexagonrpcd-elden.rules
udevadm control --reload-rules && udevadm trigger --subsystem-match=misc
rm -rf /var/lib/hrpcd-root /var/lib/hrpcd-root.bak-20261218 /var/lib/hexagonrpc
rm -f /usr/local/bin/hexagonrpcd-patched /usr/local/sbin/elden-sensorspd-start /usr/local/sbin/elden-sensorproxy-sync.sh
# 可选：dpkg -r libssc-bin libssc2 iio-sensor-proxy（并 apt-get install iio-sensor-proxy=3.7-3 恢复原包）
```

> 注：**不要** `systemctl unmask hexagonrpcd*`（PITFALLS #732/#692）；本栈只用 `/usr/local/bin/hexagonrpcd-patched`。

### 主机侧（仓库）

- 新增 `archive/20261219-denial-line/denial-sensors-20261218.md`（本文件）
- 新增 `scripts/denial-sensors-verify.sh`（只读验收，11 项 ALL-PASS）
- 产物/日志 `out/denial-sensors-20261218/**`（含 `hosttest/test-map.c` 布局判据探针、`build/hexagonrpcd-patched.*`、
  `stage/elden-iio-sensor-proxy.pref`、全部 `.log` 与设备侧 `remote-*.sh`）
- 未写 `TASKS/INDEX/PITFALLS/versions/README`，未改 `packaging/`，未发上游。

## 5. 自动旋转：Denial 旋转路径的事实与缺口

已核实（只读）：

- **路径**（`archive/20261219-denial-line/denial-ecosystem-findings-20261218.md` §2.2，Denial v0.7.4 源码级）：
  `compositor/src/bin/deniald/system_sensor.rs` 先试 `org.steinerd`（`org.steinerd.Sensors1`），**缺失时回退
  `net.hadess.SensorProxy`（iio-sensor-proxy）**；`orientation_sensor.rs` 用 `ClaimAccelerometer` / `AccelerometerOrientation`。
- **steinerd**：设备上未安装（无 `steiner*` 可执行件/unit，`org.steinerd` 无 owner）⇒ 走回退路径。
- **数据面**：`net.hadess.SensorProxy` 三属性全 true + ssccli 连续出值 ⇒ fallback 输入面**现在可用**。
- **当前用户设置**（`/home/xuqianhui1001/.config/denial/settings.json`）：
  `rotationLock = {"enabled": true, "orientation": 0}` ⇒ **旋转锁当前处于开启（锁定）状态**；
  快捷设置清单含 `builtin:auto_rotate`（settings.json:66）。
- **输出**：`denialctl outputs`（as user）= `DSI-1: active — 1904×3040 @ 165.000 Hz, scale 1.750, position 0,0`（未施加旋转）。

**未证实 / 缺口（不伪造）**：

1. 本机**没有做物理旋转动作**（人手持倾斜/横置），也没有擅自改用户 `rotationLock.enabled=false`／重启 Denial 会话
   （遵守「不碰显示会话」边界）。⇒ 「解锁旋转锁后横置画面是否跟随」**本轮未验证**，需用户操作：
   长按/点快捷设置 `auto_rotate` tile 解锁 → 横置平板观察 `DSI-1` transform/画面。
2. `AccelerometerOrientation/AccelerometerTilt` 读数为 `undefined` 属**已知非判据**（`archive/20261219-reports-old/sensors-ssc-restored-20261127.md` §0、
   `reports/sensor-autorotate-r71-20261209.md`：需客户端 claim + 姿态变化；平放未倾斜时初值即 undefined）。本轮另做过
   `monitor-sensor --accel` 短时 claim 试验，仍为 `undefined`（`claim-probe*.log`），受上面同一条非判据约束，不计为故障。
3. steinerd 是可选升级（Denial `sensors/steinerd`），当前不需要；若要换掉 iio-sensor-proxy 属后续立项。

## 6. 残余风险

- **开机自动 attach 未再复测**：本轮把 `elden-sensorspd` 置为 enabled（unit 自带 `StartLimitBurst=3/300s`、
  `RestartPreventExitStatus=4` 防 ENOSPC 循环；11-27 已真重启验过 enabled 自动 attach），但**本轮没有再重启一次**去验冷启；
  若下次开机后 `elden-sensorspd` 未 active，按 §2 步骤 5 手动 `systemctl start elden-sensorspd` 并查
  `journalctl -b -u elden-sensorspd`。
- **`sns_reg_version`/`parsed_file_list.csv` 读路径**：PR#31 的 `rpcd_builder` 给 `hfs_mkdir("registry", 1, …)`
  只注册了 1 个子项（n_ents=1），DSP 读 `.../registry/sns_reg_version` 仍回 ENOENT（本轮 attach 日志可见两条
  `Could not open /mnt/vendor/persist/sensors/registry/{sns_reg_version,parsed_file_list.csv}`）；**不影响出数**
  （DSP 于是每 boot 重建 registry 到 overlay，overlay 4 文件即其产物）。若要消除该日志/减少每 boot 重建，需改源码把 n_ents 改对并重建二进制。
- **overlay 写为「不截断」语义**（PITFALLS #744）：`fstempfile` 6851 B、`cam_registry_dump.txt` 18628 B 与 11-27 基线一致量级；
  判据仍是「overlay 文件字节数 + 三属性」。
- **调试期间一次计划内 reboot**（无异常复位/ADSP crash；reboot 后 greetd/deniald/SSH 均正常，`--failed`=0，dmesg 无 ADSP 报错）。
  其余 lane 的会话/显示未改，session.conf 保持 V lane 的 `DENIAL_NO_VULKAN=1`。
- 设备侧保留 `/var/lib/hrpcd-root.bak-20261218`（嵌套旧布局备份，~600 KB），确认无需回退后可删。

## 7. 复现命令（最小）

```sh
cd /home/xuqianhui/y700-elden
# 只读验收（11 项）
scripts/device-lock.sh bash -c 'bash scripts/denial-sensors-verify.sh'
# 体检矩阵（14 项）
scripts/device-lock.sh bash -c 'TARGET=root@192.168.7.1 STMO=20 bash scripts/deploy-ssc-sensors.sh --check'
# 直接读数
scripts/device-lock.sh bash -c 'timeout -k 5 60 ssh -o BatchMode=yes root@192.168.7.1 \
  "busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer; \
   timeout -k 3 6 ssccli --sensor accelerometer | head -2; \
   find /var/lib/hexagonrpc -type f -printf \"%s %p\n\""'
# 布局判据（主机侧，无需设备）
gcc -O0 -I out/denial-sensors-20261218/build/src-static/hexagonrpcd -o /tmp/test-map \
  out/denial-sensors-20261218/hosttest/test-map.c \
  out/denial-sensors-20261218/build/src-static/hexagonrpcd/{hexagonfs,hexagonfs_mapped,hexagonfs_virt_dir,rpcd_builder,hexagonfs_plat_subtype_name}.c
```
