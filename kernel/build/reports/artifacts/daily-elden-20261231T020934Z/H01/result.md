# H01 1/1

elden-20261231T020934Z · 仓库 55ffcb044b · vk217 [内核及制品](../B01/identity.tsv) · 主机复核，无设备 boot_id。

30 路径；3 个原件 + [共享 CTL](../../../../../display/patches/20261231-sm8750-dsi-shared-ctl.patch)，不改 DSC 或超时。dpu_encoder.o 与 dsi_host.o 均有 CC 记录；与 vk216 的差异为 1 文件 +14/-1，patch-id 22a2962c89df 相同。[桩](fixture.txt) 192/192，两种共享顺序少一次触发，190 路不变。真机两 DSC、VSYNC 与触发次数另测。

[归属与原适配](../../daily-elden-20261230T044140Z/H01/result.md) · [新树编译和配置复核](../recheck.txt) · [成品](../B02/audit.txt)。
