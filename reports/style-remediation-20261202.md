# 上游风格门批量整改（lane D，2026-12-02）

> 判据来源 = `.pi/skills/upstream-kernel-style/SKILL.md`（Konrad Dybcio 2026-12-01 原话）+ 机器检查 `scripts/msg-style-check.py`。
> 本轮受 `TASKS/UPSTREAM.md` §7 头 **2026-12-01 内核补丁投递暂停令**约束：**没有发任何补丁、没有发任何信**，只做文本整改。
> 文件作用域 = 仅 `patches/upstream/<系列>/` 与 `archive/topics/patches-upstream/<系列>/` 内**未发送**系列的 cover / README；
> **没有改** `scripts/`（判据一行未动）、没有改 `TASKS/`、`INDEX.md`，没有跑 `gen-scripts-index.py`，没有 git commit。

## 0. 结论摘要

| 系列 | 前 RED / WARN | 后 RED / WARN | 其中 cover 自身 RED | 说明 |
|---|---|---|---|---|
| `m4-camss-series-20261029-v3` | 9 / 3 | **6 / 0** | 3 → 0 | cover 清零；余下 RED 在编号补丁 commit message 内（§7） |
| `m6-b5-v2-20261102` | 9 / 0 | **6 / 0** | 3 → 0 | cover 清零；余下 RED 在编号补丁 commit message 内（§7） |
| `dwc3-v10-20261118` | 7 / 2 | **5 / 0** | 2 → 0 | cover 清零；余下 RED 在编号补丁 commit message 内（§7） |
| `charger-icl-20261125` | 5 / 5 | **3 / 2** | 2 → 0 | cover 清零；余下 RED 在编号补丁 commit message 内（§7） |
| `haptics-v3-20261118` | 4 / 0 | **1 / 0** | 3 → 0 | cover 清零；余下 RED 在编号补丁 commit message 内（§7） |
| `camss-csiphy-24-v2-20261117` | 4 / 0 | **1 / 0** | 3 → 0 | cover 清零；余下 RED 在编号补丁 commit message 内（§7） |
| `kaanapali-tnoc-periphid-20261127` | 3 / 0 | **1 / 0** | 2 → 0 | cover 清零；余下 RED 在编号补丁 commit message 内（§7） |

- 7 个系列的 cover letter **全部由 RED 变 OK**（正文 23–29 行 / 3 段 / ≤75 列 / 无产品名 / 无 AI 腔）。
- 系列级 VERDICT **仍是 RED**：剩下的 RED 全落在**编号补丁的 commit message** 里 —— 改它必然改 `.patch` 本体（sha256 变），
  本轮硬约束「本体逐字节不变」+ 暂停令（不出新版本）⇒ 本轮不改，逐条列在 §7 当下一版 punch list。
- **27 枚非 cover `.patch` 的 sha256 前后完全一致**（§5）；只有 7 枚 cover-letter 的 sha 变了。

## 1. 接口与口径（现查）

```
$ python3 scripts/msg-style-check.py --help
(脚本没有 --help 分支：main() 只认 `--selftest` 和路径，其余 `-` 开头的参数被丢弃；
 无路径时打印模块 docstring 并 rc=2。阈值写在文件头 docstring / 常量里，逐字见下一段。)
```

脚本内阈值（逐字取自 `scripts/msg-style-check.py`，本轮未改）：`SUBJECT_MAX=75`、`BODY_MAX_LINES=20`、`COVER_MAX_LINES=30`、
`LINE_MAX=75`、`MAX_PARAS=3`。产品名禁令只在「补丁路径属于 `drivers/**` 且不含 bindings/Documentation」时判红；cover 里出现产品名只判 warn。
退出码：0=绿 / 1=有判红 / 2=仅 warn。

判「未发送」的三条口径（任一即判已发送，本轮逐目录现查）：

1. 目录内有 `SENT.md`；
2. 目录内有发送痕迹（`40-sent.txt`、`*-v2-sent.patch`、`logs/*sent*`）；
3. 目录 README 自述「已投 / `Result: 250` / 已发」（例：`patches/upstream/dsi-phy-muxes-v2-20261116/README.md §4`「✅ 已投（2026-11-16 22:50 / 23:03 两发，均 `Result: 250`）」）。

**已发送系列一律不动**：12 个带 `SENT.md` 的目录（`dwc3-v17`、`wl2868c-v12`、`m6-dsi-phy-v3`、`novatek-nt36536-panel-v2` …），
以及 `archive/topics/patches-upstream/` 下已实发的历史代次（`dwc3-v9…v16`、`wl2868c-v2…v11`、`m3-2026-10-13`、`m3-dwc3-20261104`、`m4-camss-series-20261028{,-v2}` …）。

## 2. 现查：全仓在飞 / 待投系列读数（102 个含 `.patch` 的目录）

完整机器可读表 = `reports/artifacts/style-remediation-20261202/msg-style-scan-before.tsv`
（列：`dir / patches / red / warn / product_name_hits / sent_md / verdict`，102 行 = 102 个含 `.patch` 的目录）。RED 最重的 20 行原样摘录：

```
dir	patches	red	warn	prod	sent_md	verdict
patches/upstream/dsi-phy-muxes-v2-20261116	2	10	0	4	-	RED
archive/topics/patches-upstream/wl2868c-v5-20261102	5	10	3	5	-	RED
patches/upstream/m4-camss-series-20261029-v3	10	9	3	5	-	RED
patches/upstream/m6-b5-v2-20261102	5	9	0	0	-	RED
patches/upstream/v4l2-compliance-iris-20261127	5	9	0	0	yes	RED
archive/topics/patches-upstream/dwc3-v14-20261124	4	9	2	2	yes	RED
archive/topics/patches-upstream/dwc3-v15-20261125	4	9	2	2	yes	RED
patches/upstream/m3-dwc3-v7-20261106	4	8	2	2	-	RED
archive/topics/patches-upstream/dwc3-v10-20261120	4	8	2	2	yes	RED
archive/topics/patches-upstream/m3-dwc3-20261104	4	8	2	2	-	RED
archive/topics/patches-upstream/wl2868c-v4-20261031	5	8	3	5	-	RED
patches/upstream/dwc3-v17-20261130	4	7	2	2	yes	RED
archive/topics/patches-upstream/dwc3-v10-20261118	4	7	2	2	-	RED
archive/topics/patches-upstream/dwc3-v11-20261121	4	7	2	2	-	RED
archive/topics/patches-upstream/dwc3-v12-20261123	4	7	2	2	yes	RED
archive/topics/patches-upstream/dwc3-v13-20261123	4	7	2	2	yes	RED
archive/topics/patches-upstream/dwc3-v16-20261125	4	7	2	2	yes	RED
archive/topics/patches-upstream/m4-camss-series-20261028	10	7	3	5	-	RED
archive/topics/patches-upstream/m4-camss-series-20261028-v2	10	7	3	5	-	RED
archive/topics/patches-upstream/wl2868c-v2b-20261030	4	7	3	5	-	RED
```

取 **7 个**整改（任务要 5–8 个）：选法 = 「RED 最重」∩「确证未发送」∩「目录里有 cover letter 可改」。被排除的重读系列见 §6。

## 3. 整改清单（逐系列）

统一口径：

- **只动 cover 文本与 README 说明行**；编号补丁（`0001-…`、`v10-0001-…` 等）一个字节没动（§5）；
- cover 正文压到 **≤30 非空行 / ≤3 段 / ≤75 列**（比任务的「≤40 行」更严，因为脚本 `COVER_MAX_LINES=30` 才是判红线）；
- 删 **产品/平台特例名**（`Lenovo` / `Y700` / `TB322FC`）与只对本地有意义的内容；
- 删「复述每枚补丁 commit message」的段落与形容词堆叠；**实测数字保留**（寄存器值、日志行、103 条表差异）；
- AI 披露统一移到 `---` 之下（Konrad 对 M10 的原话即「AI 披露放 `---` 下」；`patches/upstream/charger-icl-20261125/SEND.sh` 已按此断言）；
- 5 个 cover 原来**没有 `---` 分隔行**（diffstat 直接落在 commit message 里 ⇒ 发出去 diffstat 会进 commit log）⇒ 本轮补上；
- 4 个 cover 的 `Subject:` 被折成两行（折行在文件里就是正文首行，脚本会把它当成第 1 段）⇒ 按 format-patch 实际形状改成单行。

### 3.1 `m4-camss-series-20261029-v3`

- 状态与未发送证据：M4 camss SM8750 驱动主体 **v3 候选**（README 首行：「v1 已投、v2 已整（v2 未发），本目录 = **v3 候选**」⇒ 本目录未发）
- 动了哪些文件：
  - `0000-cover-letter.patch`（body 重写 + 补 `---` 分隔行 + v2/v3 changelog 移到 `---` 下）
  - `README.md`（加整改说明行）
- 读数：系列 **9 RED / 3 WARN → 6 RED / 0 WARN**；cover 自身 **3 RED / 3 WARN → 0 RED / 0 WARN**

### 3.2 `m6-b5-v2-20261102`

- 状态与未发送证据：M6 B5 bonded DSI **v2**（README 第 3 行「**未发送**」；v3 已在 2026-11-26 另投，不覆盖本目录）
- 动了哪些文件：
  - `0000-cover-letter.patch`（body 重写 + AI 披露移到 `---` 下 + 补 `---`）
  - `README.md`（加整改说明行）
- 读数：系列 **9 RED / 0 WARN → 6 RED / 0 WARN**；cover 自身 **3 RED / 0 WARN → 0 RED / 0 WARN**

### 3.3 `dwc3-v10-20261118`

- 状态与未发送证据：dwc3 **v10 备料**（README 首行「2026-11-18，**未发送**」；实发的是同内容 `dwc3-v10-20261120/`）
- 动了哪些文件：
  - `v10-0000-cover-letter.patch`（body 重写 + 逐条 interdiff 移到 `---` 下）
  - `README.md`（加整改说明行）
- 读数：系列 **7 RED / 2 WARN → 5 RED / 0 WARN**；cover 自身 **2 RED / 2 WARN → 0 RED / 0 WARN**

### 3.4 `charger-icl-20261125`

- 状态与未发送证据：charger ICL（README 首段「**⛔ 2026-11-25 裁决：本系列作废**，不投」⇒ 未发）
- 动了哪些文件：
  - `0000-cover-letter.patch`（body 重写；`---` 下原有 AI 披露与门禁段原样保留）
  - `README.md`（加整改说明行）
- 读数：系列 **5 RED / 5 WARN → 3 RED / 2 WARN**；cover 自身 **2 RED / 3 WARN → 0 RED / 0 WARN**

### 3.5 `haptics-v3-20261118`

- 状态与未发送证据：haptics aw86937 **v3**（README 首行「2026-11-18，**未发送**」）
- 动了哪些文件：
  - `0000-cover-letter.patch`（body 重写 + AI 披露与 v3 changelog 移到 `---` 下 + 补 `---`）
  - `README.md`（加整改说明行）
- 读数：系列 **4 RED / 0 WARN → 1 RED / 0 WARN**；cover 自身 **3 RED / 0 WARN → 0 RED / 0 WARN**

### 3.6 `camss-csiphy-24-v2-20261117`

- 状态与未发送证据：camss csiphy 2.4.0 **v2**（README 状态行「**备料，未投**」）
- 动了哪些文件：
  - `0000-cover-letter.patch`（body 重写 + AI 披露移到 `---` 下 + 补 `---`）
  - `README.md`（加整改说明行）
- 读数：系列 **4 RED / 0 WARN → 1 RED / 0 WARN**；cover 自身 **3 RED / 0 WARN → 0 RED / 0 WARN**

### 3.7 `kaanapali-tnoc-periphid-20261127`

- 状态与未发送证据：kaanapali TNOC periphid（README 首段「**⛔ SUPERSEDED …不要投递**」）
- 动了哪些文件：
  - `v1-0000-cover-letter.patch`（body 重写 + AI 披露移到 `---` 下 + 补 `---`）
  - `README.md`（加整改说明行）
- 读数：系列 **3 RED / 0 WARN → 1 RED / 0 WARN**；cover 自身 **2 RED / 0 WARN → 0 RED / 0 WARN**

## 4. cover 改动前后（正文）

### `m4-camss-series-20261029-v3/0000-cover-letter.patch`

改后正文（`Subject:` 行到 `---` 之间）：

```
Subject: [PATCH v3 0/9] media: camss: add SM8750 support

Camera capture support for the SM8750 camera subsystem: three full and two
lite CSIDs, six CSIPHY, three full and two lite VFEs, three CSITPGs.  Both
sensors capture at full resolution and 30 fps through libcamera.

The block is close to SM8650, but the capture interrupts move from the VFE
to the CSID: this VFE generation has no useful interrupt sources, and the
CSID reports RDI buffer done, register update completion and CAMIF
start-of-frame per CSI2 stream.  Generations that still report frame starts
through the VFE provide no vfe_hw_ops callback and are unaffected.  The
CSIPHY 2.4.0 values of patch 2 match the vendor table on all 103 entries
and on 99 data bytes, the four SKEW_CAL bytes keeping the vendor value.
Patches 6 and 7 fix the video node: the frame increment registers describe
one linear range, so a buffer payload must be physically contiguous, and a
start that fails halfway must stop the subdevices already started.  Left
out to keep this reviewable: the CCI/I2C control path, the CSID to VFE
instance pairing and the repeated RUP on the initial buffers.

Qianhui Xu (9):
  dt-bindings: media: add the Qualcomm SM8750 camera subsystem
  media: camss: csiphy: add CSIPHY 2.4.0 lane settings for SM8750
  media: camss: csid: unwind the power-on path through a single error
    label
  media: camss: csid: add the 980 generation
  media: camss: csid: report frame starts from CSID
  media: camss: video: check that a buffer is DMA contiguous and add a
    prepare hook
  media: camss: video: stop the subdevices already started when a start
    fails
  media: camss: vfe: add the gen4 block and SM8750 camera subsystem
  arm64: dts: qcom: sm8750: add the camera subsystem
```

### `m6-b5-v2-20261102/0000-cover-letter.patch`

改后正文（`Subject:` 行到 `---` 之间）：

```
Subject: [PATCH 0/4] drm/msm/dsi: add the bonded command path for SM8750

Upstream drives a bonded DSI pair for clocks and PHY only.  dsi.xml has
described the broadcast bit of CMD_DMA_CTRL all along and dsi_host.c has
never set it (git show 6628e7d4c6:drivers/gpu/drm/msm/dsi/dsi_host.c |
grep -c BROADCAST -> 0), so no command can be sent over both links.  On
this hardware the panel's first DCS command goes out on one link only and
fails with the command DMA engine left armed and never completing:
  panel-novatek-nt36536 ae94000.dsi.0: sending dcs data ff 20 failed: -22
  STATUS0 = 0x20003, TRIG_DMA = 0x1 never self-clears
Staging the peer first and arming the master last, with the completion IRQ
on the master alone, removes all of it: the seven error counters stay at
zero over ten blank/wake cycles.  1/4 puts the per-SoC values into the
existing config table, 2/4 implements the transaction as a host op, 3/4
routes bonded writes through it, 4/4 rejects a bonded command issued on the
peer link.

3/4 also makes the per-SoC data the switch: SM8750 reports the same 6G
v2.9 revision as SM8650, so the op set alone cannot decide whether a
bonded transfer is possible, and an SoC without the data keeps the old
path.  No board in the tree enables a command-mode bonded pair yet; the
one that does is described by a separate series.  On v7.4-rc1
(6628e7d4c6) the four patches apply in sequence, checkpatch --strict
reports 0 errors / 0 warnings on all four and the arm64 W=1 build of
drivers/gpu/drm/msm/ is clean.

Qianhui Xu (4):
  drm/msm/dsi: add per-SoC bonded command-path config
  drm/msm/dsi: add the bonded command broadcast host ops
  drm/msm/dsi: route bonded commands through the DSI manager
  drm/msm/dsi: reject bonded commands issued on the peer link
```

### `dwc3-v10-20261118/v10-0000-cover-letter.patch`

改后正文（`Subject:` 行到 `---` 之间）：

```
Subject: [PATCH v10 0/3] usb: dwc3: support two connectors sharing one HS data bus

Two Type-C connectors on one High Speed data bus: the mux selection moves
from a board-specific GPIO property into a mux controller described by the
graph, and dwc3 selects the bus itself.

This is v10; v9 was reviewed by sashiko (2x High, 1x Medium, 2x Low) and
every finding was checked against the code.  Both High findings were real:
3/3 now deselects a mux only when one is selected and clears the recorded
port when the select fails, and dwc3_drd_exit() deselects after
cancel_work_sync(), so teardown releases the mux.  1/3 requires the second
endpoint and the opposite-mux-state rule only when "mux-controls" is
present, and requires "usb-role-switch" and "mux-state" on both endpoints.
The board that uses the mux is described by a separate series, because its
DTS file is not upstream yet, so no runtime testing is claimed: the mux
path was reviewed statically.  On v7.4-rc3 (aebb727447) the three patches
apply cleanly, checkpatch --strict reports 0 errors / 0 warnings / 0
checks, the arm64 W=1 build of drivers/usb/dwc3/ and drivers/usb/roles/ is
clean, dt_binding_check passes, and CHECK_DTBS on sm8250-mtp, sm8650-mtp
and sm8750-mtp (non-mux controllers) is silent.  The full per-finding diff
is below the separator.

Qianhui Xu (3):
  dt-bindings: usb: snps,dwc3: describe two connectors on one HS data
    bus
  usb: roles: look up role switches attached to a graph endpoint
  usb: dwc3: select the shared HS data bus with a mux controller
```

### `charger-icl-20261125/0000-cover-letter.patch`

改后正文（`Subject:` 行到 `---` 之间）：

```
Subject: [PATCH 0/1] power: supply: qcom_battmgr: allow writing the USB input current limit

A USB 2.0 host port (SDP) may supply 500 mA once the device behind it is
configured, but the Battery Management firmware does not classify such a
port: it reports usb_type "Unknown" and keeps the input current limit at
100 mA, so with a data cable to a PC the device runs a net discharge of
about 0.8 A while the battery status still reads "Charging" (that field
mirrors the firmware's charge-enable state, not the current direction).

Mainline cannot change that limit: qcom-battmgr-usb exports
POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT read-only and the vendor charger
driver rides a PMIC glink owner that does not exist upstream.  The write
half of the protocol the driver already reads does exist - opcode 0x33 with
property 5 is defined and never referenced - so 1/1 implements it for the
sm8350 variant, keeps the value inside [500 mA, max(CURRENT_MAX, 900 mA)]
because the firmware rejects values outside its range, returns firmware
errors to the caller and handles the ack for 0x33, so a successful write is
no longer logged as "unknown message".

Measured with a throwaway kernel booted through "fastboot boot", data cable
to a USB 2.0 host port, five samples per step:
  write     readback   current_now (mA)
  500000    500000     -155,    0, -115, -166, -160
  900000    900000     -161, -274, -482, -488, -495
  500000    500000     -492, -204, -102, -139, -140
  900000    900000     -152, -362, -505, -523, -527
"unknown message" lines in dmesg: 0; 1500000 reads back 900000 and 250000
reads back 500000.  An SDP port supplies at most 500 mA, so the 900 mA
steps cannot be shown to be honoured end to end.  sc8280xp and x1e80100
only compile and return -EINVAL; nothing re-applies the limit after a
re-plug.
Open: whether the 500 mA floor is kernel policy, and whether the driver
should re-apply the last value on NOTIF_USB_PROPERTY (0x32).
```

### `haptics-v3-20261118/0000-cover-letter.patch`

改后正文（`Subject:` 行到 `---` 之间）：

```
Subject: [PATCH v3 0/6] Input: aw86927 - add AW86937 support and fix the AW8693X layout

Adds support for the Awinic AW86937 LRA haptic IC on top of the existing
AW86927/AW86938 driver, fixes two AW8693X register definitions and stops
playback over suspend and shutdown.

Patch 1 fixes the 7 V boost reference that the AW86938 support introduced
(0x11 programs 9 V, not 7 V) and patch 2 widens the boost mode mask to the
two-bit field at 6:5.  Patch 3 documents the awinic,aw86937 compatible in
the AW86927 fallback group, detection staying on the chip ID; patch 4 adds
the chip ID and init path; patch 5 handles the AW8693X register layout
(auto-boost bit, two-bit boost mode, VBAT mode, two-step stop handshake);
patch 6 stops playback over suspend and shutdown and drains the work item
on unbind.  v3 addresses both findings of the sashiko review of 2026-11-17,
both in patch 6; patches 1-5 differ from v2 only in numbering and offsets,
and the per-finding diff is below the separator.  No AW86937 hardware is
available: the register data comes from the vendor driver and the
datasheet, no runtime testing is claimed.  On v7.4-rc3 (aebb727447) the six
patches apply cleanly, checkpatch --strict reports 0 errors / 0 warnings /
0 checks, the arm64 W=1 build of drivers/input/misc/ is clean and
dt_binding_check passes.

Qianhui Xu (6):
  Input: aw86927 - fix the 7 V boost reference for AW86938
  Input: aw86927 - widen the AW86938 boost mode mask
  dt-bindings: input: awinic,aw86927: document the AW86937 variant
  Input: aw86927 - add support for Awinic AW86937
  Input: aw86927 - handle the AW8693X play and boost register layout
  Input: aw86927 - stop playback over suspend and on shutdown
```

### `camss-csiphy-24-v2-20261117/0000-cover-letter.patch`

改后正文（`Subject:` 行到 `---` 之间）：

```
Subject: [PATCH v2 0/2] phy: qcom: mipi-csi2: SM8750 2.4.0 lane table

Rebased on the Kaanapali series (v25, [01/15]-[03/15]), as asked.  The
dependency is real and not in mainline: as of 2026-11-18 that series is
still under review (patchwork 170944) and torvalds master has neither the
"qcom,kaanapali-csi2-phy" nor the "qcom,sm8750-csi2-phy" compatible, in the
binding or in the driver, so this series has to be applied after that
prefix and patch 1 only makes sense on top of it.

mipi_csi2_dphy_3nm_kaanapali uses lane_regs_x1e80100[], the 4nm 2.1.2
table, while the SM8750 vendor camera driver ships csiphy_2ph_v2_4_0: the
same 103 addresses with 13 data bytes different - 0x8e -> 0x8c at
0x0000/0x0400/0x0800/0x0c00, 0x10 -> 0x19 at 0x0008/0x0408/0x0808/0x0c08/
0x0e08 and 0xbd -> 0xfd at 0x0060/0x0460/0x0860/0x0c60.  Only the four
DEFAULT writes are used at runtime: the driver overwrites
SETTLE_CNT_LOWER_BYTE with the computed settle_cnt and skips SKEW_CAL.
Patch 2 therefore adds lane_regs_sm8750[] and a SoC config that reuses the
rest of the 3nm config (common_status_offset 0x138), and patch 1 adds the
compatible pair already used by the SM8750 CAMSS series ([v6 1/7],
unmerged, patchwork 14700821).  No hardware testing: this series has not
been run on a device and the SM8750 unit cannot boot at the moment, so
every gate result is static or fixture-only (git apply/am in a fixture
tree, checkpatch --strict, W=1 single-directory build, dt_binding_check,
and the table diff against the vendor camera.ko).  If Kaanapali turns out
to carry the 2.4.0 values too, this collapses into a change of the 3nm
init_seq; I have no Kaanapali unit to measure.

Qianhui Xu (2):
  dt-bindings: phy: qcom,x1e80100-csi2-phy: add SM8750 CSI2 PHY
  phy: qcom: mipi-csi2: add SM8750 2.4.0 lane settings
```

### `kaanapali-tnoc-periphid-20261127/v1-0000-cover-letter.patch`

改后正文（`Subject:` 行到 `---` 之间）：

```
Subject: [PATCH 0/1] arm64: dts: qcom: kaanapali: describe the TNOC AMBA periphid

The aggregator TNOC of SM8850/kaanapali, tn@111b8000, is an AMBA device
whose node has no "arm,primecell-periphid".  The AMBA core then takes
whatever the integration leaves in the peripheral ID register; on SM8750,
whose TNOC is wired the same way, that reads back as 0x00000000, the
coresight-tnoc amba id table (0x000f0c00/0x001f0c00, mask 0x00ffff00) never
matches, and the device stays as "deferred probe pending: (reason
unknown)".  Kaanapali has the same node shape and the same missing
property, so describe the ID the driver expects.

Only the DTS changes here: the binding is shared with SM8750 and the same
relaxation was posted as 1/4 of Jie Gan's "Fix the TraceNoC probe issue on
QCOM platform"
<20261118-fix-tracenoc-probe-v1-1-0298dc5f05ac@oss.qualcomm.com> and as 1/2
of our SM8750 series
<20261127113158.932414-2-xiaqinghuan@mail.ustc.edu.cn>; without it
qcom,coresight-tnoc.yaml keeps additionalProperties: false and
dtbs_check rejects the property.  This is the same change as 2/4 of that
series, which is already under review, so treat this one as superseded
unless the platform-bus approach is dropped instead.  No kaanapali hardware
here: with the binding patch applied dtbs_check on kaanapali-mtp.dtb and
kaanapali-qrd.dtb is silent, without it both report a
"'arm,primecell-periphid' does not match any of the regexes" diagnostic for
tn@111b8000; dt_binding_check and
checkpatch --strict are clean.  The runtime half - AMBA_ID reads 0, the
driver never matches, adding the property binds it - was verified on SM8750
hardware: 0 of 28 CoreSight AMBA devices unbound.

Qianhui Xu (1):
  arm64: dts: qcom: kaanapali: describe the TNOC AMBA periphid
```

## 5. `.patch` sha256 前后对照（本体逐字节不变）

生成方式：整改**前**先 `cd <系列> && sha256sum *.patch` 存档，整改后再跑一遍逐行比对。

### `m4-camss-series-20261029-v3`

| 文件 | 前 sha256 | 后 sha256 | 判定 |
|---|---|---|---|
| `0000-cover-letter.patch` | `926efe1c19229d22afeec4ef0c90082dbb584a1008864c5aff3f4cd8337d7dc1` | `aafaf1e9ecb5d3f948184a72416191c4d05c1edfe9dab31fae46b42fe32b8ae1` | 已变（cover 文本） |
| `0001-dt-bindings-media-add-the-Qualcomm-SM8750-camera-sub.patch` | `f5bfd68f0921e6ba3f10d5c39ae3af2930ab0a964477627196480ee1f525deda` | `f5bfd68f0921e6ba3f10d5c39ae3af2930ab0a964477627196480ee1f525deda` | **未变（本体）** |
| `0002-media-camss-csiphy-add-CSIPHY-2.4.0-lane-settings-fo.patch` | `3674ff55055b4cbcf5716d0aaa4ad113419c096da9084bcbb1f2f3ff3148ccc7` | `3674ff55055b4cbcf5716d0aaa4ad113419c096da9084bcbb1f2f3ff3148ccc7` | **未变（本体）** |
| `0003-media-camss-csid-unwind-the-power-on-path-through-a-.patch` | `e6bee20fa5f8caabca13dfe5a62455f06da0662e5492c0f55994b73380a7a34f` | `e6bee20fa5f8caabca13dfe5a62455f06da0662e5492c0f55994b73380a7a34f` | **未变（本体）** |
| `0004-media-camss-csid-add-the-980-generation.patch` | `4541f24dca807e6f0417953b3568ed2b336419c056187c0c15dc0faa7be05f81` | `4541f24dca807e6f0417953b3568ed2b336419c056187c0c15dc0faa7be05f81` | **未变（本体）** |
| `0005-media-camss-csid-report-frame-starts-from-CSID.patch` | `a9ed8c4863472e98d0abae68e7eaa5dc065ef5adc3bc1e31670f334f2d9e7f15` | `a9ed8c4863472e98d0abae68e7eaa5dc065ef5adc3bc1e31670f334f2d9e7f15` | **未变（本体）** |
| `0006-media-camss-video-check-that-a-buffer-is-DMA-contigu.patch` | `d462c57cffc0eae00a8dbd9fa5cfa8eb3c43933f95df41b1875fe8320c120679` | `d462c57cffc0eae00a8dbd9fa5cfa8eb3c43933f95df41b1875fe8320c120679` | **未变（本体）** |
| `0007-media-camss-video-stop-the-subdevices-already-starte.patch` | `5b69bd26cca91bb2f97a5a9337cbaf722a2637aba603b6150be6f894a84afa5a` | `5b69bd26cca91bb2f97a5a9337cbaf722a2637aba603b6150be6f894a84afa5a` | **未变（本体）** |
| `0008-media-camss-vfe-add-the-gen4-block-and-SM8750-camera.patch` | `addd4a192ab9d6adf2ba404e4dcfecc541e234f2313ea3c39da6d837f3edeed1` | `addd4a192ab9d6adf2ba404e4dcfecc541e234f2313ea3c39da6d837f3edeed1` | **未变（本体）** |
| `0009-arm64-dts-qcom-sm8750-add-the-camera-subsystem.patch` | `a51bfa535f9a620966a999351927b596a0cadeff69c2f3f308c2e7c5f8babcb4` | `a51bfa535f9a620966a999351927b596a0cadeff69c2f3f308c2e7c5f8babcb4` | **未变（本体）** |

### `m6-b5-v2-20261102`

| 文件 | 前 sha256 | 后 sha256 | 判定 |
|---|---|---|---|
| `0000-cover-letter.patch` | `5250f7846a4744222c698696405803cae91dff4a97d5078d106997163b4b9d1c` | `5d1415b39047e5f29fb44835a2922af33f75682d3e4b9359c3d1c79f81c8c6e6` | 已变（cover 文本） |
| `0001-drm-msm-dsi-add-per-SoC-bonded-command-path-config.patch` | `fd5e652a75feb6750c3b7a901dd7d3b8c43760270cbb8482b19dd45f2f192c99` | `fd5e652a75feb6750c3b7a901dd7d3b8c43760270cbb8482b19dd45f2f192c99` | **未变（本体）** |
| `0002-drm-msm-dsi-add-the-bonded-command-broadcast-host-op.patch` | `3a031606846932f58027c44d9af901fe9db02cf20e1253a376c7e46f8bacdf80` | `3a031606846932f58027c44d9af901fe9db02cf20e1253a376c7e46f8bacdf80` | **未变（本体）** |
| `0003-drm-msm-dsi-route-bonded-commands-through-the-DSI-ma.patch` | `5a36f90051d0b21d36bb8e8399c01bd048855036d19755633481a242ccb8811b` | `5a36f90051d0b21d36bb8e8399c01bd048855036d19755633481a242ccb8811b` | **未变（本体）** |
| `0004-drm-msm-dsi-reject-bonded-commands-issued-on-the-pee.patch` | `3f7995a9e88c6ea94f77b27fec8eee5bd68ca1b139d1243325776b35cd35adbf` | `3f7995a9e88c6ea94f77b27fec8eee5bd68ca1b139d1243325776b35cd35adbf` | **未变（本体）** |

### `dwc3-v10-20261118`

| 文件 | 前 sha256 | 后 sha256 | 判定 |
|---|---|---|---|
| `v10-0000-cover-letter.patch` | `63ef494f6c158e46ddf95fe5b406ff2203533ac541c02b6375c363fdd1b7e42a` | `8ef1fea70eb94e7e767512a2d47c6096f15dcb0ee419381584a8386cfb5ebfa9` | 已变（cover 文本） |
| `v10-0001-dt-bindings-usb-snps-dwc3-describe-two-connectors-on.patch` | `e70b2b7bb953253980bd10ccffd2180176fd91bb3798dfca7b21e3f9da464bd6` | `e70b2b7bb953253980bd10ccffd2180176fd91bb3798dfca7b21e3f9da464bd6` | **未变（本体）** |
| `v10-0002-usb-roles-look-up-role-switches-attached-to-a-graph-.patch` | `17b1d604e1672a11f5dbb9c5afd5d0de3c7ff1d879f6843e1d513e76bc87c3c8` | `17b1d604e1672a11f5dbb9c5afd5d0de3c7ff1d879f6843e1d513e76bc87c3c8` | **未变（本体）** |
| `v10-0003-usb-dwc3-select-the-shared-HS-data-bus-with-a-mux-co.patch` | `2779e6d894c849e3ca5f9105385e30abf5e519c660c3b467466343157aa4c9c1` | `2779e6d894c849e3ca5f9105385e30abf5e519c660c3b467466343157aa4c9c1` | **未变（本体）** |

### `charger-icl-20261125`

| 文件 | 前 sha256 | 后 sha256 | 判定 |
|---|---|---|---|
| `0000-cover-letter.patch` | `ecd4dfeb660dc76d10387b7be3b8ec5be0a145c6a5a3e22c7ecd89c54c37d4f8` | `6d7a1b7276c8b4e124d30516bb3e91350cdd8cdd76757819b76c8269bba5d706` | 已变（cover 文本） |
| `0001-power-supply-qcom_battmgr-allow-writing-input-current-limit.patch` | `371a3c1b39e348228f82807fa739d33de26442b75c69acf07df3adba91cad97e` | `371a3c1b39e348228f82807fa739d33de26442b75c69acf07df3adba91cad97e` | **未变（本体）** |
| `upstream-be5e7367bceb.patch` | `13f6f9c6a35548b53b770b46d0e5eb29c20afec111e74b358f4e363c9f9e7b3d` | `13f6f9c6a35548b53b770b46d0e5eb29c20afec111e74b358f4e363c9f9e7b3d` | **未变（本体）** |

### `haptics-v3-20261118`

| 文件 | 前 sha256 | 后 sha256 | 判定 |
|---|---|---|---|
| `0000-cover-letter.patch` | `30f552c05f83223193190da4ad0678070c14cf317ef592e9912b3c53433aad5c` | `663b42349ff04d7591ff3efc238503fdf4003ad927da3dc0d1888901c9acce88` | 已变（cover 文本） |
| `0001-Input-aw86927-fix-the-7-V-boost-reference-for-AW8693.patch` | `4bf84332d21630d55b59153e8048671efb6116f94ec84fc5bcb9fe0d66275547` | `4bf84332d21630d55b59153e8048671efb6116f94ec84fc5bcb9fe0d66275547` | **未变（本体）** |
| `0002-Input-aw86927-widen-the-AW86938-boost-mode-mask.patch` | `b1c0c27d4676e3a0cbd0c0925419568657c0d4f526d35cb9f72c9ed174e7b074` | `b1c0c27d4676e3a0cbd0c0925419568657c0d4f526d35cb9f72c9ed174e7b074` | **未变（本体）** |
| `0003-dt-bindings-input-awinic-aw86927-document-the-AW8693.patch` | `3e29db366e10ba8ba215a3456a9998bfb88fef27bff483fe1d6f85a7303890a4` | `3e29db366e10ba8ba215a3456a9998bfb88fef27bff483fe1d6f85a7303890a4` | **未变（本体）** |
| `0004-Input-aw86927-add-support-for-Awinic-AW86937.patch` | `75379f575fb26be810f40bef710f8dbc9c07599d379877a50b7f468b8fac62a4` | `75379f575fb26be810f40bef710f8dbc9c07599d379877a50b7f468b8fac62a4` | **未变（本体）** |
| `0005-Input-aw86927-handle-the-AW8693X-play-and-boost-regi.patch` | `3a191c9f7482ba2814c8415b2f2ce7d7394a1299a935c0fe4a5dfc5395dfb65f` | `3a191c9f7482ba2814c8415b2f2ce7d7394a1299a935c0fe4a5dfc5395dfb65f` | **未变（本体）** |
| `0006-Input-aw86927-stop-playback-over-suspend-and-on-shut.patch` | `f0b2d942e39718710a7c05cd7db12765289ba7082269306bdf3aa93500d73efd` | `f0b2d942e39718710a7c05cd7db12765289ba7082269306bdf3aa93500d73efd` | **未变（本体）** |

### `camss-csiphy-24-v2-20261117`

| 文件 | 前 sha256 | 后 sha256 | 判定 |
|---|---|---|---|
| `0000-cover-letter.patch` | `86c1a40fbd6f0347696f506a03e4a97786fdd77a34badc712f896c022c2f519c` | `2a643a5be88a78c40db86b40735f6826fdf1cebec05e22e046ff68c5416c158e` | 已变（cover 文本） |
| `0001-dt-bindings-phy-qcom-x1e80100-csi2-phy-add-SM8750-CS.patch` | `df64c8f558ff4734ffdd59fdba58703826652763dc2dbab45f314b7adfc2a7a3` | `df64c8f558ff4734ffdd59fdba58703826652763dc2dbab45f314b7adfc2a7a3` | **未变（本体）** |
| `0002-phy-qcom-mipi-csi2-add-SM8750-2.4.0-lane-settings.patch` | `dabd648d3624131416355f78eb48df1fec6fdbb2161426bc67880618062a38b9` | `dabd648d3624131416355f78eb48df1fec6fdbb2161426bc67880618062a38b9` | **未变（本体）** |

### `kaanapali-tnoc-periphid-20261127`

| 文件 | 前 sha256 | 后 sha256 | 判定 |
|---|---|---|---|
| `v1-0000-cover-letter.patch` | `810bc8a3548de86ec19860963e88ee807efe2820436144fce695f96e8778380c` | `e12b5008aff8c1d848348aebf94825326fedec6338929516a2c7c2f65b8869e0` | 已变（cover 文本） |
| `v1-0001-arm64-dts-qcom-kaanapali-describe-the-TNOC-AMBA-periphid.patch` | `f74f18ebda3c46a289fb9577cf565984310cc09afc9d05028272204f92d5be01` | `f74f18ebda3c46a289fb9577cf565984310cc09afc9d05028272204f92d5be01` | **未变（本体）** |

汇总：非 cover 的 **27 枚补丁全部 SAME**；7 枚 cover-letter CHANGED = 本次唯一的内容变更。

## 6. 没整改的系列与原因

| 系列 | 现查读数 | 不改的原因 |
|---|---|---|
| `archive/topics/patches-upstream/wl2868c-v5-20261102`（全仓最重） | 10 RED / 3 WARN | **已发送代次**：`wl2868c` v2→v11 是发给 regulator 线的历史件，同族 `wl2868c-20261104-v6/README.md` 首段「状态：已投 `[PATCH v6 0/5]`（2026-11-04 03:26Z，6 封全 `Result: 250`）」 |
| `wl2868c-v4-20261031` / `-v2b-20261030` / `-v2-20261029` / `-v10-20261111` / `-v11-20261113` / `-v9-20261107` | 8/3、7/3、6/3、6/0、6/2、6/0 | 同上（同系列历史代次，已发送） |
| `patches/upstream/dsi-phy-muxes-v2-20261116` | 10 RED | **已发送**：README `§4`「✅ 已投（2026-11-16 22:50 / 23:03 两发，均 `Result: 250`）」，目录内另有 `40-sent.txt`、`0001-v2-sent.patch` |
| `patches/upstream/m3-dwc3-v7-20261106` | 8 RED / 2 WARN | **已发送**：README 首段「状态：**已投 `[PATCH v8]`（2026-11-06 11:42Z）**」+ 目录内 `superseded/` |
| `archive/topics/patches-upstream/m3-dwc3-20261104` | 8 RED / 2 WARN | **已发送**：README 首段「已投 `[PATCH 0/3]`（2026-11-04 03:27Z，4 封全 `Result: 250`）」 |
| `archive/topics/patches-upstream/m4-camss-series-20261028`、`-20261028-v2` | 各 7 RED / 3 WARN | **已发送**：v1（2026-10-28 03:41Z）与 v2（2026-10-28 09:30Z，`[PATCH v2 0/9]` 10 封全 250）都已投 |
| `archive/topics/patches-upstream/dwc3-v10-20261120`、`dwc3-v1{2,3,4,5,6}-*`、`patches/upstream/dwc3-v17-20261130` | 7–9 RED | **已发送**（`SENT.md` 或 README 的 `Result: 250` 记录） |
| `patches/upstream/v4l2-compliance-iris-20261127` | 9 RED | **已发送**（有 `SENT.md`；3 贴 review 未闭） |
| `m4-camss-v2-20261031`、`m8-mdss-v5-20261114`、`sm8750-adsp-nonsecure-20261107`、`pstore-ram-initrd-overlap-20261116`、`m1-2026-10-14`、`m-gic-its-claim-20261024` | 0–4 RED | **在飞（已投，等 review/ping）**，不是未发送件 |
| `archive/topics/patches-upstream/m4-camss-series-20261027` | 6 RED | 未发送（README「状态：**未投递**」）但**目录无 cover letter**（7 枚全是补丁，含 `0007-NOT-FOR-UPSTREAM-…`）⇒ 可改的文本全在编号补丁 commit message 内，落回 §7 同一约束 |
| `patches/upstream/nt36536-ts-20261201` | 0 RED | 未发送但在办（第 7 枚等 `linux-input` 回信，`SEND.sh` rc=3 拒发）；本来就绿 |
| `board-dts-conformance-20261201`、`driver-warnings-20261201`、`ath12k-bdf-20261201`、`rebase-20261201` 等 | 0 RED | 已机判绿，无需整改 |

## 7. 残余 RED = 编号补丁 commit message（下一版 punch list，本轮禁改）

改这些行必然改 `.patch` 本体（sha256 变），本轮硬约束「本体逐字节不变」+ 暂停令（不出新版本）⇒ **记录不改**。
下表给「将来出新版本」用，判词取自 `msg-style-check` 原文：

| 系列 | 补丁 | 残余 RED | 处置建议 |
|---|---|---|---|
| `m4-camss-series-20261029-v3` | `0002-media-camss-csiphy-…` | 正文 30 行 >20、段落 6 >3、**通用驱动出现产品名 `Lenovo` / `TB322FC`** | 产品名必须删（Dybcio 第 3/4 句正中靶心）；正文压到 ≤20 行 / ≤3 段 |
| `m4-camss-series-20261029-v3` | `0004-media-camss-csid-add-the-980-generation` | 正文 22 行 >20、段落 5 >3 | 合并段落、删与 cover 重复的叙事 |
| `m6-b5-v2-20261102` | `0001`、`0003` | 正文 22 / 26 行 >20、段落 6 / 5 >3 | 同上 |
| `m6-b5-v2-20261102` | `0002`、`0004` | 段落 5 / 4 >3 | 合并段落 |
| `dwc3-v10-20261118` | `v10-0001`、`v10-0003` | 正文 22 / 24 行 >20、段落 5 >3 | 同上 |
| `dwc3-v10-20261118` | `v10-0002` | 段落 4 >3 | 合并段落 |
| `charger-icl-20261125` | `0001` | 正文 22 行 >20、段落 4 >3；WARN = `Tested on a Lenovo Legion Y700 Gen4`（灰区，仅证据陈述） | `Tested on` 行是上游惯例；正文压缩即可 |
| `charger-icl-20261125` | `upstream-be5e7367bceb`（**上游件副本**） | 段落 5 >3 | 不动（别人的提交，只作 backport 参考） |
| `haptics-v3-20261118` | `0006` | 段落 6 >3 | 合并段落 |
| `camss-csiphy-24-v2-20261117` | `0002` | 段落 6 >3 | 合并段落 |
| `kaanapali-tnoc-periphid-20261127` | `v1-0001` | 段落 4 >3 | 合并段落（该系列已 SUPERSEDED，无投递价值） |

补充：`m4-camss-series-20261029-v3/0002` 的产品名泄漏是**真问题**（通用 camss 驱动 commit message 里写整机型号）。
该系列若将来重出，除排版外还应把「在哪块板子上量到」移到 cover 或 `Tested-by:` trailer（后者脚本按上游惯例只判 warn）。

## 8. 附：`msg-style-check` 前后**原文**（实跑输出，未编辑）

命令（整改前 / 后各跑一次，目录参数相同）：

```
python3 scripts/msg-style-check.py patches/upstream/m4-camss-series-20261029-v3
python3 scripts/msg-style-check.py patches/upstream/m6-b5-v2-20261102
python3 scripts/msg-style-check.py archive/topics/patches-upstream/dwc3-v10-20261118
python3 scripts/msg-style-check.py patches/upstream/charger-icl-20261125
python3 scripts/msg-style-check.py patches/upstream/haptics-v3-20261118
python3 scripts/msg-style-check.py patches/upstream/camss-csiphy-24-v2-20261117
python3 scripts/msg-style-check.py patches/upstream/kaanapali-tnoc-periphid-20261127
```

### 整改前：`patches/upstream/m4-camss-series-20261029-v3`

```
== patches/upstream/m4-camss-series-20261029-v3/0000-cover-letter.patch
   subject: media: camss: add SM8750 support
   长度: 正文 99 行(不含 1 行 trailer) / 最长行 82 列 / 12 段
   RED: 正文非空行 99 > 30
   RED: 6 行超过 75 列（最长 82）
   RED: 段落 12 > 3
   WARN: cover 提产品/平台名 'Lenovo'
   WARN: cover 提产品/平台名 'Y700'
   WARN: cover 提产品/平台名 'TB322FC'
== patches/upstream/m4-camss-series-20261029-v3/0001-dt-bindings-media-add-the-Qualcomm-SM8750-camera-sub.patch
   subject: dt-bindings: media: add the Qualcomm SM8750 camera
   长度: 正文 5 行(不含 2 行 trailer) / 最长行 72 列 / 2 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0002-media-camss-csiphy-add-CSIPHY-2.4.0-lane-settings-fo.patch
   subject: media: camss: csiphy: add CSIPHY 2.4.0 lane settings for
   长度: 正文 30 行(不含 2 行 trailer) / 最长行 75 列 / 6 段
   RED: 正文非空行 30 > 20
   RED: 段落 6 > 3
   RED: 通用驱动出现产品/平台名 'Lenovo'
   RED: 通用驱动出现产品/平台名 'TB322FC'
== patches/upstream/m4-camss-series-20261029-v3/0003-media-camss-csid-unwind-the-power-on-path-through-a-.patch
   subject: media: camss: csid: unwind the power-on path through a
   长度: 正文 9 行(不含 2 行 trailer) / 最长行 72 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0004-media-camss-csid-add-the-980-generation.patch
   subject: media: camss: csid: add the 980 generation
   长度: 正文 22 行(不含 2 行 trailer) / 最长行 73 列 / 5 段
   RED: 正文非空行 22 > 20
   RED: 段落 5 > 3
== patches/upstream/m4-camss-series-20261029-v3/0005-media-camss-csid-report-frame-starts-from-CSID.patch
   subject: media: camss: csid: report frame starts from CSID
   长度: 正文 15 行(不含 2 行 trailer) / 最长行 75 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0006-media-camss-video-check-that-a-buffer-is-DMA-contigu.patch
   subject: media: camss: video: check that a buffer is DMA
   长度: 正文 10 行(不含 2 行 trailer) / 最长行 74 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0007-media-camss-video-stop-the-subdevices-already-starte.patch
   subject: media: camss: video: stop the subdevices already started
   长度: 正文 9 行(不含 2 行 trailer) / 最长行 74 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0008-media-camss-vfe-add-the-gen4-block-and-SM8750-camera.patch
   subject: media: camss: vfe: add the gen4 block and SM8750 camera
   长度: 正文 11 行(不含 2 行 trailer) / 最长行 72 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0009-arm64-dts-qcom-sm8750-add-the-camera-subsystem.patch
   subject: arm64: dts: qcom: sm8750: add the camera subsystem
   长度: 正文 6 行(不含 2 行 trailer) / 最长行 74 列 / 2 段
   OK
VERDICT: RED
```

### 整改后：`patches/upstream/m4-camss-series-20261029-v3`

```
== patches/upstream/m4-camss-series-20261029-v3/0000-cover-letter.patch
   subject: media: camss: add SM8750 support
   长度: 正文 28 行(不含 1 行 trailer) / 最长行 75 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0001-dt-bindings-media-add-the-Qualcomm-SM8750-camera-sub.patch
   subject: dt-bindings: media: add the Qualcomm SM8750 camera
   长度: 正文 5 行(不含 2 行 trailer) / 最长行 72 列 / 2 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0002-media-camss-csiphy-add-CSIPHY-2.4.0-lane-settings-fo.patch
   subject: media: camss: csiphy: add CSIPHY 2.4.0 lane settings for
   长度: 正文 30 行(不含 2 行 trailer) / 最长行 75 列 / 6 段
   RED: 正文非空行 30 > 20
   RED: 段落 6 > 3
   RED: 通用驱动出现产品/平台名 'Lenovo'
   RED: 通用驱动出现产品/平台名 'TB322FC'
== patches/upstream/m4-camss-series-20261029-v3/0003-media-camss-csid-unwind-the-power-on-path-through-a-.patch
   subject: media: camss: csid: unwind the power-on path through a
   长度: 正文 9 行(不含 2 行 trailer) / 最长行 72 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0004-media-camss-csid-add-the-980-generation.patch
   subject: media: camss: csid: add the 980 generation
   长度: 正文 22 行(不含 2 行 trailer) / 最长行 73 列 / 5 段
   RED: 正文非空行 22 > 20
   RED: 段落 5 > 3
== patches/upstream/m4-camss-series-20261029-v3/0005-media-camss-csid-report-frame-starts-from-CSID.patch
   subject: media: camss: csid: report frame starts from CSID
   长度: 正文 15 行(不含 2 行 trailer) / 最长行 75 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0006-media-camss-video-check-that-a-buffer-is-DMA-contigu.patch
   subject: media: camss: video: check that a buffer is DMA
   长度: 正文 10 行(不含 2 行 trailer) / 最长行 74 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0007-media-camss-video-stop-the-subdevices-already-starte.patch
   subject: media: camss: video: stop the subdevices already started
   长度: 正文 9 行(不含 2 行 trailer) / 最长行 74 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0008-media-camss-vfe-add-the-gen4-block-and-SM8750-camera.patch
   subject: media: camss: vfe: add the gen4 block and SM8750 camera
   长度: 正文 11 行(不含 2 行 trailer) / 最长行 72 列 / 3 段
   OK
== patches/upstream/m4-camss-series-20261029-v3/0009-arm64-dts-qcom-sm8750-add-the-camera-subsystem.patch
   subject: arm64: dts: qcom: sm8750: add the camera subsystem
   长度: 正文 6 行(不含 2 行 trailer) / 最长行 74 列 / 2 段
   OK
VERDICT: RED
```

### 整改前：`patches/upstream/m6-b5-v2-20261102`

```
== patches/upstream/m6-b5-v2-20261102/0000-cover-letter.patch
   subject: drm/msm/dsi: add the bonded command path for SM8750
   长度: 正文 78 行(不含 1 行 trailer) / 最长行 75 列 / 14 段
   RED: 正文非空行 78 > 30
   RED: 段落 14 > 3
   RED: 空话/AI 腔 '[Ii]n\\s+order\\s+to': …- the four patches apply in order to 6628e7d4c6 with git am. …
== patches/upstream/m6-b5-v2-20261102/0001-drm-msm-dsi-add-per-SoC-bonded-command-path-config.patch
   subject: drm/msm/dsi: add per-SoC bonded command-path config
   长度: 正文 22 行(不含 2 行 trailer) / 最长行 74 列 / 6 段
   RED: 正文非空行 22 > 20
   RED: 段落 6 > 3
== patches/upstream/m6-b5-v2-20261102/0002-drm-msm-dsi-add-the-bonded-command-broadcast-host-op.patch
   subject: drm/msm/dsi: add the bonded command broadcast host ops
   长度: 正文 19 行(不含 2 行 trailer) / 最长行 75 列 / 5 段
   RED: 段落 5 > 3
== patches/upstream/m6-b5-v2-20261102/0003-drm-msm-dsi-route-bonded-commands-through-the-DSI-ma.patch
   subject: drm/msm/dsi: route bonded commands through the DSI
   长度: 正文 26 行(不含 2 行 trailer) / 最长行 75 列 / 5 段
   RED: 正文非空行 26 > 20
   RED: 段落 5 > 3
== patches/upstream/m6-b5-v2-20261102/0004-drm-msm-dsi-reject-bonded-commands-issued-on-the-pee.patch
   subject: drm/msm/dsi: reject bonded commands issued on the peer
   长度: 正文 12 行(不含 2 行 trailer) / 最长行 74 列 / 4 段
   RED: 段落 4 > 3
VERDICT: RED
```

### 整改后：`patches/upstream/m6-b5-v2-20261102`

```
== patches/upstream/m6-b5-v2-20261102/0000-cover-letter.patch
   subject: drm/msm/dsi: add the bonded command path for SM8750
   长度: 正文 27 行(不含 1 行 trailer) / 最长行 75 列 / 3 段
   OK
== patches/upstream/m6-b5-v2-20261102/0001-drm-msm-dsi-add-per-SoC-bonded-command-path-config.patch
   subject: drm/msm/dsi: add per-SoC bonded command-path config
   长度: 正文 22 行(不含 2 行 trailer) / 最长行 74 列 / 6 段
   RED: 正文非空行 22 > 20
   RED: 段落 6 > 3
== patches/upstream/m6-b5-v2-20261102/0002-drm-msm-dsi-add-the-bonded-command-broadcast-host-op.patch
   subject: drm/msm/dsi: add the bonded command broadcast host ops
   长度: 正文 19 行(不含 2 行 trailer) / 最长行 75 列 / 5 段
   RED: 段落 5 > 3
== patches/upstream/m6-b5-v2-20261102/0003-drm-msm-dsi-route-bonded-commands-through-the-DSI-ma.patch
   subject: drm/msm/dsi: route bonded commands through the DSI
   长度: 正文 26 行(不含 2 行 trailer) / 最长行 75 列 / 5 段
   RED: 正文非空行 26 > 20
   RED: 段落 5 > 3
== patches/upstream/m6-b5-v2-20261102/0004-drm-msm-dsi-reject-bonded-commands-issued-on-the-pee.patch
   subject: drm/msm/dsi: reject bonded commands issued on the peer
   长度: 正文 12 行(不含 2 行 trailer) / 最长行 74 列 / 4 段
   RED: 段落 4 > 3
VERDICT: RED
```

### 整改前：`archive/topics/patches-upstream/dwc3-v10-20261118`

```
== archive/topics/patches-upstream/dwc3-v10-20261118/v10-0000-cover-letter.patch
   subject: usb: dwc3: support two connectors sharing one HS data
   长度: 正文 69 行(不含 0 行 trailer) / 最长行 74 列 / 13 段
   RED: 正文非空行 69 > 30
   RED: 段落 13 > 3
   WARN: cover 提产品/平台名 'Lenovo'
   WARN: cover 提产品/平台名 'Y700'
== archive/topics/patches-upstream/dwc3-v10-20261118/v10-0001-dt-bindings-usb-snps-dwc3-describe-two-connectors-on.patch
   subject: dt-bindings: usb: snps,dwc3: describe two connectors
   长度: 正文 22 行(不含 2 行 trailer) / 最长行 74 列 / 5 段
   RED: 正文非空行 22 > 20
   RED: 段落 5 > 3
== archive/topics/patches-upstream/dwc3-v10-20261118/v10-0002-usb-roles-look-up-role-switches-attached-to-a-graph-.patch
   subject: usb: roles: look up role switches attached to a graph
   长度: 正文 16 行(不含 2 行 trailer) / 最长行 75 列 / 4 段
   RED: 段落 4 > 3
== archive/topics/patches-upstream/dwc3-v10-20261118/v10-0003-usb-dwc3-select-the-shared-HS-data-bus-with-a-mux-co.patch
   subject: usb: dwc3: select the shared HS data bus with a mux
   长度: 正文 24 行(不含 2 行 trailer) / 最长行 73 列 / 5 段
   RED: 正文非空行 24 > 20
   RED: 段落 5 > 3
VERDICT: RED
```

### 整改后：`archive/topics/patches-upstream/dwc3-v10-20261118`

```
== archive/topics/patches-upstream/dwc3-v10-20261118/v10-0000-cover-letter.patch
   subject: usb: dwc3: support two connectors sharing one HS data bus
   长度: 正文 23 行(不含 1 行 trailer) / 最长行 74 列 / 3 段
   OK
== archive/topics/patches-upstream/dwc3-v10-20261118/v10-0001-dt-bindings-usb-snps-dwc3-describe-two-connectors-on.patch
   subject: dt-bindings: usb: snps,dwc3: describe two connectors
   长度: 正文 22 行(不含 2 行 trailer) / 最长行 74 列 / 5 段
   RED: 正文非空行 22 > 20
   RED: 段落 5 > 3
== archive/topics/patches-upstream/dwc3-v10-20261118/v10-0002-usb-roles-look-up-role-switches-attached-to-a-graph-.patch
   subject: usb: roles: look up role switches attached to a graph
   长度: 正文 16 行(不含 2 行 trailer) / 最长行 75 列 / 4 段
   RED: 段落 4 > 3
== archive/topics/patches-upstream/dwc3-v10-20261118/v10-0003-usb-dwc3-select-the-shared-HS-data-bus-with-a-mux-co.patch
   subject: usb: dwc3: select the shared HS data bus with a mux
   长度: 正文 24 行(不含 2 行 trailer) / 最长行 73 列 / 5 段
   RED: 正文非空行 24 > 20
   RED: 段落 5 > 3
VERDICT: RED
```

### 整改前：`patches/upstream/charger-icl-20261125`

```
== patches/upstream/charger-icl-20261125/0000-cover-letter.patch
   subject: power: supply: qcom_battmgr: allow writing the USB
   长度: 正文 74 行(不含 1 行 trailer) / 最长行 75 列 / 15 段
   RED: 正文非空行 74 > 30
   RED: 段落 15 > 3
   WARN: cover 提产品/平台名 'Lenovo'
   WARN: cover 提产品/平台名 'Y700'
   WARN: cover 提产品/平台名 'TB322FC'
== patches/upstream/charger-icl-20261125/0001-power-supply-qcom_battmgr-allow-writing-input-current-limit.patch
   subject: power: supply: qcom_battmgr: allow writing USB input current limit
   长度: 正文 22 行(不含 2 行 trailer) / 最长行 73 列 / 4 段
   RED: 正文非空行 22 > 20
   RED: 段落 4 > 3
   WARN: 『Tested on a Lenovo Legion Y700 Gen4 (SM8」实测硬件行含产品名 'Lenovo'（灰区：仅作证据陈述）
   WARN: 『Tested on a Lenovo Legion Y700 Gen4 (SM8」实测硬件行含产品名 'Y700'（灰区：仅作证据陈述）
== patches/upstream/charger-icl-20261125/upstream-be5e7367bceb.patch
   subject: power: supply: qcom_battmgr: Allow setting the USB input current
   长度: 正文 14 行(不含 5 行 trailer) / 最长行 71 列 / 5 段
   RED: 段落 5 > 3
VERDICT: RED
```

### 整改后：`patches/upstream/charger-icl-20261125`

```
== patches/upstream/charger-icl-20261125/0000-cover-letter.patch
   subject: power: supply: qcom_battmgr: allow writing the USB input current limit
   长度: 正文 29 行(不含 1 行 trailer) / 最长行 75 列 / 3 段
   OK
== patches/upstream/charger-icl-20261125/0001-power-supply-qcom_battmgr-allow-writing-input-current-limit.patch
   subject: power: supply: qcom_battmgr: allow writing USB input current limit
   长度: 正文 22 行(不含 2 行 trailer) / 最长行 73 列 / 4 段
   RED: 正文非空行 22 > 20
   RED: 段落 4 > 3
   WARN: 『Tested on a Lenovo Legion Y700 Gen4 (SM8」实测硬件行含产品名 'Lenovo'（灰区：仅作证据陈述）
   WARN: 『Tested on a Lenovo Legion Y700 Gen4 (SM8」实测硬件行含产品名 'Y700'（灰区：仅作证据陈述）
== patches/upstream/charger-icl-20261125/upstream-be5e7367bceb.patch
   subject: power: supply: qcom_battmgr: Allow setting the USB input current
   长度: 正文 14 行(不含 5 行 trailer) / 最长行 71 列 / 5 段
   RED: 段落 5 > 3
VERDICT: RED
```

### 整改前：`patches/upstream/haptics-v3-20261118`

```
== patches/upstream/haptics-v3-20261118/0000-cover-letter.patch
   subject: Input: aw86927 - add AW86937 support and fix the AW8693X
   长度: 正文 59 行(不含 0 行 trailer) / 最长行 79 列 / 12 段
   RED: 正文非空行 59 > 30
   RED: 1 行超过 75 列（最长 79）
   RED: 段落 12 > 3
== patches/upstream/haptics-v3-20261118/0001-Input-aw86927-fix-the-7-V-boost-reference-for-AW8693.patch
   subject: Input: aw86927 - fix the 7 V boost reference for
   长度: 正文 7 行(不含 3 行 trailer) / 最长行 73 列 / 3 段
   OK
== patches/upstream/haptics-v3-20261118/0002-Input-aw86927-widen-the-AW86938-boost-mode-mask.patch
   subject: Input: aw86927 - widen the AW86938 boost mode mask
   长度: 正文 6 行(不含 3 行 trailer) / 最长行 73 列 / 1 段
   OK
== patches/upstream/haptics-v3-20261118/0003-dt-bindings-input-awinic-aw86927-document-the-AW8693.patch
   subject: dt-bindings: input: awinic,aw86927: document the
   长度: 正文 5 行(不含 3 行 trailer) / 最长行 73 列 / 2 段
   OK
== patches/upstream/haptics-v3-20261118/0004-Input-aw86927-add-support-for-Awinic-AW86937.patch
   subject: Input: aw86927 - add support for Awinic AW86937
   长度: 正文 4 行(不含 2 行 trailer) / 最长行 74 列 / 1 段
   OK
== patches/upstream/haptics-v3-20261118/0005-Input-aw86927-handle-the-AW8693X-play-and-boost-regi.patch
   subject: Input: aw86927 - handle the AW8693X play and boost
   长度: 正文 11 行(不含 2 行 trailer) / 最长行 74 列 / 3 段
   OK
== patches/upstream/haptics-v3-20261118/0006-Input-aw86927-stop-playback-over-suspend-and-on-shut.patch
   subject: Input: aw86927 - stop playback over suspend and on
   长度: 正文 20 行(不含 2 行 trailer) / 最长行 74 列 / 6 段
   RED: 段落 6 > 3
VERDICT: RED
```

### 整改后：`patches/upstream/haptics-v3-20261118`

```
== patches/upstream/haptics-v3-20261118/0000-cover-letter.patch
   subject: Input: aw86927 - add AW86937 support and fix the AW8693X layout
   长度: 正文 25 行(不含 1 行 trailer) / 最长行 75 列 / 3 段
   OK
== patches/upstream/haptics-v3-20261118/0001-Input-aw86927-fix-the-7-V-boost-reference-for-AW8693.patch
   subject: Input: aw86927 - fix the 7 V boost reference for
   长度: 正文 7 行(不含 3 行 trailer) / 最长行 73 列 / 3 段
   OK
== patches/upstream/haptics-v3-20261118/0002-Input-aw86927-widen-the-AW86938-boost-mode-mask.patch
   subject: Input: aw86927 - widen the AW86938 boost mode mask
   长度: 正文 6 行(不含 3 行 trailer) / 最长行 73 列 / 1 段
   OK
== patches/upstream/haptics-v3-20261118/0003-dt-bindings-input-awinic-aw86927-document-the-AW8693.patch
   subject: dt-bindings: input: awinic,aw86927: document the
   长度: 正文 5 行(不含 3 行 trailer) / 最长行 73 列 / 2 段
   OK
== patches/upstream/haptics-v3-20261118/0004-Input-aw86927-add-support-for-Awinic-AW86937.patch
   subject: Input: aw86927 - add support for Awinic AW86937
   长度: 正文 4 行(不含 2 行 trailer) / 最长行 74 列 / 1 段
   OK
== patches/upstream/haptics-v3-20261118/0005-Input-aw86927-handle-the-AW8693X-play-and-boost-regi.patch
   subject: Input: aw86927 - handle the AW8693X play and boost
   长度: 正文 11 行(不含 2 行 trailer) / 最长行 74 列 / 3 段
   OK
== patches/upstream/haptics-v3-20261118/0006-Input-aw86927-stop-playback-over-suspend-and-on-shut.patch
   subject: Input: aw86927 - stop playback over suspend and on
   长度: 正文 20 行(不含 2 行 trailer) / 最长行 74 列 / 6 段
   RED: 段落 6 > 3
VERDICT: RED
```

### 整改前：`patches/upstream/camss-csiphy-24-v2-20261117`

```
== patches/upstream/camss-csiphy-24-v2-20261117/0000-cover-letter.patch
   subject: phy: qcom: mipi-csi2: SM8750 2.4.0 lane table
   长度: 正文 44 行(不含 0 行 trailer) / 最长行 79 列 / 13 段
   RED: 正文非空行 44 > 30
   RED: 1 行超过 75 列（最长 79）
   RED: 段落 13 > 3
== patches/upstream/camss-csiphy-24-v2-20261117/0001-dt-bindings-phy-qcom-x1e80100-csi2-phy-add-SM8750-CS.patch
   subject: dt-bindings: phy: qcom,x1e80100-csi2-phy: add
   长度: 正文 5 行(不含 2 行 trailer) / 最长行 69 列 / 3 段
   OK
== patches/upstream/camss-csiphy-24-v2-20261117/0002-phy-qcom-mipi-csi2-add-SM8750-2.4.0-lane-settings.patch
   subject: phy: qcom: mipi-csi2: add SM8750 2.4.0 lane
   长度: 正文 17 行(不含 2 行 trailer) / 最长行 74 列 / 6 段
   RED: 段落 6 > 3
VERDICT: RED
```

### 整改后：`patches/upstream/camss-csiphy-24-v2-20261117`

```
== patches/upstream/camss-csiphy-24-v2-20261117/0000-cover-letter.patch
   subject: phy: qcom: mipi-csi2: SM8750 2.4.0 lane table
   长度: 正文 26 行(不含 1 行 trailer) / 最长行 75 列 / 3 段
   OK
== patches/upstream/camss-csiphy-24-v2-20261117/0001-dt-bindings-phy-qcom-x1e80100-csi2-phy-add-SM8750-CS.patch
   subject: dt-bindings: phy: qcom,x1e80100-csi2-phy: add
   长度: 正文 5 行(不含 2 行 trailer) / 最长行 69 列 / 3 段
   OK
== patches/upstream/camss-csiphy-24-v2-20261117/0002-phy-qcom-mipi-csi2-add-SM8750-2.4.0-lane-settings.patch
   subject: phy: qcom: mipi-csi2: add SM8750 2.4.0 lane
   长度: 正文 17 行(不含 2 行 trailer) / 最长行 74 列 / 6 段
   RED: 段落 6 > 3
VERDICT: RED
```

### 整改前：`patches/upstream/kaanapali-tnoc-periphid-20261127`

```
== patches/upstream/kaanapali-tnoc-periphid-20261127/v1-0000-cover-letter.patch
   subject: arm64: dts: qcom: kaanapali: describe the TNOC AMBA
   长度: 正文 45 行(不含 1 行 trailer) / 最长行 73 列 / 15 段
   RED: 正文非空行 45 > 30
   RED: 段落 15 > 3
== patches/upstream/kaanapali-tnoc-periphid-20261127/v1-0001-arm64-dts-qcom-kaanapali-describe-the-TNOC-AMBA-periphid.patch
   subject: arm64: dts: qcom: kaanapali: describe the TNOC AMBA
   长度: 正文 13 行(不含 2 行 trailer) / 最长行 71 列 / 4 段
   RED: 段落 4 > 3
VERDICT: RED
```

### 整改后：`patches/upstream/kaanapali-tnoc-periphid-20261127`

```
== patches/upstream/kaanapali-tnoc-periphid-20261127/v1-0000-cover-letter.patch
   subject: arm64: dts: qcom: kaanapali: describe the TNOC AMBA periphid
   长度: 正文 27 行(不含 1 行 trailer) / 最长行 75 列 / 3 段
   OK
== patches/upstream/kaanapali-tnoc-periphid-20261127/v1-0001-arm64-dts-qcom-kaanapali-describe-the-TNOC-AMBA-periphid.patch
   subject: arm64: dts: qcom: kaanapali: describe the TNOC AMBA
   长度: 正文 13 行(不含 2 行 trailer) / 最长行 71 列 / 4 段
   RED: 段落 4 > 3
VERDICT: RED
```

## 9. 本轮没做的事（口径声明）

- 没发任何补丁 / 没发任何信（§7 暂停令 ③ 未过）；没生成 SENT.md、没碰 `versions/send-approvals.tsv`。
- 没改 `scripts/msg-style-check.py`，没加 override / allow 开关；7 个系列读数下降**全部来自文本变短**。
- 没改 `TASKS/UPSTREAM.md` / `INDEX.md` / `TASKS/NEXT.md`，没跑 `scripts/gen-scripts-index.py`。
- 没 git commit（父代理收口统一提交）；工作区增量 = 7 × (cover + README) + 本报告 + 1 个 TSV。

