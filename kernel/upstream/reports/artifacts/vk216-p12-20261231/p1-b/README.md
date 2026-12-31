# P1-B｜vk216 显示、触控和振动（2026-12-31 UTC）

**3 处修正、0 整件可撤。** 触控缺屏联动；振动换了实际播放模式；面板选口不等于广播主口。MDSS、时钟、lane 补条件。未上机。

对照[原分级](../../../vk216-downstream-review-20261231.md)、[对齐报告](../../../vk216-align-20261231.md)、[试贴](../../vk216-align-20261231/matrix.tsv)和[对象及 schema 记录](../../vk216-align-20261231/picks.txt)。D 69c52fc03802、W 9766fd32f903 的触控、振动、面板、DSI manager 四文件逐字相同；板接线按 W 的 sm8750-lenovo-elden.dts。投稿行号为 T f69035c81d74 加各自完整系列。

## #4 [触控 v5](https://patchwork.kernel.org/series/1229165/)：先换 core → 先补面板生命周期

- DTS:2783–2803 的 nt36536-ts、10 MHz、IRQ162 下降沿、firmware-name 和尺寸能接上 novatek-nvt-ts-spi.c:79–106 与 core:765–905,931–935。须换 Kconfig 的 NVT36XXX_SPI 为 NVT_TS_SPI（选 CORE/FW_LOADER），不能并绑。core:274–319,579–666 有分区解析、trim 15 ?? ?? 23 65 03、下载、等复位；未验证实际固件。触控节点无 vcc/iovcc 或 reset；core:783–805 取两路 regulator、可选 reset，不能据此认定物理供电。也未重设本地 SPI:836–846 的 CS setup/hold 300 ns。
- schema 接受 panel 因 novatek,nvt-ts.yaml:13 引 touchscreen.yaml:13；不代表执行。W novatek-nvt36xxx-spi.c:723–785,873–881 跟随 panel0，prepare 后异步上传，unprepare 取消工作、关 IRQ、释放槽、清 loaded、切 sleep；drm_panel.c:591–605,1063–1071 证实入口。v5 core:669–737,863–864 仅 open/close、系统 PM；保持打开、仅灭亮屏不会重新上传。resume 还忽略 start 失败，可能返回 0 而 IRQ 仍关。两者均无此节点触摸唤醒系统的证据。撤前分验早开、持开灭亮、系统恢复、下载失败重试及十指释放。
- 两者均全双工 110 字节，去头两字节后 payload 108，前 64 字节和的补码在偏移 64，10×6 字节、BE16、状态 1/2、宽零转一。W:635–690 过滤越界且报 pressure=1；v5 core:104–157 不作该过滤且无压力轴。

## #5 [振动 v5](https://patchwork.kernel.org/series/1235111/)：保留 RAM 差异 → 分开验注册与播放

DTS:2111–36 左右 I²C6 5a/5b，IRQ 99/95、复位 127/119。v5 aw86927.c:795–818,869–938,989–994 **只匹配 fallback aw86927**，再读 9370 分型；两客户端独立，不保证同步。W:850–862,1135–45 两边均须外置 SRAM 校验（index 4），删属性反而 -EINVAL；但 :509–524 非零 FF 走 aw8693x_cont_play，不用该索引。v5:388–428,473–483,711–720 则内置 RAM 正弦、序号 1。不能只补属性；撤前验两边 ID、单侧/并发强度、停止、关闭和休眠恢复，明确是否接受替换连续模式及取消读回。

## #1–3、#14 接线与撤件条件

- [面板 v3](https://patchwork.kernel.org/series/1229168/) :66–69,175–180,307–386,445–512 双口三 lane、首选 120 而非 W 165，已有 40/24 和失败清理。**修正“必须配套改选口”**：DTS:2457–2544 双 sync、主 0，sm8750.dtsi:3919,4028 命中 W dsi_manager.c:43–78,617–653,685。即使面板走 1，普通写仍按 DT 主 0，dsi_host.c:2597–2637 先触发 1 再 0；读随原口，ACK 写拒绝，发起口仍须上电 (:1902)。反向把 W 面板单放回旧同步 manager 有 DSI0 写被跳过风险（W 保留分支 :577–590）。先固定 W manager 单换面板验读写、失败回滚和各档；[SM8250 系列](https://patchwork.kernel.org/series/1255144/) 第 3/4 枚与 W 单口读、延后视频重叠，非整套替代。
- [MDSS v9](https://patchwork.kernel.org/series/1254033/) 维持单验。仅改 DT 旧 getter 只拿首项；仅换数组仍只有一个。配齐后 dispcc-sm8750.c:1869–70 为 0x8000/0xa000，reset/core.c:316–348 依次操作，非同时。msm_mdss.c:324–345,388,445–477 仍忽略 assert/deassert 返回值，初始化调用而非每次恢复。撤前核实两路实际结果及首亮；不覆盖 #14 关联的 SID/绑定差异，背光、P0 DSC 按分工不重查。
- [lane v3](https://patchwork.kernel.org/series/1235197/) 确实可达：3nm 经 dsi_phy.c:580–581 → dsi_phy_7nm.c:1562–67，两端 012 得 21/04（十六进制），不替换 DTS:2514,2550 的 14 字节时序。[MDP](https://patchwork.kernel.org/series/1232851/) 仅改初始化停车，clk-rcg2.c:1538,1564,1585–88 后续 disable 未变。分别验双半屏、交接频率与欠载后才考虑撤对应差异。

## 复现

本目录运行 `python3 check.py.txt`（[脚本](check.py.txt)，可传原 diff 目录，文件名为数字 ID）。公开 API 1.2 原 diff 对[清单](../../vk216-align-20261231/manifest.tsv) SHA-256 25/25，实际用同批下载副本参数运行，前三系列 17 枚临时重放。包模型 W/v5：边界 (19040,30400,1) 相同，X=19041 跳过/送入 input，坏校验均拒；非内核执行。未重编、未追新 revision/评论或核实维护树合入。
