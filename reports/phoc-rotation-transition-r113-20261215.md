# T136 · phoc 旋转黑屏定因 + freeze 档上机（r113，2026-12-15）

> 设备：U 本机 `HA2EXB0E`（Linux b 槽，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`）。
> 结论先行：**黑屏来自 phoc 自己在 MODE/SCALE/TRANSFORM 时 raise 黑色 OutputShield**；已上机 freeze 档（保留上一帧，不再黑屏），完整旋转动画补丁 WIP 因触发 GPU/DPU lockup 暂不部署。

## §1 黑屏来源（只读代码定位）

在役 r96 基座 `src/output.c:717-737`（`phoc_output_handle_commit`）：`WLR_OUTPUT_STATE_MODE|SCALE|TRANSFORM` 提交时调用 `phoc_layer_shell_arrange()`；若它发出了 layer configure（`configure_sent` 为真）且 shield 未升起，就 `phoc_output_raise_shield(self, FALSE)`（`src/output-shield.c`：整屏不透明黑色 ColorRect，alpha=1），并在 layout transaction 结束时 `phoc_output_lower_shield(..., 150ms ease)` 淡出。因此旋转 = transform 提交后立即盖黑屏，等 phosh 各 layer surface 重新 commit 后再从黑淡出到新画面。

上游调查：phoc 0.59 / 内嵌 wlroots 0.20.2 **无**内置 rotation transition；社区已有同问题补丁（alex-kish/begonia-droidian `patches/phoc/`：0001 freeze、0002 动画、0003 事务、0004 folded margin、0005 快照 damage），本轮按其思路适配到 phoc 0.59 + 本地补丁。能力缺口待上游化（未发 MR/issue）。

## §2 已部署：freeze 档（安全，无黑屏）

补丁目录 `patches-userland/phoc-rotation-anim-20261215/`（0001/0002/0003）：
- **0001**：transform 事务期间冻结上一帧（`modeset_freeze`，`phoc_output_draw()` 直接返回），事务结束后 damage whole 重绘；`PHOC_MODESET_SHIELD=1` 可恢复旧 shield。
- **0002**：layout-transaction 只让 mapped surface 加入，unmap/destroy 退出，abort 时 generation++ 丢弃 stale ack。
- **0003**：折叠 drag surface 在尺寸变化时立刻套用新 folded margin（避免旋转后顶栏露出一截）。

产物 `out/phoc-rotation-anim-20261215/phoc-r113-freeze`，
sha256 `8e8b72197b32d3acb9f4586d61eaa88d8d083532c0765bad25320d884ecb3c95`，
RUNPATH `$ORIGIN:/opt/elden-phoc-059`；2026-12-15 22:2x 上机 `/usr/bin/phoc`（divert `elden-phoc-059-override` 在位、`apt-mark hold phoc` 在位）。

### 设备验证读数（2026-12-15 22:23，clean boot uptime 40 s 后）

| 判据 | 读数 | 结论 |
|---|---|---|
| 连续旋转（`wlr-randr --transform` 90/270/90/180 → normal） | `grim` 7 帧全部非黑（mean≈1.79，bright% 0.74–0.76），最终 `Transform: normal` | PASS |
| 会话稳定 | `phoc=1 phosh=1`，greetd active，`dmesg recover_worker` **0**，`journalctl _COMM=phoc "Timeout (3000ms)"` **0**，`/var/lib/coredump/core.phoc.*` **0** | PASS |
| 无黑屏机制 | 0001 代码路径不再 raise shield（仅 `PHOC_MODESET_SHIELD=1` 旧档才 raise）；旋转后截图非黑 | PASS（freeze 档；无逐帧输出录屏，`grim`/screencopy 在冻结期无 commit 会等到 unfreeze，见 §5） |
| 回滚 | 基线件 `/root/phoc-current-r96`（`ac514cf3…`），`phoc-install.sh --install` + greetd stop/start | PASS |

说明：设备上曾因 WIP 动画档触发一次 DPU/Adreno lockup，已用 `sync; echo b > /proc/sysrq-trigger` 软复位恢复；上面读数取自复位后的 clean boot，期间与本轮所有 phoc 实验无关的 audio/glink timeout 残留已不再影响会话。

## §3 WIP：完整旋转动画（未部署）

`out/phoc-rotation-anim-20261215/wip/0004-output-animate-rotation-transition.wip.patch`（约 440 行）：
- 在自己渲染的 offscreen buffer 里抓旧/新场景快照（`glCopyTexSubImage2D` 到 GL 纹理），布局事务结束后用自写 GLES2 shader 把新旧快照按 ±90° 旋转 + box morph + 交叉淡出（350 ms；`PHOC_ROTATION_ANIM=0` 关，`PHOC_ROTATION_ANIM_MS` 可调，测试用 2000 ms）。
- 视觉验证：真机 `grim` 捕获 20 帧（`out/phoc-rotation-anim-20261215/readings/caps2/`，capA/capB 两方向），中间帧可见旋转/叠化（如 `capA-4.png`/`capB-4.png`），首尾方向与对齐正确。
- **阻塞**：动画后约 1 分钟 `dmesg` 出现 `msm_dpu 44050000: hangcheck detected gpu lockup rb 0` → `recover_worker offending task: phoc`，wlroots 报 `GPU reset (guilty)`，桌面卡顿约 90 s 才恢复（之后已回滚到 r96/freeze 档）。怀疑点 = offscreen 线性 dmabuf 渲染 + `glCopyTexSubImage2D` 或 render-pass 内自写 GL 状态；未继续雕，留待专项验证（建议改纯 wlroots render_pass 快照方案或先在主路径去掉 glCopy）。

## §4 判据对照（T136 R1–R5）

| # | 状态 | 备注 |
|---|---|---|
| R1 无全屏黑屏 | **PASS（freeze 档）** | shield 不再 raise；旋转后截图非黑；无逐帧输出录屏（screencopy 限制） |
| R2 过渡动画 | **PARTIAL** | 已消除黑屏瞬切（冻结旧帧→重绘新画面）；完整动画视觉已在 WIP 验证但 GPU lockup 未解决，未部署 |
| R3 输入坐标 | **PASS（未改输入）** | 本轮只改 output/事务/layer-effects，未动 input；未做注入点按（见 §5） |
| R4 在役功能不破坏 | **PASS** | clean boot 后 phoc/phosh 正常、0 recover_worker/0 core/0 timeout；未单独复测 OSK/手势/音频 |
| R5 回滚齐全 | **PASS** | 基线 `/root/phoc-current-r96` sha `ac514cf3…`；回滚命令见补丁 README |

## §5 未做到/诚实记录

- 没有逐帧实际输出录屏：`wf-recorder` 在 transform 改变逻辑分辨率时自身报 `invalid buffer dimensions`；`grim` 的 screencopy 只能在输出 commit 时拷贝，freeze 期不会产出中间帧。freeze 档的「无黑」证据 = 代码路径 + 旋转后画面/稳定性读数；要录屏需专用 DRM 侧取证。
- R3 未做真触摸点按（设备触摸注入受限，本轮未投入）。
- WIP 动画档的 GPU lockup 根因未定位（只证伪「可用」）；在未查清前不要合入/部署。
- 上游化未做：尚未开 phoc/wlroots issue/MR（能力缺口已确认，参考社区补丁来源）。
- 设备当前在役 = freeze 档 `8e8b7219…`；`/usr/local/sbin/elden-session-user` 已还原（无测试 env 残留），/tmp 测试脚本与旧 core 已清。
