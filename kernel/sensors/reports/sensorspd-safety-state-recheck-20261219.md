# sensorspd 安全态与阶段二复验前置 —— 只读复核（2026-12-20 10:29–10:31 CST）

> 角色：researcher（**只读复核**）。范围 = 上一轮留账「`sensorspd` 保持 disabled 安全态、传感器不开机自启；forensic 通道已就绪、复验需用户窗口」的现态核对与阶段二前置盘点。
> 设备：TB322FC/elden，`root@192.168.7.1`（全部 `timeout -k` 包装），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，boot_id `02815c24-d959-4b9d-a554-3d255710f230`，uptime 39912 s @ 设备 2026-12-20 10:29:20 CST。
> 边界：未 enable/disable/start/stop/mask/unmask/reboot/remoteproc；未 sudo；未改脚本/SSOT；未 commit。**唯一设备侧瞬时写**：一条命令里曾把 `sha256sum -c` 输出误重定向到设备 `/tmp/x`，**已 `rm -f` 清除**（无持久改动；此后改用 stdin 管道核对）。宿主 `scripts/forensic-channel.sh --check` 经 device-lock 运行（只读，rc=0）。
> 依据件：`reports/sensorproxy-sync-boot-policy-20261219.md`（§4.4/§5.3/§8）、`reports/hexagonrpcd-692-investigation-20261219.md`（§3/§4、D22）、`reports/forensic-channel-serial-ramoops-20261219.md`、`reports/device-capability-restore-20261219.md`（§3/§4）、`PITFALLS` #732/#741/#744/#772/#773、`TASKS/dim/D22.md`。

---

## 0. 结论（数字先行）

1. **安全态干净**：`systemctl --failed` = **0**；`elden-sensorspd` = **disabled/inactive/dead**、本 boot 无任何 journal 条目；`elden-sensorproxy-sync` = **enabled/inactive/dead**(Result=success, Type=simple, NRestarts=0)；`iio-sensor-proxy` = **static/inactive/dead**(NRestarts=0，bus 上 **无** `net.hadess.SensorProxy`)；`hexagonrpcd`/`hexagonrpcd-adsp-sensorspd` = **masked**；`/etc/systemd/system/*.wants/` 下**无** `elden-sensorspd.service` 链接 ⇒ **无自动 attach 路径**。`multi-user.target`/`graphical.target` 均 **active**。
2. **上一轮 §8 的冷启（S-without）落实结果仍在且正确**：本 boot（串口 `serial open 2026-12-19T23:24:19+08:00` 起，uptime 39912 s）`elden-sensorproxy-sync.sh` 打印 `elden-sensorspd not active - nothing to sync` → `Deactivated successfully`；`systemd-analyze blame | grep sensorproxy` = **none**；`iio-sensor-proxy` 自启后 30 s×4 报 `'registry' sensor unavailable` → `No sensors or missing kernel drivers for the sensors. Exiting` → dead（预期，未 attach）。
3. **4.4 只读前置门：7 项里 6 项绿、1 项不满足（overlay 非空）**：
   - 绿：`sns_reg.conf` 271 B `577bae86…`（设备 2 处都有，同 sha）；manifest **140/140 OK**（用仓内 `out/denial-sensors-20261218/stage/hrpcd-config.manifest` 经 stdin 校验）；registry 扁平 **345** 顶层文件、无 `registry/registry`、`DIR` 3 B / `sns_reg_version` 9 B / `parsed_file_list.csv` 15719 B；`hexagonrpcd-patched` 68704 B `55ac86a0…`（**静态件**）、`libhexagonrpc.so.0.5` **已不在**；依赖面（`fastrpc` uid 975、`/dev/fastrpc-adsp` `crw-rw---- fastrpc fastrpc`、`remoteproc0=running`、`qrtr 400`、udev `ssc-accel`+`ACCEL_MOUNT_MATRIX`、备份 `/var/lib/hrpcd-root.bak-20261219`）齐。
   - **不满足**：`/var/lib/hexagonrpc` **非空**——残留 4 件且字节数正好等于 §5.2「成功签名」（`cam_registry_dump.txt` 18628、`registry/fstempfile` 6851、`registry/registry/DIR` 3、`registry/sns_reg_version` 9，mtime 均为 **12-19 21:53**、owner `fastrpc:fastrpc`）。它既违反 4.4-1「overlay 空」，也会**污染**复验成功判据（attach 失败也可能“看到 4 件”），阶段二前须先备份并清空。
   - 另两处措辞/工具缺口（非设备故障）：`hexagonrpcd-patched --version` 不是该二进制支持的选项（返回 usage、rc=4，`-h` 才是帮助），门应写成「`-h` 出 usage / 无 `invalid ELF header`」；`scripts/sensors-served-root-gate.sh` 仓内**尚未存在**（§4 建议件）。
4. **取证通道现在仍是 PASS**：`scripts/forensic-channel.sh --check` → `VERDICT: PASS`（rc=0）；串口 logger active+fanout 在+日志新鲜；pstore 挂载/`attached=1`/archived **5 份**；kdump `kexec_crash_loaded=1` / `crash_size=805306368`；ramoops `disabled`（按设计）。最新 pstore console 归档（`20261219-220000-console-pstore_blk-0`，152897 B）grep `crash detected|PDM:|Kernel panic|qsh_process` = **0**。
5. **阶段二还差 3 类前置**（都不是「现在就做」）：① **用户在场 + 用户裁决重开 D22**（D22 现仍挂起，2026-12-08 裁决）；② 设备侧准备：**清 overlay** + （可选）把 manifest 放回设备或落 `sensors-served-root-gate.sh`；③ 执行窗口：`--arm` → 单变量 `systemctl start elden-sensorspd`（保持 disabled）→ 判据 → 通过后才谈 `enable` + 冷启（S-with），并建议 E3 跨 boot 熔断器。**本轮不做任何设备写。**

---

## 1. 设备只读实测（2026-12-20 10:29–10:31 CST）

```
elden-sensorspd.service              is-enabled=disabled  is-active=inactive  SubState=dead
elden-sensorproxy-sync.service       is-enabled=enabled   is-active=inactive  SubState=dead
iio-sensor-proxy.service             is-enabled=static    is-active=inactive  SubState=dead
hexagonrpcd.service                  is-enabled=masked    is-active=inactive
hexagonrpcd-adsp-sensorspd.service   is-enabled=masked    is-active=inactive
hexagonrpcd-resume/suspend.service   is-enabled=not-found is-active=inactive
systemctl --failed --no-legend | wc -l = 0
graphical.target=active  multi-user.target=active
```
- `systemctl show`：sensorspd `Type=simple ActiveState=inactive SubState=dead UnitFileState=disabled TimeoutStartUSec=2min Result=success NRestarts=0 ExecMainStatus=0`；sync `Type=simple ... enabled TimeoutStartUSec=1min 30s Result=success NRestarts=0 ExecMainStatus=0`。
- `multi-user.target.wants/`：35 条链接中传感器相关仅 `elden-sensorproxy-sync.service -> /etc/systemd/system/...`（12-19 22:51 建）；**无** `elden-sensorspd` 链接（`ls /etc/systemd/system/*.wants/elden-sensorspd.service` = 不存在）；`hexagonrpcd.service -> /dev/null`（masked）；`hexagonrpcd-adsp-sensorspd.service -> /usr/lib/systemd/system/hexagonrpcd.service`（同样 resolved masked）。
- 文件 sha 对齐仓内真源：`/etc/systemd/system/elden-sensorproxy-sync.service` `5da13834…`（1413 B, 12-19 22:51）= `rootfs/debian/units-extra/elden-sensorproxy-sync.service`；`/usr/local/sbin/elden-sensorproxy-sync.sh` `188f4c2f…` = `packaging/elden-userland/files/...`；`/etc/systemd/system/elden-sensorspd.service` `9d7e4f64…` = 仓内件。
- 本 boot journal：`elden-sensorspd` =**无条目**；`elden-sensorproxy-sync` = `Started` → `elden-sensorspd not active - nothing to sync` → `Deactivated successfully`；`iio-sensor-proxy` 22:00:01 起 → 4× `'registry' sensor unavailable after 30s, is hexagonrpcd running?` → 22:02:04 `No sensors or missing kernel drivers for the sensors. Exiting` → dead。`busctl ... HasAccelerometer` = `The name net.hadess.SensorProxy was not provided by any .service files`。
- 时间/启动：宿主 10:30:06 CST；设备 10:29:20 CST（**已对时**，不再像 12-19 22:0x 那样慢 ~25 min）；journal boot 0 开头时间戳为 `2026-12-19T22:00:00`（开机时设备钟落后约 1h24，被 time-baseline/chrony 校正后与宿主一致），**真实开机时刻取自宿主串口** `serial open 2026-12-19T23:24:19+08:00`，与 uptime 39912 s 自洽。
- `systemd-analyze`：`9.278 s kernel + 3min 21.559 s userspace = 3min 30.838 s`，`graphical.target reached after 3min 21.559 s`；blame 头名 `elden-time-baseline.service 3min 20.007 s`（既有独立项，与传感器无关），`grep -i sensorproxy` = **none**。

### 1.1 §4.4 前置门逐条读数

| 4.4 前置 | 实测 | 判定 |
|---|---|---|
| `sns_reg.conf` 271 B / `577bae86…` | `/var/lib/hrpcd-root/sensors/sns_reg.conf` 271 B `577bae86c5cc…f2ee`；`/usr/share/qcom/sm8750/LENOVO/TB322FC/sensors/sns_reg.conf` 同 sha | ✅ |
| manifest 140/140 OK | 设备 `/tmp/hrpcd-config.manifest` 与 `/var/lib/hrpcd-root/sensors/hrpcd-config.manifest` **均不存在**；用仓内 manifest 经 stdin `sha256sum -c` = **140 OK / 0 FAILED** | ✅（校验源在宿主，设备无副本） |
| registry 拍平/文件数 | 无 `registry/registry` 目录；顶层文件 **345**（总文件 345）；`DIR` 3 B、`sns_reg_version` 9 B、`parsed_file_list.csv` 15719 B | ✅ |
| 二进制可加载 | `/usr/local/bin/hexagonrpcd-patched` 68704 B `55ac86a0…`（= 静态件）；`/usr/local/lib/libhexagonrpc.so.0.5` **不存在**；`--version` → `invalid option -- '-'`+usage rc=4（二进制能载入、无 `invalid ELF header`） | ✅（门措辞需改 `-h`） |
| overlay 空 + fastrpc 可写 | `fastrpc` uid 975 gid 994；writable=yes、`sns_reg.conf` readable=yes；但 `/var/lib/hexagonrpc` **非空**：`mnt/vendor/persist/sensors/` 下 4 件（18628/6851/3/9 B，mtime 12-19 21:53） | ❌ 不满足 |
| 其它只读依赖（§3.2-5） | `/dev/fastrpc-adsp` `crw-rw---- fastrpc fastrpc 10,264`；`remoteproc0=running`；`qrtr-lookup` `400 Snapdragon Sensor Core service`；udev `IIO_SENSOR_PROXY_TYPE=ssc-light ssc-compass ssc-accel ssc-proximity …`、`ACCEL_MOUNT_MATRIX=-1,0,0;0,1,0;0,0,-1`；备份 `/var/lib/hrpcd-root.bak-20261219` 在（12-19 21:22） | ✅ |
| 取证 `--check` | `VERDICT: PASS`，rc=0（仅 1 条 `[warn] 开流后尚未采到启动头`——06:04 轮转后未重启，脚本自注为正常） | ✅ |
| 用户在场 / D22 | D22 顶行仍 `⛔ 挂起（2026-12-08 用户裁决；重开 = 用户放行）` | ❌ 人工门 |

### 1.2 取证通道细节（只读核对）

- 宿主：`elden-serial-logger.service` active；`serial-fanout.sh` 进程 1；`/var/log/elden-serial/ttyACM0.log` 32783 B（`--check` 时 7 s 前更新，10:29:41 刷新）。宿主日志自 12-19 21:24 事故后：仅 `serial closed 23:23:55` / `serial open 23:24:19`（S-without 冷启）与 `serial open 2026-12-20T06:00:32`（轮转重开），**无新 `PDM:`/`crash detected`/`serial closed`**。
- 设备：`/sys/fs/pstore` 空（开机已归档）；`/var/log/pstore` **5 份**（`20261217-235541` 234345 / `20261219-190853` 85767 / `20261219-210002` 127818 / `20261219-220000-console` **152897** / `20261219-220000-pmsg` 87，pmsg 内容即 3 条 `elden-pstore-probe-…` 自检 token）；`kexec_crash_loaded=1`、`crash_size=805306368`；`/var/lib/kdump` 5 件；`/var/crash` 0 件；`/usr/bin/makedumpfile` 在；`ramoops` DT `disabled`；cmdline 含 `console=ttyGS0,115200 console=tty0 panic=15 crashkernel=640M`；`pstore-catch`/`kdump-load` 为 oneshot 已退（inactive，正常）。
- kdump 真 panic 落盘仍未验（需 `echo c > /proc/sysrq-trigger`，重启级，单独用户批准）；不影响 `--check` PASS。

---

## 2. 问题回答

### ① 当前安全态是否干净 —— 是

`failed=0`；三 unit = `sensorspd disabled+inactive`、`sync enabled+inactive(dead,success)`、`iio-sensor-proxy static+inactive(dead)`；`hexagonrpcd*` masked；无 `elde-sensorspd` 的 wants 链接、本 boot 无 attach、无 `HasAccelerometer` 属性；`graphical.target` active、桌面正常（phosh 仍报 ambient sensor unavailable 属安全态预期）。与上一轮留账完全一致，无回归。

### ② 阶段二还差哪几项 + 每项可执行只读命令

1. **用户在场 + 裁决重开 D22**（人工门；只读核对：`sed -n '1,4p' TASKS/dim/D22.md`）。
2. **overlay 未清空**（需阶段二备份+清空；只读核对并留基线：`ssh root@192.168.7.1 'find /var/lib/hexagonrpc -printf "%y %s %T@ %p\n" | sort -k4'`、`ls -la /var/lib/hexagonrpc/mnt/vendor/persist/sensors/registry/registry`）。
3. **manifest 不在设备 / 无前置门脚本**（只读核对：`ssh root@192.168.7.1 'ls -la /tmp/hrpcd-config.manifest /var/lib/hrpcd-root/sensors/hrpcd-config.manifest 2>&1'`；宿主 `ls -la scripts/sensors-served-root-gate.sh`；建议阶段二落只读门脚本或把 manifest 放回设备）。
4. **`--version` 门措辞**（只读核对：`ssh root@192.168.7.1 'timeout -k 3 8 /usr/local/bin/hexagonrpcd-patched -h >/dev/null 2>&1; echo rc=$?'`；现 `--version` 非法选项→rc=4）。
5. **E3 跨 boot 熔断器未落**（建议件；只读核对：`ls -la /etc/systemd/system/*sensor* /usr/local/sbin/*sensor* 2>&1`）。
6. **单变量复验（§3.3）+ S-with 冷启（§5.2）未执行**（设备写+用户窗口；只读前置= 上面各条 + `scripts/forensic-channel.sh --check`）。
7. （附带，不阻塞）`elden-time-baseline.service` 3m20 阻塞 `multi-user/graphical`（只读：`systemd-analyze blame | head -1`）；kdump 真落盘测试未做。

### ③ 若用户在场的最小复验步骤 / 判据清单（本轮不执行任何设备写）

0) 只读门（先绿）：`bash scripts/forensic-channel.sh --check`（期望 `VERDICT: PASS`，rc=0）；上面 ②-2/3/4 的只读读数确认；确认 D22 已由用户书面放行。
1) 阶段二准备（设备写，需 window + device-lock，由父会话/总管执行，非本轮）：备份并清空 `/var/lib/hexagonrpc`（保留现 4 件的清单/字节数作对照基线）；`cp -a /var/lib/hrpcd-root /var/lib/hrpcd-root.bak-<ts>`（已有 20261219 份）。判据：`find /var/lib/hexagonrpc -mindepth 1 | wc -l` = 0 且 `su -s /bin/sh fastrpc -c 'test -w /var/lib/hexagonrpc'` = 0。
2) 起窗口：`scripts/forensic-channel.sh --arm sensorspd-r1`（期望串口 token 命中，out/forensics/sensorspd-r1.arm 落盘）。
3) 单变量（保持 disabled、不 unmask、不 enable）：`scripts/device-lock.sh timeout -k 5 40 ssh … 'systemctl reset-failed elden-sensorspd 2>/dev/null; systemctl start elden-sensorspd'`；等 10 s。
4) 成功判据（全绿才算过）：无 `serial closed`；`systemctl show -p ActiveState,SubState,Result,NRestarts,ExecMainStatus elden-sensorspd` = `active/running/success/0/0`；`ps -o etime -C hexagonrpcd-pat` > 180 s；overlay 重新生成 4 件且字节数 18628/6851/9/3；`ssccli --sensor accelerometer` 出值 Z≈±9.5；再起 `iio-sensor-proxy`（或 `systemctl start elden-sensorproxy-sync.service`）后 `HasAccelerometer/HasAmbientLight/HasProximity` = `b true`×3；`systemctl --failed` = 0。
5) 失败判据（立即停手，一轮一次）：串口/pstore 出现 `PDM: service 'qsh_process' crash` / `crash detected in adsp: type fatal error` / `serial closed`；等自回 ~40 s 后确认 sensorspd 仍 disabled；`scripts/forensic-channel.sh --collect sensorspd-r1`；**不要** `remoteproc stop`（#773）、**不要** `unmask hexagonrpcd*`。
6) 仅当 4) 全绿：才 `systemctl enable elden-sensorspd` + `--arm` + 冷启一次，按 §5.2 判据（无 `serial closed` 跨 boot、`journalctl --list-boots` 只多 1、overlay 4 件字节、三属性 true×3、`--failed=0`、blame 无 sensorproxy 阻塞）；若失败回滚 = `systemctl disable --now elden-sensorspd`（#732 防循环）。

### ④ 与上轮报告的数字漂移

| 项 | 上轮（12-19 22:0x–23:0x） | 本轮（12-20 10:29） | 说明 |
|---|---|---|---|
| sensorspd | disabled / **active / running**（手工态，§1） | disabled / **inactive / dead**（无 journal 条目） | §8 冷启 S-without 的预期结果 |
| sync | disabled / inactive（unit sha `f1e856d5…`） | **enabled** / inactive(dead, success)，`Type=simple`，timeout 1m30s，sha `5da13834…` | §8 改动后，与仓内真源一致 |
| sync 脚本 | sha `3ddfaa2f…` | sha `188f4c2f…` | §8 改动后，与仓内真源一致 |
| iio-sensor-proxy | static / **active / running**；三属性 `b true`×3 | static / **inactive / dead**；bus 无该名字 | §8 冷启后 §5.1 预期（§19 WARN 安全态） |
| failed / targets | 0；graphical active | 0；graphical+multi-user active | 无漂移 |
| pstore 归档 | 3 份（forensic 报告） | **5 份**（+`20261219-220000-console` 152897 B、+pmsg 87 B 自检） | 冷启归档 + pmsg 自检，非崩溃 |
| kdump | loaded=1 / crash_size=805306368 | 同左；`makedumpfile` 在；`/var/crash` 0 | 无漂移 |
| boot 耗时 | 9.084 s + 2m43.215 s（time-baseline 2m41） | 9.278 s + 3m21.559 s（time-baseline **3m20.007**） | time-baseline 独立项波动，非传感器 |
| overlay | §4.4 前置要求「空」 | **非空**：4 件（18628/6851/3/9 B，mtime 12-19 21:53） | **新偏差**：来源未在上一轮报告记账（早于 23:24 冷启），阶段二前须清 |
| libhexagonrpc.so.0.5 | 21:53 曾有（§3 事故用动态件） | **不存在**（已切静态件，与 §3.2 A 一致） | 预期 |
| hexagonrpcd-resume/suspend | 11-26 记 masked | `not-found` | D22 老账口径差异，非本轮引入 |
| 设备时钟 | 慢 ~25 min | 与宿主一致 | 已对时（time-baseline/chrony） |

未发现「安全态退化」类漂移：三 unit + failed=0 + 无自动 attach + 取证 PASS 全部保持。唯一需处理的设备侧偏差 = overlay 残留。

---

## 3. 证据指回 / 本轮改动

- 原始读数全部为本轮 SSH 只读输出（命令与读数见 §1、§1.1、§1.2 内联）；宿主侧：`/var/log/elden-serial/ttyACM0.log`（+`.log.1`）、`scripts/forensic-channel.sh --check` 输出（`VERDICT: PASS`, rc=0）。
- 仓内比对源：`out/denial-sensors-20261218/stage/hrpcd-config.manifest`（140 行）、`out/denial-sensors-20261218/build/hexagonrpcd-patched.static`（68704 B）、`rootfs/debian/units-extra/elden-sensorproxy-sync.service`、`packaging/elden-userland/files/usr/local/sbin/elden-sensorproxy-sync.sh`、`packaging/elden-userland/files/etc/systemd/system/elden-sensorspd.service`。
- **本轮改动**：只新增本报告 `reports/sensorspd-safety-state-recheck-20261219.md`；未改脚本/SSOT；未 commit；设备侧零持久改动（瞬时 `/tmp/x` 已删）。未碰 P40。
