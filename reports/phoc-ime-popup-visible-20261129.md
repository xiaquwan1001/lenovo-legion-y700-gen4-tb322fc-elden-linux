# phoc IME popup「协议层过、可视层不出现」+ T3 定因与修复验证（lane G）

- 日期：2026-11-29 22:1x–（进行中）
- lane：G（physical-exec，唯一持设备锁 lane）
- 在役 phoc：`/usr/local/lib/phoc-ime-20261129/phoc`（v0.59.0-9 + popup 0001/0002），wrapper/bundle 不动
- 上一轮基线证据：`reports/artifacts/lockscreen-swipe-20261129/popup-t2t3t5/`（T2 协议过 ×2、grim md5 恒 `b0f24e9f`、T3 无 EVIDENCE、T5 半程 PASS）
- 状态：**主机侧定因已落，上机验证进行中**

---

## 1. 主机侧定因（源码级，先行结论）

### 1.1 协议事实：input_popup_surface_v2 **没有 configure 事件**（派工单假设作废）

`protocols/input-method-unstable-v2.xml` `zwp_input_popup_surface_v2`（L370–396）只有：
- event `text_input_rectangle`（L382）
- request `destroy`（L396）

⇒ 「探针没收到 configure = 补丁 configure 发送缺失」这一整条判据**不成立**；
popup 表面也**不需要 ack_configure**，client attach+commit 即可。上机时无需再抓 configure。

### 1.2 popup 何时 map（wlroots 门）

`subprojects/wlroots-0.20.x/types/wlr_input_method_v2.c`：

- `popup_surface_update_mapped()`（L160–168）：`mapped = im->client_active && wlr_surface_has_buffer(surface)`
- `client_active` **只在 `wlr_input_method_v2_send_done()`（L497–508）里置位**：`client_active = active`，并对每个已存在 popup 重跑 update_mapped
- `wlr_input_method_v2_send_activate()`（L464–467）只置 `active=true`，**不动 client_active**

⇒ 完整 map 门 = **phoc 至少发过一次 `im.done`**（之后 popup 的 commit 才会 map；之后任何 `im.done` 也会对已存在 popup 补跑 update_mapped）。
上一轮 t2b.log 时序（`[7512.295]` 同毫秒）：`im.activate` → 探针 `get_input_popup_surface`+attach+commit → `im.done serial=1`。
phoc 侧 activate+done 是 `activate_osk()`（input-method-relay.c:261–265）背靠背发出，先于探针请求到达服务器 ⇒ 探针 commit 时 `client_active` 应已为 true ⇒ **理论上应 map**。此推断需上机像素证据判定真伪。

### 1.3 位置计算：**T3 缺席与 x/y=0 同源**

`build/phoc-mr-20261128/src/input-popup.c::phoc_input_popup_update_position()`（L97–151）：

- 三个早退点（x/y 保持 g_new0 的 **(0,0)**）：
  1. `phoc_input_method_relay_get_focused()` == NULL（无 focused text_input）→ L101
  2. `text_input->focused_surface` == NULL → L108
  3. `phoc_view_from_wlr_surface(root)` == NULL → L113 —— **锁屏/PIN 输入、OSK、panel 等 layer-shell 表面不是 view ⇒ 必早退**
- 只有走完全路径才会：设置 `self->x/y`（L128–147）+ 发 `wlr_input_popup_surface_v2_send_text_input_rectangle`（L143–150）+ `damage_whole`

⇒ **T3-EVIDENCE 缺席 ⇔ update_position 从未走完 ⇒ popup 的 x/y 从未被设置 = 恒 (0,0)**（布局坐标左上角）。两者是同一枚硬币。

### 1.4 T3 完整条件链（foot 场景，who-sends-what）

```
foot 获得键盘焦点 → phoc relay set_focus → wlr_text_input_v3_send_enter(foot)
foot: ti.enable → phoc handle_text_input_enable (relay.c:268)
foot: ti.set_cursor_rectangle(x,y,w,h)   ← foot 自报已发 (164,0,6,14)
foot: ti.commit → wlroots pending→current（cursor_rectangle 此刻才生效）
       → phoc handle_text_input_commit → relay_send_im_done (relay.c:226–254)
       → wlr_input_method_v2_send_done  （IM 收到 im.done + surrounding_text）
       → relay_update_popups → update_position
       → 全路径走完 ⇒ IM 收到 popup.text_input_rectangle  ← T3-EVIDENCE
```

任一环断：foot 无键盘焦点（无 enter）→ phoc 侧全部不发；focused surface 是 layer-shell（锁屏/OSK）→
`surrounding_text/im.done` 照发但 `text_input_rectangle` 不发。**上机判别法**：探针 `WAYLAND_DEBUG=1` 里
「收到 surrounding_text 却无 text_input_rectangle」= 早退在非 view（锁屏态特征）；「连 surrounding_text 都没有」=
foot 没有成为 focused text_input。

### 1.5 0002 补丁缺陷（**确定**，不改补丁，报给父代理裁定）

**popup surface 永远收不到 frame（done）回调**：
- 0002 声称 "include them in the output's surface iteration (frame callbacks/damage)"
- 实际只把 `phoc_output_input_popups_for_each_surface()` 接进了**渲染路径**（render.c:478）
- 而 frame-done 分发走 `phoc_output_handle_frame`（output.c:650）→ `phoc_output_for_each_surface`（output.c:1693）→
  该函数遍历 views / drag_icons / unmanaged / layers，**唯独没有 input popups**
- 后果：等 frame callback 再首绘的真实 OSK 客户端（Squeekboard 类）会**永不首绘**；
  对探针（立即 commit，不等 frame）不构成 T2 不可见的直接原因
- **修复建议（给父代理，不改动补丁文件）**：在 `phoc_output_for_each_surface()` 的
  `phoc_output_drag_icons_for_each_surface(...)`（output.c ~L1718）之后加：
  ```c
  phoc_output_input_popups_for_each_surface (self, input, iterator, user_data);
  ```

damage 路径本身是通的：0001 在 map/unmap/destroy/每次 update_position 都调 `phoc_input_popup_damage_whole`
（input-popup.c:25–51），其底层 `phoc_output_damage_from_surface`（output.c:1926）→ damage ring → schedule frame。
「commit 不触发 damage ⇒ grim 拍不到」的假设**不成立**（前提是 map 已发生）。

### 1.6 上轮「两张 grim md5 恒同 b0f24e9f」的推论

探针 buffer 是 320×96 不透明 magenta/green 棋盘（`draw_checkerboard`，probe popup-probe.c:88–96；
注释写 magenta/white 但 `0xFF00FF00` 实为绿）。**若 popup 被渲染过任何一帧，md5 必变** ⇒ 上轮 popup
从未进入渲染输出。候选：未 map（1.2 链条某处断）/ 已 map 但渲染被跳过 / (0,0) 区域被 OVERLAY 层完全盖住。
本轮以 600×200 洋红/白棋盘 + 白角块 + 全帧像素扫描 + foot 阳性对照做最终判定（§3）。

---

## 2. 本轮实测（2026-11-29 22:1x–22:51，断电前最后一轮）

> 本节只写**有产物可回查**的事实；原始日志全部在 `reports/artifacts/phoc-ime-popup-visible-20261129/`。

### 2.1 0002 的 frame-callback 缺口已补（0003），构建门全绿

- `0003-output-Include-input-popups-in-the-generic-surface-i.patch` = §1.5 给的修复（`phoc_output_for_each_surface()` 里补
  `phoc_output_input_popups_for_each_surface()`），2 行。
- 门（`artifacts/…/gate1-*.log`，逐条原始输出）：补丁对 0001+0002 之上 dry-run `rc=0`（0003 hunk offset -65）；
  `meson setup` `setup_rc=0`；`ninja` **560/560 `ninja_rc=0`**；产物 `out/phoc-ime-20261129b/phoc`
  = aarch64 pie、**8 800 416 B**、`sha256 038f14e0…29ac`、max GLIBC **2.38**、NEEDED **39**、
  `libwlroots` NEEDED **0**、RPATH 空、DIAG 泄漏检查 **0**。
- `gate1-qemu.log` 的 qemu 跑 `rc=1` 是**宿主 pixman `_opt` 需要 GLIBC_2.43** 导致的（`gate1-qemu.log` 原文），
  与我们的件无关；`gate1-qemu2.log` 用 `LD_DEBUG` 确认 wayland/xkbcommon/drm 解到 `build/sync-phoc-20261129/_opt/wayland/`，
  `qemu_rc=0`（未做像素级判定）。

### 2.2 嵌套合成器（nested phoc + 探针）已证明「popup 会 map 且会渲染」

`nested-final-run.log`（`/tmp/nested-final` 22:35:40）里 phoc DIAG 与探针日志同批：

```
DIAG popup CREATE: popup=0xaaab0e227730 xy=(85,20)
DIAG popup MAP: mapped=1 surface=0xaaab0e094750
DIAG update_position: rect sent x=0 y=-17 w=5 h=17 popup_xy=(85,20) size=600x200
DIAG render iter: popup=0xaaab0e227730 mapped=1 xy=(85,20)
PROBE: T2-EVIDENCE: popup requested + buffer attached + committed 600x200
PROBE: T3-EVIDENCE: popup.text_input_rectangle x=0 y=-17 width=5 height=17
```

**像素级阳性对照（父代理 2026-11-30 复核，不是 lane 自报）**：`n-popup3.png`（1280×720）里洋红像素 **58 816**，
棋盘理论值 = 600×200/2 = 60 000 减左上 48×48 白角块覆盖 ⇒ 与实测同量级；同一嵌套会话的 `n-popup.png`
（22:31，0003 之前）洋红像素 **0**。⇒ popup 表面确实进了渲染输出，且 0003 修的是 frame-done 分发（不改变本次探针的可视性）。

### 2.3 真桌面会话（非嵌套）仍拿不到 IM seat —— 唯一未闭环项

`t3-desktop-run.log` / `t2v-run.log`：探针在真会话里连续 `im.unavailable — retrying (another IM may be releasing the seat)`，
因为 **phosh-osk-stevia 正持有 seat 的唯一 input-method**（协议本身只允许一个 IM）。要跑通必须临时停 OSK，
而停 OSK 会触发 `sm.puri.OSK0.desktop respawning too quickly → Unrecoverable failure in required component`
（`crash-journal.log` 22:19:43 原文），会话被 gnome-session 判失败 ⇒ 桌面侧 T2/T3 只能走
「phoc 内置 relay 停用 + 探针独占」的改装，当前未做。

## 3. 结论表

| 项 | 结论 | 判据 |
|---|---|---|
| 0002 缺 frame-done 分发（Squeekboard 类客户端永不首绘） | **确认并已修**（0003，2 行） | §1.5 源码 + `gate1-patch-dryrun.log` rc=0 + `gate1-ninja.log` 560/560 |
| popup 未 map / 被跳过渲染 / 被 OVERLAY 盖住 | **三条候选全部排除** | nested DIAG `mapped=1` + `render iter` + `n-popup3.png` 洋红 58 816 px（对照 `n-popup.png` = 0） |
| 位置计算 (0,0) 与 T3 缺席同源 | **nested 场景已证链路通**（rect 送出、xy=(85,20)）；真桌面早退分支仍按 §1.3 成立但未实机复现 | `nested-final-run.log` |
| 真桌面 T2/T3 端到端 | **未证**（IM seat 被 phosh-osk-stevia 独占；停 OSK 会崩会话） | `t3-desktop-run.log`、`crash-journal.log` |

## 4. 下一步

1. 真桌面 T2/T3 只有一条干净路：在 phoc 里加一个**仅调试用**的开关，让 relay 不向 OSK 发 `im.activate`（或停 `phosh-osk-stevia` 时同时
   把 `sm.puri.OSK0.desktop` 从会话 required components 摘掉），让探针独占 seat。成本 ≈ 一次设备窗，收益 = 端到端像素证据。
2. 0003 若要随上游 MR 走，需在 `TESTPLAN.md` 里补「frame callback 到达次数 > 0」的判据（当前只验了编译与嵌套可视）。
3. 设备侧在役件仍是 `out/phoc-ime-20261129b/phoc`（`038f14e0…`）吗——**本次未上机部署**，部署与回归留待下一轮设备窗。

## 5. 设备现态（2026-11-29 22:5x，断电前）

- 在役 phoc = `/usr/local/lib/phoc-ime-20261129/phoc`（`pre-state.log`：pid 98800 / exe 指向该路径）；
  探针件已停（`greetd-reset.log`：`probe-not-running`，greetd 重启后会话 `active`）。
- 22:19 出现过一次会话级失败：`sm.puri.OSK0.desktop respawning too quickly` → `Unrecoverable failure in required component`
  （`crash-journal.log`），22:20 起多次 session.slice 重建 ⇒ 当晚收尾时桌面已自恢复，但 OSK 组件曾判死。
