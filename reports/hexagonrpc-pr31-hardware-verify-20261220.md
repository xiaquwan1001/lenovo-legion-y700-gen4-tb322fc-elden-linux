# hexagonrpc PR #31 复核两修上机验证（TB322FC，2026-12-20 11:07 CST）

> 目的：补掉 12-20 外发稿中「两处复核修只做单测」的门禁缺口。设备操作全程在 `scripts/device-lock.sh` 内；`elden-sensorspd` 始终 disabled（只手工 start 一次，不 enable），`hexagonrpcd*` 保持 masked；未改内核/DT/GPU/网络；测试完恢复 12-20 基线（旧静态二进制、原 -R 树、原 overlay、服务停回安全态）。

## 0. 结论（数字先行）

1. **两处复核修已上机验证**（PR head `096dcab` 的静态交叉件 sha256 `42ebf2a5…`，83944 B；临时把 `libhexagonrpc` 的 `shared_library` 改 `library` 做静态链接，该改动不入提交）。
   - 设备 `-R` 树 = `/var/lib/hrpcd-root`（真 `sns_reg.conf` 271 B `577bae86…` + 扁平 registry 345 文件）；**测试前临时移走 `sensors/registry/DIR` 与 `sensors/registry/sns_reg_version`**（备份在 `/var/lib/hrpcd-root.bak-pr31-20261220`），overlay 清空（0 项），`fastrpc:fastrpc` 可写。
   - 单次手工 `systemctl start elden-sensorspd`（boot_id `ac2dfcd2…`；attach 前该 boot 无 journal 条目）→ 12 s 后：`active/running`、`NRestarts=0`、进程 12 s 存活；**无复位、无 `PDM`/`crash detected`/`fatal error received`**。
   - **修 1（rpcd_builder count 3）**：journal 中 `Could not open /mnt/vendor/persist/sensors/registry/sns_reg_version` = **0**、`.../parsed_file_list.csv` = **0**（12-18 旧二进制同场景日志两条都在）。
   - **修 2（overlay 新文件父目录）**：journal 中 `Could not open .../registry/DIR for writing` = **0**；空 overlay 自动建出整条目录树，新增 `registry/DIR` **3 B**、`sns_reg_version` **9 B**（另有 `cam_registry_dump.txt` **18628 B**、`parsed_file_list.csv` **15719 B**、`fstempfile` **15719 B**，全量重写态）。
   - 传感器面：`elden-sensorproxy-sync` 启动后 `iio-sensor-proxy` active；`HasAccelerometer/HasAmbientLight/HasProximity` = **b true ×3**；`ssccli --sensor accelerometer` 连续出值（Z≈**9.72–9.74 m/s²**）；`systemctl --failed` = 0；remoteproc0 = running。
2. **测试窗口之后设备曾一次干净 reboot**（journal -b -1：关机序列停掉 `elden-sensorspd` 后 `systemd-reboot.service` → `Reached target reboot.target`；**0** 条 `PDM/qsh_process/crash detected/fatal error received/Kernel panic`；串口采集 `serial_panic_hits=0`）。时间在 attach 测试脚本结束（host 11:08:03）之后、由外部/并发会话发起；不是本次 attach 导致的 crash。随后在 boot 0 完成恢复。
3. **设备已恢复 12-20 测试前基线**：旧 `/usr/local/bin/hexagonrpcd-patched` sha `55ac86a0…` 68704 B；`-R` 345 顶层文件、manifest **140/140 OK**、`sns_reg.conf` `577bae86…`；overlay 4 件（18628/6851/3/9）恢复；`elden-sensorspd` disabled/inactive、`iio-sensor-proxy` inactive、`hexagonrpcd*` masked；临时备份目录已清理。
4. **描述已改**：PR 描述与 beebono 回帖里的 "unit-tested only / not re-run on TB322FC" 已替换为 2026-12-20 上机验证事实（PR body 1188 chars / 8 lines；回读逐字节一致；回帖已编辑，同一 comment URL）。

## 1. 证据路径

- 产物/日志：`out/hexagonrpc-pr31-20261220/`
  - `hexagonrpcd-patched.static` sha256 `42ebf2a56d38045873a9ccea461408d09a387bdf878db966ad3d9b476a391d1a`（83944 B；NEEDED 只有 libc/ld）
  - `device-test/{arm,prep,attach-test,restore}.log`、`boot-before.log`、`boot-after.log`、`service.log`、`journal-attach.log`、`overlay-after.log`、`overlay-after.tar`、`sensor-check.log`
  - 取证切片：`out/forensics/sensorspd-pr31-20261220/`（`serial_panic_hits=0`、`serial_boot_headers=23`、`pstore_archive_lines=1913`）
- 关键原始读数：
  - `journal-attach.log` grep：三条预期不存在串各 **0**；`sns_registry_4`/`crash detected`/`fatal error received` 各 **0**
  - `service.log`: `ActiveState=active SubState=running Result=success NRestarts=0`
  - `sensor-check.log`: `b true`×3 + `Accelerometer sensor measurement: ... Z=9.72...`
  - restore 后只读复核：`sha256sum …hexagonrpcd-patched = 55ac86a0…`；`sha256sum sns_reg.conf = 577bae86…`；`registry_files=345`；manifest `140 OK`；overlay `18628/6851/3/9`；`sensorspd_enabled=disabled / active=inactive`；`hex_enabled=masked,masked`；`iio_active=inactive`；临时备份不存在。
- 外发记录：`patches/userland/hexagonrpc-pr31-20261127/{pr-body.md,reply-beebono-20261220.md,SENT.md,receipts/20261220T031252Z-github-*.json}`。

## 2. 保留/未做

- 未 enable `elden-sensorspd`、未 unmask `hexagonrpcd*`、未 `remoteproc stop`、未改 any unit/内核/DT。
- 设备 `failed=1` 为 `ath12k-retry.service` 只在 boot `4e02424c`（11:07–11:11 的 v18 测试核 RAM 镜像；该核 PCIe 端点未枚举、无 `wlan0`）出现；11:11:42 重启回生产核 vk189 后 `systemctl --failed` = **0**、ath12k-retry try2 成功、`wlan0` UP（12-20 11:14 实测）。
- 设备已回到安全态（sensorspd 停、旧二进制/旧树/旧 overlay）；新增验证静态件留在宿主 `out/hexagonrpc-pr31-20261220/` 备复查。
