# phoc 旋转过渡动画 — r119 修订（修「底部 1/3 全黑」）

报告：`reports/t136-rot-anim-bottom-black-r119-20261216.md`
基座：`/tmp/t136-phoc-src` @ `5f666ae5`（phoc 0.59.0 + t125/t132 本地补丁 + r113 freeze 档 0001–0003）。
上一版（在役 r117 v2）：`patches-userland/phoc-rotation-anim-r117-20261216/0001-output-rotation-animation-render-pass.patch`
（sha256 `df6607b598bd997b675bb8650645030128bea2166152ffec8b61f9f38988d7b9`，11371 B）。

## 本目录文件

| 文件 | 说明 | sha256 |
|---|---|---|
| `0001-output-rotation-animation-render-pass.patch` | **完整补丁**（相对基座 `5f666ae5`，= r117 全部内容 + 本次 1 处修订，11667 B） | `649969c2f7e5d55a7d077be530967e6facaf48174497025c27b15ebc4edc7afa` |
| `delta-vs-r117-0001.patch` | r117 补丁 → 本修订的差异（unified diff of patch files，含 hunk 偏移） | `0b3f4e777d28f57a5d683df9590af12d9696bf9f7ca91b186c9eac8ed21abb8e` |

`git apply --check` rc=0（基座 `/tmp/t136-phoc-src`）。

## 本次修订（1 处，r117 v2 用户目视 FAIL「旋转过渡底部三分之一全黑」）

r117 的 `phoc_output_snapshot_scene()` 把快照渲染的 damage 区域算成了「变换后（逻辑）分辨率」：

```c
  /* phoc_renderer_render_output() expects damage in layout coordinates */
  wlr_output_transformed_resolution (wlr_output, &lw, &lh);
  pixman_region32_init_rect (&damage, 0, 0, lw, lh);
```

实际契约是 **buffer-local（输出原生 buffer）坐标**，与 `phoc_output_draw()` 正常路径的
`wlr_damage_ring_rotate_buffer()` 一致（wlroots `types/wlr_damage_ring.c` 按 `buffer->width/height` 裁剪；
`src/render.c:render_texture()` 先用 `phoc_output_transform_box()` 把 box 变到 buffer 坐标再和 `ctx->damage` 求交）。
快照 buffer 是 `w x h = wlr_output->width x wlr_output->height`（原生模式 1904×3040）；
`wlr_output_transformed_resolution()` 在 transform 为 90/270（奇数）时交换宽高 → damage = 3040×1904。
与 buffer 求交后只覆盖顶部 1904 行；底部 `3040-1904 = 1136` 行（37.4% ≈ 底部 1/3）既不 clear 也不画任何 surface，
保持新分配 dmabuf 的 0 值 = 纯黑。任何旋转只要 snapshots 取自 transform 为 90/270 的时刻（转出或转入横屏）
都会出现这条 37.4% 宽的黑带（在竖屏画面里正是底部三分之一）。

修法（最小，1 文件 1 处语义改动 + 删未用变量）：

```c
-  int lw, lh;
...
-  /* phoc_renderer_render_output() expects damage in layout coordinates */
-  wlr_output_transformed_resolution (wlr_output, &lw, &lh);
-  pixman_region32_init_rect (&damage, 0, 0, lw, lh);
+  /* ... buffer-local coordinates ... */
+  pixman_region32_init_rect (&damage, 0, 0, w, h);
```

## 构建（aarch64，0 新告警）

```sh
sudo -n /usr/local/sbin/elden-chroot-build \
  /home/xuqianhui/y700-elden/out/t136-rot-anim-r119-20261216/phoc-src \
  --name t136-rotation-anim-r119 \
  --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- \
  -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false \
  -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled
```

- 715 targets，`RESULT: PASS`；构建日志仅既有 `gvdb` `-fanalyzer` 输出，无 `warning:` 行（同 r117）。
- 产物 843464 B；构建树原件 sha256 `e529a6b20e47ad1cadc3ecd96431ea223abba422aa09d96217364756b7cfc488`；
  经 `patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059'` 后上机件 sha256
  **`cc4052b782ef6a6e5c9ef3a62fe97bf05b30e8f1f404ea73ba7e86de2cba5117`**。

## 设备窗结果（2026-12-16 21:47–21:56 CST）

- 部署：`/root/phoc-install-r119.sh --install /root/phoc-r119-anim`（divert `elden-phoc-059-override` + hold 在位）
  → `systemctl stop greetd; sleep 3; start` → `phoc=1 phosh=1 failed=0`。
- 过渡帧机判（亮色测试壁纸 + `grim -s 0.25 -t ppm`）：10 轮（90/270/90/180/normal ×2）+ 2 轮定向（normal→90→normal），
  捕获 9 张过渡帧（12 次旋转中 a3/b2/b3 未命中淡出窗）；**底部 1/3 黑像素 0.0%、四条 37.4% 边带均 0.0%（修前同机判 100.0% / 37.2% 整带纯黑）**。
- 稳定性：四采样计数全程不变（`hc=0 rec=0 gres=0`、`Timeout(3000ms)` 计数 6→6、`Atomic commit failed` 281→281（末次 greetd 重启后设备现态 453 = 启动爆发 +171，非新增故障）、
  `Assertion`=0、`core.phoc.*`=2→2、`phoc=1 phosh=1`、`failed=0`）；末次 greetd 重启后再核实一致。

## 回滚（任一异常立即执行）

```sh
# 先回 r117 v2（2533c1f2…）
ssh root@192.168.7.1 'sh /root/phoc-install-r119.sh --install /root/phoc-r117-v2; \
  systemctl stop greetd; sleep 3; systemctl start greetd'
# 仍异常回 r113 freeze（8e8b7219…）；或回 r96 基线（ac514cf3…，/root/phoc-current-r96）
ssh root@192.168.7.1 'sh /root/phoc-install-r119.sh --install /root/phoc-r113-freeze; \
  systemctl stop greetd; sleep 3; systemctl start greetd'
```

主机侧备份：`out/t136-rot-anim-r119-20261216/backup/{phoc-r117-v2,phoc-r113-freeze,phoc-r96-baseline}`。
