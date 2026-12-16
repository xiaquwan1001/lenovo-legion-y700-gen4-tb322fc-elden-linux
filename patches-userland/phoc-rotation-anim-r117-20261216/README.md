# phoc 旋转过渡动画（纯 wlroots render_pass 快照）— r117 修订 + 设备窗验收

报告：`reports/t136-rot-anim-device-r117-20261216.md`
基座：`/tmp/t136-phoc-src` @ `5f666ae5`（phoc 0.59.0 + t125/t132 本地补丁 + r113 freeze 档 0001–0003）。
上一版草案：`patches-userland/phoc-rotation-anim-r116-20261216/0001-output-rotation-animation-render-pass.patch`
（sha256 `8a6d85a13f273c810fa94609c5a57e359a71f45e2bcefbea57117c8552187488`，11222 B，未上机）。

## 本目录文件

| 文件 | 说明 | sha256 |
|---|---|---|
| `0001-output-rotation-animation-render-pass.patch` | **完整补丁**（相对基座 `5f666ae5`，含 r116 全部内容 + 本次修订，11371 B，345 行） | `df6607b598bd997b675bb8650645030128bea2166152ffec8b61f9f38988d7b9` |
| `delta-vs-r116-0001.patch` | r116 草案 → 本修订的 3 行差异（unified diff of patch files） | `4de84a8fc338afcee79ac349bb53c7624acd4b301ba2bd06db3223005161c983` |

`git apply --check` rc=0（基座 `/tmp/t136-phoc-src`）；aarch64 交叉 `-fsyntax-only`（同 r116 flags，含
`-Wall -Wshadow -Wstrict-prototypes -Werror=* …`）rc=0，仅既有 `src/input-popup.h:45` `-Wredundant-decls` 一条。

## 本次修订（3 处，r117 lane B 上机失败后定位）

r116 草案的 `phoc_output_snapshot_scene()` 对快照 buffer 用了 `wlr_buffer_unlock()`，上机第 2 次旋转即：

```
phoc: types/buffer/buffer.c:65: wlr_buffer_unlock: Assertion `buffer->n_locks > 0' failed.
```

原因（wlroots 0.20.2 源码）：`wlr_allocator_create_buffer()` 走 `wlr_buffer_init()`，**n_locks = 0**，
调用者持有的是「drop」而非「lock」；`wlr_renderer_begin_buffer_pass()` 加锁、`wlr_render_pass_submit()`
解锁后归零，`wlr_texture_from_buffer()` 再加锁（+1），草案随即 `wlr_buffer_unlock()`（-1）归零并释放，
动画结束 `wlr_texture_destroy()` 再 `wlr_buffer_unlock()` 即触发断言（`types/buffer/buffer.c:65`）。
两条错误路径（pass 创建失败 / submit 失败）也在 n_locks=0 时 unlock。

修法（与 wlroots `wlr_texture_from_dmabuf()` 的 `dmabuf_buffer_drop()` 同型）：3 处
`wlr_buffer_unlock (buffer)` → `wlr_buffer_drop (buffer)`（第 1 处附 2 行注释说明契约）。
`phoc_output_draw_rotation()` 里的 `wlr_buffer_unlock()` **不动**——那 3 处用于 `wlr_swapchain_acquire()`
返回的已加锁 buffer，与 `phoc_output_draw()` 正常路径同型。

## 构建（aarch64，0 新告警；耗时 95.2 s）

```sh
sudo -n /usr/local/sbin/elden-chroot-build \
  /home/xuqianhui/y700-elden/out/t136-rot-anim-r117-20261216/phoc-src \
  --name t136-rotation-anim-r117 \
  --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- \
  -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false \
  -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled
```

- 编译器：chroot `/opt/elden/arm64-sid` 内 `aarch64-linux-gnu-gcc-16`（Debian sid，gcc-16）；meson + ninja 1.13.2，715 targets。
- 产物：`out/t136-rot-anim-r117-20261216/phoc-r117-anim`，843464 B，
  构建树原件 sha256 `ba785f0848e1412f8d1387eec4e30fa90c5b0b709b0809f4a260fa4da76af241`，
  `patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059'` 后（上机件）sha256
  **`2533c1f225b33b5270b5d4d0b8647784efc4b748daaceaded117143c184b6bf8`**。
- 同一源码两次构建得到相同 sha（`ba785f08…`），可复现。

## 设备窗结果（2026-12-16 19:46–20:11 CST）

- 上机：`scripts/phoc-install.sh --install`（divert `elden-phoc-059-override` + `apt-mark hold phoc` 在位），
  `systemctl stop greetd; sleep 3; systemctl start greetd`。
- **10 次旋转**（90/270/90/180/normal ×2）跨 **~9.7 min**：`dmesg hangcheck`=0、`recover_worker`=0、
  `journalctl _COMM=phoc` "GPU reset"=0、"Timeout (3000ms)"=0、`Atomic commit failed` 计数不增、
  `phoc=1 phosh=1`、`systemctl --failed`=0、无新 core；60 张 `grim` 截图全非黑。
- 当前在役 = 新件 `2533c1f2…`；稳态画面方向正确；中间帧可见（旧帧倒置/侧向，视觉可接受性待目视，见报告 §5）。

## 回滚（任一异常立即执行；已实际演练过一次）

```sh
# 回 r113 freeze 档（设备上已有 /tmp/phoc-r113-freeze = 8e8b7219…）
ssh root@192.168.7.1 'sh /tmp/phoc-install-r117.sh --install /tmp/phoc-r113-freeze; \
  systemctl stop greetd; sleep 3; systemctl start greetd'
# 或回 r96 基线
ssh root@192.168.7.1 'sh /tmp/phoc-install-r117.sh --install /root/phoc-current-r96; \
  systemctl stop greetd; sleep 3; systemctl start greetd'
```

主机侧备份：`out/t136-rot-anim-r117-20261216/backup/phoc-r113-freeze`（`8e8b7219…`）、
`…/backup/phoc-r96-baseline`（`ac514cf3…`）。

## 来源与许可证

同 r116（`patches-userland/phoc-rotation-anim-r116-20261216/README.md`）：思路来自
`alex-kish/begonia-droidian` `patches/phoc/0001..0005`（该仓无 LICENSE 文件 ⇒ 按 phoc 的 GPL-3.0-or-later 同源处理）
与 phoc MR !619（已并入 0.59 的 layout transaction + shield 框架）；`snapshot_scene()` / `draw_rotation()` 本地新写。
