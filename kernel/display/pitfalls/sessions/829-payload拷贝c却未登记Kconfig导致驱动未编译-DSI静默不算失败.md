# #829 payload 拷了 `.c` 却没登记 Kconfig/Makefile ⇒ 驱动从未编译，而 DSI 会「静默不算失败」

> 2026-12-03 T101 事故。两轮上机 + 一次 `dyndbg component` 才定位。**它不会报编译错误，也不会报 probe 错误。**

## 现象

LTS 7.2.15 重放件（deb `linux-image-7.2-sm8750_7.2.15-1`）上机后：内核起、根挂上、1494 模块配对、`--failed`=0，
但 **`/sys/class/drm/` 只有 `version`，没有 `card0`**，`phosh` 进程 = 0，`dmesg | grep -c msm_dpu` = 0（基线 10）。

误导项（都已排除）：`DSI PLL(0) lock failed` / `orphan reparent failed` 在基线里**同样是 4+4 条**；
combo PHY 的 `probe returned -517` 之后**重试成功**；DP 控制器第 50 次重试后也返回 0。

## 根因链（每一环都有读数）

- **1)** `dyndbg="file drivers/base/component.c +p"` 起机：`msm_dpu ae01000.display-controller: master has incomplete components`
   反复出现，**`adding component (ops dsi_ops)` 一次都没有** ⇒ 缺的是 DSI 这个 component。
- **2)** `drivers/gpu/drm/msm/dsi/dsi.c:168 dsi_dev_probe()` 的既有语义：`dsi_init()` 返回 **-ENODEV** 时**故意 `return 0` 且不调 `component_add`**
   （注释「Don't fail the bind if the dsi port is not connected」）⇒ 面板找不到 = 整个显示栈静默不发生。
- **3)** 面板为什么找不到：DT panel 节点 `compatible = "csot,pp8807hb1-1", "novatek,nt36536"` 对应 `panel-novatek-nt36536.c`，
   **payload 把 `.c` 拷进树了，但同目录 `Kconfig`/`Makefile` 没有 `DRM_PANEL_NOVATEK_NT36536` 符号、`debian/config/arm64/config.elden` 也没开**
   ⇒ 这个驱动从未进编译图 ⇒ 面板 bridge 恒 `-ENODEV`。
- **4)** 补登记后又撞第二处 7.3 API 差：`MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`（BIT(13)，7.3 才有；7.2.15 的 `drm_mipi_dsi.h` 没有、msm DSI 也没实现）⇒ 面板 `mode_flags` 必须去掉该位才能编过。

## 判据 / 结案（可复跑）

- **机器判据**：`scripts/payload-kconfig-coverage.py --check <tree> --base <上游 tag> [--at <ref>]`
  —— 只查「相对 base 新增的 `.c`」，逐个要求同目录 `Makefile` 里有同名 `.o` 登记。
  真实负面对照：`--at cc189448e`（出事那版 deb）**rc=1 抓到 `panel-novatek-nt36536.c`**；修后 `HEAD` **rc=0**。
- 补登记提交 = LTS 树 `ea73ed5609cf` + `patches/replay-20261229-lts/0004-*.patch`。
- 显示判据（上机）三连：`/sys/class/drm/card0-DSI-1` 存在、`dmesg | grep -c "adding component (ops dsi_ops)"` ≥ 1、
  `dmesg | grep -c "msm_dpu .*: bound"` ≥ 1。

## 一般化（这才是一条判据而不是一个故事）

- **payload 新增文件必须同时补「编译登记」三处**：同目录 `Makefile` 的 `obj-$(CONFIG_…)`、`Kconfig` 的 `config` 块、打包配置片段（`config.elden`）。
  少任何一处都不会报错，只会让文件静默不编译。
- **不要用整树扫描做这条门**：上游有大量被 `#include` 的 `.c`（如 `drivers/gpu/drm/amd/display/dc/dml/**`）本来就不进 Makefile，
  整树扫会一片假红 ⇒ 判据必须锚在「相对上游 base 新增的文件」上。
- **`-ENODEV` 被当「不算失败」的驱动要单独记**：`dsi_dev_probe()` 这类「端口没接就 return 0」的写法会把**配置缺失伪装成硬件不存在**。
  遇到「设备起得来但某子系统整条不见」，先查该子系统是不是这种 fail-soft 形态。
- 硬件上机判据要**区分「probe 成功」与「component/master 绑定」**：本次全部子件 probe 都返回 0，绑定却一次没发生。
  `dyndbg="file drivers/base/component.c +p"` 是这类问题的首选取证开关（比翻源码快）。

## 追加（同日 14:2x）：补登记后画面出来，但 DSC 分片打包错 ⇒ 四条竖带

**症状**：`card0-DSI-1` connected、`msm_dpu …: bound` = 4、桌面会话齐、回归 7 PASS，但**人眼看到四条竖带（第 2、4 带乱码）**。

**根因**：我在补登记时把面板 `mode_flags` 里的 `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT` 当「7.3 才有的无关位」**删掉了**。
它不无关：7.2.15 的 `dsi_host.c` 把 `slice_per_pkt` **硬编码为 1**（源码注释「the current driver only supports slice_per_pkt = 1」），
而这块面板 `slice_count = 4` ⇒ 一行被拆成 4 个包 ⇒ 4 条带、其中两条内容错位。

**判据**：`grim` 截图**看不出**这个问题（合成器那侧是好的，坏在 DSI 打包）⇒ **显示类结论必须区分「出帧」与「面板像素正确」**：
- 机器可判：`card0-DSI-1` 存在/connected、`msm_dpu …: bound` ≥ 1、会话进程齐、回归 PASS —— 只证「DRM 链路通」；
- 人眼可判：无竖带/无错位 —— **打包层错误只能靠人看一次**（以后凡是动 DSI/DSC/bitrate 的补丁，验收清单都要带「人眼看一次」这一条）。

**修法**：backport 7.3 的 `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`（BIT(13) + `dsc_slice_per_pkt` 贯通 `bytes_per_pkt`/`pkt_per_line`/WC），
7.2.15 树 `68aea16116fd`、补丁 `patches/replay-20261229-lts/0005-*.patch`。

**另一条要记住的行为**：这一版**吃不下 `systemctl reboot`**（关机卡在 `user-runtime-dir@0.service` + droidloom 的 lxcfs/surfaceflinger 收尾，用户物理重启）⇒
对未验证内核件发 `reboot` 前先想清楚「起不来谁去按键」。
