# aw88461 上游化备料（G-E1）——取证 / 拆件 / 门禁 / 对齐偏离（2026-12-01）

**状态（2026-12-01 06:0x 现查更新）：v1 已于 2026-11-30T23:28+0800 实发（3 封 250，cover `<20261130152838.979263-1>`；lore/patchwork 已归档）；sashiko-bot 5 条自动评审 → v2 整改件 `patches/upstream/aw88461-20261201-v2/`（过全门禁，发送受阻于 keyring 锁）。**
> 本文以下正文保留 v1 备料时的原始读数（547 行驱动等）；v2 后的数字以 `patches/upstream/aw88461-20261201-v2/README.md` 与 `archive/20261219-reports-old/aw88461-sashiko-review-20261201.md` 为准。

> **★2026-12-01 14:03 本轮进度：v2 已实发（07:47，patchwork 15039558/15039559 = new）→ sashiko 第 6 条 `[Medium]` 核到代码成立 → v3 已实发。**
> v3 = `patches/upstream/aw88461-20261201-v3/`（driver 657 行；patch 1 内容与 v2 逐字节相同），
> 改动仅 `aw88461_down()` 补成 `stop()` 的超集收尾（静音 → `TXEN=0` → 音量 1023 → `AMPPD|PWDN`），
> 门禁 apply 2/2、checkpatch 0E/1W、arm64 单文件/整模块 0 warning、dry-run 12 收件人；
> 实发 3 封 `Result: 250`，cover `<20261201060310.2982169-1-xiaqinghuan@mail.ustc.edu.cn>`。
> 报备 `out/mail-20261201/SENT.md` §9；**待复查**：patchwork 出现 `[v3,1/2]`/`[v3,2/2]` 且 v2 转 superseded。 产物 = `patches/upstream/aw88461-20261201/`（2 枚补丁 + `README.md` + `GATES.md` + `logs/`）。
任务来源 = `TASKS/UPSTREAM.md` 末节缺口台账 **G-E1**（`awinic,aw88461`；上游 `sound/soc/codecs/aw88461.c` 404）。

> **★父代理独立复核（2026-11-30T14:1xZ）**：`wc -l` = 547 / `sha256sum` 前缀 `ba583b08` ✓；在独立 worktree（`mainline/master` = `fe6ff8d5d675c`，7.4.0-rc5）上 `git apply --check` **2/2 rc=0**、apply 后 `aw88461.c` 与 binding yaml 与 `build/daily` **逐字节相同**（`diff -q` 空）、`checkpatch --strict --ignore BAD_SIGN_OFF` = **0E/1W**（W = MAINTAINERS 提示，与报告一致）。

## 0. 结论摘要（数字）

| 项 | 读数 |
|---|---|
| 驱动 | `build/daily/sound/soc/codecs/aw88461.c` = **547 行 / 15328 B**，sha256 `ba583b081d8c…e4cc3e6d7b3d05` |
| binding | 本地比上游多 **+223 B / +11 行**（2240 B/102 行 → 2463 B/113 行），**纯增量**（`enum` 1 行 + `allOf` 一个 `if/then` 分支 10 行），无删除、无重排 |
| 拆件 | **2 枚**：`0001` binding / `0002` driver+Kconfig+Makefile；**DTS 不进系列**（§2） |
| 系列体积 | 3 文件 **+562 −0** |
| 门禁 ERROR | checkpatch `--strict --no-tree`：**0 条真 ERROR**；唯一 ERROR = `Assisted-by: LLM` 触发的 `BAD_SIGN_OFF`（已知假阳性，上游已合入件同形，§3） |
| 编译 | 单文件 `rc=0 / 0 warning`（`W=1`）；整模块链路出 `snd-soc-aw88461.ko`（`alias=of:N*T*Cawinic,aw88461`） |
| binding 门 | `dt_binding_check` **rc=0**；消费者正/负样本 3/3 如预期（真消费者 0 诊断；缺 `firmware-name`、带 `sync-flag` 各被拒） |
| 基线 | 三处被改文件在 **v7.4-rc3 / rc5 / mainline-master 三处 blob hash 全同** ⇒ 该系列对 7.4-rc5 同样干净 |

## 1. 取证现状（命令 + 读数）

```sh
# ① 上游有没有这件
$ git -C build/daily show mainline/master:sound/soc/codecs/aw88461.c
fatal: path 'sound/soc/codecs/aw88461.c' does not exist in 'mainline/master'      # = 404
$ git -C build/daily show mainline/master:Documentation/devicetree/bindings/sound/awinic,aw88395.yaml | grep -c aw88461
0
$ git -C build/daily show mainline/master:MAINTAINERS | grep -i 'aw88395\|awinic'
4531:AWINIC AW88399 HDA SIDE CODEC DRIVER        # 唯一 awinic 条目，与本家族无关

# ② 本机件
$ wc -lc build/daily/sound/soc/codecs/aw88461.c
547 15328 build/daily/sound/soc/codecs/aw88461.c
$ sha256sum build/daily/sound/soc/codecs/aw88461.c
ba583b081d8c5e741b384f02ac69f9c4eda80396bf4e37ace7e4cc3e6d7b3d05

# ③ 与同族驱动的差异规模（没有 diffstat，用 git diff --no-index --stat）
$ cd build/daily/sound/soc/codecs
$ git diff --no-index --stat aw88395/aw88395.c aw88461.c   # +432 −457（源 572 行 / 目标 547 行）
$ git diff --no-index --stat aw88261.c aw88461.c           # +391 −1200（源 1356 行）
$ git diff --no-index --stat aw88399.c aw88461.c           # +421 −695（源 821 行）
```

读法：三个「差异」都接近「整文件重写」量级 ⇒ 这**不是**在某个同族文件上打补丁能得到的件，
它是一个**独立驱动文件**（复用 `aw88395/aw88395_device.h` 的 `struct aw_device` 与 lib 的 ACF 解析），
只有寄存器编号/上电序列/控制面是自家的。这也直接决定了 §2 的拆件形状。

```sh
# ④ binding 差异（逐行）
$ diff -u <(git -C build/daily show mainline/master:Documentation/devicetree/bindings/sound/awinic,aw88395.yaml) \
          build/daily/Documentation/devicetree/bindings/sound/awinic,aw88395.yaml
@@ -23,6 +23,7 @@ properties:      # compatible enum：+ awinic,aw88461
@@ -60,6 +61,16 @@ required:       # allOf：+ if(compatible==aw88461) then required reset-gpios,
                 #        firmware-name；properties: awinic,sync-flag: false
# 只此两处；行数 102 → 113，字节 2240 → 2463（+223）
```

```sh
# ⑤ DTS 消费者原文（build/daily 工作树，未提交的 iris 段与本件无关）
$ grep -n -A9 'speaker_left: amplifier@34' build/daily/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts
2110: &i2c9 {
2111: 	status = "okay";
2113: 	speaker_left: amplifier@34 {
2114: 		compatible = "awinic,aw88461";
2115: 		reg = <0x34>;
2116: 		#sound-dai-cells = <0>;
2117: 		reset-gpios = <&tlmm 120 GPIO_ACTIVE_LOW>;
2118: 		firmware-name = "awinic/y700-gen4-speakers.bin";
2119: 		awinic,audio-channel = <0>;
2120: 		sound-name-prefix = "Left";
2121: 	};
2123: 	speaker_right: amplifier@37 {   # reg 0x37 / tlmm 128 / audio-channel 1 / prefix "Right"
```

消费者形状与 binding 新约束**一一对应**：两个实例都带 `reset-gpios` + `firmware-name`，
都不带 `awinic,sync-flag`，都不带 `dvdd-supply`（binding 的 `else: dvdd-supply: false` 正好允许）。
这条对应关系已被 `dt-validate` 正/负样本实测（§3 G4b）。

## 2. 拆件依据：2 枚（binding 先行 + driver），DTS 不进

**能拆，且应该拆成 2 枚**：

1. binding 改动是**纯增量**（+11 / −0），不重排、不删属性 ⇒ 独立成枚不会与别家的 binding 改动打架；
2. sound 子系统惯例就是 DT 先行（`ASoC: dt-bindings:` 一枚 + 驱动一枚），Krzysztof/Rob 只看 1/2，
   Mark Brown 看 2/2，两个评审面分开；
3. 反过来**不能拆成 3 枚**（driver 文件 / Kconfig / Makefile 各一枚）：中间态会出现
   「`Kconfig` 指向不存在的 `aw88461.c`」的窗口，且 `git bisect` 到那一步会编译失败。

**DTS 不进本系列**，依据（现查）：

- 消费者在 `sm8750-lenovo-elden.dts`，而该板 DTS **不在上游**：`elden` 在 `mainline/master` 与
  `linux-next` 仍 0 命中（M3-DTS v10 在飞，2026-11-26 投出）；
- 若把 DTS 塞进本系列，会与在飞的 M3-DTS 系列**同文件冲突**，并把「codec 支持」和「板级支持」
  两个评审面搅在一起（Krzysztof 对 DTS 系列会另要求 `sound{}`/dai-link 形状）；
- 正确顺序 = 本系列（binding + codec）合入 ⇒ M3-DTS 后续版本补 `amplifier@34/@37` 两节点 +
  `sound{}` 的 dai-link/UCM 资产（§5）。

## 3. 门禁（命令 + 原始结果；完整日志在 `patches/upstream/aw88461-20261201/logs/`）

| 门 | 命令 | 原始结果 |
|---|---|---|
| G1 落树 | v7.4-rc3 worktree（`aebb72744764`）内 `git apply --check -v` + `git apply --index` ×2 | `check rc=0 / apply rc=0` **×2**（`G1-apply.log`） |
| G1b 与本地树等价 | `git -C build/daily apply --check -R <patch>` ×2（**只 check，不写 build/daily**） | **2/2 rc=0** ⇒ 补丁内容 = `build/daily` 现有件（`aw88461.c` 补丁后 sha256 双向 `ba583b08…3d05`） |
| G2 checkpatch | `scripts/checkpatch.pl --strict --no-tree --no-signoff <patch>` | 0001：`total: 1 errors, 1 warnings, 0 checks, 23 lines checked`；0002：`total: 1 errors, 2 warnings, 0 checks, 580 lines checked`；**两条 ERROR 同一条**：`ERROR: Unrecognized email address: 'LLM'`（`#13/#18: Assisted-by: LLM`） |
| G2b 去假阳性 | 同上 + `--ignore BAD_SIGN_OFF` | `0 errors, 0 warnings`（0001）/ `0 errors, 1 warnings`（0002，W = `does MAINTAINERS need updating?`） |
| G3 单文件编译 | `make O=… -j8 W=1 M=sound/soc/codecs aw88461.o`（`ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-`） | `CC [M] aw88461.o`，**rc=0，0 warning**（`G3b-single-object.log`） |
| G3b 整模块 | `make O=… -j8 W=1 KBUILD_MODPOST_WARN=1 M=sound/soc/codecs modules` | rc=0，日志内 `warning:` 计数 **0**；产出 `snd-soc-aw88461.ko`，`strings` 段：`alias=of:N*T*Cawinic,aw88461`、`description=Awinic AW88461 I2S amplifier driver`、`license=GPL`（`G3-build-W1.log`） |
| G4 binding | `make O=… DT_SCHEMA_FILES=Documentation/devicetree/bindings/sound/awinic,aw88395.yaml dt_binding_check` | **rc=0**，`CHKDT / LINT / STYLE / DTEX / DTC` 全过（dtschema 2026.9）（`G4-dt-binding-check.log`） |
| G4b 消费者形状 | `dt-validate -p <bindings> -s processed-schema.json`，样本 = `logs/consumer-*.dts` | `consumer-ok`：**0 诊断**；`consumer-no-fw`：`'firmware-name' is a required property`；`consumer-syncflag`：`False schema does not allow True`（`G4b-dt-validate-consumer.log`） |
| G5 dtbs_check | — | **N/A**：0 个 DTS 改动 ⇒ 无 DTB 可校；消费者 DTS 不在上游（§2） |
| G6 mailinfo | `git mailinfo` ×2 | **2/2 rc=0**，Subject 原样还原（`G6-mailinfo.log`） |

### 3.1 唯一 ERROR 的定性（如实）

stock checkpatch 把任何**无邮箱**的 `*-by:` 行判 `BAD_SIGN_OFF`。本项目对内核列表的 AI 披露口径
（`AGENTS.md` 2026-10-31 条）要求这行存在；上游已合入件 `be5e7367bceb`
（`power: supply: qcom_battmgr: Allow setting the USB input current limit`，`sre/linux-power-supply.git`）
在 `Signed-off-by` 前就是裸 `Assisted-by: LLM`（本仓留档 `../charger-icl-20261125/upstream-be5e7367bceb.patch:24`）。
⇒ 记为「已知假阳性」，与既有先例（aw86927 v4：2 条 `Unknown commit id` 假阳性）同处理口径。
若投前决定不留这行裸 trailer，唯一改法 = 换成我们已投系列用的块状披露
（`../coresight-moduletable-20261127/v2-0001-*.patch` 的 `*** AI-assistance disclosure ***` 段），代码一字不改。

## 4. 与上游 aw88395 家族的对齐点 / 偏离点（维护者最可能挑的地方）

### 4.1 对齐点（可以直说「照同族写的」）

| 面 | 证据 |
|---|---|
| 复用深度与同族一致 | 只调用 lib 的两个入口 `aw88395_dev_load_acf_check()` + `aw88395_dev_cfg_load()`（`aw88395_lib.c:1140/989`，均 `EXPORT_SYMBOL_GPL`），与 `aw88166.c` / `aw88261.c` / `aw88081.c` / `aw87390.c` 的调法**逐名相同**；不重复实现 ACF 解析 |
| Kconfig 形状 | `depends on I2C` + `select REGMAP_I2C / GPIOLIB / FW_LOADER / SND_SOC_AW88395_LIB`，与 `SND_SOC_AW88261` / `SND_SOC_AW88399` 同构；`Makefile` 两行（`snd-soc-aw88461-y := aw88461.o` + `obj-$(CONFIG_SND_SOC_AW88461)`）位置紧跟 `aw88399` 家族块 |
| regmap | 8-bit reg / 16-bit big-endian value，与 `aw88261_remap_config`、`aw88395` 一致 |
| 设备属性 | 读 `awinic,audio-channel` / `firmware-name`，与同族同名同语义；不读 `awinic,sync-flag`（binding 对该 compatible 明确 false，与硬件无相序线一致） |
| 供电 | 不取 `dvdd`（binding 的 `else: dvdd-supply: false` 与 `aw88261` 的 `devm_regulator_get_enable(..., "dvdd")` 互为补集） |
| 结构 | `SOC_SINGLE_EXT` 音量控件 + `SND_SOC_DAPM_AIF_IN` / `PGA_E` / `OUTPUT` 三件套路由，与 `aw88261` 的 DAPM 形状同族 |
| 冒烟证据 | `snd-soc-aw88461.ko` 的 `of:` alias、`module_i2c_driver`、`.shutdown` 钩子齐备 |

### 4.2 偏离点（**必须**在 cover/回信里主动交代，否则会被问）

| # | 偏离 | 事实 | 建议口径 |
|---|---|---|---|
| D1 | **上电序列自己写，不走 lib 的 `aw88395_dev_start/stop`** | 本件有 `aw88461_start()/aw88461_stop()/aw88461_fade()`（PWDN→PLL lock→AMPPD→TXEN + 双向 64 step 音量斜坡 + `AW88461_FAULTS` 位判定）；PID 0x2308 **无软件 VCALB 寄存器**（ACF 里 `0xff` 是哨兵，代码有注释） | 维护者若问「为什么不用 lib」，答案就是这一条 + 实测：lib 的 `aw88395_dev_start()` 的校准/看门狗步骤对 2308 不存在 |
| D2 | **I2C 在 workqueue 里做**（`.trigger` 只 `schedule_work()`） | PCM trigger 处于 atomic 上下文，`guard(mutex)` + I2C + `usleep_range` 都不能直接跑；同族是在 DAPM `PRE_PMU/POST_PMD` 里同步做 | 这是本件唯一「结构性」创新点，回信要给出「trigger → work」的两条理由（atomic + I2S 时钟可能尚未起，见 `aw88461_event()` 注释） |
| D3 | **DAI 面窄** | `rates = SNDRV_PCM_RATE_48000`、`channels 2/2`、仅 playback、无 `set_tdm_slot`、DIALOG 名 `"Playback"`（同族 = 8k–48k、1–2ch、playback+capture、`"Speaker_Playback"`、有 TDM） | 板级 `sound{}` 固定 48k/2ch 立体声；PID 2308 无 ADC 通路 ⇒ 无 capture。**若维护者要求放宽，改 DAI 面即可（不动寄存器序列）** |
| D4 | **无 IRQ / 看门狗 / 故障恢复** | 故障置 `faulted` 后 `-EIO` 粘住，只在 `shutdown` 里复位；无 `SOC_SINGLE` 的 RE/膜片温度等 profile 控件 | 本板 INT 脚未接（DT 无 `interrupts`）⇒ 只能轮询状态位；如实写在 cover，别假装有保护 |
| D5 | **`i2c_device_id` 表缺席** | 只有 `of_device_id`（同族两份都有 `aw88xxx_i2c_id[]`） | 无 ACPI/板级 `i2c_new_client_device` 用户；若维护者坚持，加 3 行即可 |
| D6 | 其它小差 | `MODULE_LICENSE("GPL")`（同族 `"GPL v2"`）；`devm_kzalloc`（同族新的 `devm_kzalloc_obj`）；`Kconfig` 块位置放在 `AW8738` 之后而非家族块末尾；组件用静态 DAPM 数组（同族 `aw88261` 还在 `component->probe` 里 `snd_soc_dapm_new_controls()`，本件是更新式的写法） | 都是风格项，**不值得先改**（会与本地树分叉）；维护者点名再动 |

## 5. 剩余缺口

1. **上机实测证据（最大缺口）**：本轮纯备料、未上机。投前必须补一段「playback 起来、无 `PLL lock failed` /
   `amplifier ready failed` 日志、左右声道分得开、音量/静音可控」的可复现记录（`dmesg` 片段 + 播放命令）。
   `AGENTS.md` 2026-10-31 条要求每条论断附可复现证据。
2. **DT 消费者**：`sm8750-lenovo-elden.dts` 的两个 `amplifier@34/@37` + `sound{}` dai-link 随 **M3-DTS** 后续版本走；
   `sound{}` 的 tplg/UCM 资产属发行版打包，不进上游。
3. **同族一致性风险**：若 Awinic（`Weidong Wang`）后续自己发 `aw88461` 驱动，本系列会撞车 ——
   与 `Awinic` 系件的历史模式（M2 的 A1、M12 的 battmgr）相同，属于已知外部风险；投前建议在 lore 用
   `aw88461` 现查一次（本轮未查网，纯本地）。
4. **Kconfig 顺序小瑕**（D6）：不影响功能，投前可选 polish。

## 6. 可发件路径 + 复跑命令

发件顺序：**1/2 binding 先，2/2 driver 后**（同系列一信两枚，`git format-patch` 成品可直接发；
收件人按 `README.md` §3 的 MAINTAINERS 现查结果）。复跑链（约 3 min，比逐条快）：

```sh
cd /home/xuqianhui/y700-elden
P=$PWD/patches/upstream/aw88461-20261201
# 0) 与本地树等价（不写 build/daily）
git -C build/daily apply --check -R "$P/0001-"*.patch && git -C build/daily apply --check -R "$P/0002-"*.patch
# 1) 干净落树 + checkpatch
git -C build/elden-tree worktree add --detach /tmp/aw88461-apply v7.4-rc3
cd /tmp/aw88461-apply
git apply --check -v "$P/0001-"*.patch && git apply --index "$P/0001-"*.patch
git apply --check -v "$P/0002-"*.patch && git apply --index "$P/0002-"*.patch
for f in "$P"/000[12]-*.patch; do ./scripts/checkpatch.pl --strict --no-tree --no-signoff "$f"; done
# 2) binding 门
make -j8 O=/tmp/aw88461-b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
     DT_SCHEMA_FILES=Documentation/devicetree/bindings/sound/awinic,aw88395.yaml dt_binding_check
# 3) 编译门（arm64 defconfig + CONFIG_SND_SOC_AW88461=m；M= 产物落在源码目录）
make -j8 O=/tmp/aw88461-b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig
./scripts/config --file /tmp/aw88461-b/.config -d STACKPROTECTOR -d STACKPROTECTOR_PER_TASK \
                 -e STACKPROTECTOR_NONE -m SND_SOC_AW88461
make O=/tmp/aw88461-b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig modules_prepare
make -j8 O=/tmp/aw88461-b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 M=sound/soc/codecs aw88461.o
# 4) 收工
cd /home/xuqianhui/y700-elden && git -C build/elden-tree worktree remove --force /tmp/aw88461-apply && rm -rf /tmp/aw88461-b
```

（本轮原始日志与样本 DTS 已留在 `patches/upstream/aw88461-20261201/logs/`，不必重跑即可复核。）

## 7. 本轮临时件（已清理）

| 路径 | 用途 | 状态 |
|---|---|---|
| `/tmp/aw88461-prep/tree` | v7.4-rc3 worktree（落树/编译/binding 门） | `git -C build/elden-tree worktree remove --force` 已删 |
| `/tmp/aw88461-prep/build` | `O=` 构建目录 | `rm -rf` 已删 |
| `/tmp/aw88461-prep/repo` | 生成 `format-patch` 的临时仓（base = 三件上游文件 @7.4-rc5） | `rm -rf` 已删 |
| build 槽位 `214450-3454964-y700-elden_aw88461`（-j8） | 编译门 | 已 `build-slot drop` |
| `build/daily` 工作树 | 只读：`git apply --check -R`（不写） | 状态未变（仍为原有 10 个 M 项，与本件无关） |
