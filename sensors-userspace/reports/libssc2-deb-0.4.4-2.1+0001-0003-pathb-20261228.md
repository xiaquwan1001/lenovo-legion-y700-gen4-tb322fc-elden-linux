# libssc2 / libssc-dev 0.4.4-2.1+0001-0003b（路径 B：Debian 源码 + 0001–0003）arm64 .deb 重打包与 host 验证（2026-12-28）

**数字结论（路径 B）：** 取 Debian `libssc 0.4.4-2.1` 源码包（dsc/orig/debian 三件 sha256 与 dsc `Checksums-Sha256` 逐项吻合，含 `debian/patches` 3 枚、保留 `sensor-Give-up-when-server-never-becomes-available.patch` discovery-timeout backport），叠 elden 0001–0003 后产出 **2 个 aarch64 .deb**：
- `libssc2_0.4.4-2.1+0001-0003b_arm64.deb`：36,704 B，sha256 `e5f6f791ccf7a524617124a00f725a4dd56d221817cd9bac6670799113398b63`
- `libssc-dev_0.4.4-2.1+0001-0003b_arm64.deb`：22,612 B，sha256 `aa92959553aec97999bd004284bda331e94dc092ee1a9559e3932c522c07e2ab`
- 包内 `libssc.so.2` sha256 `2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0` = 打包产物（`cmp` 一致 `YES`）；**动态符号集 69/69 与在机 `0.4.4-2.1` 完全一致**；**discovery-timeout backport 保留**（5 条字符串与在机参考逐条相同，`bl g_task_return_error` 16→28 = 16+0002 的 12 处）；**上游 mock 7 二进制 15/15 ok**；**disable 应答 mock 14 例 × 3 轮 = `PASS mode=new cases=14 repeats=3`**（既有 PR #143 disable 补丁构建上复跑，见 §6 边界）；`md5sums` 4/4 + 21/21 OK；**包内 .so 无 RUNPATH**（同时发现路径 A 包泄漏构建期 RUNPATH，路径 B 已修，见 §5.2）。
未部署、**未上机**、未外发、未 git commit/push、零设备动作。

**与路径 A 的三项关键差异：** ① 保留 Debian discovery-timeout backport（0001/0002/0003 之外的第四个变更来源）；② 修复路径 A 包内 `.so` 的 `DT_RUNPATH=/tmp/libssc-deb-20261228/sysroot/usr/lib/aarch64-linux-gnu`（构建期交叉 sysroot 泄漏，在机参考包无 RUNPATH）；③ 版本号 `0.4.4-2.1+0001-0003b`（> A 的 `0.4.4-2.1+0001-0003`，可被 `dpkg -i` 覆盖升级）。

## 1. 边界与口径

- 任务：`t-20261228-271c4a`（[sensors][host] libssc2 路径 B），用户已裁决路径 B（`t-20261228-a4555b`）。
- host-only：只用宿主 `aarch64-linux-gnu-gcc` / `qemu-aarch64` / `dpkg-deb` / `dpkg-source` 与一次 Debian 源码下载；**未**跑 `device-ctl`/ssh/fastboot，**未**发任何外发件，**未** git commit/push。
- 未改在役件、未改既有报告/脚本/artifacts（路径 A 的 `build-deb.sh`、报告、`device/out/libssc2-deb-20261228/` 均未动）。新增文件只有本报告、`sensors-userspace/scripts/libssc2-deb-20261228/build-deb-pathb.sh`、本报告 artifacts 目录，以及 gitignored 产物目录 `device/out/libssc2-deb-pathb-20261228/`。
- 状态词：Debian 源码获取与校验、交叉构建、host 验证 = **已证实**；真机安装/运行 = **未部署 / 未上机**。

## 2. 网络与 Debian 源码来源（可复现）

- 网络探测（UTC 2026-12-28T11:42:38Z）：`curl -sS -o /dev/null -w '%{http_code}' https://deb.debian.org/debian/pool/main/libs/libssc/` = `200`；`https://sources.debian.org/api/src/libssc/` = `200`；`https://snapshot.debian.org/package/libssc/` = `200`。本轮网络可用（p40pro 真机抢占未发生）。
- 下载时刻 UTC `2026-12-28T11:43:30Z..11:43:32Z`，`curl -fsSL --retry 3 --max-time 120`，URL 前缀 `https://deb.debian.org/debian/pool/main/libs/libssc/`（目录列表显示 `libssc_0.4.4-2.1.*` 为 forky/sid 当前版本）：

  | 文件 | 大小 | sha256 | 校验 |
  |---|---|---|---|
  | `libssc_0.4.4-2.1.dsc` | 2,491 B | `2cfe354bdf711552ae75f3b9c2d5c5c557a7c636caa452ac9abb86014f9409c3` | — |
  | `libssc_0.4.4.orig.tar.gz` | 155,242 B | `716d6bd6b34d2d753060c6b54c9a87e34fae75b724c763bf9ef487efa3621587` | 与 dsc `Checksums-Sha256` 一致 |
  | `libssc_0.4.4-2.1.debian.tar.xz` | 17,012 B | `8c1c4623366a25c62e1fbdcef3242504b56751746feaafb48160feb1eca343c8` | 与 dsc `Checksums-Sha256` 一致 |

- 落盘位置：`/tmp/libssc-pathb-20261228/src-dl/`（含 `fetch.txt` 记录时间/命令/校验）；脚本可按同 URL 重抓并强制 sha256 校验。
- dsc 元数据：`Source: libssc`、`Version: 0.4.4-2.1`、`Maintainer: Guido Günther <agx@sigxcpu.org>`、`Format: 3.0 (quilt)`。
- `dpkg-source -x libssc_0.4.4-2.1.dsc` 解包并按 `debian/patches/series` 自动应用 3 枚 Debian 补丁：
  1. `sensor-Remove-trailing-whitespace.patch`
  2. `sensor-Use-g_clear_signal_handler.patch`
  3. **`sensor-Give-up-when-server-never-becomes-available.patch`**（= Debian `0.4.4-2` 的 discovery-timeout backport，`Closes: #130`，`Forwarded: .../pulls/133`，新增 `SENSOR_SERVICE_TIMEOUT_S 30`、`discovery_timeout_id`、`sensor_service_discovery_timeout` 与 `g_timeout_add_seconds_once`）
- 与 upstream `v0.4.4` tag 对照：`diff -rq` 仅 `src/libssc-sensor.c` 不同（即 Debian 3 枚补丁的净效果）；其余树一致。

## 3. 源码 + 补丁叠放与构建

- 树 1（打包树 `patched`）：`dpkg-source -x` 结果（Debian 3 补丁已应用）再 `patch -p1 --forward --batch` 依次应用 `kernel/sensors/patches/libssc-20261221/` 三枚补丁，均干净：
  - `0001-sensor-fix-use-after-free-on-failed-enable-disable.patch`（sha256 `8abf049a…`）— `libssc-sensor.c` 两个 hunk 各偏移 +5 行（与 Debian backport 插入行相容）
  - `0002-sensor-propagate-GError-from-open-close-ready.patch`（`9de5175f…`）— 6 文件 12 处失败分支
  - `0003-common-block-in-main-context-while-waiting.patch`（`00655cbc…`）— `g_main_context_iteration(default, TRUE)`
- 树 2（`debian` 对照，仅 Debian 3 补丁、不含 elden 0001–0003）：用于二进制定向对照，不发布。
- 构建参数与路径 A 相同：`meson --cross-file … --prefix=/usr --libdir=lib/aarch64-linux-gnu --buildtype=plain`；`CFLAGS="-O2 -g -fstack-protector-strong -ffile-prefix-map=<src>=/build/libssc-0.4.4"`；`LDFLAGS="-Wl,-z,relro -Wl,-z,now"`；工具链 `aarch64-linux-gnu-gcc 15.2.0-16ubuntu1` / `meson 1.10.1` / `ninja 1.13.2`；overlay sysroot 基座 `/opt/elden/arm64-trixie` + 10 个 arm64 overlay deb（`/tmp/b34-fix/debs`），host mock 用 `/tmp/hostqrtr/libqrtr1_1.1-2ubuntu2_amd64.deb`。
- 版本口径：`0.4.4-2.1+0001-0003b`（`libssc-dev` 依赖 `libssc2 (= 0.4.4-2.1+0001-0003b)`）。
- 复跑入口（一条命令重建：校验/解包 Debian 源码 → 叠 0001–0003 → overlay sysroot → patched/debian 双构建 → 7 测试 → disable 14×3 → 打包 → 校验，约 2 分钟）：

  ```bash
  cd /home/xuqianhui/y700-elden && bash sensors-userspace/scripts/libssc2-deb-20261228/build-deb-pathb.sh
  ```

  可用环境变量覆盖：`SRC_DL` `SRC_URL` `PATCH_DIR` `SYSROOT_BASE` `DEB_POOL` `REF_DIR` `QRTR_DEB` `PROTOC_GEN_C_DIR` `DEB_VERSION` `WORK` `OUT_DIR`（默认值见脚本头）。若 `SRC_DL` 缺文件，脚本按 `SRC_URL` 重抓并做 sha256 校验。

## 4. 产物与校验（host 侧）

证据：[artifacts/sha256s.txt](artifacts/libssc2-deb-pathb-20261228/sha256s.txt)、[artifacts/deb-verify.txt](artifacts/libssc2-deb-pathb-20261228/deb-verify.txt)、[artifacts/source-info.txt](artifacts/libssc2-deb-pathb-20261228/source-info.txt)、[artifacts/deb-payload-run.txt](artifacts/libssc2-deb-pathb-20261228/deb-payload-run.txt)；artifacts 总清单 `artifacts/libssc2-deb-pathb-20261228/SHA256SUMS`。

| 项 | 值 |
|---|---|
| 构建树（未 strip，435,016 B）`libssc.so.2` sha256 | `314c3a450a217b094a87ae06a1c591b0d8bc25680594ffa4b62ea87a04ca3ee5`（含构建期 RUNPATH，见 §5.2） |
| `meson install` 后未 strip sha256 | `4d655736f2957c9d183e836e3e25e5518198e65f66b218bf1bf3d84510e91ce6`（RUNPATH 已清） |
| 包内（strip）`libssc.so.2` sha256 | `2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0` |
| 仅 Debian 补丁对照（strip）`libssc.so.2` sha256 | `28eeb08d623223199e9bd651cacb326353fe39d37483ee4b4fcd843623547000` |
| `libssc2_0.4.4-2.1+0001-0003b_arm64.deb` | 36,704 B，sha256 `e5f6f791ccf7a524617124a00f725a4dd56d221817cd9bac6670799113398b63` |
| `libssc-dev_0.4.4-2.1+0001-0003b_arm64.deb` | 22,612 B，sha256 `aa92959553aec97999bd004284bda331e94dc092ee1a9559e3932c522c07e2ab` |

- **deb 内 `.so` 与构建产物一致**：`dpkg-deb -x` 解包后的 `libssc.so.2` 与打包前 staged 文件 `cmp` 相同（`deb .so == packaged artifact: YES`）；包内 `.so` 即由 `meson install` 产出的 staged 文件 `aarch64-linux-gnu-strip --strip-unneeded` 得到（不取构建树副本，原因见 §5.2）。
- **`dpkg -V` 等价校验（host）**：按 `DEBIAN/md5sums` 对解包树 `md5sum -c`，`libssc2` 4/4 OK、`libssc-dev` 21/21 OK，共 25 条。
- **符号集**：`nm -D --defined-only --with-symbol-versions` 69/69 与在机 `0.4.4-2.1` `.so`（sha `c45bc140…`）**完全一致**（`LIBSSC_0.4.0` 节点不变）；`symbols` 来自 Debian 源码 `debian/libssc2.symbols`（70 行，与参考包 `symbols` 逐行相同）；`shlibs`（`libssc 2 libssc2 (>= 0.4.4)`）、`triggers`（`activate-noawait ldconfig`）同参考包。
- **包内容**：`libssc2` = `/usr/lib/aarch64-linux-gnu/libssc.so.2`（133,144 B）+ `usr/share/doc/libssc2/{changelog.Debian.gz,changelog.gz,copyright}`；`libssc-dev` = `usr/include/libssc/*`（17 个头）+ `pkgconfig/libssc.pc` + `libssc.so -> libssc.so.2` 符号链接 + 同 3 份 doc（与路径 A 布局一致）。`copyright` 取自 Debian 源码 `debian/copyright`（sha `bea7f427…`，与参考包同 sha）；`changelog.gz` 为 `gzip -9n CHANGELOG.md`（2349 B，与参考包同解压内容 sha `3a659f44…`）；`changelog.Debian.gz` 重写为本次路径 B 本地构建条目。
- **deb 非 bit-reproducible**：包内文件 mtime 取构建时刻（两次运行 deb sha 不同），`.so` sha 稳定。

## 5. 与在机 `0.4.4-2.1`（及路径 A 包）的差异清单

参考包 = `/tmp/b34-fix/debs/libssc2_0.4.4-2.1_arm64.deb`（`libssc.so.2` sha `c45bc140ff26598c7ce315cad81cec8fe711dc02d70dc7788abc009a9ec88ac9`，与 2026-12-24 设备只读记录一致）。证据：[deb-verify.txt](artifacts/libssc2-deb-pathb-20261228/deb-verify.txt)、[diff-pathA.txt](artifacts/libssc2-deb-pathb-20261228/diff-pathA.txt)。

1. **多了 3 枚 elden 补丁**（§3）：UAF 日志顺序、`GError` 传播（12 处失败分支）、同步等待 `may_block=FALSE→TRUE`。二进制定向核对：
   - `0003`：`ssc_common_wait_sync_context` 内 `g_main_context_iteration` 前 `mov w1,#0x0`（在机参考 / Debian 对照）→ **`mov w1,#0x1`（本包）**，全 `.so` 唯一该调用点；
   - `0002`：`bl <g_task_return_error@plt>` 计数：在机参考 **16**、Debian 对照 **16**、路径 A **27**、**本包 28**（16 + 12 与 12 处失败分支一一对应）；
   - `0001`：`sensor_close_ready`/`sensor_open_ready` 失败路径中 `bl <g_log@plt>` 出现在 `bl <g_task_return_error@plt>` **之前**（两条 `g_log` 均在 `g_task_return_error` 之前）。
2. **discovery-timeout backport 已保留**（与路径 A 的核心差别）：`strings -n 8` 在 Debian 对照 / 本包 / 在机参考中均检出同一组 5 条：`priv->discovery_timeout_id`、`'registry' sensor unavailable after %ds, is hexagonrpcd running?`、`'registry' sensor unavailable, is hexagonrpcd running?`、`Sensor service discovery timed out`、`sensor_service_discovery_timeout`；路径 A 只有 1 条（后者的旧字符串），`bl g_task_return_error` 比本包少 1（27 vs 28）。**因此直接 `dpkg -i` 路径 B 不再回退 Debian `0.4.4-2` 的 CPU/发现超时修复。**
3. **RUNPATH 修复（路径 A 的打包缺陷）**：路径 A 的 `libssc2_0.4.4-2.1+0001-0003_arm64.deb` 内 `.so` 带 `DT_RUNPATH=/tmp/libssc-deb-20261228/sysroot/usr/lib/aarch64-linux-gnu`（构建树副本被直接 strip 打包；交叉构建 rpath 未被清）；在机参考包与 **本包均无 RUNPATH/RPATH**（本包改为 strip `meson install` 产出的 staged 副本，并加断言：检出 RUNPATH 即 `exit 1`）。**建议弃用路径 A 包，部署以路径 B 为准。**
4. **工具链/硬化差异**：本包用 Ubuntu cross `aarch64-linux-gnu-gcc 15.2.0-16ubuntu1` + `ld 2.46`，Debian 参考包用 trixie buildd 工具链；两者 `NEEDED` 同为 9 个库、`BIND_NOW`/`GNU_RELRO` 均有；本包无 `-mbranch-protection=standard`（参考 `.so` 有 BTI/PAC/GCS note，本包无）、无 `.gnu_debuglink`/`-dbgsym` 分离调试包。功能不受影响，属安全硬化差异。
5. **`libssc-dev` 缺 GIR/VAPI**：本机交叉环境无 `g-ir-scanner`/`vapigen`，本包 `libssc-dev` 只含 headers/pc/`.so` 链接（与路径 A 同）；`gir1.2-ssc-2`（typelib）与 `libssc-bin`（`ssccli`）**未重建**，留在在机 `0.4.4-2.1`；因 ABI/符号集不变（69/69）可继续使用。`libssc-dev` 的 `Depends` 从 `gir1.2-ssc-2 (= 0.4.4-2.1)` 放宽为 `gir1.2-ssc-2 (>= 0.4.4-2.1)`、`Provides: gir1.2-ssc-2-dev (= 0.4.4-2.1+0001-0003b)`（否则不可满足）。**设备部署只需 `libssc2`**；`libssc-dev` 仅作编译头文件备料。
6. **`libssc-bin`（`ssccli`）与 installed-tests python 模块不重建**：`meson install` 会装出 `usr/bin/ssccli`、`usr/libexec/installed-tests/libssc/ssc-server`、`usr/lib/python3/dist-packages/ssc_server/*`，但参考 `libssc2`/`libssc-dev` 均不含这些路径，故打包排除（与路径 A 同）。
7. **`libqmi` 版本门槛**：upstream v0.4.4 `meson.build` 下限 `libqmi_version='1.33.4'`；control `Depends` 保留 `libqmi-glib5 (>= 1.34.0)`；本次链接用 1.36.0；`.gnu.version_r` 只含 `libm/libc/ld-linux/libprotobuf-c` 的版本需求，无带版本的 libqmi 符号。在机 `libqmi` 据 `reports/libssc-disable-response-20261228.md` 记为 1.38.0，满足 `>= 1.34.0`。
8. **control 字段集**：与在机 `0.4.4-2.1` 相同（`Version`/`Installed-Size` 值不同）。

## 6. 验证结果（host-only）

- **上游 mock 回归（本包构建，Debian+0001–0003）**：`qemu-aarch64` + host `ssc-server`（`QEMU_LD_PREFIX=<overlay sysroot>`）——`tests-general` 3/3、`tests-proximity` 2/2、`tests-light` 2/2、`tests-accelerometer` 3/3、`tests-compass` 2/2、`tests-magnetometer` 2/2、`tests-no-service` 1/1，共 **15/15 ok**，7 个二进制全 rc=0（[upstream-tests.txt](artifacts/libssc2-deb-pathb-20261228/upstream-tests.txt)）。注：上游 `v0.4.4` 只有 15 例（PR #143 HEAD 才有 16 例）；含 discovery-timeout backport 后 15 例仍全过（`tests-no-service` 仍 1/1）。
- **包内二进制实跑**：用 `dpkg-deb -x` 解出的 `libssc.so.2` 作为 `LD_LIBRARY_PATH` 跑 `tests-no-service` 1/1 ok、`tests-general` 3/3 ok（qemu-aarch64，[deb-payload-run.txt](artifacts/libssc2-deb-pathb-20261228/deb-payload-run.txt)）。
- **disable 应答 QEMU mock replay（14 例 × 3 轮）**：`LIBSSC_SRC=/tmp/libssc-disable-src LIBSSC_BUILD=/tmp/libssc-disable-build QEMU_SYSROOT=<本轮 overlay sysroot> REPEATS=3 bash sensors-userspace/patches/libssc-disable-response-20261228/replay.sh` ⇒ **`PASS mode=new cases=14 repeats=3`**（3 个 `run N (new)` 各 14 条 `RETURN`，共 42 条；[mock-disable-replay.txt](artifacts/libssc2-deb-pathb-20261228/mock-disable-replay.txt)）。
  - **边界（与路径 A 报告一致，非遗漏通过项）**：该 14 例跑在既有 PR #143 disable 补丁构建上（`/tmp/libssc-disable-build/src/libssc.so.2` sha `f51eeb43…`），**不是**路径 B 的 `.so`：`mock-disable.py` 依赖 PR #143 树的 `SSC.generate_protobuf_error_event`（message 130 mock），`v0.4.4` 基线 `ssc.py` 无该函数（会 `AttributeError`）；且路径 B 按裁决**不含** disable 0x11 补丁，不适用 `mode=new` 期望。语义：确认 host mock 夹具与"disable 应答 0x11 检查"补丁链在复建 sysroot 上仍 14/14×3 通过。
- **依赖检查**：`NEEDED` = `libglib-2.0.so.0 libgio-2.0.so.0 libgobject-2.0.so.0 libqmi-glib.so.5 libqrtr-glib.so.0 libprotobuf-c.so.1 libm.so.6 libc.so.6 ld-linux-aarch64.so.1`；链接期 pkg-config：glib 2.84.4、qmi-glib 1.36.0、qrtr-glib 1.2.2、libprotobuf-c 1.5.1。

## 7. 安装 / 校验 / 回滚命令（设备侧，**未执行**）

按仓规：自编件替发行版同名包需 `dpkg-divert` + `apt-mark hold`（参考 `phosh/scripts/phoc-install.sh`）；写前备份、写后读回。**本轮零设备动作，以下只是下一步备料命令；包请用路径 B（`0.4.4-2.1+0001-0003b`），不要再用路径 A。**

```sh
# 0) 现态记录（只读）
dpkg-query -W libssc2 libssc-dev libssc-bin gir1.2-ssc-2
sha256sum /usr/lib/aarch64-linux-gnu/libssc.so.2      # 期望在机 0.4.4-2.1: c45bc140ff26598c7ce315cad81cec8fe711dc02d70dc7788abc009a9ec88ac9
dpkg-query -W -f='${Package} ${Version} ${Status}\n' libssc2

# 1) 备份 + hold
cp -a /usr/lib/aarch64-linux-gnu/libssc.so.2 /tmp/libssc.so.2.bak-0.4.4-2.1
apt-mark hold libssc2 libssc-bin gir1.2-ssc-2
# libssc2 为 Multi-Arch: same，如要 divert：
# dpkg-divert --divert /usr/lib/aarch64-linux-gnu/libssc.so.2.dpkg-dist --rename /usr/lib/aarch64-linux-gnu/libssc.so.2

# 2) 安装（先备料上传 .deb 到 /tmp；路径 B 版本高于路径 A，可直接 dpkg -i 升级/覆盖）
dpkg -i /tmp/libssc2_0.4.4-2.1+0001-0003b_arm64.deb
# 仅需要开发头文件时再装（会因 Provides/Depends 变体核对 gir1.2-ssc-2）：
# dpkg -i /tmp/libssc-dev_0.4.4-2.1+0001-0003b_arm64.deb

# 3) 校验（写后读回）
dpkg -V libssc2                                          # 无输出 = OK
dpkg-query -W -f='${Package} ${Version}\n' libssc2      # 期望 0.4.4-2.1+0001-0003b
sha256sum /usr/lib/aarch64-linux-gnu/libssc.so.2         # 期望路径 B: 2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0
readelf -d /usr/lib/aarch64-linux-gnu/libssc.so.2 | grep -E 'RPATH|RUNPATH'   # 期望无输出
ldd /usr/libexec/iio-sensor-proxy | grep libssc          # 应解析到 /usr/lib/aarch64-linux-gnu/libssc.so.2（无 not found）
nm -D --defined-only --with-symbol-versions /usr/lib/aarch64-linux-gnu/libssc.so.2 | wc -l   # 期望 69
dpkg --audit

# 4) 回滚（先回 0.4.4-2.1，再按需恢复路径 A/卸载 hold）
apt-mark unhold libssc2 libssc-bin gir1.2-ssc-2
dpkg -i /tmp/libssc2_0.4.4-2.1_arm64.deb                 # 或 apt-get install --reinstall libssc2=0.4.4-2.1
# 若做过 divert：dpkg-divert --remove --rename /usr/lib/aarch64-linux-gnu/libssc.so.2
sha256sum /usr/lib/aarch64-linux-gnu/libssc.so.2         # 期望回到 c45bc140ff26598c7ce315cad81cec8fe711dc02d70dc7788abc009a9ec88ac9
apt-mark hold libssc2 libssc-bin gir1.2-ssc-2            # 如需回到原 hold 状态按部署前记录恢复
```

- 依赖满足性：在机（forky/sid 源）`libglib2.0-0t64`、`libprotobuf-c1`、`libqrtr-glib0`、`libqmi-glib5 (>= 1.34.0)`、`libqmi-proxy` 需在部署前用 `dpkg-query -W` 实测（本轮零设备动作，未测）。
- 回滚包备料：`/tmp/b34-fix/debs/libssc2_0.4.4-2.1_arm64.deb`（参考包，sha `c45bc140…` 的 `.so` 来源）；部署时建议一并上传设备 `/tmp`。
- 部署前门禁：先在 QEMU/根文件系统副本做一次 `dpkg -i` + `dpkg -V` + `iio-sensor-proxy` 启动检查；真机 Claim/Release 与 `ppoll` 计数对照仍属**未上机**项。

## 8. 复跑与关键重试命令（网络/环境不通时）

```bash
# 1) 重新抓取 Debian 源码（如 /tmp 被清或首次失败；sha256 由脚本强制校验）
D=/tmp/libssc-pathb-20261228/src-dl; mkdir -p "$D"; cd "$D"
for f in libssc_0.4.4-2.1.dsc libssc_0.4.4.orig.tar.gz libssc_0.4.4-2.1.debian.tar.xz; do
  curl -fsSL --retry 3 --max-time 180 -o "$f" "https://deb.debian.org/debian/pool/main/libs/libssc/$f" || echo "FAIL $f"
done
sha256sum -c <<'EOF'
716d6bd6b34d2d753060c6b54c9a87e34fae75b724c763bf9ef487efa3621587  libssc_0.4.4.orig.tar.gz
8c1c4623366a25c62e1fbdcef3242504b56751746feaafb48160feb1eca343c8  libssc_0.4.4-2.1.debian.tar.xz
EOF
# 2) 全流程重建 + host 验证
cd /home/xuqianhui/y700-elden && bash sensors-userspace/scripts/libssc2-deb-20261228/build-deb-pathb.sh
# 产物：device/out/libssc2-deb-pathb-20261228/{*.deb,evidence/*}
# 归档 artifacts：sensors-userspace/reports/artifacts/libssc2-deb-pathb-20261228/
```

依赖的宿主输入：`aarch64-linux-gnu-gcc`、`meson 1.10.1`、`ninja 1.13.2`、`protoc 3.21.12` + `protoc-gen-c`（`/tmp/b34-fix/hostbin/usr/bin`）、`qemu-aarch64 10.2.1`、`dpkg-deb 1.23.7`、`dpkg-source`、`/tmp/b34-fix/debs`、`/opt/elden/arm64-trixie`、`/tmp/hostqrtr`、`/tmp/libssc-disable-src` + `/tmp/libssc-disable-build`（仅 §6 的 14×3 replay）。若缺失，脚本按默认值失败并留日志（`evidence/build.log`）。

## 9. 未证实 / 未上机

- **未上机 / 未部署**：真机 `dpkg -i`、`dpkg -V`、iio-sensor-proxy Claim/Release、`ppoll` 由 186k–393k 降至近 0 的实测均未做。
- **14 例 × 3 replay 不适用于路径 B 二进制**（§6）：路径 B 基线 `v0.4.4` 的 mock `ssc.py` 无 message 130 原语且不含 disable 0x11 补丁；14/14×3 仅在既有 PR #143 disable 构建上复跑通过。若要把 disable 0x11 补丁纳入下一版包，需以 PR #143 HEAD 为基线重新适配 sysroot/mock。
- `0001`/`0002` 的运行时行为只有二进制定向 + 上游 mock 全过为证；`0002` 的"失败分支 error 非 NULL"未构造专门的 `GError` 断言用例。
- `libssc-dev` 缺 GIR/VAPI/typelib（§5.5）；完整 Debian 等价 dev 包需能跑 `g-ir-scanner`/`vapigen` 的环境（或 chroot）。
- deb 非 bit-reproducible（包内 mtime 取构建时间；未设 `SOURCE_DATE_EPOCH`）。
- 网络通告：本轮 `deb.debian.org`/`sources.debian.org`/`snapshot.debian.org` 探测均 200（11:42:38Z），源码已抓取并校验，**网络阻塞项不存在**；若后续复跑遇 429/不可达，按 §8 命令重试并在复跑报告如实 gate=unverified。
