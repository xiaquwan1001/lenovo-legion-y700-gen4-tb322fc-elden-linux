# D2 · phoc !838「带 stevia OSK 旋转 3 s Timeout」归属定位（真机，2026-12-26）

> 独立上机批次 D2。对象 = 设备**在役**件（未替换任何二进制）：`/usr/bin/phoc = 0f2b6bd8…`（Debian `phoc 0.59.0-1`，干净基线，
> 不含 !838/0004）与 `/usr/bin/phosh-osk-stevia = 13b74d18…`（992 640 B，非包原件，见 §1.2）。
> 时间窗：2026-12-26 15:47:15–15:58（+08:00），boot_id `91517fe6-5c08-4653-9cf1-d60557d338dd`。
> 设备互斥锁全程 `device-lock.sh` 持有（fd 9），外命令全包 `timeout -k`；设备侧脚本全 POSIX sh、整文件 `put` 到 `/tmp` 再 `sh`。
> 证据：`phosh/phoc/phoc-838/reports/artifacts/phoc-3s-osk-ack-20261226/`（`MANIFEST.txt` + `data/` + `logs/` + `screens/`）；
> 工作副本/原件（含 72 649 B 的 WAYLAND_DEBUG 原始日志）在 `device/out/t136-phoc-3s-osk-ack-20261226/`。
> 未改仓库源码/补丁、未 git commit/push、未外发；未写分区/GPT/boot 槽/固件、未 fastboot/kexec/EDL；未在设备编译。
> **人工门：无**（本轮全程不需要交互终端/密码；`lock-state` 报 `state=no`，会话已解锁）。

## §0 一页数字结论（状态词只用 已上机/未上机/未证实/未解）

1. **归属（已上机，单变量闭环）：3 s 超时在 stevia（客户端）侧 —— 客户端 `ack_configure` 了第二个 configure 之后
   不再发 `wl_surface.commit`；phoc 的 3 s 计时等的是「带 ack 的 commit」，因此挂住。与 phoc !838 / 0002b 无关。**
   决定性观测（E2，7 转 / 4 次逻辑尺寸变化）：4/4 二分，判据 = **二次 configure 的尺寸是否等于客户端刚提交的 buffer 尺寸**。
2. **E1（stock phoc 0.59.0-1 对照，无任何 !838 补丁，已上机）**：同一 foot+OSK 工况、同 r126 的 11 转序列
   ⇒ `Timeout (3000ms)` **Δ+3**（15:52:09.356 / 19.926 / 34.059，落在 `normal→90`×2、`normal→270`×1）、
   `assertion` **Δ+3**（`phoc_layout_transaction_notify_layer_configured: assertion 'self->pending_layer_configures > 0' failed`）。
   **与 r126 的 0001 / 0001+0002b 构建件逐条同形（同 3 个转换、同断言）⇒ 该 3 s 超时不是 !838 引入的回归**（r126 §7 的
   「stock phoc 0.59 同现象」从推断升级为**已上机证实**）。
3. **E2（stevia 客户端协议跟踪：`WAYLAND_DEBUG=client`，已上机）**：`osk` layer surface = `zwlr_layer_surface_v1#53`
   （`wl_surface#49`）。**两次 configure 都被 stevia `ack_configure` 了**（r126 观察到「phoc 日志里 61 没 ack」的真身：
   phoc 的 ack 判据是 commit 后的 `current.configure_serial >= pending_serial`，不是 `ack_configure` 本身）。
   超时的 2 转（#0 `normal→90`、#3 `normal→270`）：`ack(194/217)` 之后**到下一转（3.5 s）无任何 `wl_surface.commit`**；
   通过的 2 转（#2 `270→normal`、#5 `90→180`）：`ack` 后 **+62 / +64 ms** 有一次普通 commit ⇒ 事务完成、无超时。
4. **触发机制（已上机观测 + 定量）**：转到横屏（`normal→90/270`，OSK 期望高 244→**268**）时，stevia 在 ack 首个
   configure（950×244）后立刻 `set_size(0,268)`+`set_exclusive_zone(268)` 并提交 **3800×1072（=950×268 @scale4）** buffer；
   phoc 随后的第二个 configure 就是 **950×268**（与已提交 buffer 同尺寸，回显）→ stevia/GTK3 无重绘需求 →
   **ack 了但不 commit** → phoc `pending_serial=194` 永不满 ⇒ 3.01 s 后 `Timeout`。转到竖屏（`270→normal`）时反方向
   （268→244）：上一次提交仍是 268 buffer，第二个 configure 595×244 触发真 resize → 新建 2380×976 buffer + commit ⇒ 过。
5. **未上机**：`G_MESSAGES_DEBUG=phosh-layer-surface` 的 `Configured …` 行（本轮日志 **0 条**，见 §3.3）；
   含 !838 的件（0001/0002b/0004 freeze）本轮未重测（沿用 r126 读数）；stevia 侧 state-only commit 的最小修复未上机。
6. **收尾恢复全读回**（§4）：phoc/stevia sha 与开工一致、无 divert/hold 变化、drop-in 已删、foot 窗口已关、
   `transform=270`、`/tmp/d2*` 无残留、`failed=0`、`phoc=1 phosh=1 stevia=1`、`dpkg -V phoc` rc=0。
   计数器增量如实记录：`to 0→6`、`asrt 0→5`（6 = E1 3 + E2 2 + 收尾旋转 1，见 §4.3）。

## §1 设备基线（as-found，15:47:15）

| 项 | 读数 | 证据 |
|---|---|---|
| 设备/槽 | 在线（Linux）；active 槽 `_b ✓ Linux`（dtbo_b 假件） | `logs/pre-state.txt`（device-ctl who） |
| 内核 | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，boot 0 起于 11:48 | 同上 |
| `/usr/bin/phoc` | `0f2b6bd8…c882`，1 775 992 B；`dpkg -V phoc` rc=0；divert 0；`apt-mark showhold`=`iio-sensor-proxy,libssc-bin,libssc2`；无 `/opt/elden-phoc-059`、无 `.dpkg-dist` | `logs/pre-state.txt`、`logs/final-verify.txt` |
| `/usr/local/sbin/elden-session-user` | `015fbb3b…abf9` | `logs/pre-state.txt` |
| gschema xml / compiled | `5bbd6e52…` / `7dbf4e55…` | 同上 |
| 会话 | `greetd=active`、`phoc=1 phosh=1 stevia=1 foot=1`（foot=1 是 `foot --server=3` 常驻）、`failed=0`、`toplevels=`（空）、`transform=270` | 同上 |
| 开工计数器 | `to=0`、`asrt=0`、`crit=0`、`core=0`、`hc=0`、`rec=0`、`gres=3` | 同上 |

### 1.2 在役 stevia 不是包原件（既有遗留，本轮未替换）

`/usr/bin/phosh-osk-stevia` sha `13b74d18…c909`、992 640 B、md5 `2697b288…`；`dpkg -V` 报 `??5??????`（包 md5sums 期望
`907f47ba…`）；无 divert、无 hold；包原件在设备 `/usr/local/src/phosh-osk-stevia.orig-0.59.0`（659 552 B，sha `23b83b5b…`）；
备份 `/root/bak-stevia-pre-r350-20261226`（同 `13b74d18…`）。该件与 `phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md`
§1/§5 登记的「测前在役件」一致（来源见下）。**本轮按在役件为基线、未替换**（边界：不引入新补丁）。

> **用户裁决（2026-12-26 收尾）**：该在役件是**平板上 agent 自己写的临时过渡件，不是成品**，仅过渡用 ⇒ 来源不再是未证实项；不要据此判包完整性缺陷。

## §2 最小单变量方案（两条，均只读探针 + 既有会话操作）

| 试验 | 变量 | 操作 | 判据 |
|---|---|---|---|
| **E1** 对照 | phoc = 设备 stock 0.59.0-1（无 !838） | 会话内起 foot 窗口使 OSK 显示（`screens/e1-foot-osk-open.png`）→ 同 r126 的 11 转序列（3.5 s 间隔）→ 取窗口 journal | `Timeout (3000ms)` Δ≥1 且落在 `normal→90/270` ⇒ 与 !838 无关 |
| **E2** 归属 | stevia 客户端协议事件 | 临时用户 unit drop-in：`Environment=WAYLAND_DEBUG=client G_MESSAGES_DEBUG=phosh-layer-surface` + `StandardError=append:/tmp/d2-stevia.log` → `systemctl --user restart mobi.phosh.OSK` → 7 转序列 → 取 trace + 窗口 journal → 摘除 drop-in | 每个 configure 是否 `ack_configure`；**最后一个 ack 之后 3 s 内有无 `wl_surface.commit`** |

命令（每步都在 `device-lock.sh` 内；宿主脚本 `device/out/t136-phoc-3s-osk-ack-20261226/run.sh`）：

```
# 上传 + 基线
run.sh upload ; run.sh snap pre-d2
# E1：起 foot（OSK 随之显示）→ 11 转
run.sh foot                       # setid foot --working-directory=/tmp（会话用户 1001）
# 先 wlr-randr --transform normal，再：
run.sh seq e1-stock 3.5 90 270 normal 90 normal 180 normal 270 90 180 normal
run.sh fetch e1-stock
# E2：打开 stevia 协议跟踪 → 7 转 → 取日志 → 摘除
run.sh probe-on                   # drop-in zz-d2-probe.conf；读回 env=1/1、osk_pid=382151
run.sh seq e2-stevia 3.5 90 270 normal 270 90 180 normal
run.sh fetch-stevia-log e2-stevia ; run.sh fetch e2-stevia
run.sh probe-off                  # 删 drop-in；读回 env_wayland_debug=0、env_pos_debug=1
python3 probe/analyze_d2.py data/e2-stevia > data/e2-stevia/attribution.txt
```

设备侧脚本（POSIX sh，`device/out/…/device-scripts/`）：`d2-state.sh`（状态快照）、`d2-seq.sh <tag> <gap> <tr…>`（旋转 +
窗口 journal 落 `/tmp/d2-data/<tag>/`）、`d2-foot-open.sh`、`d2-stevia-probe-on/off.sh`、`d2-restore.sh`。

## §3 读数

### 3.1 E1（stock phoc 0.59.0-1 + 在役 stevia 13b74d18，foot + OSK，11 转）

| # | 转换 | 起点(本地) | Timeout | Δ |
|---|---|---|---|---|
| 0 | normal→90 | 15:52:06.346 | **15:52:09.356** | +3.010 s |
| 1 | 90→270 | 09.874 | — | |
| 2 | 270→normal | 13.404 | —（断言 13.760） | |
| 3 | normal→90 | 16.919 | **19.926** | +3.007 s |
| 4 | 90→normal | 20.449 | —（断言 20.874） | |
| 5 | normal→180 | 24.005 | — | |
| 6 | 180→normal | 27.534 | — | |
| 7 | normal→270 | 31.052 | **34.059** | +3.007 s |
| 8 | 270→90 | 34.568 | — | |
| 9 | 90→180 | 38.101 | —（断言 38.553） | |
| 10 | 180→normal | 41.622 | — | |

11/11 `wlr-randr rc=0`、11 条 `Modesetting`；`Timeout Δ+3`、`assertion Δ+3`、`critical 0`。证据 `data/e1-stock/{seq.txt,journal.txt}`。

### 3.2 E2（stevia `WAYLAND_DEBUG=client`，7 转；`zwlr_layer_surface_v1#53` / `wl_surface#49`，namespace `osk` layer 2）

| # | 转换 | configure（serial, WxH） | ack | 提交的 buffer | 末 ack 后 commit | phoc |
|---|---|---|---|---|---|---|
| 0 | normal→90 | 189 **950×244** → 194 **950×268** | 189 ✓, 194 ✓ | 3800×1072(=950×268@4) | **无（窗口内 0）** | **Timeout 15:53:55.811**（+3.01 s） |
| 1 | 90→270 | 无（逻辑尺寸不变） | — | — | — | — |
| 2 | 270→normal | 201 **595×268** → 206 **595×244** | 201 ✓, 206 ✓ | 2380×1072 → 2380×976(=595×244@4) | **+0.062 s**（15:53:59.952851） | 完成；断言 15:54:00.292 |
| 3 | normal→270 | 212 **950×244** → 217 **950×268** | 212 ✓, 217 ✓ | 3800×1072 | **无（窗口内 0）** | **Timeout 15:54:06.381**（+3.01 s） |
| 4 | 270→90 | 无 | — | — | — | — |
| 5 | 90→180 | 224 **595×268** → 229 **595×244** | 224 ✓, 229 ✓ | 2380×1072 → 2380×976 | **+0.064 s**（15:54:10.531284） | 完成；断言 15:54:10.844 |
| 6 | 180→normal | 无 | — | — | — | — |

- 判据闭环：**4/4** 逻辑尺寸变化转二分 = 「二次 configure 尺寸 == 刚提交的 buffer 尺寸 ⇒ 无 commit ⇒ 超时」
  （950×268 vs 950×268 → 超时；595×244 vs 已提交 595×268 → resize+commit → 过）。`data/e2-stevia/attribution.txt`、
  `wayland-trace-excerpt.txt`（含 `set_size`/`set_exclusive_zone`/`create_buffer`/`attach`/`damage`/`commit` 全序列）。
- 机制细节（`normal→90` 时序）：`configure(189,950,244)` @52.812923 → `ack(189)` @52.812934 →
  `set_size(0,268)`+`set_exclusive_zone(268)` @52.813108 → `attach 3800×1072` @52.891918 → `commit` @52.891965 →
  `configure(194,950,268)` @52.899845 → `ack(194)` @52.899857 → `wl_buffer.release` + `frame.done` @52.900 → **之后无 commit**。
- **phoc 侧判据**（`/tmp/phoc-main-build/src/layer-surface.c:284-289`，!838 前 main 与 0.59 同构）：
  `if (self->pending_serial && current.configure_serial >= self->pending_serial)` 只在 **`wl_surface.commit` 处理里**判定；
  日志 `current pending serial: 55, new pending serial 61` 是 `phoc_layer_surface_send_configure`（`:747`）在**发 configure** 时打的，
  不是 ack 记录 —— 所以 r126「61 没 ack」的正确读法是「61 无带 ack 的 commit」。`layout-transaction.c:65-75` 3 s 后报 Timeout。

### 3.3 `G_MESSAGES_DEBUG=phosh-layer-surface` 与未做项

- 日志里 `Configured ` 行 **0 条**（`grep -c`，72 649 B 全量）⇒ 在役 stevia `13b74d18` 的该 debug 域不可见（是「无该 `g_debug` 行」还是
  「域不匹配」**未证实**）。离线调研 §3-2 的「两次 Configured 尺寸比对」因此改由 WAYLAND_DEBUG 的 `configure(serial,W,H)` 直接给出（更强）。
- 未重建 phoc（离线 §3-3 的 `geo.width/height` 打印）：不需要——configure 尺寸已由客户端 trace 直接读出。

### 3.4 与 r126 的对照（口径一致性）

| 工况 | 构建 | 序列 | `Timeout` | `assertion` | 证据 |
|---|---|---|---|---|---|
| r126 osk-A（纯 0001） | `9db96256…` | 11 转 | +3（normal→90 ×2、normal→270） | **+3** | r126 报告 §3.3 |
| r126 osk-B / -dbg（0001+0002b） | `bd29f397…` | 11 转 | +3 | **0**（generation 生效） | 同上 |
| **D2 E1（stock 0.59.0-1，无 !838）** | `0f2b6bd8…` | 同 11 转 | **+3** | **+3** | `data/e1-stock/` |
| **D2 E2（stevia 追踪）** | 同上 | 7 转 | +2（normal→90、normal→270） | +2 | `data/e2-stevia/` |

读法：3 s 超时在 stock 0.59.0-1 上逐条复现 ⇒ **根因不在 !838**（0001/0002b/0004 都不是成因）；`assertion` 是同一缺陷的下游
（超时后下一次 commit 撞 `pending_layer_configures > 0`），0002b 的 generation 能治它（r126 已上机）但治不了 3 s 超时本身。

## §4 恢复与读回校验（as-found ↔ 收尾，15:57:57）

| 项 | 开工 | 收尾读回 | 判据 |
|---|---|---|---|
| `/usr/bin/phoc` | `0f2b6bd8…c882` | **`0f2b6bd8…c882`**；`dpkg -V phoc` rc=0 | 同 sha（全程未替换） |
| `/usr/bin/phosh-osk-stevia` | `13b74d18…c909`，992 640 B | **`13b74d18…c909`**，992 640 B；`dpkg -V` `??5??????`（=as-found） | 同 sha（未替换） |
| divert / hold / `/opt/elden-phoc-059` | 0 / 0 / 不存在 | **0 / 0 / 不存在**；hold 集合 `iio-sensor-proxy,libssc-bin,libssc2` | 相同 |
| gschema xml / compiled | `5bbd6e52…` / `7dbf4e55…` | 同 | 相同（未动） |
| `elden-session-user` | `015fbb3b…abf9` | 同 | 相同（未动） |
| OSK drop-in | 只有 `override.conf` | **只有 `override.conf`**；`env_wayland_debug=0`、`env_pos_debug=1` | 临时 drop-in `zz-d2-probe.conf` 已删；`osk_pid=388870`（重启后新进程）、`osk_unit=active` |
| foot | `foot=1`（`--server=3`，pid 145691） | **`foot=1`**（仅 145691；本轮起的 378417 已 kill）；`toplevels=` 空 | 相同 |
| transform | `270` | **`270`** | 回 as-found |
| 服务/进程 | greetd=active、failed=0、phoc=1 phosh=1 stevia=1 | **同** | 读回 |
| 残留 | — | `/tmp/d2*` 不存在；用户 drop-in 目录只有 `override.conf` | 读回 |
| 计数器 | `to=0 asrt=0 crit=0 core=0 hc=0 rec=0 gres=3` | `to=6 asrt=5 crit=0 core=0 hc=0 rec=0 gres=3` | 见 §4.3 |

### 4.3 计数器增量的完整对账（journal 不可消，如实记录）

本 boot 6 条 `Timeout (3000ms)` 全部出自本轮（`logs/boot-phoc-timeouts.txt`）：
E1 3 条（15:52:09.356 / 19.926 / 34.059）+ E2 2 条（15:53:55.811 / 15:54:06.381）+ **收尾旋转 1 条（15:57:53.332）**。
第 6 条来自 `d2-restore.sh` 把 `normal` 转回 `270`（`Modesetting` 15:57:50.330 → +3.002 s Timeout）：当时 foot 窗口已关，
但 stevia 的 `osk` layer surface 仍 mapped（它用负 margin 滑出而非 unmap）⇒ 同样命中。`asrt=5` = E1 3 + E2 2（收尾那转没有后续旋转，不再触发断言）。
另注：窗口 journal 里有与本案无关的既有噪声 `elden-hapticd.service`（`/usr/local/bin/elden-hapticd` 不存在，restart counter 已到 2750+），非本轮引入、未处理。

## §5 未解 / 未证实 / 未上机

| 项 | 状态 | 说明 |
|---|---|---|
| 3 s 超时的归属 | **已解（已上机闭环）** | stevia（客户端）：ack 了 echo configure 但不 `wl_surface.commit`；phoc stock 0.59.0-1 逐条复现（E1） |
| stevia `13b74d18…` 的来源/内容 | **未证实** | 非包原件（md5 不符、无 divert/hold），12-25 02:42 遗留；本轮未替换、未反编译比对 |
| `G_MESSAGES_DEBUG=phosh-layer-surface` 无输出 | **未证实** | 在役件可能无该 `g_debug` 行，或域未启用；结论不依赖它 |
| stevia 为何在横屏要 268 / 竖屏 244（24 logical 差） | **未证实（推断）** | 观测到 `set_size(0,268)`↔`set_size(0,244)` 随方向切换；未定位到具体 widget（完成条/空格行） |
| state-only `wl_surface.commit` 最小修复 | **未上机** | 需改 stevia（`layersurface.c` configure handler 后补 commit）并重建；本轮边界为「不改码」，未做 |
| 0004 freeze 叠 0002b 在 OSK 工况的冻结形态 | **未上机** | 沿用 r126 §7 口径；本轮基座是 stock（事务期间黑盾），未测 freeze 形态 |
| phoc 侧 `geo.width/height` debug 打印 | **未上机（不需要）** | configure 尺寸已由客户端 trace 直接读出 |

## §6 边界与锁

- 只写：设备 `/tmp/d2-*.sh`、`/tmp/d2-data/**`、`/tmp/d2-stevia.log`、`/tmp/d2-foot.log`、用户 unit drop-in
  `…/mobi.phosh.OSK.service.d/zz-d2-probe.conf`（已删）、一个 foot 窗口（已关）、`wlr-randr` 旋转（已回 270）；
  宿主 `device/out/t136-phoc-3s-osk-ack-20261226/**`、本报告、`phosh/phoc/phoc-838/reports/artifacts/phoc-3s-osk-ack-20261226/**`。
- 未替换任何系统二进制（phoc / stevia / gschema / `elden-session-user` 全部未动），未写分区/GPT/boot 槽/固件、
  未 fastboot/kexec/EDL、未设备编译、未 git commit/push/外发、未读/未打印 token。
- 设备锁：每次访问都在 `device-lock.sh`（`lib-device-lock.sh` fd 9，`DEVICE_LOCK_HELD=1`）内；收尾 `device-lock.sh --status` = `free`。
- 复跑口径：`artifacts/…/scripts/` 是本轮全部宿主/设备侧脚本（`run.sh`、`d2-*.sh`、`analyze_d2.py.txt`（.gitignore
  不收 `*.py`，归档改名；原件在 `device/out/…/probe/analyze_d2.py`）），设备侧脚本一律
  `device-ctl put … /tmp/<name> --mode 755` 后 `sh /tmp/<name>`（POSIX sh）。
