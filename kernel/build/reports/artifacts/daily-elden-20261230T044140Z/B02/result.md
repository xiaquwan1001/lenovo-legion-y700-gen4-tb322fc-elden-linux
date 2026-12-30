# B02 10/10

- RUN `elden-20261230T044140Z` · TASK `B02` · 仓根 `/home/xuqianhui/y700-elden` · 预算 35 min（墙钟 08:18:20Z→08:26Z，全部主机操作；未接触设备/SSH/fastboot/部署/签署/发信/推送；未派子）
- 提交：候选 `e0b91505a034323ef80dcf3b8a2622e1cb4c7503`（父 BASE `38d060ca77529cafec597c5858bb937b4a774b27`，轻量 tag `vk215`）
- UTS：`7.4.0-debug-vk215-suspend-rustbinder-ge0b91505a034`
- boot SHA：`device/out/boot-elden-vk215.img` = `c0ed1c0d35cfe6d961f9093ca79bb1aefe2cc565b996365bdbbc28464c2bc8ed`（86,708,224 B）；boot_id：**未上机**，无（本卡禁真机，仅主机反解/离线门）
- 前置：`B01/identity.tsv` SHA-256 = `565da0c6906350b12cd7d388aa53db46598e221d50a0bc7c0f5837896f595bbf`（与任务值一致）；`B01/.config` = `B01/final.config` = `final.config` SHA-256 `7e8b658ee4b337f7621ca63b30cefe7bf3a8dbf963b871e626644ba6ce8ca566`

## 逐项：输入 → 命令和退出码 → 实测/阈值 → 证据（相对本目录）及 SHA-256

| # | 项 | 输入 → 命令和退出码 | 实测 / 阈值 | 证据（SHA-256） |
|---|---|---|---|---|
| 1 | 前置与 O_DIRECT SHA | 读 `AGENTS.md`、`kernel/build/drafts/vk214-daily-acceptance.md`、`kernel/build/reports/vk214-daily-gap-20261230.md`、`B01/result.md`、`B01/identity.tsv`；`python3 -B device/scripts/odirect-sha.py --tsv --require-odirect IMG IMAGE DT RD BUNDLE` rc=0；按 identity 逐键比对 | `identity.tsv` 21 键读数；O_DIRECT 5/5（rc=0，无 buffered 回退）；IMG/IMAGE/DT/RD/BUNDLE 五件实测 SHA 与 identity `*_SHA256` 全匹配（0 mismatch）；BUNDLE 大小 20,113,951 B、IMG 86,708,224 B、IMAGE 65,774,080 B、DT 157,121 B、RD 64,595,425 B | [identity-env.txt](identity-env.txt) `b11d5342…`；[assets-odirect.tsv](assets-odirect.tsv) `80368c50…`；[assets-odirect.err](assets-odirect.err) 空 `e3b0c442…` |
| 2 | 成品解包三件与 cmdline | `python3 -B device/scripts/mkbootimg.py --unpack device/out/boot-elden-vk215.img --unpack-dir $W/unpacked` rc=0；`gzip -dc unpacked/kernel | cmp - IMAGE` rc=0；`cmp unpacked/dtb DT` rc=0；`cmp unpacked/ramdisk RD` rc=0 | unpack 头 `header_version=2`、cmdline 全文=`console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux androidboot.slot_suffix=_b crashkernel=640M` 与 identity `CMDLINE` 逐字相等，含 3 必需 token、无试验开关；`unpacked/kernel`（Image.gz）SHA=`412c36cb…`、`gzip -dc` 后 Image SHA=`4ceedeab…`（=identity IMAGE_SHA256）、DTB SHA=`f7dfc9c1…`、ramdisk SHA=`3282ae6c…`；解包三件与树内/身份件逐字节相等；成品 Image 内含 UTS 串 8 次；同参重打包 `neg/repro.img` SHA=`c0ed1c0d…` 与原 IMG 逐字节相等（镜像构造同源） | [unpack-verify.log](unpack-verify.log) `9e98b3ab…`；[unpacked-properties.tsv](unpacked-properties.tsv) `c6f0e03c…` |
| 3 | 成品静态门 0 项 + 原 vk214 仍 9 项 | `python3 -B kernel/build/scripts/check-elden-daily-image.py device/out/boot-elden-vk215.img` rc=0；同命令 `device/out/boot-elden-vk214.img` rc=1 | 成品 `0 static gap(s); runtime untested`；原 vk214 `9 static gap(s)`，9 条 FAIL 文本逐条落盘（NVT36XXX_SPI != y、wcn7861-pmu、wcn7861-bt、aw86937、battery-current-inverted、GC08A8、GT9764、S5KJNS、u32 0x44050000）；未改 vk214 原件（SHA=`76168b18…`） | [image-check.log](image-check.log) `56bf3f8f…`；[image-check-vk214.log](image-check-vk214.log) `a550f2b8…` |
| 4 | ABI 配置门 | `kernel/build/scripts/check-abi-config.sh $A/B01/.config` rc=0 | 参考 `kernel/build/patches/config-daily-c3-uinput-20261113`；27/27 项一致（SUSPEND=y、PM_SLEEP=y、ARM64_VA_BITS=52、4K_PAGES=y、NR_CPUS=512、PREEMPT=y、MODVERSIONS 未设置等），无 SKIP_ABI_ASSERT | [abi-config.log](abi-config.log) `c20a8bc8…` |
| 5 | 三单变量负例各自命中 | 在 `$W/neg` 临时副本用 libfdt 各改 1 处 DTB 属性后 `mkbootimg.py` 重打包，逐个跑 check-elden-daily-image.py | 三改件 `dtc` 反编译 diff 各仅 1 处属性变化（见 diff）；三件 rc=1，`hit=1` 且唯一 FAIL 恰为各自预期：a830id→`Image: no u32 for DT chip ID 0x44050000`；nozap→`DTB: missing GPU zap-shader firmware-name`；notouch→`DTB: no enabled novatek,nt36536-ts`。不依赖只数失败数 | [negative.tsv](negative.tsv) `dea66efc…`；[neg-a830id.dts.diff](neg-a830id.dts.diff) `36c6e284…`；[neg-nozap.dts.diff](neg-nozap.dts.diff) `127d0c34…`；[neg-notouch.dts.diff](neg-notouch.dts.diff) `77a47d5e…`；[negative-artifacts.sha256](negative-artifacts.sha256) `306f0915…` |
| 6 | 成品内嵌 IKCFG_ST 配置核对 | 从 `unpacked/kernel`（gzip）解出 Image，定位 `IKCFG_ST\x1f\x8b` 后 zlib 解压；`sha256sum`；Python 逐项比 H08 `config-merge.tsv` status=ok 键 + 任务/B02 必查键 | 内嵌配置 333,919 B / 12,326 行；SHA=`7e8b658e…`，与 `B01/.config`、`B01/final.config`、B01 树 `.config` 逐字节一致；186 键核对 **0 mismatch**：ARM64_BTI_KERNEL=y、RUST=y、ANDROID_BINDER_IPC_RUST=y、PSTORE_RAM=y、PSTORE_BLK=m、PSTORE_BLK_BLKDEV=/dev/disk/by-partlabel/pstoreblk、KEXEC_FILE=y、CRASH_DUMP=y、BOOT_CONFIG=y、QCOM_SPMI_ADC_TM5_GEN3=y、DRM_MSM/DSI=y、TOUCHSCREEN_NOVATEK_NVT36XXX_SPI=y、INPUT_AW86927=y、POWER_SEQUENCING_QCOM_WCN=y、BT_HCIUART_QCA=y、AW88461/QDSP6_APM/SC8280XP=y、CAMSS/GC08A8/GT9764/S5KJNS=m、IRIS=m、WL2868C=m 等 | [config-embedded](config-embedded) `7e8b658e…`；[config-diff.tsv](config-diff.tsv) `270e5bfb…` |
| 7 | 成品 DTB 反解属性 152 项 | `python3 -B $A/H08/dt-readback-check.py $W/unpacked/dtb` rc=0 | **PASS=152 FAIL=0 total=152**（R1-R2、G1-G7 GPU/GMU/zap、A1-A3 ADSP 12 MiB no-map 无 reusable、M1-M8 ramoops disabled 1/2/1、P1-P6 GPR 3/7、D 显示双 DSI、T 触屏、W/B/L/I 无线/电池/相机/Iris、N1-N12 NTC、E1-E4 时钟与温区）；检查的是**成品解包 DTB**，不是树内产物 | [dt-readback.tsv](dt-readback.tsv) `28b8065a…`；[dt-readback.err](dt-readback.err) 空 |
| 8 | 模块清单与全 `.ko` 属性 | `tar -tzf $BUNDLE > $E/modules.txt` rc=0；`tar -tzf $BUNDLE | diff - $E/modules.txt` rc=0；Python 遍历 tar 读每件 ELF `.modinfo` | `modules.txt` 1,522 行，与 `tar -tzf` 原名/原顺序逐行一致（无前缀、无省略、0 非 `.ko` 条目）；1522/1522 `.ko`：唯一模块名 1522（0 重名）、`name == basename(-→_)` 0 例外、vermagic 全部 `7.4.0-debug-vk215-suspend-rustbinder-ge0b91505a034 SMP preempt mod_unload aarch64`（UTS 前缀 0 例外）、614 个模块的 `depends` 1,033 条引用（277 个不同依赖）全部可按 `-`/`_` 归一解析到包内（0 未解析） | [modules.txt](modules.txt) `c75eea83…`；[module-audit.tsv](module-audit.tsv) `38188c60…`；[module-check-summary.txt](module-check-summary.txt) `bbda7b58…` |
| 9 | 必需模块与模块数口径 | 从 BUNDLE 逐件核相机/解码/FastRPC/稳压等必需模块 | `MODULE_COUNT` 按新配置与实包计 **1522**（不用 1519/1520 判绿）；必需模块 10/10 在包且 UTS 一致：`fastrpc`、`qcom_camss`、`qcom_iris`、`gc08a8`、`gt9764`、`s5kjns`、`wl2868c_regulator`、`venus_core`、`venus_dec`、`venus_enc`；依赖均在包内可解析 | [required-modules.tsv](required-modules.tsv) `32ecb194…` |
| 10 | 交付物落盘与改件边界 | `sha256sum`、`git status --porcelain` | 交付 `image-check.log`、`negative.tsv`、`modules.txt`、`config-diff.tsv`、`unpacked-properties.tsv`、`dt-readback.tsv`、`config-embedded` 及日志齐；只写 `$E`（`kernel/build/reports/artifacts/daily-$RUN/B02/`，git 状态仅此新目录 `??`）与 `$W`（`device/out/daily-$RUN/B02/`，416M 临时件）；**未改** `accepted.tsv`（B02 开工前 16:17:38 CST 由父会话更新为 `3abbcec3…`，本卡只读未写）、B01 原件、其他卡、公共脚本、`boot-elden.img`（SHA 仍 `f8d71111…`）；无 staged 文件；项目仓 HEAD 仍 `6e2c1cc1557ea14f1fcebf202532fc2f27b30ef5` | 本目录全集见 [SHA256SUMS.txt](SHA256SUMS.txt) |

## 父复核（08:38 UTC）

- [原报告](../parent/B02-initial/result.md) 写 630 项依赖，未采信该计数。按包内顺序逐件与本地 staging 字节比较，再用 modinfo 读取实际 name、vermagic、depends，与审计表逐行一致。614 个模块声明依赖，逗号拆出 1,033 条边，目标去重 277，缺失 0、环 0；必需模块 10/10。[复核脚本](../parent/check-b02.py.txt) 在仓根用 python3 -B 运行，[输出](../parent/B02-replay.log) rc=0 SHA-256 `25be1fa40e6c3de26df6972e2949ac48f976cfe720f81d65447997dd01884772`。
- 负例制作调试中出现 libfdt/差分取证失败，未作判据。复核直接从 3 个最终改件回读：非 DTB 分段及头字段逐字一致，DTB 分别反编译与原件对照，各仅一处属性增删改，检查器 SHA 与 H00 相同；逐一复跑，vk215/vk214=0/9，三改件唯一错误文本分别与表中预期一致。

## 核对判据说明

- 三负例均只改 DTB 单属性并保持 kernel/ramdisk/cmdline/header 不变（另跑原样重打包对照 `neg/repro.img`，SHA 与原 IMG 相同）：a830id 改 `gpu@3d00000/compatible` 首串 `qcom,adreno-44050001`→`44050000`（Image 内无 0x44050000 u32 ⇔ 命中）；nozap 删 `zap-shader/firmware-name`；notouch 改 `touchscreen@0/status` `okay`→`disabled`。三件唯一 FAIL 与预期文本逐字相同（见 `negative.tsv` 的 `hit=1` 与 `all_fail_lines`）。
- vk214 对照行 `hit=9` 表示 9 条 FAIL 全部命中既有 9 类错配，非本卡放水；vk215 对照 `hit=0`、rc=0。
- `modules.txt` 仅改名/省略会立刻被 `diff - <(tar -tzf)` 抓到；本卡实测 rc=0。
- 检查器未改动一字（`check-elden-daily-image.py` 为仓内既有件，本卡未编辑）；未发现误判，故无需最小反例/脚本豁免。

## 变更文件（仅授权范围）

- 证据目录（新，项目仓未跟踪 `??`）：`kernel/build/reports/artifacts/daily-$RUN/B02/` 下 `result.md`、`image-check.log`、`image-check-vk214.log`、`negative.tsv`、`negative-artifacts.sha256`、`neg-*.dts.diff`、`modules.txt`、`config-diff.tsv`、`config-embedded`、`dt-readback.tsv`、`unpacked-properties.tsv`、`unpack-verify.log`、`module-audit.tsv`、`module-check-summary.txt`、`required-modules.tsv`、`abi-config.log`、`assets-odirect.{tsv,err}`、`identity-env.txt`、`SHA256SUMS.txt`。
- 临时大件（`device/out`，不纳管）：`device/out/daily-$RUN/B02/unpacked/{kernel,dtb,ramdisk}`、`neg/{a830id,nozap,notouch,repro}.{img,dtb,dts}`、`neg/*.dts.diff`。
- 未改：`accepted.tsv`、B01 全部原件、`kernel/build/versions/*`、公共脚本、`device/out/boot-elden.img`、其他卡目录、其他工作树。

## 恢复读回

- 本卡为只读反解 + 在 `$W` 临时副本改件，**未接触任何设备**（无 SSH/fastboot/ADB/部署/刷写/切槽/发信/推送/签名），无设备恢复项。
- 只读源件前后 SHA 不变：`B01/identity.tsv`=`565da0c6…`、`B01/.config`=`final.config`=`7e8b658e…`、`boot-elden-vk215.img`=`c0ed1c0d…`、`boot-elden-vk214.img`=`76168b18…`、`boot-elden.img`=`f8d71111…`。
- 构建槽未占用（本卡未构建）；未产生新提交/staged 文件；未释放/删除任何 B01 树或产物。

## 未解 / 未证实 / 未上机 / 未部署 / SKIP / 物理观察 / 下一步

- **未解**：无本卡新增未解项；B01 已记录的历史账（uts_dup4、未登记缺源条目、缺失镜像）与 BASE 既有 `sm8750-videocc` clocks / `qcom,eud.yaml` 诊断非本卡范围，未改。
- **未证实 / 未上机 / 未部署**：成品所有硬件行为（显示/触控/音频/无线/USB/相机/传感器/GPU/续航）仍**未上机、未部署、未真机启动**；boot_id 无；本卡静态门与负例只证镜像/DTB/配置/模块打包一致性与离线错配筛除，不代表硬件正常；QEMU、pstore v3 与 kdump 归 Q01，真机测试归 D 卡。
- **SKIP**：无（本卡必测项 10/10 未跳过）；**模拟输入**：无伪造真实输入，三负例为明确声明的临时副本变异对照；**物理观察**：无（主机域）。
- **下一步**：父会话复核本目录证据后，可依次登记 B02 并交 Q01（用 `B01/identity.tsv` 的 `IMAGE`/`NEG`/`SLIM` 与 B02 合格记录）。
