# novatek-nvt-ts 扩展系列 v5 —— 机器人评审两条 `[Low]` 的清理件（2026-12-02）

> **状态：备件，未投递。** 7 枚 Subject 均为 `[PATCH v5 N/7]`，基底 = **torvalds 7.4-rc5** `fe6ff8d5d675c`。
> 内容 = v4（2026-12-02T06:14Z 已实发，7/7 `Result: 250`，MID `<20261202061414.548247-1..7>`）**原样七枚** +
> 两处 `cleanup.h` 写法清理（改动只在 3/7 与 7/7，其余五枚 hunk 逐字未变）。

## 1. 为什么有这一版

v4 发出后 sashiko 在 v4 线程上又给 2 条 `[Low]`（均非缺陷，属 `cleanup.h` 写法/惯例）：

| key | 对象 | 结论首句（照抄扫描输出） | 判定 |
|---|---|---|---|
| `e367d4df44d6505e` | 3/7 `nvt_ts_spi_read()` | `Input: novatek-nvt-ts - open-coded kzalloc() and kfree() in …` | **成立** |
| `3ee99b41a9b247dc` | 7/7 `nvt_ts_fw_upload()` | `Input: novatek-nvt-ts - define and init __free() xfer in …` | **成立** |

原文（lore `20261202061414.548247` 线程，两封 `sashiko-outbox-24495{4,5}@kernel.org`）的要求：
3/7 用 `__free(kfree)` 管 tx/rx、把 tx 改用 `kzalloc()` 从而去掉 `memset()` 和 `out:` 标签；7/7 把
`u8 *xfer __free(kfree) = NULL;` 改成在分配点一条语句定义并初始化。两处都照办。

## 2. v4 → v5 的代码差（`diff` 全量，`logs/v4-vs-v5.diff`）

```diff
--- a/drivers/input/touchscreen/novatek-nvt-ts-spi.c   (3/7)
@@ -18,9 +18,10 @@ nvt_ts_spi_read()
 {
+	u8 *tx __free(kfree) = kzalloc(count + 2, GFP_KERNEL);
+	u8 *rx __free(kfree) = kmalloc(count + 2, GFP_KERNEL);
 	struct spi_device *spi = to_spi_device(data->dev);
 	struct spi_transfer xfer = { };
-	u8 *tx, *rx;
 	int error;
@@
-	tx = kmalloc(count + 2, GFP_KERNEL);
-	rx = kmalloc(count + 2, GFP_KERNEL);
-	if (!tx || !rx) {
-		error = -ENOMEM;
-		goto out;
-	}
+	if (!tx || !rx)
+		return -ENOMEM;

-	memset(tx, 0, count + 2);
 	tx[0] = reg & 0x7f;
@@
 	error = spi_sync_transfer(spi, &xfer, 1);
 	if (!error)
 		memcpy(buf, rx + 2, count);
-out:
-	kfree(rx);
-	kfree(tx);

 	return error;
```

```diff
--- a/drivers/input/touchscreen/novatek-nvt-ts-core.c   (7/7)
@@ nvt_ts_fw_upload()
-	u8 *xfer __free(kfree) = NULL;
+	u8 *xfer __free(kfree) = kmalloc(NVT_TS_FW_XFER_LEN + 1, GFP_KERNEL);
@@
+	if (!xfer)
+		return -ENOMEM;
+
 	error = nvt_ts_fw_parse(fw, partitions, &num_partitions, &cascade);
 	if (error)
 		return error;

-	xfer = kmalloc(NVT_TS_FW_XFER_LEN + 1, GFP_KERNEL);
-	if (!xfer)
-		return -ENOMEM;
-
 	error = nvt_ts_fw_identify(data);
```

两处**行为等价**：`tx[0]` 仍是唯一要显式写的字节（`kzalloc()` 覆盖原来的 `memset()`），传输长度 `xfer.len`
本来就显式给出；`xfer` 的分配点提前到函数入口，解析失败时由 `__free(kfree)` 释放（原来那条路径根本不分配）。

`__free()` 变量放在其它声明之前是刻意的：`checkpatch.pl` 的声明判据（`scripts/checkpatch.pl:4203-4217`）
不认识 `__free()` 属性，`__free()` 行出现在普通声明**之后**会被误判成语句、报一条
`Missing a blank line after declarations`；树内先例同样把它放在首位（`drivers/accel/ethosu/ethosu_gem.c:390`
`struct ethosu_validated_cmdstream_info __free(kfree) *info = kzalloc_obj(*info);` 是函数体第一条声明）。

## 3. 门禁（原始输出全在 `logs/`）

| 门 | 命令 | 结果 |
|---|---|---|
| apply（累积） | `git apply --check` 逐枚 + `git apply`（`/tmp/nvt-v5-check` @ `fe6ff8d5d675c`，前序先落树） | **7/7 rc=0**；全系列落树后与 v5 提交树的 tree hash 相同（`1696d0a946f6b9b8af1557f69cf0cbec07b48ed3`）⇒ 七枚 patch 文件逐字再现 v5 提交 |
| checkpatch | `linux/scripts/checkpatch.pl --strict --no-tree --no-signoff <每枚>` | **7/7 `0 errors`**；2 W = 3/7「新增文件 MAINTAINERS 提示」+ 7/7「binding 文档应单独一枚」，**均继承自 v4**（`logs/checkpatch-v4-control.log` 对 v4 原件复跑同两条） |
| 编译 | `make O=/tmp/v5gate ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 M=drivers/input/touchscreen novatek-nvt-ts-{core,i2c,spi}.o` | **rc=0，0 warning** |
| msg-style | `scripts/msg-style-check.py <本目录>` | **VERDICT: GREEN**（7/7 OK；v4 目录对照同为 GREEN） |

`dt_binding_check` 本轮**未重跑**：4/7、6/7 的 hunk 与 v4 逐字相同（§2 的两份 diff 之外无改动），
v4 的 rc=0 记录见 `archive/20261219-reports-old/nt36536-ts-v4-bot-review-20261202.md` §4。

## 4. 与旧目录的关系（发送面）

- `patches/upstream/nt36536-ts-20261201/` 保持不动 = **v4 已发审计件**（含 `SEND.sh`、`logs/sent-*`、`logs/v3b/v3c` 门禁）。
- 本目录只有 7 枚 patch + `README.md` + `logs/`，**没有** `SEND.sh`：那支脚本的 `SERIES="nt36536-ts-20261201"`
  是目录 basename，直接复制过来会指向旧代次/旧批准指纹。要发本版时按下面的名字走完整链路：

```
scripts/send-preflight.sh --name nt36536-ts-20261201-v5-20261202 \
        --series patches/upstream/nt36536-ts-20261201-v5-20261202
scripts/send-approval.sh --request --series patches/upstream/nt36536-ts-20261201-v5-20261202   # 用户二次核对
```

（`send-approval` 已有 v3/v4 的指纹，本版内容指纹与 v4 `eaa22831…` 不同 ⇒ 需重新批准。）
