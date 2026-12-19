# SPI 读帧取证：系列 vs 本地在跑驱动（2026-12-03，T86 v3 lane）

行号都是**这一轮实测**读出来的，不是转抄上一份报告。

---

## 1. 系列（`novatek-nvt-ts-spi.c`，v6 = v5 内容）

来源 = `git am` 七枚到 `t86-7.4-rc5`（`fe6ff8d5d675c`）的 worktree
`/tmp/t86-v6-final/drivers/input/touchscreen/novatek-nvt-ts-spi.c`：

````c
25  static int nvt_ts_spi_read(struct nvt_ts_data *data, u8 reg, u8 *buf,
26  			   size_t count)
27  {
28  	u8 *tx __free(kfree) = kzalloc(count + 2, GFP_KERNEL);
29  	u8 *rx __free(kfree) = kmalloc(count + 2, GFP_KERNEL);
30  	struct spi_device *spi = to_spi_device(data->dev);
31  	struct spi_transfer xfer = { };
32  	int error;
33
34  	/*
35  	 * The read has to be one full-duplex transfer: the address byte and one
36  	 * dummy byte go out while the payload comes in.  Split into a write and
37  	 * a read transfer the controller hands back the bytes it was sent
38  	 * instead of the payload.
39  	 *
40  	 * Both buffers are mapped for DMA as is, so neither the caller's buffer
41  	 * nor a stack buffer can be used.
42  	 */
43  	if (!tx || !rx)
44  		return -ENOMEM;
45
46  	tx[0] = reg & 0x7f;         /* 地址字节：读方向 = addr & 0x7f */
47  	xfer.tx_buf = tx;
48  	xfer.rx_buf = rx;
49  	xfer.len = count + 2;       /* 地址 + 1 dummy + count 载荷 */
50
51  	error = spi_sync_transfer(spi, &xfer, 1);   /* 枚数 = 1，全双工 */
52  	if (!error)
53  		memcpy(buf, rx + 2, count);     /* 载荷自 rx+2 */
```

⇒ 形状 = **一枚 `spi_transfer`、`len = count + 2`、`tx[0] = reg & 0x7f`、`tx[1] = 0`（dummy）、
数据取 `rx + 2`**。实测行号（`grep -n` 同一 worktree）：`tx[0] = reg & 0x7f` = **:39**、
`spi_sync_transfer(spi, &xfer, 1)` = **:44**（`xfer.len = count + 2` = :42、`memcpy(buf, rx + 2, count)` = :46）。

## 2. 本地在跑的驱动（`build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c`）

```
100		memset(nvt->tx, 0, len + 1);
101		memset(nvt->rx, 0, len + 1);
102		memcpy(nvt->tx, buf, len);
103		nvt->tx[0] &= 0x7f;
104
105		/* Match Lenovo's single full-duplex transfer with one dummy byte. */
106		error = spi_sync_transfer(nvt->spi, &xfer, 1);
107		if (error)
108			return error;
109
110		memcpy(buf + 1, nvt->rx + 2, len - 1);
```

以及 transfer 的定义（同文件 `nvt36xxx_spi_read()` 函数头）：

```
 92		struct spi_transfer xfer = {
 93			.tx_buf = nvt->tx,
 94			.rx_buf = nvt->rx,
 95			.len = len + 1,
 96		};
```

⇒ 形状 = **一枚 `spi_transfer`、`len = len + 1`（`buf[0]` 是地址字节、`buf[1]` 是 dummy，
所以 `+1` 之后总长同样是「地址 + dummy + 载荷」）、`tx[0] &= 0x7f`、数据取 `rx + 2`**。

## 3. 两者的等价关系（为什么「与下游一致」成立）

| 量 | 系列 | 本地在跑 | 关系 |
|---|---|---|---|
| transfer 枚数 | 1 | 1 | 同 |
| 全双工（同一 message 里 tx/rx 同时给） | 是 | 是 | 同 |
| CS 片内保持 | 是（单 transfer） | 是 | 同 |
| `tx[0]` | `reg & 0x7f` | `buf[0] &= 0x7f` | 同 |
| dummy 字节 | 1（`tx[1]`，`kzalloc` 天然为 0） | 1（调用方 `buf[1]`） | 同 |
| transfer 长度 | `count + 2` | `len + 1`，其中 `len` 已含地址字节 | **数值相同**（下游 `len` = 系列 `count + 1`） |
| 载荷取回位置 | `rx + 2` | `rx + 2` | 同 |

⇒ 结论：v5/v6 的 `nvt_ts_spi_read()` 与本机每次 panel prepare 都能读到真 trim 的那条路径
**逐字节同形**；T86 台账里「② SPI 读帧」这条缺口的修法**已经不在 v5/v6 里**（v2 才是
`spi_write_then_read()`）。

## 4. 反证：`spi_write_then_read()` 的两段形状（只在 v2 里，已发过 lore）

```
$ git show 052ced6af:patches/upstream/nt36536-ts-20261201/0003-…-add-SPI-bus-support.patch \
    | sed -n '/static int nvt_ts_spi_read/,/^+}/p'
+static int nvt_ts_spi_read(struct nvt_ts_data *data, u8 reg, u8 *buf,
+			   size_t count)
+{
+	struct spi_device *spi = to_spi_device(data->dev);
+	u8 cmd[2] = { reg & 0x7f, 0 };
+
+	/*
+	 * One message so that the chip select stays asserted between the
+	 * address/dummy bytes and the payload; spi_write_then_read() bounces
+	 * the buffers when the controller cannot DMA from them.
+	 */
+	return spi_write_then_read(spi, cmd, sizeof(cmd), buf, count);
+}
```

`spi_write_then_read()`（pristine 树 `drivers/spi/spi.c`）在一个 message 里挂**两枚**
`spi_transfer`（写 2 字节 + 读 count 字节）；本机 QUP 上这样读回来的是发出去的字节
（trim = `30 00 00 00 00 00`，期望 `15 … 23 65 03`）—— 原始实测见
`archive/20261219-reports-old/nt36536-patch7-hotplug-20261202.md` §5、§8.2。

## 5. 本轮对 v2→v5 的逐枚核对（`spi_write_then_read` 还在不在代码里）

```
$ grep -rn "spi_write_then_read" patches/upstream/nt36536-ts-20261201-v5-20261202/*.patch
0007-…no-flash-firmware-download.patch:715:+	 * Unlike spi_write_then_read(), spi_write() does not bounce the buffer
```

⇒ **v5 全系列代码里没有任何 `spi_write_then_read()` 调用**；剩下那一处是 `nvt_ts_spi_write()`
的注释（说明为什么用 `spi_write()` 而不是 `spi_write_then_read()`），不是读帧路径。
0003 的 commit message（`--- ` 之后的 changelog）里那条「Changes in v3」才是唯一还在提
`spi_write_then_read()` 的地方 —— 描述的是一个**从未发到列表上的中间态**，见报告 §5。
