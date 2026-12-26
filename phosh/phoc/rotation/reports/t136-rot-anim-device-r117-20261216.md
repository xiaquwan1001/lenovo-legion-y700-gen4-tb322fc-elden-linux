# T136 · 旋转过渡动画件（render_pass 快照）构建 + 设备窗验收（r117 lane B，2026-12-16）

> lane B / `worker`。用户 2026-12-16 授权「允许上机测试，派子代理实验」；设备写授权范围内操作（部署自编 phoc + greetd 重启），
> 物理按键/断电/刷写**未做**。设备锁 `scripts/device-lock.sh -w 3600` 整 turn 持有（19:46 起，lane A 19:22–19:46 先持）。
> 对象：T136（`TASKS/next/T136.md`）、r116 草案 `patches-userland/phoc-rotation-anim-r116-20261216/0001-…patch`（sha `8a6d85a1…`）、
> r113 在役 freeze 档 `8e8b7219…`、r96 基线 `ac514cf3…`。

## §0 一页结论

1. **构建**：基座 `/tmp/t136-phoc-src`（r96 + r113 0001..0003，@`5f666ae5`）复制到 `out/t136-rot-anim-r117-20261216/phoc-src` →
   apply r116 0001 → chroot aarch64 release 构建（gcc-16，meson+ninja 715 targets，**0 新告警**，95–114 s）→ 产物 843464 B，
   `patchelf` 后 sha256 `2533c1f2…`（v1 未修版 `368d4372…`，仅保留作失败证据）。
2. **第一次上机（v1 = r116 草案原样）= FAIL（SIGABRT，非 hangcheck）**：第 2 次旋转（→270°）时
   `phoc: types/buffer/buffer.c:65: wlr_buffer_unlock: Assertion 'buffer->n_locks > 0' failed.`（19:48:47，core 2 份）。
   脚本按回滚门**自动回滚到在役 freeze 档 `8e8b7219…`** 并重启 greetd，设备恢复健康。
   根因已定位到行（§3.2）；**经父会话批准**做了一处最小修订（3 处 `wlr_buffer_unlock` → `wlr_buffer_drop`）。
3. **第二次上机（v2 = 修订版 `2533c1f2…`）= 稳定 PASS**：静置 80 s + 10 次旋转（90/270/90/180/normal ×2）+ 观察窗 150 s + 300 s
   （自 greetd 起到末次核查共 ~13.9 min）：`hangcheck`=0、`recover_worker`=0、`GPU reset`=0、`Timeout (3000ms)`=0、
   `Atomic commit failed` 计数不增、`phoc=1 phosh=1`、`systemctl --failed`=0、无新 core；60 张 `grim` 全非黑。
4. **判据**：R1 PASS；R2 **PARTIAL**（过渡帧存在且非黑，但中间帧里旧帧方向倒置/侧向，视觉可接受性未证实）；R3 **未证实**（未改输入、未真手指标定）；R4 PASS；R5 PASS（并已实际演练回滚一次）。
5. **当前在役**：`/usr/bin/phoc` = **`2533c1f2…`**（v2）；回滚件设备 `/tmp/phoc-r113-freeze`（`8e8b7219…`）+ `/root/phoc-current-r96`（`ac514cf3…`）；
   divert `elden-phoc-059-override` + `apt-mark hold phoc` 在位。回滚命令见 §6。

## §1 构建读数

| 项 | v1（r116 原样） | v2（r117 修订） |
|---|---|---|
| 源树 | `out/t136-rot-anim-r117-20261216/phoc-src` | 同（同在 `src/output.c` 改 3 行） |
| 补丁 sha | `8a6d85a13f273c810fa94609c5a57e359a71f45e2bcefbea57117c8552187488`（r116） | `df6607b598bd997b675bb8650645030128bea2166152ffec8b61f9f38988d7b9`（r117 完整）+ `delta-vs-r116-0001.patch` |
| 构建入口 | `sudo -n /usr/local/sbin/elden-chroot-build … --name t136-rotation-anim-r117 --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled` | 同 |
| 编译器 / 构建器 | chroot `/opt/elden/arm64-sid` 内 `aarch64-linux-gnu-gcc-16`（Debian sid gcc-16）；meson + ninja 1.13.2；715 targets | 同 |
| 耗时 | 113.8 s（`logs/build.log`，rc=0） | 95.2 s（`logs/build-v2.log`，rc=0） |
| 构建树原件 sha | `01f939266fdbeed78c1671fafc2742ef1066b11ff939159479e39c61335e9e0a`（843464 B） | `ba785f0848e1412f8d1387eec4e30fa90c5b0b709b0809f4a260fa4da76af241`（843464 B） |
| `patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059'` 后（上机件） | `368d4372b22b9888251c163a218d9af5d1c4109ef55e13d53a37bd5ea920ef3e` | **`2533c1f225b33b5270b5d4d0b8647784efc4b748daaceaded117143c184b6bf8`** |
| 告警 | 无新告警（`logs/syntax-check-v2.log` 同型；仅既有 `src/input-popup.h:45` `-Wredundant-decls` 一条） | 同（`-fsyntax-only` rc=0；`-fanalyzer` 全文件无本补丁告警） |
| 可复现 | — | 同源两编同 sha（`ba785f08…`） |

- 构建日志里 `-fanalyzer` 的告警来自 subproject `gvdb`（`file_builder_add_hash` 路径），与本补丁无关（两次构建一致）。
- 产物 RUNPATH 构建树为 `$ORIGIN/../subprojects/wlroots-0.20.x`，上机前 `patchelf` 成 `$ORIGIN:/opt/elden-phoc-059`（PITFALLS #923）。
- 符号串确认：`PHOC_ROTATION_ANIM` / `PHOC_ROTATION_ANIM_MS` / `phoc_output_snapshot_scene` 在件内。

## §2 上机前只读读数 + 备份

| 项 | 读数 |
|---|---|
| `sha256sum /usr/bin/phoc` | `8e8b72197b32d3acb9f4586d61eaa88d8d083532c0765bad25320d884ecb3c95`（r113 freeze 档，与 r113 报告一致） |
| `sha256sum /root/phoc-current-r96` | `ac514cf35644baa4b86edd0bb0b0517cd2891a8484590903db736665aeefa78c` |
| 内核 / 会话 | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；`greetd=active`、`phoc=1 phosh=1`、`systemctl --failed`=0 |
| divert / hold | `通过 elden-phoc-059-override 从 /usr/bin/phoc 到 /usr/bin/phoc.dpkg-dist 的转移`；`apt-mark showhold` 含 `phoc` |
| 备份（主机） | `out/t136-rot-anim-r117-20261216/backup/phoc-r113-freeze`（`8e8b7219…`）、`…/backup/phoc-r96-baseline`（`ac514cf3…`） |
| 备份（设备） | `/tmp/phoc-r113-freeze`（`8e8b7219…`）、`/tmp/phoc-install-r117.sh`（= 仓内 `scripts/phoc-install.sh`，`894a87a5…`） |

## §3 v1 上机（r116 草案原样）与失败证据

### 3.1 时间线（CST；boot 18:08:33，uptime ↔ 墙钟同批读数反推）

| 时刻 | 事件 |
|---|---|
| 19:46:5x | `sh /tmp/phoc-install-r117.sh --install /tmp/phoc-r117-anim` → `/usr/bin/phoc` = `368d4372…`（divert/hold 在位；`.dpkg-dist`=发行版原件 `0f2b6bd8…` 1775992 B）；`systemctl stop greetd; sleep 3; start` → `phoc=1 phosh=1` |
| 19:47:0x–19:48:4x | 脚本 `device-rot-anim-test.sh`：基线 `hc=0 rec=0 gres=0 to=0 atombusy=887`；静置 80 s（8 采样）全 0，`phoc=1 phosh=1` |
| 19:48:43.7 | 旋转 a1 → `wlr-randr --output DSI-1 --transform 90`（journal：`Modesetting with 1904x3040 @ 165.000 Hz`）；采样 `hc=0 rec=0 gres=0 core=0`；6 张 grim 非黑（mean 1.88） |
| 19:48:46.4 | 旋转 a2 → `–transform 270`；采样 `core=1`（phoc 121026 崩） |
| **19:48:47** | **`phoc[121026]: phoc: types/buffer/buffer.c:65: wlr_buffer_unlock: Assertion 'buffer->n_locks > 0' failed.`**（SIGABRT → `core.phoc.121026.…` 358 MB） |
| 19:48:49 | greetd 自动起新 phoc（128752，仍是 v1 件，保存的 transform=270 在启动时被恢复 → 同样路径）；脚本回滚门触发：装 `8e8b7219…` + `systemctl stop greetd; sleep 3; start` |
| **19:48:50** | **`phoc[128752]: … wlr_buffer_unlock: Assertion … failed.`**（`core.phoc.128752.…` 252 MB） |
| 19:48:5x | 回滚完成：`sha=8e8b72197b32d3ac`、`greetd=active`、`phoc=1 phosh=1`、`failed=0`、`hc=0 rec=0` |

失败证据原文：`out/t136-rot-anim-r117-20261216/logs/journal-v1-crash.txt`；当次脚本输出 `logs/device-run1.log`；
设备上 core：`/var/lib/coredump/core.phoc.121026.1797421727`（358506496 B）、`core.phoc.128752.1797421730`（252424192 B）。
**dmesg 无 `hangcheck`/`recover_worker`**（hc=0 全程）⇒ 本次不是 GPU lockup，而是 phoc 自身的断言中止。
（gdb 对该 core 的 bt 不可用：`core file may not match specified executable file`，PIE + patchelf 后地址对不上，已试 pre-patch 与 patched 两件。）

### 3.2 根因（源码定位到行）与修法

wlroots 0.20.2（内嵌 `subprojects/wlroots-0.20.x`）：
- `types/buffer/buffer.c:12 wlr_buffer_init()` → `n_locks = 0`；`:47 wlr_buffer_drop()` 标记 `dropped`；`:59 wlr_buffer_lock()` `n_locks++`；`:63 wlr_buffer_unlock()` `assert(n_locks > 0); n_locks--`。
- `render/allocator/gbm.c:98` → `wlr_buffer_init(...)` ⇒ `wlr_allocator_create_buffer()` 返回的 buffer **n_locks=0**，调用者持有的是 drop。
- `render/gles2/pass.c:332 begin_gles2_buffer_pass()` → `wlr_buffer_lock`；`pass.c:72 wlr_render_pass_submit()` → `wlr_buffer_unlock`。
- `render/gles2/texture.c:407 gles2_texture_from_dmabuf()` → `wlr_buffer_lock`；`texture.c:110` 纹理销毁 → `wlr_buffer_unlock`。
- 对照 `render/swapchain.c:79`：`wlr_swapchain_acquire()` 返回**已加锁** buffer ⇒ `phoc_output_draw()` / `draw_rotation()` 里的 `wlr_buffer_unlock` 正确。

r116 草案 `phoc_output_snapshot_scene()` 在 happy path 上：create（0）→ pass 锁（1）→ submit 释放（0）→ `wlr_texture_from_buffer` 锁（1）→ 草案 `wlr_buffer_unlock`（0，并 emit release）→ 动画结束 `wlr_texture_destroy()` → 再 `wlr_buffer_unlock()` → **assert 触发**（且 buffer 从未 drop，泄漏）。两条错误路径（pass 创建失败、submit 失败）同样在 n_locks=0 时 unlock。
（这解释了「为什么不是第 1 次旋转立刻炸」：断言发生在动画结束/纹理销毁或下一次 `rotation_reset()` 时，与 350 ms 动画 + 冻结期叠加；两次崩溃分别是 2 次旋转与启动时恢复 270° 变换的会话。）

**修法**（与 wlroots `wlr_texture_from_dmabuf()` 的 `dmabuf_buffer_drop()` 同型）：3 处 `wlr_buffer_unlock (buffer)` → `wlr_buffer_drop (buffer)`；注释说明契约。
未见其他改动（`delta-vs-r116-0001.patch` 共 3 个 hunk，其余是 hunk 行号偏移）。

## §4 v2 上机（修订版 `2533c1f2…`）读数

部署：19:57 上传 `/tmp/phoc-r117-anim-v2`（sha `2533c1f2…`）→ `sh /tmp/phoc-install-r117.sh --install`（divert/hold 在位、rpath 含 `/opt/elden-phoc-059`）→ `systemctl stop greetd; sleep 3; start` → `phoc=1 phosh=1`（pid 146177，19:57:20 起）。
脚本 `device-rot-anim-test.sh` 立即开跑（19:57:40 起，582.9 s，rc=0，`RESULT: STABLE`），原始日志 `logs/device-run2.log`：

| 阶段 | 采样 | 读数（全程不变） |
|---|---|---|
| 基线 | 1 | `hc=0 rec=0 gres=0 to=0 atombusy=1013 core=2 phoc=1 phosh=1 failed=0`，`sha_phoc=2533c1f225b33b52` |
| 静置 80 s（8×10 s） | 8 | 同上（`to=0`、`atombusy` 不增） |
| 旋转 pass 1：90 / 270 / 90 / 180 / normal | 5 轮 × 6 grim + 采样 | 同上 |
| 观察 150 s（10×15 s） | 10 | 同上 |
| 旋转 pass 2：90 / 270 / 90 / 180 / normal | 5 轮 × 6 grim + 采样 | 同上 |
| 观察 300 s（20×15 s） | 20 | 同上 |
| 收尾（20:11:12，deploy 后 ~13.9 min） | — | `sha256sum /usr/bin/phoc`=`2533c1f2…`、`greetd=active`、`phoc=1 phosh=1`、`failed=0`、`dmesg hangcheck=0 / recover_worker=0`、`cores=2`（v1 遗留）、`wlr-randr` → `1904x3040 @ 165 Hz`、`Transform: normal`、divert+hold 在位 |

- `journalctl -b _COMM=phoc` 自 19:57 起无 `Rotation animation: failed to allocate/create snapshot`、无 `Timeout (3000ms)`、无 `GPU reset`、无 `Assertion`（该窗口内只匹配到 EGL/GLES 扩展能力行）。
- 旋转后稳态截图（`shots/r117-*-f1..f5`）：方向正确（90/270 → 3040×1902 横屏；180/normal → 1904×3042 竖屏），内容为锁屏界面，非黑。
- `Atomic commit failed: Device or resource busy` 为启动期既有现象（r96/freeze 亦有），本窗口计数**不增**（1078 次陈量=1013）。

### 4.1 截图（R1/R2 取证）

| 项 | 读数 |
|---|---|
| 张数 / 位置 | 60 张 `out/t136-rot-anim-r117-20261216/screenshots/r117-{a1..a5,b1..b5}-f0..f5.png`；样本 7 张复制到 `reports/artifacts/t136-r117-20261216/shot-*.png` |
| 非黑判据 | 全部 60 张实测 `mean 3.30–3.88`（最低 3.30）、`bright%`(>8) `4.54–5.23%`、`max=255`（v1 崩溃时那张 `a3-f0` 为 `mean=0.04 bright%=0.05` = 崩溃后的黑屏） |
| 过渡帧证据 | 每轮第 1 张 `f0` 与稳态 `f1` 不同（像素差 7.2–9.7%，mean diff 5.7–6.9）；`f1..f5` 逐像素一致（差 0.00） |
| **中间帧方向（新发现）** | `f0`（过渡期截图）里旧帧方向不对：a2-f0（→270°）内容**倒置**且只占半屏（bright bbox x=31..1903/3040）；a4-f0（→180°）内容**侧向 90°**；a5-f0/b5-f0 同样是中间帧（与 f1 差 9.54%/9.57%，`a5-f0≈rot180(a5-f1)` 差 0.2%）旧帧倒置半屏；真正与稳态相同的只有 a1-f0（差 0.00%，未抓到中间帧） |
| 说明 | `grim` 只在输出 commit 时取帧；350 ms 动画下 f0 偶然落在动画期间。逐帧录屏仍未做（`wf-recorder` 在 transform 改变逻辑分辨率时曾报 invalid buffer dimensions，r113 §5） |

## §5 判据对照（T136 R1–R5）

| # | 判据 | 结论 | 依据 |
|---|---|---|---|
| R1 无全屏黑屏 | **PASS** | 10 次旋转 60 张 grim 全非黑（实测 mean 3.30–3.88）；无 shield raise；稳态画面方向/尺寸正确（`wlr-randr` Transform 与截图尺寸吻合） |
| R2 过渡动画 | **PARTIAL / 未证实（视觉）** | 过渡帧确实存在（f0≠f1，7.2–9.7%，含旧帧内容，非黑）⇒ 动画路径已触发；但**中间帧旧帧方向倒置/侧向**（a2-f0 倒置半屏、a4-f0 侧向 90°、a5-f0/b5-f0 同型）——与 r116 设计预期「旧帧 = 旋转后的冻结画面、无跳变」不符，是否可接受需目视裁定；无逐帧录屏 |
| R3 输入坐标 | **未证实** | 本补丁只改 `src/output.c`，不触输入路径（`git diff --stat` = 1 file）；未做真手指点按，也未做 `device-ctl` 注入 tap 的旋转后坐标校验（lane A 正在改 `device-ctl`，本 lane 不碰） |
| R4 在役功能不破坏 | **PASS** | ~13.9 min（含 10 次旋转 + 530 s 观察窗）：`phoc=1 phosh=1`、`greetd=active`、`failed=0`、`hc=0 rec=0 gres=0 to=0`、无新 core（新 core 仅 v1 那一轮：2 份 `core.phoc.*` + 1 份 gnome-session 连带）、无断言；锁屏界面正常渲染 |
| R5 回滚齐全 | **PASS** | 备份 `backup/` + 设备 `/tmp/phoc-r113-freeze` + `/root/phoc-current-r96`；v1 崩溃时**已实测**自动回滚（装 `8e8b7219…` + greetd 重启）并恢复健康（`phoc=1 phosh=1 failed=0`） |

## §6 当前设备状态与回滚

- **在役**：`/usr/bin/phoc` sha256 `2533c1f225b33b5270b5d4d0b8647784efc4b748daaceaded117143c184b6bf8`（843464 B，rpath `$ORIGIN:/opt/elden-phoc-059`）= v2 动画件。
- 内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（未变）、boot 18:08:33（未重启）、`greetd=active`、`phoc=1 phosh=1`、`systemctl --failed`=0、`dmesg hangcheck=0 recover_worker=0`、`Transform: normal`、divert `elden-phoc-059-override` + `apt-mark hold phoc` 在位。
- 设备上留存：`/tmp/phoc-r113-freeze`（`8e8b7219…`）、`/tmp/phoc-r117-anim-v2`（`2533c1f2…`，可重装）、`/tmp/phoc-install-r117.sh`、`/tmp/r117-rot-anim-test.sh`、`/tmp/r117-rot-anim.log`；`/var/lib/coredump/core.phoc.{121026,128752}.*`（v1 失败证据，未删）。
- **回滚命令**（任一异常；一条命令）：
  ```sh
  ssh root@192.168.7.1 'sh /tmp/phoc-install-r117.sh --install /tmp/phoc-r113-freeze; \
    systemctl stop greetd; sleep 3; systemctl start greetd'
  # 或回 r96 基线：--install /root/phoc-current-r96（同一 stop/start）
  ```
  回滚后核实：`sha256sum /usr/bin/phoc | cut -c1-16` 应 `8e8b7219`（或 `ac514cf3`）、`systemctl is-active greetd`=active、`pgrep -cx phoc`=1、`systemctl --failed`=0。

## §7 未证实 / 诚实记录

1. **R2 视觉**：中间帧旧帧方向倒置/侧向（§4.1）；本轮无真人目视、无逐帧录屏（`wf-recorder` 逻辑分辨率变化限制，r113 §5）。是否影响观感、是否需要在 `phoc_output_draw_rotation()` 里改 `transform=compose(...)` 或换 dst_box 计算，需目视确认后再定；本 lane 未擅自改设计。
2. **R3**：未做真手指与注入坐标验证（补丁不触输入；真手指项归人）。
3. **长稳**：观察窗 ~13.9 min / 10 次旋转；r113 的 WIP GPU lockup 出现在旋转后 ~39–52 s，本轮 0 次 hangcheck。更长时间（小时级）与其它负载（视频播放、游戏、OSK）下的稳定性未验证。
4. **`PHOC_ROTATION_ANIM_MS` 可调路径**未在设备上试（未改 `/usr/local/sbin/elden-session-user` 的 env，沿用默认 350 ms）。
5. **v1 core 的 gdb bt 不可用**（PIE+patchelf 地址失配）；根因判词来自断言原文 + wlroots 源码契约 + 修后 10 次旋转 0 复现。
6. 设备上遗留 2 份 core（610 MB）与 /tmp 文件；未清（证据留存），清理由后续轮次按需决定。
7. 本 lane 未写 `TASKS/**`、`versions/**`、`INDEX.md`、其他 lane/peer 文件；未 `git commit`/push。

## §8 产物与复现

- 补丁：`patches-userland/phoc-rotation-anim-r117-20261216/{0001-output-rotation-animation-render-pass.patch, delta-vs-r116-0001.patch, README.md}`
- 构建树：`out/t136-rot-anim-r117-20261216/phoc-src/`（基座+修订补丁）；产物 `out/t136-rot-anim-r117-20261216/phoc-r117-anim`（= v2）、`phoc-r117-anim-v1-abort`（v1 失败件）
- 日志：`out/t136-rot-anim-r117-20261216/logs/{build.log, build-v2.log, syntax-check-v2.log, device-run1.log, device-run2.log, journal-v1-crash.txt, sha256.txt}`
- 截图：`out/t136-rot-anim-r117-20261216/screenshots/r117-*.png`（60 张）；`backup/{phoc-r113-freeze, phoc-r96-baseline}`
- 设备侧脚本：`out/t136-rot-anim-r117-20261216/device-rot-anim-test.sh`（= 设备 `/tmp/r117-rot-anim-test.sh`，`d63ac60e…`）
- 归档：`reports/artifacts/t136-r117-20261216/`（日志 + 7 张样本截图 + v2 件 + `sha256.txt`）；回执 `reports/artifacts/r117/T136-ANIM-DEVICE/receipt.md`

复现（主机侧构建 + apply 检查）：
```sh
cd /tmp/t136-phoc-src && git apply --check \
  /home/xuqianhui/y700-elden/patches-userland/phoc-rotation-anim-r117-20261216/0001-output-rotation-animation-render-pass.patch
sudo -n /usr/local/sbin/elden-chroot-build \
  /home/xuqianhui/y700-elden/out/t136-rot-anim-r117-20261216/phoc-src \
  --name t136-rotation-anim-r117 \
  --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- \
  -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false \
  -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled
# 上机（持 device-lock）：scp 件 → sh /tmp/phoc-install-r117.sh --install → systemctl stop/start greetd
#                        → sh /tmp/r117-rot-anim-test.sh（内含回滚门）
```
