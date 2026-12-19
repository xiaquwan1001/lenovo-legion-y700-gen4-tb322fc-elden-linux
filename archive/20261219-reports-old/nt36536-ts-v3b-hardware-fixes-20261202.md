# nt36536-ts 系列 v3b —— 把真机实测暴露的三处缺陷修进 v3（2026-12-02）

**结论**：三条真缺陷按「修在引入点」改了（0003 SPI 读帧 / 0002 reset GPIO 可选 / 0007 trim 不匹配补日志），
**版本号仍为 `[PATCH v3 N/7]`**（不另起 v4）。第四条「供电 vcc/iovcc」**判定不改代码**（见 §2：任务书前提
「强制、导致 probe 失败」与实物不符 —— DT 平台上缺 supply 由 regulator core 的 dummy 兜住，probe 本来就不失败）。
六道门 **全部重跑**（不是沿用 v3 的结论），原始日志在 `patches/upstream/nt36536-ts-20261201/logs/v3b-gates-20261202/`。
**未发任何邮件**；`SEND.sh` 门 1 照旧拒发（v3b 内容指纹已变，需父代理 `send-approval --request` + 用户二次核对）。

- 系列 = `patches/upstream/nt36536-ts-20261201/`（文件名不变，只改内容/Subject 版本段/`Changes in v3`）
- 判据树 = **pristine torvalds 7.4-rc5 `fe6ff8d5d675c`**（worktree `/tmp/nvt-gate`，用后已 `worktree remove`，重建 = `git apply` 七枚 + `make defconfig`）
- 代码面改动 = 2 文件、+40/−8 行（`novatek-nvt-ts-core.c` +9/−3、`novatek-nvt-ts-spi.c` +31/−5）
- 未碰：设备（未 ssh/未 fastboot）、`TASKS/`、`INDEX.md`、`scripts/bot-review-check.py`、`versions/bot-review-handled.tsv`

---

## 1. 三条修法的代码 diff 摘要

`git diff <v3 终态树> <v3b 终态树>`（scratch 克隆，两份都由 `fe6ff8d5d675c` + 各自 7 枚 patch 生成；
diff 原文件已落盘 = `logs/v3b-gates-20261202/v3-to-v3b-code.diff`，sha256 `280a8486…bb9`，83 行）：

```
 drivers/input/touchscreen/novatek-nvt-ts-core.c | 12 ++++++---
 drivers/input/touchscreen/novatek-nvt-ts-spi.c  | 36 +++++++++++++++++++++----
 2 files changed, 40 insertions(+), 8 deletions(-)
```

### 1.1 0003 —— SPI 读帧改成「一枚全双工 transfer，数据自 `rx+2`」

`drivers/input/touchscreen/novatek-nvt-ts-spi.c`

```diff
+	/*
+	 * The read has to be one full-duplex transfer: the address byte and one
+	 * dummy byte go out while the payload comes in.  Split into a write and
+	 * a read transfer the controller hands back the bytes it was sent
+	 * instead of the payload.
+	 *
+	 * Both buffers are mapped for DMA as is, so neither the caller's buffer
+	 * nor a stack buffer can be used.
+	 */
+	tx = kmalloc(count + 2, GFP_KERNEL);
+	rx = kmalloc(count + 2, GFP_KERNEL);
+	if (!tx || !rx) { error = -ENOMEM; goto out; }
+
+	memset(tx, 0, count + 2);
+	tx[0] = reg & 0x7f;
+	xfer.tx_buf = tx;
+	xfer.rx_buf = rx;
+	xfer.len = count + 2;
+
+	error = spi_sync_transfer(spi, &xfer, 1);
+	if (!error)
+		memcpy(buf, rx + 2, count);
+out:
+	kfree(rx); kfree(tx);
+	return error;
-	u8 cmd[2] = { reg & 0x7f, 0 };
-	return spi_write_then_read(spi, cmd, sizeof(cmd), buf, count);
```

**帧形状为什么是这个**（三条判据，全部可复跑）：

1. 本机**在跑且已出真实触点**的驱动 `build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c:91-116`：
   一次 `spi_sync_transfer()`，`xfer.len = len + 1`、`tx = {addr & 0x7f, 0, …}`、`memcpy(buf + 1, rx + 2, len - 1)`
   —— 即「载荷 N 字节 ⇒ transfer N+2 字节，数据自 `rx+2`」。v3b 的 `count + 2 / rx + 2` 与它逐字节同形。
2. 真机实测（T86）：v3 的 `spi_write_then_read(spi, cmd{2}, buf, count)` 在本机 QUP 上**读回的是 tx 字节**
   （trim 读到 `30 00 00 00 00 00`，期望 `15 … 23 65 03`）。`spi_write_then_read()`（pristine
   `drivers/spi/spi.c:5195-5240`）= **同一条 message 里两段 transfer**（`x[0]` 只 tx、`x[1]` 只 rx），
   两段在本控制器上不是「同一 CS 内连续时钟」的效果。
3. 改成单段 `spi_transfer`（tx/rx 同时给）后，地址 + dummy 与载荷在同一段时钟里，无中间 CS 边界。

**顺带消掉一个隐患**：`rx_buf` 直连 DMA 后，**调用方缓冲不能再进 DMA**。核心有两处读目的地是栈
（`u8 trim[7]`、`u8 strap`），所以读写两侧都在 glue 里用 kmalloc 缓冲 —— 与 `spi_write_then_read()`
自己的做法（`kmalloc(..., GFP_KERNEL | GFP_DMA)` + memcpy）以及 0007 已有的 `nvt_ts_spi_write()` bounce 同形。
读发生在**线程化 IRQ**（`devm_request_threaded_irq(..., NULL, nvt_ts_irq, ...)`，`GFP_KERNEL` 合法）。

### 1.2 0002 —— reset GPIO 改成 `_optional`

`drivers/input/touchscreen/novatek-nvt-ts-core.c`（`nvt_ts_probe()`）

```diff
+	/*
+	 * The reset line is optional: some boards reset the controller in band
+	 * and have no such GPIO.  gpiod_set_value_cansleep() ignores NULL.
+	 */
+	data->reset_gpio = devm_gpiod_get_optional(dev, "reset", GPIOD_OUT_LOW);
 	error = PTR_ERR_OR_ZERO(data->reset_gpio);
```

- `PTR_ERR_OR_ZERO(NULL)` = 0，所以下面那段错误处理**一行没动**；`gpiod_set_value_cansleep(NULL, x)`
  在 gpiolib 里经 `VALIDATE_DESC()` → `validate_desc()`（`drivers/gpio/gpiolib.c:398`，`if (!desc) return 0;`）
  直接返回，是 no-op ⇒ 三处 `gpiod_set_value_cansleep(data->reset_gpio, …)` 全部照旧安全（本轮实测：arm64/x86 编译 0 warning）。
- 依据（只引结论，取证原文 = `archive/20261219-reports-old/t86-nt36536-reset-power-forensics-20261202.md`）：
  ① binding 的 `required:` 只有 `compatible/reg/interrupts`，`reset-gpios` **不在其中**（7.3.6 与 7.4-rc5 逐字相同）；
  ② 唯一已知 SPI 板无该线 —— vendor `dtbo.img` 76 个 overlay 里只有 1 个带触屏节点，该节点无 `reset-gpios`，
  只有 `novatek,irq-gpio`（gpio162）与两个 **CS** pinctrl 状态；
  ③ vendor `nvt_36xxx.ko` 不引用任何 `gpio_set_value`/`gpiod_set_value`/`gpio_direction_output` 未定义符号，
  复位是带内寄存器写（`0x7fff80←0x5a` = ENG_RST、`0x1fb43e←0x69` = SWRST_N8）。
- 真机失败原文（T86 热插拔）：`novatek-nvt-ts-spi spi0.0: failed to request reset GPIO: -2`
  ⇒ `probe with driver novatek-nvt-ts-spi failed with error -2`。这一条是**唯一**的 probe 阻塞点（见 §2）。

### 1.3 0007 —— trim 不匹配不再静默

`drivers/input/touchscreen/novatek-nvt-ts-core.c`（`nvt_ts_fw_identify()`）

```diff
-	dev_dbg(data->dev, "trim ID %*ph\n", (int)sizeof(trim) - 1, trim + 1);
 	/* The firmware image is only valid for this silicon */
 	if (trim[1] != 0x15 || trim[4] != 0x23 ||
-	    trim[5] != 0x65 || trim[6] != 0x03)
+	    trim[5] != 0x65 || trim[6] != 0x03) {
+		dev_err(data->dev, "unexpected trim ID %*ph\n",
+			(int)sizeof(trim) - 1, trim + 1);
 		return -ENODEV;
+	}
```

原 `dev_dbg` 被这条 `dev_err` 取代（同 6 字节，失败时不再打两遍）。理由是真机表现：trim 不匹配 ⇒
`-ENODEV` 沿 `nvt_ts_start()` → `input open` 失败，用户态只看到「evdev 打不开」而 dmesg **一行都没有**。

---

## 2. 供电（`vcc`/`iovcc`）判定：**(a) 不可行；(b) 技术上不必要 ⇒ 本轮不改代码**

### 2.1 (a) 本板能不能在 DT 里引用一个真实/常开的 regulator —— **不能，没有可引用的 phandle**

| 查了什么 | 结论（可复跑） |
|---|---|
| `sm8750-lenovo-elden.dts` 的 `touchscreen@0`（:2659-2679） | 无 `vcc-supply`/`iovcc-supply`/任何 `*-supply`（只有 `interrupts`、`pinctrl-0/1`、`spi-max-frequency`、`firmware-name`、`panel`、两个 `touchscreen-size-*`） |
| 同板 panel 节点（:2380-2388） | 有 `vddio-supply = <&vreg_1v8_vddio>`、`vsp/vsn-supply`（6.1 V/5.8 V）—— **那是面板的轨**，不是触屏的 |
| `vreg_1v8_vddio`（:1493-1508） | `regulator-fixed`、1.8 V、`gpio = <&tlmm 161>`、`regulator-always-on`：确实是「真实且常开」的候选 |
| `sm8750*.dtsi` / `sm8750-mtp.dts` / `sm8750-qrd.dts` | 唯一的 `novatek,*` 是 mtp 的**面板** `novatek,nt37801`（`reset-gpios` + `vddio/vci/vdd`）；**没有任何触屏节点的 supply** |
| vendor 76 个 overlay | 触屏节点属性全表无 `vcc/iovcc/avdd/vdd*`（T86 §1.2） |

⇒ 只可能「把面板的 1.8 V `vreg_1v8_vddio` 硬认成触屏 `iovcc`」，而**模拟 `vcc` 那一路本板 DTS 里根本不存在**
（panel 的 `vsp/vsn` 是显示模拟轨，不是触屏模拟轨）。这种半套配对是**推断**、不是证据，**不采纳**。

### 2.2 (b) 两个 supply 做成可选 —— **技术上不必要：probe 本来就不因此失败**

任务书的前提是「`devm_regulator_bulk_get()` 强制 ⇒ 本板 probe 失败」。**这条前提与实物不符**，两条判据：

```c
/* drivers/regulator/core.c:131-134（7.4-rc5） */
static bool have_full_constraints(void) { return has_full_constraints || of_have_populated_dt(); }

/* drivers/regulator/core.c:2445，_regulator_get_common()：DEV 查找返回 -ENODEV 时 */
		if (!have_full_constraints()) { … return ERR_PTR(-ENODEV); }
		switch (get_type) {
		case NORMAL_GET:            /* bulk_get 走的就是 NORMAL_GET，:5345 */
			rdev = dummy_regulator_rdev;
			dev_warn(dev, "supply %s not found, using dummy regulator\n", id);
```

- `of_have_populated_dt()` 为真 ⇒ 缺 supply 拿 **dummy regulator** + 一条 `dev_warn`，`probe` 继续；
  `regulator_bulk_enable/disable` 对 dummy 是正常计数的 no-op。
- **实测旁证**（比源码更硬）：真机 dmesg 的失败点是 reset GPIO 那一行
  （`failed to request reset GPIO: -2`），而它在 `devm_regulator_bulk_get()` **之后** ⇒ 供电那一步是真机通过了的。
- 也就是说：本板真正缺的是 reset 线（§1.2 已修）；供电缺的是「可声明的 phandle」，而驱动在这种情况下
  **行为已经正确**（不控电、由 panel 时序供电 —— 与本机在跑的 926 行驱动一致）。

⇒ 按仓内风格硬线（「不加任何「实际没用」的东西」）**不改**。上机时 dmesg 会出现两条
`supply vcc not found, using dummy regulator`（regulator core 打的，信息性），**不是**新问题、也不需要驱动配合。

### 2.3 如果父代理仍要 (b)，坑在这里（本轮没做，留给下一个人）

`regulator_bulk_enable()/regulator_bulk_disable()` **不能**处理 `consumer == NULL`
（`regulator_enable()` 第一行 `struct regulator_dev *rdev = regulator->rdev;` 直接解引用）。
所以「把 getter 换成 `devm_regulator_get_optional()`」**一句话改不完**，还得：

- 把两个 consumer **压紧**成一个连续数组 + 加 `num_regulators` 字段，`bulk_*` 全部改传它；
  或
- 自己写一对 enable/disable 循环，逐项 `if (!consumer) continue;`。

影响面 = `nvt_ts_data` 加字段 + 4 处 `ARRAY_SIZE(data->regulators)` 调用点（probe ×3、start/stop ×3）。
收益 = 只是消掉那两条 dummy `dev_warn`。**推荐：不做**。

---

## 3. 门禁（全部实跑；原始日志 = `patches/upstream/nt36536-ts-20261201/logs/v3b-gates-20261202/`）

### 3.1 累积 `git apply --check` 7/7 与 `git am` 7/7（pristine 7.4-rc5 worktree）

```
$ git -C …/wt/nt36536-20261201 worktree add --detach /tmp/nvt-gate fe6ff8d5d675c
$ for p in <系列>/00[0-9][0-9]-*.patch; do git apply --check "$p" && git apply "$p"; done
[ok] 1/7 … [ok] 7/7            # log: v3b-apply-check.log

$ git reset --hard fe6ff8d5d675c && git clean -fdq . && for p in …; do git am "$p"; done
am 1/7 OK … am 7/7 OK          # log: v3b-am-check.log
$ git diff --stat <造 patch 的分支> HEAD
（空：am 出来的树与造 patch 的分支逐字节一致）
```

### 3.2 arm64 `W=1` 三模块 —— **rc=0，0 warning**

```
  CC [M]  novatek-nvt-ts-core.o
  CC [M]  novatek-nvt-ts-i2c.o
  CC [M]  novatek-nvt-ts-spi.o
  LD [M]  novatek-nvt-ts.o / -core.ko / -spi.ko
modules rc=0     # 日志里 "warning:" 计数 = 0        # log: v3b-modules-arm64-w1.log
```

### 3.3 x86_64 `W=1` 三模块（对照，v3 为 C4 立过的那条）—— **rc=0，0 条编译器 warning**

```
  CC [M]  novatek-nvt-ts-core.o / -i2c.o / -spi.o   LD ×4，rc=0
warning_colon=0
# 另有 10 条 `WARNING: modpost: … symbol 'x' undefined!` = 基底内核没编过的既有噪声
# （README §1 既有口径：KBUILD_MODPOST_WARN=1 压掉，与本系列无关）
# 注：x86 defconfig 要额外 `./scripts/config -e SPI`，否则 _SPI 模块不进 obj-m
# log: v3b-modules-x86_64-w1.log
```

### 3.4 `checkpatch.pl --strict` 逐枚（7.4-rc5 树里的脚本）

```
0001  total: 0 errors, 0 warnings, 0 checks, 137 lines checked
0002  total: 0 errors, 0 warnings, 0 checks, 397 lines checked
0003  total: 0 errors, 1 warnings, 0 checks, 177 lines checked
0004  total: 0 errors, 0 warnings, 0 checks, 31 lines checked
0005  total: 0 errors, 0 warnings, 0 checks, 359 lines checked
0006  total: 0 errors, 0 warnings, 0 checks, 7 lines checked
0007  total: 0 errors, 1 warnings, 0 checks, 669 lines checked
```

两条 WARNING 都是 **v1/v2 存量、不是本轮引入**，裁决同 v3 报告 §4.3：

| 枚 | 原文 | 裁决 |
|---|---|---|
| 0003 | `added, moved or deleted file(s), does MAINTAINERS need updating?` | 0002 已把 MAINTAINERS 模式改成 `novatek-nvt-ts*`，已覆盖 |
| 0007 | `DT binding docs and includes should be a separate patch.` | README §1 既有裁决：6 行属性声明；要消除得拆 0008（不扩范围） |

（本轮曾自伤一次、已修：0003 的新 commit message 初稿有 79 列行 ⇒ checkpatch 报
`Prefer a maximum 75 chars per line`；重排后为 0 条。同一稿在 `msg-style-check` 里还把 0002 变成
4 段（上限 3 段）⇒ 已把那句并进第 2 段。两次都是本轮的、不是存量的。）

### 3.5 `dt_binding_check`（0004/0006）

```
  SCHEMA / CHKDT / LINT / STYLE / DTEX / DTC [C] 全过，rc=0
# log: v3b-dtbcheck.log（binding 本轮未改，仍按要求跑了）
```

### 3.6 `scripts/msg-style-check.py` 整系列 —— **GREEN，rc=0**

```
每枚: 长度: 正文 3–12 行 / 最长行 72–75 列 / 2–3 段，OK
VERDICT: GREEN                     # log: v3b-msg-style.log
```

`.pi/skills/upstream-kernel-style/SKILL.md` 人工自查：① 正文 ≤ 20 行、≤ 75 列、≤ 3 段 —— 过；
② `drivers/**` 里无板名/机型/SoC 名（新注释写的是「some boards reset the controller in band」，
不点名）—— 过；③ 无 `aims to`/`comprehensive`/`This patch` 之类 —— 过；④ 新增物逐项有用途
（`kmalloc` 缓冲 = DMA 约束；`dev_err` = 真机静默失败；无新导出/新 Kconfig/新 debugfs）—— 过。

### 3.7 `scripts/send-preflight.sh` —— **PREFLIGHT_OK**

```
[ok] G1 applies clean on v7.3.6（累积第 1…7 枚）  [ok] G1 累积回退完成
[ok] G2 claim check rc=0  [ok] G3 checkpatch 无 ERROR  [ok] G5 msg-style 绿（×7）
[ok] G6 列表订阅状态全 confirmed/not-needed
VERDICT: OK（全部门绿，可进入 SEND 流程）
PREFLIGHT_OK nt36536-ts-20261201 …/nt36536-ts-20261201-20261202T024001Z.txt 20261202T024001Z 0c31844bb45dccc5a04c30c838258751bfdfe4fece0d4eb31c1d200ea487e06d
# log: v3b-send-preflight.log（末段 sha256 是脚本自身指纹，与 v3 那份相同 = 同一份脚本）
```

### 3.8 机器人机检 —— **rc=0**

```
$ python3 scripts/bot-review-check.py --series patches/upstream/nt36536-ts-20261201 \
      --done-ledger versions/bot-review-handled.tsv --cache $(mktemp -d)
小结：1 个目标，未核 0，机器人结论 17 条（未处理 0：High 0 / Medium 0 / Low 0）;  rc=0
# log: v3b-bot-review.log（17 条仍全部「已处理」= v3 台账覆盖的同一批；v3b 修的是真机缺陷，不是机器人结论）
```

### 3.9 `SEND.sh` dry-run（门 0 绿、门 1 按设计拒发）

```
✓ 门 0 preflight receipt 绿且新鲜：…-20261202T024001Z.txt
❌ 未获用户二次核对批准（--status rc=1）⇒ 拒发：
  status: stale（批准后内容已变 ⇒ 拒发，重新 --request）
  fingerprint: 002519c6…（= 用户 12-02 批准的 v2）
  current:     efbd1dcc3dde24fa4c6e416e75377266d48d30bbf7472db89d234a90e831eab6   ← v3b 现值
# log: v3b-send-dryrun.log
```

---

## 4. 仍未在真机上验证过（诚实边界）

1. **真触点没验、也验不了**（本 lane 不碰设备、不 ssh）。`nvt_ts_report_nt36xxx()` 的偏移（v3 C9）与
   本轮的读帧**只有合起来才可能出触点**，判据仍要用户手指：`dmesg` 有 trim ID 一行 + 固件下载完成、
   `evtest` 有真实触点、**不再出现 `bad touch packet checksum`**。本轮把「帧能工作」的证据从
   「本机在跑驱动的同形帧」提升到「同一份形状」，**没有**新增任何线上读数。
2. **CS 时序前提（本轮新发现，未修、不属于驱动 bug）**：本机在跑的驱动的 probe 里有
   `spi->cs_setup = 300 ns; spi->cs_hold = 300 ns;`（`novatek-nvt36xxx-spi.c:836-843`，注释写
   「shipped driver sets these before spi_setup()」）。上游系列**不设**这两项 —— 它们的正当来源是 DT：
   `spi_setup()` 会读 `spi-cs-setup-delay-ns`/`spi-cs-hold-delay-ns`（`drivers/spi/spi.c:2826-2827`）。
   本板 `sm8750-lenovo-elden.dts` 的 `touchscreen@0` **没有**这两个属性。
   ⇒ 上机第一发建议在 DT 里补 `<300>`/`<300>`，否则可能仍读不回数据，且**会与帧缺陷混在一起分不清**。
3. **trim 期望值来源**：`15 … 23 65 03` 来自本机在跑驱动的实测日志（同一颗硅），本轮没有重新读数。
4. **只跑了 arm64 + x86_64 编译**，没有真机 `insmod`；errmask `-ENODEV` 之后用户态行为（evdev 打不开 vs
   dmesg 有 `unexpected trim ID`）也是按代码路径推的，没有复现 trim 不匹配的真机样本。
5. **`nvt_ts_fw_identify()` 只在给了 `firmware-name` 时才跑**（本板 DT 有），所以 1.3 的 `dev_err`
   在无固件路径的板子上不会出现 —— 这是设计，不是遗漏。

---

## 5. 与 T86 的对应关系

| T86 缺口（`TASKS/next/T86.md`，2026-12-02 10:4x 追加） | 本轮落点 | 处置 |
|---|---|---|
| ② **0003 SPI 读帧**：`spi_write_then_read()` 两段 transfer，本机实测回读 tx 字节（trim 读到 `30 00 00 00 00 00`，期望 `15 … 23 65 03`）；本地驱动 = 一次全双工 `len+1`、数据自 `rx+2` | **0003**（`nvt_ts_spi_read()`） | ✅ 已改成同一形状（§1.1） |
| ① **core 强制 `devm_gpiod_get("reset")`** ⇒ 本板无该线，probe `-E2` | **0002**（`nvt_ts_probe()`） | ✅ 改 `_optional`（§1.2）；配套理由已写进 `Changes in v3` |
| ③ **`nvt_ts_fw_identify()` 失败静默**（`-ENODEV` 无日志 ⇒ evdev 打不开、无提示） | **0007**（`nvt_ts_fw_identify()`） | ✅ 补 `dev_err` 含 6 字节（§1.3） |
| （T86 同时给出的 A/B 二选一：板级 DT 补齐 vs 驱动可选化） | — | 选 **B**：A 无对象（无 reset 线可补、无触屏供电 phandle 可引，§2.1） |
| （T86 §3.3 的推断：`-2` 而非 `-19` 说明 regulator 那步过了） | — | 本轮把它**从推断升成结论**：源码路径（`have_full_constraints()`）+ 错误行在 regulator 之后，两条互证（§2.2） |

`TASKS/next/T86.md` 本轮**未改**（任务书禁止改 `TASKS/`）；上表只作对应，回填由父代理定。

---

## 6. 产物与未提交状态

**本轮新增/改动（均未提交，等父代理收尾）**

```
 M patches/upstream/nt36536-ts-20261201/0001..0007-*.patch      （Subject 仍 [PATCH v3 N/7]；0002/0003/0007 补 Changes in v3）
 M patches/upstream/nt36536-ts-20261201/README.md               （§1 加 v3b 段、表格第 3 行改帧描述、末段「已处置」）
 M patches/upstream/nt36536-ts-20261201/SEND.sh                 （注释加 v3b 三条，VER 仍 = 3）
?? patches/upstream/nt36536-ts-20261201/logs/v3b-gates-20261202/ （10 份原始日志 + `v3-to-v3b-code.diff`）
?? archive/20261219-reports-old/nt36536-ts-v3b-hardware-fixes-20261202.md            （本报告）
?? reports/artifacts/send-preflight/nt36536-ts-20261201-20261202T024001Z.txt（v3b 的 preflight receipt）
```

**v3b patch 指纹（sha256）**

```
4ddeb2bd89d41d43ef24826ea5664d90349a4a30bf832209efa85da2a0dcf8cd  0001
8a697613dfec7a69def374d4d79532f8203d7fada85472bd5d73bcc40c0a3478  0002
afcfcde8e6a12c725d7acc2cabd768fb4178e77a23a5018ef0ba738405dd3ba6  0003
02c378b66f53c5f2e02be1c1618735aa5c5d87779f0a948e573d11b48226b2b2  0004
d70634b1e215c7067693d2378b54a5b39ebc1a117e33ed0917fc6c99b65e275d  0005
c4da43511e81cb63b69d7a273c6ab7531950616ba83a7b4f92923c46cc834f41  0006
b31f13c045816bbf58f78fc895188cb4176156881d80fabe2d7a29ef2e4cf093  0007
```

（v3 的 `061b7674…/a03fa273…/88ff9d0e…/06f06058…/12f77466…/4a5ebdc9…/b623eda0…` 已全部被取代；
`send-approval` 的内容指纹随之变 = `efbd1dcc…`，v2 的批准与 v3 的批准都已 stale。）

**发信**：未发、也没跑 `send-approval --request`。要发仍需
`scripts/send-approval.sh --request --series patches/upstream/nt36536-ts-20261201 --send-sh $PWD/patches/upstream/nt36536-ts-20261201/SEND.sh`
→ 摘要呈用户二次核对 → `--approve --by <user>`。
