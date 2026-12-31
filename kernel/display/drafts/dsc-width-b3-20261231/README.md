# B3-I · DSC 视频行宽与编码延迟分拆

**1 枚行宽草稿，0 枚延迟补丁；10 组定例，9,696 组合中 2,186 组改变。**
NT36536 的基线、日用和草稿都是 **254 pclk/口**，不是差一拍的复现。
能证明的是一组 RGB 输入的 DPU 与 DSI **视频有效区寄存器计算**一致；
面板现象、时钟精度及硬件收益未证实，未上机。不要把这个差异当作 165 Hz 的根因。

- [独立草稿及英文说明](0001-dpu-dsi-video-chunk-padding.patch)：只改 DPU 视频编码器一处，+13/−15。未署名，不供直接发送。
- [取整对照](rounding.py)：在本目录运行 `python3 -B rounding.py`；纯 Python 整数模型及有理数校验，不执行 C 代码。
- 依据：[拆分要求](../../../upstream/reports/vk216-downstream-review-20261231.md)、[H01 决策](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H01/decisions.tsv)。

## 基线与查重范围

目标 `f69035c81d74357401522b7e4275fa6d7f482a85`。逐段核对
`8e6c3adc3a61..69c52fc03802` 日用差异；旧起点到目标的 DPU 视频编码器、虚拟编码器、
INTF、DSI host/manager、MSM DSC helper 及 DRM DSC helper 无差异。目标 host 已对双路
**先折半再取整**，且已按 chunk 编程视频有效区；不再提交这两项。目标 DPU 的
`drm_mode_to_intf_timing_params()` 仍用名义 bpp。离线检索本仓显示补丁、草稿、
报告、上游评审与发信记录中的 helper 名、行宽与 pclk 关键词，见日用和 replay 合包，
未见独立同题稿。未查远端新分支、邮件列表或 Patchwork，不据此断言无人投稿。

## 为什么只改这一处

以下位置均指目标版本，行号为改动前。

1. **先分清哪一行。** `dpu_encoder_phys_vid.c:284–299` 在 split 时已将模式横参减半，
   双路 RGB 每口宽 W 为整屏的一半。`dsi_manager.c:387–404` 给两 host 同一整屏模式；
   `dsi_host.c:942–960,1014–1049` 中 pic_width 仍为整屏，但 slice_per_intf 直接取
   slice_count，按包聚合不改变行字节。`msm_dsc_get_bytes_per_line()` 只是 N × C
   （slice_count × slice_chunk_size），自身不识别双路。`dpu_encoder.c:644–653`
   从第一个 tile 取配置；只论两口相同配置的对称双路，不再除二，也不按 DSC 引擎数分摊。
   目标 NT36536 两口共享配置，1904 = 2 × (2 × 476)；NT36532 为 3000 = 2 × (2 × 750)；
   单口 VTDR6130 视频配置为 1080 = 2 × 540。检查模式只要求全宽整除 slice_width
   （`dsi_host.c:2611–2629`），并不保证每口 N 正确，故草稿要求 N × slice_width = W。
2. **何时有字节数。** 正常 modeset 中 `msm_atomic.c:250` 经 `drm_atomic_helper.c:1765–1776`
   先 bridge pre-enable，再 encoder enable。DSI 上电走 `dsi_timing_setup()` →
   `dsi_populate_dsc_params()` → `drm_dsc_compute_rc_parameters()`，随后 DPU enable 使用
   这份配置。RGB 每片 C = ceil(slice_width × Q4_bpp / 128)，见 `drm_dsc_helper.c:1325–1340`。
   不能先把全行位数合并再取整。若无行字节，草稿沿用原计算，避免把 active 改为 0；
   并不修复 host 启动失败、陈旧非零配置或错误的 data window。
3. **分母必须相同。** 原 DPU 为 ceil(W × 整数 bpp / (3 × bpc))，已向上取整，并非向下取整。
   DSI 为 ceil(8NC / P)，`dsi_host.c:1053–1082` 的 P 在 widebus 视频为 3 × bpc，
   窄总线为 24，widebus 命令为 48。只在 DSI 压缩视频且 widebus 或 8 bpc 时换分子；
   这时 P 恰为 3 × bpc，且两边同取 8NC。N 为 u8、C 为 u16，8NC 上界 133,691,400，
   适合 u32。width 与 xres 同步。DP 的 porch/半宽逻辑、非压缩、命令编码器均不改。
   `dpu_hw_intf.c:175–199,260–271` 的数据有效宽另按 ceil(NC / 6 或 3) 计算，
   不等于视频有效宽；窄总线压缩还不使能独立 DATA_HCTL。未推导原生 420/422 支持。

## 可复核的反例与剩余问题

| 输入（每口） | 基线 → 草稿 / DSI，单位 pclk | 含义 |
|---|---|---|
| 2 × 462，10 bpp，8 bpc | 385 → 386 / 386 | 每片 577.5 B → 578 B，合计 1156 B，而非 1155 B；整数 bpp 也会差一拍 |
| 双口各 2 × 462，10 bpp，10 bpc，宽 | 308 → 309 / 309 | 单口独立取整；另例每口 950 B 时两口共 508，整屏一次取整仅 507 |
| NT36536，952 B，10 bpc，宽 | 254 → 254 / 254 | 8 bpp 无 padding；48 位数据窗口只有 159，不能代替 254 |
| 同几何，改为窄总线 | 254 → 254 / 318 | 日用无条件用 30 也不匹配；host 对窄 RGB101010 已有警告，另查，不在本稿扩大行为 |
| 错把双口总数 4 填成每口 N | 254 → 254 / 508 | 日用也会算 508；草稿不放大 DPU 宽，不能修正错误的描述或 host |
| 2 × 540，8.5 bpp，8 bpc | 360 → 383 / 拒绝 | 假设已有 chunk 的算术；整数 helper 会警告并截断，host 在填参前拒绝分数 bpp，非可用模式 |

矩阵枚举 1/2 口、每口 1/2/4 片、片宽 456–556、8/10/12/15 bpp、宽总线 8/10/12 bpc 或窄 8 bpc。
对照按片精确分数取整，核对基线 ≤ 草稿 = host = 参考值。组合不代表面板、拓扑或 RC 实际可用。

**时钟仍未解。** `dsi_adjust_pclk_for_compression()` 仍用原每口名义宽再乘口数，
上例仍按 385 而不是 386 计入 htotal。链路时钟在填 chunk 之前就要计算，不能照搬已填好的字段；
该路径还服务命令模式。独立投稿前需复核目标速率和舍入误差、找到带填充的真实模式，
对照单/双口 INTF、DSI_ACTIVE_H/TOTAL、实际 pclk、刷新率及欠载，补无填充回归。

**延迟不入稿。** `dpu_encoder.c:1965–1986,2040–2055` 按每个编码器输入宽与发送延迟计算初始行，
与每口有效宽不同。日用仅对 SM8750 DSI 10 bpc、非 native 420/422 引入 28 周期项、
48 位 mux、64 位输出及 split/multiplex 分支。没有 RTL 依据和隔离测量，不能把它推广给
其他位深、DP 或旧 DPU；不带入从口时序开关、同步、RC 表、ICH 或全局清理。

## 本次检查

- 从目标 git archive 到临时目录，在独立临时 Git 索引放入原文件。单枚 `git apply --check`、
  实际 `git apply`、与预期文件 `cmp`、`git diff --check` 均退出 0。
  初次 `--no-index --check` 有差异返回 1 且无诊断，以上述临时索引复核为准。
- 目标 scripts/checkpatch.pl 配套三份数据，`--no-tree --strict --no-signoff`：35 行，
  0 errors / 0 warnings / 0 checks；[正文风格门](../../../upstream/scripts/msg-style-check.py) GREEN。
  未过签字门，未编译、未做 QEMU 或真机测试，未部署。
