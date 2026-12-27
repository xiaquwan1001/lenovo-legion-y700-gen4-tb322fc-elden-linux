# phoc !838 多输出 / 热插拔 夹具草案（主题夹具 DRAFT，2026-12-26）

> 性质：**host-only 草案**（只读调研后落盘的夹具设计）。本轮未碰设备（无 ssh/adb/fastboot/device-ctl）、
> 未改任何既有文件/脚本、未 git commit/push；本文件是唯一新增。
> 状态词口径：**已核实（源码/静态）/ 未核实 / 未上机 / 需设备窗口 / HIL 未执行**。
> 上游依据：`device/reports/fixture-test-platform-plan-20261226.md`（§2 表第 6 行、§4 P2-8）、
> `device/reports/human-device-batches-20261226.md` §6（批次 6，task `t-20261226-2a91df`）、
> `phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md`（r126，单输出已上机）、
> `…/t136-mr838-split-risk-20261226.md`（R1–R7、§2 未证实项、§3 C）。
> 被测件：chroot 现成 `/opt/elden/arm64-sid/build-phoc-838-0001-0002b-r126/build/src/phoc`（773408 B；
> chroot 内 sha `d99f7e8e…5f59`，patchelf rpath 后的上机件 sha `bd29f397…103d`，副本在
> `phosh/phoc/reports/artifacts/phoc-838-split-device-20261226/backup/phoc-838-0001-0002b`）+ 同树 `libwlroots-0.20.so`
> （`c2fecbd7…`，1516232 B）；纯 0001 对照件 `9db96256…c80`；
> stock 基线 `/usr/bin/phoc` = `0f2b6bd8…6ec882`（Debian phoc 0.59.0-1）。
> wlroots 源码依据 = `/opt/elden/arm64-sid/build-phoc-mr-20261128/subprojects/wlroots-0.20.x`（**0.20.2**，与 `subprojects/wlroots.wrap` 的 `revision=0.20.2` 一致）。

---

## §0 一页结论（先数字 / 关键决策）

1. **headless 多输出可做，但「动态」不可做**：`WLR_BACKENDS=headless` + `WLR_HEADLESS_OUTPUTS=N` 在
   `wlr_backend_autocreate()` 里**只读一次**环境变量（`backend/backend.c:124-128,227-231`），产出 N 个
   `HEADLESS-1..N`（固定 1280×720，`backend/headless/output.c:119-155`）。**没有任何协议能在运行时新增/移除
   headless 输出**；`wlr_headless_add_output()` 只在 `include/wlr/backend/headless.h:25` 暴露为进程内 C API。
2. **`wlr-randr --off/--on` ≠ 热插拔**（本草案最重要的边界澄清）：phoc 的 output-management 实现
   （rework 树 `src/output.c` `output_manager_apply_config`，约 2000–2040 行）对 `enabled=false` 只做
   `wlr_output_layout_remove()` + `wlr_output_commit_state(enabled=false)`，**不调用 `wlr_output_destroy()`**；
   `PhocOutput` 对象与 `wlr_output` 都留着，`--on` 只是重新入 layout 与提交 enabled。
   ⇒ 禁用/使能**走不到** R2（`g_return_if_fail (output)`）、R6（output 销毁时序）；只能证 layout/事务在
   「输出下线」下的行为。
3. **软件轨唯一能造「真 output 销毁」的路子 = nested Wayland 后端**：
   `WLR_BACKENDS=wayland` + `WLR_WL_OUTPUTS=N`（`backend/backend.c:193-196`）→ 子输出 `WL-N`
   （`backend/wayland/output.c:1121-1125`，xdg_toplevel title=`wlroots - WL-N`、app_id=`wlroots`，
   `…/output.c:389-392,406-408`）；父合成器发 `xdg_toplevel.close` 时 **`wlr_output_destroy(&output->wlr_output)`**
   （`backend/wayland/output.c:1089-1094`）→ 命中 phoc `phoc_output_handle_destroy`（`src/output.c:365-382`）与
   `PhocLayerSurface.handle_output_destroy`（`src/layer-surface.c:437-442`）→ **R2/R6 覆盖成立**。
4. **父合成器就用仓内已有的 phoc**：phoc 无条件广告 `zwlr_foreign_toplevel_management_v1`（`src/desktop.c:720`）
   ⇒ 一个 ~150 行的主机交叉编译 client（`wlr-ftl-close`）按 `app_id=wlroots`/title 找到子输出 toplevel 发 `close`
   即可，**不需要改 phoc、不需要 X11/sway 父**。
5. **「动态新增 output」软件轨不可达**（唯一入口是进程内 `wlr_wl_output_create()`，`include/wlr/backend/wayland.h`）。
   降级口径：新增面 = 「启动即多输出（N=2）」+「`--off → --on` 回 layout」；`new_output` 事件级的真新增标
   **未覆盖 / 需 HIL**。
6. **事务隔离（A 输出超时不拖 B）软件轨可测**：自造 layer-shell 客户端（`phoc-layer-stall`）绑到输出 A 并
   **扣住 ack**（0/800/3500ms/never 可调）→ 触发 A 的 per-output 事务 3 s 超时
   （`src/layout-transaction.c:22,70-71` `Timeout (3000ms) expired with N configures pending`），同时驱动 B 输出
   旋转，观测 B 的 `Layout transaction finished after N ms`（`src/layout-transaction.c:232`）与 B 的画面。
   **阴性对照** = 无 0001 的 main 构建（全局单事务 ⇒ B 被 A 拖到 ~3 s）。注意 `Timeout Δ=1` 在注入用例里是**预期值**。
7. **先要核实的 4 件事**（P0 probe，全部不碰 `/usr/bin/phoc`、不进 live 会话，**需设备窗口**）：
   (a) rework 件是 `-Dwlroots:renderers=gles2` 单渲染器（r126 §2）——headless/wayland 后端能否起来取决于
   gles2 surfaceless EGL；起不来 ⇒ 降级为同树重编 `-Dwlroots:renderers=gles2,pixman`（chroot 入口，1 轮）；
   (b) 设备 `grim`（1.4.0）是否支持 `-o/--output`（不支持 ⇒ 降级为整帧裁 bbox 或用 r126 的 screencopy 探针改逐输出）；
   (c) 无 0001 的 main 对照件是否现成（`/opt/elden/arm64-sid/build-phoc-src0591/build/src/phoc` 需先核 commit/源码，
   未核实；否则 chroot 用 main `01b6fde` 重编）；
   (d) 父 phoc（headless）能否容纳 2 个嵌套 toplevel 并给出可用尺寸（父 headless 默认 1280×720 单输出，
   `wlr-randr --output HEADLESS-1 --custom-mode` 可放大，见 §3-S5 前置）。
8. **HIL 轨未上机**：真 USB-C/DP 外接屏 + 可编程切换/继电器热插拔 **需设备窗口 + 硬件**，本草案只给用例、判据与
   证据格式，标注 **HIL 未执行**。
9. **否决方案（有据）**：DRM `vkms`（多虚拟输出 + configfs 热插拔）——仓内 8 份内核配置快照全部
   `# CONFIG_DRM_VKMS is not set`（`kernel/build/patches/config-*`），要走需重编内核 + 落 boot 槽，超出本批次写面，**不采**。
10. **两条路线互补**：软件轨（S1–S6）证「per-output 事务逻辑 + output 销毁/禁用路径 + 画面/日志/进程/恢复」；
    HIL 轨（H1–H2）证「真 DP/EDID 热插拔 + 真 GPU 多 CRTC 模式设置」。**不得用软件轨读数冒充真 DP 通路已验**。

---

## §1 已核实的 wlroots 0.20.2 / phoc 能力边界（每条带依据）

| # | 机制 | 结论 | 依据（文件:行） | 对 !838 的覆盖 |
|---|---|---|---|---|
| F1 | `WLR_BACKENDS=headless` + `WLR_HEADLESS_OUTPUTS=N` | 启动时建 N 个 `HEADLESS-N`（1280×720），默认 1；**运行期不可变** | `wlroots/backend/backend.c:124-128,227-231`；`backend/headless/output.c:119-155` | 静态多输出（R5）；**不覆盖** R2/R6 |
| F2 | headless 输出支持的 state | 仅 `ENABLED｜MODE｜BUFFER｜BACKEND_OPTIONAL` | `backend/headless/output.c:12-16` | `wlr-randr --custom-mode` 可改尺寸；无输出新增 |
| F3 | `wlr-randr --output X --off/--on` | log 侧：`output_manager_apply_config` 只做 layout remove + commit(enabled=false)，**无 destroy**；输出仍出现在 `wlr-randr` 列表 | phoc rework `src/output.c` ~2000-2040；`wlroots/types/wlr_output_management_v1.c:1016-1018` | 「输出下线/上线」可用；**不覆盖** R2/R6 |
| F4 | 禁用**全部**输出 | wlroots 侧无「至少留一个 enabled」护栏（phoc 侧也未加）→ 允许（有风险，见 S7，标 P2） | `types/wlr_output_management_v1.c` 无该检查；`types/wlr_output_layout.c:224-234` 空 layout 不崩 | 极端阴性对照（P2） |
| F5 | `wlr_wl_output_create()` | 公共 API 但**进程内**；无协议暴露 | `wlroots/include/wlr/backend/wayland.h` | 动态新增**不可达**（如实记） |
| F6 | `WLR_BACKENDS=wayland` + `WLR_WL_OUTPUTS=N` | 子输出 `WL-N`；xdg_toplevel title `wlroots - WL-N` / app_id `wlroots` | `backend/backend.c:193-196`；`backend/wayland/output.c:1121-1125,389-392,406-408` | 嵌套多输出（R5） |
| F7 | 父发 `xdg_toplevel.close` | **`wlr_output_destroy()`** → 真 output 销毁 | `backend/wayland/output.c:1089-1094` | **R2/R6 的唯一软件入口** |
| F8 | 父 = phoc（headless 实例） | 广告 `zwlr_foreign_toplevel_management_v1` + `ext_foreign_toplevel_list_v1` | phoc `src/desktop.c:720-722` | `wlr-ftl-close` 可发 close |
| F9 | `WLR_BACKENDS=x11` + `WLR_X11_OUTPUTS=N` | x11 后端只在 backend destroy 时销毁输出（无 per-window destroy 处理） | `backend/x11/backend.c:176-195`；`backend/x11/output.c:119` | 不比 wayland 后端强，**不作主路** |
| F10 | phoc 上游单测 | `tests/` 用 `WLR_BACKENDS=x11` 单输出，无 layout-transaction 用例；r126 构建 `-Dtests=false` | risk §0-6；r126 §2 | 不能靠单测弥补 |
| F11 | 输出状态持久化 | `$XDG_STATE_HOME/phoc/outputs.gvdb`（`wlr-randr` 改动会被写盘） | phoc `src/outputs-states.c:63` | 嵌套运行**必须隔离** `XDG_STATE_HOME`，否则污染 live 会话（uid 1001 的 `~/.local/state/phoc/outputs.gvdb`） |
| F12 | 运行期改 debug 域 | session bus 上 `mobi.phosh.Phoc.DebugControl` 的 `LogDomains`（rw）；无条件导出 | phoc `src/server.c:519-520`；`src/dbus/mobi.phosh.Phoc.DebugControl.xml` | 无需再改 `/usr/local/sbin/elden-session-user`（r126 那样）；嵌套用私有 `dbus-run-session` 避免名字冲突 |
| F13 | gschema 缺 key 即拒启动 | 缺 `hide-cursor-timeout` ⇒ `Settings schema … does not contain a key` 退出 | r126 §0-2 | 嵌套用 `GSETTINGS_BACKEND=memory` + `GSETTINGS_SCHEMA_DIR=<rework>/data`（编译 gschema；nav-343 先例） |
| F14 | 渲染器 | r126 件 `-Dwlroots:renderers=gles2`（**无 pixman**） | r126 §2 构建参数 | headless/wayland 起不起得来要 probe（P0-a） |
| F15 | phoc.ini 每输出键 | `[output:X]` 支持 `x` `y` `scale` `rotate` `mode` | phoc `src/settings.c:188-221`；`data/phoc-dev.ini` | 夹具可写隔离 `phoc.ini` 做两个输出的初始 transform/位置基线 |
| F16 | vkms | 仓内 8 份内核 config 全部 `# CONFIG_DRM_VKMS is not set` | `kernel/build/patches/config-*` | 否认，不采 |
| F17 | 设备现态 | 单 DSI-1，无外接屏；多输出/热插拔 **未上机** | r126 §0-8、§7；批次 6 §状态 | 软件轨必须走嵌套，不能走 live 会话 |

---

## §2 运行环境与隔离（不改 live 会话、不替换 `/usr/bin/phoc`）

**为什么用嵌套而不是 live 会话**：设备单 DSI-1 无外接屏（F17），live 会话搞不出第二个输出；而嵌套实例完全跑在
`/tmp` + 独立 `XDG_RUNTIME_DIR` / `XDG_STATE_HOME` / `HOME` / 私有 session bus 下，**不重启 greetd、不动
`/usr/bin/phoc`、不动 gschema**（因此整套软件轨 **不需要** `phoc-059-rebase-install.sh --install`，也不需要改
`elden-session-user`；这条相对 r126 是明显更轻的写面）。

### 2.1 设备侧目录与环境变量（nested）

```sh
BASE=/tmp/phoc-838-mo              # 夹具工作根（收尾删）
RUN=$BASE/run                      # 本次运行
mkdir -p "$RUN/xdg" "$RUN/state" "$RUN/schemas"
chmod 700 "$RUN/xdg"
export XDG_RUNTIME_DIR="$RUN/xdg"
export XDG_STATE_HOME="$RUN/state"          # F11 隔离 outputs.gvdb
export HOME="$RUN/home"; mkdir -p "$HOME"  # 隔离 glib 缓存/配置
export GSETTINGS_BACKEND=memory            # 不写 dconf
export GSETTINGS_SCHEMA_DIR="$RUN/schemas" # 放 rework 树 data/ 编译出的 gschemas.compiled（F13）
export WLR_RENDERER=pixman                 # 仅在 P0-a 判别时可试；gles2-only 件须去掉（F14）
env -u DISPLAY -u WAYLAND_DISPLAY dbus-run-session -- sh -c '…'   # 私有 bus，防 DebugControl 名字冲突（F12）
```

- 被测件：`device-ctl put` 两份到设备 `/tmp/phoc-838-mo/{phoc,libwlroots-0.20.so}`（rpath `$ORIGIN:/opt/elden-phoc-059`
  含 `$ORIGIN`，同目录放 `.so` 即可加载；**不装** `/opt/elden-phoc-059`）。
- 设备侧脚本全部 **POSIX sh**，整文件 put 到 `/tmp/` 再 `sh`；进程判据 `ps -eo comm | grep -cx`（不用 `pgrep -x`）。
- 每次设备访问在 `device/scripts/device-lock.sh` 内；外命令用 `timeout -k` 包住。

### 2.2 父合成器/子合成器两套拓扑

- **拓扑 A（headless 静态多输出，S1–S4）**：一个 phoc 实例，`WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=2`，
  `--socket mo-1`，`-C $RUN/phoc.ini`（`[output:HEADLESS-1/2]` 初始 transform/位置）。
- **拓扑 B（nested wayland，S5–S6）**：
  1. 父：phoc 实例 P，`WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1`（如 `--custom-mode 1904x1520`，把画布放大到够放
     两个子窗口），`--socket mo-parent`；P 广告 foreign-toplevel（F8）。
  2. 子：phoc 实例 C，`WAYLAND_DISPLAY=mo-parent WLR_BACKENDS=wayland WLR_WL_OUTPUTS=2 --socket mo-1`；
     C 的输出 = `WL-1`/`WL-2`，在 P 里是两个 toplevel（title `wlroots - WL-N`、app_id `wlroots`）。
  3. 观测/驱动：`wlr-randr`/`grim` 指向 C（`WAYLAND_DISPLAY=mo-1`）；`wlr-ftl-close` 指向 P（`WAYLAND_DISPLAY=mo-parent`）。

### 2.3 对照件（阴性对照/回归基线）

| 件 | 路径 | 用途 | 状态 |
|---|---|---|---|
| 0001+0002b | `/opt/elden/arm64-sid/build-phoc-838-0001-0002b-r126/build/src/phoc`（`bd29f397…`） | 主被测件 | **已核实存在** |
| 纯 0001 | `…-0001-r126/build/src/phoc`（`9db96256…`） | R3/generation 对照（S3b 期望 assertion>0） | **已核实存在** |
| 无 0001 的 main | 候选 `/opt/elden/arm64-sid/build-phoc-src0591/build/src/phoc`（7443112 B，debug 大件） | S3 的「A 拖 B」阴性对照（全局单事务） | **未核实**（其 commit/源码归属未查）；否则 chroot `main 01b6fde` 重编 |
| stock 0.59.0-1 | artifacts 里 `backup/stock-phoc-0f2b6bd8` | 单输出基线对照 | 仅 live 会话（r126 已测） |

---

## §3 软件轨用例（S1–S7，全部 **需设备窗口**）

通用断言集（每个用例结束必采，落 `summary.json`；判据列写在每个用例里）：
- **日志**：嵌套实例自身 stderr/日志（`$RUN/<role>.log`，同 `journalctl _COMM=phoc` 的 grep 口径）grep -E
  `critical|CRITICAL|assertion|g_return_if_fail|Timeout \(|UAF|use-after-free|corrupted`；
  **同时**采 live 会话 `journalctl -b _COMM=phoc --since <boot_begin>` 做 **Δ 计数**（live 应 Δ0，证嵌套不扰 live）。
- **进程**：`ps -eo comm | grep -cx phoc`（嵌套+live 的总数按预期，记录每个 pid 与角色）、`grep -cx phosh`（=1，live）。
- **dmesg**：`dmesg | grep -cE 'hangcheck|recover_worker|GPU reset'`（Δ0）。
- **core**：`ls /var/lib/coredump/core.phoc.* 2>/dev/null | wc -l`（Δ0）。
- **输出面**：`wlr-randr` 全量（每次动作前后各一份）；截图 `grim -o <输出> <png>`（`-o` 支持性见 P0-c）+ 整帧。
- **恢复读回**：§0 基线集合（`wlr-randr` 列表/transform/位置、输出 state 文件 sha、phoc/phosh pid、dmesg 计数、
  live journal Δ、`/usr/bin/phoc` sha `0f2b6bd8…` 未变、无 `/opt/elden-phoc-059`、无新增 divert/hold、`/tmp/phoc-838-mo` 已删）。

### S1 多输出静态基线（拓扑 A，headless N=2）  — **需设备窗口**

- **做法**：`WLR_HEADLESS_OUTPUTS=2` 起实例；等 `wlr-randr` 出 2 个输出；采基线。
- **阳性判据**：`wlr-randr` 列出 `HEADLESS-1`,`HEADLESS-2` 各 1 条 `Modesetting`（`phoc.log` 里各自出现）；
  两输出 `Enabled: current`；日志无 critical/assertion/Timeout；phoc pid 稳定 1 个（嵌套）；
  `phoc.log` 出现 2 次 output 创建路径且**无** `g_return_if_fail`。
- **阴性对照**：同件 `WLR_HEADLESS_OUTPUTS=1`（单输出基线，等价 r126 单输出路径，Timeout Δ0）；
  「不热插拔/不动作」对照（S1 全程无非预期变化）。
- **恢复读回**：kill 实例（TERM，`timeout -k` 兜底），`wlr-randr` 不再可达；live 会话 `wlr-randr` 仍 DSI-1 单条、
  `Transform` 原值；`$XDG_STATE_HOME` 文件在 `$RUN` 下（live `~/.local/state/phoc/outputs.gvdb` sha 不变，F11）。

### S2 逐输出 transform / 位置 / 逐输出截图（拓扑 A）  — **需设备窗口**

- **做法**：`wlr-randr --output HEADLESS-1 --transform 90 --pos 0,0`；
  `wlr-randr --output HEADLESS-2 --transform 270 --pos <w>,0`（两者独立）；每步 `grim -o HEADLESS-1|2` + 整帧。
- **阳性判据**：`wlr-randr` 读回逐输出 `Transform: 90 / 270`、`Position: …` 各自生效（互不影响）；
  逐输出 PNG 存在且尺寸与该输出逻辑/像素尺寸一致、非全黑（像素均值/非零像素比例阈值由断言脚本给，同 r122 亮壁纸
  口径的 `mean` 判据可复用）；每步日志无 critical/assertion；**每输出独立事务**：debug 域
  （F12 的 `LogDomains=phoc-layout-transaction`）下每次 `--transform` 只出现 1 次
  `Starting new layout transaction` + 1 次 `Layout transaction finished…`。
- **阴性对照**：单输出基线（S1 单输出）同序列（无跨输出断言）；「不动作」对照：只读 `wlr-randr` 不改，PNG 与基线同 sha。
- **恢复读回**：两输出回 `transform normal`/原位；`$RUN/state` 下 `outputs.gvdb` 与基线比对；live 无 Δ。

### S3 A 输出事务超时不拖 B（事务隔离，核心用例）  — **需设备窗口**

前置探针：`phoc-layer-stall`（layer-shell 客户端；参数 `--output NAME --ack-delay MS|never`，可选 `--color RRGGBB`
画实色便于像素断言）。

- **做法**：
  1. 拓扑 A（2 输出）起实例；跑 `phoc-layer-stall --output HEADLESS-1 --ack-delay never`（绑 A，收到 configure 不 ack）。
  2. `wlr-randr --output HEADLESS-1 --transform 90` → A 的 arrange 会给该 surface 发 configure → A 事务挂起。
  3. 紧接 `wlr-randr --output HEADLESS-2 --transform 90` → B 自己的事务。
  4. 采时间线：`phoc.log` 时间戳（`Layout transaction finished after N ms` / `Timeout (3000ms) expired`）+
     期间 `grim -o HEADLESS-2`（B 应正常画面，A 侧为 shield/黑）多个采样点。
- **阳性判据（!838 收益）**：B 的事务在 **<500 ms** 内 `finished`（复现 r126 §3.1 干净档同量级 0.35–0.55 s）；
  A 恰在 ~3 s 出 **1 条** `Timeout (3000ms) expired with 1 configures pending`（**注入用例里 Timeout Δ=1 是预期**）；
  `critical`/`assertion`/`g_return_if_fail` = 0；B 输出截图逐点非黑；B 的 `wlr-randr` 读回 transform 生效。
- **阴性对照**：(i) **无 0001 的 main 件**同样场景 → B 的 `finished` 应被拖到 ~3 s（预期 FAIL 即证 0001 有效，需先核实对照件，见 §2.3）；
  (ii) 单输出基线：只有 A 一输出时无人可拖，Timeout Δ=1 同量级；
  (iii) 不注入（`--ack-delay 0`，立即 ack）→ 两输出均 **Timeout Δ=0**，B 事务同样 <500 ms。
- **恢复读回**：kill stall 客户端；两输出回 normal；日志计数落盘；live Δ0。

### S3b 迟到 ack / generation（R3 + 0002b 收益，拓扑 A）  — **需设备窗口**

- **做法**：`phoc-layer-stall --output HEADLESS-1 --ack-delay 3500`（超时 3 s 后才 ack）→ A 旋转；随后再旋转 A 一次。
- **阳性判据（0001+0002b）**：1 条 `Timeout (3000ms)`；`assertion` = 0（generation 生效）；无 critical；phoc 存活。
- **阴性对照（纯 0001）**：同场景**预期**出现
  `phoc_layout_transaction_notify_layer_configured: assertion 'self->pending_layer_configures > 0' failed`
  （= r126 §0-4 OSK 工况已上机复现的 R3；此处换成确定性注入，不再依赖 stevia OSK）。
  「立即 ack」对照：`assertion` Δ0。
- **恢复读回**：同 S3；额外记 `assertion` 计数增量到 `summary.json` 并标注属**预期**。

### S4 输出禁用 / 使能（`--off`/`--on`，拓扑 A）  — **需设备窗口**

- **做法**：`wlr-randr --output HEADLESS-2 --off` → 采日志/截图/`wlr-randr` → `--on` → 再采；中间穿插对 HEADLESS-1 的旋转。
- **阳性判据**：`--off` 后 `wlr-randr` 里 HEADLESS-2 仍在列表但 `Enabled: current` 变 `disabled`（F3：**不是销毁**）；
  剩余输出成为唯一启用输出并正常出图（`grim -o HEADLESS-1` 非黑）；`--off/--on` 期间无 critical/assertion/Timeout；
  日志**不出现** output destroy 路径（即证明该手势不进 R2/R6，记入覆盖矩阵）；`--on` 后输出回列表且能旋转。
- **阴性对照**：不 `--off`（照常两输出旋转，S2 基线）；单输出 `--off` 唯一输出 = S7（另列，标 P2）。
- **恢复读回**：两输出 `Enabled: current`、transform normal；`outputs.gvdb` 回基线或已隔离在 `$RUN`。

### S5 真 output 销毁（R2/R6，拓扑 B，nested wayland close）  — **需设备窗口**

- **做法**：
  1. 起父 P（headless 1 输出，`--custom-mode` 放大到 ≥ 两个子窗口）；起子 C（wayland 后端，`WLR_WL_OUTPUTS=2`）；
     `wlr-randr`（对 C）见 `WL-1`,`WL-2`；父侧 `wlrctl toplevel list`（或 `device-ctl windows`）见 2 个
     `wlroots - WL-N`。
  2. 在 `WL-2` 上挂 `phoc-layer-stall --output WL-2 --ack-delay 0`（有 layer surface 绑该输出，压
     `handle_output_destroy` 与 `get_output()==NULL` 分支）。
  3. 用 `wlr-ftl-close --app-id wlroots --title 'wlroots - WL-2'` 让父发送 `xdg_toplevel.close` → C 的 `WL-2`
     被 `wlr_output_destroy`（F7）。
  4. 采：C 日志（grep `critical|assertion|g_return_if_fail|UAF`、`phoc-log` domain）、C 存活（`ps -eo comm|grep -cx phoc`）、
     `wlr-randr`（对 C）应只剩 `WL-1`、`grim -o WL-1` 非黑、`wlr-randr --output WL-1 --transform 90` 仍生效。
  5. 再关最后一个子窗口（`WL-1`）→ C 剩 0 输出；记录是否 critical/崩溃（**不预设期望**，只采事实）。
- **阳性判据**：步骤 3 后 C 日志 **0 条** `assertion 'output' failed` / `g_return_if_fail` / critical / UAF；
  `WL-2` 从 C 的输出列表消失；`WL-1` 画面正常且可旋转；C 进程 pid 不变（未重启）；同场景**对照件（无 0002b 的纯 0001）**
  用于看 `g_return_if_fail (output)`（`src/layer-surface.c:769-770`）是否被触发（R2 可达性 = **本轮要判的未证实项**）。
- **阴性对照**：S4（`--off`，不销毁，应无销毁路径日志）；不关窗口（只跑 2 输出旋转 → 无销毁日志）；
  1 输出起步（N=1）关唯一窗口（= 0 输出路径，S7 同族）。
- **恢复读回**：kill stall/子/父；`$RUN` 清空 state；live 会话零影响（`phoc=1 phosh=1`、`wlr-randr` 仍 DSI-1、journal Δ0）。

### S6 输出销毁瞬间的 arrange/configure 竞态（R2 的 `g_return_if_fail(output)` 定向压测，拓扑 B）  — **需设备窗口/P1**

- **做法**：在 S5 的 close 前后交错触发 `WL-2` 的尺寸变化（父侧调 toplevel 尺寸或对 C 发 `--transform 90`），
  反复 N=5 轮（每轮重建子实例），统计 C 日志的 `assertion 'output' failed` 触发率。
- **阳性判据**：N 轮全部 0 条 assertion/critical/UAF，C 存活；若触发 → **记 R2 复现**（停手阈值，见 §6）。
- **阴性对照**：同场景 **0002b 件 vs 纯 0001 件** 对照（预期 0002b 不劣于 0001）；不 close（S2）0 条。
- **恢复读回**：同 S5；统计落 `summary.json`（含每轮 `wlr-randr`/pid/日志计数）。

### S7 （P2，可选，风险中）全部输出禁用 / 0 输出（拓扑 A）  — **需设备窗口/P2**

- **做法**：`wlr-randr --output HEADLESS-1 --off` 后再 `--off` 另一个（F4：wlroots 无护栏）。
- **只采事实**：0 输出下 phoc 是否存活、是否 critical/assertion、`--on` 能否恢复。
- **判据**：**不把此例结果算作 !838 回归**（0 输出不是正常会话态）；仅登记为边界观察，若崩/断言 → 单列「未解/待上游」。
- **恢复读回**：恢复输出或 kill 实例；live 零影响。

---

## §4 HIL 轨（真外接屏 + 继电器/可编程切换）—— **未上机 / HIL 未执行 / 需设备窗口 + 外接屏硬件**

> 与 `human-device-batches-20261226.md` §6 同源，但把「人工看屏」换成 agent 可机判的观察面；**本轨本次不执行**，
> 任何结论不得写成「已上机」。

### H1 双输出 + 逐输出旋转（人工只在接入/拔除时接线，不看屏）  — **HIL / 需设备窗口**

- 前置：真 USB-C/DP 外接屏接入 TB322FC（必要时带供电/转接）；`device-ctl who` 现态确认。
- 被测件部署：**live 会话**才需要 `phoc-059-rebase-install.sh --install`（+ main gschema `hide-cursor-timeout` +
  `glib-compile-schemas`）——沿用 r126 §2 流程与备份/还原口径（stock `0f2b6bd8…`、gschema 两件 sha `5bbd6e52…`/`7dbf4e55…`、
  `elden-session-user` `015fbb3b…`）。
- 阳性判据：`wlr-randr` 见 `DSI-1` + 外接输出（如 `DP-1`）≥2 条且均 `Enabled: current`；
  `wlr-randr --output DSI-1 --transform 90` 与 `--output DP-1 --transform 270` 逐条读回生效；
  `grim -o DSI-1` / `grim -o DP-1` 两张 PNG 均非黑且分辨率/transform 与该输出一致；
  `journalctl -b _COMM=phoc` 无 `critical`/`assertion`/`g_return_if_fail`/`Timeout (`/UAF；
  `ps -eo comm|grep -cx phoc`=1、`phosh`=1；`dmesg` 无 `hangcheck detected gpu lockup`/`GPU reset`；无 core。
- 阴性对照：拔掉外接屏（单 DSI-1 基线，同 S2 单输出读数）；不旋转/不插拔时段日志 Δ0。
- 恢复读回：拔外接屏回单屏；`--transform` 回 `270`（as-found，r126 §5）；stock phoc sha、divert/hold、gschema、
  gsettings、greetd active、phoc/phosh=1、failed=0 全量读回。

### H2 可编程热插拔（继电器/切换器）  — **HIL / 需设备窗口 + 夹具硬件（硬件未定）**

- 硬件选项（**未选型，待定**）：(a) 带 HPD 控制的 DP 切换器/矩阵；(b) USB-C DP Alt-Mode 数据+视频切换器由继电器
  控制；(c) 只控外接屏供电（若屏不上报 HPD 则等效于无插拔，**不可用**）。
  记录每轮「切换器状态→是否真枚举/去枚举输出」的读数，作为夹具有效性判据。
- 做法：脚本化 ≥3 轮 接→旋转（两输出）→拔→等 5 s→插→等 5 s（每轮动作带时间戳），每阶段采 `wlr-randr`/`grim`/
  `journalctl -b _COMM=phoc`/`dmesg`/pid/core。
- 阳性判据：每轮接后 `wlr-randr` ≥2 输出、拔后回 1 输出；`_COMM=phoc` 全程 0 critical/assertion/Timeout/UAF；
  phoc/phosh pid 全程不变（1/1）；dmesg 无 hangcheck/reset；无 core；主屏 `grim -o DSI-1` 始终非黑（无冻结/黑屏残留）。
- 阴性对照：不插拔（3 轮只采样本，日志 Δ0）；单输出基线；「切换器不控 HPD」的伪插拔轮（应判夹具无效，不计入阳性）。
- 恢复读回：同 H1（去外接屏 + 全量基线读回）。

**标签纪律**：S1–S7 的结论一律写「软件夹具（L2，nested/headless）已上机」；H1–H2 一律写「HIL 未执行」。
真 DP/EDID/真 CRTC 通路**只有 H1/H2** 能判（F17）。

---

## §5 P0 probe 命令与降级路径（**全部需设备窗口**；先跑这一节再启用 P1）

| # | probe（设备侧，`/tmp/phoc-838-mo`，nested，不碰 live） | 期望 | 失败时的降级路径 |
|---|---|---|---|
| P0-a | `WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 ./phoc -v --socket probe-1`（`timeout -k 5 15`），看 `$RUN/phoc.log` | 进程存活 10 s、`wlr-randr` 可连、无 `Failed to create renderer`/EGL 报错 | gles2 surfaceless 不可用（F14）⇒ **同树 chroot 重编** `-Dwlroots:renderers=gles2,pixman`（`elden-chroot-build <rework 树> --name phoc-838-mo-pixman -- -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false -Dwlroots:renderers=gles2,pixman -Dtests=false -Dxwayland=disabled`），或 `WLR_RENDERER=pixman` 试跑；仍失败 ⇒ 软件轨 BLOCKED 上报 |
| P0-b | `WLR_HEADLESS_OUTPUTS=2` 同起；`setpriv --reuid=1001 … env XDG_RUNTIME_DIR=… WAYLAND_DISPLAY=probe-1 wlr-randr` | 列出 `HEADLESS-1`,`HEADLESS-2` | 仅 1 条 ⇒ 查 `parse_outputs_env` 是否被 phoc 其他 env 覆盖（`WLR_BACKENDS` 写法）；不可解 ⇒ 退拓扑 B（wayland 后端 `WLR_WL_OUTPUTS=2`）做 S1/S2 |
| P0-c | `grim --help \| grep -E '^\s*-o'`；`grim -o HEADLESS-2 /tmp/x.png`；`python3` 读图统计非黑 | `-o` 存在且裁出单输出图 | 无 `-o` 或报错 ⇒ 降级 ①：整帧 `grim` + 按 `wlr-randr` 的 position/size 裁 bbox（复用 `device-ctl assert-color` 的整帧本地裁口径）；②：复用 r126 的 `wlr-cap-timeline` screencopy 探针改逐输出（主机交叉编译） |
| P0-d | 拓扑 B：起父 P（headless）+ 子 C（wayland, `WLR_WL_OUTPUTS=2`）；`wlrctl toplevel list`（对 P） | 见 2 个 `wlroots - WL-N` 且 C 的 `wlr-randr` 列 `WL-1/2` | 只 1 个/尺寸 0 ⇒ 父先 `wlr-randr --output HEADLESS-1 --custom-mode 1904x1520` 再起 C；仍不行 ⇒ 降级：`WLR_WL_OUTPUTS=1` 起步 + 只做 S5（销毁单输出到 0 输出），并把「双输出并发」标未覆盖 |
| P0-e | `wlr-ftl-close` 交叉编译（`aarch64-linux-gnu-gcc --sysroot=/opt/elden/arm64-sid`，用 phoc `protocols/wlr-foreign-toplevel-management-unstable-v1.xml`）→ 对上一步 one toplevel 发 close | 父侧 toplevel 消失、C 的 `wlr-randr` 少一条、C 存活 | 编译/协议版本问题 ⇒ 先用 `wlrctl`+脚本确认协议可用性；实在不行退「杀父 P」（会销毁整后端，只作 R6 边缘证据，标降级） |
| P0-f | `gdbus call --session --dest mobi.phosh.Phoc.DebugControl --object-path /mobi/phosh/Phoc/DebugControl --method org.freedesktop.DBus.Properties.Set … LogDomains "['phoc-layer-surface','phoc-layout-transaction']"` | 返回成功、日志出现 debug 行（F12） | 属性不可写/名字未导出 ⇒ 退 r126 §2-7 的 `G_MESSAGES_DEBUG` 注入（**要改 `/usr/local/sbin/elden-session-user`，写面变重，必须备份+还原 sha `015fbb3b…`**）|
| P0-g | `phoc-layer-stall` 交叉编译（`protocols/wlr-layer-shell-unstable-v1.xml` + wayland-client）→ 在 `HEADLESS-2` 上建 layer surface，`--ack-delay 0` | 能建面、能收到 configure，不崩 | 缺 `gtk4-layer-shell` 不需要；若 wayland-client headers 缺 ⇒ 用 sysroot 内的（`/opt/elden/arm64-sid/usr/include`）；仍不行 ⇒ S3 降级为「`--off` 输出后另一输出旋转」的弱隔离证据（**不足以证 A 事务不拖 B**，如实标）|
| P0-h | 判 `build-phoc-src0591` 归属：`strings` / 找源码树 / 比对 `phoc_output_get_layout_transaction` 符号 | 现成 main 对照件 | 不能确认 ⇒ chroot 用 main `01b6fde` 重编一个对照件（1 轮）；无对照件则 S3 的阴性对照写「未执行」 |

---

## §6 任务拆分 P0 / P1 / P2（含落点 / 验收命令 / 证据）

### 落点（新增脚本一律带 `$(dirname "$0")`/仓根派生与环境变量，不写死家目录/序列号）

| 路径（新） | 内容 |
|---|---|
| `phosh/phoc/scripts/probes/wlr-ftl-close.c` + `build-probes.sh` | 父端 foreign-toplevel `close` client（`--app-id/--title`，超时）；主机交叉编译封装（不在设备编译） |
| `phosh/phoc/scripts/probes/phoc-layer-stall.c` | layer-shell 客户端：`--output`、`--ack-delay MS\|never`、`--color`、`--exclusive` |
| `phosh/phoc/scripts/multioutput/run-sw.sh` | **host 侧** runner：`device-lock` 持锁 → `device-ctl put` 件与设备侧脚本 → 跑场景 → `get` 证据 → 断言 → 落 `summary.json`；超时/停手门 |
| `phosh/phoc/scripts/multioutput/device-phoc-nested.sh` | **设备侧 POSIX sh**：按 §2.1 建隔离环境、起父/子 phoc、执行 S 场景、采集 wlr-randr/grim/log/dmesg/pid |
| `phosh/phoc/scripts/multioutput/assert-multioutput.py` | **host 侧**断言：日志计数、PNG 非黑/尺寸、Timeout/assertion 期望表（含 S3「预期 Timeout=1」）、恢复读回比对 |
| `phosh/phoc/scripts/multioutput/hil-dp-switch.sh` | H2 硬件切换器驱动（**硬件未定**，先出接口与 dry-run；`--dry-run` 只打印） |
| 证据 | `phosh/phoc/reports/artifacts/phoc-838-multioutput-sw-<UTC>/{summary.json,logs/,screens/,wlr-randr/}`；HIL：`phoc-838-multioutput-hil-<UTC>/`（含 `hardware.txt`） |
| 报告 | 新建 `phosh/phoc/phoc-838/reports/t136-mr838-multioutput-<date>.md`（**回写既有 r126 报告不属本草案**） |

### 分期

| 期 | 内容 | 需设备窗口 | 工作量/门 |
|---|---|---|---|
| **P0** | §5 的 P0-a…P0-h 探针（只读式、nested、不装件）；产出 `probe/` 读数 + 覆盖矩阵（哪些机制可用） | **是**（1 次窗口，~20 min） | 先跑，决定 P1 是否按 headless/wayland 双拓扑落地；P0-a 失败即触发重编分支 |
| **P1** | S1（静态多输出）、S2（逐输出 transform/截图）、S3/S3b（事务隔离 + generation）、S4（off/on）；脚本 `run-sw.sh`/`device-phoc-nested.sh`/`assert-multioutput.py` | **是**（1–2 次窗口，~40 min/次） | 判据：`summary.json` 全项 PASS/SKIP 明示；S3 的 main 对照件若缺 → 标「未执行」 |
| **P1** | S5/S6（nested wayland 真销毁，R2/R6） | **是** | 依赖 P0-d/P0-e；S6 需 5 轮重建 |
| **P2** | S7（0 输出/全禁用边界，只采事实）；H1（真外接屏双输出） | **是 + 外接屏硬件** | H1 需 live 会话部署/恢复全流程（r126 §2 口径） |
| **P2** | H2（继电器/切换器热插拔） | **是 + 夹具硬件（未选型）** | 硬件到位前只出 dry-run 与证据格式 |

### 验收命令

**A. host-only（现在就跑，不碰设备）**
```sh
cd <repo>
# 源码事实核对（本草案 §1 的每一条都能复算）
grep -n "WLR_HEADLESS_OUTPUTS" /opt/elden/arm64-sid/build-phoc-mr-20261128/subprojects/wlroots-0.20.x/backend/backend.c
grep -n "WLR_WL_OUTPUTS"        /opt/elden/arm64-sid/build-phoc-mr-20261128/subprojects/wlroots-0.20.x/backend/backend.c
sed -n '1089,1096p'             /opt/elden/arm64-sid/build-phoc-mr-20261128/subprojects/wlroots-0.20.x/backend/wayland/output.c
grep -n "g_return_if_fail (output)" /tmp/phoc-838-rework-20261226/src/layer-surface.c
grep -n "foreign_toplevel_manager_v1_create" /tmp/phoc-838-rework-20261226/src/desktop.c
grep -n "g_get_user_state_dir" /tmp/phoc-838-rework-20261226/src/outputs-states.c
grep -rn "CONFIG_DRM_VKMS" kernel/build/patches/config-* | sort -u
# 被测件 sha
sha256sum /opt/elden/arm64-sid/build-phoc-838-0001-0002b-r126/build/src/phoc \
          /opt/elden/arm64-sid/build-phoc-838-0001-0002b-r126/build/subprojects/wlroots-0.20.x/libwlroots-0.20.so
```

**B. 需设备窗口（每轮由 `run-sw.sh` 包好；下列为最小手查口径）**
```sh
device/scripts/device-lock.sh --status
device/scripts/device-ctl who
# 前置只读基线（live）
device/scripts/device-ctl ssh 'sha256sum /usr/bin/phoc; dpkg -V phoc; dpkg-divert --list | grep -c phoc; apt-mark showhold; ls /opt/elden-phoc-059 2>/dev/null; systemctl is-active greetd; ps -eo comm | grep -cx phoc; ps -eo comm | grep -cx phosh; setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlr-randr; sha256sum /home/xuqianhui1001/.local/state/phoc/outputs.gvdb 2>/dev/null; journalctl -b _COMM=phoc --no-pager | grep -cE "critical|assertion|Timeout \("'
# 嵌套（示例：S1 拓扑 A）
device/scripts/device-ctl put /opt/elden/arm64-sid/build-phoc-838-0001-0002b-r126/build/src/phoc /tmp/phoc-838-mo/phoc --mode 755
device/scripts/device-ctl put /opt/elden/arm64-sid/build-phoc-838-0001-0002b-r126/build/subprojects/wlroots-0.20.x/libwlroots-0.20.so /tmp/phoc-838-mo/libwlroots-0.20.so
device/scripts/device-ctl put phosh/phoc/scripts/multioutput/device-phoc-nested.sh /tmp/phoc-838-mo/device-phoc-nested.sh
device/scripts/device-ctl ssh 'sh /tmp/phoc-838-mo/device-phoc-nested.sh S1 2>&1 | tail -40'
# 收尾
device/scripts/device-ctl ssh 'rm -rf /tmp/phoc-838-mo; ls /tmp/phoc-838-mo 2>/dev/null | wc -l'
```
**C. 恢复读回（每轮结束）**：`/usr/bin/phoc` sha 不变（`0f2b6bd8…`）、无 `/opt/elden-phoc-059`、divert 0、hold 仅
`iio-sensor-proxy,libssc-bin,libssc2`、gschema 两件 sha 不变、`elden-session-user` `015fbb3b…`、
live `wlr-randr` 仍 DSI-1 单条且 `Transform` 原值、`outputs.gvdb` sha 不变、`phoc=1 phosh=1`、`failed=0`、
live journal `critical|assertion|Timeout (` Δ0、dmesg 计数 Δ0、`/tmp/phoc-838-mo` 无残留。

### 停手阈值（沿用批次 6 口径）
- 任一动作出现 phoc 崩溃/UAF/critical/assertion/hangcheck → 停，留 journal/log/dmesg/core 摘要，kill 嵌套实例并还原；
- P0-a 渲染器起不来且重编轮失败 → 软件轨 BLOCKED 上报（不降级到 live 会话硬造多输出）；
- live 会话出现任何 Δ（journal 计数、phosh/phoc pid、`outputs.gvdb` sha 变化）→ 停；
- 需外接屏/夹具但无硬件 → 该用例写「未上机（缺外设）」，不写「已解决」。

---

## §7 未解 / 未核实 / 未上机（本草案层面）

| 项 | 状态 | 升级所需 |
|---|---|---|
| wlroots 0.20.2 headless 支持多输出（静态） | **已核实（源码 F1）** | — |
| headless 运行期动态 add/remove output | **已核实：不支持**（F1/F5 无协议、无 env 重读） | 只能靠 nested wayland close（F7）覆「remove」；「add」仍需 HIL 真 DP |
| `wlr-randr --off/--on` 不销毁 output | **已核实（源码 F3）** | — |
| nested wayland 父 close → 真 output 销毁 | **已核实（源码 F7）**；运行时 **未上机** | P0-d/P0-e |
| 父 phoc 能作为 foreign-toplevel 控制方 | **已核实（源码 F8）**；运行时 **未上机** | P0-d/P0-e |
| `wlr-ftl-close`/`phoc-layer-stall` 可编译可跑 | **未核实**（未写、未编） | P0-e/P0-g |
| rework 件（gles2-only）能起 headless/wayland 后端 | **未核实** | P0-a |
| 设备 `grim -o` 支持 | **未核实** | P0-c |
| 无 0001 的 main 对照件是否现成 | **未核实** | P0-h |
| R2 `g_return_if_fail (output)` 是否软件轨可达 | **未证实**（源码路径在 `src/layer-surface.c:769-770`；需 S5/S6 实测） | P1 S5/S6 |
| R6 output 销毁时序/无 UAF | **未证实**（静态可判无泄漏：`g_signal_connect_object` + dispose 里 `g_clear_object`） | P1 S5 |
| R5 per-output 解耦（A 不拖 B） | **未上机**（软件轨 S3 可判嵌套；真 GPU 双 CRTC 仍需 H1） | P1 S3 / P2 H1 |
| 真 USB-C/DP 热插拔 + EDID | **未上机 / HIL 未执行** | H1/H2 + 硬件 + 设备窗口 |
| vkms 方案 | **否决**（F16：内核配置未开） | 需重编内核 + 写 boot 槽（不在本批次写面） |
| 0 输出（全禁用）行为 | **未解**（S7 只采事实） | P2 S7 |

---

## §8 关联件

- 夹具平台方案：`device/reports/fixture-test-platform-plan-20261226.md`（§1 L0–L4 分层、§2 表第 6 行、§3.1/§3.2、§4 P2-8、§5 验收与边界）
- 人工批次：`device/reports/human-device-batches-20261226.md` §6（条件批次，`t-20261226-2a91df`）
- 已上机单输出证据：`phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md`（r126，`§0`/`§2`/`§3`/`§5`）；
  `phosh/phoc/phoc-838/reports/t136-mr838-split-risk-20261226.md`（R1–R7、§2、§3 C）
- 证据与工作副本：`phosh/phoc/reports/artifacts/phoc-838-split-device-20261226/`（`MANIFEST.txt`、`backup/`、`data/`、`logs/`）；
  `device/out/t136-mr838-split-device-20261226/`（`run.sh`、`probe/`、`device-scripts/`，gitignored）
- 部署/回滚：`phosh/scripts/phoc-059-rebase-install.sh`（`--check/--install/--uninstall`；divert+hold，PITFALLS #654）；
  `phosh/scripts/phoc-install.sh`
- 设备控制/锁：`device/scripts/device-lock.sh`（`lib-device-lock.sh`，`--status`）、`device/scripts/device-ctl`（`who/ssh/put/get/grab/windows/assert-color`）
- headless 先例：`phosh/ux/nav-343/patches/wayland-nav-device-20261219/device-run-headless.sh`（`GSETTINGS_BACKEND=memory` +
  `GSETTINGS_SCHEMA_DIR` + `WLR_BACKENDS=headless` + `--socket`）；`phosh/pitfalls/sessions/904-*.md`（嵌套隔离三件套）
- 上游件：`phosh/phoc/phoc-838/drafts/phoc-838-rework-20261226/{0001,0002b}-*.patch`、`MR-DESCRIPTION.md`
- wlroots 源码（只读依据）：`/opt/elden/arm64-sid/build-phoc-mr-20261128/subprojects/wlroots-0.20.x`（0.20.2）

---

## 附：收尾屏态终态口径（2026-12-27 增补；device/fixtures 统一入口）

- 根因：2026-12-26 夜夹具收尾后显示器留在亮屏（`idle-delay=0` 永不自动熄屏）⇒ 整夜 −0.75A、37 次低电 boot-loop。
- 统一口径（L1/L2 设备侧夹具）：`restore` 之后必须执行 `device/scripts/fixture-screen-teardown.sh --out <证据目录>`
  （内部走 `device/fixtures/adapters/screen.sh` → 会话总线 `org.gnome.ScreenSaver.SetActive(true)` →
  `readback-restore.sh` 读回 → `assert_lib.py display_off`），要求读回 `drm_dpms=Off` 或 `bl_power=4`；
  失败/阻塞不得写 PASS。挂起分支（`--mode suspend`）要求 `suspend_ok_after > suspend_ok_before`（未上机）。
- 无 Linux 面板的场景（host-only / QEMU / nested-headless / 只读探针）显式打印
  `screen_teardown=N/A (<原因>)`；`screen-teardown` DSL 场景必须在 restore 之后写 `screen-teardown blank|suspend|na <原因>`。
- 状态：**host 侧 selftest/validate-only 全绿；设备侧仅单点可逆验证（ScreenSaver.SetActive true → dpms=Off）**；
  本草案涉及的各夹具完整上机重跑：**未上机**。
