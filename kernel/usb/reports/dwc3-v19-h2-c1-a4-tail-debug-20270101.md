# H2-C1 A4.C K2：拒收非末命中后只读紧随一条（2027-01-01）

**宿主 C 夹具 10/10，原 K1 7/7、严格回放 8/8。** [17 个合成样例](artifacts/dwc3-v19-h2-c1-a4-tail-debug-20270101/samples.tsv)中，只有唯一末条命中产生 1 个严格 LINE；15 个诊断全部拒收，另 1 个关闭 debug 的非末命中不写。**未上机、未部署**；本项没有编译内核或模块、运行 QEMU 或读取私有设备记录。新编码不能倒推 [K1 两个 reason 6 原件](dwc3-v19-h2-c1-a4-tail-20270101.md)的命中位置、紧随内容或写者。

## 增量与边界

[0003 补丁](../patches/h2-ufs-late/0003-h2-tail-debug.patch)只对[模块源](../../general/drafts/h2-ufs-late/h2_blk_late.c)的**副本**单独应用，不是内核树补丁。`patch -p1 --fuzz=0` 与 `git apply --whitespace=error` 各在新副本得到相同文件（+66 行，原件 `85e58e31…`，副本 `e2df3190…`；[完整摘要及原回放](artifacts/dwc3-v19-h2-c1-a4-tail-debug-20270101/baseline.txt)）。未修改模块原件、包、清单、严格解析或上机入口。

1. 保留原 `match(record,n) != (seq+1 == end)` 判拒。进入该分支并置 6 **之后**，仅 `debug != 0 && seq+1 < end && n == 52` 走新路径；由比较式可知这必是非末命中。先将 52 B 和 `offset=seq-floor` 放进局部清零的 88 B 结构，再复用原 `record[2048]`。末条不匹配仍为 6；唯一末条命中的原预算检查与 `captured` 路径不变。
2. 设命中序号 `h`。沿同一快照，副本量长、原迭代器取文，各至多调用一次 `kmsg_dump_get_line`，均要求成功且 `cur_seq == h+2`，`0 < need < 2048`、`n == need`。不 rewind、不拉高 `end`、不重试。沿用 **capture 原 start**，量长前、量长后（取文前）、取文后均查 `elapsed >= 50,000,000 ns`；到线优先报超时，不能中断单次调用。若 ring 跳过 `h+1`，底层读可能已触及别条，结果必须丢弃，不能把那条当成紧随记录。
3. 只有全部检查通过才填后继长度、前缀和标志。失败保留命中、偏移和原因，后继字段清零，即使取文已覆盖 `record`。打包结果放回 `record`，`diag_n=88`、`diag_reason=9` 后仍从原拒收出口直接返回。没有回调打印、动态分配、阻塞调用或新增写入；原 `commit()` 和 `put_frame()` 不变。表中写次数只计 late commit，不含模块装载时的 ARM。

## 线格式与拒收

沿用 512 B v1 小端扇区，双身份、`floor/end`、CRC32 `[0,156)`、校验值 `[156,160)` 和全零尾部不变。只解 `kind=3, seq=9, len=88, scan_ns=52`，最后一项是**命中所需长度，不是耗时**。正文 `[68,120)` 为完整命中；`[120,156)` 是 K1 的 `<BBH32s>`：

| 绝对字节 | 字段 | 约束 |
|---|---|---|
| 120 | u8 偏移 | `h=floor+offset`；`ARM.end ≤ floor`、窗口宽 2–256、`h+1 < end`，最大偏移 254 |
| 121 | 状态和标志 | 低四位 1 成功、2 超时、3 量长失败、4 取文失败、5 推进异常；仅成功允许 `0x10` 全行匹配、`0x20` 超过 32 B；高两位必须为零 |
| 122–123 | u16 完整格式化长度 | 成功时 1–2047，失败为零 |
| 124–155 | 原始前缀 | 最多 32 B，短则零填充，失败全零；限私有原件 |

[独立解码器](../scripts/h2_ufs_tail_debug.py)使用原严格 `decode()` 验 ARM 和轮外 boot/challenge，再核诊断身份、尺寸、CRC、扇区尾、窗口、原行、状态及字段一致性。按 C `match()`，诊断允许规范零秒；不改变 [A3.2 的严格门](dwc3-v19-h2-c1-a3-frame.md)。若声明后继命中，长度及已存前缀须与命中语法兼容；缺失的后 20 B 仍依赖生产者比较，不能仅凭前缀确认。`next_match=False` 只排除相邻重复，失败为 `None`。CLI 不输出原行、前缀或身份；合法诊断返回 **3**，错误帧返回 **1**，不作证据放行。CRC 和两个一致身份不能证明执行轨迹或来源真实性。

## 可复跑的宿主对照

在 `kernel/usb/` 执行，需要小端 Linux、Python 3.10+、GNU patch、宿主 `cc`、zlib 开发头及库。测试只在临时目录生成副本和宿主程序，不需要任何设备或包：

```sh
python3 -B scripts/h2_ufs_tail_debug_test.py
python3 -B scripts/h2_ufs_diag_tail_test.py
python3 -B scripts/h2-ufs-late-verify-test.py
```

[测试驱动](../scripts/h2_ufs_tail_debug_test.py)分别编译原件与补丁副本中从 `#define FRAME_BYTES` 至 `late_init` 前的原样 C，包含 `request/prepare/match/capture/commit/put_frame`。[宿主夹具](../scripts/h2_ufs_tail_debug_host.c)提供合成 PID 1、ARM 初值、受控游标和时钟、内存扇区、zlib 校验；断言只 rewind 两次、读号与顺序固定、回调不写、commit 至多写一次。[逐项结果](artifacts/dwc3-v19-h2-c1-a4-tail-debug-20270101/debug-host.txt)：

- 宽 6、12 的所有非末位置 × 3 种后继共 48 窗口；另测最大偏移、非相邻重复、零秒、1/31/32/33/255/256/2047 B，拒绝 0/2048 B。相同 32 B 前缀和相同 52 B 长度的两条，只改后半行，标志实测从 `0x31` 变为 `0x21`。
- 分别注入量长、取文失败和两次跳号、正文短读。偏移 1 的命中后，在三处到线时，量长/取文总次数分别为 2/2、3/2、3/3，均报 2，余 1 ns 的对照保留成功位。另拒错轮、成对旧身份、空身份、坏 ARM、CRC、尾部及重算 CRC 后的矛盾字段。
- 13 组不应变化的路径逐字节比较原 C 与补丁 C 的输出及读写次数。原严格 CLI 另验唯一末条、非末、相邻重复、末条不匹配，返回码依次 0/1/1/1。原严格套件只回放既有归档，不是新 QEMU。

夹具不模拟 printk 并发、真实时延、模块注册、块层持久性或复位；原静态缓冲的跨 dump 并发一致性未证实。真实模块编译、独立审查及同 Image QEMU 由父会话另验。本项不改变连续 C0 → C1、恢复读回或其他入场条件。
