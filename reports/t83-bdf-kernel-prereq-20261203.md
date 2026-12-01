# T83 · BDF 件的内核前置：让 7.3.6 树真的去读 `board-2.bin`（草案，不上机）

日期：2026-12-03。工作面：只读树 `build/replay-20261129/pristine-7.3.6`（git a6726a2de），编译面在 `/tmp/bdfk-check` worktree。
补丁：`patches/upstream/ath12k-bdf-20261203/0001-wifi-ath12k-wifi7-PEACH-hw2.0-enable-board-2.bin-API2-BDF-lookup.patch`。
范围：kernel 前置 + board 名匹配方案 + 上机验证计划。**不投递、不 commit、不改日常线树。**

## 1. `board_api1_only` 的实际语义（代码行证据）

- 定义：`drivers/net/wireless/ath/ath12k/hw.h:166`（`struct …fw` 内 bitfield `bool board_api1_only:1`）。
- 唯一置 true 处：`wifi7/hw.c:822`（PEACH hw2.0 条目，`fw.dir = "PEACH/hw2.0"`）。其余条目全默认 false。
- 消费点（3 处）：
  - `core.c:539` `ath12k_core_fetch_bdf()`：true ⇒ `goto api1`，**跳过两次 API2（board-2.bin）尝试**，直接 `ath12k_core_fetch_board_data_api_1(ab, bd, ATH12K_DEFAULT_BOARD_FILE)`（= `board.bin`，`hw.h:95`）。`ATH12K_BOARD_API2_FILE "board-2.bin"`（`hw.h:94`）在该路径下**从未被 request**。
  - `core.c:582` `ath12k_core_fetch_regdb()`：同样 true ⇒ `goto api1`，regdb 也走 API1。
  - `core.c:595 / 635`：仅影响成功后的 dbg 打印文案。

### 翻掉后（false）的执行序列（`core.c:528–595`，逐行核过）

1. 生成精确名 `ath12k_core_create_board_name()`（`core.c:267`→`__…:223`）。本机为 PCI + `BDF_SEARCH_BUS_AND_BOARD`（`wifi7/pci.c:172`，WCN7850 1107 / Peach 110e 分支），名形：
   `bus=pci,vendor=17cb,device=110e,subsystem-vendor=17cb,subsystem-device=110e,qmi-chip-id=<N>,qmi-board-id=<id>`（无 DMI/ACPI ⇒ `bdf_ext` 空 ⇒ 无 `,variant=`，`core.c:227`）。
2. `ath12k_core_fetch_board_data_api_n()`（`core.c:430` 起）：request_firmware `PEACH/hw2.0/board-2.bin`；**文件不存在 ⇒ 直接返回 PTR_ERR，跳过 3、4**。
3. 失败后生成 fallback 名（`core.c:273`，`with_default=true`、无 variant、无 vendor/subsystem）：`bus=pci,qmi-chip-id=<N>,qmi-board-id=255`（`255 = ATH12K_BOARD_ID_DEFAULT`，board_id 0xff 时由驱动代填）再试一次 board-2.bin。
4. 仍失败 ⇒ `api1:` `board.bin`，**行为与今天完全一致**。

**结论：翻 flag 不会引入新的 probe 失败模式**；最坏情况与现状等价（回落 board.bin）。

### 「名字不匹配仍不中」的证据（工单第 ③ 项 Verify）

`ath12k_core_parse_bd_ie_board()`（`core.c:308` 起）：

- `core.c:347`：`if (board_ie_len != strlen(boardname)) goto next;` — **长度不等即跳过**；
- `core.c:350`：`memcmp(board_ie_data, boardname, strlen(boardname))` — **逐字精确比较**。

⇒ 容器条目名 `bus=pci,vendor=17cb,device=1107,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=?,qmi-board-id=44,variant=LE_Eiger`（已备容器实测，父代理取证）与本机派生串逐字段不同，即便翻掉 flag 也两轮 API2 全不中、静默回落 board.bin。**PITFALLS #811 结论在此树逐字复现。**

## 2. 三个候选改法逐条判定

| # | 候选 | 判定 | 依据 |
|---|------|------|------|
| ① | 驱动侧接受 `device=1107` / 无 variant 做 fallback | **不改驱动匹配逻辑；会被上游拒** | `parse_bd_ie_board` 的精确 strlen+memcmp 是刻意设计（同一 board-2.bin 承载多板数据，模糊匹配会错绑别板 BDF）。上游同病已有 maintainer 路线：Surface Pro 11 X1E80100 WCN7850（board_id 0xff、`board_info_valid 0`），Jeff Johnson 2026-09-19（lore `0c08df2f-21db-4cda-9d38-491b98d8f207@oss.qualcomm.com`）的处置 = **给 linux-firmware 提 bug 补缺的 board-2.bin 条目**，不是改驱动。 |
| ② | DT 属性 / `boardnames` 覆盖 | **不必改（没有这个入口）** | 本树 ath12k 全目录 grep 无 `boardnames`/任何 DT board 名读取；board 名完全由 PCI ID + QMI（chip_id/board_id/bdf_ext）派生（`core.c:223–264`）。DT 校准文件入口（`qcom,ath11k-caldata` 那类）是 ath10k/ath11k 的东西，ath12k 没有。 |
| ③ | 翻 `board_api1_only` + **固件侧容器改名** | **必须改（两者成对）** | ① 翻 flag 是必要前提（`core.c:539` 短路）；② 名字必须落在容器里：用 `ath12k-bdencoder` 把 `board-2.bin` 解成 JSON，把**选定条目的 name IE** 改成本机实际请求串（载荷字节不动），再编码回去。 |

**最小改动面 = 1 行内核 + 0 行固件字节负载**：删 `wifi7/hw.c:822` 的 `.board_api1_only = true,`（即补丁 0001），加上容器重打包（设备窗动作，见 §3）。上游姿态：这一行 flag 翻转本身对上游也站得住（PEACH 平台既然能从 QMI 拿 board_id 就该走 API2），但**须随实测数据一起投**，所以本轮只出草案不投递。

**「等基线搬 7.4」评估**：不成立为替代方案 —— flag 在 7.3.1/7.3.6/日常线树（`build/daily`、`build/g7b-vk185` 同位置同值）均在，且搬 7.4 不会自己长出匹配名字的容器条目；搬运代价（重放 7.3.6 上全部本机补丁 + 回归）远大于 1 行翻转。

## 3. 上机验证计划（设备窗动作，非本轮）

**第 0 步 · 取证驱动现场请求串（先于一切改名）**：内核态写，属设备窗。开 dynamic debug（若内核带 `CONFIG_DYNAMIC_DEBUG`）：
`echo -n 'module ath12k +p' > /sys/kernel/debug/dynamic_debug/control`（或 `ath12k_core_create_board_name` 所在文件 `file core.c +p`），
dmesg 里抓三条：`boot using board name '<精确串>'`、fallback 串、`ath12k_qmi_request_target_cap()` 的 `chip_id/board_id/board_info_valid`。**改名必须以这两个实串为准，不得用本文推算值。**

**第 1 步 · 容器重做（主机侧，不触驱动）**：
`ath12k-bdencoder -e board-2.bin -o board-2.json` → 在 JSON 里把**两条**不同条目的 name IE 分别改成第 0 步的精确串与 fallback 串（`qca-swiss-army-knife/tools/scripts/ath12k/ath12k-bdencoder`）→ `ath12k-bdencoder -c board-2.json -o board-2.bin`。原文件备份；BDF 数据字节不动。

**reboot 前检查**：
- 备用引导：确认 `backup/<SN>-<容量档>/` 里有可回退 boot.img 与其写入命令（**回退 = 重刷旧 boot.img，不需别的操作**；flag 翻转最坏回落 board.bin，理论不需回退，但按规矩备）。
- 记录 reboot 前 `dmesg | grep -i ath12k` 基线与 `board.bin` 命中证据（`using board API 1 data`）。

**reboot 后判定**：
- 阳性：dmesg 出现 `boot found match … for name '<串>'` + `using board api 2`（`core.c:595` 分支为 false 时的打印）。
- 阴性（flag 生效但名字仍不中）：`failed to fetch board data for <精确串> from PEACH/hw2.0/board-2.bin` 两连发 + 回落 `board.bin` —— 回到第 0 步核对串。
- 阴性对照（验 flag 确实翻转生效）：换一个**必不存在的名字**容器（如把 name IE 改成乱串）确认 dmesg 报的是 API2 尝试路径（两条 `failed to fetch board data for …` + `failed to fetch board.bin`，即 `core.c:575–580` 的 err 三连）而非只有 API1 一条 —— 证明走了新路径。

**风险**：换 BDF 后校准数据换板 ⇒ 射频参数可能劣化（链接质量/功率表）；保留原 board.bin 即可一键回退。

## 4. 本轮改动与验证

- 写入仅：`patches/upstream/ath12k-bdf-20261203/0001-…patch`、本报告。
- `git apply --check` 在 `/tmp/bdfk-check`（7.3.6 pristine 同源）通过；apply 后 `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- drivers/net/wireless/ath/ath12k/ W=1` **exit=0、0 warning**。
- 树内 `git status`（/tmp worktree）apply 后仅 `M drivers/net/wireless/ath/ath12k/wifi7/hw.c`。
- 未跑 QEMU：本改动只影响 ath12k 固件加载路径，QEMU `-M virt` 无 WCN7850，判不了面（显式「需上机」）。
