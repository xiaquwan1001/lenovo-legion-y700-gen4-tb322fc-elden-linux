# H2-C1 A3.2：UFS 晚期见证帧离线回放

**8/8 个测试方法通过；已有真机正常重启对照 1/1（ARM + LINE），已有 QEMU 5/5（2 LINE、3 保留 ARM），新增 fenced 原行 0。** 这是 [A2](dwc3-v19-h2-c1-a2-routes-20261231.md) 归档的只读复核，不是新实验。普通对照不计入 fenced；H2-C1 严格根因未证实，未部署。

## 帧有效性与证据资格

[生产者](../../general/drafts/h2-ufs-late/h2_blk_late.c) 的 `capture()` 允许更长扫描，不能据此改写[既有取证预设 §1.2–1.3](../../../forensic/reports/h2-c1-late-restart-20261230.md)。[设备回放](../scripts/h2-ufs-late-verify.py)和 [QEMU](../../../forensic/scripts/h2-ufs-late-qemu.py) 现在调用[同一解析器](../scripts/h2_ufs_late_frame.py)。`decode()` 只返回严格帧；仅生产者可编码的档位抛出 `ProducerOnly`，两端均非零退出、不报 PASS。以下假定其他字段均有效：

| LINE 档位 | `end - floor` | `scan_ns` | 判读 |
|---|---:|---:|---|
| 严格 | 1–16 | 0–4,999,999 | 仅此档可作为严格原行候选 |
| 仅生产者 | 1–256 | 0–49,999,999 | 超出严格任一项即只作诊断；5 ms 整属此档 |
| 超出生产者 | ≤0 或 ≥257 | 或 ≥50,000,000 | 拒绝；50 ms 整也拒绝 |

- 固定 512 B：v1 小端结构 160 B，CRC32 覆盖 `[0,156)`，校验值在 `[156,160)`；正文长 ≤88 B 且剩余正文区清零，另逐字节验 **`[160,512)` 全零**，不能靠 CRC 替代。只收指定 ARM=1 / LINE=2，不接收调试帧=3。boot UUID、challenge 均非零且与轮外输入逐字节相符。
- ARM 要求 `floor=seq=end`、长度和扫描时长均为零。LINE 要求 `seq=end-1`，且与本轮 ARM 配对时 `floor >= ARM.end`。设备 CLI 保留单帧用法；`--kind line --arm-frame <同轮 arm.bin>` 另验 ARM 身份和顺序。本次回放使用配对模式；原编排未改，单帧 PASS 不证明先后关系。
- 原行须含 `<0>`、规范 `%5d.%06d` 时间、`[    T1] reboot: Restarting system` 和唯一末尾 LF，合计 52 B。C `match()` 能编码秒数 0，但原两端严格规则只收 1–99,999 秒，故零秒也仅作诊断。扫描时长不是整个关机或块写入的硬超时。帧不能独立重建扫描窗口里的每条记录；无跳号和唯一末条命中仍依赖同轮生产者检查。

## 离线证据和反例

- [真机正常对照](../../../forensic/reports/artifacts/h2-c1-ufs-late-20261231/device/)：从 `reboot-request.txt` 取外部身份，分别比对 `arm.bin`、`line.bin` 和归档输出。ARM `next_seq=2722`，LINE `floor=seq=3725, end=3726, scan_ns=6094`。另验 [失败轮](../../../forensic/reports/artifacts/h2-c1-ufs-late-20261231/device-failed-run3/) 的 `line.bin` 与原 ARM 逐字节相同，不能当 LINE。
- [QEMU 存档](../../../forensic/reports/artifacts/h2-c1-ufs-late-20261231/qemu/)：5 轮各自不同的 boot 和 challenge。复算 `serial.log` 哈希，走与运行时相同的 `verify_result()`，核验身份、ARM/GO/停止顺序、QMP、退出码与 `<8>` 仿写。2 次 restart 均为 `306/306/307`，扫描 278448 / 271728 ns；独立从 PL011 取唯一且在 GO 后的 `<0>` 原行，只归一化 CRLF → LF，再与块帧逐字节比较，不用 `run.json` 的 `line` 代替。command、poweroff、no-time 均见对应串口负例，只保留 `end=305` 的 ARM。正例仅存最终扇区，握手时的 ARM 序号来自 `run.json`，不能事后重验已被覆盖的 ARM 字节。
- [测试](../scripts/h2-ufs-late-verify-test.py)覆盖 5 种窗口 × 7 种时长（含 16/17/256/257、5/50 ms 前一纳秒、整值和后一纳秒），以及错身份/空 UUID、坏 CRC、非零正文填充和扇区尾、长度/类型/序号异常、伪行、改时间后重算 CRC、串口缺失/重复/错序、负例误写 LINE。临时变异不写回归档。

**不能据此补齐 [A1 因果验收](dwc3-v19-h2-c1-a1-causal-plan-20261230.md#支持控制台反压为主要根因)**：还须同条件 fresh RAM、独立 WLAN 和同态 fenced 的 F0/F1 各至少两轮，F0 稳定出现目标写等待，F1 无该等待且具备同轮关机里程碑、严格原行和限时回生产证据，并满足 trace 与正常对照约束。QEMU、普通重启、旧 UUID、仅 ARM 或宽档均不可替代。

### 2027-01-01：干净检出回放

首次复跑在 `setUpClass` 报 `arm.bin` 不存在，0/8 执行。归档规则排除 `.bin` 和 `.log`；现将本地 A2 原件无损导出成可入库的测试向量，不向报告目录回填未跟踪文件：

- 正常轮和失败轮分别取 `device/out/h2-ufs-late/device-run-{7,3}`；两轮各核对同轮 `arm.txt`、`window.txt`，正常轮另核 `reboot-request.txt` 和 `line.txt` 与归档全等。原 512 B 扇区逐字节转为 `{arm,line}.hex.txt`，CLI 测试仅在临时目录解码。失败轮的两份扇区仍相同，仅核该轮 ARM 回执的 boot、序号、帧形和 CRC；归档无独立 challenge，不作外部身份验证。
- 取同目录 `qemu-final` 五轮，逐轮核 `run.json` 全等、原 PL011 全文 SHA-256 与该轮记录相同；每轮 `replay.json` 保存带 CRLF 的独立串口行和原 `blk.raw` 首 512 B 十六进制。测试仍复算全串口摘要，未从 `line` 字段生成帧或串口。

仓根复跑（仅 Python 标准库；未编译、未启动虚拟机、未访问设备）：

```sh
python3 kernel/usb/scripts/h2-ufs-late-verify-test.py
# Ran 8 tests ... OK
```
