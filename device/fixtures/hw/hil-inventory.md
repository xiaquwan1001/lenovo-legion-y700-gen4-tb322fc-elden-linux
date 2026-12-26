# HIL 夹具清单与未执行标签（device/fixtures/hw）

> 状态口径：本文件只是**清单与契约**，不含二进制、不代表已采购/已接线/已执行。
> 所有条目当前一律：`hil=not-executed`；未执行前的用例保留 `physical_residual=unverified`
> （或 `human-only`），不得写成「硬件通路已验证」。执行后需在 `device/reports/artifacts/hil-*`
> 落证据并写 `hil=executed(<设备+日期>)`。

## 清单

| ID | 夹具 | 用途/覆盖 | 当前状态 | 归属层 |
|---|---|---|---|---|
| HIL-1 | 3.5 mm TRRS 环回线 + 假负载 | 耳机输出→线路输入客观测量（codec 模拟通路，`audio_metrics`） | **未采购/未执行** (`hil=not-executed`) | L3 |
| HIL-2 | USB 声卡 / line-in + 假麦头 | 录音通路与外部信号源，左右分离/串音基线 | **未采购/未执行** (`hil=not-executed`) | L3 |
| HIL-3 | Pico HID / 继电器（音量/电源键） | 真机 UEFI 菜单、锁屏/亮灭屏硬件键语义 | **未执行** (`hil=not-executed`) | L3 |
| HIL-4 | USB 摄像头 + OCR | 真机 logo/黑屏/屏幕文字（`screen_has_text`，无 OCR 只 SKIP） | **未执行** (`hil=not-executed`) | L3/L4 |
| HIL-5 | USB-C/DP 切换器 + 外接屏 | 真 DP 热插拔/多输出（P2-1/P2-2） | **未执行** (`hil=not-executed`) | L3 |
| HIL-6 | 继电器 USB 插拔夹具 | 3.5 mm/OTG 插拔与枚举边界 | **未执行** (`hil=not-executed`) | L3 |
| HIL-7 | 电源/串口监控（可选） | HIL 掉电/断链检测（状态机 `idle→ready→actuated→restored`，掉电/断链 BLOCKED） | **未执行** (`hil=not-executed`) | L3 |

## 约束（P2 纳入时）

1. HIL 夹具动作与设备用例共用同一把 `device-lock`（`device/scripts/lib-device-lock.sh`），不与人抢设备。
2. 掉电/断链/夹具状态不确定 ⇒ `BLOCKED`（rc=4），不得继续投输入。
3. 恢复阶段必须回到 `restored` 状态并读回（夹具状态 + 设备 snapshot），失败写 `RESTORE_FAIL`。
4. 任何 HIL 接线/标定/执行属**人工门**：需用户确认后才进行；本清单不构成授权。
5. 物理残余（触摸压力/手感、SSC 硬件通路、真 codec 模拟、Mu UEFI/ABL 显示与真按键、主观听感）
   继续保留 `physical_residual=unverified|human-only`。
