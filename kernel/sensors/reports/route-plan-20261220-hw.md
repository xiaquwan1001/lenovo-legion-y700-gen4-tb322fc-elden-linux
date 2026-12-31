# 路线 3 主机侧排线与报告：硬件解码 / GPU 版本与装载 / 传感器部署（2026-12-20）

> 范围：路线 3「硬件解码 / GPU 驱动版本与装载 / 传感器部署」的主机侧排线、判据与门序。
> 约束：**本轮未执行任何设备写入/重启/刷写/启停服务**；**未改任何已有文件**（工作区 peer 脏改动原样保留）；仅新建本报告；未 `git add/commit`；未外发；未改 SSOT。设备现态取自父代理 2026-12-20 实测（在线 Linux vk212）与本仓既有报告。
> 基线设备：TB322FC/elden，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（**vk212**），根 = Debian **forky/sid**（`/dev/sda17` 189G/已用 7.5G，`dpkg` 1082 包，`systemctl --failed` = 0）。
> 主要依据：`reports/fw-vpu35-p4-restore-20261220.md`、`DEVICE/CAPABILITIES.md`、`DEVICE/README.md` §1.1、`PITFALLS` #654/#692/#732/#737/#741/#744/#772/#773/#780/#781/#820/#900、`TASKS/next/T69.md`/`T83.md`/`T89.md`/`T70.md`/`T121.md`/`T124.md`/`T131.md`、`reports/iris-static-s274-20261211.md`、`reports/iris-framemd5-s274-20261211.md`、`reports/upstream-replacement-inventory-20261211.md`、`reports/s2-74-device-20261211.md`、`reports/denial-vulkan-fix-20261218.md`、`reports/sensorspd-safety-state-recheck-20261219.md`、`reports/sensorproxy-sync-boot-policy-20261219.md`、`reports/hexagonrpcd-692-investigation-20261219.md`、`reports/hexagonrpc-pr31-hardware-verify-20261220.md`、`reports/forensic-channel-serial-ramoops-20261219.md`。

## 0. 一页摘要（数字先行）

| 路线 | 现态（父代理 2026-12-20 实测 / 仓内证据） | 结论 / 下一手 |
|---|---|---|
| **A. 硬件解码 iris** | `/dev/video17` Iris Decoder、`/dev/video18` Iris Encoder；`v4l2-ctl --info` = `iris_driver`；`/lib/firmware/qcom/vpu/vpu35_p4.mbn` 已恢复（sha256 `9f6352d5…e6c7`，2,392,776 B；`firmware-audit` 120/120）；19 个 video 节点 = 相机 17 + iris 2 | [vk212 + forky/sid 两轮](../../daily-next/media/reports/iris-vk212-20270101.md)：H.264 和 HEVC 每轮各 90/90 帧与软解一致。固件**不可换**上游 _s7 test-key 件 |
| **B. GPU 版本与装载** | 内核 vk212（7.4-rc6 + 18 枚 elden commit，树 `out/kernel-r102/wt` @ `0c176e8fd`）；用户态 Mesa **26.3.2-2**、Vulkan **1.4.363**（driverVersion 26.3.2）、renderer **Adreno (TM) 830** | 新根是官方 Mesa 26.3.2-2，**T89/T70 时代的本地 Mesa 补丁/divert 不再需要**（26.3 已含 5001 表项与 lazy-memory 修）。vk212 仍用 chip id `0x44050000`（0014/0017 临时迁就 26.2.x）；切回 `44050001` 是可选内核清理，需重编+刷写窗口。**先只读核 `dpkg-divert`/`apt-mark showhold` 与 `versions/local-bins.tsv` 的 4 条旧账漂移** |
| **C. 传感器部署** | 安全态：`elden-sensorspd` disabled/inactive、`iio-sensor-proxy` inactive、`hexagonrpcd*` masked、`/dev/fastrpc-adsp` 与 `/dev/fastrpc-cdsp(/secure)` 在；`elden-sensorproxy-sync` enabled/inactive（Type=simple，无 sensorspd 时秒退） | 恢复链**全部前置已盘点**：`sns_reg.conf` 271 B `577bae86…` + manifest 140/140 + 扁平 registry 345 + 静态件 `55ac86a0…`；**唯一未满足前置 = `/var/lib/hexagonrpc` overlay 非空**（12-19 21:53 的 4 件，阶段二前备份并清空）。最高风险 = ADSP attach 触发整机复位（#692/#737），**必须用户在场 + D22 放行 + 串口/pstore 取证窗 + 物理 POR 兜底**；禁止 `remoteproc stop`（#773）、禁止 `unmask hexagonrpcd*`（#732） |

---

## A. 硬件解码（iris）

### A.1 现状（2026-12-20）

- 内核：vk212 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；树 `out/kernel-r102/wt` HEAD `0c176e8fd` = 7.4-rc6 + 18 枚 elden commit。iris 本地载荷 = commit `b4b10830a`（`elden 0004/13: iris 视频解码（未合系列 1222157 backport + colorspace）`），文件在 `drivers/media/platform/qcom/iris/`；`CONFIG_VIDEO_QCOM_IRIS=m`。
- 板级 DTS：`&iris { status = "okay"; }` 已进入 7.4 树的板级覆盖；[生产 DT 读回](../../daily-next/media/reports/artifacts/iris-vk212-20270101/info.txt#L7)与带板级固件名的上游稿不同。
- 设备节点：`/dev/video17` = Iris Decoder、`/dev/video18` = Iris Encoder；`v4l2-ctl -d /dev/video17 --info` = `Driver name : iris_driver` / `Card type : Iris Decoder`；`readlink /sys/bus/platform/devices/aa00000.video-codec/driver` = `qcom-iris`。设备共 19 个 `/dev/video*`（相机 17 + iris 2）。
- 固件：`/lib/firmware/qcom/vpu/vpu35_p4.mbn` 已在位（2026-12-20 从 `backup/fw/vendor/firmware/vpu35_4v.mbn` 恢复，sha256 `9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7`，2,392,776 B，644 root:root）；`scripts/firmware-audit.sh --check` = rc 0（设备 120 件 / 台账 120 条 / 缺失 0 / sha 不一致 0）。
- 历史功能读数（可信基线）：
  - 2026-11-27，vk197（7.3.1 + backport 1222157）：H.264 / HEVC 各 90 帧，硬件 `h264_v4l2m2m` / `hevc_v4l2m2m` 与软解 framemd5 **90/90 全等（mismatch=0）**，ffmpeg `decode error` 0；Moonlight V+ 实际走 `hevc_v4l2m2m` on `/dev/video17`（`iris_driver`，0 decode error）。见 `archive/20261219-reports-old/iris-backport-1222157-20261127.md`。
  - 2026-12-11，vk205（7.4-rc6 载荷 + 0017/0018，UTS `…g06781135fc2d`）：`out/iris-r74/framemd5-procedure.sh` 实跑 **PASS**——capture 格式 4 项（NV12/Q08C/P010/Q10C = ubwc 分支），H.264 90/90、HEVC 90/90 mismatch=0，dmesg 6 条反例串全 0。见 `reports/iris-framemd5-s274-20261211.md`、`reports/s2-74-device-20261211.md`。
  - 2027-01-01，[vk212 + forky/sid](../../daily-next/media/reports/iris-vk212-20270101.md)：A0–A4 两轮符合，均为同一生产 boot。

### A.2 硬解功能判据（2027-01-01 更新入口）

旧脚本只存于临时目录，现用[宿主入口](../../daily-next/media/scripts/iris_framemd5.py)与[设备探针](../../daily-next/media/scripts/iris-probe.sh)。默认离线复核，不访问设备：

~~~sh
m=kernel/daily-next/media
python3 -B "$m/scripts/test-iris-framemd5.py"
python3 -B "$m/scripts/iris_framemd5.py" "$m/reports/artifacts/iris-vk212-20270101"
~~~

真机按[全链对照与独占租约步骤](../../daily-next/media/reports/iris-vk212-20270101.md#复核)执行，仅适用于本次生产 vk212 + forky/sid。

- 先在主机生成同源 testsrc 短片，设备只用 /tmp；不改固件、不重载模块、不清 dmesg。
- 核同一 boot、Linux _b、完整 UTS 和签名固件摘要。用桌面用户身份枚举和解码。
- 不能只看输出帧数：硬解必须由对应 v4l2m2m 打开 /dev/video17，驱动与卡名均匹配 Iris；拒绝 fallback。
- 两路均转 yuv420p，不重采样；核 PTS、DTS、帧大小与有序哈希。首路异常即停，不用另一编码器抵消。
- dmesg 只查反例，不要求出现成功日志；空文件、前缀丢失都不能判绿。

[原始帧摘要和验收边界](../../daily-next/media/reports/iris-vk212-20270101.md#对照和证据)按生产核记录，不外推至其他版本。

判据（脚本已写死，逐条都要过；**不允许放宽**）：

| # | 判据 | 期望 |
|---|---|---|
| A0 | `v4l2-ctl -d /dev/video17 --list-formats` capture 格式数 | **4**（NV12/Q08C/P010/Q10C）。出现 2 项 = 走到 no-ubwc 表 ⇒ 立刻停手（7.4 的 `ubwc_cfg` 门控在本板应走 ubwc 分支） |
| A1 | 硬解 / 软解帧数 | 各 **90**（`FRAMES=90`） |
| A2 | ffmpeg stderr `driver decode error` / `corrupt decoded frame` | **0** 行（这两个串不在 dmesg，在 ffmpeg stderr） |
| A3 | `diff` 逐帧 md5 | **mismatch = 0**（90/90 全等） |
| A4 | dmesg 反例串：`unsupported content, bit depth` / `start called before receiving last_flag` / `session error received` / `cpu watchdog error received` / `Couldn't find UBWC config` / `unknown property id` | **各 0 次** |
| 汇总 | 两行结果、进程 rc=0 | 每路 sw=90、hw=90、mismatch=0；[现场表](../../daily-next/media/reports/artifacts/iris-vk212-20270101/decode.tsv) |

前置只读检查（任一红先停）：

```sh
uname -r                                              # 期望 7.4.0-rc6-…g0c176e8fd5eb（vk212）
lsmod | grep -c '^qcom_iris'                          # 期望 1
ls -l /dev/video17 /dev/video18
v4l2-ctl -d /dev/video17 --info | head -3             # Driver name: iris_driver / Card type: Iris Decoder
dmesg | grep -c 'qcom-iris.*firmware download failed\|core init failed'   # 期望 0
sha256sum /lib/firmware/qcom/vpu/vpu35_p4.mbn         # 期望 9f6352d5…e6c7
```

注意：
- `/dev/video17` 正常有 `uaccess` ACL，普通桌面用户可用（`ls -l /dev/video17` 应见 `crw-rw----+`）；若权限异常才需 root 或修 udev，不要用 root 常驻替代。
- 脚本 `set -o pipefail` 下 `ffmpeg | grep -q` 会因 SIGPIPE 假红；脚本已改成落文件再 grep，手工命令不要复用管道写法。
- `v4l2-ctl` **没有** `--list-formats-in`；capture 方向用无后缀 `--list-formats`（这是 12-11 修掉的假红之一）。
- 失败处理：mismatch>0 或 A0=2 视为语义回归，记录后停手；回滚候选是内核/模块，不是固件；不要动固件文件。

### A.3 固件不可替换约束（硬约束，防误判）

1. 板载 iris 唯一可用固件 = `/lib/firmware/qcom/vpu/vpu35_p4.mbn`（= 厂商 `vpu35_4v.mbn` 改名，`vfw-3.5:rel0030` 签名件，sha256 `9f6352d5…e6c7`，2,392,776 B）。
2. **不可换**上游 linux-firmware 的 `vpu35_p4_s7.mbn`（WHENCE 的 Link 别名只是文件名关系）：上游件是 QC **test-key** 签名（sha256 `26c92bd0…`，2,409,160 B）；2026-12-08 T83 已上机实测换装后 TZ 返 `-22 EINVAL`、iris init 失败（同批 `gen80000_zap.mbn` 换上游 test-key 件亦致 GPU zap 失败），已定向回滚并复核复原（`reports/t83-a-class-device-r60-20261208.md` §6.2、`TASKS/next/T83.md`）。
3. **不可删** `versions/firmware-manifest.tsv` 的 `qcom/vpu/vpu35_p4.mbn` 行（第 117 行）来「修绿」审计；真值就是盘上必须存在该件。
4. **设备 rootfs 重建/重刷后必须补回**：源 = `backup/fw/vendor/firmware/vpu35_4v.mbn`（同 sha 副本还有 `out/hwdec-iris-20261127/fw/vpu35_4v.mbn`、云备份），落点 `/lib/firmware/qcom/vpu/vpu35_p4.mbn`，644 root:root；恢复后跑 `sh scripts/firmware-audit.sh --check`（期望 120/120，rc=0）。
5. 恢复后允许的只读/窗口内验证：`dmesg -C` 后 `rmmod qcom_iris && modprobe qcom_iris`（**设备写/窗口内**）⇒ 无 `firmware download failed -2` / `core init failed`，节点回来；也可用 sysfs unbind/bind（12-19 已验过 unbind/bind rc=0、dmesg 无新增失败）。**不要把这种窗口内重载当日常检查**。

### A.4 上游化与缺口

- **板级 DTS**：[v13 回执](../../dts/drafts/elden-dts-v13-20261209/SENT.md)和[带板级 firmware-name 的 v2 回执](../../dts/drafts/elden-dts-v14-20261221/SENT.md)。投递不等于合入；生产 vk212 DT 无此属性，不能用当前硬解取代[板级路径对照](../../dts/reports/dts-hardware-audit-20261222.md#L62-L77)。
- **iris 驱动本地 12 文件**（`K9`）：= 第三方 patchwork 系列 **1222157 v1**（11 贴，state=new，未合入任何树）+ 本地 4 行 `iris_vb2_signal_eos()` 垫片 + 我方 colorspace 补丁（v2/v3 已于 2026-11-28 实发；v3 patchwork 175036 `under-review`，自 11-27 Bryan 后 0 人类回复）。
- 7.4 上游 iris 改的是另一主题（`formats[]` 去索引 + `ubwc_cfg` 门控，33 文件 +2606/−110）；静态判读（`reports/iris-static-s274-20261211.md`）：0003 在本板语义等价（走 ubwc 分支），已在 vk205 framemd5 实跑验证。**抬基线（7.5 等）时必须在 7.4/新形状上重贴这 12 文件并重跑 framemd5**，不能凭 `git am` 零冲突判过。
- droid-juicer `!46`（Lenovo elden 固件配置）含 `qcom/vpu/vpu35_p4.mbn` 条目，等维护者合入；上游 linux-firmware **不可分发**该 vendor 件，属分发边界（`versions/firmware-manifest.tsv` 记 `vendor-only`）。
- 本轮结论：A 线**无新增缺口**，只差一次 vk212 上的 framemd5 复跑取证；V13 投递执行在 12-21 日位。

---

## B. GPU 驱动版本与装载（msm/Adreno 830 + Mesa/Vulkan）

### B.1 版本链（内核 ↔ 用户态）

| 层 | 当前值（2026-12-20） | 证据 / 备注 |
|---|---|---|
| 内核 | vk212 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；树 `out/kernel-r102/wt` @ `0c176e8fd` | 父代理实测；`versions/vk-registry.tsv` vk212 行；boot_b 签名件 sha `d7265948…e46b41` |
| 内核 GPU 侧 | 7.4-rc6 原生 a830/gmu；`gmu@3d6c000/0x32000`（上游形态，0015 `20eec1dc8` 取上游）；板级 `&gpu compatible = "qcom,adreno-44050000"`（0017 `9dbafbc01`）、`a8xx_catalog.c:1536 chip_ids 0x44050000`（0014 `c50063edc`）；`&gpu_zap_shader firmware-name = "qcom/sm8750/gen80000_zap.mbn"`（0018 `06781135f`） | `out/kernel-r102/wt/arch/arm64/boot/dts/qcom/{sm8750-lenovo-elden.dts,sm8750.dtsi}`、`a8xx_catalog.c:1536`。注：`DEVICE/CAPABILITIES.md` 行 3 的 `3d37000/0x68000` 是 11-27 旧值；PITFALLS #900 A/B 已证 GMU 地址非故障因，vk212 取上游 `3d6c000` |
| GPU 固件 | `gen80000_{gmu,sqe,aqe}` 与上游同 sha；`qcom/sm8750/gen80000_zap.mbn`（12,088 B）在位；GMU 固件 `v5.1.25`。**zap 件不可换上游 test-key 同名件**（T83 实测 TZ -22） | `PITFALLS #900`：7.4 把 zap `firmware-name` 从 SoC dtsi 挪到板级，板级不补就 `gpu hw init failed: -2` + GMU OOB 超时死循环 |
| 用户态 Mesa | Debian forky/sid **Mesa 26.3.2-2**（官方包，1082 包根） | 父代理实测；根为 12-19 建的 forky/sid 新根 |
| Vulkan / GL | Vulkan **1.4.363**，driverVersion **26.3.2**（Turnip/freedreno）；GL renderer **Adreno (TM) 830** | 父代理实测。T89 记录：26.3.x 报 `830v1`、26.4/main 起改名 `830`；**两串都算过** |
| 桌面合成器 | 官方 sid `phoc`/`phosh` 0.59.0（**无 fork divert/hold**；`reports/device-nav-intent-test-20261219.md` 记 phoc `0f2b6bd8` = stock 0.59.0-1） | fork 5 件未覆盖（旧 trixie 期件留档，另线裁决） |

版本链结论：
- `2061a5ee`（Mesa 2026-08-19，MR !43878，DRM chip_id `0xffff44050001`）已随 **26.3** 进入 Debian sid；
- `78f9b71d`（Mesa 2026-10-02，MR !42828，`VK_EXT_device_memory_report` lazy memory 空指针修复）也在 **main/26.3**（Denial 26.1.6 的 `elden-mesa-turnip-lazyfix` 本地 backport 因此不再需要）；
- 本机当前跑官方 **26.3.2-2**，同时认 `0xffff44050000` 与 `0xffff44050001`。

### B.2 装载判据（只读命令，逐条可复跑）

内核侧：

```sh
uname -r                                                      # 7.4.0-rc6-…g0c176e8fd5eb
cat /proc/device-tree/soc@0/gpu@3d00000/compatible; echo      # 期望 "qcom,adreno-44050000"（切 5001 后变 …0001）
ls -l /dev/dri/card0 /dev/dri/renderD128 /sys/class/devfreq/3d00000.gpu
dmesg | grep -c 'gpu hw init failed'                          # 期望 0
dmesg | grep -c 'Timeout waiting for GMU OOB'                 # 期望 0
dmesg | grep -c 'Loaded GMU firmware v5.1.25'                 # 期望 ≥1
dmesg | grep -c 'Unknown GPU revision'                        # 期望 0
dmesg | grep -cE 'version magic|request_firmware failed'      # 期望 0
ls -l /lib/firmware/qcom/sm8750/gen80000_zap.mbn              # 应存在（12088 B）
lsmod | grep -c '^msm'                                        # 期望 ≥1
```

用户态（桌面会话内；`su - xuqianhui1001` + `XDG_RUNTIME_DIR=/run/user/1001`）：

```sh
journalctl -b -t phoc | grep -E 'EGL driver|GL renderer'
# 期望：[render/egl.c] EGL driver name: msm / [render/gles2/renderer.c] GL renderer: Adreno (TM) 830（或 830v1）
journalctl -b | grep -c 'unsupported GPU id'                  # 期望 0
eglinfo -B | grep -iE 'renderer|vendor'                      # 期望 Adreno (TM) 830 / freedreno
vulkaninfo --summary | grep -iE 'deviceName|driverVersion|apiVersion'
# 期望 deviceName=Adreno (TM) 830、driverVersion=26.3.2、apiVersion=1.4.363（版本串以实际输出为准）
ls -l /proc/$(pidof phoc)/fd 2>/dev/null | grep -c renderD128 # 期望 ≥1（zero-to-desktop S12：0 = 软合成假绿）
systemctl --failed --no-legend | wc -l                       # 期望 0
```

包/台账侧（新根审计项，本轮未在设备上执行）：

```sh
dpkg -s mesa-libgallium libegl-mesa0 mesa-vulkan-drivers | grep -E '^(Package|Version):'
dpkg -V mesa-libgallium libegl-mesa0 mesa-vulkan-drivers      # 期望无输出（官方原件）
dpkg-divert --list | grep -iE 'mesa|freedreno|phoc|phosh|stevia'   # 新根期望无 divert 行
apt-mark showhold                                             # 期望无旧根遗留 hold（或只有明确登记项）
```

**假绿提醒**（`reports/s2-74-device-20261211.md` vk203 教训）：`phoc=1` / `systemctl --failed=0` 不能证明 GPU 在用——phoc 可退化软渲染；必须看 `EGL driver name: msm` + renderer 名 + `renderD128` 打开数，并确认 `gpu hw init failed`/`GMU OOB` 为 0。

### B.3 chip id / 5001 历史口径（T89/T70）是否仍需本地件

- **真相口径（不变）**：a830 v1 硅片报 `0x44050001`；上游 7.4 的 `a8xx_catalog.c` + `sm8750.dtsi` 用 `0x44050001`；Mesa 侧是 `0xffff44050001`。
- **历史绕行**：
  - 2026-11-29 T70 / vk199：内核升 5001 + 自编 Mesa 26.1.6 打 1 行 `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1")`，本地件靠 `dpkg-divert` + `apt-mark hold`（#654）活；
  - 2026-12-02 T89（forky 26.2.7）：同样 1 行 device-table 补丁 + 自编 `libgallium`/`libEGL_mesa`；要点 = soname 必须带 Debian 修订号（#820/#781）；
  - 2026-12-11 分叉收敛：因 forky 26.2.8 不认 5001，短时改回「内核 5000 + 发行版 Mesa」；当时结论 = 等 Debian 跨到 26.3 再切 5001；
  - 2026-12-18 Denial 26.1.6 线还做过 `libvulkan_freedreno.so` lazyfix divert（`elden-mesa-turnip-lazyfix`，登记在 `versions/local-bins.tsv`）；
  - **2026-12-20 现态**：新根是 forky/sid 官方 **Mesa 26.3.2-2**（上游 26.3 已含 5001 表项 + lazyfix + 改名）。**⇒ T89/T70 的本地 Mesa 件全部不再需要；不新装、不重打。**
- **vk212 内核侧**：仍保留 0014（catalog 5000）+ 0017（板级 DT 5000）——这是 26.2.x 时代的临时迁就，**Mesa 26.3.2 同时认 5000/5001，所以现在不改也能用**。是否切回 5001 是**可选上游对齐清理**（需重编内核/刷 `boot_b`/冷启，不是主机侧可完成）；若做，须同时撤 `c50063edc` 与 `9dbafbc01`（或重放为「catalog+DT 同回 5001」），否则 DT 串与 catalog 成对性破坏 ⇒ `Unknown GPU revision`（T69 阴性对照 `dtsonly` 教训）。
- **旧账漂移（本轮未改 SSOT）**：`versions/local-bins.tsv` 仍登记 4 条本地 divert（`/usr/bin/phoc`、`/usr/bin/phosh-osk-stevia`、`/usr/bin/phosh-mobile-settings`、`/usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so`）；新根（12-19）为官方 sid 件、`device-nav-intent-test` 实测 phoc 为 stock 0.59.0-1 无 divert。**这是台账 vs 新根的真实不一致**，下一轮只读核对 `dpkg-divert --list`/`apt-mark showhold` 后由父代理决定如何收口（本报告不改）。

### B.4 验证与回滚

- 验证：按 B.2 全套；最小放行集 = `EGL driver name: msm` + renderer `Adreno (TM) 830`（或 `830v1`）+ `journalctl -b | grep -c 'unsupported GPU id'`=0 + `renderD128` 打开≥1 + `gpu hw init failed`=0 + `GMU OOB`=0 + `systemctl --failed`=0。
- 回滚：
  - 内核/GPU：回滚自签件 vk212（`boot_b` 读回 sha `d7265948…e46b41`；主机件 `out/denial-step2-20261219/boot_b-rollback-vk212.img`）或前一版 `out/boot-elden-vk211.img`。**换 UTS 必须整套 `/lib/modules/<UTS>` 部署**（PITFALLS #779），且必须全量 ramdisk（PITFALLS #780），不要用 slim 件。
  - 用户态：当前是官方包，回滚 = 重装同版 `mesa-libgallium`/`libegl-mesa0`/`mesa-vulkan-drivers`（`apt-get install --reinstall <包>=26.3.2-2`）。若只读审计发现旧根遗留 divert：按 `dpkg-divert --remove --divert <path>.dpkg-dist <path>` + 还原 `.dpkg-dist` + `apt-mark unhold` 处理（旧 Denial 线回滚口径见 `archive/20261219-denial-line/denial-vulkan-fix-20261218.md` §0/§4.1）；换任何发行版同名件必须 `dpkg-divert` + `apt-mark hold`（#654）。
  - 若未来自编 Mesa：必须保持 `VERSION` 全版本号（soname/VERDEF，PITFALLS #820/#781），验收必须含 `gbm` 消费者（不能只看 phoc + grim）。

### B.5 上游化/缺口

- 内核侧仍属「本地件」的 GPU 相关：`zap` 板级 `firmware-name`（7.4 上游要求板级声明，属必要本地件，随板 DTS 上游化）；`0014/0017` 的 5000 降级是临时件，未来可删；T69 C 类（gdsc `HW_CTRL_SKIP_DIS`、dispcc、PCIe ACTIVE_WAKEUP 等）与板级 DTS 的迁移按 M3/E 系列处理。
- Mesa 侧：5001/lazyfix 均已上游，无我方 Mesa MR 待发；T89 可结项。
- 风险提醒：T124 GPU hang 历史（7.3.1 上 GMU OOB → hangcheck → GPU reset；7.3.6 上 4 种压力 7 min 未复现，先兆 `DSI-1 atomic commit EBUSY` 可复现）**仍未结项**；本报告不把它算作已解决。若在 Mesa 26.3.2 / vk212 上复现，先抓 `dmesg` GPU/GMU/hangcheck 段与 `journalctl -b -t phoc`（`GPU reset (guilty)`），按 T124 归因三选一。

---

## C. 传感器部署（安全态 → 恢复链）

### C.1 现态（安全态，2026-12-20）

父代理实测 + `reports/sensorspd-safety-state-recheck-20261219.md`（12-20 10:29 只读复核）：

| 项 | 值 | 判定 |
|---|---|---|
| `elden-sensorspd` | `disabled / inactive / dead`，本 boot 无 journal 条目；无 `multi-user.wants/elden-sensorspd.service` | 安全态（无自动 attach） |
| `elden-sensorproxy-sync` | `enabled / inactive (dead, Result=success, Type=simple)` | 安全态；无 sensorspd 时脚本秒退（`elden-sensorspd not active - nothing to sync`），不再阻塞 boot（12-19 改） |
| `iio-sensor-proxy` | `static / inactive / dead`；系统 D-Bus 无 `net.hadess.SensorProxy` | 安全态预期 |
| `hexagonrpcd`、`hexagonrpcd-adsp-sensorspd` | **masked / inactive** | 安全态；**绝不要 unmask**（#732） |
| FastRPC / remoteproc | `/dev/fastrpc-adsp`（`crw-rw---- fastrpc fastrpc`）、`/dev/fastrpc-cdsp(/secure)` 在；`remoteproc0/1` = running；`qrtr-lookup` 有 `400 Snapdragon Sensor Core service` | 链路底层在 |
| SSC served root | `/var/lib/hrpcd-root`：`sns_reg.conf` 271 B sha `577bae86…`；`sensors/config/` 139 真 json；`sensors/registry/` **扁平 345 文件**（无 `registry/registry`；`DIR` 3 B、`sns_reg_version` 9 B、`parsed_file_list.csv` 15719 B）；仓库 `out/denial-sensors-20261218/stage/hrpcd-config.manifest` 对账 **140/140 OK** | ✅（12-20 复核） |
| 可执行件 | `/usr/local/bin/hexagonrpcd-patched` 68,704 B 静态件 sha `55ac86a0…`（= 12-18 验证件）；`/usr/local/lib/libhexagonrpc.so.0.5` **不存在** | ✅（12-20 已恢复旧静态件） |
| overlay `/var/lib/hexagonrpc` | **非空**：4 件 `cam_registry_dump.txt` 18628 / `registry/fstempfile` 6851 / `registry/registry/DIR` 3 / `registry/sns_reg_version` 9（mtime 12-19 21:53） | ❌ **阶段二前须备份并清空**（否则污染成功判据） |
| 备份 | `/var/lib/hrpcd-root.bak-20261219` 在 | ✅ |
| 取证通道 | 12-20 10:29 `scripts/forensic-channel.sh --check` = PASS（串口 logger active + 新鲜、pstore/blk 挂载/attached、kdump loaded=1/crash_size=805306368；ramoops 按设计 disabled） | ✅（阶段二前须重跑） |
| D22 | `⛔ 挂起（2026-12-08 用户裁决；重开 = 用户放行）` | ❌ 人工门 |

相关 unit 真源：`packaging/elden-userland/files/etc/systemd/system/elden-sensorspd.service`（`Type=simple`、`TimeoutStartSec=120`、`TimeoutStopSec=15`、`Restart=on-failure`、`RestartPreventExitStatus=4`、`StartLimitBurst=3/300s`、`User=fastrpc`）；`rootfs/debian/units-extra/elden-sensorproxy-sync.service`（`Type=simple`）；`packaging/elden-userland/files/usr/local/sbin/elden-sensorspd-start`（`hexagonrpcd-patched -f /dev/fastrpc-adsp -d adsp -s -R /var/lib/hrpcd-root/ -O /var/lib/hexagonrpc`）；udev `81-libssc-elden.rules`（`ssc-accel ssc-proximity ssc-light ssc-compass` + `ACCEL_MOUNT_MATRIX="-1,0,0;0,1,0;0,0,-1"`）、`60-hexagonrpcd-elden.rules`（`/dev/fastrpc-adsp` owner/group fastrpc 0660）；`/etc/tmpfiles.d/hexagonrpc.conf`（`d /var/lib/hexagonrpc 0755 fastrpc fastrpc -`）。

### C.2 恢复链（SSC/QMI → fastrpc → hexagonrpcd → elden-sensorspd → iio-sensor-proxy）

#### 前置门（全部只读；缺一不可）

1. **人工门**：用户在场（可物理 POR）+ 用户书面放行重开 D22；设备串行窗口（`scripts/device-lock.sh` 持锁，无并行 peer）；已约定「一轮一次、失败即停手、失败后回收日志」。
2. **取证通道**：`scripts/forensic-channel.sh --check` 必须 `VERDICT: PASS`（rc=0）；风险动作前 `--arm sensorspd-r1`。通道能抓 ADSP `PDM … crash` / `fatal error received` / `crash detected` / `serial closed`（12-19 21:24 已实证）；抓不到 APSS panic dump（由 kdump 负责）。
3. **served-root 只读门**（建议固化成 `scripts/sensors-served-root-gate.sh`，当前**尚未存在**，属主机侧后续可补）：
   - `wc -c /var/lib/hrpcd-root/sensors/sns_reg.conf` = 271，`sha256sum` = `577bae86c5cc0521c41514459c0a6b81655c911f1225fdf32165ad145d96f2ee`；
   - manifest 校验 = **140 OK / 0 FAILED**（manifest 当前不在设备：宿主先 `scripts/device-ctl put out/denial-sensors-20261218/stage/hrpcd-config.manifest /tmp/hrpcd-config.manifest`，设备上 `cd /var/lib/hrpcd-root/sensors && sha256sum -c /tmp/hrpcd-config.manifest | grep -c ': OK$'` = 140；或把 manifest 经 stdin 喂给 `sha256sum -c -`。**不要**用 9 B 测试桩 `hosttest/root-flat/sensors/sns_reg.conf`，sha `e4f056fd…`）；
   - `test ! -d /var/lib/hrpcd-root/sensors/registry/registry`；`find /var/lib/hrpcd-root/sensors/registry -maxdepth 1 -type f | wc -l` = 345；`DIR` 3 B、`sns_reg_version` 9 B（`version=1`）、`parsed_file_list.csv` 15719 B；
   - 二进制可加载：`/usr/local/bin/hexagonrpcd-patched` sha = `55ac86a0…`（68,704 B 静态件；或经批准换 `42ebf2a5…` 候选，见下）；`-h` 出 usage（不是 `--version`；`--version` 非法选项 rc=4 是正常）；无 `libhexagonrpc` 依赖；
   - overlay 空且 fastrpc 可写：`find /var/lib/hexagonrpc -mindepth 1 | wc -l` = 0；`su -s /bin/sh fastrpc -c 'test -w /var/lib/hexagonrpc'` = 0；`/var/lib/hrpcd-root` 与 `sns_reg.conf` 对 fastrpc 可读；
   - `fastrpc` 用户/组存在（uid 975/gid 994 历史值）；`/dev/fastrpc-adsp` 权限 `crw-rw---- fastrpc fastrpc`；`remoteproc0` = running；`qrtr-lookup | grep -E '^ *400 '` 命中；`udevadm info -q property /dev/fastrpc-adsp` 含 `IIO_SENSOR_PROXY_TYPE`（含 `ssc-accel`）与 `ACCEL_MOUNT_MATRIX`；
   - systemd 安全态：`elden-sensorspd` = disabled（无 wants 链接）；`hexagonrpcd*` = masked；本 boot `journalctl -b -u elden-sensorspd` 无成功 attach（**同一 boot 只能 attach 一次**，#741）；`elden-sensorproxy-sync` = enabled/inactive；
   - 用户态包与防回滚：`TARGET=root@192.168.7.1 bash scripts/deploy-ssc-sensors.sh --check`（`iio-sensor-proxy`/`libssc2`/`libssc-bin`、`libssc.so.2`、`qrtr 400`、udev 两属性、pin/hold；注意该检查含 Has* 属性项，在安全态下会红——判读时只看包/udev/pin 项，或先记录安全态预期）；`apt-mark showhold` 含 `iio-sensor-proxy`/`libssc2`/`libssc-bin` 3 包；pin 文件 `/etc/apt/preferences.d/elden-iio-sensor-proxy.pref`（`Pin: version 3.9*`/1001）。
4. **overlay 清理（设备写，阶段二第一步）**：先留清单/字节数基线，再备份并清空（如 `mv /var/lib/hexagonrpc /var/lib/hexagonrpc.bak-<ts> && install -d -o fastrpc -g fastrpc -m 0755 /var/lib/hexagonrpc` 或删内容）；判据 = 空 + fastrpc 可写。否则「attach 失败也看到 4 件」会污染成功判据。

#### 步骤（设备窗口，本轮不执行；保持 disabled 单次 start）

0. 前置门全绿 + 已备份 `/var/lib/hrpcd-root`（已有 `.bak-20261219`）与 overlay。
1. **二进制选择（单变量，二选一）**：
   - 基线：静态 `55ac86a0…`（12-18 已成功、12-20 已恢复在机）；
   - 候选：`out/hexagonrpc-pr31-20261220/hexagonrpcd-patched.static` sha `42ebf2a5…`（83,944 B，12-20 已单次手工上机验证：无 `sns_reg_version`/`parsed_file_list.csv` 两条 ENOENT、空 overlay 自动建目录树、三属性 true；验证后设备已恢复旧静态件）。若采用则先备份旧件并记录多出 `parsed_file_list.csv 15719 B` 的 overlay 形态。
2. 起取证窗：`scripts/forensic-channel.sh --arm sensorspd-r1`（验证串口 token 命中，写 `out/forensics/sensorspd-r1.arm`）。
3. **单变量 start（仍 disabled，不 unmask、不 enable）**：
   ```sh
   scripts/device-lock.sh timeout -k 5 40 ssh -o BatchMode=yes root@192.168.7.1 \
     'systemctl reset-failed elden-sensorspd 2>/dev/null; systemctl start elden-sensorspd'
   ```
   等 ~10 s 读判据；若发生复位，等 ~40 s 自回后再读（只做一次，不盲目重试）。
4. 成功判据（全绿才算过）：
   - 无 `serial closed`；`journalctl -b -u elden-sensorspd` 有 `Started elden-sensorspd.service`，无 `libhexagonrpc`/`invalid ELF header`/`status=127`；
   - `systemctl show -p ActiveState,SubState,Result,NRestarts,ExecMainStatus elden-sensorspd` = `active/running/success/0/0`；`ps -o etime -C hexagonrpcd-pat` **> 180 s**（#772 常驻判据；短窗口可先确认 NRestarts=0 + 持续存活并按窗口长度记录）；
   - journal 无 `Could not open /mnt/vendor/persist/sensors/registry/registry/DIR for writing`、无 `sns_registry_4` 类拒读；
   - overlay 文件字节数（#744：**看字节数，不看 ssccli 有数**）：基线静态件期望 `cam_registry_dump.txt` 18628 / `fstempfile` 6851 / `sns_reg_version` 9 / `registry/DIR` 3（PR31 候选件另含 `parsed_file_list.csv` 15719，共 5 件、全量重写）；
   - 起代理：`systemctl start --wait --wait-timeout=180 elden-sensorproxy-sync.service`（或 `systemctl start iio-sensor-proxy`）⇒ `busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer HasAmbientLight HasProximity` = `b true` ×3；`ssccli --sensor accelerometer` 连续出值（Z ≈ ±9.5–9.7 m/s²）；`systemctl --failed` = 0；`remoteproc0` = running；
   - 全栈验收可跑 `bash scripts/denial-sensors-verify.sh`（只读；11 项）与 `TARGET=root@192.168.7.1 bash scripts/deploy-ssc-sensors.sh --check`；注意 `AccelerometerOrientation`/`AccelerometerTilt` 常态 `undefined` **不是故障判据**（需 claim + 物理姿态变化；r71/12-18 已有定论）。
5. 仅当 4 全绿：才 `systemctl enable elden-sensorspd` + `--arm` + **冷启一次**（S-with），按 `reports/sensorproxy-sync-boot-policy-20261219.md` §5.2 判据（串口无跨 boot `serial closed`、`journalctl --list-boots` 只多 1、overlay 字节、三属性 true×3、`--failed=0`、blame 无 sensorproxy 阻塞）。`hexagonrpcd*` 始终保持 masked；不要 `unmask`。
6. 若 4 失败（复位/崩溃）：
   - 判据串（串口切片 / pstore console 归档）：`PDM: service 'qsh_process' crash`（`EX:qsh_process:0x4:sns_registry_4:0x74` = config/registry 供给面；`EF:qsh_process:…sns_registry_sensor.c:309` = 空/坏配置族）、`qcom_q6v5_pas … fatal error received`、`crash detected in adsp: type fatal error`、`recovering adsp`、`serial closed`；若出现 `Kernel panic` 或新 `/var/crash/dmesg-kdump-*`，走 APSS panic 路径（kdump），不是本路；
   - 等自回 ~40 s；确认 `elden-sensorspd` 仍 disabled（未 enable 的前提）；`scripts/forensic-channel.sh --collect sensorspd-r1`；**不要** `remoteproc stop`（#773）；一轮一次，停手复盘；
   - 若不自回：用户物理 POR；若曾误 enable 进入崩循环：零写盘救援 `python3 scripts/boot-img-cmdline.py <img> --append "systemd.mask=elden-sensorspd.service"` + `fastboot boot`（#732；注意 root label 与现根匹配问题）或 initramfs SSH 挂 `/dev/sda17` 删 wants 链接（#732 既有配方）。

#### 回滚 / 收安全态

```sh
systemctl disable --now elden-sensorspd
systemctl stop iio-sensor-proxy
# 保持 hexagonrpcd* masked（绝不 unmask）
# 若改过 -R 树：用 /var/lib/hrpcd-root.bak-* 还原；overlay 用备份还原或留空
# 若换过 hexagonrpcd-patched：恢复原静态件 55ac86a0… 并 sync + 复核 sha
systemctl reset-failed elden-sensorspd 2>/dev/null
systemctl --failed --no-legend | wc -l    # 期望 0
```

整栈卸载（仅当用户要完全撤回）：按 `archive/20261219-denial-line/denial-sensors-20261218.md` §4 的命令（unhold、删 pin/udev 规则、删 `/var/lib/hrpcd-root`、`/var/lib/hexagonrpc`、`/usr/local/bin/hexagonrpcd-patched`、start/sync 脚本；**不要** `unmask hexagonrpcd*`）。注意在新 forky/sid 根上 `libssc` 等包可能是发行版原生版本，删前先查 `dpkg -S`。

### C.3 特别标注：历史 remoteproc / 复位风险与必须的人工项

| 坑 | 判据 / 约束 | 对我们的操作约束 |
|---|---|---|
| **#692 / #737** | ADSP attach 期断言 → `fatal error received` → `recovering adsp` → 整机静默复位（无 Oops，journal 截断）；串口+pstore/blk 已能采到 | 恢复前必须 `forensic-channel.sh --check` PASS + `--arm`；错配方（9 B 桩/嵌套 registry/动态件）会重现 12-19 21:24 事故 |
| **#773** | `echo stop > /sys/class/remoteproc/remoteproc0/state` 会**整机复位**（SSH 立断，~1 min 自回）；ADSP stop 同样（#737） | **禁止**把 remoteproc 当 DSP 开关；清 DSP 侧状态（PD 泄漏/ENOSPC）**只能 reboot**；`check-shell-hygiene.py` H6 静态禁止写 remoteproc state |
| **#772** | `Type=oneshot` + 超时每 ~190 s 杀常驻 rpcd ⇒ 每次泄漏 DSP PD ⇒ 最终 attach 返 DSP `ENOSPC(28)`，传感器静默死 33 h；只有 reboot 能清 | unit 必须 `Type=simple` + `RestartPreventExitStatus=4` + `[Unit] StartLimitBurst=3/300s`；`NRestarts=0`、`ps -o etime` > 180 s；出现 ENOSPC 不要反复 start |
| **#732** | `unmask` 一个本来 enabled 的 unit = 开机自启 ⇒ 崩循环 | 全程保持 `hexagonrpcd*` **masked**；永不用 `unmask` 做「临时允许一次」；临时只做 `systemctl start`（且先确认无 `.wants` 链接） |
| **#741** | 同一 boot 只能 attach 一次（DSP default listener 槽位占住；二次报 `Could not register ADSP default listener`） | 一轮窗口一次 `systemctl start`；失败后不要同 boot 重试，走 reboot（经批准） |
| **#744** | `'w'` 不截断；overlay 写丢失时 `ssccli` 仍可能有数 ⇒ 假绿 | 验收必须含 overlay 字节数 + 三属性 true，不能只看 `ssccli` |
| **#740** | 硬复位前未落盘的文件会变同尺寸全 0 | 每次部署后 `sync` 并读盘复核 sha；失败的二进制不要靠 `--version` 硬猜，用 sha 核对 |
| **#654** | 替换发行版同名件必须 `dpkg-divert` + `apt-mark hold` | 传感器包/iio-sensor-proxy 防 apt 回滚走 pin+hold；GPU/桌面旧 divert 若存在须按台账处理 |

**必须的设备串行窗口与用户物理项**（agent 不能代做）：
- 用户在场并**书面放行 D22**；
- 设备窗口由 `scripts/device-lock.sh` 串行持有，窗口内不并行其它设备任务/peer；
- 用户可做**物理 POR**（长按电源 10 s）兜底；若误 enable 进崩循环，用户可物理进 fastboot/恢复；
- 观测期间不要用 `remoteproc stop`，不要拔线/抢 `/dev/ttyACM0`（常驻 logger 独占，只用 `scripts/serial-console.sh` 交互）；
- 传感器功能验收的人肉项：倾斜/横置 3 s 看旋转（前提是 phosh/会话 claim 正常；当前新根 phosh 为官方 0.59.0，旧 reclaim 补丁未覆盖，自动旋转可能仍受 r71 的 claim 竞态影响——**传感器出数 ≠ 自动旋转已保证**；若要转绿，需按 T121/r71 另核 phosh 件与 `S5` 判据）；
- `monitor-sensor` 在 ssh 会话报 `Sensor claim not allowed` 属 logind 会话策略，不是故障。

---

## D. 风险、门序与本轮边界

### D.1 风险清单（按严重度）

1. **传感器 attach 整机复位（最高）**：错配方/错误用桩会触发 ADSP 断言 → 板级复位；缓解 = 全部前置门 + 取证窗 + 单变量 + 用户在场 + 物理 POR；失败先 `--collect`，不 `remoteproc stop`、不 enable。
2. **固件/根重建丢件**：vpu35_p4.mbn（以及 `gen80000_zap.mbn` 等）在 rootfs 重建后必须补回；不可由上游 test-key 件替代；`firmware-audit --check` 作为门。
3. **假绿判据**：iris 看 `frame=90` 不够（需 A0 4 格式 + framemd5 90/90 + 0 错误串）；GPU 看 `phoc=1` 不够（需 `EGL driver: msm` + renderer + renderD128 打开 + 0 OOB/init failed）；传感器看 `ssccli` 不够（需 overlay 字节 + 三属性）；overlay 残留会污染失败判据（阶段二前清）。
4. **台账/新根漂移**：`versions/local-bins.tsv` 4 条 divert 与 forky/sid 新根官方件不一致；fork 5 件未覆盖；`topbar-color` 标定漂移；这些不阻塞本路线三项，但收口前应只读核对并由父代理决定 SSOT 更新（本报告不改 SSOT）。
5. **T124 GPU hang 未结项**：新内核/Mesa 组合上需继续窗口守候；出现 `hangcheck detected gpu lockup`/`GMU OOB` 先抓证，不直接归因。
6. **基线抬升**：iris 12 文件背未合 1222157，7.5 拾基线必须重贴并重跑 framemd5；5001 切换要把 catalog/DT 成对改（否则 `Unknown GPU revision`）。
7. **`elden-time-baseline.service`**：3m20 级 boot 阻塞（独立既有项，与传感器/sync 无关）；不要误记到传感器头上。

### D.2 门序（建议顺序，逐门留读数）

| 门 | 内容 | 需要设备写/重启？ | 建议时机 |
|---|---|---|---|
| **G0 主机侧审计/备料（本轮已完成）** | 读报告/树/台账；`sha256sum backup/fw/vendor/firmware/vpu35_4v.mbn`（`9f6352d5…`/2392776）；`bash -n out/iris-r74/framemd5-procedure.sh`；核对 `out/kernel-r102/wt` HEAD `0c176e8fd`、DTS/catalog 值、zap 名；核对 `out/hexagonrpc-pr31-20261220/hexagonrpcd-patched.static`（`42ebf2a5…`）与 `out/denial-sensors-20261218/...`（`55ac86a0…`）；列出门序与判据 | 否（只读本机） | 本轮 |
| **G1 设备只读复核** | `device-ctl who`；`uname -r`；`firmware-audit.sh --check`；`deploy-ssc-sensors.sh --check`（按安全态判读）；`forensic-channel.sh --check`；`zero-to-desktop-check.sh`；`dpkg -divert/hold` 与 `dpkg -V mesa-*`；`v4l2-ctl --info`；`eglinfo`/`vulkaninfo`；overlay 当前清单；`scripts/device-lock.sh` 持锁 | 只读（不启停、不写） | 首个低风险窗口 |
| **G2 iris 功能复跑** | [H.264 与 HEVC 对帧](../../daily-next/media/reports/iris-vk212-20270101.md)，每路 90 帧；A0–A4 | 仅设备 /tmp 写 + 普通桌面用户解码 | G1 后、用户会话窗口 |
| **G3 GPU 5001 可选清理** | 撤 0014/0017（catalog+DT 同回 `44050001`）重编内核 + 模块 + 刷 `boot_b` + 冷启；判据 = G1 GPU 集全绿；回滚 = vk212 签名件 | **是**（内核构建 + 刷写 + 重启） | 仅用户明确要求上游对齐时；非必须 |
| **G4 传感器单变量 attach** | 用户放行 D22 + 在场；清 overlay + 备份；`--arm`；单次 `systemctl start`（保持 disabled）；成功/失败判据；失败 `--collect` 并停手 | **是**（启服务/写设备；失败可能整机复位） | 用户窗口 + 取证通道 PASS 后 |
| **G5 sensorspd enable + 冷启验证** | 仅 G4 全绿后：`enable` + `--arm` + 冷启一次；S-with 判据 | **是**（重启） | G4 通过后、用户在场 |

### D.3 本轮仅主机侧可做项 vs 需上机项

**本轮仅主机侧已做/可做（无设备写）**：
1. 新建本报告（`reports/route-plan-20261220-hw.md`）；不改任何已有文件、不 commit。
2. 主机侧资产核对（已执行）：
   - `backup/fw/vendor/firmware/vpu35_4v.mbn` sha256 = `9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7`，2392776 B；`versions/firmware-manifest.tsv:117` 行与之一致（含「不可换上游 `_s7`」注释）；
   - `bash -n out/iris-r74/framemd5-procedure.sh` = OK（脚本含 3 处探针修复）；
   - `out/kernel-r102/wt` HEAD `0c176e8fd`，`a8xx_catalog.c:1535-1536` = `ADRENO_CHIP_IDS(0x44050000)`（注释写明临时迁就 Mesa <26.3.1）；板 DTS `gpu compatible = "qcom,adreno-44050000"`、`gpu_zap_shader firmware-name = "qcom/sm8750/gen80000_zap.mbn"`；SoC dtsi `gpu compatible = "qcom,adreno-44050001"`、`gmu@3d6c000/0x32000`；
   - `out/hexagonrpc-pr31-20261220/hexagonrpcd-patched.static` sha `42ebf2a5…`（83944 B）；`out/denial-sensors-20261218/build/hexagonrpcd-patched.static` sha `55ac86a0…`（68704 B）；
   - 确认 `out/denial-sensors-20261218/stage/{hrpcd-config.manifest,hrpcd-config.tar,elden-iio-sensor-proxy.pref,60-hexagonrpcd-elden.rules}` 与 `out/vendor-extract-20261127/etc-sensors/sensors/sns_reg_config`（真 vendor 271 B 源）、`reports/` 中各项前置盘点口径存在。
3. 可继续做的主机侧准备（不改设备、不改既有文件，需另立任务才落盘）：
   - 起草只读前置门 `scripts/sensors-served-root-gate.sh`（`hexagonrpcd-692-investigation` §4 建议；当前不存在）；
   - 整理 `versions/local-bins.tsv` 与新根 divert/hold 的只读对账清单（本轮不改 SSOT）；
   - 把 A.2/C.2 判据整理成一键只读检查；本报告已给命令。
4. 本轮**不做**：不改 `versions/`、`DEVICE/`、`TASKS/`、`PITFALLS/`、`scripts/`、`packaging/`、`rootfs/`；不 `git add/commit`（父代理收口）；不外发；不触碰 peer 的 39 项脏改动。

**需上机项（由父代理按 G1–G5 门序排窗口）**：
- 只读（低风险）：`device-ctl who`/`uname -r`/`boot_b` sha；`firmware-audit.sh --check`；`zero-to-desktop-check.sh`；`deploy-ssc-sensors.sh --check`；`forensic-channel.sh --check`；iris driver/节点/固件 sha；GPU 装载判据（dmesg/eglinfo/vulkaninfo/renderD128）；`dpkg -divert/list`/`apt-mark showhold`/`dpkg -V mesa-*`；`/var/lib/hexagonrpc` 清单与 `sns_reg.conf`/manifest/registry 只读门。
- 运行/写（需窗口）：G3 可选 5001 内核切换（重编+刷 `boot_b`+重启）；G4 清 overlay/备份 + 单次 `start elden-sensorspd`（+ 若采用 PR31 候选件则换二进制）；G5 `enable`+冷启；任何 rootfs 重建后补回固件。
- **用户物理项**：D22 书面放行；在场 + 物理 POR 兜底；横置/竖持看旋转、目视屏幕/触控（如做端到端验收）；设备锁窗口内不并行操作。

### D.4 证据与指针（复核入口）

- iris：`reports/fw-vpu35-p4-restore-20261220.md`、`reports/iris-static-s274-20261211.md`、`reports/iris-framemd5-s274-20261211.md`、`out/iris-r74/framemd5-procedure.sh`、`archive/20261219-reports-old/iris-backport-1222157-20261127.md`、`reports/t83-a-class-device-r60-20261208.md`、`TASKS/next/T83.md`。
- GPU：`TASKS/next/T89.md`、`TASKS/next/T69.md`、`reports/upstream-replacement-inventory-20261211.md`、`reports/divergence-convergence-20261211.md`、`archive/20261219-denial-line/denial-vulkan-fix-20261218.md`、`reports/s2-74-device-20261211.md`、`PITFALLS` #654/#781/#820/#900、`out/kernel-r102/wt`（HEAD `0c176e8fd`）、`versions/local-bins.tsv`。
- 传感器：`reports/sensorspd-safety-state-recheck-20261219.md`、`reports/sensorproxy-sync-boot-policy-20261219.md`、`reports/hexagonrpcd-692-investigation-20261219.md`、`reports/hexagonrpc-pr31-hardware-verify-20261220.md`、`reports/forensic-channel-serial-ramoops-20261219.md`、`archive/20261219-denial-line/denial-sensors-20261218.md`、`TASKS/dim/D22.md`、`PITFALLS` #692/#732/#737/#741/#744/#772/#773/#740、`scripts/deploy-ssc-sensors.sh`、`scripts/denial-sensors-verify.sh`、`scripts/forensic-channel.sh`。
- 当前态：`DEVICE/README.md` §1.1（12-20 现态）、`DEVICE/CAPABILITIES.md`、`reports/progress-consolidated-20261220.md`、`reports/sensorspd-safety-state-recheck-20261219.md`、父代理 2026-12-20 硬件实测（本报告 §0/§B.1）。
