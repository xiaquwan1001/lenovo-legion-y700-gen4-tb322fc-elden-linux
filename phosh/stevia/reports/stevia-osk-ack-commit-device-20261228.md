# D · stevia state-only-commit OSK 补丁上机验证（3 s 事务超时 Δ0 / 6 个二次 configure ack+commit）— 2026-12-28

- 任务：`t-20261226-e5bb4c`（依赖 `t-20261228-0ac19b` 已 done：补丁+构建+单测在
  `phosh/stevia/patches/stevia-osk-ack-commit-20261228/` 与 `phosh/stevia/reports/stevia-osk-ack-commit-20261228.md`）。
- 被测件：`phosh/stevia/reports/artifacts/stevia-osk-ack-commit-20261228/bin/phosh-osk-stevia.ack-commit-0079e03`
  = rework-2626 `0079e03` + `0001-contrib-layersurface-Commit-after-ack-configure.patch`，
  sha256 `1c22a505…5a1bb`，2 313 456 B（meson test 14/14 Ok、0 warning，见该报告）。
- 设备：TB322FC/elden（`device-ctl who`：在线 Linux，active 槽 `_b`；kernel
  `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；boot_id `d7658960-3b5c-4985-b248-4c4c5b516419` 测前测后同）。
  在役 phoc 全程未换 = stock `0.59.0-1`（`0f2b6bd8…`）。
- 时间窗：2026-12-28 18:36:29–18:46:18 +08:00。
- 证据：`phosh/stevia/reports/artifacts/stevia-osk-ack-commit-device-20261228/`（`MANIFEST.txt` + `logs/` `data/`
  `screens/` `scripts/` `restore/`）；完整原始 trace/备份在 `device/out/t-20261226-e5bb4c/`（不入库）。
- 约束：设备互斥锁 `device-lock.sh` 每步自取（`lib-device-lock.sh` fd 9），收尾 `--status` = `free`；
  设备侧脚本全 POSIX sh、整文件 `put /tmp` 再 `sh`；写前备份+写后读回；未 git commit/push、未外发；
  未写分区/GPT/boot 槽/固件、未 fastboot/kexec/EDL、未在设备编译。
- **人工门：无**（全程无交互终端/密码；`device-ctl lock-state` = `state=no`）。

## §0 一页数字结论（先数字、后细节；状态词只用 已上机/未上机/已实证/未证实/未解）

| 项 | 状态 | 读数 |
|---|---|---|
| 补丁件部署 | 已上机 | put → 备份 → `install -m755` → 读回 sha `1c22a505…5a1bb`（2 313 456 B）；`ldd` 缺库 **0**；OSK 单元 `active`（pid 2724705），`/proc/<pid>/exe` sha = `1c22a505…`，`ps -eo comm \| grep -cx phosh-osk-stevi`=1，`failed=0` |
| 对照 E0（测前在役件 `13b74d18…`，11 转） | 已上机 | 11/11 `wlr-randr rc=0`；`Timeout (3000ms)` **+3**（18:39:07.480 / 18:39:18.038 / 18:39:32.117，落在 #0/#3 `normal→90`、#7 `normal→270`，Δ+3.01 s）；`assertion` **+3**；boot `to 9→12` |
| **补丁件 E1（11 转，无追踪）** | **已上机** | 11/11 `Modesetting`；`Timeout (3000ms)` **Δ0**；`assertion` **Δ0**；boot 计数 `to=12` 不变 |
| **补丁件 E3（11 转，`WAYLAND_DEBUG=client` 追踪，同一 11 转序列）** | **已上机** | `Timeout` **0**、`assertion` **0**、`critical` **0**；6 个逻辑尺寸变化转各 2 次 configure ⇒ **6/6 二次 configure 全 ack + state-only commit**（ack→commit 3–6 µs）；首 configure 同样 6/6 ack + state-only commit（总 12/12） |
| 补丁件 E2（7 转，追踪，D2 同序列） | 已上机 | 4 个逻辑尺寸变化转 ⇒ **4/4 二次 configure ack+state-only commit**；`Timeout` 0 |
| `G_MESSAGES_DEBUG=phosh-layer-surface` `Configured osk` 行 | **已实证** | 新件可见 **12 行 = 6 对**（`950x244→950x268`、`595x268→595x244` 等，每对两尺寸不同 = echo configure）；在役 `13b74d18…` 该行为 0（D2 §3.3 的「未证实」由本件关闭） |
| 错尺寸 buffer 副作用（静态看屏 + 日志 + trace） | **已实证（无持久/无可见副作用）** | state-only commit 不带 attach；全 trace attach 尺寸仅 `3800×1072(=950×268@4)`/`2380×1072(=595×268@4)`/`2380×976(=595×244@4)` 三种，均等于 set_size 目标；4 张 OSK 截图（normal/270/90/probe-on）键盘几何与测前/ D2 一致，无裁切/拉伸/错位；会话 `critical=0`、`core=0`、stevia journal assertion 计数不变（3404）、窗口内无 GTK/wlroots 告警（仅既有 `elden-hapticd` 噪声） |
| 回滚 + 收尾读回 | 已上机 | 恢复在役件 sha `13b74d18…`（992 640 B）；OSK `active` pid 2737178 `/proc/<pid>/exe` sha 同；drop-in 只剩 `override.conf`；我们开的 foot（2722025）已杀（既有 foot 2600 保留）；`Transform=270`；`/tmp/ack*` 空；`screen_teardown=PASS`（`dpms=Off`、`bl_power=4`、`fb_blank=4`）；boot_id 不变 |
| 瞬时「旧 buffer 被缩放」帧（27–130 ms 窗口） | **未证实** | state-only commit 不 attach，首 configure ack 后到 GTK 贴新 buffer 之间（trace 实测 27/46/60 ms）旧尺寸 buffer 仍在 surface 上；本轮只做静态截图，未录屏逐帧，是否出现一帧被缩放的旧 buffer 未证实（见 §6） |

**一句话**：在 stock phoc 0.59.0-1 下，同一 11 转 OSK 工况，测前在役件 `Timeout +3 / assertion +3`，
打 `layersurface.c` ack 后 state-only commit 补丁的件 `Timeout 0 / assertion 0`，6/6 二次 configure 全 ack+commit，
看屏与日志无持续错尺寸 buffer 副作用；收尾已回滚读回基线，计数增量 +3/+3 全部来自测前对照 E0。

## §1 设备基线（as-found，18:36:29）与备份

`logs/pre-state.txt`、`logs/pre2-awake.txt`：

| 项 | 读数 |
|---|---|
| `/usr/bin/phoc` | `0f2b6bd8…c882`（stock 0.59.0-1，1 775 992 B）；divert 0；`dpkg -V`（D2 同） |
| `/usr/bin/phosh-osk-stevia` | `13b74d18…c909`，992 640 B；`dpkg -V` = `??5??????`（既有遗留，非包原件）；divert 0；无 hold |
| 包原件 | `/usr/local/src/phosh-osk-stevia.orig-0.59.0` `23b83b5b…2e73`（659 552 B，未动） |
| 已有设备备份 | `/root/bak-stevia-pre-fixture-20261227`、`/root/bak-stevia-pre-r350-20261226`（均 `13b74d18…`） |
| 服务/进程 | `greetd=active`、`failed=0`、`phoc=1`、`phosh=1`、`stevia=1`、`foot=1`（pid 2600，既有）；OSK `active` pid 407607 `/proc/<pid>/exe`=`13b74d18…` |
| 窗口/朝向 | toplevels = `org.gnome.Console: xuqianhui1001@elden: ~`；`Transform=270`、`Scale=3.199219`（唤醒后读到）；drop-in 只有 `override.conf` |
| 屏态 | **as-found 屏已灭**（`dpms=Off`、`bl_power=4`，= 12-27 夹具收尾终态）。屏灭时输出 `Enabled: no`，phoc 不为未启用输出排 layer ⇒ 无法做旋转工况；本轮以 `org.gnome.ScreenSaver.SetActive(false)` 唤醒（`dpms=On`、`bl_power=0`）后测试，收尾由 `fixture-screen-teardown.sh` 熄回 PASS（§5） |
| 本 boot 计数（开工） | `to=9`、`asrt=0`、`crit=0`、`stelog_crit=0`、`stelog_asrt=3404`、`core=0`、`hc=0`、`rec=0`、`gres=0`（`to=9` 全在 11:04–18:16，早于本轮，见 `logs/boot-phoc-counters.txt`） |

**备份（写设备前）**：设备 `/root/bak-stevia-pre-osk-ack-20261228` = `13b74d18…`（992 640 B，`cp -a` 后 sha 读回）；
宿主副本 `backup/phosh-osk-stevia.pre-13b74d18`（`device-ctl get`，sha 读回同）。`logs/backup.txt`。

## §2 部署（`logs/deploy.txt`；极简重启入口 = OSK 用户单元）

1. `device-ctl put bin/phosh-osk-stevia.ack-commit-0079e03 /tmp/phosh-osk-stevia.ack-commit-0079e03 --mode 755`
   （put: sha `1c22a505…5a1bb`，2 313 456 B）。
2. 备份已存在（sha `13b74d18…`，保留不覆盖）；staged 校验 sha 一致、`ldd` 缺库 **0**。
3. `install -m755 /tmp/phosh-osk-stevia.ack-commit-0079e03 /usr/bin/phosh-osk-stevia`，读回 sha `1c22a505…`、2 313 456 B。
4. `runuser -u xuqianhui1001 -- … systemctl --user daemon-reload; systemctl --user restart mobi.phosh.OSK`：
   rc=0、`active`、pid **2724705**、`/proc/2724705/exe` sha `1c22a505…`、`proc_stevia=1`、`failed=0`。
   （按既有研究口径 r117/r350：stevia 换件只重启 OSK 用户单元，phoc pid 1536 与 greetd 会话不动 —— 变量唯一。）
5. `logs/post-deploy.txt`：`to=12`（= 9 + E0 的 3）、`asrt=3`、`crit=0`、`stelog_asrt=3404`。

## §3 试验与读数

所有序列 = `wlr-randr --output DSI-1 --transform <t>`，间隔 **3.5 s**，起点 `normal`（先置 normal 再跑）；
脚本 `scripts/ack-seq.sh`（旋转+落 `seq.log`+窗口 journal）、`scripts/run.sh`（宿主编排）。

### 3.1 E0 对照：测前在役件 `13b74d18…`（11 转，`data/e0-insvc/`）

序列 `90 270 normal 90 normal 180 normal 270 90 180 normal`：11/11 `rc=0`；窗口 journal
`phoc_timeouts=3`、`phoc_assertions=3`。3 条 Timeout 时间 18:39:07.480 / 18:39:18.038 / 18:39:32.117
（Δ+3.01 s，各自落在 rot0 `normal→90`、rot3 `normal→90`、rot7 `normal→270`）——与 D2 E1（stock phoc + 在役 stevia）
同形、同 3 个转换。boot 计数 `to 9→12`、`asrt 0→3`。

### 3.2 E1 补丁件 `1c22a505…`（11 转，无追踪，`data/e1-patched/`）

同一序列、同 3.5 s 间隔：11/11 `Modesetting`（`rc=0`）；窗口 journal `phoc_timeouts=0`、`phoc_assertions=0`；
`logs/post-e1.txt`：`to=12`、`asrt=3`（**均未再增**）、`crit=0`、`core=0`、`stelog_asrt=3404`。

### 3.3 E2/E3 补丁件 + `WAYLAND_DEBUG=client` 协议追踪（`data/e2-trace/`、`data/e3-trace11/`）

探针 = 临时用户 drop-in `zz-ack-probe.conf`（`Environment=WAYLAND_DEBUG=client G_MESSAGES_DEBUG=phosh-layer-surface`
+ `StandardError=append:/tmp/ack-stevia.log`）→ `restart mobi.phosh.OSK`（`logs/probe-on.txt`：`env_wayland_debug=1`、
`env_g_messages_debug=1`、pid 2729566）；测后 `probe-off` 删 drop-in（`logs/probe-off.txt`：`dropins=override.conf`、
`env_wayland_debug=0`、`env_pos_debug=1`）。

- 对象：`osk` 层表面 = `zwlr_layer_surface_v1#55` / `wl_surface#50`（由 `get_layer_surface(..., "osk")` 动态识别，`scripts/analyze_ack.py.txt`）。
- **E3（11 转，与 E1 同序列）**：6 个逻辑尺寸变化转（rot0 `normal→90`、rot2 `270→normal`、rot3 `normal→90`、
  rot4 `90→normal`、rot7 `normal→270`、rot9 `90→180`）各收到 2 次 configure：

  | 转 | 首 configure | 二次 configure | 二次 ack→commit | 结局 |
  |---|---|---|---|---|
  | #0 `normal→90` | 8345 `950×244` | 8351 `950×268` | +3 µs state-only | 过 |
  | #2 `270→normal` | 8359 `595×268` | 8365 `595×244` | +6 µs state-only | 过 |
  | #3 `normal→90` | 8372 `950×244` | 8378 `950×268` | +3 µs state-only | 过 |
  | #4 `90→normal` | 8385 `595×268` | 8391 `595×244` | +3 µs state-only | 过 |
  | #7 `normal→270` | 8400 `950×244` | 8406 `950×268` | +3 µs state-only | 过 |
  | #9 `90→180` | 8414 `595×268` | 8420 `595×244` | +3 µs state-only | 过 |

  `summary_secondary=6/6`，首 configure 也 6/6 ack+state_only_commit（`data/e3-trace11/attribution.txt`）。
  窗口 journal：`Timeout (3000ms)` 0、`assertion` 0、`critical` 0；`post-e3.txt`：`to=12`、`asrt=3`、`crit=0`、`core=0`。
- **E2（7 转，D2 同序列）**：`4/4` 二次 configure ack+state_only_commit，`Timeout` 0（`data/e2-trace/attribution.txt`）。
- 机制细节（E3 rot0，trace）：`configure(8345,950x244)` @16.111137 → `ack_configure(8345)` @16.111151 →
  **`wl_surface#50.commit()` @16.111155（无 attach，state-only）** → `set_size(0,268)`+`set_exclusive_zone(268)` →
  `create_buffer 3800×1072` → `attach` @16.138454 → `commit` @16.138563 → `configure(8351,950x268)` @16.145753 →
  `ack_configure(8351)` @16.145763 → **`commit()` @16.145766（无 attach）**。与补丁前 D2 的差别正是二次 ack 后多了
  这一次 state-only commit（D2 该处无 commit）。
- **`Configured osk` debug 行**（`data/e3-trace11/configured-osk.txt`）：12 行 = 6 对，
  每对两尺寸不同（如 `18:43:26.111 Configured osk (950x244)` → `18:43:26.145 Configured osk (950x268)`），
  与 trace 的 echo configure 一一对应；补丁件（rework-2626 基线）该 debug 域可见，在役 `13b74d18…` 不可见。

### 3.4 错尺寸 buffer 副作用检查（看屏 + 日志 + trace/读数）

1. **trace 读数**：全部 `attach` 的 buffer 尺寸只有 `3800×1072`（=`950×268` @scale4）、`2380×1072`（`595×268`）、
   `2380×976`（`595×244`），每个都等于 stevia `set_size` 的目标尺寸（新方向最终尺寸），无第三个方向的错尺寸 buffer；
   **state-only commit 一律不带 attach**（`wayland-trace-excerpt.txt` 可逐条核对）。
2. **截图**（`screens/`，均 OSK 可见、foot 聚焦）：`01-pre-foot-normal.png`（测前在役件，portrait）、
   `02-patched-normal-osk.png`（补丁件 portrait）、`03-patched-270-osk.png`（补丁件 270）、
   `04-patched-90-osk.png`（补丁件 90）、`05-probe-on-normal.png`（探针重启后 portrait）。
   4 张补丁件截图键盘行数/键宽/底边贴底/圆角与测前及 D2 `e1-foot-osk-open.png` 一致；**无裁切、无拉伸、无错位、
   无半屏**。270 与 90 之间切换后截图逐像素布局一致（OSK 满宽、5 行）。
3. **日志**：三窗口 journal 中无 GTK/wlroots/phoc 的 size/buffer 告警；`phoc` `critical=0`；stevia 进程
   `critical=0`、journal `assertion` 计数保持基线 3404（未增）；`/var/lib/coredump/core.*`=0；`systemctl --failed`=0。
   窗口内 error 级行仅既有噪声 `elden-hapticd`（`/usr/local/bin/elden-hapticd` 不存在，12-26 D2 已登记）。

## §4 回滚与收尾读回（`logs/rollback.txt`、`logs/restore.txt`、`logs/final-state.txt`）

| 项 | as-found | 收尾读回 | 判据 |
|---|---|---|---|
| `/usr/bin/phosh-osk-stevia` | `13b74d18…c909`，992 640 B | **`13b74d18…c909`**，992 640 B（由设备备份 `install -m755` 恢复） | 同 sha |
| OSK 单元 | `active` pid 407607 exe `13b74d18…` | `active` pid 2737178 `/proc/<pid>/exe`=`13b74d18…`；`proc_stevia=1` | 读回 |
| OSK drop-in | 只有 `override.conf` | **只有 `override.conf`**；`env_wayland_debug=0`、`env_pos_debug=1` | 相同 |
| `/usr/bin/phoc` | `0f2b6bd8…c882` | **`0f2b6bd8…c882`**（全程未换） | 相同 |
| 包原件 / divert / hold | `23b83b5b…`（659 552 B）/ 0 / `iio-sensor-proxy,libssc-bin,libssc2` | 同 / 0 / 同 | 相同 |
| `dpkg -V phosh-osk-stevia` | `??5??????` | `??5??????` | 与 as-found 一致（既有遗留） |
| foot | `1`（pid 2600） | `1`（pid 2600；本轮起的 2722025 已 kill） | 相同 |
| toplevels | `org.gnome.Console: …` | `org.gnome.Console: …` | 相同 |
| 朝向 | `Transform=270`（唤醒后） | 熄屏前 `Transform=270`；熄屏后输出 `Enabled: no`（=as-found 屏灭形态） | 回 as-found |
| 设备 `/tmp` | — | `tmp_ack=` 空、`tmp_fixture=` 空（`ack-*.sh`、`/tmp/ack-data`、`/tmp/ack-stevia.log`、staged 件、teardown 脚本已删） | 无残留 |
| 屏态终态 | `dpms=Off`、`bl_power=4` | `screen_teardown=PASS`、`drm_dpms=Off`、`bl_power=4`、`fb_blank=4` | `restore/screen-teardown.txt` |
| 服务/内核 | `greetd=active`、`failed=0`、`phoc=1`、`phosh=1`、`stevia=1` | 同；kernel、boot_id `d7658960-…` 不变 | 读回 |
| 计数器 | `to=9`、`asrt=0`、`crit=0`、`core=0`、`stelog_asrt=3404` | `to=12`、`asrt=3`、`crit=0`、`core=0`、`stelog_asrt=3404` | 增量 +3/+3 全部来自 E0 对照（§3.1，18:39）；补丁阶段 Δ0 |
| 设备锁 | `free` | `free`（`device-lock.sh --status`） | 无残留持锁 |

设备备份 `/root/bak-stevia-pre-osk-ack-20261228` 保留（回滚路径）；未删既有 `/root/bak-*`。

## §5 未上机 / 未证实 / 未解

| 项 | 状态 | 说明 |
|---|---|---|
| 11 转 OSK 工况 `Timeout Δ0`、6/6 二次 configure ack+commit | **已实证（已上机）** | E1/E3（§3.2/§3.3）；stock phoc 0.59.0-1 下与 E0 同 boot A/B |
| GTK3 因 ack 后 state-only commit 出现**持久/可见**错尺寸 buffer | **已实证无** | 截图 02–05 + trace attach 尺寸 + journal（§3.4） |
| 首 configure ack 后到 GTK 贴新 buffer 间旧尺寸 buffer 被缩放的一帧 | **未证实** | 实测窗口 27–60 ms（rot0 27 ms、rot2 46 ms、rot9 60 ms；E3 rot4 57 ms）；本轮未录屏逐帧，未验证该瞬时帧是否有可见缩放/闪动 |
| `G_MESSAGES_DEBUG=phosh-layer-surface` 无输出（D2 未证实项） | **已解（新件 12 行）** | 补丁件可见；在役 `13b74d18…` 仍 0 行（旧件遗留，未再查） |
| 长会话 / 真实手指输入下的观感与回归 | **未上机** | 本轮为 3.5 s 间隔旋转序列 + 静态截图；未做键入流/长按/多窗口/多显示器（本机单屏）与长时间压力 |
| 竖屏横屏以外的其它 OSK 形态（split/长按/动画）叠加本补丁 | **未上机** | 本轮 OSK 为常规布局；`stevia-350` 夹具相关项不在本单 |
| phosh 仓库同名 `layersurface.c` 同模式 | **未解** | 不在本单范围（只改 stevia） |
| 在役件 `13b74d18…` 非包原件 | **未解** | 既有遗留（`dpkg -V` mismatch、无 divert/hold）；本轮按原样恢复，未改包原件 |

## §6 边界与复跑口径

- 只写：设备 `/tmp/ack-*.sh`、`/tmp/ack-data/**`、`/tmp/ack-stevia.log`、`/tmp/ack-foot.log`、`/tmp/ack-foot-pids`、
  `/tmp/phosh-osk-stevia.ack-commit-0079e03`（已删）、`/root/bak-stevia-pre-osk-ack-20261228`、
  用户 unit drop-in `…/mobi.phosh.OSK.service.d/zz-ack-probe.conf`（已删）、一个 foot 窗口（已关）、
  `wlr-randr` 旋转（已回 270）；宿主 `device/out/t-20261226-e5bb4c/**`（不入库）、本报告、
  `phosh/stevia/reports/artifacts/stevia-osk-ack-commit-device-20261228/**`、`t136` 报告 §4 后续行。
- 未替换 phoc / gschema / `elden-session-user`；未改在役件以外的系统文件；未写分区/GPT/boot 槽/固件；
  未 fastboot/kexec/EDL；未在设备编译；未 git commit/push；未外发（无邮件/MR/issue/评论）。
- 复跑：`device/out/t-20261226-e5bb4c/scripts/run.sh <upload|snap|foot|seq|probe-on|probe-off|fetch|deploy|rollback|…>`；
  `probe/analyze_ack.py <data-dir>`（归档副本 `scripts/analyze_ack.py.txt`）；本轮全部命令日志在 `logs/run.log`。
