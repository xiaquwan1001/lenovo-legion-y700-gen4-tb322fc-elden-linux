# 相机出图判据门（r76 lane C，2026-12-11）

> 目标：把「相机只到 probe、不出图」（`camera-s274-20261211.md` §3）变成**可复跑的取帧判据**，并在真机取到一帧。
> 结果：**真帧已取到，判据门 PASS 且可复跑**。

## 1 链路（media graph 实测，`media-ctl -p -d /dev/media0`，49 entity）

原始枚举整份存：设备 `/tmp/media0-topology.txt` → 主机 `/tmp/media0-topology.txt`。

后置主摄完整链路（本次取帧用）：

```
s5kjns 11-0056 (v4l-subdev28, entity 296)
  pad0 SOURCE fmt:SGRBG10_1X10/4080x3072 crop:(16,16)/8160x6144
  → [ENABLED,IMMUTABLE] msm_csiphy3 (v4l-subdev3, entity 10) pad0 SINK
      pad1 SOURCE → (enable) msm_csid0 (v4l-subdev6, entity 19) pad0 SINK
          pad1 SOURCE → (enable) msm_vfe0_rdi0 (v4l-subdev11, entity 49) pad0 SINK
              pad1 SOURCE → [ENABLED,IMMUTABLE] msm_vfe0_video0 = /dev/video0
```

- csid0→vfe0_rdi0、csiphy3→csid0 两条 link 默认**未使能**，需 `media-ctl -l` 打开；
- 视频节点格式 `pgAA`（10-bit Bayer GRBG packed），Bytes per Line=5104，Size Image=**15,679,488 B**；
- 前摄备用链路（已写入脚本 profile，本轮未跑）：gc08a8 12-0031 → csiphy4 → csid1 → vfe1_rdi0 → /dev/video3（SRGGB10_1X10/3264x2448，pRAA）。

## 2 门脚本 `scripts/camera-frame-gate.sh`（可复跑）

- 三态退出码：0=PASS / 1=FAIL（取不到帧或帧判据不过）/ 2=用法错；
- `--check [--sensor s5kjns|gc08a8] [--host] [--video] [--width/--height/--fourcc] [--out] [--count]`：
  设备侧脚本经 `scripts/device-lock.sh` 串行执行——①media-ctl enable links + 全链 set-v4l2 ②v4l2-ctl set-fmt
  ③`--stream-mmap --stream-count=1 --stream-to=$OUT/frame-<sensor>-r76.raw` ④设备侧判帧+sha256；
- `--judge F`：离线判帧，判据 = bytes>1e6 且 nonzero_ratio>0.01 且 stddev>1.0（防恒值帧），打印原始读数；
- `--selftest`（离线不碰设备）：**阴性对照必须 Fake**——全 0 帧 / 1KB 截短帧 / 空文件均 FAIL；
  正样本（合成 4080x3072 帧）PASS；并验证「op 拿不到帧时退出码 ≠ 0」。

## 3 真机读数（两次独立复跑）

**run#1（手工命令，12:42）**：`media-ctl -l/-­-set-v4l2` 全链 SGRBG10_1X10/4080x3072 →
`v4l2-ctl -d /dev/video0 --set-fmt-video=…pgAA --stream-mmap --stream-count=1 --stream-to=/tmp/frame-s5kjns.raw`

- STREAM_RC=0；**bytes=15,679,488**；zero=954,031，**nonzero_ratio=0.9392**；mean=21.315 stddev=32.411 min=0 max=255（前 4MiB 采样）
- **sha256 = `2fa9fb74338116236db88a4503c803da002ed0f2351403cd49f381f6a50413ae`**（帧存设备 /tmp 与主机 /tmp/frame-s5kjns-r76.raw，主机副本已覆盖为 run#2，run#1 仅记录哈希）

**run#2（`camera-frame-gate.sh --check --sensor s5kjns` 端到端，12:44，CHECK_RC=0）**：

- STREAM_RC=0；**bytes=15,679,488**；**nonzero_ratio=0.9395**；mean=21.260 stddev=31.872 min=0 max=255
- **sha256 = `9c98500fadbd144c737140ac18f7ff86795657f0ddd429c838e12acdbfce8398`**（设备 /tmp/frame-s5kjns-r76.raw = 主机 /tmp/frame-s5kjns-r76.raw，两次哈希不同属正常：传感器噪声/曝光波动，统计一致）
- dmesg 无 camss/csid/csiphy error。

**阴性对照（--selftest，PASS=4 FAIL=0，rc=0）**：

| 对照 | 结果 |
|---|---|
| 全 0 帧（15,679,488 B 全零） | FAIL rc=1（nonzero_ratio=0） |
| 截短帧（1KB 随机） | FAIL rc=1（bytes≤1e6） |
| 空文件（op 拿不到帧） | rc=1 ≠ 0 ✓ |
| 合成正样本 25,067,520 B | PASS rc=0（nonzero_ratio=0.9961 mean=127.5 stddev=73.9） |

**gate**：`bash .pi/plans/2026-12-11-第七十六轮/gate.sh --lane c` ⇒ PASS=6 FAIL=0 SKIP=0，rc=0。

## 4 边界遵守

设备只读 + 取帧仅写设备 `/tmp`；未改内核/分区/包；仓库只写 `scripts/camera-frame-gate.sh` 与本报告。

结论：PASS — s5kjns→csiphy3→csid0→vfe0_rdi0→/dev/video0（pgAA 4080x3072）真帧 15,679,488 B，判据门三态可复跑（--check rc=0，--selftest 阴性对照全 FAIL 符合预期）。
