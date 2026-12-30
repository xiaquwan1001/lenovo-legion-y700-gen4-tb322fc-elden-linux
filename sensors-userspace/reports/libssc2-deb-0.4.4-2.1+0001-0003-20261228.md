# libssc2 / libssc-dev 0.4.4-2.1+0001-0003 arm64 .deb 交叉构建与离线验证（2026-12-28）

**数字结论：2 个 aarch64 .deb 产出（`libssc2` 36,340 B sha256 `bcce4139…`、`libssc-dev` 22,560 B sha256 `216a31be…`），包内 `libssc.so.2` sha256 `c152dc27…` 与构建产物一致；动态符号集与在机 `0.4.4-2.1` 69/69 一致；上游 mock 7 个测试二进制 15/15 ok；disable 应答 14 例 × 3 轮 replay PASS；`md5sums`（host 版 `dpkg -V`）4/4 + 21/21 OK。** 未部署、**未上机**、未外发、未 git commit/push、零设备动作。
**两项必读差异**：(1) 在机 `0.4.4-2.1` 含 Debian 0.4.4-2 的 discovery-timeout backport（二进制证据见 §5），本包基于 upstream `v0.4.4` tag **不含**它；(2) `/tmp/b34-fix/sysroot` 今日已断链，本报告按可用环境复建 overlay sysroot 后重跑（§2）。

## 1. 边界与口径

- 任务：`t-20261228-9cc2e2`（[sensors][host] 部署备料，p2）。host-only：只用宿主 `aarch64-linux-gnu-gcc` / `qemu-aarch64` / `dpkg-deb`；**未**跑 `device-ctl`/ssh/fastboot，**未**外发邮件/MR/issue/评论，**未** git commit/push。
- 未改在役件、未改既有报告/证据/artifacts；新增文件只有本报告、复跑脚本 `sensors-userspace/scripts/libssc2-deb-20261228/build-deb.sh` 与本报告 artifacts 目录。
- 包落盘：`device/out/libssc2-deb-20261228/`（gitignored）：
  - `libssc2_0.4.4-2.1+0001-0003_arm64.deb`（36,340 B）
  - `libssc-dev_0.4.4-2.1+0001-0003_arm64.deb`（22,560 B）
  - `evidence/`（本次运行 `sha256s.txt` / `deb-verify.txt` / `upstream-tests.txt` / `mock-disable-replay.txt` / `build.log`）
- 状态词：构建与 host 验证 = **已证实**；真机安装/运行 = **未部署 / 未上机**；`0.4.4-2` backport 对部署的影响 = **未证实**（见 §9）。

## 2. 环境与漂移（如实记录）

- `/tmp/b34-fix` 仍在（`libssc044` git 仓库、`debs/`、`hostbin/`、`sscbuild/`、`v2build/` 等）。
- **但 `/tmp/b34-fix/sysroot`（及 `v2build/sysroot`）已不可用**：其内容是指向 `/home/xuqianhui/elden-cache/sysroot/trixie/root/...` 的符号链接，该目录于 2026-12-28 15:21 被重写为一个仅 20 MB 的 phosh-osk-stub chroot 残留（只有 `src/build` 与 `usr/lib/python3.13`、`usr/share/glib-2.0/codegen`），旧的 `usr/lib/aarch64-linux-gnu/pkgconfig/*.pc`、头文件与目标库全部断链（实测 `PKG_CONFIG_LIBDIR=/tmp/b34-fix/sysroot/usr/lib/aarch64-linux-gnu/pkgconfig pkg-config --modversion glib-2.0` = not found）。**既有 disable 复跑命令 `QEMU_SYSROOT=/tmp/b34-fix/sysroot` 现在会失败**：2026-12-28 本轮实测 `replay.sh` 在编译 `close-probe.c` 时即报 `fatal error: glib-object.h: No such file or directory`（rc=1），未到 mock 阶段（本轮**未改**既有 `replay.sh`/artifacts）。
- 按 spec「若 /tmp 已被清理则按报告记录复建，不伪造」复建 **overlay sysroot**：基座 `/opt/elden/arm64-trixie`（完整 trixie arm64 rootfs，GLib 2.84.4）+ 从 `/tmp/b34-fix/debs` 解出的 10 个 arm64 deb（`libqmi-glib5/-dev 1.36.0-1`、`libqrtr-glib0/-dev 1.2.2-1+b2`、`libprotobuf-c1/-dev 1.5.1-1`、`libmbim-glib4/-dev 1.32.0-1`、`libgudev-1.0-0/-dev 238-6`），逐条符号链接基座条目后再叠加新文件，不写 `/opt`。
- 交叉构建另需两项不在默认 `PATH` 的工具：`protoc-gen-c`（`/tmp/b34-fix/hostbin/usr/bin`，来自 `protobuf-c-compiler 1.5.1-1`）；mock 服务器用宿主 x86-64 `libqrtr.so.1`（`/tmp/hostqrtr/libqrtr1_1.1-2ubuntu2_amd64.deb`，sha256 `1b14be18…`，与既有 `/tmp/libssc-disable-build/.../libqrtr.so` 同 sha）。
- `gobject-introspection-1.0` 在 overlay sysroot 中被隐藏（无 `g-ir-scanner`/`vapigen`，交叉构建不生成 GIR/VAPI，见 §5.3）。

## 3. 源码、补丁与可复现构建

- 源码：upstream `v0.4.4` tag = `0cf77b93b55752da34dca2dcecc06fca8665184b`（`/tmp/b34-fix/libssc044`，`git archive` 70 文件），tar sha256 `b362f6260c3c8e839db374d1d51cb5787b71ef1c7bf5e12f288786939a2e93df`。
- 三枚补丁（`kernel/sensors/patches/libssc-20261221/`，按 0001→0003 `patch -p1` 干净应用）：
  | 补丁 | sha256 | 内容 |
  |---|---|---|
  | `0001-sensor-fix-use-after-free-on-failed-enable-disable.patch` | `8abf049a…` | `sensor_open_ready`/`sensor_close_ready`：`g_debug` 移到 `g_task_return_error` 之前（UAF） |
  | `0002-sensor-propagate-GError-from-open-close-ready.patch` | `9de5175f…` | 6 个传感器 × 12 处失败分支改为 `g_task_return_error(task, g_steal_pointer(&error))` |
  | `0003-common-block-in-main-context-while-waiting.patch` | `00655cbc…` | `ssc_common_wait_sync_context`：`g_main_context_iteration(default, TRUE)`（FALSE→TRUE，不加超时） |
- 版本口径：`0.4.4-2.1+0001-0003`（两个包同版本；`libssc-dev` 依赖 `libssc2 (= 0.4.4-2.1+0001-0003)`）。
- 构建参数：`meson --cross-file … --prefix=/usr --libdir=lib/aarch64-linux-gnu --buildtype=plain`；`CFLAGS="-O2 -g -fstack-protector-strong -ffile-prefix-map=<src>=/build/libssc-0.4.4"`；`LDFLAGS="-Wl,-z,relro -Wl,-z,now"`；strip 用 `aarch64-linux-gnu-strip --strip-unneeded`。
- 复跑入口（一条命令重建源码→补丁→overlay sysroot→patched/pristine 双构建→7 测试→disable replay→打包→校验，约 2 分钟）：

  ```bash
  cd /home/xuqianhui/y700-elden && bash sensors-userspace/scripts/libssc2-deb-20261228/build-deb.sh
  ```

  可用环境变量覆盖输入：`LIBSSC_GIT` `PATCH_DIR` `SYSROOT_BASE` `DEB_POOL` `REF_DIR` `QRTR_DEB` `PROTOC_GEN_C_DIR` `DEB_VERSION` `WORK` `OUT_DIR`（默认值见脚本头）。

## 4. 产物与校验（host 侧）

证据：[artifacts/sha256s.txt](artifacts/libssc2-deb-20261228/sha256s.txt)、[artifacts/deb-verify.txt](artifacts/libssc2-deb-20261228/deb-verify.txt)。

| 项 | 值 |
|---|---|
| 交叉构建（未 strip）`libssc.so.2` sha256 | `16e594d44dccfdc6457024c4c1172c80fcbbfd72bfc153ac75a2c47ce7c3ecfe` |
| 包内（strip）`libssc.so.2` sha256 | `c152dc27bbd5b5db9bd6dbbaa972cb689b5ae5ae967d673a0828225ff0ec4525` |
| pristine（无补丁）`libssc.so.2` sha256 | `a9e7bb04a65cf857c64d85f1e943116289e91a829a71b45d73cf1d77e1b93b07` |
| `libssc2_0.4.4-2.1+0001-0003_arm64.deb` | 36,340 B，sha256 `bcce4139c2e86d53703afa2b41d763c6541e64001382237ac2d30ee1351a57cf` |
| `libssc-dev_0.4.4-2.1+0001-0003_arm64.deb` | 22,560 B，sha256 `216a31be16363df24642973dbb96044b660d7fe25368a8b4852367ad85d6c2da` |

- **deb 内 `.so` 与构建产物一致**：`dpkg-deb -x` 解包后与打包前 staged 文件 `cmp` 相同（`deb .so == packaged artifact: YES`）。
- **`dpkg -V` 等价校验（host）**：按 `DEBIAN/md5sums` 对解包树 `md5sum -c`，`libssc2` 4/4 OK、`libssc-dev` 21/21 OK（打包时共 25 条）。设备上对应的真命令是 `dpkg -V libssc2 libssc-dev`（见 §7，未执行）。
- **符号集**：`nm -D --defined-only --with-symbol-versions` 69/69 与在机 `0.4.4-2.1` `.so`（sha `c45bc140…`）**完全一致**（`LIBSSC_0.4.0` 版本节点不变）；`shlibs`（`libssc 2 libssc2 (>= 0.4.4)`）、`symbols`（70 行）、`triggers`（`activate-noawait ldconfig`）直接沿用参考包（符号逐条核对存在）。
- 包内容对照参考包：`libssc2` = `/usr/lib/aarch64-linux-gnu/libssc.so.2` + `usr/share/doc/libssc2/{changelog.Debian.gz,changelog.gz,copyright}`；`libssc-dev` = `usr/include/libssc/*`（17 个头）+ `pkgconfig/libssc.pc` + `libssc.so -> libssc.so.2` 符号链接 + 同 3 份 doc。`copyright`/`changelog.gz` 取自参考 `0.4.4-2.1` 包（同一 upstream v0.4.4 文档）；`changelog.Debian.gz` 本次重写为本地构建条目。
- **deb 非 bit-reproducible**：control/data 内文件 mtime 取构建时刻，两次运行 deb sha 不同（`5c7b0919…` → `bcce4139…`）；`.so` sha 稳定。

## 5. 与在机 `0.4.4-2.1` 的差异（部署前必读）

参考包 = `/tmp/b34-fix/debs/libssc2_0.4.4-2.1_arm64.deb`（`libssc.so.2` sha `c45bc140ff26598c7ce315cad81cec8fe711dc02d70dc7788abc009a9ec88ac9`，与 2026-12-24 设备只读记录一致）。证据见 `artifacts/libssc2-deb-20261228/deb-verify.txt`。

1. **多了 3 枚补丁**（§3）：UAF 日志顺序、`GError` 传播、`FALSE→TRUE` 等待循环。
2. **少了 Debian `0.4.4-2` 的 CPU 补丁 backport**：
   - 参考包 `changelog.Debian.gz`：`libssc (0.4.4-2) unstable; urgency=medium — Add patches to prevent 100% CPU usage. Backported from upstream MR.`（2026-09-08，Guido Günther）；
   - 二进制证据（`strings` 仅在参考 `.so` 出现、pristine v0.4.4 没有）：`priv->discovery_timeout_id`、`sensor_service_discovery_timeout`、`Sensor service discovery timed out`、`'registry' sensor unavailable after %ds, is hexagonrpcd running?`（在 PR #143 HEAD 源码里能 grep 到同名字符串：`libssc-sensor.c` 的 discovery 超时逻辑）；参考 `.so` 的 `bl g_task_return_error` = **16**，pristine v0.4.4 = **15**（多 1 处，落在该 backport 路径）；
   - **在机 `0.4.4-2.1` 的等待循环仍是 `may_block=FALSE`**：参考 `.so` 反汇编在 `g_main_context_iteration` 调用点前为 `mov w1, #0x0`（与 2026-12-24 报告的“上游 main 仍 FALSE / #133 未改该循环”一致）⇒ `0003` 仍然必要；
   - 本包基于 upstream `v0.4.4` tag，**不含** discovery-timeout backport ⇒ 直接 `dpkg -i` 本包会**回退**该 Debian 补丁（`/tmp/b34-fix` 无 Debian 源码 `debian/patches`，本轮无法离线并入）。**是否接受该回退、或改为在 Debian `0.4.4-2.1` 源码上叠 0001–0003 重打包，需 supervisor/用户裁决（见 §9）。**
3. **`libssc-dev` 缺 GIR/VAPI**：参考 `libssc-dev` 含 `usr/share/gir-1.0/SSC-2.gir`、`vala/vapi/libssc.{vapi,deps}`（Debian debhelper 用 `g-ir-scanner`/`vapigen` 生成）；本机交叉环境没有这两个工具，本包 `libssc-dev` 只含 meson 可安装的 headers/pc/`.so` 链接。`gir1.2-ssc-2`（typelib）与 `libssc-bin`（`ssccli`）**未重建**，留在在机 `0.4.4-2.1`；因此 `libssc-dev` 的 `Depends` 从 `gir1.2-ssc-2 (= 0.4.4-2.1)` 放宽为 `gir1.2-ssc-2 (>= 0.4.4-2.1)`（否则不可满足），`Provides` 为 `gir1.2-ssc-2-dev (= 0.4.4-2.1+0001-0003)`。**设备部署只需 `libssc2`**；`libssc-dev` 仅作备料/编译头文件用。
4. **`libssc-bin`（`ssccli`）与 installed-tests python 模块不重建**：`meson install` 会装出 `usr/bin/ssccli`、`usr/libexec/installed-tests/libssc/ssc-server`、`usr/lib/python3/dist-packages/ssc_server/*`，但参考 `libssc2`/`libssc-dev` 均不含这些路径，故打包时排除；在机 `ssccli 0.4.4-2.1` 因 ABI（`LIBSSC_0.4.0`，69 符号）不变可继续使用。
5. **工具链/硬化差异**：本包用 Ubuntu cross `aarch64-linux-gnu-gcc 15.2.0-16ubuntu1` + `ld 2.46`，Debian 参考包用 trixie buildd 工具链；两者 `NEEDED` 同为 9 个库、`BIND_NOW`/`GNU_RELRO` 均有；本包无 `-mbranch-protection=standard`（参考 `.so` 有 `AArch64 feature: BTI, PAC, GCS` note，本包无）、无 `.gnu_debuglink`/`-dbgsym` 分离调试包（参考有 `7f34e56e….debug` 链接）。功能不受影响，属部署/安全硬化差异。
6. **`libqmi` 版本门槛**：upstream v0.4.4 `meson.build` 下限 `libqmi_version='1.33.4'`；参考包 `Depends` 写 `libqmi-glib5 (>= 1.34.0)`，本包**原样保留**（不放松）；本次链接用 1.36.0；`.gnu.version_r` 只含 `libm/libc/ld-linux/libprotobuf-c` 的版本需求，**没有任何带版本的 libqmi 符号**（§3 的 3 枚补丁未引入 1.34+ API；该门槛来自 `libssc-disable-response-20261228` 的 `get_response()`，未加入本包）。在机 `libqmi` 据 `reports/libssc-disable-response-20261228.md` 记为 **1.38.0**，满足 `>= 1.34.0`。

## 6. 验证结果（host-only）

- **上游 mock 回归（本包构建，patched）**：`qemu-aarch64` + host `ssc-server`（`QEMU_LD_PREFIX=<overlay sysroot>`，`mocking/ssc_server/ssc-server ./tests/<t>`）——`tests-general` 3/3、`tests-proximity` 2/2、`tests-light` 2/2、`tests-accelerometer` 3/3、`tests-compass` 2/2、`tests-magnetometer` 2/2、`tests-no-service` 1/1，共 **15/15 ok**，7 个二进制全 rc=0（`artifacts/.../upstream-tests.txt`）。注：上游 `v0.4.4` 只有 15 例；2026-12-28 早先记录的 16/16 是 PR #143 HEAD（多 `/libssc/sensor/firmware-error`）。
- **disable 应答 QEMU mock replay（14 例 × 3 轮）**：用既有 `/tmp/libssc-disable-src` + `/tmp/libssc-disable-build`（`libssc.so.2` sha `f51eeb43…`），`LIBSSC_SRC=… LIBSSC_BUILD=… QEMU_SYSROOT=<复建 overlay sysroot> REPEATS=3 bash sensors-userspace/patches/libssc-disable-response-20261228/replay.sh` ⇒ **`PASS mode=new cases=14 repeats=3`**（`artifacts/.../mock-disable-replay.txt`）。说明既有补丁/mock 结论在复建 sysroot 上仍成立。
  - **未对本包构建跑该 14 例**：`mock-disable.py` 依赖 PR #143 树的 `SSC.generate_protobuf_error_event`（message 130 mock），`v0.4.4` 的 `ssc.py` 没有该函数（实测 `AttributeError`）；且本包不含 disable 0x11 补丁，不适用 `mode=new` 期望。记为**不适用**，不是遗漏通过项。
- **二进制定向检查**（`deb-verify.txt`）：
  - `0003`：`ssc_common_wait_sync_context` 内 `g_main_context_iteration` 前 `mov w1,#0x0`（pristine / 在机参考）→ `mov w1,#0x1`（本包）；全 `.so` 唯一该调用点。
  - `0002`：`bl <g_task_return_error@plt>` 计数 15（pristine）→ **27**（本包），+12 与 12 处失败分支一一对应；在机参考 16。
  - `0001`：`sensor_close_ready`/`sensor_open_ready` 失败路径中 `bl <g_log@plt>` 出现在 `bl <g_task_return_error@plt>` **之前**（pristine 为之后）。
- **包内二进制实跑**：用 `dpkg-deb -x` 解出的 `libssc.so.2` 作为 `LD_LIBRARY_PATH` 跑 `tests-no-service` 1/1 ok、`tests-general` 3/3 ok（qemu-aarch64）。
- **依赖检查**：`NEEDED` = `libglib-2.0.so.0 libgio-2.0.so.0 libgobject-2.0.so.0 libqmi-glib.so.5 libqrtr-glib.so.0 libprotobuf-c.so.1 libm.so.6 libc.so.6 ld-linux-aarch64.so.1`；overlay/基座对应库：`libqmi-glib.so.5.11.0`（1.36.0）、`libqrtr-glib.so.0.0.0`（1.2.2）、`libprotobuf-c.so.1.0.0`（1.5.1）、`libglib-2.0.so.0.8400.4`（2.84.4）、`libmbim-glib.so.4.9.0`（1.32.0）。control `Depends` 与参考包字段集相同（`Version`/`Installed-Size` 除外）：`libc6 (>= 2.17), libglib2.0-0t64 (>= 2.80.0), libprotobuf-c1 (>= 1.0.1), libqmi-glib5 (>= 1.34.0), libqmi-proxy, libqrtr-glib0 (>= 1.0.0)`。

## 7. 安装 / 校验 / 回滚命令（设备侧，未执行）

按仓规：自编件替发行版同名包需 `dpkg-divert` + `apt-mark hold`（参考 `phosh/scripts/phoc-install.sh`）；写前备份、写后读回。**本轮零设备动作，以下只是下一步备料命令。**

```sh
# 0) 现态记录（只读）
dpkg-query -W libssc2 libssc-dev libssc-bin gir1.2-ssc-2
sha256sum /usr/lib/aarch64-linux-gnu/libssc.so.2      # 期望在机 0.4.4-2.1: c45bc140ff26598c7ce315cad81cec8fe711dc02d70dc7788abc009a9ec88ac9

# 1) 备份 + hold（设备侧 /tmp 或 device/backup，按 device/AGENTS.md 走 device-ctl put/get）
cp -a /usr/lib/aarch64-linux-gnu/libssc.so.2 /tmp/libssc.so.2.bak-0.4.4-2.1
apt-mark hold libssc2 libssc-bin gir1.2-ssc-2
# libssc2 为 Multi-Arch: same，如要 divert：
# dpkg-divert --divert /usr/lib/aarch64-linux-gnu/libssc.so.2.dpkg-dist --rename /usr/lib/aarch64-linux-gnu/libssc.so.2

# 2) 安装（先备料上传 .deb 到 /tmp）
dpkg -i /tmp/libssc2_0.4.4-2.1+0001-0003_arm64.deb
# 仅需要开发头文件时再装（会因 Provides/Depends 变体核对 gir1.2-ssc-2）：
# dpkg -i /tmp/libssc-dev_0.4.4-2.1+0001-0003_arm64.deb

# 3) 校验（写后读回）
dpkg -V libssc2                                          # 无输出 = OK
dpkg-query -W -f='${Package} ${Version}\n' libssc2
sha256sum /usr/lib/aarch64-linux-gnu/libssc.so.2         # 期望本包: c152dc27bbd5b5db9bd6dbbaa972cb689b5ae5ae967d673a0828225ff0ec4525
ldd /usr/libexec/iio-sensor-proxy | grep libssc          # 应解析到 /usr/lib/aarch64-linux-gnu/libssc.so.2（无 not found）
dpkg --audit

# 4) 回滚
apt-mark unhold libssc2 libssc-bin gir1.2-ssc-2
dpkg -i /tmp/libssc2_0.4.4-2.1_arm64.deb                 # 或 apt-get install --reinstall libssc2=0.4.4-2.1
# 若做过 divert：dpkg-divert --remove --rename /usr/lib/aarch64-linux-gnu/libssc.so.2
sha256sum /usr/lib/aarch64-linux-gnu/libssc.so.2         # 期望回到 c45bc140…
```

- 依赖满足性：在机（forky/sid 源）`libglib2.0-0t64`、`libprotobuf-c1`、`libqrtr-glib0`、`libqmi-glib5 (>= 1.34.0)`、`libqmi-proxy` 需在部署前用 `dpkg-query -W` 实测（本轮零设备动作，未测；`libqmi` 1.38.0 引自 2026-12-28 disable 报告）。
- 部署前门禁：先在 QEMU/根文件系统副本做一次 `dpkg -i` + `dpkg -V` + `iio-sensor-proxy` 启动检查；真机 Claim/Release 与 `ppoll` 计数对照仍属**未上机**项。

## 8. 复跑（本报告全部读数）

```bash
cd /home/xuqianhui/y700-elden
bash sensors-userspace/scripts/libssc2-deb-20261228/build-deb.sh
# 产物与证据：device/out/libssc2-deb-20261228/{*.deb,evidence/*}
# 归档 artifacts：sensors-userspace/reports/artifacts/libssc2-deb-20261228/
```

依赖的宿主输入：`aarch64-linux-gnu-gcc`、`meson 1.10.1`、`ninja 1.13.2`、`protoc 3.21.12` + `protoc-gen-c`（`/tmp/b34-fix/hostbin/usr/bin`）、`qemu-aarch64 10.2.1`、`dpkg-deb 1.23.7`、`libssc044` git 仓（`v0.4.4`）、`/tmp/b34-fix/debs`、`/opt/elden/arm64-trixie`、`/tmp/hostqrtr`。若这些路径缺失，脚本按上述默认值失败并留日志（`evidence/build.log`）。

## 9. 未证实 / 待裁决

- **未上机 / 未部署**：真机 `dpkg -i`、`dpkg -V`、iio-sensor-proxy Claim/Release、`ppoll` 由 186k–393k 降至近 0 的实测均未做。
- **待裁决（部署风险）**：本包缺少 Debian `0.4.4-2` 的 discovery-timeout backport（§5.2）。两条路：(A) 接受回退该 backport，直接用本包做 0001–0003 验证；(B) 取 Debian `libssc 0.4.4-2.1` 源码（含 `debian/patches`）叠 0001–0003 重打包后再上机。本轮 `/tmp/b34-fix` 无 Debian 源码包，未自行并入/重建该 backport。
- `0001`/`0002` 的运行时行为只有二进制定向 + 上游 mock 全过为证；`0002` 的“失败分支 error 非 NULL”在 mock 的 `unavailable/unsupported` 路径走到 `0001` 的 open 失败分支，但未构造专门的 `GError` 断言用例。
- `libssc-dev` 的 GIR/VAPI/typelib 缺失（§5.3）；若要完整 Debian 等价 dev 包，需要在能跑 `g-ir-scanner`/`vapigen` 的环境（或 chroot）重建。
- disable 14 例对**本包**不适用（§6）；如要把 disable 0x11 补丁也进下一版包，需要以 PR #143 HEAD（含 message 130 mock）为基线并重新做 sysroot/mock 适配。
- deb 非 bit-reproducible（未设 `SOURCE_DATE_EPOCH`、包内 mtime 取构建时间）；如需可复现构建，后续可加 `SOURCE_DATE_EPOCH`。
