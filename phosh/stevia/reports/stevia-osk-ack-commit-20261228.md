# stevia OSK 3 s 事务超时最小修复（layersurface ack 后 state-only commit）— 2026-12-28

- 任务：`t-20261228-0ac19b`（host-only 前置；上机验证 = `t-20261226-e5bb4c`）。
- 来源：`phosh/phoc/phoc-838/reports/t136-osk-timeout-attribution-20261226.md` §2-1/§3/§4、
  `phosh/phoc/phoc-838/reports/phoc-3s-osk-ack-attribution-20261226.md`。
- 性质：仅新建补丁目录/报告/证据与本单构建副本；**未上机、未部署、未外发、未 git commit/push**；
  未改在役件、未改 `/opt` 源树、未碰设备。
- 状态词：**未解 / 未证实 / 未上机 / 未部署 / 已实证**。

## §0 一页数字结论（先数字、后细节）

| 项 | 状态 | 读数 |
|---|---|---|
| 补丁 | 已落盘 | `phosh/stevia/patches/stevia-osk-ack-commit-20261228/0001-contrib-layersurface-Commit-after-ack-configure.patch`：1 文件 / 1 hunk / **+5 行**（含 4 行注释），预修 blob `9d58fb18…` → 补丁后 `4bbe28ca…` |
| 基线一致性 | 已实证 | r72 / wt-20261202 / rework-2626 三树 `src/contrib/layersurface.c` sha256 同为 `7941b544…b297d9`；补丁对 4 个树 `patch --dry-run` **5/5 rc=0** |
| aarch64 构建 | 已实证（本机宿主） | `meson setup` rc=0、`ninja` rc=0 / **0 warning**；产物 2 313 456 B，sha256 `1c22a5058161ee72770d5f89e6dd729a152539d95fd874a598dd3825a7d5a1bb` |
| `meson test` | 已实证（本机宿主） | **14/14 Ok，0 Fail**；`test-input-surface`、`test-osk-widget`、`test-osk-split-layout` 全过 |
| 静态自测（含阴性对照） | 已实证 | `selftest-static.sh` **8/8 符合期望**（含 4 个阴性 FAIL 断言 + patch round-trip 一致） |
| 产物反汇编 | 已实证 | `layer_surface_configure`：`bl wl_proxy_marshal_flags`（ack，`31160`）后紧邻 `bl phosh_layer_surface_wl_surface_commit`（`31168`） |
| 设备工况（3 s `Timeout` 消除 / 6 次二次 configure 全 ack+commit / 无错尺寸 buffer） | **未上机** | 由 `t-20261226-e5bb4c` 做；本单不写「已修复」 |
| 构建环境缺件 | 未解（工作绕过，不再依赖外网） | 2026-12-26 报告用的 `device/out/sysroot-sid-arm64` 已不在；本机改用 rootfs `/opt/elden/arm64-sid` + 宿主 `gstreamer` 头 + hunspell 头 shim（见 §3） |

## §1 根因与补丁（引用已有证据，不再上机复测）

已有上机证据（`phoc-3s-osk-ack-attribution-20261226.md` §3.2 E2）：
`osk` layer surface 第一个 configure（如 `189, 950×244`）ack 后 stevia 立即 `set_size(0,268)` +
`set_exclusive_zone(268)` 并提交 `950×268` buffer；phoc 随后的第二个 configure（`194, 950×268`）与已提交
buffer 同尺寸 → GTK3 无重绘 → ack(194) 后 **0 次 `wl_surface.commit`** → phoc `pending_serial=194` 永不满 →
3.01 s `Timeout (3000ms)`（4/4 逻辑尺寸变化转二分）。

修法按 `t136` §2-1 主线：`PhoshLayerSurface::layer_surface_configure`
（`src/contrib/layersurface.c:75-107` / 本基线 `:88`）在 `zwlr_layer_surface_v1_ack_configure()` 之后调用
既有 `phosh_layer_surface_wl_surface_commit(self)`：

```c
  zwlr_layer_surface_v1_ack_configure (surface, serial);
  /* The compositor only sees the ack once a wl_surface.commit carries it.
   * GTK doesn't commit at all when the configure matches the size it already
   * drew, so ack with a state-only commit. It doesn't attach a buffer, so an
   * in-flight resize keeps its old buffer until GTK draws the new one. */
  phosh_layer_surface_wl_surface_commit (self);
```

- `phosh_layer_surface_wl_surface_commit()`（`layersurface.c:766`）只做 `wl_surface_commit(priv->wl_surface)`，
  不 attach buffer；先例 `pos-input-surface.c:1105`（hide 动画收尾）。
- wlroots 0.20.2 侧：`ack_configure` 写 `pending.configure_serial`（`types/wlr_layer_shell_v1.c:124`），
  下次 commit 才 `move_state` 到 `current`；phoc `handle_surface_commit`（`src/layer-surface.c:284-289`）只在
  commit 里判 `current.configure_serial >= pending_serial` → 释放 layout transaction。
- 备选最小化（仅当 configure 尺寸 == 当前 GtkWindow 尺寸才 commit）**未采用**：`gtk_window_get_size()` 对
  自定义 layer surface 的返回值与 GTK 实际交出 buffer 尺寸的关系未上机证实（守卫有漏判风险）；主线是
  「ack 后保证一次 state-only commit」。副作用面由后续上机验证。

## §2 基线核实

| 树 | 版本 | 说明 | `layersurface.c` sha256 |
|---|---|---|---|
| `/opt/elden/arm64-sid/build-stevia-r72/src` | 0.59.0 | 无 `.git`，2026-12-10 构建快照 | `7941b544…b297d9` |
| `kernel/cache/wt/stevia-rebase-20261202` | 0.59.0 | 本地 rebase 栈（含 swipe 等本地改），`.git` worktree 元数据缺失（`sync-stevia-20261129` 不在） | `7941b544…b297d9` |
| `/tmp/stevia-rework-2626` | 0.59.0 | git 干净，`0079e037…`（main `581b3e9` + rework `a8336ec` + `0079e03`） | `7941b544…b297d9` |
| 本单构建副本 `kernel/cache/build/stevia-osk-ack-20261228` | 0.59.0 打补丁后 | 从 `/tmp/stevia-rework-2626` 复制（`cp -a`，含 `.git`） | `f8773fe1…c075b076` |

- 选择 rework-2626 为验证基线的理由：三树该文件逐字节相同；rework-2626 是 12-26/27 上机候选
  `42acc13b…` 的源树（`stevia-350-rework-device-20261226.md`），且带 git 可做 apply/round-trip 证据；
  `/opt` 与 wt 树无完整 `.git` 与可用构建依赖。
- **未在 `/opt` 原地改**；未动 `/tmp/stevia-rework-2626`（副本修改）。

## §3 构建环境（与 12-26 报告不同的地方，如实记录）

12-26 报告的 `device/out/sysroot-sid-arm64` 已不在（`ls` 不存在）；`/tmp/svbuild/sysroot-pc` 的 343 个 `.pc`
仍指向旧路径。本单在 `kernel/cache/build/stevia-osk-ack-20261228-build/` 自建：
- sysroot = `/opt/elden/arm64-sid`（arm64 sid rootfs，含 gtk3/glib/wayland/libsoup/json-glib/… dev 文件）；
  `PKG_CONFIG_SYSROOT_DIR` 走 meson `sys_root`。
- 缺件绕法（只影响构建环境，**未改源码/meson**）：
  - `hunspell`：rootfs 只有运行库无头/pc ⇒ 头文件取自 `/tmp/svbuild/hunspell-shim`（Debian `libhunspell-dev 1.7.2`），
    加 shim pc + 指向 rootfs `libhunspell-1.7.so.0.2.2` 的符号链接；wrapper 补 `-I/-L`。
  - `gstreamer-1.0` / `gstreamer-app-1.0`：rootfs 有运行库 1.28.9 无 dev 头/pc ⇒ 用宿主 x86 `1.28.2` 的
    GStreamer 纯 C 头（`/usr/include/gstreamer-1.0`）+ shim pc + 指向 rootfs 运行库的符号链接（同稳定系列 ABI）；
  - `systemd`（optional）pc 缺 ⇒ meson 报 NO，仅取默认 `systemd_user_unit_dir`，不影响编译；
  - `json-glib-validate` 宿主缺 ⇒ 与 12-26 基线相同，meson 跳过 JSON 校验。
- 未依赖任何外网下载（全部复用本机已有文件）。
- 构建命令与原始日志：`logs/meson-setup.log`、`logs/ninja.log`、`logs/meson-test.log`、
  `logs/meson-testlog.txt`、`logs/env.txt`（证据目录见 §5）。

## §4 门读数

| 门 | 读数 | 证据 |
|---|---|---|
| `meson setup` | rc=0（76 targets；Tests YES；Completers Default=hunspell） | `logs/meson-setup.log` |
| `ninja -C _b` | rc=0；**`warning:` 0 条**；产物 2 313 456 B，sha256 `1c22a505…5a1bb` | `logs/ninja.log`、`bin/`、`SHA256SUMS` |
| `xvfb-run -a meson test -C _b` | **14/14 Ok，0 Fail**（`test-input-surface` 0.53s、`test-osk-widget` 2.46s、`test-osk-split-layout` 0.57s 等） | `logs/meson-test.log` |
| 补丁适用 | 已应用副本 `git apply --check -R` rc=0；r72 / wt / rework-2626 / followup-2627 `patch --dry-run` 全部 rc=0 | `logs/apply-check.log` |
| 静态检查 + 阴性对照 | `selftest-static.sh` **8/8**：patched-tree PASS、base-unpatched **FAIL**、patch-applied-copy PASS 且与 patched 逐字节一致、`synthetic-ack-only` **FAIL**、`synthetic-commit-before-ack` **FAIL**、`synthetic-ack-attach` **FAIL**、`synthetic-ack-commit` PASS；`check-layersurface-ack-commit.py` 对三候选原树均 **FAIL**（阴性） | `logs/selftest-static.log`、`logs/static-check.log` |
| 产物反汇编 | `layer_surface_configure` 在 ack marshal（`31160`）后紧接 `bl phosh_layer_surface_wl_surface_commit`（`31168`） | `logs/objdump-layersurface-configure.log` |
| 风格 | `.gitlab-ci/check-style.py --dry-run` rc=0 | 本轮命令输出 |

## §5 产物与证据

- 补丁目录：`phosh/stevia/patches/stevia-osk-ack-commit-20261228/`
  - `0001-contrib-layersurface-Commit-after-ack-configure.patch`
  - `README.md`（改动点/边界/回滚/门）
  - `check-layersurface-ack-commit.py`、`selftest-static.sh`（静态检查 + 阴性对照）
- 证据目录：`phosh/stevia/reports/artifacts/stevia-osk-ack-commit-20261228/`
  - `logs/{meson-setup,ninja,meson-test}.log`、`logs/meson-testlog.txt`、`logs/selftest-static.log`、
    `logs/static-check.log`、`logs/apply-check.log`、`logs/objdump-layersurface-configure.log`、`logs/env.txt`
  - `bin/phosh-osk-stevia.ack-commit-0079e03`（sha256 `1c22a505…5a1bb`）、`SHA256SUMS`
- 源副本与构建目录（不入库，`.gitignore` 已排除 `kernel/cache/`）：
  `kernel/cache/build/stevia-osk-ack-20261228`（`0079e03` + 补丁，未提交）、
  `kernel/cache/build/stevia-osk-ack-20261228-build`。

## §6 未上机 / 未证实 / 未解

| 项 | 状态 | 说明 |
|---|---|---|
| OSK 11 转 `Timeout Δ0`、6 个二次 configure 全 ack+commit | **未上机** | 由 `t-20261226-e5bb4c` 实测；本单只证编译/单测/静态/产物指令 |
| state-only commit 后 GTK3 是否出现错尺寸 buffer（guidog note 2914799） | **未上机** | 本补丁无条件立即 commit；需看屏 + `WAYLAND_DEBUG`/phoc 日志确认无缩放/花屏 |
| 会话 `critical`/`assertion`/`coredumps` 无增量 | **未上机** | 同上，设备任务读回 |
| 构建 sysroot 临时 shim（gstreamer 头 1.28.2 vs 运行库 1.28.9；hunspell 头 1.7.2） | **未解（环境层，仅构建）** | 原 `device/out/sysroot-sid-arm64` 缺失；产物在 rootfs 运行库上链接成功，但未在设备运行验证（与上机项同批） |
| 设备在役栈（`13b74d18…`，r72/wt 本地栈）与 rework 候选 `42acc13b…` 的选择 | **未上机** | 补丁对两栈均 dry-run rc=0，但本单只构建 rework-2626 基线（`0079e03`）；部署前缀由 `t-20261226-e5bb4c` 决定 |
| phosh 仓库同名 `layersurface.c` 同模式 | **未解** | 不在本单范围（未改 phosh） |

## §7 边界声明

- 只写：`phosh/stevia/patches/stevia-osk-ack-commit-20261228/**`、本报告、
  `phosh/stevia/reports/artifacts/stevia-osk-ack-commit-20261228/**`、
  `kernel/cache/build/stevia-osk-ack-20261228{,-build}/**`（`.gitignore` 忽略区）。
- 未访问设备、未跑 device-ctl/fastboot/kexec/EDL；未外发（无邮件/MR/issue/评论）；未在 y700-elden 仓
  `git add/commit/push`；未改 `/opt/elden/arm64-sid/build-stevia-r72/src`、`kernel/cache/wt/stevia-rebase-20261202`、
  `/tmp/stevia-rework-2626` 源树；未改既有历史证据/别人产物。
- 未写死个人家目录到脚本（脚本经 `git rev-parse --show-toplevel` 定位仓库）；
  `logs/env.txt` 记录的是实际构建绝对路径（日志性质）。
