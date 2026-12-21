## #895 触摸注入坐标漏了 Transform 270 的 x 轴镜像 ⇒「Firefox 不响应触摸」是假象

**症状（2026-12-10 第七十三轮 → 第七十四轮查清）**

`scripts/osk-retrigger-probe.sh` 的 uinput 注入在 `gnome-text-editor`（tap ⇒ OSK 弹起）与 `yelp`（tap ⇒ 点开链接）上"有效"，
但**Firefox 上怎么点都没反应**：tap 地址栏 / 内容区 / 汉堡菜单、触摸拖拽，三次 `grim` 的 sha256 完全相同；键盘（`wtype`）正常。
据此上一轮把方向指向「Firefox 不处理 wl_touch / XWayland / 系统包不齐」，差点开成产品侧工单。

**真因：`lg2ph()` 少了镜像**

- 屏幕 `DSI-1`：`1904x3040 @ Transform 270, Scale 3` ⇒ 逻辑 1013x634。
- 正确映射：`lx = nat_y / scale`、`ly = (NAT_W - nat_x) / scale`（`NAT_W=1904`）。
- 旧代码：`nat = (ly·scale, lx·scale)` —— 轴互换对了，**镜像漏了** ⇒ 点屏幕顶部实际落到接近底部：
  `ly=30 → nat_x=90 → 实际 ly=(1904-90)/3=605`；`ly=600 → nat_x=1800 → 实际 ly=35`。

**取证（决定性，一根命令）**

`WAYLAND_DEBUG=1 firefox …` + 注入 tap ⇒ Firefox 日志里 `-> wl_seat#N.get_touch` 与 `wl_touch#N.down(…, wl_surface#72, …, 499.83, 282.34)` + `up` 都在
⇒ phoc 确实把触摸发给了 Firefox。再用自建标定页（`scripts/touch-probe.html`，把事件计数与 client 坐标画在屏上）：
tap 后 `pointerdown/touchstart/mousedown/click/touchend` 全部 +1、`ptype=touch`、拖拽能滚动、tap 地址栏能聚焦并弹出 OSK
⇒ **Firefox 侧完全正常**，报告 = `reports/firefox-touch-injection-r74-20261210.md`。

**为什么上一轮没识别出来**

- 编辑器/yelp 的落点都是**屏幕中部**：镜像后仍在文本区（0.45h ↔ 0.55h），看不出来；
- Firefox 当时停在**会话恢复失败页**，中部是死文字区；目标是地址栏/菜单的两次全被镜像到屏底手势区；
- 判据用「截图 sha 不变」——没落到可交互元素时 sha 当然不变，这条判据分辨不出「没送到」与「送到了但不是可交互区」。

**处置**

- `probe_geometry()` 解析 `wlr-randr` 的 `Transform:`；`lg2ph()/ph2lg()` 按 transform 分派；`--selftest` 加三点锚点 + 往返 + 阴性对照（漏镜像的旧式子在 ly=600 偏 1696 px）。
- 新增可复用标定页 `scripts/touch-probe.html`（页面自报 client 坐标，任何客户端都能这样反推映射，不需要 OCR）。
- 受影响的旧结论口径：r73 三面（A/B/C）里那条「上滑拖拽」实际执行的是**向下拖**（方向被镜像），判据（`sm.puri.OSK0 Visible` 采样）不受影响。

**预防**

- **先标定再跑场景**：触摸/指针注入的第一条命令永远是标定——注入 3 个不同 native 点，用探针页/客户端日志读出真实落点，写进脚本 selftest。
- **「截图 sha 不变」不是「输入没送到」的证据**：它只能说明「没有视觉变化」；要证实投递面必须看**客户端侧**的协议日志（`WAYLAND_DEBUG=1`）或 `libinput debug-events`。
- **Transform/Scale 三件事一起算**：轴互换 + 镜像 + 缩放；只验一个中点会同时漏掉镜像与方向。

**收口（2026-12-11 r78 lane B，`scripts/touch-calib.sh` + `reports/t127-e5-calibration-r78-20261211.md`）**

- 实测法：`mobi.phosh.Phoc.DebugControl.TouchPoints=true` 让 phoc 把触点画在屏上 → `uinput-touch long-press X Y 4000` → `grim` 连拍 → 解 60×60 色块 bbox 中心 = 真实物理落点（不需人眼）。
- 三点读数（逻辑 → 物理 bbox 中心）：(150,150)→(147.5,1750.5) / (450,160)→(159.5,1450.5) / (160,400)→(399.5,1738.5)。
- 判定：**`t==270` 支是镜像错支**；两条分支合并为一条 `inject_x = mode_w − scale·ly, inject_y = scale·lx`（即旧 `t==90` 式）。残差 = 阳性 6.0/4.0/6.0 px vs 阴性（镜像写反）4343/3721/3819 px ⇒ **判别比 620×**。
- 影响面：`scripts/device-ctl` 的 `touch_native()` 不再「猜」——非 Transform 270 直接报错；历史用 `device-ctl tap` 得出的落点结论（含 `#755`）按新式打折重算。
- 残余：`uinput-touch` 默认 `VS_H=3042` vs 实帧 3040（2 px，含在 4–6 px 残差内）；触点圆渲染偏置 ~1–3 px；改显示配置必须重跑 `touch-calib.sh --run`。
