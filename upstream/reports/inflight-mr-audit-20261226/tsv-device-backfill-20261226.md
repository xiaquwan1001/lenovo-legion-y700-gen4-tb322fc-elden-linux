# tsv-device-backfill-20261226 — upstream-watch.tsv 回填 2026-12-26 设备测试结果

> TASK_ID=`t-20261226-1708b7`（第二阶段：回填）。范围：只改 `upstream/versions/upstream-watch.tsv` 与本报告。
> **零外发、零设备写入、未改其它主题草稿/代码、未打印 token、未 git add/commit**。

## §0 数字结论

1. **validate**：`python3 upstream/scripts/upstream-watch.py --validate` → **rc=0**，`VALIDATE OK rows=31 manifest=upstream/versions/upstream-watch.tsv`。
2. **check**：`python3 upstream/scripts/upstream-watch.py --check --json` → **rc=10**，**`checked=27 / actionable=5 / error=0 / skipped=4`**（与回填前 `tsv-sync-20261226.md` 同读数，回填只动 notes/local_artifacts，不改任何 row 的 state/refs，故不改扫描判定）。
   - 证据项状态分布：`UNCHANGED=22`、`ACTIONABLE=5`、`SKIP=4`。
   - `actionable=5` 仍为既有已合并/已关闭待收口行（不在本任务范围）：`phosh-app-grid-preload`、`phosh-app-grid-overshoot`、`gmobile-elden-panel-131`、`gtk-gtk4-shell-api`、`phosh-2005-power-mode`。
   - `skipped=4` 为 4 条 `state=retired` 行：`phosh-immersive-bars-966`、`mesa-a830-chipid`、`mesa-turnip-lazy-memory-report`、`droidloom-issue130`。
   - 本次回填的 9 行全部 `UNCHANGED`（open/opened）：`pms-applications-panel-418`(mr!418 opened; issue#26 opened)、`phoc-rotation-transition-438`(issue#438 opened; mr!838 opened)、`stevia-split-keyboard-350`(mr!350 opened; issue#72 opened)、`atl-alertdialog-dismiss`(mr!383 opened)、`droid-juicer-elden-46`(mr!46 opened)、`hexagonrpc-pr31`(pr#31 open; issue#33 open)、`phosh-2018-intent-claim`(mr!2018 opened)、`gtk-entrycompletion-row-height-10837`(mr!10837 opened; issue#8610 opened)、`audioreach-topology-99`(pr#99 open)。
3. **改动面**：修改 9 行（行号 **5/6/7/14/17/20/22/24/32**，每行只改 `local_artifacts`（追加报告/证据目录路径）与 `notes`（追加设备测试结论与状态词）两列；id/state/refs/watch_paths/retire_when/review_after 未动）。
4. **pms 新报告核查**：`phosh/pms/reports/pms-418-rework-device-retest-20261226.md` **不存在**（`ls` 核实：pms reports 最新为 `pms-418-rework-device-20261226.md`），故按 `pms-418-rework-device-20261226.md` 回填，并在 notes 如实记「Reset 后 CRITICAL 未修/待重测」。
5. **路径真实性**：本次新增的 `local_artifacts` 项 19 处（去重 15 个：8 份报告文件 + 7 个 artifacts 目录）逐条 `os.path.exists` 全部存在（见 §2）。

## §1 逐行回填明细（行号为改后文件行号）

| 行 | id | 追加 local_artifacts | notes 追加要点（状态词限定） | 报告 |
|---|---|---|---|---|
| 5 | `pms-applications-panel-418` | `phosh/pms/pms-418/reports/pms-418-rework-device-20261226.md`; `phosh/pms/reports/artifacts/pms-418-rework-device-20261226` | 已上机 rework `8dd31f60`：功能 6/6 PASS（Applications 列表 / per-app 标题两行墨迹 / Treat as adaptive 开关写回 / back / 侧栏+last-panel / Reset 触发 action）；**Reset 后 1 条 `ms-panel-CRITICAL`**（`toast_overlay==NULL`：`.ui` 用 `<child>` 未走 `content` property，修复=改 `<property name="content">` 待做）⇒ Reset toast 未显示；restore 5/5 OK（stock sha `765a0acf`）。未证实：toast 可见性 / Reset 行键盘激活 / cc panel↔per-app 交叉 | `phosh/pms/pms-418/reports/pms-418-rework-device-20261226.md` |
| 6 | `phoc-rotation-transition-438` | `phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md`; `phosh/phoc/reports/artifacts/phoc-838-split-device-20261226` | 已上机拆分件（纯 0001 `a3178084` vs 0001+0002b `6883eff2`）：干净锁屏 11 转两件 Timeout/assertion Δ0；foot+stevia OSK 工况两件均复现 3 条 `Timeout(3000ms)`（mapped `osk` layer surface 3 s 未 ack 第二个 configure，**未解**，非 0002b 设计可覆盖），纯 0001 另加 3 条 assertion 而 0002b assertion Δ0（generation 生效）；多输出/热插拔 **未上机**；restore stock OK；未 push 待放行 | `phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md` |
| 7 | `stevia-split-keyboard-350` | `phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md`; `phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226` | 已上机 rework `1e2295d`：横屏 split 几何（4 行 / 行距 55.95 logical / 键距 55.9 / spring 396.0 logical=41.7% / 双 space 各 2u 对称）、双 thumb、功能键、点击+滑动按键流、中央空档不可按（critical/assertion=0）全 PASS；restore OK。未上机：竖屏 split / 真手指手感 / 长按候选弹窗 / key-drag 跨键 / landscape 自动切换宽布局 | `phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md` |
| 14 | `atl-alertdialog-dismiss` | `device/reports/device-tests-atl-gtk-misc-20261226.md`; `device/reports/artifacts/device-tests-atl-gtk-misc-20261226` | 已上机 rework jar `0312a976`（删 println）：弹窗路径到 `showing the Dialog` 且 `NoSuchMethodError`/`Fatal signal` 全 0（PASS），stock 对照确认 App 确调 `Builder.setOnDismissListener`；**未证实**：dismiss 后 listener 回调（headless weston 无输入注入）；恢复 stock jar sha `f5f765df` OK | `device/reports/device-tests-atl-gtk-misc-20261226.md` |
| 17 | `droid-juicer-elden-46` | `device/reports/device-tests-atl-gtk-misc-20261226.md`; `device/reports/artifacts/device-tests-atl-gtk-misc-20261226` | **未上机/未证实**：设备无 droid-juicer 二进制/包/配置目录且 unit masked，无安全可测可执行面；by-partlabel 分区（modem_a/b, bluetooth_a/b, persist, super, userdata；无 vendor_a/b，dynpart=super）与 !46 目标固件路径只读核对在位 | `device/reports/device-tests-atl-gtk-misc-20261226.md` |
| 20 | `hexagonrpc-pr31` | `kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`; `kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226` | 已上机新 head `0caaeaa`（**本地，未 push**）通过：attach `ATTACH_RESULT=PASS`（声明项 4 + 未声明 registry 7、三属性 true、accelerometer_lines=5、failed/NRestarts=0、journal 反例串全 0）、malformed listener aarch64 静态桩 23/23 PASS、restore `RESTORE_OK`（stock sha `55ac86a0`、manifest 491/491、overlay 4）、生产基线 `BASELINE_RESTORE_VERIFY_OK`；**未解** issue#33 `n_in=0` OOB 读 rc=0(UB) / 短 `n_out` SIGSEGV rc=139 未修；**未证实**：DSP 端到端真机畸形 RPC 注入、commit 3 语义维护者接受度；未外发未 push | `kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md` |
| 22 | `phosh-2018-intent-claim` | `phosh/shell/phosh-2018/reports/phosh-2018-rework-device-20261226.md`; `phosh/reports/artifacts/phosh-2018-rework-device-20261226` | 已上机 rework `b92b97a5`：**7/7 PASS**（基线 / 传感器建议 hold 300ms+expire 5s / 接受 set_transform 270→90 / 全屏 inhibit 开与关 / 进程唯一 / critical=0），restore 8/8 OK（stock sha `8f6dc44b`）；**未上机**：真实物理旋转与触摸点按按钮（gdb 注入）；**未证实**：锁屏/overview/竖屏全屏/maximized/SENSOR 档 inhibit 边界、app 切换一帧抖动、物理方向滞后 | `phosh/shell/phosh-2018/reports/phosh-2018-rework-device-20261226.md` |
| 24 | `gtk-entrycompletion-row-height-10837` | `device/reports/device-tests-atl-gtk-misc-20261226.md`; `device/reports/artifacts/device-tests-atl-gtk-misc-20261226`; `phosh/gtk/gtk-10837/reports/gtk-10837-rework-20261226.md`（原为 `-`） | **未上机/未证实**：无 patched `libgtk-4.so` 产物（宿主 fontconfig 2.17.1 挡 pango 链接）；设备无 `libgtk-4-dev`/pkg-config/`gtk4-demo`，且系统 `libgtk-4.so.1` 被 phoc/phosh 依赖不可替换；「>10 匹配项行高 25px 稳定」无运行时读数 | `device/reports/device-tests-atl-gtk-misc-20261226.md`, `phosh/gtk/gtk-10837/reports/gtk-10837-rework-20261226.md` |
| 32 | `audioreach-topology-99` | `kernel/audio/reports/audioreach-topology-99-device-20261226.md`; `kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226` | 已上机新 tplg（13268 B / `779a4465`）：rootfs 新件经 `snd-sc8280xp` unbind/bind 生效（**2 PCM / 129 控件 / 无 MM2**）、裸 ALSA cold/hot rc=0 + 6/6 重复 rc=0、AW88461 寄存器同 v4 PASS 态、声学 vol 0.55 `acoustic_ok=1`(+15.9 dB) 而默认 vol 0.18 不足(+0.9 dB)；改 rootfs+重启不生效（声卡 initramfs t=6.47 s 先于 switch_root 8.07 s，加载 boot 镜像内件）；**未上机**：boot 加载路径持久生效（需写 boot 槽）；**未解**：mute 负对照失败为既有环境行为；恢复 stock OK（3 PCM/130 控件） | `kernel/audio/reports/audioreach-topology-99-device-20261226.md` |

> `hexagonrpc-pr31` 行原有 local_artifacts 4 项（patches/refactor report/drafts）保留；`gtk-entrycompletion-row-height-10837` 行原 `-` 已替换为实测报告 + rework 报告。

## §2 验证命令与读数

| 命令 | 结果 |
|---|---|
| `python3 upstream/scripts/upstream-watch.py --validate` | **rc=0**，`VALIDATE OK rows=31 manifest=upstream/versions/upstream-watch.tsv` |
| `python3 upstream/scripts/upstream-watch.py --check --json`（2026-12-26） | **rc=10**，`checked=27 actionable=5 error=0 skipped=4`；9 个回填行验证末态均 `UNCHANGED`（见 §0.2） |
| `git diff --stat -- upstream/versions/upstream-watch.tsv` | `19 insertions(+), 9 deletions(-)`（含第一阶段 `tsv-sync-20261226.md` 的既有未提交改动 10 新增行 + 3 修改行） |
| 新增 `local_artifacts` 路径存在性（`os.path.exists` 逐条） | 去重 15 项（8 份报告: pms/phoc/stevia/device-tests/hexagonrpc/phosh-2018/gtk-10837/audioreach 报告；7 个 artifacts 目录: pms/phoc/stevia/device-tests/hexagonrpc/phosh-2018/audioreach）全部存在，MISSING=0 |
| `ls phosh/pms/reports/pms-418-rework-device-retest-20261226.md` | 不存在（No such file），最新为 `pms-418-rework-device-20261226.md` |

**存在性脚本原文（核对新增项）**：检查 9 个回填行的全部 `local_artifacts`，唯一 `MISSING` 为 4 个**回填前既有**路径（不在本次新增面，见 §3）：
`phosh/pms/pms-26/patches/pms-applications-panel-26`（行 5 既有）、`phosh/phoc/rotation/patches/phoc-rotation-anim-r119-20261216`（行 6 既有）、`phosh/stevia/stevia-350/patches/stevia-split-kbd-r111-20261215`（行 7 既有）、`phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224`（行 22 既有）。本次新增路径 0 个 MISSING。

## §3 边界 / 未证实 / 遗留

1. **未改外发**：0 条 push / MR 改 / 评论 / issue；`hexagonrpc-pr31`、`phoc-838`、`phosh-2018`、`stevia`、`pms`、`audioreach`、`atl` 全部只记本地测试结论（上游侧仍 `UNCHANGED`）。
2. **未写设备**：本轮无任何设备访问；设备测试由前序任务（`t-20261226-7c22e2`、`f2b53c`、`9ffd1a`、`969362`、`efa116`、`1ac617`、`4ada4a`）完成并已恢复 stock；本轮只引用其报告与 artifacts 路径。
3. **既有 `local_artifacts` 缺失 4 项（回填前即存在，未在本次范围改动）**：`phosh/pms/pms-26/patches/pms-applications-panel-26`、`phosh/phoc/rotation/patches/phoc-rotation-anim-r119-20261216`、`phosh/stevia/stevia-350/patches/stevia-split-kbd-r111-20261215`、`phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224` 在仓内当前布局下不存在（`phosh/patches/` 目录本身不存在；`phosh/drafts/` 只有 `external-drafts-20261220`）。按「只改对应行 notes/local_artifacts 回填设备证据」的窄范围，本次**未**动这些既有字段，记录为遗留（如需清理由后续任务决定）。
4. **pms 后续修复/重测**：`pms-418-rework-device-retest-20261226.md` 未落盘；notes 已写明 Reset toast CRITICAL 未修 + 待改 `.ui` 后重测（未解）。若之后新报告落盘，行 5 需再补一次。
5. **未证实项按报告原文转记**：各报告中的「未上机 / 未证实 / 未解」边界（例如 phoc 多输出、stevia 竖屏与真手指、audioreach boot 加载路径、ATL dismiss 回调、GTK/droid-juicer 无可测面、hexagonrpc issue#33 两条 OOB）均保留状态词，未拔高为「已修复/已解决」。
6. **`--check` 依赖网络/凭据**：本次 rc=10 为 actionable=5（既有已合并/关闭行）触发，非本次回填引入；未打印/落盘任何 token（`/tmp/watch-check-20261226b.json` 仅本地临时文件，含公开 API 摘要）。

## §4 证据

- 清单：`upstream/versions/upstream-watch.tsv`（行 5/6/7/14/17/20/22/24/32）
- 引用报告：`phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md`、`kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`、`kernel/audio/reports/audioreach-topology-99-device-20261226.md`、`phosh/shell/phosh-2018/reports/phosh-2018-rework-device-20261226.md`、`phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md`、`phosh/pms/pms-418/reports/pms-418-rework-device-20261226.md`、`device/reports/device-tests-atl-gtk-misc-20261226.md`、`phosh/gtk/gtk-10837/reports/gtk-10837-rework-20261226.md`
