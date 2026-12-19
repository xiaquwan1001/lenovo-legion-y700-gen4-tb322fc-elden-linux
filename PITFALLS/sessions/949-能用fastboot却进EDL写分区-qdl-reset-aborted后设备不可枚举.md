# #949 能用 fastboot 写分区却绕 EDL：`fastboot getvar partition-size:denial` 已通仍走 `qdl write`，`qdl reset` aborted 后设备不可枚举

- **场景**：2026-12-19 写 `denial` 根镜像前，设备已在 fastboot，`fastboot getvar partition-size:denial` 返回 **`0x60873FB000`**（证明 fastboot 认识 `denial` 分区且几何正确）。我没试 `fastboot flash denial`，直接 `fastboot oem edl` + `~/edl/qdl/build/qdl -s ufs write 0/22651904 <img>` + `sha256 0/22651904+1572864`。
- **读数**：`qdl write` 成功（6.0 GiB / 38.5 MiB/s），设备端 sha 读回 `abf96ec4…` 与主机一致；紧接着 `qdl -s ufs loader reset` 输出 **`Command aborted`**。宿主机内核日志：17:50:23 USB gadget（`1d6b:0104 TB322FC mainline` + cdc_ncm）枚举 **30 s** 后在 17:50:53 断开，17:51:58 再枚举 **1 s** 后断开；此后 `lsusb` 无 18d1/05c6/1d6b:0104、fastboot 空、SSH 超时。
- **违反的硬规则**：`AGENTS.md`「设备写入口优先：能用 fastboot 完成的不进 EDL」；`archive/20261219-denial-line/denial-layout-20261218.md` §4 的 `qdl write 0/22651904` 只是当时脚本路径，不是「已证 fastboot 不可用」的判据。
- **修法/防复发**：写分区前先验证并优先 `fastboot flash <part>`（至少试一次并记录失败原因，不能凭记忆直接 EDL）；`qdl reset` 的返回不是设备已在 Linux 的判据——必须验证 `fastboot devices`/`ssh`/`lsusb` 三态之一；本轮已把「写盘入口尝试顺序 fastboot→EDL」记入事故报告与 r140 纠正单。
