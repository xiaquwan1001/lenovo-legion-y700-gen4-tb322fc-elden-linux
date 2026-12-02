# nt36536-ts v3c —— 分区载荷长度（`size + 1`）修进 v3 并真机自证（2026-12-02）

> **§0 三行必读**
> **① 语义判定（不是猜）：容器里的「长度」字是分区末字节在文件里的偏移，不是字节数。** 判据 = 镜像自证的
> 两处几何关系（§1.2）：级联镜像的两个头描述符载荷恰好各等于 `limit`；DLM 的 SRAM 末尾 `0x1158c0` 逐字出现在
> 镜像 0xf0 处，正是下一个分区（头拷贝）的 SRAM 地址。因此**每个分区都要灌 `size + 1` 字节**。
> **② `.write` 契约里的 `buf[0]` 是地址字节，但地址字节由调用方（`nvt_ts_fw_write_partition()`）自己算进 count
> ——那处 `+1` 与地址字节无关**（§1.1）。所以修法不是「把地址算进长度」，而是补上载荷最后一字节。
> **③ 真机自证（零 shim、零重启、零刷写）**：修后的 v3 编出三个 ko（vermagic 逐字 = 在机内核）→ unbind 旧内建 →
> insmod → 打开 evdev ⇒ dmesg 出现 `cascade strap 02` → **`firmware 1a.01 event protocol f1 PID 6097`**，
> 且**没有** `auto-copy timed out`；同一次 25 s 窗口抓到 **5112 字节**事件流（§4）。**真触点判定仍归用户手指**（§7）。

设备 TB322FC/elden，在机内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`；全程未启新内核、未 kexec、未 fastboot、
未刷写、未 reboot；未改 `/lib/modules`（新模块只在 `/tmp/nvt-hot/v3/`）；未发任何邮件；未碰 `TASKS/`、`INDEX.md`、
`scripts/bot-review-check.py`、`versions/bot-review-handled.tsv`。

- 系列 = `patches/upstream/nt36536-ts-20261201/`（**版本号仍是 `[PATCH v3 N/7]`**，不升 v4）
- 代码面改动 = **1 行**（`size` → `size + 1`）+ 6 行注释；门禁原始日志 = `logs/v3c-gates-20261202/`
- 设备侧原始日志与镜像解析 = `reports/artifacts/nt36536-v3c-20261202/`

---

## 1. 语义判定：长度字到底含什么

### 1.1 `.write` 原语与 count 的归属（读代码，不推）

`drivers/input/touchscreen/novatek-nvt-ts-core.c`（v3b 终态）：

```c
	static int nvt_ts_fw_write_partition(..., u8 *xfer)
	{
		size_t remaining = partition->size;
		...
		while (remaining) {
			size_t len = min_t(size_t, remaining, NVT_TS_FW_XFER_LEN);

			error = nvt_ts_fw_set_page(data, sram_addr);
			...
			xfer[0] = (sram_addr & 0x7f) | BIT(7);
			memcpy(xfer + 1, fw->data + file_offs, len);

			error = nvt_ts_write_data(data, xfer, len + 1);
```

- `bus_ops.write()`（= `.write` 原语）的契约里 `buf[0]` **是**地址字节（page 内地址 + `BIT(7)` 写标志），
  **且 count 含这个地址字节**：调用方传的是 `len + 1`。
- 因此 `remaining` / `partition->size` 量的是**从镜像拷出来的载荷字节数**，与地址字节无关。
  所以「把地址字节算进长度」这个解法**不成立**（地址字节早已由调用方 +1 计过）；`+1` 补的只能是载荷。
  上一轮把这段 `size + 1` 记为「诊断 shim、机理未证」，本轮把它定成格式语义（§1.2）。

### 1.2 `size` 从固件头的哪来、+1 对所有分区是否成立（读镜像）

`nvt_ts_fw_parse()` 读法（与在跑的原厂驱动 `build/daily/.../novatek-nvt36xxx-spi.c:298-370` 同）：主分区
`len = le32(data + pos + 8)`（ILM @0x08、DLM @0x14），流水线分区 `le32(data + pos + 4)`，级联描述符 `le32(data + pos + 4)`。
把 `backup/fw/vendor/firmware/novatek_ts_csot_3k_fw.bin`（253952 B，sha256 `413216d0…08dc`）按同样规则解开
（脚本 + 输出 = `reports/artifacts/nt36536-v3c-20261202/fw-partition-map.{py,txt}`）：

```
file size      253952      header_end 0x250      cascade image True      limit (one header) 0x100

descriptor          file_offs       sram   len word    payload  payload range / check
header0[0x0]              592          0     130091     130092  [592, 130684) sram [0x0, 0x1fc2c)
header0[0xc]           139264    1048576      88255      88256  [139264, 227520) sram [0x100000, 0x1158c0)
header1[0xf0]               0    1136832        255        256  [0, 256) sram [0x1158c0, 0x1159c0) header copy: payload 256 == limit 256
header1[0x1f0]            256    1137088        255        256  [256, 512) sram [0x1159c0, 0x115ac0) header copy: payload 256 == limit 256

ILM sram end   0x1fc2c (0 + 130091 + 1)
DLM sram end   0x1158c0 (0x100000 + 88255 + 1)
DLM sram end value appears in the image at 0xf0
```

两条互相独立的判据，都只与 `size + 1` 自洽：

| # | 事实 | 若按 `size`（不加 1）会怎样 |
|---|---|---|
| 1 | 级联镜像的**两个头各占 `limit` = 0x100 字节**（`nvt_ts_fw_parse()` 用「从文件头 0 拷数据」的那条描述符独立算出 `limit`），两个头描述符的 `len word` 都是 255 | 每个头只灌 255 字节，比独立算出的 `limit` 少 1 字节，且第二个头的 `file_offs == limit` 这条校验就说不通了 |
| 2 | DLM 的 SRAM 末尾 = `0x100000 + 88255 + 1 = 0x1158c0`，而 **`0x1158c0` 逐字出现在镜像 0xf0 处**，正是「头拷贝」描述符的 SRAM 地址（下一个被写对象） | DLM 末尾变 `0x1158bf`，而 `0x1158bf` 在镜像里出现 **0** 次（`0x1158c0` 出现 1 次，就在 0xf0） |

⇒ **长度字 = 末字节偏移（count − 1），对所有分区成立**（4 个描述符全覆盖，不是 ILM/DLM 特例）。

> 另外记一笔**不作判据**的观察：ILM 载荷最后一字节 `file_offs + size` = 130683 处是 `0x04`，其后到 DLM 起点
> （139264）之间 8581 字节里只有它一个非零，看起来像「载荷正好在这儿收尾」；但这段数据本身（`… 02 02 02 03 03 03 04 04`）
> 不像规则填充，**不足以单独支撑长度结论**，只作旁证。
另：长度寄存器（`NVT_TS_FW_ILM/DLM_LENGTH_ADDR`）在**当前系列与在跑原厂驱动里写的都是同一个字**（原厂 `~:331`、
系列 `nvt_ts_fw_set_crc_banks()`），两者字节级一致。

### 1.3 两案选一：为什么改在 write，而不在 parse 归一

| 案 | 内容 | 结论 |
|---|---|---|
| A（**选中**） | `nvt_ts_fw_write_partition()` 里 `remaining = partition->size + 1`，`partition->size` 保持「镜像里的长度字」原义 | ✔ |
| B（否决） | `nvt_ts_fw_add_partition()` 里把 `size` 归一成「字节数」，寄存器那侧再写 `size - 1` | ✘ |

选 A 的三条理由：

1. **寄存器值必须逐字节等于在跑的原厂驱动**：长度寄存器写的就是这个字（`partition->size`）。B 案要么改变写进寄存器的值
   （未经真机验证的新变量，而下载链正是靠这个寄存器工作），要么在寄存器处再加一个魔法 `-1`，比注释一处 `+1` 更难读。
2. **`+1` 只属于「拷载荷」这一件事**：`size` 在别处（边界检查 `size >= fw->size - file_offs`、SRAM 上界
   `size > 0x7fffff - sram_addr`）都是「按镜像字长的量」；其中 `size >= fw->size - file_offs` 恰好保证
   `file_offs + size + 1 <= fw->size`，即 A 案读最后一字节仍在镜像内（不需要动边界检查）。
3. **与 I2C 侧兼容**：解析/下载只在 `firmware-name` 存在的 no-flash 路径上跑；寄存器写入不变 ⇒ 对已有 NT36672A
   （flash 型）零影响，不引入「长度语义变了」的跨总线歧义。

改动落地（`git diff` 本仓）：

```diff
-	size_t remaining = partition->size;
+	/*
+	 * The container stores the file offset of the last byte of a
+	 * partition, not its length: both headers of a cascade image are
+	 * `limit` bytes long and carry limit - 1, and the length registers are
+	 * programmed with the same value.  Copy that last byte as well, the
+	 * boot loader does not start the automatic copy without it.
+	 */
+	size_t remaining = partition->size + 1;
```

`Changes in v3` 同步补一条（同一枚 0007）：

```
- upload the last byte of every partition: the length field in the container
  is the offset of that byte, not the number of bytes, so the payload is one
  byte longer than the field says.  Without it the boot loader never started
  the automatic copy and the upload timed out on the hardware.
```

`README.md` 加 v3c 段、`SEND.sh` 头注释加 v3c 三行；patch 的 diffstat 同步成 `541`/`580`
（`git apply --numstat` 复核：core 541+/1−、spi 24+、i2c/h 6+、binding 8+/1−、Kconfig 1+）。

---

## 2. 门禁：六道全部重跑（原始日志在 `patches/upstream/nt36536-ts-20261201/logs/v3c-gates-20261202/`）

判据树 = **pristine torvalds 7.4-rc5 `fe6ff8d5d675c`**（worktree `/tmp/nvt-v3c-gate`，取自
`~/elden-cache/src/geekidos-linux`；用后可 `git checkout -- . && git clean -fdq` 复原）。

| 门 | 命令 | 读数 |
|---|---|---|
| 累积 apply | 七枚逐枚 `git apply --check` + `git apply` | **7/7 `[ok]`**（`v3c-apply-check.log`） |
| arm64 `W=1` | `make -j12 W=1 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- M=drivers/input/touchscreen KBUILD_MODPOST_WARN=1 modules` | rc=0，`CC/LD` 全绿，**我们三文件 0 warning**；只有基底内核没编过导致的 modpost `undefined` 噪声（`v3c-modules-arm64-w1.log`） |
| `checkpatch --strict` | 逐枚 `scripts/checkpatch.pl --no-tree --strict -`（`v3c-checkpatch-strict.log`） | 0001/0002/0004/0005/0006 = **0E/0W**；0003 = 0E/**1W**（新文件 ⇒ MAINTAINERS 提示，与 v3b 同）；0007 = 0E/**1W**（binding 应与驱动分两枚，6 行属性声明，与 v3b 同）。**没有新增警告** |
| `dt_binding_check` | `make -j8 ARCH=arm64 … dt_binding_check DT_SCHEMA_FILES=…/novatek,nvt-ts.yaml` | rc=0，`SCHEMA/CHKDT/LINT/STYLE/DTEX/DTC` 全过（`v3c-dtbcheck.log`）—— 本轮未改 binding，按既有口径陪跑 |
| `msg-style-check.py` | 逐枚 | **7/7 `VERDICT: GREEN`**（`v3c-msg-style.log`） |
| `send-preflight.sh` | `bash scripts/send-preflight.sh --series patches/upstream/nt36536-ts-20261201` | **`VERDICT: OK`**、`PREFLIGHT_OK nt36536-ts-20261201 …/nt36536-ts-20261201-20261202T025851Z.txt 20261202T025851Z`，G1/G2/G3/G5 逐枚 `[ok]`、G6 `[ok]`（`v3c-send-preflight.log`） |
| `bot-review-check.py` | `--series … --done-ledger versions/bot-review-handled.tsv --cache $(mktemp -d)` | **rc=0**，`小结：1 个目标，未核 0，机器人结论 17 条（未处理 0：High 0 / Medium 0 / Low 0）`（`v3c-bot-review.log`） |

> 纪律：本轮**未发信**。preflight receipt 只是门 0 的绿，`SEND.sh` 门 1 仍会拒发（内容指纹已变，需
> `send-approval --request` + 用户二次核对）。

---

## 3. 设备侧构建（零 shim，vermagic 逐字等于在机内核）

- 树 = `/tmp/nvt-hotplug/tree-v3`（`pristine-7.3.6` + 七枚 + `devm_kzalloc` 那一处 backport），把 `novatek-nvt-ts-core.c`
  的这一段替换成**系列 v3c 的原文**（含注释），`diff` 与门禁树该段**逐字相同**（`SECTION_IDENTICAL`）。
- `CONFIG_LOCALVERSION="-debug-vk189-suspend-ga6726a2def8f"`、`# CONFIG_LOCALVERSION_AUTO is not set`（沿用上一 lane 的钉法）；
  `include/config/kernel.release` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`。
- `build-slot take y700-elden:nvt-v3c --jobs 12` → `make -j12 W=1 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- …`（只编三个 .ko）→ 收工 `build-slot drop`。

| 模块 | sha256 | `modinfo -F vermagic` |
|---|---|---|
| `novatek-nvt-ts-core.ko`（v3c） | `26baff71da1070217ae7f0368d362343e1c0c25a80d6f66f00e68fcfa8337298` | `7.3.6-debug-vk189-suspend-ga6726a2def8f SMP preempt mod_unload aarch64` |
| `novatek-nvt-ts-spi.ko`（与 v3b 同） | `e6626a3ea739a6876ddc8814210082e5a577e3073c460911ec0868372dc4ab39` | 同上 |

（core 的 sha 与 v3b `69f834…` / 诊断 shim `5b29a8…` 不同：注释进了 debug info，代码生成不变。）

---

## 4. 真机自证（正面对照：修后 evdev 打开即走完下载链）

做法 = 沿用上一 lane 的零重启热插拔脚本（`/tmp/nvt-hot/` 的 `v3-hotplug.sh` 副本，只把日志/裸流换成 v3c 文件名，
并在抓到事件后加 `hexdump -C`）：面板点亮 → unbind 旧内建 `novatek-nvt36xxx-spi` → `insmod` core+spi →
打开新节点的 evdev（`nvt_ts_start()` 在这一步跑固件下载）→ 抓 25 s 原始事件 → 无论成败都回滚。
原始日志全文 = `reports/artifacts/nt36536-v3c-20261202/v3c-hotplug.log`；下面是该文件去掉 `od` 那 3 行、`ueventd
Cannot chown` 2 行与 1 行 `sed` 报错（见下「判读」第 4 条）后的内容，`hexdump` 段只保留前 0x90 字节：

```
=== 11:01:09 user-touch.sh 25s ===
--- unbinding the built-in driver and loading the test build
    dynamic-debug enabled sites: 4
--- test-build event node: /dev/input/event8
    nothing opened the node yet; opening it ourselves
--- TOUCH THE SCREEN NOW (remainder of 25s)
--- raw events captured: 5112 bytes
--- hexdump -C of the captured stream
00000000  fd 89 0f 6b 00 00 00 00  b3 ca 07 00 00 00 00 00  |...k............|
00000010  03 00 39 00 00 00 00 00  fd 89 0f 6b 00 00 00 00  |..9........k....|
00000020  b3 ca 07 00 00 00 00 00  03 00 35 00 2a 17 00 00  |..........5.*...|
00000030  fd 89 0f 6b 00 00 00 00  b3 ca 07 00 00 00 00 00  |...k............|
00000040  03 00 36 00 42 2c 00 00  fd 89 0f 6b 00 00 00 00  |..6.B,.....k....|
00000050  b3 ca 07 00 00 00 00 00  03 00 30 00 02 00 00 00  |..........0.....|
00000060  fd 89 0f 6b 00 00 00 00  b3 ca 07 00 00 00 00 00  |...k............|
00000070  01 00 4a 01 01 00 00 00  fd 89 0f 6b 00 00 00 00  |..J........k....|
00000080  b3 ca 07 00 00 00 00 00  03 00 00 00 2a 17 00 00  |............*...|
--- module identity
  novatek-nvt-ts-core.ko: 26baff71da1070217ae7f0368d362343e1c0c25a80d6f66f00e68fcfa8337298
  novatek-nvt-ts-spi.ko: e6626a3ea739a6876ddc8814210082e5a577e3073c460911ec0868372dc4ab39
--- dmesg from this run
[92217.725018] [T1160571] NVTHOT user-touch 1796180471 begin
[92217.776088] [T1160621] novatek-nvt-ts-spi spi0.0: supply vcc not found, using dummy regulator
[92217.776150] [T1160621] novatek-nvt-ts-spi spi0.0: supply iovcc not found, using dummy regulator
[92217.882827] [T1160621] input: spi0.0 as /devices/platform/soc@0/ac0000.geniqup/a90000.spi/spi_master/spi0/spi0.0/input/input454
[92217.903158] [T1160619] novatek-nvt-ts-spi spi0.0: cascade strap 02
[92218.104306] [T1160619] novatek-nvt-ts-spi spi0.0: firmware 1a.01 event protocol f1 PID 6097
[92242.923678] [T1160571] NVTHOT user-touch 1796180471 end
VERDICT: touch-bytes=5112 download-seen=0
```

判读：

- `cascade strap 02`（trim 校验通过后才会读它，v3b 的 trim 失败会打 `unexpected trim ID`，本轮**没有**这一行）
  → **`firmware 1a.01 event protocol f1 PID 6097`**，并且**没有** `auto-copy timed out` / `reset state timeout`
  ⇒ SRAM 传输、级联自动拷贝、boot-ready、复位状态、`fwinfo` 五步全过；
- PID `6097` 与在跑原厂驱动读到的一致（`firmware version 1a.01 event protocol f1 PID 6097`）；
- 事件流 5112 字节，逐条按 `struct input_event`（16 B：`time` 8 + `type` 2 + `code` 2 + `value` 4）解码：
  `EV_ABS/ABS_MT_TRACKING_ID`(0x39)=0、`EV_ABS/ABS_MT_POSITION_X`(0x35)=0x172a=5930、
  `EV_ABS/ABS_MT_POSITION_Y`(0x36)=0x2c42=11330、`EV_ABS/ABS_MT_TOUCH_MAJOR`(0x30)=2、
  `EV_KEY/BTN_TOUCH`(0x14a)=1 —— **即节点上确有带位置/槽位的触点事件流**（§7 的边界）；
- `download-seen=0` 是脚本里那句 `dmesg | sed -n "/$MARK begin/,…"` 在本机 sed 上**表达式报错**导致的计数假 0
  （日志里 `sed：-e 表达式 #1，字符 40：未终止的地址正则表达式`），不是「没抓到下载」——同一段 dmesg 原文就在上面。
  后续 negctl 脚本改用 `awk index()` 绕开（见 §5）。

---

## 5. 反面对照：`firmware-name` optional（blob 挪走 ⇒ ENOENT + `dev_err`，不致命）

**顺序很关键**（踩了一次才定清）：`nvt_ts_start()` 只在 evdev **第一次 open** 时跑下载；节点一旦被别的进程
（phoc/droidloom）持开，后续 `cat` 只是读事件，**不会重新 request_firmware**。前两次按老脚本顺序
（先 insmod、后 `mv` blob 再 open）只证明了「open 卡住/无错」，**拿不到 ENOENT**。
正确顺序 = **先挪走 blob，再 insmod**，让这个模块实例的第一次 open 就撞空。

脚本 `/tmp/nvt-hot/v3c-negctl3.sh`（POSIX sh，`device-ctl put` 部署），原始日志 =
`reports/artifacts/nt36536-v3c-20261202/v3c-negctl3.log`，**全文照抄**（未删行）：

```
dpms=On
=== 11:09:39 v3c negctl3 (blob gone before the first open) ===
dpms=On
modules before: 0
--- mv blob away
mv rc=0
--- unbind the built-in driver, then load the module with no blob present
unbind rc=0
core rc=0
spi rc=0
driver=/sys/bus/spi/drivers/novatek-nvt-ts-spi
ev=/dev/input/event8
--- dmesg right after probe (no open yet)
[92726.139606] [T1175723] novatek-nvt-ts-spi spi0.0: Direct firmware load for novatek_ts_csot_3k_fw.bin failed with error -2
[92726.139615] [T1175723] novatek-nvt-ts-spi spi0.0: failed to load novatek_ts_csot_3k_fw.bin: -2
[92726.184657] [T1175724] novatek-nvt-ts-spi spi0.0: Direct firmware load for novatek_ts_csot_3k_fw.bin failed with error -2
[92726.184666] [T1175724] novatek-nvt-ts-spi spi0.0: failed to load novatek_ts_csot_3k_fw.bin: -2
[92726.206563] [    T716] novatek-nvt-ts-spi spi0.0: Direct firmware load for novatek_ts_csot_3k_fw.bin failed with error -2
[92726.206584] [    T716] novatek-nvt-ts-spi spi0.0: failed to load novatek_ts_csot_3k_fw.bin: -2
--- open the node with the blob still missing
open-without-blob rc=1
modules=2 driver=/sys/bus/spi/drivers/novatek-nvt-ts-spi
input node still present: 1
--- mv blob back
mv rc=0
413216d0e8738078414fa681262439ab6d1c181f02974215e0394f102fcc08dc  /lib/firmware/novatek_ts_csot_3k_fw.bin
open-with-blob rc=124 (124 = open succeeded)
--- dmesg (this run)
[92725.976534] [T1175717] novatek-nvt-ts-spi spi0.0: supply vcc not found, using dummy regulator
[92725.976590] [T1175717] novatek-nvt-ts-spi spi0.0: supply iovcc not found, using dummy regulator
[92726.082847] [T1175720] novatek-nvt-ts-spi spi0.0: Direct firmware load for novatek_ts_csot_3k_fw.bin failed with error -2
[92726.082856] [T1175720] novatek-nvt-ts-spi spi0.0: failed to load novatek_ts_csot_3k_fw.bin: -2
[92726.139606] [T1175723] novatek-nvt-ts-spi spi0.0: Direct firmware load for novatek_ts_csot_3k_fw.bin failed with error -2
[92726.139615] [T1175723] novatek-nvt-ts-spi spi0.0: failed to load novatek_ts_csot_3k_fw.bin: -2
[92726.184657] [T1175724] novatek-nvt-ts-spi spi0.0: Direct firmware load for novatek_ts_csot_3k_fw.bin failed with error -2
[92726.184666] [T1175724] novatek-nvt-ts-spi spi0.0: failed to load novatek_ts_csot_3k_fw.bin: -2
[92726.206563] [    T716] novatek-nvt-ts-spi spi0.0: Direct firmware load for novatek_ts_csot_3k_fw.bin failed with error -2
[92726.206584] [    T716] novatek-nvt-ts-spi spi0.0: failed to load novatek_ts_csot_3k_fw.bin: -2
[92728.135957] [T1175753] novatek-nvt-ts-spi spi0.0: Direct firmware load for novatek_ts_csot_3k_fw.bin failed with error -2
[92728.135969] [T1175753] novatek-nvt-ts-spi spi0.0: failed to load novatek_ts_csot_3k_fw.bin: -2
[92728.195826] [T1175760] novatek-nvt-ts-spi spi0.0: cascade strap 02
[92728.407502] [T1175760] novatek-nvt-ts-spi spi0.0: firmware 1a.01 event protocol f1 PID 6097
--- restore
rmmod spi rc=0
rmmod core rc=0
bind rc=0
driver=/sys/bus/spi/drivers/novatek-nvt36xxx-spi modules=0 ev=event8
=== done ===
```

判读：缺 blob ⇒ `request_firmware()` 返回 `-ENOENT`（内核 loader 一条 + 我们 core 的 `dev_err` 一条，共 **5 组**：
92726.08/92726.13/92726.18/92726.20/92728.13），**模块仍加载、驱动仍绑定、input 节点仍在、无 oops/无致命错**，
`open rc=1`（没有触点）；把 blob 放回后下一次 open 立刻恢复完整下载链（`cascade strap 02` → `firmware 1a.01 … PID 6097`）
⇒ 符合「`firmware-name` optional、缺 blob 时退化为无触点的 flash-less 板」的语义。
（前两次尝试的日志也留着：`v3c-negctl.log` / `v3c-negctl2.log`，作为「先 insmod 再挪 blob 拿不到 ENOENT」的反例：
那两次的 `open` 只证明「open 卡住」（rc=124），因为节点已被别的进程持开、input core 不再调 `->open`。）

---

## 6. 离开设备时的状态（回滚完成）

`/tmp/nvt-hot/step12-rollback-final.sh`（`rmmod spi` → `rmmod core` → `bind` 回旧内建 → 屏 off/on 一轮触发旧驱动上传）：

```
### FINAL state
driver link: /sys/bus/spi/drivers/novatek-nvt36xxx-spi
（以下两行是对上面 ls 输出的摘要，不是逐字原文）
ls /sys/bus/spi/drivers/novatek-nvt36xxx-spi/ → bind, spi0.0 -> …/a90000.spi/spi_master/spi0/spi0.0, uevent, unbind
ls /sys/bus/spi/drivers/novatek-nvt-ts-spi/ → 没有那个文件或目录      ← 新驱动目录随 rmmod 消失
N: Name="NVTCapacitiveTouchScreen"
S: Sysfs=/devices/platform/soc@0/ac0000.geniqup/a90000.spi/spi_master/spi0/spi0.0/input/input472
H: Handlers=mouse2 event8
### dpms=On
### EILSEQ in dmesg: 0
[92773.109875] novatek-nvt36xxx-spi spi0.0: firmware version 1a.01 event protocol f1 PID 6097
```

独立复核（`reports/artifacts/nt36536-v3c-20261202/final-state.txt`）：`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`、
`driver` = `novatek-nvt36xxx-spi`、`/proc/modules` 里 novatek 模块 **0**、`lsmod | grep -c novatek` = 0、
`NVTCapacitiveTouchScreen` 在 `/proc/bus/input/devices`（1 条，event8）、`dpms = On`、`dmesg` 里 EILSEQ **0**、
`/lib/firmware/novatek_ts_csot_3k_fw.bin` 在位且 sha256 = `413216d0e8738078414fa681262439ab6d1c181f02974215e0394f102fcc08dc`
（= 仓库备份 `backup/fw/vendor/firmware/` 同一文件），`/lib/firmware/*.off` 无残留。最后一次只读复核（收工前）
`dpms = Off`（屏自然熄灭；step12 脚本跑完时是 `On`）、`lsmod | grep -c novatek` = 0。
设备侧唯一遗留 = `/tmp/nvt-hot/`（只在 /tmp，未碰 `/lib/modules`）。

---

## 7. 剩余 = 用户手指

本报告能证明的到此为止：**修后的 v3 在真机上走完了下载链**（`firmware 1a.01 event protocol f1 PID 6097`，
无 `auto-copy timed out`）、**evdev 上有 5112 字节带 `ABS_MT_TRACKING_ID`/`X`/`Y`/`BTN_TOUCH` 的事件流**。
**这些事件是否对应「用户手指真实按下」、位置是否落在手指处 —— 判定权归用户**（本报告不写「触屏已验证」）。
同样未被本轮覆盖的面：多点/手势/坐标标定（`touchscreen-size-x/y` 与面板 1904×3040 的映射）、suspend/resume 后的重下载、
以及面板 follower 与本驱动共存（DT 补 `reset-gpios` 那条仍归 `TASKS/next/T86.md`）。
