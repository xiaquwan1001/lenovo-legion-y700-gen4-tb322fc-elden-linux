# 前摄取帧判据门（r78 lane E，2026-12-11）

> 目标：把「前摄能不能出图」变成可复跑读数（r76 只把 gc08a8 profile 写进 `scripts/camera-frame-gate.sh`，未上机跑过）。
> 结果：**两轮独立复跑均取到真帧，判据门 PASS**。
> 复现：`timeout -k 60 3000 scripts/camera-frame-gate.sh --check --sensor gc08a8`（两轮之间先按 §3 复位链路）。

## 1 实际链路（media graph 设备实测，本轮 `media-ctl -d /dev/media0 -p`，内核 7.4.0-rc6-debug-vk189）

整份枚举存：`out/camera-front-r78/media0-topology-r78.txt`（设备侧 `/tmp/media0-topology-r78.txt`）。
v4l-subdev 编号为**本轮实测**（r76 报告里的编号仅作线索，未引用）：

```
gc08a8 12-0031 (entity 302, /dev/v4l-subdev31)
  pad0 SOURCE fmt:SRGGB10_1X10/3264x2448 crop:(0,0)/3264x2448
  → [ENABLED,IMMUTABLE] msm_csiphy4 (entity 13, /dev/v4l-subdev4) pad0 SINK
      pad1 SOURCE → msm_csid1 (entity 25, /dev/v4l-subdev7) pad0 SINK   ← link 默认未使能，--check [1/4] 打开
          pad1 SOURCE → msm_vfe1_rdi0 (entity 76, /dev/v4l-subdev14) pad0 SINK ← 同上
              pad1 SOURCE → [ENABLED,IMMUTABLE] msm_vfe1_video0 = /dev/video3
```

- 与脚本内置 profile 逐项一致（entity 名、/dev/video3、SRGGB10_1X10/3264x2448、pRAA）；
- 视频节点实测 `Bytes per Line=4080, Size Image=9,987,840`（= 4080 × 2448，10-bit packed，与帧文件字节数吻合）。

## 2 门脚本自检（`--selftest`，离线）

PASS=4 FAIL=0（rc=0）：全 0 帧 FAIL / 1KB 截短帧 FAIL / 空文件 rc=1≠0 / 合成正样本 PASS
（25067520 B，nonzero_ratio=0.9961 mean=127.500 stddev=73.900）。

## 3 两轮独立复跑读数（帧落 `out/camera-front-r78/`）

两轮间复位：`media-ctl -l` disable `csiphy4:1->csid1:0` 与 `csid1:1->vfe1_rdi0:0` 两条 link，
各 pad fmt 还原 UYVY8_1X16/1920x1080（复位后复核两 link 均 `[ ]` 未使能），再整链重配。

| 读数 | run#1（17:53） | run#2（17:54） |
|---|---|---|
| STREAM_RC | 0 | 0 |
| bytes | **9,987,840** | **9,987,840** |
| nonzero_ratio | **0.9994** | **0.9994** |
| mean | 39.013 | 39.106 |
| stddev | **54.653** | **54.845** |
| min/max | 0 / 255 | 0 / 255 |
| sha256 | `637aff83…bca9e9be` | `25df7b24…a0820694f` |

- 帧文件：`out/camera-front-r78/frame-gc08a8-run1.raw`、`frame-gc08a8-run2.raw`（设备侧 `/tmp/frame-gc08a8-r76.raw`，
  主机副本与设备侧 sha256 逐轮一致）；汇总 `out/camera-front-r78/SUMS.tsv`。
- 两轮哈希不同属正常（传感器噪声/曝光波动），统计读数一致。
- dmesg：本轮无任何 camss/csid/csiphy error（`grep -icE 'camss.*(err|fail|timeout)|csid.*err|csiphy.*err'` = 0）。
- 未出现 ENOLINK/EPIPE/timeout，无需重试。

## 4 门判定

**PASS** — 判据（bytes>1e6 ∧ nonzero_ratio>0.01 ∧ stddev>1.0）两轮全过：帧字节数恰等于 pRAA packed 全帧尺寸，
非零占比 0.9994，stddev≈54.7（远超 1.0 阈值），是带真实噪声的图像数据而非恒值/空帧。

**与后摄 r76 对比**：后摄 s5kjns 链路（r76）15,679,488 B / nonzero 0.939 / stddev≈32，
前摄 gc08a8 帧更小（8MP vs 50MP，9,987,840 B 恰为 pRAA 全帧）、噪声占比更高（0.9994 vs 0.939）且 stddev 更大，
两者统计形态一致为真帧；前后摄两条链路（csiphy3→csid0→vfe0 与 csiphy4→csid1→vfe1）均已打通。

## 5 边界遵守与补丁建议

- 设备侧只写 `/tmp`；未装包、未改内核/驱动、未重启任何服务；仓库只写 `reports/camera-front-r78-20261211.md` 与 `out/camera-front-r78/`；零外发。
- 脚本零改动（禁改 `scripts/camera-frame-gate.sh`）。补丁建议（非本轮必改）：
  1. 帧文件名硬编码 `-r76` 后缀（`FRAME_OUT="$OUT/frame-$SENSOR-r76.raw"`），建议改为按轮次/日期变量，避免跨轮覆盖混淆；
  2. `do_check` [3/4] 步 capture 日志落主机 `/tmp/cam-frame-check-capture.log` 固定路径，并发 lane 会互踩，建议加 `$$` 后缀。
- gate.sh 观察（只记不改，`gate.sh` 不在本 lane 写权内）：`gate.sh --lane e`（空格分隔）实际**跳过 lane E 段**只跑全局
  （`run_lane()` 内 `${2:-}` 取的是函数参数而非脚本位置参数，恒空 ⇒ return 1）；`--lane=e` 则落到 case 默认臂跑**全部** lane。
  本轮实跑两种形式：`--lane e` ⇒ PASS=5 FAIL=0 SKIP=0（仅全局段）；`--lane=e` ⇒ PASS=18 FAIL=0 SKIP=8
  （含 lane E 段 6 项全 PASS）。建议 `run_lane` 改用 `case "$WANT" in --lane) [ "$2" = "$1" ]` 由调用方传 `run_lane e "$ARG2"`。

结论：PASS — gc08a8→csiphy4→csid1→vfe1_rdi0→/dev/video3（pRAA 3264x2448）真帧 9,987,840 B，两轮独立复跑判据门全过。
