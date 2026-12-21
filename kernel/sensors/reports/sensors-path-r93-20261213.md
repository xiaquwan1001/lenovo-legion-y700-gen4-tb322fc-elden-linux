# droidloom（G2）传感器「0 → 1」最小可行路径判定（r93 / L3，2026-12-13）

> 任务口径（`.pi/plans/2026-12-13-r93.md` lane L3）：判清 cell 侧**缺哪一层**、三条候选路的**成本与判据**、
> 给出可执行的三级判据 + 阴性对照。**零设备写、零安装、零外发、零 ssh/adb/fastboot、零 git commit**；
> 写面仅本报告 + `out/sensors-r93/**`。
> 证据分级：**[实测-本机]** = 本轮主机上跑出的原始输出（落 `out/sensors-r93/`）；**[实测-源码]** = 只读现查
> `~/src/droidloom` @ `v0.1.0-61-2-g4fd8fc3` 与包内二进制；**[实测-仓内]** = 仓内已落盘报告的设备读数（引到节）；
> **[解释]** = 有依据的机制推断；**[未验]** = 明确未取。
> 不重做判词：`reports/droidloom-cam-sensor-feasibility-r87-20261212.md`（下称 r87）、
> `reports/droidloom-sensors-project-r89-20261212.md`（下称 r89）、`TASKS/next/T131.md`（立项卡）、
> `reports/droidloom-vendor-repack-r91-20261213.md`（下称 r91，P1-b 已判 PASS）。

## 0 结论（一句话 + 数字）

**cell 侧缺的不是"配置"而是三件实物（HAL 可执行件、它的 AIDL rust 库、AIDL 注册面），且 `devInitCheck : -19`
只能由 cell 内出现一个 `android.hardware.sensors.ISensors/default` 服务来翻绿——宿主 D-Bus 桩单独做不到**；
因此最小可行路径 = **"宿主桩探针（半天证 0→1）→ 镜像 fork 落 3 件（1 天持久化）"**，两段都不必动 super 分区。

| 数字 | 值 | 证据 |
|---|---|---|
| 本轮解包的镜像 | `~/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/images/images/vendor.raw.img`，`1 073 741 824 B`，`sha256=33894388…158b88`（= 61 代包内件，与 r91 同 sha） | `out/sensors-r93/00-source-sha.txt` [实测-本机] |
| 全树文件数 | **211**（rdump 交叉核对：`find tree -type f` = 211，与 r91 `07-content-base.tsv` 的 211 一致） | `out/sensors-r93/03-rdump.txt`、`04-tree-sha256.txt` |
| `/vendor/bin/hw` | **11 个**可执行件，**`grep -ci sensor` = 0** | `01-ls-dirs.txt`、`06-missing-layer-greps.txt` C1 |
| `/vendor/lib64/hw` | **2 个** `.so`（`mapper.minigbm.so`、`vulkan.freedreno.so`），**0 个** sensors 件；全树 **`*.so` 形态的 `sensors.<ro.hardware>.so` = 0** | 同上 C1/C2 |
| `/vendor/lib64` | **128 项**（`ls` 130 行 = 126 文件 + `egl/`、`hw/` 两目录 + `.`/`..`），**`grep -i sensor` = 0 行**；但同目录有 19 个 `libandroid_hardware_*_V?.dylib.so`（camera/gnss/power/vibrator…）⇒ **命名约定存在，sensors 不在此列** | 同上 C2 |
| `/vendor/etc/init` | **12 个** rc，**0 个** sensors；**无任何 `init.rc` 定义 sensors service** | 同上 C3 |
| VINTF | 顶层 `manifest.xml` **227 B，只有一个 `<sepolicy>` 块，零 `<hal>`**；`manifest/` 下 **14 份** fragment，**0 份** sensors；`compatibility_matrix.xml` 只列 `android.hidl.manager 1.0` + `system-sdk 37` | `evidence/{manifest,compatibility_matrix}.xml`、C4 |
| 全树搜 "sensor" | 名字命中 **0**；内容命中 **17 个文件**（r93 L4 复核订正：原写 18，`grep -ril --binary-files=text sensor out/sensors-r93/tree | wc -l` 现查 = 17，与本报告自己的 C5 清单行数一致），**全部是框架侧/声明侧**（`plat_pub_versioned.cil`、`vendor_sepolicy.cil`、`vendor_file_contexts`、`app_compatibility.xml`、若干 AIDL 库、apex），**无一为 HAL** | C5 |
| 宿主侧（缺口②） | broker `enum Endpoint` **6 项**、`endpoint_of()` **6 条**、`droidloom-devices.socket` **6 条 `ListenSequentialPacket`**；supervisor 挂载名表 **11 项**（无 `sensors`）；包内二进制 `strings \| grep -ci sensor`：`droidloomd` = **0**、`droidloom-devices` = **0** | §1.4 |
| 代价（推荐路） | 镜像 **3 件**（+1 可选 rc）+ 宿主 **2 件**；**super 重打包 = 否**；`vendor.raw.img` 重打 = **是（12 s 链）**；cell 重启 = **1 次** | §2.4 |

## 1 缺层取证（层 / 路径 / 证据 / 缺失判定）

### 1.1 物料与可复现性

- 源镜像**只读直读**（`debugfs` 不带 `-w`），未复制 1.1 GiB 副本；解包用 `slots run --mb 600`（全局规则 22）：
  `debugfs -R 'rdump / out/sensors-r93/tree'`，rc=0，70 MiB / 211 文件。
  `rdump` 打出的 `Operation not permitted while changing ownership` 行是**非 root 保属主失败**，不影响内容；本轮用逐件 sha 交叉核对内容完整性。
- 逐件内容清单：`out/sensors-r93/04-tree-sha256.txt`（211 行，清单自身 `sha256=90c415d7…7d0c58`）。
  **大件处置**：`out/sensors-r93/tree/`（70 MiB）保留供复核重跑 grep；删掉不损失结论（清单 sha 已在上面）。
- 代次说明：本轮用 **61 代包内件**（设备 12-12 已回滚到 61，`reports/droidloom-64-land-r89-20261212.md` §0）。
  设备现役件与包内件**是否逐字节相同**仍属 **[未验]**（r91 §6 #1 原样承接，需一次零成本设备读）。

### 1.2 四层逐条（原始输出见 `06-missing-layer-greps.txt`）

| # | 层 | cell 内绝对路径 | 本轮原始读数 [实测-本机] | 判定 |
|---|---|---|---|---|
| ① | HAL 可执行件 | `/vendor/bin/hw/android.hardware.sensors-service*` | `ls -l /bin/hw` 13 行 = **11 件 + `.` + `..`**；`grep -ci sensor` = **0**。11 件为 camera.provider / drm.clearkey / gnss / graphics.allocator.minigbm / graphics.composer3 / health.example / power / security.keymint.nonsecure / vibrator / wifi.supplicant / droidloom-authentication | **缺**（连"惰性但存在"都没有） |
| ①b | 旧式 HAL `.so` | `/vendor/lib64/hw/sensors.<ro.hardware>.so` | `/lib64/hw` 只有 `mapper.minigbm.so`、`vulkan.freedreno.so`；`/bin/hw` 里 `.so` = 0 | **缺**（且本 cell 是 AIDL/`target-level 202604`，本来也不走 `sensors.<ro.hardware>.so`） |
| ①c | HAL 的 AIDL 库 | `/vendor/lib64/libandroid_hardware_sensors_V?.dylib.so` | `/lib64` `grep -i sensor` = **0**；同目录 19 个同类件（`libandroid_hardware_gnss_V7.dylib.so`、`libandroid_hardware_camera_provider_V4.dylib.so`、`libandroid_hardware_vibrator_V4.dylib.so`…） | **缺**（这一条是 r87/r89 都**没数到**的新增缺口：HAL 二进制不是自包含的） |
| ② | VINTF 描述面 | `/vendor/etc/vintf/manifest/droidloom-sensors.xml` + 顶层 `/vendor/etc/vintf/manifest.xml` | `manifest/` 14 份 fragment 文件名 0 命中 sensor；顶层 `manifest.xml` 只有 `<sepolicy><version>202604</version>`；`compatibility_matrix.xml` 只有 `android.hidl.manager 1.0` + `system-sdk 37`；**相机样板** `droidloom-camera.xml` = 7 行（`<hal format="aidl"><name>android.hardware.camera.provider</name><version>4</version><fqname>ICameraProvider/internal/0</fqname>`） | **缺**（照相机样板补 1 份即可，7 行级） |
| ③ | init service | `/vendor/etc/init/droidloom-sensors.rc` | `/etc/init` 12 个 rc，0 命中 sensor；**相机样板** `droidloom-camera.rc` = 8 行（`service vendor.camera-provider-droidloom …` / `class hal` / `user cameraserver` / `group camera graphics` / `interface aidl …` / `stdio_to_kmsg`） | **缺** |
| ④ | 传输通道（宿主） | `/dev/socket/droidloom/sensors`（cell 侧视图） | broker `enum Endpoint` 6 项（`main.rs:93-100`）、`endpoint_of()` 6 条（`main.rs:357-367`）、`droidloom-devices.socket` 6 条 `ListenSequentialPacket`；supervisor 的 bind-mount 名表 **11 项**（`development.rs:2020-2032`）**无 `sensors`**；`droidloomd` / `droidloom-devices` 二进制 `strings` 的 `sensor` 命中 = **0 / 0** | **缺**（且不是"权限白名单"级别，是**根本不挂这个 inode**，见 #4.2 的 `if socket.exists()` + 名表） |
| ⑤ | SELinux 域/标签 | `/vendor/etc/selinux/{vendor_file_contexts,vendor_sepolicy.cil}` | **这两层反而是齐的**：`vendor_file_contexts:134` 已有 `/vendor/bin/hw/android\.hardware\.sensors-service(\.multihal)?  u:object_r:hal_sensors_default_exec:s0`；`vendor_sepolicy.cil:131-132/404-407/1717-1787` 已有完整 `hal_sensors_default` 域（exec 转换、`input_device`、`dmabuf`、`sysfs_wake_lock`、`system_suspend` 等） | **不缺**（这是本轮**最有用的发现**，直接省掉一次 sepolicy 改动，见 §2.2 命名技巧） |
| ⑥ | 声明面（假阳性） | `/vendor/etc/permissions/android.hardware.droidloom_app_compatibility.xml` | `:39-43` 声明 5 条 `android.hardware.sensor.{accelerometer,compass,gyroscope,light,proximity}`；`:14` 自述 "no sensor is enumerated" | **矛盾仍在**（与 r87 §1.2 一致）；与 HAL 排期**解耦**，可独立收窄到 3 条 |

### 1.3 SELinux 面的精确读数（决定"要不要多改一个文件"）

```
$ grep -n 'sensor' out/sensors-r93/tree/etc/selinux/vendor_file_contexts
98:/(vendor|system/vendor)/bin/hw/android\.hardware\.sensors-service\.example  u:object_r:hal_sensors_default_exec:s0
134:/(vendor|system/vendor)/bin/hw/android\.hardware\.sensors-service(\.multihal)?  u:object_r:hal_sensors_default_exec:s0
180:/(vendor|system/vendor)/bin/hw/android\.hardware\.sensors@[0-9]\.[0-9]-service(\.multihal)?  u:object_r:hal_sensors_default_exec:s0

$ grep -c 'hal_sensors_service\|hal_sensors_hwservice' tree/etc/selinux/vendor_sepolicy.cil
0
```

**结论（[实测-本机] + [解释]）**：

1. **命名即标签**：把 HAL 二进制命名成 `android.hardware.sensors-service`（**不带** `.droidloom` 后缀）就命中 `:134`
   ⇒ 自动拿到 `hal_sensors_default_exec` ⇒ init 能 `typetransition` 到 `hal_sensors_default` 域。
   现有 droidloom HAL 一律用 `*-service.droidloom` 后缀（camera/gnss/haptics/power/wifi），**若照抄这个习惯会打不中 `:134`**，
   落到 `/vendor/bin/hw` 的通用规则（`vendor_file`）⇒ 域不对 ⇒ 起不来（或起在错的域）。这是**一行命名换一个文件改动**的便宜。
2. **`hal_sensors_service` 在 vendor 侧 0 条 allow**：但**已工作的 camera/gnss/vibrator 同样 0 条**
   （`grep '^(allow hal_camera_default '` 只有 exec/props/fwk find，无 `hal_camera_service`）⇒ 该权限不落在 vendor sepolicy，
   本轮**无法在离线镜像里证伪**，列 [未验]（§4 #4）。**不把它当成新阻断**，但也不承诺"必然放行"。
3. `plat_pub_versioned.cil:85-87/2692-2694` 已映射 `hal_sensors_hwservice` / `hal_sensors_service` ⇒ **类型在 ABI 面上是公开可用的**。

### 1.4 宿主侧缺口的现查（带 文件:行）

| 位置 | 读数 [实测-源码] |
|---|---|
| `runtime/droidloom-devices/src/main.rs:93-100` | `enum Endpoint { Haptics, Camera, Fingerprint, Credential, Location, Brightness }` —— **6 项，无 Sensors** |
| `runtime/droidloom-devices/src/main.rs:357-367` | `endpoint_of()` 六条 `"…sock"` 映射，**无 `sensors.sock`** |
| `packaging/systemd/user/droidloom-devices.socket`（= 包内 `pkg/runtime/usr/lib/systemd/user/…` 逐字相同） | 6 条 `ListenSequentialPacket` + `SocketMode=0666`，第 2 行 `Description=` 把六类写死 |
| `runtime/droidloom-supervisor/src/development.rs:2020-2032` | bind-mount 名表 **11 项**：`clipboard, notifications, media, audio, gpu, haptics, camera, fingerprint, location, volume, brightness` —— **这是"白名单 + 挂载表"同一处** |
| 同文件 `:2046-2049` | 只有 `audio\|gpu\|haptics\|camera\|fingerprint\|location` 映射到 `root/dev/socket/droidloom/<name>`（其余进 `droidloom-framework-host`） |
| 同文件 `:2033` | `if socket.exists()` —— **名表里没有的端点，宿主上有没有 socket 都不会挂进 cell** |
| 同文件 `:167-171` | `/system`、`/system_ext`、`product` 三棵树 `detect_read_only_filesystem`；`:173-184` 镜像两道闸（sparse 拒绝 + 偏移 1080 ext4 magic）——与 r91 §4.1 一致 |
| 包内二进制 `~/.cache/pi-tmp/dl61/pkg/runtime/usr/bin/droidloomd`（5 612 328 B，12-04 20:08） | `strings -a \| wc -l` = 16 583；**`grep -ci sensor` = 0** |
| 包内二进制 `…/usr/bin/droidloom-devices` | `strings -a`；**`grep -ci sensor` = 0** |

> 后两行是任务要求的"二进制字符串能证的部分"：**已装的那一代 droidloom 里根本没有 sensors 这条路的任何字符串**，
> 所以 r89/T131 的补丁面（协议块 + 端点 + socket + 白名单 + 契约）不是"改配置"，是**新增一条通道**。

### 1.5 本轮新增的两条"可省工作量"发现

1. **rc 可以从宿主投影目录里来（镜像已有先例）**：`/vendor/etc/init/droidloom-composer.rc:1` = `import /droidloom/ime/droidloom-home.rc`，
   而 `/droidloom/ime` 的来源是 cell-spec 的 `android_runtime_directories`（`{"source":"/usr/lib/droidloom/current/ime","target":"/droidloom/ime"}`）。
   ⇒ **service 定义不一定非要进镜像**（挂载在 init 解析前完成：`development.rs:873-884` 先 bind 再进 Android）。
2. **目录投影是"代码已支持、只需配置"的面**：`android_runtime_directories` 的校验只有两条
   （`development.rs:253-262` 必须是真实目录；`lib.rs:404-406` target 必须在 `/droidloom` 下且不能就是 `/droidloom`），
   挂载用 `bind_mount_read_only_executable`（`development.rs:1156-1159`）= `bind,ro,nosuid,nodev`（**未加 `noexec`**）。
   ⇒ 一个**只装 socket（和/或 HAL 件）的宿主目录**可以整目录投进 cell，**不需要改 droidloom 任何代码、不需要新增端点、不碰 systemd unit**。
   ⚠️ 与契约文档 `runtime-layout-v1.md:202-208`（"package-owned host directory"）有偏差：代码不校验"package-owned"，
   用 `/run/user/1001/…` 能过，但属于**文档违背**；干净做法是根属主目录（如 `/usr/lib/droidloom/current/sensors` 旁边再建一个运行时可写目录）。

## 2 三条候选路：改动面 / 判据 / 风险 / 推荐

> 先纠一个前提：**"重打包 super" 在任何一条路上都是"否"**。`vendor.raw.img` 是 supervisor 直接 `loop,ro,nodev,nosuid`
> 挂到 `/vendor` 的**独立 raw ext4**（`development.rs:803` + `:1041-1058`；r91 §4.1 已核），与 `super_a` 分区无关，
> 不进 bootloader/AVB 链（r91 §6 #6 [推断]）。三条路的差别只在**镜像件数**与**宿主件数**。

### 2.1 路 A —— 宿主侧桩（抄相机桩粒度，但接口面不同）

**要说清"桩"在这里有两种，别混**：

| 变体 | 内容 | 能否翻 `devInitCheck` |
|---|---|---|
| **A1「braun 型」桩**（= 相机 0→1 的形态：宿主上补一个上游缺的 D-Bus 服务，让 broker 能取到数据） | 宿主 Python + PyGObject 在**系统总线**导出接口（相机桩 = `org.braun.Camera1.Cameras`，`patches-userland/droidloom-camera-stub-20261212/droidloom-braun-camera-stub`） | **不能**。sensors 的缺口不在"broker 取不到数"，而在"**cell 里没有进程去调 broker**"。宿主补 D-Bus 只会让宿主多一个 provider，`devInitCheck` 仍是 `-19` |
| **A2「sensors 端点」桩**（自己在宿主 `sensors.sock` 上讲 DLDEV001） | 宿主常驻进程：`ClaimAccelerometer`（系统总线，`net.hadess.SensorProxy`）+ 按协议帧推样本；socket 放在宿主某目录 | **不能单独**，因为 ① broker 的 6 端点里没有 `sensors.sock` 这一路（§1.4），supervisor 的 11 项名表也不会去挂它 ⇒ cell 里根本看不到这个 inode（除非改用 §1.5 的目录投影）；② 即使通道通了，**cell 里仍无接收方进程** |

**所以 A 的真实定位 = 「探针」而非「落点」**：A2 + 手动把 HAL 二进制 `adb push` 进 cell 并手工 `run`
（不经 init，用 `setsid`/`nohup` 起；需要 cell 内 root 或能 addService 的 uid），可以**在半天内拿到 `devInitCheck : 0` + 事件增长**，
且**不改镜像、不重打包、不需要重启 cell**（HAL 起在 `sensorservice` 之后即可；重启只在"探针跑完恢复原状"时看是否需要）。

- 改动面：**宿主 2 件**（桩进程 + 目录投影配置一行 或 复用 `/droidloom/ime` 的 `import` 面）+ **镜像 0 件**；临时 `adb push` 1 件（会话内，不落镜像）。
- 判据：§3 的 ①②③ 全套都能跑（③ 阴性对照 = 杀桩进程 ⇒ HAL 拿不到列表 ⇒ 退出 ⇒ 重启 cell ⇒ 回 `-19`）。
- 风险：**不是持久形态**（cell 重启即失）；需 cell 内 `adb root`/`su`（[未验]，见 §4 #6）；HAL 以非 HAL 域运行 ⇒ SELinux 可能拒 `service_manager add`（[未验]）。
- 结论：**A 单独 = 结构性不可行（不能翻绿）；A2+手动 HAL = 唯一半天级可证伪探针**。

### 2.2 路 B —— 镜像 fork 最小 diff（**推荐落点**）

**镜像件（cell 侧，绝对路径按 cell 视图）**：

| # | 目标 | 说明 | 必要性 |
|---|---|---|---|
| 1 | `/vendor/bin/hw/android.hardware.sensors-service` | HAL 可执行件。**故意不带 `.droidloom` 后缀** ⇒ 命中 `vendor_file_contexts:134` ⇒ 免改 sepolicy（§1.3） | 必需 |
| 2 | `/vendor/lib64/libandroid_hardware_sensors_V?.dylib.so` | HAL 的 AIDL rust 库（镜像里 19 个同类件的命名约定；V 号 [未验]，§4 #2） | 必需 |
| 3 | `/vendor/etc/vintf/manifest/droidloom-sensors.xml` | 7 行级，照 `droidloom-camera.xml` | 必需（`devInitCheck` 未必依赖它，但 `checkvintf`/`pm list features` 依赖；见 §4 #3） |
| 4 | `/vendor/etc/init/droidloom-sensors.rc` | 8 行级，照 `droidloom-camera.rc`（`user system` / `group system` + `interface aidl android.hardware.sensors.ISensors/default`） | 可选（可用 §1.5 的宿主投影 `import` 替代 ⇒ 镜像只 3 件） |

**宿主件（传输 + 数据源，两个变体）**：

| 变体 | 件数 | 内容 |
|---|---|---|
| **B-i「端点正统」**（= T131/r89 原计划，上游 PR 形状） | 宿主 **5 处代码 + 1 处 socket unit** | `device-protocol` 加 kind 块 112–127、`main.rs` 加 `Endpoint::Sensors`+`endpoint_of`+`sensors.rs`、supervisor 名表加 1 项、`droidloom-devices.socket` 加 1 条 `ListenSequentialPacket`、契约文档 1 段 |
| **B-ii「目录投影」**（本轮新发现，**零 droidloom 代码**） | 宿主 **2 件** | ① cell-spec 加 1 条 `android_runtime_directories`（`{"source":"<运行时可写目录>","target":"/droidloom/sensors"}`）；② 宿主桩进程在该目录里建 `sensors.sock`（`chmod 0666`，与 broker 的 `SocketMode=0666` 同口径），cell HAL 连 `/droidloom/sensors/sensors.sock` |

- 改动面：镜像 **3–4 件**，宿主 **2 件（B-ii）或 6 件（B-i）**；**super 重打包 = 否**；`vendor.raw.img` 重打 = **是**（r91 `probe.sh` 链，**12 s**，`e2fsck -fn` rc=0，其余 211 件逐件 sha 不变）；cell 重启 = **1 次**。
- 判据：§3 全部（含 N1/N2 两次阴性对照），加"其余件 sha 全等"与"相机台数不变"（r91 §3 判据 3/4 直接复用）。
- 风险：① AIDL 版本不配（§4 #2）；② `hal_sensors_default` 对投影 socket 的 `unix_stream_socket connectto` 无显式 allow（[未验]，但**相机同形且已工作** ⇒ 风险低）；③ 每次上游 release 后要重打一次（r91 §4.2：`install-runtime:104-108` 的 `diff -qr` 会让本地重打**静默回退**）；④ B-ii 的目录投影与契约文档措辞有偏差（§1.5）。
- 结论：**推荐 B，优先 B-ii 的宿主形态**（把上游代码面压到 0，等价于"不上游也能跑"）。

### 2.3 路 C —— 等上游 / 上游 PR

- 改动面：**本轮 0 件**；上游 PR 形状 = `patches-userland/droidloom-sensors-20261212/UPSTREAM-NOTE.md`（草稿，**未发**）。
- 判据：拿到含 sensors HAL 的 release 后，整包升级 + `dumpsys sensorservice | head -3`。
- 风险：周期不由我们控；且**上游要同时改镜像构建面**（`Android.bp` 得加 `android.hardware.sensors-service` 的 rust_binary，见 `Android.bp:236-256` 的相机样板），
  不是纯 userland PR ⇒ 合入概率低于相机那条评论的期待。
- 结论：**不立项、不阻塞**；作为并行投递保留（复启条件见 §2.5）。

### 2.4 三路对比（维护性 / 风控 / 工作量）

| 维度 | A2 探针（宿主桩 + 手动 HAL） | **B-ii 镜像 3 件 + 目录投影** | B-i 镜像 4 件 + 上游端点 | C 等上游 |
|---|---|---|---|---|
| 宿主件数 | 2 | **2** | 6 | 0 |
| 镜像件数 | 0（`adb push` 会话内） | **3（+1 可选 rc）** | 4 | 0 |
| 重打包 `vendor.raw.img` | 否 | **是（12 s）** | 是（12 s） | 否 |
| 重打包 super | 否 | 否 | 否 | 否 |
| 需要重启 cell | 否（探针态）/ 是（复原） | **是 ×1** | 是 ×1 | 否 |
| 持久性 | **无**（重启即失） | **有**（随镜像） | 有 | 有 |
| 维护面 | 0 | 每代 release 重打一次（12 s + 上机 5 判据） | 同左 + **1 个 Rust fork 面**（协议/socket/白名单） | 0（等） |
| 风控 | 低（临时） | 低-中（镜像可回写备份） | 中（fork 追上游客） | 无 |
| 工作量 | **半天** | **1 天** | 2–4 天 | ∞ |
| 能否翻 `devInitCheck : 0` | **能**（探针） | **能**（持久） | 能 | 能 |

### 2.5 推荐与推翻条件

**推荐**：**A2 探针先跑（半天）→ B-ii 落镜像（1 天）**；C 只保留"发一次 PR/issue 问是否在规划内"，不当路径。
理由：`devInitCheck : -19` 的翻绿条件只有一个（cell 里有进程 `addService("android.hardware.sensors.ISensors/default")`），
所以**必须有一次 cell 侧注入**；而镜像注入已被 r91 证明是 12 s 级、可对账、可回滚，宿主侧则可用"目录投影"把 droidloom 代码面压到 0。
T131 的 B-i（改 broker 协议 + supervisor + systemd）**不是必需**，它把成本从 1 天抬到 2–4 天且引入 fork 维护面。

**推翻条件（任一条成立就改判）**：

| # | 条件 | 后果 |
|---|---|---|
| R1 | cell 内**拿不到 root 或能 `addService` 的 uid**（`adb root` 不可用、无 `su`、`run-as` 只到 app uid） | A2 探针不可行 ⇒ 直接 B（丢掉半天探针，风险由 §3 判据的吸收） |
| R2 | HAL 起来但 `SensorInfo` 版本与 framework 期望不符（`ISensors::getService` 取不到 / `getInterfaceVersion` 不匹配） | `devInitCheck` 不动 ⇒ 先定 AIDL V 号再重编（+1 轮构建）；此时 B 的"1 天"不成立 |
| R3 | HAL 注册成功但 `dumpsys sensorservice` 仍 `-19`（说明 sensorservice 还要 VINTF manifest / `ro.hardware`） | 把 #3 xml 与 #1 一起进（已在件数内）；若仍需 property ⇒ +1 件（`/vendor/build.prop` 是**已存在文件**，可原位替换） |
| R4 | 投影 socket 被 SELinux 拒（`avc: denied … unix_stream_socket connectto` 给 `hal_sensors_default`） | 退 B-i（改 supervisor 名表，走 `dev/socket/droidloom/sensors` + 相机同款 inode 来源）；再不行 ⇒ `vendor_file_contexts` 追加一行（**已存在文件**，原位替换，+1 件） |
| R5 | 宿主 `iio-sensor-proxy` 在静止态**不产生** `PropertiesChanged`（已确认的属性面只有 orientation/tilt 字符串，r87 §1.3） | F2 的"事件增长"会在静止时恒 0 ⇒ **桩必须按 5 Hz 合成周期样本**（已写进 §3.3），否则 F2 永远红（这不是路的问题，是判据设计问题） |
| R6 | 上游在窗口内发布含 sensors 的 release | C 立刻压过 A/B（零维护），但**仍要验 §3 判据**（上游是否只做了空列版本，要现查） |

## 3 判据命令序列（三级 + 阴性对照；本报告**一条都没执行**）

> 全部是**将来设备窗**的命令，本轮零设备。设备侧一律经 `scripts/device-lock.sh` 串行持锁（r89 §2 的规矩）。
> cell 侧 adb serial 沿用 `10.177.0.2:5555`（r87 实测口径）；宿主侧一律 `ssh root@192.168.7.1`。

### 3.0 前置（零成本，每轮开工）

```sh
scripts/device-lock.sh --status          # 期望 free
scripts/device-ctl who                   # 期望平板在 Linux
```

### 3.1 一级判据 L1「链路：HAL 被 sensorservice 接受」（便宜，空列版本即成立）

```sh
scripts/device-lock.sh bash -c '
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell dumpsys sensorservice | head -3"'
```
- **绿** = `devInitCheck : 0` 且**无** `No Sensors on the device`（r87 §1.2 的基线原文 = `No Sensors on the device` + `devInitCheck : -19`）。
- **红** = 仍是那两行。**L1 绿 ≠ 功能完成**（空列版本就是这个判据的天花板）。

### 3.2 二级判据 L2「链路旁证：HAL 进程/服务在位」（**已修正 T131 的写法**）

```sh
scripts/device-lock.sh bash -c '
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell \
  \x27service list | grep -c android.hardware.sensors\x27; \
  timeout -k 3 30 adb -s 10.177.0.2:5555 shell \
  \x27for p in /proc/[0-9]*; do tr \"\\0\" \" \" < \$p/cmdline 2>/dev/null; echo; done | grep -c sensors-service\x27"'
```
- **绿** = 第一行 ≥1（`android.hardware.sensors.ISensors/default` 在 servicemanager 里）；第二行 ≥1（HAL 进程在）。
- ⚠️ **T131 原文的 `ps -A -o NAME | grep -c sensors` 是错的**：`sensorservice` 在 **system_server 线程里、没有独立进程**
  （r87 §1.2 的 `ps` 输出已证：只有 `cameraserver` 与相机 provider，没有 sensors 行），而 HAL 进程名是 `android.hardware.sensors-service`
  （`ps -o NAME` 在 toybox 下会截断到 15 字符）。**用 `/proc/*/cmdline` 全串匹配**才稳。

### 3.3 三级判据 L3「功能：≥1 条 sensor 条目 + activate 后事件计数增长」

```sh
# L3-a 列表：≥1 条，名字含 vendor 串（计划名 "Droidloom Accelerometer"）
scripts/device-lock.sh bash -c '
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell dumpsys sensorservice | sed -n \x27/Sensor List:/,/^\$/p\x27"'

# L3-b 触发 activate（候选见下；按顺序试，第一个生效即停）
scripts/device-lock.sh bash -c '
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell settings put system accelerometer_rotation 1"'
#   候选 2：dumpsys sensorservice 自带命令面（[未验]，见 §4 #7）
scripts/device-lock.sh bash -c '
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell dumpsys sensorservice enable Droidloom\ Accelerometer"'
#   候选 3：cell 内 20 行 AIDL 客户端（ISensorManager → activate(handle,true)），随 HAL 同批 push

# L3-c 事件计数：两次取样（间隔 10 s，桩按 5 Hz 合成样本 ⇒ 期望 +40..+60）
for i in 1 2; do
  scripts/device-lock.sh bash -c '
  timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell \
    \x27dumpsys sensorservice | grep -c \"Recent Sensor events\"\x27"'
  sleep 10
done

# L3-d 宿主侧对照：桩的样本推送计数（桩必须打一行计数日志；相机桩用 stderr→journal 同口径）
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "su xuqianhui1001 -c \x27XDG_RUNTIME_DIR=/run/user/1001 journalctl --user-unit droidloom-sensors-stub -b --no-pager | grep -c sensors-sample\x27"'
```
- **绿** = L3-a ≥1 行；L3-c 第二次 **>** 第一次；L3-d **>0**。
- **"accel 有数"的取值来源与频率（这一条最容易照抄错）**：
  - **来源**：宿主 `net.hadess.SensorProxy`（系统总线）只有三档语义 —— `AccelerometerOrientation`(s)、`AccelerometerTilt`(s)、`ProximityNear`(b)、`LightLevel`(d)（r87 §1.3 全量 introspect）。**没有原始三轴 m/s²**（B4 边界）。
  - **频率**：**iio 采样 = 5 Hz**，不是 10/50 Hz —— `reports/device-r86-20261212.md:43` 的原始读数 = claimed 稳态 **600 行/min**、**每样本 2 行**
    ⇒ **5.0 样本/s**（该报告当场推翻了任务书的 "~50 Hz" 说法，**不许照抄 50 Hz**）。
  - **但 D-Bus 属性是"变才发"**：同一份 r86 读数里 `Emitted light changed`（限速后的 D-Bus 上报）本 boot **= 1**。⇒ **静止时 `PropertiesChanged` 几乎不触发**。
  - **所以判据取两段**：① `SensorInfo.minDelay = 200000`（µs，对应 5 Hz）如实声明；② **桩按 5 Hz 合成周期样本**（用最近一次 tilt/orientation 映射成常量向量），
    使 L3-c 的"事件增长"可测；③ 报告里必须写明**样本是朝向级量化值**，不是真三轴。

### 3.4 阴性对照 N1/N2（**判据能否算数全看这两条**）

```sh
# N1：停桩 ⇒ 重启 cell ⇒ L1 必回 -19
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "su xuqianhui1001 -c \x27XDG_RUNTIME_DIR=/run/user/1001 systemctl --user stop droidloom-sensors-stub\x27"
timeout -k 10 120 ssh root@192.168.7.1 "timeout -k 10 120 droidloomctl restart"
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell dumpsys sensorservice | head -3"'

# N2：恢复桩 ⇒ 回 L1=0 / L3-a ≥1；再跑一次 N1 ⇒ 归零（两次都要留原始输出）
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "su xuqianhui1001 -c \x27XDG_RUNTIME_DIR=/run/user/1001 systemctl --user start droidloom-sensors-stub\x27"
timeout -k 10 120 ssh root@192.168.7.1 "timeout -k 10 120 droidloomctl restart"'
```
- **硬设计约束（不许实现时改）**：cell 侧 HAL **必须先拿到桩的 sensor 列表才 `addService`**
  （相机样板：`android/camera/droidloom-camera-service/src/main.rs:84-85` 的 `RETRY_EVERY=2s / RETRIES=30`）。
  否则 HAL 以"空列表"注册成功，N1 得到的是"列表空"而不是 `-19`，**阴性对照失效**（r89 §2 已写死这条，本轮复核成立）。
- **副作用**：N1 停的是**我们自己的桩**（不是 `droidloom-devices`），所以 **camera/haptics/fingerprint/location 不受影响** ——
  这是 B-ii/A2 相对 T131 B-i 的**额外好处**（T131 的 N1 必须停整个 broker ⇒ 同时断四条链路）。

### 3.5 上机之外的"没打坏"判据（照抄 r91 §3 判据 3/4，别重写）

```sh
# 其余件 sha 全等（期望：只多出 3–4 行）；相机台数不变；系统单元无 failed
scripts/device-lock.sh bash -c '
timeout -k 3 300 ssh root@192.168.7.1 "timeout -k 3 300 adb -s 10.177.0.2:5555 shell \
  \x27cd /vendor && find . -type f -exec sha256sum {} + | sed s@\./@@@ | LC_ALL=C sort\x27"'
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "timeout -k 3 60 adb -s 10.177.0.2:5555 shell dumpsys media.camera | grep -i \"Number of camera\"'
```
- **绿** = 与 `out/sensors-r93/04-tree-sha256.txt`（去前导 `./`）逐行相等，只多出新增件；`dumpsys media.camera` 与改前**相同**；`systemctl --failed` 为空。

## 4 风险与诚实边界

| # | 项 | 状态 | 怎么打 |
|---|---|---|---|
| 1 | **gyro 无数据源** | **[实测-仓内]** r87 §1.3：`ssccli --sensor` 支持列表无 gyroscope、introspect 无 Gyroscope 属性、`/sys/bus/iio/devices` 只有 PMIC ADC | 不做。`android.hardware.sensor.gyroscope` 应从 `app_compatibility.xml:41` 删掉（与 HAL 排期解耦的一行） |
| 2 | **AIDL `ISensors` 版本 V 号** | **[未验]**：本机**无 AOSP 检出**（`~/src/droidloom/android/README.md` 明说 "full upstream checkout … not stored in this repository"），镜像里也没有 sensors 库可反推 | 构建轮在 SDK 37 树 `hardware/interfaces/sensors/aidl/` 现查；R2 触发时这是唯一变量 |
| 3 | **VINTF manifest 对 `devInitCheck` 是否必需** | **[未验]**：[解释] AIDL `ISensors::getService("default")` 走 servicemanager，不看 manifest；manifest 管的是 `checkvintf`/compat | 本轮件数已含 xml；若 L1 只靠 rc 也能绿，就把 xml 记成"为兼容性而非为 0→1" |
| 4 | **`hal_sensors_default` 能否 `service_manager add` / 能否 `connectto` 投影 socket** | **[未验]**：`vendor_sepolicy.cil` 里 `hal_sensors_service` **0 条 allow**；但已工作的 camera/gnss/vibrator 同样 0 条 ⇒ 权限不在这份文件里 | 上机后 `dmesg \| grep avc` 一把抓（R4）；先按"与相机同形"假设走 |
| 5 | **compass/磁力计是否存在** | **[未验]** 且属"要数据"动作（`ssccli --sensor magnetometer` 会 claim） | 不在本路径内；feature 收窄时按"未验 ⇒ 不声明"处理（3 条 accel/light/prox） |
| 6 | **cell 内 root 是否可得**（A2 探针的前提） | **[未验]**（零 ssh/adb 本轮） | 设备窗第一件：`adb -s 10.177.0.2:5555 shell id` / `su -c id`。拿不到 ⇒ R1 ⇒ 直接 B |
| 7 | **`dumpsys sensorservice enable <name>` 是否存在于本 framework** | **[未验]**（AOSP 的 SensorService dump 有命令面，但本 cell 的 SDK 37 未现场核） | 候选 1 失败就退候选 3（20 行客户端），不把"命令面存在"当判据 |
| 8 | **`iio-sensor-proxy` 属性是否真有 5 Hz 变化流** | **[实测-仓内] 部分**：驱动侧 5 Hz（r86 §2），D-Bus 侧"变才发"（`Emitted light changed` = 1） | R5：桩按 5 Hz 合成，别指望属性流；**别把 5 Hz 写成"事件必然 5/s"** |
| 9 | 设备现役 `vendor.raw.img` 与 61 包内件是否逐字节相同 | **[未验]**（本轮零设备） | r91 §3 判据 0（`readlink -f` + `sha256sum`），零成本 |
| 10 | 本地重打镜像会被上游 release 静默回退 | **[实测-源码]** r91 §4.2：`packaging/install-runtime:104-108` 的 `diff -qr` | 维护语义 = "每个 release 后重打一次"；记账 + 升级检查一并做 |
| 11 | 目录投影用 `/run/user/1001` 与契约文档 `runtime-layout-v1.md:202-208`（"package-owned"）措辞不符 | **[实测-源码]**：代码只校验"是目录"+"target 在 `/droidloom` 下" | 走根属主运行目录（如 `/usr/lib/droidloom/current/…` 之外的 `/run/droidloom-sensors`），或同时向上游提一句文档口径 |
| 12 | 声明面假阳性（5 条 sensor feature） | **[实测-本机]** `app_compatibility.xml:39-43` + `:14` 自相矛盾 | 可与 HAL **解耦**先收窄到 3 条；判据 = cell 内 `pm list features \| grep -c sensor.gyroscope` 归零 |

**本轮没做**：任何 ssh/adb/fastboot；任何安装/写盘/重启；任何外发；任何 `git commit`；任何 `TASKS/*`、`INDEX.md`、`PITFALLS/` 改动。

## 附录 A 复跑（主机侧，零设备）

```sh
IMG=$HOME/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/images/images/vendor.raw.img
timeout -k 5 60 sha256sum "$IMG"                     # 期望 33894388…158b88
timeout -k 3 60 debugfs -R 'ls -l /bin/hw' "$IMG"     # 11 件，无 sensors
timeout -k 3 60 debugfs -R 'ls -l /lib64'  "$IMG" | grep -i sensor | wc -l   # 0
timeout -k 10 900 slots run sensors-r93:unpack --mb 600 -- \
  bash -c "debugfs -R 'rdump / $PWD/out/sensors-r93/tree' $IMG"
grep -ril --binary-files=text sensor out/sensors-r93/tree | sort             # 17 个，全框架/声明面（r93 L4 复核订正：原写 18）
```

## 附录 B 产物（`out/sensors-r93/`）

| 文件 | 内容 |
|---|---|
| `00-source-sha.txt` | 源镜像路径/size/sha256/`file` |
| `01-ls-dirs.txt` | `debugfs ls -l` 九个目录的原始输出（`/`、`/bin`、`/bin/hw`、`/lib64`、`/lib64/hw`、`/etc`、`/etc/init`、`/etc/vintf`、`/etc/vintf/manifest`） |
| `02-cat-vintf-init.txt` | `manifest.xml`、`compatibility_matrix.xml`、camera/haptics 样板 xml/rc 全文 |
| `03-rdump.txt` | 解包日志（rc=0；属主设置失败行已说明） |
| `04-tree-sha256.txt` | 211 件逐件 sha（清单 sha `90c415d7…7d0c58`） |
| `06-missing-layer-greps.txt` | C1–C5 五组"缺层"原始 grep 输出 |
| `evidence/` | 被引用的 9 个原件副本（`app_compatibility.xml`、`manifest.xml`、`compatibility_matrix.xml`、camera/haptics xml+rc、`build.prop`、`05-selinux-sensors.txt`） |
| `tree/` | 解包全树 70 MiB（复核用；可删，删后靠 `04-tree-sha256.txt` 记账） |

## 指针

`TASKS/next/T131.md`（三级判据原文，本轮修正其 L2）· `reports/droidloom-sensors-project-r89-20261212.md` §2/§3 ·
`reports/droidloom-cam-sensor-feasibility-r87-20261212.md` §1.2/§1.3/§2.2/§5 · `reports/droidloom-vendor-repack-r91-20261213.md` §2/§3/§4 ·
`reports/device-r86-20261212.md:43`（iio 5 Hz 原始读数）· `reports/sensor-autorotate-r71-20261209.md` §E2③ ·
`patches-userland/droidloom-camera-stub-20261212/{droidloom-braun-camera-stub,SENT.md}`（桩的粒度样板）·
`patches-userland/droidloom-vendor-probe-20261213/probe.sh`（12 s 重打/对账链）·
`patches-userland/droidloom-sensors-20261212/UPSTREAM-NOTE.md`（issue 草稿，DRAFT 未发）·
`~/src/droidloom` @ `v0.1.0-61-2-g4fd8fc3`：`runtime/droidloom-devices/src/main.rs:93-100/357-367`、
`runtime/droidloom-supervisor/src/development.rs:253-262/876-884/1156-1159/2020-2032/2046-2049`、
`runtime/droidloom-supervisor/src/lib.rs:404-406`、`packaging/systemd/user/droidloom-devices.socket`、
`docs/contracts/runtime-layout-v1.md:195-240`、`android/device/droidloom_arm64/droidloom_arm64.mk:40-62`、`Android.bp:236-256`

## 复核订正（r93 L4，2026-12-13）

- 独立复核报告 = `reports/review-r93-20261213.md`（PASS；唯一 Finding = 上表「内容命中 18」现查为 **17**）。
  **已按 Finding 修正**：§0 表与 §3 命令注释的 `18` → `17`，结论「无一为 HAL / 缺的是实物三件」不受影响
  （判别力依据 = 本报告自己 `out/sensors-r93/06-missing-layer-greps.txt` 的 C5 清单本来就只有 17 行）。

