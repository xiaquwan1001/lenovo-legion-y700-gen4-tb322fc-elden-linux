# Stevia !353：主机采集器逐帧 transform/尺寸/时间基准与准入复核（2026-12-31）

**主机侧采集器验证通过（5 帧，transform 依次 `0→1→2→3→0`，尺寸恒 `1904×3040`，时间戳同为 `CLOCK_MONOTONIC`）；selftest 32/32；同源校验 5/5 与 vk213 全链 QEMU J1–J4/Q-1..Q-3 PASS。发现并修复采集器默认 `--depth 2` 与协议冲突的既有负例（旧版 rc=7 `session already has a frame object`）；修复后默认 depth=1、显式 `--depth>1` rc=2 拒绝。旧固定 ROI 在旋转下仍是 raw 坐标、不随 transform 重映射。设备窗口未启动（未上机、未部署、未取租约、未熄屏、未外发、未推送、未代签）：缺「本人确认范围 + 另批设备窗口」授权，按任务停止条件原样停手。**

产物：[逐帧](artifacts/stevia-353-capture-20261231/frames.tsv) · [动作读回](artifacts/stevia-353-capture-20261231/actions.tsv) · [采集元数据](artifacts/stevia-353-capture-20261231/capture-meta.tsv) · [判定摘要](artifacts/stevia-353-capture-20261231/summary.txt) · [selftest](artifacts/stevia-353-capture-20261231/selftest.txt) · [negative depth>1](artifacts/stevia-353-capture-20261231/negative-depth2.txt) · [negative 旧默认 depth=2](artifacts/stevia-353-capture-20261231/negative-old-default.txt) · [输入哈希](artifacts/stevia-353-capture-20261231/inputs.sha256) · [同源校验](artifacts/stevia-353-capture-20261231/preflight.txt) · [QEMU 串口判据](artifacts/stevia-353-capture-20261231/qmp/serial-assert.txt) · [QEMU 摘要](artifacts/stevia-353-capture-20261231/qmp/summary.txt)。

## 1. 输入版本与改动

- Stevia A/C 沿用[动画主机报告](stevia-353-anim-20261230.md)的私有 workdir：A `9c260d41…`、C `cdacaa47…`；Phoc `0f2b6bd8…`（0.59.0-1），qemu-aarch64 10.2.1；A/C 两个 P1 主机任务 `t-20261230-09b403`、`t-20261230-f8e9de` 均已 `done/gate=pass`。本批只复核、未改写其样本；跨 scale 动画的共享致命负例沿用[原报告](stevia-353-xscale-20261230.md)「不放行跨 scale 动画设备」结论。
- 采集器改动（`phosh/scripts/tools/jitter-capture.c`，host 重建写入 `phosh/scripts/tools/jitter-capture`）：
  1. 协议规定同一 `ext_image_copy_capture_session_v1` 同时至多一个 frame。旧版默认 `--depth 2` 在 Phoc 实测 rc=7 `ext_image_copy_capture_session_v1#8: error 1: session already has a frame object`；改为默认 `depth=1`，`--depth` 只接受 1（>1 rc=2 拒绝，不连合成器）。
  2. `frames.tsv` 末尾增加逐帧 `transform`（`wl_output.transform` 枚举 0=normal、1=90、2=180、3=270），每帧 `w/h` 取该帧捕获时约束尺寸而非结束时全局值；约束更新（尺寸/格式变化）时等待在飞帧结束后重建 shm 池。
  3. `capture-meta.tsv` 增加 `pool_w/pool_h`、`frame_clock=CLOCK_MONOTONIC`、`presentation_time_source=ext_image_copy_capture_frame_v1.presentation_time`。
- 新增主机验证脚本 `phosh/stevia/scripts/stevia-353/capture-verify.py`。它只启动隔离 headless Phoc（`WLR_BACKENDS=headless`、pixman、私有 XDG/HOME/D-Bus）并连接采集器，不访问真机。
- 完整输入哈希见 [inputs.sha256](artifacts/stevia-353-capture-20261231/inputs.sha256)。

## 2. 复现命令

```bash
set -euo pipefail
s=phosh/stevia/scripts/stevia-353
w=$PWD/kernel/cache/build/stevia-353-20261229   # 复跑换新目录；A/C/phoc 准备见 host 报告
phosh/scripts/build-jitter-capture.sh --host

out=$w/capture-verify-$(date -u +%Y%m%dT%H%M%SZ)   # 必须不存在
python3 "$s/capture-verify.py" "$w" "$out"
cat "$out/summary.txt" "$out/capture/frames.tsv"

# 同源校验 + 独立 QEMU 全链（新目录，不用旧判据）
pout=$w/preflight-$(date -u +%Y%m%dT%H%M%SZ)
deb=$PWD/kernel/cache/build/grub-arm64/grub-efi-arm64-bin_2.14-2ubuntu1_arm64.deb
if test -f "$deb"; then export URL="file://$deb"; fi
"$s/preflight.sh" "$w" "$pout" device/out/boot-elden-vk213.manifest device/out/initramfs-slim.cpio.gz
```

采集器负例复现（旧版来自 `git show HEAD:phosh/scripts/tools/jitter-capture.c` 临时编译，仅用于对照）：

- 旧默认 `--depth 2`：`rc=7`，`session already has a frame object`，`frames.tsv` 只有表头（见 [negative-old-default.txt](artifacts/stevia-353-capture-20261231/negative-old-default.txt)）。
- 新版 `--depth 2`：`rc=2`，`--depth 只支持 1…`，未创建连接/未写帧（见 [negative-depth2.txt](artifacts/stevia-353-capture-20261231/negative-depth2.txt)）。

## 3. 逐组结果

### 3.1 旋转采集器（隔离 headless 合成输出，非实体面板）

| 帧 idx | transform | w×h | ROI 列 | t_req | t_present | t_ready | 说明 |
|---|---|---|---|---|---|---|---|
| 0 | 0 | 1904×3040 | 100,200,300,400 | 47960.275072 | 47960.275814 | 47960.284157 | 初始 frame |
| 1 | 1 | 1904×3040 | 100,200,300,400 | 47960.285432 | 47961.502101 | 47961.507316 | 动作 `90`（host monotonic 47961.490878 读回 90）后 11.2 ms |
| 2 | 2 | 1904×3040 | 100,200,300,400 | 47961.508594 | 47962.553038 | 47962.558181 | 动作 `180` 后 |
| 3 | 3 | 1904×3040 | 100,200,300,400 | 47962.559457 | 47963.600331 | 47963.605468 | 动作 `270` 后 |
| 4 | 0 | 1904×3040 | 100,200,300,400 | 47963.606706 | 47964.650592 | 47964.655760 | 动作 `normal` 后 |

- 逐帧 `w/h` 均为 `1904×3040`，`format=xrgb8888`；`capture-meta.tsv` 记录 `depth=1`、`pool_w=1904`、`pool_h=3040`、`frame_clock=CLOCK_MONOTONIC`。
- 时间基准核对：`t_req/t_ready` 与 `capture-meta.tsv` 的 `t_start_mono/t_end_mono` 为同一 `CLOCK_MONOTONIC`；`t_present` 与它们同一数量级且每帧满足 `t_req-0.05 ≤ t_present ≤ t_ready+0.05`，5 帧单调；`t_present` 相对 host 侧 `wlr-randr` 动作时刻可见 8–11 ms 量级延迟（含命令调度与合成）。
- **ROI 边界**：`--roi 100,200,300,400` 在所有 transform 下原样写入 `roi_xywh`，采集器不做 `wl_output_transform` 重映射。旋转后同样的 raw buffer 矩形对应不同逻辑区域，因此旧固定 ROI **不能直接跨旋转沿用**；设备窗口须用全帧指纹/抽帧，或按逐帧 `transform` 重新映射 ROI。
- 本组为 headless pixman 合成输出采样，只证明协议字段、缓冲尺寸和单调时间记录正确；**不代表**实体面板每帧呈现、无闪烁或用户可见延迟。

### 3.2 同源校验与全链 QEMU

| 检查 | 结果 |
|---|---|
| `preflight.sh` 5 项输入哈希 | 5/5 `OK`；gschemas A/C 相同（`3b782f27…`）；A/C 22 个直接依赖一致；均为 AArch64，版本 0.59.0 |
| vk213 QEMU（`--menu-qmp --arm positive`） | `j1_linux_version=1 j2_efi=1 j3_init=1 j4_fbcon=1`；Q-1 菜单就绪、Q-2 高亮、Q-3 positive PASS；`host_control=PASS device=NOT_TESTED` |
| 采集器自检 | `selftest: PASS (32 passed, 0 failed)` |

## 4. 未证实项与设备窗口停止记录

- **未上机**：任务前置「本人确认范围 + 另批设备窗口」在 taskboard/简报与现有记录中均无授权条目；按「缺授权或互斥即停」未执行 `device-ctl who`、未取设备租约/项目锁、未改设备任何状态。设备清单 `dev-lease devices --json` 只读显示 `y700` 为 `free`，但空闲不等于授权。
- 因此本轮**没有**设备侧数据：动作→遮罩撤下→首个稳定正确画面时延、错向帧数、漏采、超时、采集开/关配对扰动、A/C 交错矩阵、恢复读回、熄屏 `Off/4` 与释放租约证据均未测量，不能写成通过。
- 采集器约束更新（buffer 尺寸/格式变化时重建池）路径已写入代码，但本主机 headless 输出只有单一固定 mode，旋转/scale 不改变 buffer_size；该重建路径**未触发、未证实**，需后续在有尺寸变化的场景单独验证。
- 旧 ROI 跨旋转的逻辑映射未用非黑内容逐像素核对；本轮只证实 raw 坐标保持不变、逐帧 transform 已可记录。实体面板呈现与服务端每帧归因仍不在主机结果内。
- 跨 scale 动画交叠的 A/C 共有致命负例仍按[跨 scale 报告](stevia-353-xscale-20261230.md)处理，不因本轮主机准入复核而放行；B 未上机；未外发、未推送、未代签、未永久部署。
