# stevia 本地补丁：layer surface configure ack 后补 state-only commit（OSK 3 s 事务超时，2026-12-28）

> 任务：`t-20261228-0ac19b`（host-only；上机验证由 `t-20261226-e5bb4c` 做）。
> 来源：`phosh/phoc/phoc-838/reports/t136-osk-timeout-attribution-20261226.md` §2-1/§3/§4 与
> `phoc-3s-osk-ack-attribution-20261226.md`（已上机证实：stevia 对第二个 configure ack 后无 `wl_surface.commit`，
> phoc 3 s `Timeout`）。

## 基线核实（三树 `layersurface.c` 内容完全一致）

| 源树 | 版本 | 版本状态 | `src/contrib/layersurface.c` sha256 |
|---|---|---|---|
| `/opt/elden/arm64-sid/build-stevia-r72/src` | 0.59.0 | 无 `.git`，2026-12-10 构建快照 | `7941b544…b297d9` |
| `kernel/cache/wt/stevia-rebase-20261202` | 0.59.0 | 本地 rebase 栈（2026-12-13），`.git` worktree 元数据已失效 | `7941b544…b297d9` |
| `/tmp/stevia-rework-2626` | 0.59.0 | git 干净，`0079e037…`（main `581b3e9` + stevia-350 rework 两提交） | `7941b544…b297d9` |

**构建/验证基线** = `/tmp/stevia-rework-2626` 的副本 `kernel/cache/build/stevia-osk-ack-20261228`
（`0079e03`，未在 `/opt` 原地改；补丁对上述三树 `patch --dry-run` 均 rc=0，见
`phosh/stevia/reports/artifacts/stevia-osk-ack-commit-20261228/logs/apply-check.log`）。

## 改动

1 文件 1 处（+5 行，含 4 行注释）：`src/contrib/layersurface.c` `layer_surface_configure()`
（`:88` `zwlr_layer_surface_v1_ack_configure()` 之后）：

```c
  zwlr_layer_surface_v1_ack_configure (surface, serial);
  /* The compositor only sees the ack once a wl_surface.commit carries it.
   * GTK doesn't commit at all when the configure matches the size it already
   * drew, so ack with a state-only commit. It doesn't attach a buffer, so an
   * in-flight resize keeps its old buffer until GTK draws the new one. */
  phosh_layer_surface_wl_surface_commit (self);
```

- 复用既有 `phosh_layer_surface_wl_surface_commit()`（`layersurface.c:766`，先例 `pos-input-surface.c:1105`），
  只对 `priv->wl_surface` 发一次 `wl_surface_commit()`，**不 attach 新 buffer**。
- 为什么能治：wlroots 的 `ack_configure` 只写 `pending.configure_serial`，下一次 `wl_surface.commit` 才搬到
  `current`；phoc `handle_surface_commit` 只在 commit 里判 `current.configure_serial >= pending_serial`。
  GTK 在 configure 尺寸 == 已画尺寸时不产生 commit ⇒ 事务挂 3 s。补一次 state-only commit 即释放事务。
- 预修 blob `9d58fb18…`，补丁后 blob `4bbe28ca…`。

## 边界（明确不做什么）

- **不改 phoc / !838**；不改 GTK/GDK；不改 `pos-input-surface.c`。
- 只改 stevia 的 `src/contrib/layersurface.c`；phosh 仓库里同名 `layersurface.c` 有同样模式，未在本单改动（不在可用源树范围）。
- **无条件**在每次 configure ack 后 commit，未采用「仅当 configure 尺寸 == 当前 GtkWindow 尺寸」的备选最小化
  （`gtk_window_get_size()` 在自定义 layer surface 上的返回值与 GTK 实际贴图尺寸的关系未上机证实，守卫可能漏判；
  spec 主线是「ack 后保证一次 state-only commit」）。副作用面（是否出现错尺寸 buffer）由 `t-20261226-e5bb4c` 上机看屏/日志验证。
- 未改设备/在役件、未上机、未外发、未在 y700-elden 仓 git commit/push。

## 回滚

```sh
# 源码树回滚（在已应用补丁的树）
git apply -R 0001-contrib-layersurface-Commit-after-ack-configure.patch
# 或直接丢弃副本 kernel/cache/build/stevia-osk-ack-20261228 后重建
```
产物不部署即无设备回滚面；若后续上机部署，设备侧回滚到测前在役件（sha `13b74d18…c909`）或候选 `42acc13b…`。

## 门（数字）

| 门 | 命令 | 读数 |
|---|---|---|
| 补丁落盘/适用 | `patch -p1 --dry-run`（r72 / wt / rework-2626 / rework-2626+followup）+ `git apply --check -R`（已应用副本） | **5/5 rc=0** |
| aarch64 构建 | `meson setup` + `ninja -C _b`（cross.ini，sysroot `/opt/elden/arm64-sid`） | **rc=0，0 warning**；产物 2 313 456 B，sha256 `1c22a505…5a1bb` |
| `meson test` | `xvfb-run -a meson test -C _b --print-errorlogs` | **14/14 Ok，0 Fail**（含 `test-input-surface`、`test-osk-widget`、`test-osk-split-layout`） |
| 静态自测（含阴性对照） | `sh selftest-static.sh` | **8/8 符合期望**（patched 树 PASS；未打补丁 base 树 FAIL；补丁手工应用副本 PASS 且与 patched 树逐字节一致；合成 `ack-only`/`commit-before-ack`/`ack-attach` 均 FAIL；合成 `ack-commit` PASS） |
| 产物符号/反汇编 | `aarch64-linux-gnu-objdump -d --disassemble=layer_surface_configure` | ack marshal（`31160`）之后紧邻 `bl phosh_layer_surface_wl_surface_commit`（`31168`） |
| 风格 | `python3 .gitlab-ci/check-style.py --dry-run` | rc=0 |
| 阴性对照（三候选树源码检查） | `check-layersurface-ack-commit.py` | r72 / wt / rework-2626 原树均 FAIL（`commit call missing`），patched 树 PASS |

原始日志与产物在 `phosh/stevia/reports/artifacts/stevia-osk-ack-commit-20261228/`
（`logs/{meson-setup,ninja,meson-test,meson-testlog,selftest-static,static-check,apply-check,objdump-…,env}.log|txt`、
`bin/phosh-osk-stevia.ack-commit-0079e03`、`SHA256SUMS`）；完整报告见
`phosh/stevia/reports/stevia-osk-ack-commit-20261228.md`。

## 未上机（交给 `t-20261226-e5bb4c`）

- 11 转 OSK 工况 `Timeout Δ0`、6 个二次 configure 全部 ack 后有 commit（`WAYLAND_DEBUG=client`）；
- GTK3 是否因 ack 后立即 state-only commit 出现错尺寸 buffer（guidog note 2914799）；
- 会话 `critical`/`assertion`/`coredumps` 无增量、布局/动画无回归。
