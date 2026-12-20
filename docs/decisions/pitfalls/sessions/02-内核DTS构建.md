## 二、内核 / DTS / 构建

9. **`make olddefconfig` 会删掉 `CONFIG_ARCH_QCOM` 整行（7.2 血统）** ⇒ 机制、判据、守卫与 2026-11-10 后的「已不复现」范围，**一律以 #162 为准**（含 7.3 树的收窄，见 #605）。

9b. **★ 编内核忘了 `export ARCH=arm64` 会毁掉 `.config`**（2026-09-30 实际踩到）：
  裸跑 `make Image.gz dtbs` 时 Kbuild 按**宿主机**（x86_64）解析，把 arm64 的 `.config` 当垃圾、
  弹一堆 `(NEW)` 提示并**覆盖写回**，然后报 `没有规则可制作目标 Image.gz`。
  **永远用 `./build.sh` 或 `scripts/build-kernel.sh`（内置 `ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-`）**，
  不要手敲 `make`。
  **恢复方法（已实测）**：设备上 `zcat /proc/config.gz > /tmp/device.config` 拉回**正在运行内核的精确配置**，
  覆盖 `linux/.config` 后按正确 ARCH 重编。
  （另有本地备份 `.config.bak-vk13-nosuspend` / `.config.old`，但 `device.config` 最权威。）

10. **ABL 会拿 stock dtbo overlay 我们的内嵌 DTB** → 卡 logo。解决：向两个槽写**假 dtbo**（4KB 全零）。
    假 dtbo 生效的迹象：ABL 日志 `Dtbo hdr magic mismatch`。

11. **`reserved-memory` 节点名 `splash-region`（连字符）→ ABL 找不到 `splash_region` 就关显示**；必须下划线。

12. **`&mdss_dp0` 必须 disabled**：DP 是无 ADSP 就永远 defer 的 DRM component，
    会卡住 `msm_drm_bind` → 没有 card0 → 黑屏。

13. **`CONFIG_PHY_NXP_PTN3222=y`（eUSB2 repeater 要内置，不能是 `=m`）**，否则 M31 PHY 起不来、无 USB。

14. **`CONFIG_BACKLIGHT_AW99706=y`**，否则 panel `Failed to get backlight`。

15. **不要打作者的 Mesa chip-id 补丁**（`...44050000`→`...44050001`）：本机内核报 `0xE844050000`（patchid **00**），
    正好匹配 Mesa **原版** wildcard；打补丁反而 unsupported。

16. **★显示间歇性坏：根因 = 面板 init 失败（DSI DCS 首写超时）→ DPU vblank 超时刷屏（2026-10-08 定位，vk63）**。
    - 现象（同前）：偶见 `drm_crtc_wait_one_vblank` call trace 刷屏，只有背光无文字/无桌面；冷启/重来可恢复。
    - **根因（2026-10-08 可见）**：`panel-novatek-nt36536 ae94000.dsi.0: sending dcs data ff 20 failed: -110` → `Failed to initialize panel: -110`（DSI DCS 首写超时）→ 面板从未使能 → DPU 所有提交 `reset failure: -22` + `vblank timeout`（几百次刷屏）——call trace 全是受害者不是根因。失败 boot 上 greetd/phosh 会话可能不起（`phosh=0`）。
    - 实测：vk63 基线 8 boot 中 5 失败（~62%）；同一镜像 `fastboot boot` 与正常 reboot 都触发 ⇒ **与烧录路径/dtbo_b（全零+AVB footer）无关**，属间歇性 DSI/panel init 竞态；失败时面板三供电（`vreg_1v8_vddio/6v1_vsp/5v8_vsn`）均 enabled、DSI 连接器 `connected/enabled/dpms=On`。
    - 待查：失败时 `dsi host`/PHY 上下文；旧基线（vk62）是否同样存在（历史 #16 即「偶见」，应非 vk63 引入）；是否与快速连续 reboot（面板无冷却）相关——下次可试完全断电冷启对比。详见 `../../TASKS/README.md` §5 Q28、`logs/kmsg-vk63-nodesktop-2026-10-08.log`。
    ⚠ **收窄/推翻（#164、#165）**：根因细化为 bonded 双 DSI 首条 DCS 的**命令 DMA 引擎 hang**（L1）；vblank/CTL reset 风暴是其**下游**（L2），非独立 bug（#164）。冷起另有 **NOCARD**（无 card0、DSI PLL 未锁）模式，「无风暴签名」≠「显示好」，GOOD/BAD 判据须三态（NOCARD/STORM/GOOD，#165）。且真实变量是**冷/暖复位**而非时间（#163）。

---

## 索引回填（编号 260）：605 olddefconfig 删 ARCH_QCOM 旧坑已不复现，验证方式要换

**#260** 7.3 树上对 `build/daily` 实跑 `scripts/config --enable NF_TABLES…` + `make olddefconfig`，`CONFIG_ARCH_QCOM=y` 仍在（旧条目警告只对 7.2 血统成立）。另：`make O=/tmp/x olddefconfig` 在脏树里直接失败（`The source tree is not clean`），别用 out-of-tree 目录做配置验证——改前 `cp .config` 备份，验完回滚。原文：archive/20261219-reports-old/droidloom-feasibility-20261110.md

## 索引回填（编号 262）：607 内核 LOCALVERSION 一改，设备上整棵模块树就「消失」

**#262** 症状伪装成「GPU/显示坏了」：模块目录按 `uname -r` 精确匹配，LOCALVERSION 变了 ⇒ `/lib/modules/<新UTS>` 为空 ⇒ DRM 组件集不齐。判据：`ls /lib/modules/$(uname -r)` 非空 + `dmesg | grep -E 'probe deferring'`。原文：archive/20261219-reports-old/droidloom-feasibility-20261110.md

## #777 本机 `install` 是 uutils coreutils ⇒ `make dtbs_install -jN` 与 `builddeb` 会假失败

**结论**：Ubuntu 25.x 本机 `/usr/bin/install` 是 **rust-coreutils（uutils）0.10.0**，其 `install -D` 的前导目录创建**不容忍并发 EEXIST**；`scripts/Makefile.dtbinst` 的 `cmd_dtb_install = install -D -m 0644 $< $@` 在 `-j10` 下多个 recipe 同时 mkdir 同一目录 ⇒ 输家 abort、`make` 整体失败；`scripts/package/builddeb`（`set -eu`）第一步就是 `dtbs_install` ⇒ **出过 388 KB / 23 KB 的废 deb**，看着像打包脚本坏了。

**判据（先确认用的是哪家）**：`install --version | head -1` → `install (uutils coreutils)` = uutils；`dpkg -S $(command -v install)` → `rust-coreutils` = uutils；GNU 侧 `src/install.c` 走 `make_ancestor()`/gnulib `make_dir_parents()`，**容忍并发 EEXIST**（真 GNU 9.5/9.7 实测 `-j16`×60 轮 0 失败；uutils 同命令 9/10 轮失败）。

**规避**（三选一）：① 打包段 `DEB_BUILD_OPTIONS=parallel=1`；② recipe 前置 `mkdir -p $(dir $@) && install -D …`（幂等，本地补丁候选 `patches/upstream/kbuild-dtbinst-20261129/`，**决定不投上游**：根因在 userland 且 uutils 上游 #14862 已修）；③ 换回 GNU `install`。

**别踩的推导**：`/usr/bin/coreutils` 也是 **uutils 多调用二进制**（`coreutils 0.10.0 (multi-call binary)`），拿它当「GNU 对照」会得出「GNU 也坏」的错结论（本项目 2026-11-29 亲历并纠正）。

**指针**：`archive/20261219-reports-old/kbuild-dtbinst-race-20261129.md`（含 §父代理纠正与再纠正）、`probes/kbuild-dtbinst-race/repro.sh`（`--selftest`/`--kernel-tree`，带 `-j1` 阴性对照）。

## #778 本机裸读 GPU aperture / qfprom nvmem 会直接把设备打 panic 重启

**结论**：7.3.1 vk189 上 **`busybox devmem 0x3d0_0210..`（GPU aperture，GX 掉电）与 `od` 裸读 `/sys/bus/nvmem/devices/qfprom0/nvmem` 均触发 external abort → panic 重启**（2026-11-29 一次取证里连打 3 次；`panic=15` 自动恢复，无数据损坏）。第一次 `devmem 0x3d00210` 返回 `0x00000000`（掉电读 0，无效）已是不该继续的信号。

**判据/替代**：① GPU chip id **不要指望硬件寄存器**——本内核 `drivers/gpu/drm/msm/adreno/adreno_device.c:142 find_chipid()` 只从 DT compatible `qcom,adreno-%08x` 解析，在机上读到的值 = DT 回声；要硬件真值只能走厂商工具/合法 nvmem consumer。② speedbin fuse 也走内核 nvmem consumer（DT `qcom,gpu-speed-bin` 之类），不裸读 qfprom 节点。③ 读任何 MMIO 前先确认该电源域已上电（GX/GMU），否则 dead read。

**指针**：`archive/20261219-reports-old/gpu-truth-20261129.md` §0（三次重启的逐条命令与恢复证据）。

## #779 模块目录按 UTS 目录名整目录拷贝/改名 ⇒ vermagic 全盘不匹配，伪装成「GPU/显示回归」

**结论**：`.ko` 的 vermagic 里嵌着**编译时**的 `UTS_RELEASE`（含 git describe 后缀）。换了 commit / 改了
`LOCALVERSION` 之后只跑 `make Image.gz` **不会重编模块**，树里 1505 个 `.ko` 仍是旧 UTS 串；若再把这棵旧模块树
按新 UTS 目录名拷到设备（`cp -r` / `tar` 改名），内核会逐条拒载：一次启动 **95 条**
`<mod>: version magic '…-g<旧>' should be '…-g<新>'`。症状伪装成硬件/驱动回归——provider 模块
（`icc_bwmon`/`camcc_sm8750`/时钟域）全拒载 ⇒ `3d37000.gmu` 起不来 ⇒ `gcc/gxclkctl/gpucc: sync_state()
pending due to 3d37000.gmu` ⇒ msm 组件主驱动等不齐、无 `card0`。2026-11-29 GPU chip id 对齐件就是这样被判成
「4/4 崩」（`archive/20261219-reports-old/gpu-chipid-recheck-20261129.md`）。

**判据**：① `modinfo -F vermagic <任一 .ko>` == `uname -r`；② `journalctl -b -o cat | grep -c 'version magic'` == 0；
③ 模块目录 mtime 比内核构建时间新、且与另一 UTS 目录**字节相同** = 拷贝痕迹。

**修法**：`touch include/generated/utsrelease.h && make -jN modules`（只重链 `.mod.o`/`.ko`，本机 1505 个 <45 s）
后 `modules_install` 到独立暂存目录，再整目录下发；**不要**用另一个 UTS 的目录改名顶替。

**别踩的推导**：`journalctl | grep -iE 'msm|adreno|gmu'` 只看到 GPU 关键字就下结论——真正的判据行是
`version magic`（不在 GPU 关键字里）。同理 `disp_cc_mdss_pclk* orphan reparent -110` /
`msm_dsi … device link (0x180)` 在**成功件里也出现**，是良性噪声。

**指针**：`archive/20261219-reports-old/gpu-chipid-recheck-20261129.md`（含 2/2 复测 + 阴性对照）、PITFALLS #262（LOCALVERSION 改动
同理）、`reports/artifacts/gpu-chipid-recheck-20261129/`（4 次引导的原始判据输出）。

## #780 slim busybox initramfs 启动件缺 ADSP/CDSP/传感器/声卡 —— 而桌面照常绿

**结论**：`scripts/build-boot.sh` 的 `RAMDISK_KIND=busybox`（`out/initramfs-slim.cpio.gz`，1.1 MB）只够
「起机 + 桌面」，**remoteproc 上升时 `/lib/firmware` 还不可见**（rootfs 是全量 ramdisk 才在初始根里）⇒
`Direct firmware load for qcom/sm8750/cdsp.mdt failed with error -2` ⇒ ADSP/CDSP 都不起来 ⇒
`/dev/fastrpc-adsp` 不存在 ⇒ `elden-sensorspd`/`iio-sensor-proxy` inactive、`/dev/apr` 无、`/proc/asound/cards`
空。**同时** phoc/桌面/cell 全正常、`systemctl --failed` = 0 ⇒ 拿「桌面绿」当全部验收会放过半残件
（2026-11-29 vk198 首刷就是这么错过的）。

**判据**（全量 ramdisk 与 slim 件的分水岭，逐条现查）：
`ls /sys/class/remoteproc/ | wc -l` 与 `mount` 后 ADSP/CDSP 是否 running、`ls /dev/fastrpc* | wc -l`、
`grep -c . /proc/asound/cards`、`busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy
net.hadess.SensorProxy HasAccelerometer`、`ls /sys/class/video4linux | wc -l`。

**修法**：持久/日常件一律显式给全量 ramdisk：`RAMDISK=out/ramdisk-vk181-working.cpio.gz
VERSION=<vk> bash scripts/build-boot.sh`（本机 vk197/vk198 同件，镜像 85 MB 级；slim 件 22 MB）。
`slim` 只用于「只想看内核能不能起」的零写盘试探，**别刷 boot_b**。

**别踩的推导**：`/lib/firmware/qcom/sm8750/` 里 `adsp.mdt`/`cdsp.mdt` 明明在盘 ⇒ 不是固件缺失，是**时序**；
`fastboot boot` 的 RAM 件与持久件用同一份 ramdisk 时判据才可平移。

**指针**：`archive/20261219-reports-old/vk198-736-persist-20261129.md` §2、`versions/vk-registry.tsv` vk198 行。

## #809 dt binding 里写 `type: string` 不是合法写法：dt 标量类型必须走 `$ref: /schemas/types.yaml#/definitions/*`

**结论**：`Documentation/devicetree/bindings/**/*.yaml` 的 `properties` 里，裸 `type:` 只允许 dt meta-schema
认的那两种——`boolean` 与 `object`（`object` = 有子节点的 node schema）。**字符串属性写 `type: string` 直接被
`dt-doc-validate` 拒**：

```
properties:usb-psy-name:type: 'string' is not one of ['boolean', 'object']
	from schema $id: http://devicetree.org/meta-schemas/core.yaml
```

2026-12-01 的 0004 草案（`dt-bindings: usb: snps,dwc3: document usb-psy-name`）首版就是这么被拒的。
**正解** = `$ref: /schemas/types.yaml#/definitions/string` + `description`（`uint32`/`phandle`/`string-array`
等同理，全在 `types.yaml#/definitions/` 里；`type: object` 只在「这个属性是个节点」时用）。

**判据（单文件即可，不用整树 `dt_binding_check`）**：`dt-doc-validate <file>.yaml` — 本轮入账时用 6 行最小 yaml
复现：`type: string` → 报上面那句原文（rc=1）；换成 `$ref: …/definitions/string` → 该错误消失（只剩
`$id: Cannot determine base path…` 噪声，那是把 schema 扔 `/tmp` 导致，与类型无关）。
本机版本 `dtschema 2026.9` + `jsonschema 4.19.2`。

**别踩的推导**：① 「`type: string` 看着像标准 JSON-Schema 写法」——dt schema 不是 JSON-Schema 直用，标量语义
在 `types.yaml` 里另立；② 别拿 `make dt_binding_check` 的 rc 当判据（该项 rc 常为 0，见 #134/#135），要看
`SCHEMA` 行下面的逐条 `: ` 报错。

**指针**：`archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §2（成品 +5 行）、§4②（首版被拒的原始输出）；
草案 `patches/upstream/board-dts-conformance-20261201/0004-*`。

## #810 dtschema 下节点带 `ports` 图对象时，`allOf: $ref <common>.yaml#` 分支的注解会整批丢失 ⇒ 必须做「去 ports 对照」才能把「属性缺声明」和「工具链 artifact」分开

**结论**：板 DTS 的 `usb@a600000` 带 `ports` 图对象（`port@0/1/2` + endpoint）时，把 binding 校验跑到 **pristine
上游 schema** 上，`qcom,snps-dwc3.yaml` 的 `allOf: $ref snps,dwc3-common.yaml#` 这一分支的**属性注解全部丢失**
（实测 dtschema 2026.9 + jsonschema 4.19.2）⇒ 本来合法的 `dr_mode` / `phys` / `snps,*`（19 个属性）被整批打成
`unevaluatedProperties`，在台账里排成 D19 那一整块。**同一个 DTS 把 `ports` 删掉再跑 = clean**。

**判据（★本条的硬性动作）**：任何 `unevaluated` / `additionalProperties` 报错，**先做「去 ports 对照」**——同一节点
删 `ports`、【其他一字不改】、同一 schema、同一工具链版本再跑一次：
- 诊断消失 ⇒ 是**注解丢失 artifact**（工具链/图对象组合），**改 binding 永远修不掉**，别立项；
- 诊断仍在 ⇒ 才是真的「属性缺声明」，可以出草案。
旁证（同轮）：同一 pristine schema 下 `sdm845-mtp.dtb` = **0 条**诊断 ⇒ `qcom,snps-dwc3` 的校验路径本身没坏，
不是 binding 结构性失效。

**别踩的推导 / 范围边界**：① 别把它泛化成「带 `ports` 就丢注解」——本轮入账复核用一个合成最小复现
（两个本地 schema：`allOf: $ref` 基 schema + `graph.yaml#/properties/ports`）**没复现**；本机 `daily`（已带本地
dwc3 binding 补丁）的 `processed-schema.json` 对板 DTB 亦为 0 条 ⇒ 触发面是**pristine 上游 schema 链**（`if/then`
+ 嵌套 `$ref` + graph `ports` 的组合），不能当通用结论移植。② 因此 D19 的正确处置是「等 ports 重构系列
（`patches/upstream/dwc3-v17-20261130/`）合入后复测」，**不是**补 binding。

**指针**：`archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §1（D19 行）、§4③⑤；台账
`versions/dt-conformance-ledger.tsv` 的 D19 行。
