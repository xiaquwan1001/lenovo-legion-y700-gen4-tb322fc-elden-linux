# stevia !350 夹具上机报告（四朝向 T0-T4 + 恢复）— 2026-12-27

- 任务：`t-20261226-ae6c46`（board `y700-elden-bfe91ed6`）；独立 worktree
  `/home/xuqianhui/y700-elden-wt/device-stevia-fixture-20261227`（分支 `device-stevia-fixture-20261227`，基于
  `outbound-20261227`）；主工作区 `/home/xuqianhui/y700-elden` 未改。
- 设备：TB322FC/elden（`device-ctl who`：在线 Linux 槽 `_b`；kernel
  `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；boot_id `d7658960-3b5c-4985-b248-4c4c5b516419`；
  测前/测后一致）。
- 时间窗：2026-12-27 15:42–17:29 +08:00（UTC 07:42–09:29）。
- 被测件：rework 候选 `phosh-osk-stevia` sha256 `42acc13bd20643d5f5c94ae127582cd183171fb79e05a450c8afc2eeb59a3ff4`；
  注入器 = 多点/脚本化升级 `uinput-touch` sha256 `57f300785dbee1434ee89a5abba8b982d64041b8c7bf37adb73e96b640a52c4e`。
- 证据目录：`phosh/stevia/reports/artifacts/stevia-350-fixture-20261227T074240Z/`
  （`summary.txt`、`restore-verification.log`、`logs/checks-T{0..4}.tsv`、`logs/run-t*.out`、`frames/`、
  `keymaps/`、`scenes/`、`device-scripts/`、`SHA256SUMS`）。
- 约束遵守：所有设备操作经 `device/scripts/device-lock.sh -w 900`（外层持锁，`DEVICE_LOCK_HELD=1`）；
  无宿主 GUI/GTK/OSK/X11/Wayland 窗口测试、未继承宿主 `DISPLAY/WAYLAND_DISPLAY`；设备侧脚本全部 POSIX sh
  整文件 `put /tmp` 后 `sh`；未在设备编译；未写分区/GPT/boot/固件；未 fastboot/kexec/EDL。

## 0. 结论（数字先行）

| 项 | 状态 | 读数 |
|---|---|---|
| 机检总计 | **233 PASS / 2 SKIP / 12 FAIL**（247 项） | 逐项 `logs/checks-T*.tsv` |
| T0 坐标标定（四朝向） | **PASS 18/18** | 正点残差 ≤6.8 px（阈值 <20），错朝向残差 1264–2403 px（>1000）；TouchPoints 回 false |
| T1 split 几何（四朝向） | **PASS 17/17** | 每朝向 35 键 4 行 10/9/9/7；spring 7u；双 space 2u 对称；无裁切/重叠；spacer 阴性零增量；离线裁框/镜像 selftest 7/7 |
| T2 全键命中（四朝向） | **PASS 58/58** | 每朝向 35/35 键；30 字符/空格逐字一致 + shift/backspace/123/menu/enter；阴性全零增量 |
| T3 长按候选（四朝向） | **93 PASS / 2 SKIP** | 弹窗 bbox 在屏不触边；AT-SPI 候选集合 == symbols[1:]；选字入文逐字一致；2 SKIP 为观察项标注 |
| T4 key-drag（四朝向） | **47 PASS / 12 FAIL** | 开启跨键 q→w 实测 `qw`（契约期望 `w`）；h→j `hj`；y→spacer `yuik`。关闭对照/同键/spring/阴性均 PASS |
| 恢复读回 | **PASS** | 在役件 sha `13b74d18…`、旧 uinput-touch sha `f1f874e8…`、pids=1、geometry 270/3.199219/1904×3040、gsettings 原值、TouchPoints=false、临时件空、toplevels 仅 Bettbox、journal critical/assertion=0 |

**L4 已划出待办**（按用户 2026-12-27 指示）：真手指压力/接触面积、手感、拇指舒适度、41.7% 中缝可达性、观感与当前交付无关，不列为待办；除非后续有外部明确需求。

## 1. 执行与关键读数

### 1.1 部署（备份 + 部署 + 读回）
- 设备备份：`/root/bak-stevia-pre-fixture-20261227`（sha `13b74d18…`）、`/root/bak-uinput-touch-20261227`
  （sha `f1f874e8…`）；宿主备份 `artifacts/stevia-350-fixture-…/backup/uinput-touch.pre-f1f874e8`。
- 部署读回（`logs/02-deploy.log`）：`/usr/bin/phosh-osk-stevia` sha `42acc13b…`（2307728 B），
  `/usr/local/bin/uinput-touch` sha `57f30078…`（782072 B），OSK active、`ps -eo comm | grep -cx phosh-osk-stevi`=1。
- 靶子件只放 `/tmp/elden-osk-flow-target`（不写 `/usr/local`），测后删除。

### 1.2 T0 标定（四朝向，TouchPoints 60×60 色块）
- 正点 Manhattan 残差（PNG 中心 vs 逻辑×3.199219）：
  - `T=270`: 3.8 / 3.5 / 3.7 px；`T=90`: 3.8 / 3.5 / 3.7 px；
  - `T=0`: 6.8 / 6.6 / 6.5 px；`T=180`: 0.8 / 0.6 / 0.5 px。
- 错朝向阴性（用另一朝向公式算同一逻辑点注入）：2397 / 2403 / 1264 / 1264 px（均 >1000，判别比 >180×）。
- 结束 `TouchPoints` 读回 `b false`（`logs/run-t0.out`、`frames/t0-*-hold.png`）。

### 1.3 T1 split 几何（`keymaps/keymap-T{0,90,180,270}.json`）
- 四朝向均：4 行、35 键、行键数 10/9/9/7、键序与 `us-split.json` 派生模板一致；无键重叠、无裁切、行高一致。
- 逻辑盒：`T=270/90` 950.23×595.14（u=55.896，spring 396.03 logical=7u，双 space 106.9/107.21，row_h≈51.9）；
  `T=0/180` 595.14×950.23（u=35.0085，spring 248.81/249.12，双 space 66.27/66.27，row_h≈46.3/49.7）。
- 阴性：中央 spring 3 点 + row1 两端 0.5u 空白点 tap 后文本零增量；错误朝向坐标点 q 文本零增量
  （横屏落在键盘上方非键区；竖屏 `touch_native` 越界拒绝）；离线裁底部 1 行/镜像/错位 1u 模板 selftest 7/7 PASS。
- 迭代说明：首次 portrait 几何因 Otsu 阈值被洋红输入框/青绿壁纸抬高（72→83）漏检功能键；修正
  `stevia-geometry.py`（中性像素统计 Otsu + `min_row_keys=7` 亮带过滤）后四朝向 PASS；修正前后日志在
  `logs/archive-t0-firstrun.log` / `logs/archive-t1-firstrun.log`（原始失败落盘）。

### 1.4 T2 全键命中矩阵（四朝向）
- 每朝向 35/35 键：30 字符/空格键逐字一致；`shift+a`→`A`、再 `a`→`Aa`、`backspace` 删 1；
  `123` 切符号层（帧 diff ratio 0.015–0.024）→ 点 `1` 插入 `1` → 点 `ABC` 回默认层 → `a` 插入 `a`；
  `menu` 打开/关闭（frame diff 0.08–0.09 / 0.000）；`enter` 不崩溃（TEXT 不变、COMMIT_COUNT=0、PID 稳定）。
- 阴性：spring ×3 + row1 两端 0.5u + 键盘上方非键区 tap 零增量；未按住拖动（只 move 无 down）rc=2 零增量；
  错误朝向坐标点 q 零增量。
- 观察：q/w 之间的视觉 fill 间隙不是死区（命中格按格连续，tap x=35 logical 命中 `w`）；空白阴性改用真正无键区。

### 1.5 T3 长按候选弹窗（四朝向 × e/o/a/n/.）
- 弹窗像素 bbox 均非空、在屏内、不触边（e/o/a/n/. 例：`T=270 a: (11.9,320.1)-(167.2,435.7) logical`）。
- 字形硬判：AT-SPI 暴露候选节点，集合 == 符号表 `symbols[1:]`（基准字符不入弹窗）：
  `e=è é ê ë ē`、`o=ô ö ò ó œ ø ō õ`、`a=à á â ä æ ã å ā`、`n=ñ`、`.=# ! , ? - : ' @`。
- 选字入文逐字一致：`e` 第 1 候选 `è`、第 2 候选 `é`；`o→ö`、`a→á`、`n→ñ`、`.→!`；选后弹窗关闭
  （帧 diff<15000 且 AT-SPI 无候选 button）。
- 阴性：短按 `e` 只出 `e` 无弹窗；spring 长按零输入无弹窗；未按住拖动 rc=2 零输入；错误朝向长按零输入无候选弹窗。
- 观察项（2 条 SKIP，非 critical）：
  1. 长按 central spring 在 journal 触发 5×`pos_osk_key_get_*` `POS_IS_OSK_KEY` assertion/朝向（四朝向共 20 条），
     不弹窗、无输入、无 critical；属 spacer 长按路径的代码断言观察项（未解：是否需要在实现里避免）。
  2. AT-SPI 树遍历触发 `impl_GetActions/impl_GetExtents` assertion（本轮 1228 条），属夹具 a11y 探测副作用；
     已在 T2/T4 journal 判据中与触摸路径断言分开计数。

### 1.6 T4 key-drag（四朝向）— 含 12 FAIL
- PASS（每朝向）：同键微动 8 步（dy=6px）→`q`；`t`→中央 spring→零输入；`v` 按住 200ms→`v`；
  key-drag 关闭后重放 `q→w`→零输入；未按住拖动 rc=2；spring 按住零输入；错误朝向 drag 不产生 `w`；
  PID 稳定；`osk-features` 测后回 `['key-indicator']`；journal critical=0 / 触摸路径 assertion=0。
- FAIL（按草案 §7 T4 契约"释放键=落点键"，四朝向一致，共 12 项）：
  - `drag-q-to-w`：实际 `qw`（期望 `w`）
  - `drag-h-to-j`：实际 `hj`（期望 `j`）
  - `drag-y-to-edge-spacer`：实际 `yuik`（期望 ``）
- 归因（DUT 行为，未改夹具判据）：候选实现 `pos-osk-widget.c` 的 touch/motion 跨键分支在
  `accept = !!(features & KEY_DRAG) && key != NULL` 时执行
  `key_release_action(self->current)` 后 `key_press_action(self, key)`；即每进入新键先提交旧键，再按新键，
  最后释放提交落点键。所以 q→w 输出 `qw`（同键微动只出 `q`，关闭开关跨键取消都符合代码）。
  草案期望"只输出落点键"与该实现语义不一致，按草案要求记 FAIL 并上报，**未在夹具里改判据迁就实现**。
  **需裁决**：改草案期望（记录为"跨键拖动逐个提交进入的键"）还是改 DUT 行为。

## 2. 夹具/工具改动（host 侧，不改 DUT）
- `phosh/stevia/stevia-350/scripts/stevia-geometry.py`：Otsu 只在中性非纯白像素统计 + `min_row_keys=7`
  亮带过滤 + `is_fill` 仍按灰度全场取（保留绿色 enter）；selftest 7/7 PASS。
- `phosh/stevia/stevia-350/scripts/stevia-fixture-device.py`（新增）：T0-T4 四朝向上机编排（device-lock 内运行；
  设备访问仅经 `device-ctl` + 设备侧 POSIX sh；含 AT-SPI 候选定位、像素 bbox、文本读回、阴性对照、检查 TSV）。
- 证据内设备侧脚本 `artifacts/.../device-scripts/*.sh`（POSIX sh；`put /tmp` 后 `sh`）。

## 3. 恢复与回滚
- 已恢复：`/usr/bin/phosh-osk-stevia` sha `13b74d18…`（992640 B，测前在役件），
  `/usr/local/bin/uinput-touch` sha `f1f874e8…`（777120 B，旧单点件）；OSK active MainPID=407607、pids=1、failed=0。
- 设备状态：Transform 270、Scale 3.199219、mode 1904×3040 current；`osk-features=['key-indicator']`、
  `input-sources=[('xkb','us')]`、`screen-keyboard-enabled=true`、`TouchPoints=b false`；toplevels 仅 Bettbox；
  靶子已关、`/tmp` 无本次残留；journal critical=0/assertion=0（warning=1 为 Glycin 基线）；
  `dpkg -V` 仍 `??5?????? /usr/bin/phosh-osk-stevia`（与测前一致）；OSK 版面截图 `frames/restore-osk-default.png`
  为常规全宽 `English (US)`。
- 回滚路径（如需重新上测试件/恢复）：设备 `/root/bak-stevia-pre-fixture-20261227`、
  `/root/bak-uinput-touch-20261227`；宿主本证据 `backup/uinput-touch.pre-f1f874e8`、
  `phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/backup/phosh-osk-stevia.pre-13b74d18`。
- 逐项对照见 `restore-verification.log`（全部 PASS；inode/mtime 与 MainPID 作审计记录）。

## 4. 未解 / 未证实 / 未上机 / 未部署
- 未解：T4 跨键 drag 草案期望 vs 实现语义（输出 `qw`/`hj`/`yuik` 而非仅落点键），需产品/夹具口径裁决。
- 未解：长按 central spring 的 `POS_IS_OSK_KEY` assertion（20 条，非 critical）是否为需修代码路径。
- L4 人工项（真手指压力/接触面积/手感/拇指舒适度/41.7% 中缝可达性/观感）按用户 2026-12-27 指示已划出待办，不列为待办，除非后续外部明确需求。
- 未部署：未改任何常驻配置/包原件；未做上游外发、MR 评论、CI；未提交任何设备侧持久配置。

## 5. 证据清单
- `summary.txt`（数字结论 + T4 FAIL 说明；L4 已划出待办）
- `restore-verification.log`（基线 vs 恢复逐字段）
- `logs/checks-T{0,1,2,3,4}.tsv`（逐项 PASS/FAIL/SKIP + T + expected/actual）
- `logs/run-t{0..4}.out`、`logs/phase-t{0..4}.log`、`logs/01..15*.log`
- `keymaps/keymap-T{0,90,180,270}.json`
- `frames/`（T1 四朝向帧、T3 弹窗/关闭帧、T0 hold 帧、恢复版面帧）
- `device-scripts/*.sh`（状态快照/校准/注入/靶子/恢复清理）
- `scenes/*.ui`（T3/T4 uinput 脚本，uinput-touch script 输入）
- `SHA256SUMS`（本目录证据校验和）
