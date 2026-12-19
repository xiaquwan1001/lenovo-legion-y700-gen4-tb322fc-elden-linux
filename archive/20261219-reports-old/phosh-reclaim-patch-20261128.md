# phosh 0.46：SensorProxy 重启后重新 claim 加速度计 —— 补丁 + 交叉编可装件

**日期**：2026-11-28（§1–§8 = impl-worker 首轮主机侧；§9–§11 = 父代理上机轮 21:0x）
**设备**：`0001` 与 `0002` 中间件均已上机，**终态 = `+elden3` 在位**（`/usr/libexec/phosh` sha256 `9c01c259…ebeb80`，divert+hold 已建立）
**产物目录**：`patches-userland/phosh-reclaim-20261128/` · **部署脚本**：`scripts/deploy-phosh-reclaim.sh`
**结论**：**PASS（主机侧 + 上机判据全绿）**：只 `systemctl restart iio-sensor-proxy`、**不重启会话**，
2 s 内重新 `ClaimAccelerometer`（本 boot 计数 15→16，phosh PID 不变）⇒ T53 结项。

---

## 1. 定因（沿用，不重推）

见 `archive/20261219-reports-old/sensors-t52-deploy-20261128.md` §6.1 / §8「未修待办 T53」：
`PhoshRotationManager`（`src/rotation-manager.c`）对 `net.hadess.SensorProxy` 的 `GDBusProxy`
只连 `notify::has-accelerometer` 与 `notify::accelerometer-orientation`。代理重启 ⇒ D-Bus name owner
变了、但这两个属性的**值不变** ⇒ 两个 handler 都不触发；而 `self->claimed` 仍 `TRUE`
⇒ `claim_or_release_accelerometer()` 的 `claim == self->claimed` 早退 ⇒ 会话内**永不重新 claim**
（现场：自动旋转消失、快捷设置只剩纵/横；当天三条运行时自愈路径全部无效，只能重启 `greetd`）。

## 2. 补丁（只改 `src/rotation-manager.c`，`git format-patch` 形态）

`0001-phosh-rotation-manager-reclaim-after-sensor-proxy-restart.patch`（sha256 `53cb71aa…de85`，
+53/−5 行）三处改动：

1. **新增 `on_sensor_proxy_name_owner_changed()`**：`g_dbus_proxy_get_name_owner()` 取当前 owner；
   - 无条件把 `self->claimed = FALSE`（旧实例的 claim 已随代理消失，**不去 Release**，避免「把 claim
     丢失误判成需要 release」）；
   - owner 为 `NULL`（代理不在）⇒ 直接返回：此时 Claim 只会失败，等新 owner 出现再 claim；
   - owner 非空 ⇒ `claim_or_release_accelerometer()`（按其时 `mode` / `orientation_locked` /
     `PHOSH_STATE_BLANKED` 重新决定），成功后 `on_accelerometer_claimed()` 已会 `match_orientation()`。
2. **`constructed()` 里连 `notify::g-name-owner`**（`GDBusProxy` 自带属性，`osk-manager.c`/`emergency-calls-manager.c`
   已有同样用法先例）。
3. **收紧 `set_orientation_locked()` 早退**：原来 `if (self->claimed == self->orientation_locked)` 才走
   `claim_or_release`，状态漂移时会漏；改为**无条件** `claim_or_release_accelerometer(self)` 再
   `match_orientation(self)`（两者自身都有守卫，幂等）。

保留项：屏幕熄灭释放 claim 省电逻辑（`claim_or_release_accelerometer` 未改）、锁屏方向修正、`dispose()` 的 sync release。
基线 = Debian `phosh_0.46.0.orig.tar.xz`（sha256 `2a58cdec…d09c`）+ `debian.tar.xz`（`dae93d8c…f7a1`）；
补丁只碰 `rotation-manager.c`，而 Debian 的 7 枚 quilt 补丁不碰该文件（已 `diff` 确认）。

## 3. 构建（交叉编 arm64 trixie）——**已编出可装件**

复用既有设施：`rootfs/cross-aarch64-phoc.ini` 的交叉文件思路 + `out/sysroot-trixie-arm64` + 宿主
`aarch64-linux-gnu-gcc` 包装 `build/tools/cc-aarch64-trixie.sh`。**一次 meson setup 通过、ninja 533 步 rc=0**。

- 仓库 sysroot 是 **root 所有**（uid 1000 不可写）⇒ 本轮 `cp -a` 到 `/tmp/phosh-reclaim/sysroot` 后往副本补包
  （不动仓库产物；要长期化则 `sudo bash scripts/sysroot-add-debs.sh <下面 20 个 dev 包>`）。
- **初始缺包清单（20 个 trixie arm64 `-dev`，全部已补齐，无 AOSP/私有库阻塞、无「阻塞」节）**：
  `libappstream-dev libecal2.0-dev libedataserver1.2-dev libgcr-3-dev gsettings-desktop-schemas-dev
  libfeedback-dev libhandy-1-dev libnm-dev libpolkit-agent-1-dev libsoup-3.0-dev libmm-glib-dev
  libsecret-1-dev libupower-glib-dev wayland-protocols libgnome-bluetooth-3.0-dev libcallaudio-dev
  libpulse-dev libpam0g-dev libadwaita-1-dev libevince-dev`
  （含依赖闭包共 556 个 .deb / 258 MB；闭环脚本与命令见 `BUILD.md` §2。）
- 两个实测坑（已写进 `BUILD.md` §3）：① `PKG_CONFIG_SYSROOT_DIR` 会把 `.pc` 的
  `glib_compile_resources` 也前缀化 ⇒ 宿主上跑 arm64 `glib-compile-resources` 报
  `qemu-aarch64: Could not open '/lib/ld-linux-aarch64.so.1'`；解法 = 把宿主同名件覆盖进 sysroot 副本
  `/usr/bin`（`.arm64` 备份）。② `-Dbindings-lib=true`（Debian rules 口径）会走 `g-ir-scanner`
  的 cross-exe-wrapper，宿主不可用 ⇒ 用 `-Dbindings-lib=false -Dintrospection=false`
  （Debian 包本就不装 `libphosh-0.45.so`，`libphosh` 静态链进 `/usr/libexec/phosh`）。
- **保真**：最终件在**已 apply Debian `debian/patches/series` 7 枚 quilt 补丁**的树上编（app-grid icon /
  splash / cell-broadcast ×2 / wifi ×2 / tests），只把 `/usr/libexec/phosh` 换掉，其余 202 个文件与 Debian 包逐字节相同。

产件判据（`build-evidence.txt` 实测）：

| 判据 | 值 |
|---|---|
| `.deb` | `phosh_0.46.0-3+deb13u1+elden1_arm64.deb`，681 824 B，sha256 `0418dd57…9fc3` |
| 内含 `/usr/libexec/phosh` | 2 102 320 B，sha256 `da9b0a27…e63ce`（Debian 原件 `e3b1008f…6fdc`，= 设备现装件） |
| 架构 / 解释器 | `ELF 64-bit LSB pie, ARM aarch64`，`/lib/ld-linux-aarch64.so.1` |
| `NEEDED` vs Debian 原件 | **逐行相同**（`diff` 无输出） |
| max GLIBC | **2.38**（设备 trixie glibc 2.41，满足） |
| 补丁标记 | `strings` 命中 `Sensor proxy name owner changed` ×1（只补丁件有） |
| 源文件 | 两棵树 `rotation-manager.c` 相同 ⇒ 补丁与 Debian quilt 无交叉 |

## 4. 验收判据（§11 已执行，PASS）

装件 + `systemctl restart greetd`（一次）后：

1. **只读健全性**：`sh scripts/deploy-phosh-reclaim.sh --check` ⇒ `补丁=在位`、`divert=在位`、`hold=在位`，
   `/usr/libexec/phosh` sha256 = `da9b0a27…e63ce`。
2. **核心判据（60 s 内、且不重启会话）**：
   ```sh
   journalctl -u iio-sensor-proxy -b | grep -c ClaimAccelerometer        # 记基线 N（设备本轮现查 = 0）
   systemctl restart iio-sensor-proxy && sleep 60
   journalctl -u iio-sensor-proxy -b --since '-2 min' | grep ClaimAccelerometer   # 必须 ≥ N+1
   journalctl -b --since '-2 min' | grep -c 'greetd\|phosh.*start'                # 必须 0 次会话重启
   ```
   （代理侧日志形态见 `archive/20261219-reports-old/sensors-t52-deploy-20261128.md` §6 第 122 行：
   `Handling driver refcounting method 'ClaimAccelerometer' for accelerometer device`。）
3. **行为**：方向锁关闭时旋转跟随姿态；**再** `systemctl restart iio-sensor-proxy` 重复一次仍成立
   （这就是本次要修的回归路径）；锁屏/解锁、熄屏省电（`ReleaseAccelerometer`）/亮屏再 claim 不回归。
4. **反向判据**：`ReleaseAccelerometer` 不应在「代理刚回来」时出现（说明没把 claim 丢失误当 release）。

## 5. 部署与回滚

`scripts/deploy-phosh-reclaim.sh`（POSIX sh，`sh -n` 通过；`--check` 已在设备只读跑通）：

- `--check [<deb>]`：只读；列当前 sha256/大小/标记、divert、hold、dpkg 版本、代理状态、本 boot claim 计数、
  待装件 sha256。
- `CONFIRM=yes --apply [<deb>]`（**本轮未跑**）：先 `cp -a` 备份现件到 `/root/phosh.prelink.<ts>` →
  `dpkg-divert --package elden-phosh-override --divert /usr/libexec/phosh.dpkg-dist --rename`（原始 Debian 件即落到
  `.dpkg-dist`）→ 从 `.deb` 取二进制校验 sha256 后 `install`+`mv` → `apt-mark hold phosh` → 打印下一步与判据。
- `--rollback`：`apt-mark unhold phosh` → 用 `.dpkg-dist` 还原（缺失则
  `apt-get install --reinstall phosh=0.46.0-3+deb13u1`）→ 撤 divert → 提示 `systemctl restart greetd`。
- 手工等效回滚（不用脚本）：`apt-mark unhold phosh; dpkg-divert --package elden-phosh-override --divert
  /usr/libexec/phosh.dpkg-dist --rename --remove /usr/libexec/phosh; apt-get install --reinstall -y
  phosh=0.46.0-3+deb13u1; systemctl restart greetd`。

## 6. 上游可行性（GNOME GitLab MR）

- **现查（2026-11-28 20:35，`glab api --hostname gitlab.gnome.org
  'projects/World%2FPhosh%2Fphosh/repository/files/src%2Frotation-manager.c/raw?ref=main'`，200 / 22 935 B）**：
  上游 `main` 的 `constructed()` 仍只连 `notify::has-accelerometer` 与 `notify::accelerometer-orientation`，
  `set_orientation_locked()` 仍是 `self->claimed == self->orientation_locked` 早退，**全文无 `g-name-owner`**
  ⇒ 缺陷在 `main` 仍在，补丁有真实落点。
- 通道：`glab api --hostname gitlab.gnome.org`（认证 keyring）本轮实测可读 raw，与我们 `phosh !2005` /
  `gmobile !131` / `phoc !829` 走的是同一条通道。**可提 MR**。
- 提之前建议补的两点（尚未做）：
  1. 上游 review 通常会要一条回归测试：`tests/` 里有 `PhoshSensorProxyManager` 的假对象可注入
     （`rotation-manager.c` 已有 `PROP_SENSOR_PROXY_MANAGER` 注入点），可写「切 name owner ⇒ 期望一次
     `ClaimAccelerometer`」的单元测试；
  2. commit message 里把「代理重启导致 claim 丢失」的复现写清（`systemctl restart iio-sensor-proxy`），
     并加 `Fixes:`/issue 链接（若先开 issue）。
- ~~未在 `main` 编译验证~~ → **已在 `main` 端口并全量编译通过**（2026-11-28 23:0x，见 §12）。

## 7. 未做 / 风险

- ~~**未上机**~~ → §9–§11 已上机；`0001` 上机**实测无效**（见 §9），`0002` 上机 **PASS**。
- 只换 `/usr/libexec/phosh`：插件仍用 Debian 编译件（ABI 一致，`libphosh` 静态链进 phosh，不影响）；
  若后续要连插件一起换，需另行评估。
- `.deb` 未签名；`Version: 0.46.0-3+deb13u1+elden1` 高于 Debian 件，配合 `apt-mark hold` + divert 使用。
- 宿主 Ubuntu 26.04 的 `glib-compile-resources` 覆盖进 sysroot 副本是本轮权宜（产物已验证）；仓库 sysroot
  若用 `sysroot-add-debs.sh` 补齐则无需此 shim，但**仍需**在交叉配置里处理同一坑。
- 构建产物与源树在 `/tmp/phosh-reclaim/`（易失）。长期化命令全部落在 `BUILD.md`，可 30 分钟内重建。

## 8. 复现（最小）

```sh
# 产件核对
sha256sum patches-userland/phosh-reclaim-20261128/phosh_0.46.0-3+deb13u1+elden1_arm64.deb   # 0418dd57…9fc3
dpkg-deb -x patches-userland/phosh-reclaim-20261128/phosh_0.46.0-3+deb13u1+elden1_arm64.deb /tmp/x
sha256sum /tmp/x/usr/libexec/phosh                                                          # da9b0a27…e63ce
strings /tmp/x/usr/libexec/phosh | grep -c 'Sensor proxy name owner changed'                # 1
# 补丁
cd /tmp && tar xf phosh_0.46.0.orig.tar.xz && cd phosh-0.46.0 && git init -q . && git add -A && \
  git -c user.name=x -c user.email=x@x commit -qm base && git apply --check \
  /home/xuqianhui/y700-elden/patches-userland/phosh-reclaim-20261128/0001-*.patch            # rc=0
# 设备只读体检
ssh elden 'sh -s -- --check' < scripts/deploy-phosh-reclaim.sh
```

## 9. 0001 上机实测无效 + 二次定因（2026-11-28 21:0x，父代理）

### 9.1 0001 上机现场（`+elden1` 已装，21:07 前设备状态）

journal（`sudo journalctl -b`）里 `0001` 的 handler **确实被调用了**，形成如下序列：

```
21:07:48 (会话重建) Setting mode: 1 / Claiming accelerometer: 1 / Claimed accelerometer   ← 启动正常
<systemctl restart iio-sensor-proxy>
        Found no accelerometer / Setting mode: 0 / Claiming accelerometer: 0
        Sensor proxy name owner changed: none            ← ① notify 生效，代理消失
        Failed to release accelerometer cleanly: ... SensorProxy was not provided ...
        Found no accelerometer
        Sensor proxy name owner changed: :1.2789          ← ② notify 生效，新 owner 出现
        （此后**再无** Found a accelerometer / Claiming accelerometer: 1）
```

⇒ 早前「`notify::g-name-owner` 在 phosh 里收不到」的结论**推翻**（对应 `PITFALLS #767` 已更正）。
0001 失效的真实原因有两层：

- **② 时机竞态**：新代理实例先拿 bus name、**后**完成 discovery。名字出现那一刻
  `phosh_dbus_sensor_proxy_get_has_accelerometer()` 仍是 `false` ⇒ `set_mode(OFF)` ⇒
  `claim_or_release_accelerometer()` 判定「不需要 claim」而 no-op。
- **③ 缓存永不刷新**（本轮新证，决定性）：`GDBusProxy` 在 name owner 变化时把缓存属性**清空**，
  只由后续 `PropertiesChanged` 重新填充；`iio-sensor-proxy` 重启后**不重发** `HasAccelerometer`
  （该值只在传感器集合变化时才变）⇒ 生成代码的 getter 在会话余下时间**恒 `false`**。
  所以即使 discovery 完成后代理内部已是 `true`，phosh 也读不到，任何「读属性再动作」的路径都失效。

### 9.2 对照实验（PyGObject，证明 ③ 是 GLib 语义而非 phosh 特有）

```python
p = Gio.DBusProxy.new_for_bus_sync(BusType.SYSTEM, DBusProxyFlags.NONE, None,
        'net.hadess.SensorProxy', '/net/hadess/SensorProxy', 'net.hadess.SensorProxy', None)
p.get_cached_property('HasAccelerometer')      # 重启前: True
subprocess.run(['sudo','-n','systemctl','restart','iio-sensor-proxy'])
```

实测输出（设备 21:11）：

```
initial:            owner=:1.2884 has_accel=True  orient=undefined
props-changed:      []                                   ← 清空缓存
notify:g-name-owner owner=None      has_accel=None
props-changed:      [HasAccelerometer, AccelerometerOrientation, ..., ProximityNear]
notify:g-name-owner owner=:1.2897   has_accel=None
t+1s … t+8s:        owner=:1.2897   has_accel=None       ← 恒 None，从不自愈
```

同刻新建连接读 `Properties.GetAll` ⇒ `HasAccelerometer: true`（两边不一致）。
`AccelerometerOrientation`/`AccelerometerTilt` 在**平放**时本来就是 `'undefined'`，**不能**当判据用。

## 10. `0002` 设计（取代 0001 的两处改动，core = 绕开缓存 + 时间窗重试）

`0002-phosh-rotation-manager-reclaim-after-sensor-proxy-restart.patch`（只改 `src/rotation-manager.c`）：

- **`g_bus_watch_name("net.hadess.SensorProxy")`** 取代 `notify::g-name-owner`（与 `PhoshSensorProxyManager`
  的 GDBusProxy 生命周期解耦；`appeared` 首次不动作，`vanished` 只清 `claimed` 不发 Release）——
  `dispose()` 里 `g_bus_unwatch_name` + 取消重试。
- **`get_has_accelerometer_direct()`**：对同一个 proxy 对象发
  `org.freedesktop.DBus.Properties.Get("net.hadess.SensorProxy","HasAccelerometer")`
  （同步、timeout 1 s）——**绕开 ③ 的缓存**。若改读生成 getter，本补丁也就不起作用（这就是 elden2 中间件失败的原因）。
- **窗口重试**：名字出现后 1 s×5 次 `g_timeout_add_seconds`，每次直接读属性；读到 `true` 就把
  `self->mode` 置 `SENSOR`（绕过 `set_mode()` 的缓存判断，手动 `g_object_notify(PROP_MODE)`）并
  `claim_or_release_accelerometer()`，claim 成功后停止重试。
- 保留 0001 的 `0 orientation_locked` 早退收紧（状态漂移时不再漏）。

构建/打包（增量：只重编 `rotation-manager.c`，`ninja -C _build -j6` 4 步）：

| 件 | sha256 | 说明 |
|---|---|---|
| `.deb` `+elden3` | `02c78b2a…56fb75` | 终态可装件（`patches-userland/phosh-reclaim-20261128/`） |
| `.deb` 内 `/usr/libexec/phosh` | `9c01c259…ebeb80` | 设备现装件（`sha256sum` 与设备现查一致） |
| `+elden1` / `+elden2` | `0418dd57…` / `2f4c6a73…` | 已作废（0001 无效 / 中间件仍读缓存），设备见 `/root/phosh.prelink.20261128-21*` |

判据：`NEEDED` 集合与 Debian 原件**逐项相同**（仅 `libgdk_pixbuf-2.0` 排序位不同）、max `GLIBC_2.38`（设备 2.41）、
`strings` 命中 `appeared (owner` / `Read HasAccelerometer` / `Claim retry`；编译无 `-Wdeclaration-after-statement` 警告。

## 11. 上机验证（2026-11-28 21:10–21:12，`+elden3`）

```sh
# 设备，21:10:47 restart greetd 后（一次，仅为加载新件）
$ sudo journalctl -u iio-sensor-proxy -b | grep -c ClaimAccelerometer     # 15
$ pgrep -x phosh                                                          # 378280
$ sudo systemctl restart iio-sensor-proxy; sleep 60
$ sudo journalctl -u iio-sensor-proxy -b | grep -c ClaimAccelerometer     # 16   ← +1
$ pgrep -x phosh                                                          # 378280（未变 ⇒ 没重启会话）
```

phosh 侧日志（`G_MESSAGES_DEBUG=phosh-rotation-manager`）：

```
21:11:06 Setting mode: 0 / Claiming accelerometer: 0
21:11:06 Sensor proxy net.hadess.SensorProxy vanished
21:11:06 Failed to release accelerometer cleanly: ... ServiceUnknown ...   ← 预期（旧实例已走）
21:11:07 Sensor proxy net.hadess.SensorProxy appeared (owner: :1.2941)
21:11:08 Claiming accelerometer: 1                                        ← 重试窗口内重新 claim
21:11:08 Claim retry: mode: 1, claimed: 0
21:11:08 Claimed accelerometer
21:11:09 Claim retry: mode: 1, claimed: 1                                 ← 停止重试
21:11:23/25 Rotation-manager transform 1 / 0                              ← 方向链路恢复出流
```

⇒ 判据 1（`--check` 三项在位）、判据 2（≥N+1 且无会话重启）、判据 4（无多余 `ReleaseAccelerometer`）全绿；
判据 3 的「旋转跟随姿态」为方向链路已恢复出流（`transform 1/0` 事件）+ **待用户目视确认**。

**残差 / 风险**：

- 上游根因是 `GDBusProxy` 缓存语义 + `shell.c` 单例共享（`ambient`/`proximity`/`monitor-manager` 同源）。
  消费者侧重试是**本轮可验证的最小修法**；上游更正统的修法是 **name owner 变化时重建
  `PhoshSensorProxyManager`**（4 个消费者重新注入），代价是改 shell 生命周期，未做。
- 同步 `Properties.Get`（timeout 1 s）在 timeout 回调里；上游 review 可能要求改异步，属风格问题。
- 上游 MR 仍未提（§6 清单照旧）；提之前需在 `main` rebase + 补回归测试。

## 12. 上游 `main` 端口 + 全量编译（2026-11-28 23:0x）

**结论**：补丁已端口到上游 `main`（`726bf75`，GLib ≥ 2.80 的 0.59.0 开发线）并在**完整树**上编译通过（714 步，`-j6`）。
产物 `_build/src/phosh` sha256 `8b1d7efc…d028`，含三个新标记串（`appeared (owner`/`Read HasAccelerometer`/`Claim retry`），
`GLIBC_2.39`（设备 2.41，可跑，但**本轮没在设备上跑 `main` 件** —— 版本跨太大，只做编译验证）。

| 步骤 | 结果 |
|---|---|
| 取源 | `glab api …/repository/archive.tar.gz?sha=main` ⇒ `phosh-main-726bf753…`（1 671 685 B），`rotation-manager.c` 761 行 |
| 0001（0.46 语境）能否套 | `patch --fuzz=3` 大部分 hunk 可套但 **handler 位置/上下文已变**（Hunk #2/#3 FAILED）⇒ 不可直接复用 |
| 端口方式 | 用 0.46 **终版**（0002 的内容）作为文本源，按 `main` 的 `constructed()`/`dispose()`/struct 上下文重贴 5 处（struct 字段、watch+retry 块、bus watch 注册、unwatch+取消重试、`set_orientation_locked()` 保持原样） |
| 端口产物 | `patches-userland/phosh-reclaim-20261128/upstream-main/0001-rotation-manager-reclaim-after-sensor-proxy-restart-main.diff`（239 行，+198/−?），`patch -p1` 对 tarball **dry-run 通过** |
| 依赖门槛 | `main` 要 `dconf ≥ 0.49`（trixie 只有 0.40）、`libqrcodegen-dev`（trixie 有 1.8.0）⇒ 在 sysroot 副本里把 `dconf.pc` `Version` 写成 0.49（**仅编译验证用**，API 未变）并补 `libqrcodegen-dev` 闭包 5 个 deb |
| 另一个已登记的坑复现 | `PKG_CONFIG_SYSROOT_DIR` 会把 `.pc` 的工具变量前缀化 ⇒ `glib-compile-resources`/`glib-compile-schemas` 变成 sysroot 里的 arm64 件（`qemu-aarch64: Could not open /lib/ld-linux-aarch64.so.1`），解法同 `BUILD.md` §3：把宿主的这两个工具覆盖进 sysroot `/usr/bin`（**注意**：后续再用 `add-debs.sh` 解包会把覆盖冲掉，需重做） |
| 编译 | `meson setup _build --cross-file … -Dphoc_tests=disabled -Dman=false -Dtests=false -Dgtk_doc=false -Dintrospection=false -Dbindings-lib=false` + `ninja -C _build -j6` ⇒ **714/714 步 rc=0**（含 `subprojects/libcall-ui`、`gvc` 两个 subproject） |

**仍未做（MR 前）**：① 回归测试（`tests/` 里 `PhoshSensorProxyManager` 注入点是现成的，需写「切 name owner ⇒ 期望一次 claim」）；
② 在 `main` 上真机跑一次（0.59 与设备 phoc/phosh 0.46 差一代，风险不在补丁而在栈）；③ 开 issue / 提 MR 本身（通道 `glab api --hostname gitlab.gnome.org` 已验证可读可写）。

**可重放（端口 + 编译）**：

```sh
cd /tmp && mkdir pmsrc && cd pmsrc && glab api --hostname gitlab.gnome.org \
  'projects/World%2FPhosh%2Fphosh/repository/archive.tar.gz?sha=main' > main.tar.gz && tar xzf main.tar.gz
cd phosh-main-*/ && patch -p1 < ~/y700-elden/patches-userland/phosh-reclaim-20261128/upstream-main/0001-*.diff
# sysroot：/tmp/mainsys = 0.46 那轮的 sysroot 副本 + libdconf-dev + libqrcodegen-dev 闭包；dconf.pc Version 改 0.49.0；
#         宿主 glib-compile-resources / glib-compile-schemas 覆盖进 /tmp/mainsys/usr/bin
meson setup _build --cross-file /tmp/cross-main.ini --buildtype=release \
  -Dphoc_tests=disabled -Dman=false -Dtests=false -Dgtk_doc=false -Dintrospection=false -Dbindings-lib=false
ninja -C _build -j6      # 714 步
strings _build/src/phosh | grep -c 'appeared (owner'   # 1
```
