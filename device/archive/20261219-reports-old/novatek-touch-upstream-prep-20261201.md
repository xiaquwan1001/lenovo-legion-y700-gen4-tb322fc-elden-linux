# NT36536 触屏驱动上游化可行性（N1 核实 + 三种提交形状 + 两个前置风险）2026-12-01

> **性质**：只读调研 + 本机/上游现状现查；**零投递、零改 `patches/`**。结论先行：
> **技术上门是开的（面板驱动已在上游，且上游没有任何 NT36xxx 触屏支持）**，但**形状不用再猜**——
> 这类芯片的上游路线**已经被社区走过一遍并定了调**：独立 `nt36xxx` 驱动从 2020 到 2024 共 **11 个版本、2 位作者、4 年，全部停在 patchwork `new`**；
> 同期**唯一被合入**的 Novatek 路线是**扩 `novatek-nvt-ts`（NT36672A 就是这样进的树）**。
> 所以推荐形状 = **扩 `novatek-nvt-ts`（加 SPI 传输 + NT36536 变体）**，而不是新写一个 900 行驱动。
> 真正剩下的未知只有两个：**固件 blob 的可再分发性**（`linux-firmware` 里今天没有任何触屏固件）与
> **`panel` phandle 的 binding 措辞**（上游没有文档先例）。

## 1. 现状（全部本轮现查，命令在 §6）

| 项 | 事实 | 判据来源 |
|---|---|---|
| 本机驱动 | `novatek-nvt36xxx-spi.c` **926 行**（SPI + no-flash 固件下载 + panel follower） | `wc -l build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c` |
| 上游触屏 | **只有 `novatek-nvt-ts.c` 349 行（I2C、NT11205/NT36672A）**；`master` 的 `drivers/input/touchscreen/` 里 `novatek*` 仅此一个文件，`novatek-nvt-ts-spi.c` / `novatek-nvt36xxx*` 全 **404** | `git.kernel.org/…/tree/drivers/input/touchscreen` 列表 + 逐名 404 探测 |
| 上游面板 | **`panel-novatek-nt36536.c` 已在上游（486 行，2026, Pengyu Luo）**，`of_match` = **`csot,pp8807hb1-1`** —— 与本机 DTS 的 `panel0` compatible **逐字相同** | 上游 master 该文件 `of_device_id` |
| 本机 DTS 触屏节点 | `compatible = "novatek,nt36536-ts"`、`spi-max-frequency = 10 MHz`、`firmware-name = "novatek_ts_csot_3k_fw.bin"`、**`panel = <&panel0>`**、`touchscreen-size-x/y = 19041/30401` | `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:2660` |
| 本机 binding | 已写 `novatek,nt36536-ts.yaml`（57 行，要求 `firmware-name` + `spi-max-frequency`） | 树内 `Documentation/devicetree/bindings/input/touchscreen/` |
| 面板 follower API | **上游已有**：`drm_is_panel_follower()`（判 `panel` 属性）、`devm_drm_panel_add_follower()`；上游唯一使用者是 `i2c-hid-core.c` | `drivers/gpu/drm/drm_panel.c:559/676`、`drivers/hid/i2c-hid/i2c-hid-core.c:114` |
| 设备实况 | 在机内核正在跑这个驱动：`spi0.0 … registered NVT36xxx touchscreen as panel follower` → `host-downloading 4 partitions with cascade auto-copy` → `trim ID 15 0e 00 23 65 03` → `firmware SRAM transfer complete` | 设备 `dmesg`（2026-12-01 现查） |
| 固件 | 设备侧 `/lib/firmware/novatek_ts_csot_3k_fw.bin`（**253 952 B**，来自 Lenovo 出厂包） | 设备 `ls -l` |
| 上游固件仓 | **`linux-firmware` 的 `WHENCE` 全文 grep 触屏厂商（novatek/elan/focaltech/ilitek/goodix/himax…）0 命中** ⇒ 上游固件仓今天**没有任何触屏控制器固件** | `git.kernel.org/…/linux-firmware.git/plain/WHENCE` (11 974 行) 现查 |

## 2. 协议差异：为什么不能「加个 spi 就行」

| 维度 | 上游 `novatek-nvt-ts`（NT11205） | 本机 NT36536 |
|---|---|---|
| 总线 | I2C（`i2c_client`，1 字节寄存器 + 读） | SPI 全双工（首字节地址 + 1 dummy，`len+1` 传输） |
| 事件记录 | 6 B/点，坐标 **12 位拆半字节**：`x = t[1]<<4 \| t[3]>>4`，`y = t[2]<<4 \| t[3]&0xf` | 6 B/点，坐标 **16 位大端**：`x = t[1]<<8 \| t[2]`，`y = t[3]<<8 \| t[4]`，`t[5]` = width |
| 空槽/状态 | `t[0] == 0xff` 为空；`slot = t[0]>>3`，类型 `t[0]&7`（1/2/3） | `status = t[0]&7`（1=enter 2=moving），`id = (t[0]>>3)-1` |
| 帧完整性 | 无校验（直接读 `max_touches*6` 字节） | **包尾 1 字节补码校验**（`NVT_POINT_CHECKSUM_LEN=65`），且整包 108 B |
| 固件 | 不需要（芯片带 flash） | **无 flash ⇒ 每次 probe/上电后主机必须下载**：4 个分区、sram 地址表、CRC bank、DMA 等待、boot-ready 轮询 |
| 电源时序 | `regulator_bulk` + reset GPIO，suspend/resume 常规 | 额外走 **`drm_panel_follower`**（面板 prepared 才允许下载固件），并起 `firmware_work` 异步队列 |

⇒ 复用面：`input_mt`/`input_mt_sync_frame`、`touchscreen_properties`、`touchscreen_report_pos`、reset/regulator 骨架。
**不能复用**：读传输、事件解码、校验、固件下载、电源时序（全部要按 chip 变体分叉）。

## 3. 本地驱动的代码构成（决定形状）

| 段 | 行数（约） | 说明 |
|---|---|---|
| SPI 原语 + 地址助手 | 91–217（**127**） | `spi_read/write`、分块写、set_page/write_addr/read_addr、trim id 打印 |
| 固件下载机 | 218–634（**417**） | bootloader reset、identify、分区解析、写分区、CRC bank、DMA/reset 等待、fw info、upload |
| 触摸上报 | 635–694（**60**） | 校验 + 解码 + `input_mt_*` |
| open/close/panel follower/fw work | 695–798（**104**） | 输入开关、固件队列、panel prepared/unpreparing |
| probe/ids/exit | 799–926（**128**） | DT 解析、panel follower 注册、IRQ、输入设备 |

**关键比例**：真正「触屏驱动」的部分 ≈ **60 行解码 + 127 行传输 ≈ 190 行**；剩下 **≈ 500 行是固件下载与电源时序**。

## 4. 三种提交形状（成本/风险排序，都不是本轮就写）

| 形状 | 内容 | 成本 | 风险 |
|---|---|---|---|
| **A. 扩展 `novatek-nvt-ts`** | 把 `struct nvt_ts_data` 改成 `device` + bus ops（`read/write` 函数指针），probe 拆 `i2c`/`spi` 两入口；按 `chip_data` 分叉「事件解码 + 是否需要固件」；固件下载放进同文件（+400 行） | 中（改一个别人的稳定驱动） | 维护者（Hans de Goede）可能接受也可能要求「先只加 SPI + 上报，不要一次塞固件」；一次塞 400 行固件机更容易被打回 |
| **B. 新驱动 `novatek-nvt36xxx-spi.c`** | 把本地 926 行按上游风格重写（`guard(mutex)`、`dev_err_probe`、`pm_ops`、`MODULE_DEVICE_TABLE`）+ binding + `Kconfig/Makefile` | 中高（≈900 行要过 review） | 会被问「为什么不并进 nvt-ts」；单独驱动在 `touchscreen/` 目录里已有先例（`goodix_berlin_spi`/`ilitek_ts_i2c` 并存） |
| **C. 两段式（推荐先做的）** | 第一封：binding（`novatek,nt36536-ts`，含 `firmware-name`、`panel` phandle 说明）+ **只做 SPI 传输与上报**的驱动（≈250 行，`firmware-name` 缺省时 `dev_warn` 后仍能报点，供有 flash 的同族芯片用）；第二封：固件下载器 + linux-firmware blob（待 §5 解决） | 低 | 收益 = **尽早拿到风格/形状裁决**；代价 = 板上必须带固件才有触屏（本机线上仍用本地树驱动，不受影响） |

**建议路径（已被 §9 的先例修正）**：**形状 A**（扩 `novatek-nvt-ts`），分两封：
① binding + SPI 传输 + NT36536 变体（事件解码按 `chip_data` 分叉、`firmware-name` 可选）；
② 固件下载器（等 §5.1 授权线有结论再发）。
**不再发「形状询问」**——2023 年 Joel Selvaraj 已经在 v10 线程里问过同一个问题（§9），答案是「扩 nvt-ts 那条路」，而且随后就合入了。
要问的只剩「固件怎么进上游」这一件。

## 5. 两个前置风险（立项前必须解决）

1. **固件可再分发性（法律问题，不是技术问题）**：`novatek_ts_csot_3k_fw.bin` 来自 Lenovo 出厂包，
   `linux-firmware` 收录需要明确的分发许可（且 `WHENCE` 里**今天没有任何触屏固件条目** ⇒ 没有现成模板可套）。
   备选：① 厂商写授权书（像 Qualcomm/Adreno 那种 `LICENSE.qcom`）；② 只在 distro/vendor 包（Debian `firmware-nonfree`）里带；
   ③ 驱动支持「用户自备固件」（`firmware-name` 指向用户提取的文件）——上游可接受，但本机体验要多一步。
   **这条不解决，形状 A/B/C 的第二封都发不出去。**
2. **`panel` phandle 的 binding 措辞**：`drm_is_panel_follower()` 只判「`panel` 属性存在」，上游**没有任何 binding 文档写这个属性**
   （唯一使用者 `i2c-hid-core` 也没写）。我们的 binding 里必须自带一段说明，否则 `dtbs_check` 会报 `unevaluatedProperties`——
   参考做法 = 在 binding 里显式声明 `panel: $ref: /schemas/types.yaml#/definitions/phandle` 并加一句「follows this panel's power sequence」。

## 6. 复现命令（都是本轮真跑过的）

```bash
# 本地驱动规模与构成
wc -l build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c            # 926
grep -n '^static .*nvt36xxx_[a-z_]*(' build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c

# 上游现状（触屏目录只列一个 novatek 文件；候选名 404）
curl -s https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/drivers/input/touchscreen | grep -o 'novatek[^"<]*'
for f in novatek-nvt-ts-spi.c novatek-nvt36xxx.c novatek-nvt36xxx-spi.c; do   # 全 404
  curl -s -o /dev/null -w "%{http_code} $f\n" https://raw.githubusercontent.com/torvalds/linux/master/drivers/input/touchscreen/$f; done

# 上游面板驱动与本机 compatible 相同
curl -s https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/drivers/gpu/drm/panel/panel-novatek-nt36536.c | grep -A3 'of_device_id'

# 上游固件仓没有触屏固件
curl -s https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/WHENCE | grep -ci -E 'novatek|elan|focaltech|ilitek|goodix|himax'   # 0

# 设备实况（正在跑的就是这个驱动，且在下载固件）
scripts/device-ctl ssh 'dmesg | grep -i -E "novatek|nvt36" | head -12; ls -l /lib/firmware/novatek*'
```

## 7. 下一步（成本升序，均不阻塞 12-09 批次）

1. **发形状询问**（`linux-input@` + `phone-devel@`；不带代码）：协议差异表 + 形状 A/B/C + 问「是否愿意看到 nvt-ts 里加 SPI/第二 chip 变体」。
2. 同时把 binding 草稿按 §5.2 补 `panel` 说明，跑 `make dt_binding_check`（本机已有 dtbs 工具链流程）。
3. 若形状 C 被接受：抽「SPI + 上报」最小驱动（`nvt36xxx_spi_read/write` + 60 行解码 + probe 骨架），
   先用 `firmware-name` 缺失路径上机验（此时触屏无固件 ⇒ **不能在本机日常线上当默认**，只在功能分支验）。
4. 固件授权线单独走（用户决定是否向联想/联发科/Novatek 发函）。

## 8. 与 lane 报告的关系

lane 报告 `archive/20261219-reports-old/upstream-readiness-audit-20261201.md` §3 N1 的原话是「本地 926 行在树外、上游 `novatek-nvt-ts.c` 仅 I2C」——
**本轮逐条核实为真**，并补上它没写的三件事：**上游面板驱动已就位（compatible 相同）**、**固件仓无任何触屏固件先例**、
**本地 926 行里只有 ≈190 行是触屏本体**。台账行见 `TASKS/UPSTREAM.md` G-E3。

## 9. ★先例审计（本轮新增，直接改写了上面的建议）

**这条芯片家族的上游史（patchwork `linux-input` 项目 `q=nt36xxx` 现查，33 条）**

| 时间 | 系列 | 作者 | 规模 | 结局 |
|---|---|---|---|---|
| 2020-09 → 2020-10 | `nt36xxx` v1…v8（I2C，standalone） | AngeloGioacchino Del Regno | `nt36xxx.c` 742→894 行 + binding | 每版都被 review 打回改（Dmitry：用 regmap/输入 API；Krzysztof/Rob：binding 措辞与 compatible 命名） |
| 2020-10-28 | v9 | 同上 | — | patchwork **`new`**（未合） |
| 2023-08-08 | v10（Konrad Dybcio 接手） | Konrad Dybcio | `nt36xxx.c` 847 行 + binding 59 行 | patchwork **`new`**（未合）；线程里 4 条讨论 |
| 2024-10-15 | `RFC/RFT`（**SPI**，core+spi 拆分） | George Chan | `nt36xxx_core.c` **1422** + `nt36xxx_spi.c` **256** + binding 70 行；**含固件下载、panel follower、`firmware-name`、`spi-max-frequency`** | patchwork **`new`**（未合）；只有 Rob 的 dtbs bot 与 Krzysztof 的 binding 意见，**没有维护者 ack** |

**同期的另一条线（唯一成功）**

- 2023-08-16 v10 线程里 **Joel Selvaraj** 直接问：「v6.4 已经合入 `novatek-nvt-ts.c`，我在 Poco F1（NT36672A）上改改就能用，真的需要单独驱动吗？」
  Konrad 回「mainline 那个相比 Angelo 这份比较 lackluster」，Joel 随后把自己在 `novatek-nvt-ts.c` 上的改动贴了出来。
- 结果：**NT36672A 走的是 `novatek-nvt-ts.c`**——本机树里就能看到 `nvt_ts_i2c_chip_data`（`.chip_id`）+ `novatek,nt36672a-ts` 的
  `of_match`/`i2c_device_id` 两处（`drivers/input/touchscreen/novatek-nvt-ts.c:50/313-331`），binding 的 `compatible` 枚举也已含 `novatek,nt36672a-ts`。
- 也就是说：**「扩 nvt-ts」是社区投票出来的路线，standalone 是投票没过的路线**，而且独立驱动那条路上**已经有两位作者、11 版、4 年白工**。

**对我们的三个具体含义**

1. **别从零写**：George Chan 2024 那份 `core+spi` 拆分（1422+256 行）**结构就是我们要的**（SPI + 固件下载 + panel follower + `firmware-name`），
   我们的 926 行可以直接对照它做裁剪/补齐；引用它的代码时按内核惯例 **Cc 作者并在 commit 里写明来源**。
2. **我们的增量点很明确**（也正是它没覆盖的）：NT36536 的 **16 位大端坐标 + 65 字节包补码校验 + 4 分区 cascade 固件上传**（我们设备实测那串 `host-downloading 4 partitions`），
   以及 **`csot,pp8807hb1-1` 面板 follower 的实际绑定**（该面板驱动已在上游）。
3. **要写的信只剩一封**：给 `linux-input` 的「先把 SPI 传输 + NT36536 变体接进 `novatek-nvt-ts`」+ 附「固件 blob 想进 `linux-firmware`，请问走哪个许可与目录」——
   两问合一封，量小、可答复；不要重复 2020/2023 的老路（那两次的问题已经被回答过）。

## 10. 备料进度（2026-12-01 16:1xZ，两个 commit）

- **已出 2/5 枚**（`patches/upstream/nt36536-ts-20261201/`，基底 **7.4-rc5 = `fe6ff8d5d675c`**）：
  ① `nvt_ts_bus_ops` 抽象（+41/−13，零行为变化）；② 拆 `novatek-nvt-ts-core.c` + `-i2c.c` + `.h`（模块名仍 `novatek-nvt-ts.ko`，`novatek-nvt-ts-y := …`；MAINTAINERS 模式改 `novatek-nvt-ts*`）。
- **门禁实测**（空 worktree `/tmp/nvt-check`，已删）：`git apply --check` **2/2 rc=0**；`make -j18 W=1 … M=drivers/input/touchscreen novatek-nvt-ts.o`
  → `CC core / CC i2c / LD` **0 warning**；`checkpatch --strict --ignore BAD_SIGN_OFF` ①**0E/0W**、②**0E/1W**（`MAINTAINERS` 提示，已用改动回应）。
- **为什么先拆再写 SPI**：树内**没有任何驱动在单个文件里同时注册 i2c 与 spi**（`grep` 全树 0 命中），
  两种受认可的形状都是 core + 总线 shim（`goodix_berlin_{core,i2c,spi}`、`tsc200x-core`+`tsc2007_{i2c,spi}`、`cyttsp_core`+`cyttsp_{i2c,spi}`）⇒ 先把 core 拆出来，SPI 就是纯新增文件。
- **剩下三枚的难点已写在 `patches/upstream/nt36536-ts-20261201/README.md` §2**：SPI 帧（命令字节 + 1 dummy，载荷从 MISO 第 3 字节起，**需上机验证**）、
  NT36536 变体（16 位大端坐标 + 65 字节补码校验，与 NT11205 的 12 位拆半字节不同）、no-flash 固件下载（≈417 行，卡在可再分发性）。
- 工作树：`wt/nt36536-20261201`（detached @ 7.4-rc5，commit `5dc14345df674` + `5886c33fede43`），收工已确认 clean；`build-slot` 已 drop。

## 11. 备料进度 ②（2026-12-01 16:2xZ）：SPI 总线 + binding，共 4/5 枚

| # | 内容 | 门禁（空 7.4-rc5 worktree 复跑） |
|---|---|---|
| 3 | `novatek-nvt-ts-spi.c`（`spi_write_then_read()` 一条 message：地址字节 + 1 dummy + 载荷）+ 隐藏 `TOUCHSCREEN_NOVATEK_NVT_TS_CORE` + `TOUCHSCREEN_NOVATEK_NVT_TS_SPI`；core 导出 `nvt_ts_probe`/PM/两颗 chip data ⇒ 拆成 3 个模块（`-core.ko` / `-ts.ko` 名字不变 / `-ts-spi.ko`） | apply rc=0；`CC core / CC i2c / CC spi / LD ×3` 0 warning（`W=1`）；`aarch64-nm -u` 里 5 个 `nvt_*` 全部由 core 导出（modpost 无我们符号的 undefined） |
| 4 | binding 增 `spi-peripheral-props.yaml` 引用 + SPI 例子（compatible 不变，总线由父节点决定） | `dt_binding_check DT_SCHEMA_FILES=…` **rc=0**（36 s，`DTEX`/`DTC` 通过，无 warn） |

- **checkpatch 逼出来的两条硬规矩**（值得记）：① **DT binding 必须单独一枚**（`--strict` 直接告警）；② `EXPORT_SYMBOL_GPL()` 必须紧跟函数/变量定义（末尾集中导出会被点出来）⇒ 本轮据此把「SPI 驱动」与「binding」拆成 3、4 两枚，并把导出挪到定义处。
- **一个会静默少编的坑**：`make olddefconfig` 之后 `include/config/auto.conf` 可能仍是旧的（本轮 `.config` 16:19 vs `auto.conf` 16:09），
  于是 `obj-m` 里没有 `novatek-nvt-ts-core.o` / `-spi.o`，`make M=… modules` **照样 rc=0 但只编出 i2c 那个**。
  显式 `make … include/config/auto.conf` 后三个模块才齐。判据 = `grep -cE "NOVATEK_NVT.*=m" include/config/auto.conf` 应 = **3**。
- 余下 1 枚（NT36536 变体 + no-flash 固件下载）的难点与上机验证要求见 `patches/upstream/nt36536-ts-20261201/README.md` §2；
  `SEND.sh` 现在 4/5 ⇒ **rc=3 拒发**（实测）。

## 12. 问信已发（2026-12-01T16:28Z）

- **落点**：`linux-input@vger.kernel.org`（已订阅，10-13 确认信在 Sent Items #97）+ Cc `hansg`（nvt-ts maintainer）、`dmitry`（input maintainer）、`phone-devel`、以及三位先例作者（`konrad.dybcio` / `kholk11` / `gchan9527`）。
- **只问一件事**：no-flash 固件怎么处理 —— (a) `firmware-name` + `linux-firmware`（需厂商授权，`WHENCE` 今天触屏固件 0 条）；(b) 只 `firmware-name`、blob 用户/发行版自备（`goodix_fwupload.c`/`apple_z2.c` 先例）；(c) 其它偏好。同时说明「若希望先看 4 枚补丁再议固件」也可以。
- **发前查重**：patchwork `q=no-flash firmware` **0 命中**；2024-10-15 那轮 SPI RFC/RFT 里**固件问题从没人回答过**（只有 binding 意见）⇒ 这是新问题，不是重问。
- **报备**：`out/mail-20261201/SENT.md` §10（Message-ID `<179611371702.1830771.5623175931444724109@mail.ustc.edu.cn>`，Sent Items #424，7 收件人，AI 披露在正文末）。
- **归档复核待下一轮**：lore 仍 Anubis；marc.info `l=linux-input&s=NT36536` 发后 2 min 无命中（索引滞后）。
- **纪律**：回信之前**不动第 5 枚**（固件下载 ≈417 行），避免白写；`patches/upstream/nt36536-ts-20261201/SEND.sh` 仍是 4/5 rc=3 拒发。

## 13. 备料进度 ③（2026-12-01 16:5xZ）：NT36536 解码 + binding compatible，共 6/7 枚

| # | 内容 | 门禁（空 7.4-rc5 worktree 复跑） |
|---|---|---|
| 5 | `chip_data` 扩成 `{chip_id, max_touches, report_touches}`；NT11205 解码搬进 `nvt_ts_report_nt11205()`；**新增 NT36xxx 解码**（108 B 载荷 + 校验字节、记录从 offset 1 起、16 位大端、`b[5]`=width）+ 包补码校验（`~sum(buf[1..64])+1 == buf[65]`）；**参数块改为「chip_id 为 0 就不读」**（NT36536 几何走 DT、槽位走 chip data）；无参数块时 IRQ 类型取 DT 的 `interrupts` | apply rc=0；三模块 `W=1` **0 warning**；`checkpatch --strict` **0E/0W** |
| 6 | binding 枚举加 `novatek,nt36536-ts` | `dt_binding_check` **rc=0**；`checkpatch` **0E/0W** |

- 累计：**6/6 apply rc=0**（空树上逐枚 apply 全 OK）、三模块编译 0 warning、binding 检查绿。
- 剩下第 7 枚（no-flash 固件下载 ≈417 行 + `firmware-name`）**故意不动**：等 `linux-input` 对 §12 那封问信的回答（`out/mail-20261201/SENT.md` §10）。
- **上机验证方案已写进系列 README**（第 7 枚段）：本机 DT 现在绑的是独立驱动 `novatek-nvt36xxx-spi`，两者不能同时绑同一节点 ⇒ 验证必须「换 compatible + 关掉老驱动的 Kconfig + `evtest` 真有触点才算过 + RAM 起新核前先部署整套 `/lib/modules/<UTS>`」。
- 一个 checkpatch 副作用值得记：**DT binding 的改动每次都逼出「必须单独一枚」**（`--strict` 直接告警），所以系列里 binding 是 4 与 6 两枚独立提交。
