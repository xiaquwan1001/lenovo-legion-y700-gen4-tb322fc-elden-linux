# libssc2 0.4.4-2.1+0001-0003b 路径 B 真机部署、复验与回滚（2026-12-28）

## 数字结论

**路径 B 已在 TB322FC/elden Linux 真机部署并验收通过，最终在役版本为 `libssc2 0.4.4-2.1+0001-0003b`。**

- 路径 B deb：`device/out/libssc2-deb-pathb-20261228/libssc2_0.4.4-2.1+0001-0003b_arm64.deb`，sha256 `e5f6f791ccf7a524617124a00f725a4dd56d221817cd9bac6670799113398b63`。
- 设备在役 `/usr/lib/aarch64-linux-gnu/libssc.so.2`：sha256 `2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0`，与 deb 载荷一致；`/usr/lib/aarch64-linux-gnu/libssc.so.2.dpkg-dist` 与在役件逐字节一致。
- 回滚包：`/root/libssc2-pathb-backup-20261228/libssc2_0.4.4-2.1_arm64.deb`，sha256 `a05d3fb33323183b847e9264f57485b278fbc42f9854119edfdcd20db1b589d0`；回滚期间 `.so` 回到基线 `c45bc140ff26598c7ce315cad81cec8fe711dc02d70dc7788abc009a9ec88ac9`，随后已重新部署路径 B。
- boot_id 全程未变：`d7658960-3b5c-4985-b248-4c4c5b516419`。
- 8/8 Claim/Release PASS（Accelerometer×4、Light×4），最终再跑 4/4 PASS；最大调用延迟 211.7 ms，iio PID 未变，`NRestarts=0`。
- QEMU full-chain 对照 PASS 4/4；临时件已清；`fixture-screen-teardown.sh` = PASS（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`）；device-lock 最终 free。

**路径 A 包从未上传、安装或作为验证输入使用。** 本轮仅使用路径 B deb 与备份的 Debian `0.4.4-2.1` 回滚 deb。

## 范围与安全门

- 目标由 `device/scripts/device-ctl who` 确认为 `TB322FC/elden`、在线 Linux、active=`_b`；所有设备动作都在 `device/scripts/device-lock.sh` 取得独占 `device-lock` 后进行。
- 设备侧脚本均为 POSIX `sh` 整文件，经 `device/scripts/device-ctl put` 上传到 `/tmp/libssc2-pathb-20261228/` 后执行；没有使用 `ssh cat > file`。
- 未碰任何 adb 设备；未改 GPT、分区、boot、槽位、固件；未写删 `.sealing_reports`；无 git commit/push、无外发。
- 用户已允许上机写盘；写前备份了在役 `.so`、回滚 deb、dpkg status/diversions/md5 相关状态，写后做了 sha、`cmp`、`dpkg -V`、`md5sum -c` 与运行服务读回。

## QEMU 对照（先于真机）

实际命令：

```sh
BOOT_WAIT=90 bash device/scripts/qemu-full-chain-smoke.sh \
  device/out/Image-m8v5 device/out/initramfs-slim.cpio.gz
```

结果：12 s 内 `J1 Linux version`、`J2 EFI-stub`、`J3 /init`、`J4 ramfb fbcon` 全部 PASS，`FULL-CHAIN PASS (4/4)`。原始输出：`artifacts/libssc2-deb-device-20261228/qemu/qemu-full-chain.log`。

## 部署前基线与备份

设备基线（`artifacts/libssc2-deb-device-20261228/on-device/base-and-backup.txt`）：

- `libssc2=0.4.4-2.1`，在役 `.so` sha `c45bc140...ac9`，`dpkg -V libssc2` rc=0。
- `iio-sensor-proxy=3.9-4elden`，active，`MainPID=2575872`，`NRestarts=0`，运行进程 sha `b4a8cc5d...b432`。
- 设备依赖实测：`libglib2.0-0t64 2.90.2-1`、`libprotobuf-c1 1.5.1-1+b2`、`libqmi-glib5 1.38.0-1+b1`、`libqmi-proxy 1.38.0-1+b1`、`libqrtr-glib0 1.4.0-1+b1`。
- 原有 hold：`iio-sensor-proxy libssc-bin libssc2`；部署前没有 libssc2 diversion。
- 备份目录：`/root/libssc2-pathb-backup-20261228/`，其中保留 `libssc.so.2.orig`、回滚 deb、`backup-meta.txt`、`SHA256SUMS`。

部署前真机门禁 `preflight-pathb.sh` 在设备上只解包不写系统路径，实际执行 `cd <解包树> && md5sum -c <deb control>/md5sums`：4/4 全成功；包内 `.so` sha 正确；无 `RPATH/RUNPATH`；`PREFLIGHT_GATE=PASS`。

## 路径 B 写入、读回与 hold/divert

实际部署顺序：

1. `dpkg-divert --package elden-libssc2-pathb --add --rename --divert /usr/lib/aarch64-linux-gnu/libssc.so.2.dpkg-dist /usr/lib/aarch64-linux-gnu/libssc.so.2`。先把旧在役件移到 `.dpkg-dist`，并读回其 sha 为基线 `c45bc140...ac9`。
2. `DEBIAN_FRONTEND=noninteractive dpkg -i /tmp/libssc2-pathb-20261228/libssc2_0.4.4-2.1+0001-0003b_arm64.deb`，rc=0。
3. 读回 diversion 目标为路径 B sha，再以临时文件复制到活动路径并原子 `mv`；活动路径与 `.dpkg-dist` `cmp` = `IDENTICAL`。
4. `apt-mark hold libssc2`，设备仍保留原有 `iio-sensor-proxy libssc-bin libssc2` hold。
5. 重启 `iio-sensor-proxy`，rc=0，376 ms；active、`NRestarts=0`，运行进程仍为在机 iio 3.9-4elden sha `b4a8cc5d...b432`。

写后读回：`dpkg -V libssc2` rc=0、`cd / && md5sum -c /var/lib/dpkg/info/libssc2:arm64.md5sums` rc=0、`dpkg --audit` rc=0、符号行数 69、`ldd /usr/libexec/iio-sensor-proxy | grep libssc` 正确解析到 `/usr/lib/aarch64-linux-gnu/libssc.so.2`、`.so` 无 RUNPATH/RPATH。

### 初次 md5sums 证据与修正说明

原始 `deploy-pathb.txt` 有一条 `md5sums_rc=1`，该证据**保留不覆盖**。原因是初次部署脚本从设备当前目录直接运行 `md5sum -c /var/lib/dpkg/info/libssc2:arm64.md5sums`，md5 清单中的相对路径 `usr/...` 被按当前目录解释，因而报“打开或读取失败”；脚本当时也没有把该返回值纳入 fail-closed gate。

随后立即在设备上使用修正脚本，显式 `cd /` 后执行同一命令，4 个文件全部 `成功`、`md5sums_rc=0`。新的 `preflight-pathb.sh` 在任何系统路径写入前强制检查包内 control md5，`deploy-pathb.sh` 也在重启前强制 `cd / && md5sum -c`，非零即 `PRE_RESTART_GATE=FAIL` 停止。修正结果见：

- `on-device/preflight-pathb.txt`：`PREFLIGHT_GATE=PASS`；
- `on-device/readback-after-deploy.txt`：`md5sums_rc=0`；
- `on-device/rollback-redeploy-pathb.txt`：rollback/redeploy 两次 `md5sums_rc=0`；
- `on-device/final-integrity.txt`：最终 `cd / && md5sum -c ...` 全成功、`dpkg -V` 无输出、`dpkg --audit` 无输出。

## Claim/Release、CPU 与服务稳定性

实际设备命令为：

```sh
python3 /tmp/libssc2-pathb-20261228/claim_roundtrip.py 4 5000 Accelerometer Light
```

结果 `RESULT=PASS`，共 8 次：Accelerometer 4/4、Light 4/4；claim/release 均成功，最大单次 211.7 ms，`iio_pid_start=2962979` 与 `iio_pid_end=2962979` 一致，`failures=0`，`cpu_ticks_total=4`。

回滚后重新部署路径 B，再执行 2×2 的最终抽样：4/4 PASS，最大 210.9 ms，PID `2970851` 未变，`cpu_ticks_total=2`。部署后的独立 5 s 空闲读回为 `cpu_ticks delta=0`；journal 断言/rarray/sensor_device 计数为 0；最终 `systemctl --failed` 为 `0 loaded units listed`。

本轮没有加入 Proximity：既有报告明确其在这块设备上的 enable 会触发 libssc 0.4.4 自旋，超出本单的安全复验范围。

## 回滚演练与最终再部署

实际使用备份 deb：

```sh
apt-mark unhold libssc2
dpkg -i /root/libssc2-pathb-backup-20261228/libssc2_0.4.4-2.1_arm64.deb
```

回滚结果：`dpkg_i_rc=0`（仅 Debian 正常 downgrade warning）、版本 `0.4.4-2.1`、`.dpkg-dist` 与活动路径均回到 `c45bc140...ac9`、`dpkg -V=0`、`md5sums_rc=0`、服务 active、重启 341 ms、`NRestarts=0`、boot_id 不变；`ROLLBACK_GATE=PASS`。

随后用路径 B deb 再部署：`dpkg_i_rc=0`、版本 `0.4.4-2.1+0001-0003b`、活动路径与 diversion 目标均为 `2a010d56...e8d0`、`dpkg -V=0`、`md5sums_rc=0`、重启 342 ms、服务 active、`NRestarts=0`、boot_id 不变、`REDEPLOY_GATE=PASS`。

`dpkg -i` 两次均打印 `ldconfig: ...libssc.so.2 is not a symbolic link`，但 dpkg rc=0，随后完整 md5、`dpkg -V`、`dpkg --audit`、运行服务和 sha 读回均通过；当前文件形态为包的普通 regular `.so`，活动路径与 diversion 目标完全一致。该提示作为残余风险保留，不据此宣称无提示。

最终对比确认 discovery-timeout backport 的 5 条字符串在基线与路径 B 均存在，符号数均为 69，最终 `.so` 与基线不同且与路径 B 产物一致；路径 B 的差异对拍见 `on-device/compare-final.txt`，host 侧路径 B 证据见 `artifacts/libssc2-deb-pathb-20261228/`。

## 收尾

- `rm -rf /tmp/libssc2-pathb-20261228` 后设备读回 `TMP_CLEAN=PASS`；fixture 自身的临时脚本也已由入口清理，最终没有本轮 `/tmp` 临时件。
- 实际执行 `device/scripts/fixture-screen-teardown.sh --out sensors-userspace/reports/artifacts/libssc2-deb-device-20261228 --name libssc2-pathb`：`screen_teardown=PASS`，`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`。
- 最终设备读回：`libssc2 0.4.4-2.1+0001-0003b`、`.so sha `2a010d56...e8d0`、iio active、`MainPID=2970851`、`NRestarts=0`，boot_id `d7658960-3b5c-4985-b248-4c4c5b516419`。
- `device/scripts/device-lock.sh --status` = `free (/tmp/elden-device-root_192_168_7_1.lock)`，设备锁已释放。
- 全部设备证据和脚本在 `sensors-userspace/reports/artifacts/libssc2-deb-device-20261228/`，其 `SHA256SUMS` 已在本地主机用 `sha256sum -c` 全部通过。

## 残余风险 / 未覆盖面

1. Proximity enable、自旋路径及同 tick Claim+Release 竞态没有触发；本单按既有安全边界只做 Accelerometer/Light 的顺序 Claim→回复→Release。
2. `libssc-dev` 未安装到设备；本单运行时只需 `libssc2`，开发包仍是 host 备料。
3. 路径 B deb 的包内 mtime 仍非 bit-reproducible；工具链硬化标志与 Debian buildd 参考包不同，均已在路径 B host 报告记录。
4. `ldconfig` 的 regular `.so` 非 symlink 提��已在回滚/再部署原始证据中保留；当前服务、包完整性、sha、依赖解析和审计均通过。

## 实际命令与结果索引

- `taskboard show t-20261228-5ff4df`：显示本单；`taskboard claim ... --ttl 50m`：成功，token 见任务板。
- `device/scripts/device-ctl who`：目标为 TB322FC Linux、active `_b`；最终仍在线。
- `BOOT_WAIT=90 bash device/scripts/qemu-full-chain-smoke.sh device/out/Image-m8v5 device/out/initramfs-slim.cpio.gz`：PASS 4/4。
- `device/scripts/device-ctl put ...` + `device/scripts/device-ctl ssh "sh /tmp/..."`：所有设备脚本/包均由 put 写入并校验两侧 sha。
- `preflight-pathb.sh`：包 sha、包内 md5、`.so` sha、RPATH 检查全 PASS。
- `deploy-pathb.sh`：divert、dpkg、hold、写后读回、服务重启 PASS；初始 md5 工作目录缺陷详见上节，原证据保留。
- `claim_roundtrip.py 4 5000 Accelerometer Light`：8/8 PASS；最终 2×2：4/4 PASS。
- `rollback-redeploy-pathb.sh`：rollback/redeploy 两个 gate PASS。
- `fixture-screen-teardown.sh --out ... --name libssc2-pathb`：PASS。
- `cd / && md5sum -c /var/lib/dpkg/info/libssc2:arm64.md5sums`、`dpkg -V libssc2`、`dpkg --audit`：最终全 PASS/无输出。

