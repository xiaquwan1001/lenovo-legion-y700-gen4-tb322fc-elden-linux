# `qcom/vpu/vpu35_p4.mbn` 价值判定与恢复落盘（20261220）

> 触发：`scripts/check-doctor.sh` §36 报 `[FAIL] 设备固件台账漂移：台账有而盘上无：qcom/vpu/vpu35_p4.mbn`（12-20 全量 doctor FAIL=4，其中 1 条属本件）。
> 边界：只恢复这一件固件 + 更新记录/文档指针；未碰 `§66` P02（另一会话正在处理）、未改其它固件行。
> 执行时刻：2026-12-20 03:19Z 左右（设备本地 11:19 CST）。

## 0 结论（数字先行）

1. **仍有价值，必须恢复，且不可删台账行**：该件是板载硬件视频解码（`qcom iris` / VPU 3.5）在主线 Linux 上唯一可用固件；
   缺件时 `qcom-iris` 每次 init 都 `Direct firmware load … failed with error -2` → `core init failed`。
2. **恢复完成**：从仓内备份 `backup/fw/vendor/firmware/vpu35_4v.mbn`（sha `9f6352d5…e6c7`，2392776 B，与台账逐字节一致）
   安装到设备 `/lib/firmware/qcom/vpu/vpu35_p4.mbn`（644 root:root）；`device/scripts/firmware-audit.sh --check` **rc=0**（设备 120 件 / 台账 120 条 / 缺失 0 / sha 不一致 0）。
3. **不可用上游 `vpu35_p4_s7.mbn` 替换**（尽管 `WHENCE` 写 `Link: qcom/vpu/vpu35_p4.mbn -> vpu35_p4_s7.mbn`）：
   上游件是 QC test-key 签名，2026-12-08 已实测换装后 TZ 返 `-22 EINVAL`、iris init 失败（`reports/t83-a-class-device-r60-20261208.md` §6.2）。
4. 恢复后 `scripts/check-doctor.sh` §36 转绿；全量 doctor 仅剩 `§66` P02（另一会话处理中，外部闸）。

## 1 价值判定（结合发展历史与路径规划）

| 维度 | 事实 / 证据 |
|---|---|
| 硬件与主线能力 | SM8750 `video-codec@aa00000`（`qcom,sm8750-iris`）；主线驱动默认固件名 = `qcom/vpu/vpu35_p4.mbn`（`drivers/media/platform/qcom/iris/iris_platform_vpu3x.c:50`）。`CONFIG_VIDEO_QCOM_IRIS=m`、`qcom_iris.ko` 均在位。 |
| 历史：Q36 已解 | 2026-11-27 晚用**本件**（vendor `vpu35_4v.mbn` 改名，`vfw-3.5:rel0030` 签名件）+ backport patchwork **1222157** 打通：H.264/HEVC `framemd5` **90/90 与软解零差异**，Moonlight V+ 硬件解码判据已验（`archive/20261219-reports-old/iris-backport-1222157-20261127.md`）。 |
| 历史：替代件被否 | 2026-12-08 T83 实测上游 `vpu35_p4_s7.mbn`（sha `26c92bd0…`，2409160 B，test-key 签）→ `qcom-iris … error -22 initializing firmware`，GPU zap 同批失败，已定向回滚；结论 = 本件**不可替代**（`reports/t83-a-class-device-r60-20261208.md` §6.2、`TASKS/next/T83.md`）。 |
| 路径规划：G1 上游化 | N3 / `elden-dts-v13` 板级 DTS 覆盖 `&iris { status = "okay" }`（排 2026-12-21 投递）；上游只收 DTS/驱动，不收厂商签名固件 ⇒ 板子跑起来仍依赖设备本地该固件文件。若丢件，上游 DTS 投出去后该能力在本机直接失效且被误判「上游化完成但功能坏」。 |
| 路径规划：G3 体验 | 硬件解码是 Moonlight/4K 等客户端可用性的前提（软解 1080p 可用、4K 不行）；丢件 = 该能力静默退回软解。 |
| 当前故障实证 | 缺件时 `dmesg` 反复：`qcom-iris aa00000.video-codec: Direct firmware load for qcom/vpu/vpu35_p4.mbn failed with error -2` → `firmware download failed -2` → `core init failed`。设备 `/lib/firmware/qcom/vpu/` 目录整缺。 |

**判定**：`qcom/vpu/vpu35_p4.mbn` 是 G1/G3 现役能力依赖项，价值明确；属于「丢了要立刻补」的件，不是清理候选。

## 2 恢复动作与验证读数

源件（三处副本同 sha，任选其一）：
- `backup/fw/vendor/firmware/vpu35_4v.mbn`
- `out/hwdec-iris-20261127/fw/vpu35_4v.mbn`
- `~/cloud-backup-y700-elden-20261212/T2-optional-redownloadable/backup/fw/vendor/firmware/vpu35_4v.mbn`

```
$ sha256sum backup/fw/vendor/firmware/vpu35_4v.mbn
9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7  backup/fw/vendor/firmware/vpu35_4v.mbn
# = versions/firmware-manifest.tsv:117 的 sha / size（2392776）
```

设备写入（同目录缺件，无覆盖）：

```
$ scp backup/fw/vendor/firmware/vpu35_4v.mbn elden-root:/tmp/vpu35_p4.mbn
$ ssh elden-root 'mkdir -p /lib/firmware/qcom/vpu && install -m 644 /tmp/vpu35_p4.mbn /lib/firmware/qcom/vpu/vpu35_p4.mbn && chown root:root …'
$ ssh elden-root 'sha256sum /lib/firmware/qcom/vpu/vpu35_p4.mbn; stat -c "%s %a %U:%G" …'
9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7  /lib/firmware/qcom/vpu/vpu35_p4.mbn
2392776 644 root:root
```

门与功能验证：

```
$ sh device/scripts/firmware-audit.sh --check
[ok] ① 盘→表：设备 120 个文件，未记账 0，sha 不一致 0，坏行 0
[ok] ② 表→盘：台账 120 条，盘上缺失 0，sha 不一致 0，坏行 0
RC=0

$ ssh elden-root 'dmesg -C; rmmod qcom_iris && modprobe qcom_iris; sleep 1; …'
$ ssh elden-root 'readlink /sys/bus/platform/devices/aa00000.video-codec/driver'
../../../../bus/platform/drivers/qcom-iris
$ ssh elden-root 'v4l2-ctl -d /dev/video17 --info | head -3'
Driver name : iris_driver
Card type   : Iris Decoder
```

- 重载后 `dmesg` 无 `firmware download failed` / `core init failed`；`/dev/video17`（dec）、`/dev/video18`（enc）在位。
- 结论：§36 双向对账恢复全绿（`check-doctor.sh` §36 = ok，全量 FAIL 4→1，仅余 §66 P02）。

## 3 给同级 agent 的防误判条目（**动这块前先读**）

1. **不要**把 `/lib/firmware/qcom/vpu/vpu35_p4.mbn` 换成上游 `linux-firmware` 的 `vpu35_p4_s7.mbn`（或任何 test-key 签名件）：
   已上机实测 TZ `-22`，iris 起不来。`WHENCE` 的 Link 别名只表示**文件名**关系，不表示签名可互用。
2. **不要**从 `versions/firmware-manifest.tsv` 删掉 `qcom/vpu/vpu35_p4.mbn` 行来「修绿」§36；真值就是盘上必须存在该件。
3. **设备 rootfs 重建/重刷后**必须补回此件：源 = 仓内 `backup/fw/vendor/firmware/vpu35_4v.mbn`，落点 = `/lib/firmware/qcom/vpu/vpu35_p4.mbn`，sha 复核 `9f6352d5…e6c7`。
4. `versions/firmware-manifest.tsv:117` 与 `rootfs/debian/elden-firmware/required-firmware.tsv` 的注释已同步为「不可换上游 _s7」；旧文里「建议换上游更新版再上机验」已作废（12-08 已验并否定）。
5. 关联记录：`DEVICE/CAPABILITIES.md` §1 行 2 + §2 iris 条；`archive/20261219-reports-old/hwdec-iris-sm8750-feasibility-20261127.md`、`archive/20261219-reports-old/iris-backport-1222157-20261127.md`、`reports/t83-a-class-device-r60-20261208.md`。
