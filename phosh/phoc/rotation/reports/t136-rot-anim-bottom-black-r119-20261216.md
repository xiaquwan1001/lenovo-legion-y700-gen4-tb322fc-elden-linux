# T136 · 旋转过渡「底部三分之一全黑」定因 + 修复（r119 lane A，2026-12-16）

> lane A / `worker`。用户目视反馈（r118 轮次）：**A 分栏键盘通过；B 旋转过渡动画 FAIL** —
> 「以竖屏视角来看，底部三分之一过渡会整个黑，无论任何方向旋转，这三分之一的过渡有黑块」。
> 对象：在役 r117 v2 动画件 `2533c1f2…`（`patches-userland/phoc-rotation-anim-r117-20261216/`）。
> 设备锁 `scripts/device-lock.sh -w 3600` 整 turn 持有（21:23 起，holder pid 121258）。
> 写面仅白名单：`patches-userland/phoc-rotation-anim-r119-20261216/**`、`out/t136-rot-anim-r119-20261216/**`、
> 本报告、`reports/artifacts/t136-r119-20261216/**`、`reports/artifacts/r119/T136-BOTTOM-BLACK-FIX/receipt.md`。

## §0 一页结论

1. **根因（源码定到行）**：r117 的 `phoc_output_snapshot_scene()` 给快照渲染传的 damage 用了
   **变换后（逻辑）分辨率**（`wlr_output_transformed_resolution()`），而 `phoc_renderer_render_output()` /
   `render_texture()` 的伤害区契约是 **输出原生 buffer 坐标**（1904×3040）。transform=90/270 时两者宽高互换：
   damage=3040×1904 vs buffer=1904×3040 ⇒ 快照底部 `3040-1904 = 1136` 行（**37.4% ≈ 底部 1/3**）既不 clear
   也不画任何 surface，保持 dmabuf 零值 ⇒ 纯黑。
   **任何涉及横屏（90/270）的旋转**，其 old 或 new 快照必有一个取自 90/270 时刻，因此过渡里永远有一条 37.4%
   宽的黑带；回到竖屏（target=normal）时该黑带正好落在**竖屏底部约 1/3**，与用户描述逐字吻合。
2. **复现（修前 FAIL，机判落盘）**：v2（`2533c1f2…`）在役时，以亮色测试壁纸 + `grim -s 0.25 -t ppm` 每 0.65 s 采样：
   - 90°→normal（竖屏，用户原话方向）：过渡帧 `t1-01` **底部 1/3 黑像素 100.0%**、底部 37.4% 条带 99.0% / 整带纯黑行 37.2%；
     稳态 `t1-02` 底部 1/3 黑像素 3.0%。存图 `pre-90toNormal-portrait-bottomblack.png`。
   - 90°→270°（横屏）：过渡帧 `x270-01` **右侧 37.4% 条带 99.0% / 整带纯黑列 37.2%**，底部 1/3 黑像素 40.2%。
   - 270°→180°（竖屏）：过渡帧 `x180-01` **顶部 37.4% 条带 100.0% / 整带纯黑行 37.2%**。
   - 阴性对照：`normal→90` 抓到的早段淡出帧 `x90-01` 无黑带（旧快照取自 even transform，完整；odd 新快照被旧帧遮住），
     `180→normal` 两侧皆 even、结构上无黑带（`xnorm-01` 无带）。
3. **修法（最小修订补丁）**：`patches-userland/phoc-rotation-anim-r119-20261216/`：
   相对 r117 仅删 `lw/lh` 与 `wlr_output_transformed_resolution()` 两行，改为
   `pixman_region32_init_rect (&damage, 0, 0, w, h)`（w/h = `wlr_output->width/height` = 快照 buffer 尺寸），
   并更正注释。完整补丁 sha256 `649969c2…`，delta `0b3f4e77…`；`git apply --check` 基座 rc=0。
4. **构建**：chroot aarch64 `elden-chroot-build --name t136-rotation-anim-r119`，715 targets，`RESULT: PASS`，
   0 新告警（构建日志无 `warning:`）；843464 B；patchelf 后上机件
   **`cc4052b782ef6a6e5c9ef3a62fe97bf05b30e8f1f404ea73ba7e86de2cba5117`**。
5. **真机重测（修后 PASS）**：21:47 部署（divert/hold 在位）→ greetd stop/start →
   **12 次旋转**（90/270/90/180/normal ×2 + normal→90→normal 定向）捕获 **9 张过渡帧**（12 次旋转中 a3/b2/b3 未命中淡出窗）：
   **全部帧底部 1/3 黑像素 0.0%、四条 37.4% 边带（上/下/左/右）均 0.0%、整带纯黑 detector 0.0%**（修前 100.0% / 37.2%）。
   90°→normal 定向过渡帧 `c2-01`：底部 1/3 黑像素 **0.0%**（修前 `t1-01` = 100.0%），整帧旧帧侧向但**满屏覆盖、无黑块**。
6. **稳定性**：验证脚本 4 分钟（10 次旋转 + 20 s 静置 + 2×60 s 观察）：基线/每次旋转/每次观察
   `hc=0 rec=0 gres=0`、`Timeout (3000ms)` 6→6（Δ0）、`Atomic commit failed` 281→281（Δ0；末次 greetd 重启后设备现态 453 = 重启启动爆发 +171，非新增故障）、`Assertion`=0、
   `core.phoc.*` 2→2（Δ0）、`phoc=1 phosh=1`、`failed=0`；`RESULT: STABLE`。末次再重启 greetd（21:56）后读数一致。
7. **当前在役**：`/usr/bin/phoc` = **`cc4052b7…`**（r119）。设备回滚件（因设备在本轮开始前被重启过，`/tmp` 已清空，
   已改放 `/root/`）：`/root/phoc-r117-v2`（`2533c1f2…`）、`/root/phoc-r113-freeze`（`8e8b7219…`）、
   `/root/phoc-current-r96`（`ac514cf3…`）、安装器 `/root/phoc-install-r119.sh`（`894a87a5…`）。回滚命令见 §6。

## §1 源码定因（文件:行）

基座 `5f666ae5` + r119 完整补丁后 `out/t136-rot-anim-r119-20261216/phoc-src/src/output.c`：

| 位置 | 事实 |
|---|---|
| `src/output.c:620`（r119） | `int w = wlr_output->width, h = wlr_output->height;` — 快照 buffer 以原生模式分辨率分配：`wlr_allocator_create_buffer(allocator, w, h, fmt)`（`:643`、`:649`）。 |
| wlroots `types/output/output.c:307-310` | `wlr_output->width/height` = 当前 mode 尺寸（本机 DSI-1 mode 恒为 `1904x3040`，journal `Modesetting with 1904x3040 @ 165.000 Hz` 与 `wlr-randr` 一致）；transform 变化不改 mode。 |
| wlroots `types/output/output.c:456-465` | `wlr_output_transformed_resolution()`：`transform % 2 == 0` 返回 `(output->width, output->height)`；**奇数（90/270）返回 `(output->height, output->width)`**。 |
| **r117 缺陷行**（r117 补丁 `output.c` 快照函数，r119 已改） | `wlr_output_transformed_resolution (wlr_output, &lw, &lh); pixman_region32_init_rect (&damage, 0, 0, lw, lh);` — 注释错写「damage in layout coordinates」。 |
| `src/render.c:210-231` (`render_texture`) | 每个 surface 的 `dst_box` 先经 `phoc_output_transform_box()`（`src/output.c:2933-2943` → `wlr_box_transform(box, invert(transform), ow, oh)`，`ow/oh = wlr_output_transformed_resolution()`）变到 **buffer 坐标**，再 `phoc_utils_is_damaged(&proj_box, ctx->damage, clip_box, &damage)` 与 `ctx->damage` 求交（`src/utils.c:162-176`）。⇒ `ctx->damage` 必须是 buffer-local 坐标。 |
| `src/render.c:680-687`（`phoc_renderer_render_output` 背景 clear） | `.box = { .width = wlr_output->width, .height = wlr_output->height }`、`.clip = damage`。 |
| `src/output.c:905-925`（`phoc_output_draw` 正常路径） | `wlr_damage_ring_rotate_buffer(&priv->damage_ring, buffer, &buffer_damage)` 产出的 damage 被传给 `phoc_renderer_render_output()`；wlroots `types/wlr_damage_ring.c:88-105` 把它按 `buffer->width/height` 裁剪 ⇒ 正常路径 damage 就是 buffer-local。 |
| wlroots `render/gles2/pass.c:79-105` (`render`) | `region = box ∩ clip`；`rects_len==0` 时直接 return，不做任何绘制。故 damage 外的像素保持 buffer 原值（新 dmabuf 为 0）。 |
| wlroots `types/output/swapchain.c:66-75` + `output.c:490-507` | 输出 swapchain 尺寸 = `output_pending_resolution()` = `output->width/height`（原生 1904×3040），与快照 buffer 一致；`wlr_output_transformed_resolution` 的交换只用于逻辑/布局侧（scene 的 `trans_width/height`、xdg-output、`phoc_output_transform_box` 等）。 |

**为什么恰好底部 1/3（且任意方向都有）**：
- transform=90/270 时 damage = `(0,0,3040,1904)`，buffer = 1904×3040；交集只覆盖 `y ∈ [0,1904)`（原生顶部 62.6%）。
  底部 `y ∈ [1904,3040)` = **1136 行 = 3040 的 37.37%** 从未被 clear/绘制 → 纯黑（实测修前黑带 37.2% 帧高，`t1-01` 底部 1/3 黑像素 100.0%）。
- 快照的 old（`phoc_output_begin_rotation()` 在 commit 前取，此时 `wlr_output->transform` 仍是旧值）与 new（第 2 阶段取，已是新值）
  只要任一侧 transform 是 90/270，该快照就带这条 37.4% 黑带。十字旋转里 4 个方向中 3 个（90/270 任一）必遇；
  只有 normal↔180（两侧皆 even）结构上不会。
- 竖屏（target=normal）时，黑带在 buffer 底部 37.4% 行，直接对应逻辑画面**底部约 1/3**（用户原话）。
  target=180 时映射到逻辑顶部（`x180-01` 顶部 1/3 黑）；target=270 时映射到逻辑右侧（`x270-01` 右侧 37.4% 黑）。
- post-fix `c2-01`（90→normal）对照：旧帧仍然侧向（r117 R2 已知设计：旧帧为面板原生冻结帧），但**满屏覆盖**、底部 1/3 黑像素 0.0%。

## §2 复现取证（修前 FAIL，v2 在役）

- 设备现态（21:27 起查）：`/usr/bin/phoc` = `2533c1f2…`（v2）；内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；
  **设备在本轮开始前已被重启**（uptime 1920 s；`/tmp/phoc-r113-freeze`、`/tmp/phoc-r117-anim-v2` 已被清空，core 仍在 `/var/lib/coredump`）。
  启动后 21:04–21:06 有 4 条 `Timeout (3000ms)`（re 前序会话/终端层），transform=90，屏幕为锁屏+foot 终端+stevia OSK。
- 测试内容：为避免深色锁屏掩盖黑带，临时把 `org.gnome.desktop.background picture-uri / picture-uri-dark` 与
  `org.gnome.desktop.screensaver picture-uri` 指到亮色测试图 `bright-r119.png`（纯黄 RGB(230,200,40) + 顶红/左蓝/底绿标记条）；
  重启 greetd 后锁屏即显示该亮图（稳态底部 1/3 黑像素 0.0%）。**测完已恢复原 gsettings 值**（emerald 主题，§5 末）。
- 采样手段：`grim -s 0.25 -t ppm` 连续/交错循环（每次 ~0.65 s，设备 numpy/PIL 可用）；
  `out/t136-rot-anim-r119-20261216/device-cap-round.sh`（逐轮 14 帧 + 时间戳）、帧存 `out/.../frames-prefix-*/`。
- 修前方向矩阵（每格 = 抓到的过渡帧机判；黑阈值 = 8/255 通道最大值）：

| 旋转（source→target） | 过渡帧 | 视角/尺寸 | 底部 1/3 黑像素 | 整带纯黑 | 备注 |
|---|---|---|---|---|---|
| **90→normal** | `t1-01` | 竖屏 158×253 | **100.0%** | 底部行带 37.2% | 用户原话方向；`bot37` 条带 99.0%；稳态 `t1-02` b3=3.0% |
| 90→270 | `x270-01` | 横屏 253×158 | 40.2% | 右侧列带 37.2%（right37=99.0%） | 稳态 b3=5.1% |
| 270→180 | `x180-01` | 竖屏 158×253 | 6.8% | 顶部行带 37.2%（top37=100.0%） | 黑带在顶部（180 翻转） |
| normal→90 | `x90-01` | 横屏 253×158 | 4.3% | 无 | 抓到早段淡出（旧帧 even 完整；odd 新帧带被遮住），**采样未命中后段**——如实记 |
| 180→normal | `xnorm-01` | 竖屏 158×253 | 3.0% | 无 | 两侧皆 even，结构无黑带 |

- 修前另有 2 条由本轮旋转触发的 `Timeout (3000ms)`（21:38:02、21:44:27；前序会话带 OSK/终端层 surface 不 ack configure 时会出现，
  见 §5 说明），`to` 计数 4→6。修前负对照记录在 `x*` 帧里（`band`=37.2% detector 触发）。

## §3 修订补丁与构建

- 新目录：`patches-userland/phoc-rotation-anim-r119-20261216/`
  - `0001-output-rotation-animation-render-pass.patch`（完整，相对基座 `5f666ae5`，11667 B，sha256 `649969c2f7e5d55a7d077be530967e6facaf48174497025c27b15ebc4edc7afa`）
  - `delta-vs-r117-0001.patch`（相对 r117 补丁文件 unified diff，2876 B，sha256 `0b3f4e777d28f57a5d683df9590af12d9696bf9f7ca91b186c9eac8ed21abb8e`）
  - `README.md`
- `git apply --check` 对基座 `/tmp/t136-phoc-src` rc=0。
- 语义 diff 仅 1 处（另删未用变量 `lw, lh` 与注释）：
  ```
  -  /* phoc_renderer_render_output() expects damage in layout coordinates */
  -  wlr_output_transformed_resolution (wlr_output, &lw, &lh);
  -  pixman_region32_init_rect (&damage, 0, 0, lw, lh);
  +  /* phoc_renderer_render_output() expects damage in buffer-local coordinates ... */
  +  pixman_region32_init_rect (&damage, 0, 0, w, h);
  ```
- 构建命令（chroot aarch64；耗时见 `logs/build.log`）：
  ```sh
  sudo -n /usr/local/sbin/elden-chroot-build \
    /home/xuqianhui/y700-elden/out/t136-rot-anim-r119-20261216/phoc-src \
    --name t136-rotation-anim-r119 \
    --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- \
    -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false \
    -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled
  ```
- 构建：`RESULT: PASS`，715 targets，日志无 `warning:`（仅既有 gvdb `-fanalyzer` 诊断）；
  构建树原件 sha256 `e529a6b20e47ad1cadc3ecd96431ea223abba422aa09d96217364756b7cfc488`（843464 B）；
  `patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059'` 后上机件
  **`cc4052b782ef6a6e5c9ef3a62fe97bf05b30e8f1f404ea73ba7e86de2cba5117`**（`out/t136-rot-anim-r119-20261216/phoc-r119-anim`）。

## §4 部署 + 真机重测（修后 PASS）

- 备份（主机）：`out/t136-rot-anim-r119-20261216/backup/{phoc-r117-v2(2533c1f2…), phoc-r113-freeze(8e8b7219…), phoc-r96-baseline(ac514cf3…)}`。
  设备：`/root/phoc-r117-v2`、`/root/phoc-r113-freeze`、`/root/phoc-current-r96`、`/root/phoc-r119-anim`、`/root/phoc-install-r119.sh`。
- 安装：`sh /root/phoc-install-r119.sh --install /root/phoc-r119-anim`（divert `elden-phoc-059-override` 在位；
  `.dpkg-dist` 恢复为发行版原件 `0f2b6bd8…` 1775992 B；hold 在位；rpath 含 `/opt/elden-phoc-059`）→
  `systemctl stop greetd; sleep 3; systemctl start greetd` → `sha=cc4052b7…`、`greetd=active`、`phoc=1 phosh=1`、`failed=0`。
  重启后是干净锁屏（OSK/终端层不在），锁屏显示亮色测试壁纸（稳态底部 1/3 黑像素 0.0%）。
- 验证脚本 `out/t136-rot-anim-r119-20261216/device-verify.sh`（设备 `/tmp/r119-verify.sh`），日志 `logs/device-verify.log`：
  - 21:48:59–21:53:06（4 min 7 s）：静置 20 s + pass1 90/270/90/180/normal + 观察 60 s + pass2 90/270/90/180/normal + 观察 60 s。
  - 每轮 14 帧 `grim -s 0.25 -t ppm`（0.3 s 后 `wlr-randr` 旋转）→ `frames-post/`；另加定向 2 轮（`c1` normal→90、`c2` 90→normal）→ `frames-post-extra/`。
- **修后过渡帧机判**（黑阈值 8/255；`b3` = 画面底部 1/3 黑像素；`top37/bot37/left37/right37` = 四条 37.4% 边带；`band` = 整带纯黑 detector 最大占比）：

| 轮次/定向 | 过渡帧 | 尺寸 | diff vs 稳态 | mean | b3 | top37 | bot37 | left37 | right37 | band |
|---|---|---|---|---|---|---|---|---|---|---|
| a1 normal→90 | `a1-01` | 253×158 | 24.6% | 150.1 | 0.0% | 0.0 | 0.0 | 0.0 | 0.0 | 0.0% |
| a2 90→270 | `a2-01` | 253×158 | 10.8% | 153.9 | 0.0% | 0.0 | 0.0 | 0.0 | 0.0 | 0.0% |
| a4 90→180 | `a4-01` | 158×253 | 23.2% | 153.9 | 0.0% | 0.0 | 0.0 | 0.0 | 0.0 | 0.0% |
| a5 180→normal | `a5-01` | 158×253 | 89.7%* | 149.5 | 0.0% | 0.0 | 0.0 | 0.0 | 0.0 | 0.0% |
| b1 normal→90 | `b1-01` | 253×158 | 23.7% | 149.7 | 0.0% | 0.0 | 0.0 | 0.0 | 0.0 | 0.0% |
| b4 90→180 | `b4-01` | 158×253 | 23.0% | 153.8 | 0.0% | 0.0 | 0.0 | 0.0 | 0.0 | 0.0% |
| b5 180→normal | `b5-01` | 158×253 | 17.1% | 149.8 | 0.0% | 0.0 | 0.0 | 0.0 | 0.0 | 0.0% |
| c1 normal→90 | `c1-01` | 253×158 | 24.3% | 149.8 | 0.0% | 0.0 | 0.0 | 0.0 | 0.0 | 0.0% |
| **c2 90→normal** | `c2-01` | 158×253 | 23.3% | 154.0 | **0.0%** | 0.0 | 0.0 | 0.0 | 0.0 | 0.0% |
| a3/b2/b3 | 未捕获过渡帧（落点稳态） | — | — | — | 稳态 0.0% | 0.0 | 0.0 | 0.0 | 0.0 | 0.0% |

  \* `a5-01` 的 diff 为逐像素「任一通道不等」占比：晚段淡出旧帧几乎全透，每像素轻微混合即计差 → 占比虚高；目视/边带读数正常。
- **阈值标定与阴性对照**：
  - 修前阴性对照（同一机判脚本）：`t1-01` b3=100.0% / band=37.2%；`x180-01` top37=100.0% / band=37.2%；`x270-01` right37=99.0%(=100% 整三带内黑) / band=37.2%；
  - 稳态（亮壁纸）：b3=0.0%、四条边带 0.0%；稳态（深色锁屏 `t1-02`）：b3=3.0%。
  - 验收阈值：过渡帧「底部 1/3 黑像素 ≤ 10%」且「37.4% 边带黑像素 ≤ 10%」且「`band`（连续 ≥20% 帧幅整带纯黑）< 20%」。
    修后 9 张过渡帧全部 b3=0.0%、边带 0.0%、band=0.0%（余量 10 个百分点）；修前 100% / 37.2% 明确 FAIL。
- **存图**（`out/.../artifact-png/` → `reports/artifacts/t136-r119-20261216/`）：
  `pre-90toNormal-portrait-bottomblack.png`（修前，底 37% 纯黑）、`pre-90to270-landscape-rightblack.png`、`pre-270to180-portrait-topblack.png`、
  `post-90toNormal-portrait-full.png`（修后同向，满屏无黑）、`post-normalto90-landscape-full.png`、`post-90to270-landscape-full.png`、
  `post-90to180-portrait-full.png`、`post-180toNormal-portrait-fade.png`。

## §5 稳定性与设备健康

| 项 | 基线（21:48:59） | 验证结束（21:53:06） | 末次重启后（21:56） |
|---|---|---|---|
| `/usr/bin/phoc` sha16 | `cc4052b782ef6a6e` | 同 | 同 |
| `dmesg hangcheck detected gpu lockup` | 0 | 0 | 0 |
| `dmesg recover_worker` | 0 | 0 | 0 |
| journal `_COMM=phoc` `GPU reset` | 0 | 0 | 0 |
| journal `_COMM=phoc` `Timeout (3000ms)` | 6（前序会话 4 + 修前旋转 2） | **6（Δ0）** | 6（Δ0） |
| journal `_COMM=phoc` `Atomic commit failed` | 281（启动期陈量） | **281（Δ0）** | 281（末次重启后 453 = 启动爆发 +171，非新增故障） |
| journal `_COMM=phoc` `Assertion` | 0 | 0 | 0 |
| `/var/lib/coredump/core.phoc.*` | 2（r117 v1 遗留 121026/128752） | 2（Δ0） | 2 |
| `phoc` / `phosh` 进程数 | 1 / 1 | 1 / 1 | 1 / 1 |
| `systemctl --failed` | 0 | 0 | 0 |
| `greetd` | active | active | active |
| `wlr-randr` Transform | normal | normal | normal |

- 旋转次数：验证 10 次（90/270/90/180/normal ×2）+ 定向 2 次（normal→90→normal）= **12 次**；观察窗合计 20 s + 60 s + 60 s + 末次重启后。
- `Timeout (3000ms)` 说明（诚实记录）：基线 6 条中 4 条来自本轮开始前的会话（21:04–21:06，屏幕带 foot 终端 + stevia OSK 时
  layer surface 未在 3 s 内 ack configure；非本补丁引入，r117 报告当时 `to=0`），2 条来自修前旋转（21:38:02、21:44:27，同一现象）。
  **修后 12 次旋转 `to` 计数 6→6 不增**（greetd 重启后为干净锁屏，layout transaction 正常完成）。`hc/rec/gres` 全程 0。
- 设备健康末查（21:56）：`sha=cc4052b7…`、`greetd=active`、`failed=0`、`phoc=1 phosh=1`、`Transform: normal`、无新 core。
- 收尾恢复：临时亮色测试壁纸的 gsettings 三项已还原为
  `file:///usr/share/desktop-base/emerald-theme/wallpaper/gnome-background.xml`（原值），删除了 `/home/xuqianhui1001/bright-r119.png`；
  末次 greetd 重启后锁屏恢复原深色主题（`screenshots/final2-restored.png`）。

## §6 当前在役与回滚

- **在役**：`/usr/bin/phoc` sha256 `cc4052b782ef6a6e5c9ef3a62fe97bf05b30e8f1f404ea73ba7e86de2cba5117`（843464 B，rpath `$ORIGIN:/opt/elden-phoc-059`）= r119。
- 设备侧回滚件：`/root/phoc-r117-v2`（`2533c1f2…`，上一版动画件）、`/root/phoc-r113-freeze`（`8e8b7219…`，无动画旧 bug 版）、
  `/root/phoc-current-r96`（`ac514cf3…`）、`/root/phoc-install-r119.sh`（=`scripts/phoc-install.sh`，`894a87a5…`）。
- divert `elden-phoc-059-override` 在位、`apt-mark hold phoc` 在位；`.dpkg-dist` = 发行版原件 `0f2b6bd8…`。
- **回滚命令**（任一异常：hangcheck/recover_worker/断言/黑屏/会话起不来）：
  ```sh
  # 先回 r117 v2
  ssh root@192.168.7.1 'sh /root/phoc-install-r119.sh --install /root/phoc-r117-v2; \
    systemctl stop greetd; sleep 3; systemctl start greetd'
  # 仍异常回 r113 freeze（或 /root/phoc-current-r96）
  ssh root@192.168.7.1 'sh /root/phoc-install-r119.sh --install /root/phoc-r113-freeze; \
    systemctl stop greetd; sleep 3; systemctl start greetd'
  ```
  回滚后核实：`sha256sum /usr/bin/phoc | cut -c1-16` 应为 `2533c1f2`（或 `8e8b7219`/`ac514cf3`）、`systemctl is-active greetd`=active、`pgrep -cx phoc`=1、`systemctl --failed`=0。

## §7 未证实 / 诚实记录

1. **R2 旧帧方向**（r117 遗留）：旧帧是「面板原生冻结帧」，画面相对新逻辑方向旋转（`c2-01` 侧向、`a5-01` 倒置淡出）。
   本轮只修黑块（用户反馈的问题），未改设计；是否可接受仍需用户目视。修后旧帧满屏覆盖、无黑块。
2. **`normal→90` 修前纯黑后段帧未抓到**：每次 grim 采样 ~0.65 s，350 ms 淡出窗内每轮只抓到 1 帧；修前 `x90-01` 落在早段淡出
   （旧帧 even 完整）。该方向黑带出自同一 odd-transform 快照 bug（修后 `a1-01/c1-01` 已覆盖），但「修前同向纯黑帧」缺一张直接存图。
3. **`180↔normal` 两个方向修前结构上无黑带**（两侧 even）；用户「任何方向」实际应指含横屏的旋转（90/270 进出）。
4. **设备在本轮前被重启**（uptime 1920 s @21:26；非本 lane 所为，前序 `sleep 1800` holder/peer 活动留下 OSK+终端会话与 4 条 timeout）。
   `/tmp` 回滚件丢失 → 回滚件改置 `/root/` 并重新上传。
5. `PHOC_ROTATION_ANIM_MS` 未调（沿用 350 ms）；未做逐帧录屏（用 0.25 倍率 grim 交错采样，单帧 0.65 s）。
6. 未写 `TASKS/**`、`versions/**`、`INDEX.md`、既有 phoc-rotation-anim-*/报告、并发 peer 文件；未 `git commit`/push。

## §8 产物与复现

- 补丁：`patches-userland/phoc-rotation-anim-r119-20261216/{0001-output-rotation-animation-render-pass.patch, delta-vs-r117-0001.patch, README.md}`
- 源树/构建：`out/t136-rot-anim-r119-20261216/phoc-src/`、`phoc-r119-anim`（`cc4052b7…`）、`logs/build.log`
- 备份：`out/t136-rot-anim-r119-20261216/backup/{phoc-r117-v2, phoc-r113-freeze, phoc-r96-baseline}`
- 帧数据：`out/t136-rot-anim-r119-20261216/frames-prefix-{p0,t1,x}/`（修前）、`frames-post/`、`frames-post-extra/`（修后）
- 存图：`out/t136-rot-anim-r119-20261216/artifact-png/*.png`；归档 `reports/artifacts/t136-r119-20261216/`（8 张图 + 日志）
- 脚本：`out/t136-rot-anim-r119-20261216/device-verify.sh`、`device-cap-round.sh`、`device-cap-stagger.sh`
- 回执：`reports/artifacts/r119/T136-BOTTOM-BLACK-FIX/receipt.md`

复现（主机 + 设备）：
```sh
# 1) 补丁检查 + 构建
cd /tmp/t136-phoc-src && git apply --check \
  /home/xuqianhui/y700-elden/patches-userland/phoc-rotation-anim-r119-20261216/0001-output-rotation-animation-render-pass.patch
sudo -n /usr/local/sbin/elden-chroot-build \
  /home/xuqianhui/y700-elden/out/t136-rot-anim-r119-20261216/phoc-src \
  --name t136-rotation-anim-r119 \
  --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- \
  -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false \
  -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled
# 2) 上机（持 device-lock）：scp phoc → /root/phoc-install-r119.sh --install → systemctl stop/start greetd
#    → sh /tmp/r119-verify.sh（内含回滚门 + 每轮 14 帧 grim -s 0.25 -t ppm 采样）
# 3) 机判：python3 对每轮帧算 b3 / 四条 37.4% 边带 <8/255 黑占比与整带纯黑 detector
```
