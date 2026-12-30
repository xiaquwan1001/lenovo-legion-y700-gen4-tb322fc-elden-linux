# Y700：libssc 连续 close 清理 report_id 真机 A/B（2026-12-29）

**72 个设备用例全部符合预期；真机 540 对 Control 应答全部 Result=0 / Response=0；未部署。** 在役版（Path B `0.4.4-2.1+0001-0003b`，`libssc.so.2` sha `2a010d56…e8d0`）与上游 main `61d3f467` 的基线都复现了直接二次 close 的 stale handler 诊断；清 report_id 补丁在两组基线上都消除了该诊断，并让严格模式跑完三步关闭。真实固件没有给出非零 disable 应答，本批也没有在平板运行 mock 服务。

## 1. 数字结论

- 设备用例 **72/72**：3 轮 × 4 传感器（加速度、环境光、磁力计、旋转向量）× 4 arm 的默认模式 **48 例**，加 3 轮 × 2 传感器（加速度、环境光）× 4 arm 的严格模式（`G_DEBUG=fatal-criticals`）**24 例**。每例独立进程，顺序 AB / BA / AB。
- 基线（`main-base` 上游 main，`svc-base` 与在役库逐字节相同）：默认 **24/24** 每例恰有 1 条 `GLib-GObject-CRITICAL … has no handler with id`；第二次 close 仍返回 TRUE 并发出第二个 disable；严格 **12/12** 在第二个 disable 发出前以 SIGABRT `rc=134` 终止。
- 清 report_id（`main-clear`、`svc-clear`）：默认 24 例 + 严格 12 例，共 **36/36** 无 WARNING / CRITICAL，3 次 close 全返回 TRUE，重新 open 收到样本并再次关闭，关闭后两个安静窗口 `raw=0 public=0 events=0`。
- 真实固件应答：**540 对 Control 全为 Result 0 / Response 0** = 发现 144×512 + 72×1 + enable 132（90×513 + 42×514）+ disable **192**；无 Message 130、无 `EVENT`、无 `WARNING`/`CRITICAL`（清 ID 组）。
- 服务与现场：前后快照逐字节相同；在役库 sha `2a010d56…e8d0` 未变，boot_id 未变（摘要 `54fd19a8…3282`，原值 `d7658960…` 见屏态读回），`iio-sensor-proxy` `MainPID=2970851` / `ssc-udp-relay` `MainPID=1050` 均 active 且 `NRestarts=0`，`ssccli=5`、`reclose=0`，临时目录 `TMP_CLEAN=1`，屏态 `drm_dpms=Off / bl_power=4 / fb_blank=4`，device-lock 已释放。

## 2. 设备、arm 与探针

设备现态（`device/who.txt`, `device/pre.txt`）：TB322FC/elden，在线 Linux，active=`_b`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；`libglib2.0-0t64 2.90.2-1`、`libqmi-glib5 1.38.0-1+b1`、`libprotobuf-c1 1.5.1-1+b2`、`libssc2 0.4.4-2.1+0001-0003b`。

| arm | 来源 | libssc.so.2 sha256 |
|---|---|---|
| `main-base` | 上游 `61d3f4676e2bc88f2b1465bba8c411abd96d6764` | `a1a9bdf9377b3df96755f3d0988ead053047dc783adc6b5e87f59e0a13fd6a81` |
| `main-clear` | 上游 main + [clear-report-id.patch](../patches/libssc-close-retry-20261228/clear-report-id.patch) | `ecd01a14db7f68faba97bbf8b55933675619a874cd9fa52ead0c7f3b61b5f9ba` |
| `svc-base` | **在役文件原样**（Path B = Debian 0.4.4-2.1 + elden 0001-0003） | `2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0` |
| `svc-clear` | Path B 源树 + clear-report-id.patch，同配方安装后 strip | `0784a4931e41cd41dd342549f1b3ace3e4783cfdc2153e0727108a68956feac0` |

同配方重编 `svc-base` 的产物是 `8becaa37…22433`，与在役件不同；本轮 A/B 直接用设备在役文件作 `svc-base`，避免拿重编件替代在役基线。补丁 sha256 `78b43c0f…16332`。探针 [reclose.c](../scripts/libssc-close-retry/reclose.c) 只调用公共 API；进程内 `dladdr` 打印实际加载的 arm 路径；同时统计 SSCClient report（目标 SUID 的 1025）与公开 `measurement` 发射钩子，两者都进 `LIVE` / `END`。构建清单与 bundle sha 见 [build-info.txt](artifacts/libssc-close-retry-20261229/build-info.txt)，设备上传 sha 链见 `device/identity.txt`（bundle sums sha `4f59ac8e…0fa7`）。

## 3. 方法与每例序列

每个进程一个公共传感器对象，**同一对象** `open → close → close → open → close`，两次 close 之间不重新打开、不泵主循环；每轮采样 600 ms、关闭后先排空 150 ms 再观察 350 ms。默认模式保留 GLib 默认行为；严格模式设 `G_DEBUG=fatal-criticals` 作为阴性对照。`qmi_utils_set_traces_enabled(TRUE)` + `G_MESSAGES_DEBUG=all` 记录完整 QMI trace；`prlimit --core=0`、20 s 超时、每例后检查两个服务 active。设备侧脚本 [tablet.sh](../scripts/libssc-close-retry/tablet.sh) 只在 device-lock 下、新建 0700 tmpfs 目录内运行独立客户端，不安装、不重启服务、不运行 mock。

| arm | 默认例 | GLib CRITICAL/例 | 3 次 close | 严格例 | 严格结果 |
|---|---:|---:|---|---:|---|
| `main-base` | 12 | 1（stale handler） | 3/3 TRUE，tx=5,6,8 | 6 | rc=134，1 次 disable 后终止 |
| `main-clear` | 12 | 0 | 3/3 TRUE，tx=5,6,8 | 6 | rc=0，3 次 close 完成 |
| `svc-base` | 12 | 1（stale handler） | 3/3 TRUE，tx=5,6,8 | 6 | rc=134，1 次 disable 后终止 |
| `svc-clear` | 12 | 0 | 3/3 TRUE，tx=5,6,8 | 6 | rc=0，3 次 close 完成 |

- 默认基线 24/24 的 CRITICAL 都落在 `CLOSE n=2` 与其 disable 请求之间；`tx=6` 的第二次 disable 确实发出并收到固件 `Result=0/Response=0`；随后重新 open 两路计数均 >0，最后关闭并安静。
- 默认与严格清 ID 组 36/36 两路采样均 >0（每轮加速度 14–15 条、光 2 条、磁力计 5–6 条、旋转向量 2 条 1025；公开信号同量级），关闭后两轮 `END` 均为 `raw=0 public=0 events=0`。
- 严格基线 12/12 只发出第一个 disable（`tx=5`），无 `tx=6`、无 DRAIN/END/第二 cycle；GLib 2.90.2 的 `fatal-criticals` 以 **SIGABRT（shell rc=134）** 终止，而 QEMU 里 GLib 2.84.4 是 SIGTRAP。首轮门禁脚本按 QEMU 经验先写了 `rc=133`，在 16 个默认例 + 1 个严格例后被 `exit 13` 拦下；原始证据保留在 [device-aborted-strict-rc134](artifacts/libssc-close-retry-20261229/device-aborted-strict-rc134/)，更正期望为 134 后完整复跑 72 例。这是版本差异，不是补丁失败。
- **真实固件 vs 模拟错误**：本批设备上没有任何 mock/应答注入，192 次 disable 与 132 次 enable 全是真实固件应答且全为 0；唯一“首次拒绝、重试返回 0”是 QEMU mock（[mock-first-refusal.patch](../patches/libssc-close-retry-20261228/mock-first-refusal.patch)，VM 30/30 预期匹配，见同目录 `mock-matrix.txt`），不代表设备固件。此前真机证据未见过非零 disable 应答，本轮也没有制造真实拒绝。

## 4. QEMU 对照

同批之前的主机轨（同一证据目录）：QEMU 全链 J1–J4 PASS（`qemu-summary.txt`、`qemu-serial-assert.txt`、核验 Image sha `qemu-input.txt`）；隔离 QRTR VM `--retry-only` 30/30 预期匹配（`mock-matrix.txt`，含严格模式在第二请求前退出的阴性对照、mock 首次拒绝后补丁版继续发第二个 disable 并重开成功）。本轮设备用新探针 reclose.c 未再单独跑 QEMU 轨；补丁行为对照沿用上述 VM 结果与同源的 retry.c 证据。

## 5. 复跑与证据

归档哈希：`device/trace.tgz` sha256 `65be1c46aaea8a6bb4362fa366156e9df9278d20ac9529d841f829b245084af1`；`device/cycles.tsv` sha256 `156e7a14…a4dd9`；`device/run.txt` sha256 `330763b6…3e1c13`。原始 `*.log` 与 `trace.tgz` 按既有口径不入 Git，已在仓内 `reports/artifacts/` 落盘（72 份日志哈希见 `device/traces.sha256`）。核验命令需要这 72 份原始日志：

```bash
ev=sensors-userspace/reports/artifacts/libssc-close-retry-20261229
python3 sensors-userspace/scripts/libssc-close-retry/verify-reclose.py "$ev/device" > /tmp/cycles.tsv
cmp /tmp/cycles.tsv "$ev/device/cycles.tsv"
```

脚本检查 72 例 CASE 集合与 rc、每例 START/TARGET/CLOSE/RETURN/DRAIN/END 标记、GLib 诊断位置与数量、Control 请求解码（SUID/消息号/事务号配对）、540 对全零应答、pre/post 逐字节相同、`TMP_CLEAN=1`、屏态 `screen_off=1` 与 sha 清单。

主机重建与设备复跑（需要本地上游 clone、Path B 工作树与 arm64 sysroot；设备动作仅 run-locked 一行取锁）：

```bash
tmp=$(mktemp -d)
LIBSSC_SRC=/tmp/libssc-fork PATHB_WORK=/tmp/libssc-pathb-20261228/work \
  bash sensors-userspace/scripts/libssc-close-retry/prepare.sh "$tmp/ready"
device/scripts/device-lock.sh -w 120 \
  bash sensors-userspace/scripts/libssc-close-retry/run-locked.sh "$tmp/ready" "$ev2"
```

## 6. 部署建议与回滚方案（未部署）

- **建议**：可把 `clear-report-id.patch` 并入当前在役 Path B 基线，随下一个 `libssc2` 本地包（如 `0.4.4-2.1+0001-0004b`）一起评估部署；真机上上游 main 与在役 Path B 表现一致。它只消除直接重复 close 时对同一 handler 的再次断开（默认模式一条 CRITICAL，严格模式提前终止），不改变 disable 报文，不把失败变成功，也不恢复失败后的订阅。正常 `iio-sensor-proxy` 路径不会连续两次 close，因此不建议为此单独紧急替换在役库；更适合与维护者要求的回归用例一起走正常打包/评审窗口。
- **部署前**（若获另行授权）：沿用 [路径 B 部署](libssc2-deb-device-20261228.md) 的 hold/divert 流程：备份当前在役 deb（`device/out/libssc2-deb-pathb-20261228/libssc2_0.4.4-2.1+0001-0003b_arm64.deb`，sha `e5f6f791…8b63`）与 `.so`；`dpkg-divert` + `dpkg -i` 新包，`apt-mark hold libssc2`，重启 `iio-sensor-proxy`，读回新 `.so` sha、`dpkg -V`、`cd / && md5sum -c`、Claim/Release 与屏态。部署后按本报告复跑 `reclose` 客户端（tmpfs，不装库）核对基线的 stale CRITICAL 消失。
- **回滚**：保持现有 `/usr/lib/aarch64-linux-gnu/libssc.so.2.dpkg-dist` / `/root/libssc2-pathb-backup-20261228/` 基线包（`0.4.4-2.1`，sha `a05d3fb3…89d0`）；如新包有问题，`apt-mark unhold libssc2`，`dpkg -i` 回 `0.4.4-2.1+0001-0003b` 包（即本轮 `svc-base`，sha `2a010d56…e8d0`）或按需回基线包，重启服务并读回 `2a010d56…e8d0` / `dpkg -V` / 服务 active / boot_id 不变 / Claim/Release。
- **本轮状态**：未部署、未停服务、未替换系统库、未外发、未 commit。证据：[device/](artifacts/libssc-close-retry-20261229/device/)（`cycles.tsv`、`run.txt`、`pre.txt`、`post.txt`、`identity.txt`、`cleanup.txt`、`traces.sha256`、`restore/screen-teardown.txt`）、首轮保留 [device-aborted-strict-rc134/](artifacts/libssc-close-retry-20261229/device-aborted-strict-rc134/)、脚本 [scripts/libssc-close-retry/](../scripts/libssc-close-retry/)。

## 7. 残余与未证实

1. 真实固件拒绝（非零 Result/Response）未制造：192/192 真实 disable 应答全零，无法据此说明真实拒绝后固件是否停流、原订阅是否仍可用；该问题仍只有 QEMU mock 证据。
2. Proximity enable（既有自旋风险）与 gyroscope（无 mock、真机未验；仅 main 编译通过）不在本轮设备矩阵内。
3. GLib 严格模式终止信号随版本不同（2.84.4 SIGTRAP/133，2.90.2 SIGABRT/134），跨环境判据需按版本核对。
4. `svc-clear` 只作独立 tmpfs 客户端 arm，未打包、未安装、未替换在役库；在役库仍是 `2a010d56…e8d0`。
