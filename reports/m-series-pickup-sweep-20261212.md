# M 线取件复核清扫（2026-12-12 06:2x–07:0x CST / 2026-12-11T22:1x–23:1xZ）

> 目的：12-12 → 12-19 每天排了一封 ping（`out/mail-20261209/CALENDAR.tsv`）。**发 ping 前先核「是不是已经被取件」**
> 比「按时把 ping 发出去」更值钱（撤销一封 = 少占一次频率额度、少一次空转）。
> 本报告把在飞/等回复的 6 个对象逐个查了**维护者树的内容级存在性**，并给出原始命令。
>
> 结论：**2 个已取件（P3 gamma LUT、M6 DSI-PHY）⇒ 两封 ping 撤销**；其余 4 个确认未见。

## 1. 一览

| 对象 | 目标树 | 判据（签名） | 结果 |
|---|---|---|---|
| **P3 DPU gamma LUT**（M2，ping-02 原 12-13） | `drm/msm` `msm-next` | `dpu_crtc.c` 里 `invalid gamma LUT size` | **已取件** `85ed774d54ab` |
| **M6 DSI-PHY**（ping-06 原 12-12） | `drm/msm` `msm-next` | `dsi_phy_7nm.c` 里 `PLL_SYSTEM_MUXES` 计数 2→3 | **已取件** `ad98aa1f1119` |
| **A2 battmgr v17**（M2，ping-01 12-19） | `sre/linux-power-supply` `for-next` | `qcom_battmgr.c` 里 `sm8750-pmic-glink` | 未见（0 命中） |
| **M3 dwc3 v17**（ping-04 12-16） | `gregkh/usb` `usb-next` | `roles/class.c` 里 `usb_role_switch_at_endpoint` | 未见（0 命中） |
| **M11 pstore/ram**（ping-08 12-17） | `next/linux-next` `master` | `initrd.h`/`fs/pstore/ram.c` 里 `initrd_phys_range` | 未见（0 命中） |
| **coresight MODULE_DEVICE_TABLE**（ping-07 12-18） | `next/linux-next` `master` | `coresight-ctcu-core.c`/`-tpda.c` 里 `MODULE_DEVICE_TABLE` | 未见（文件在，表格未加） |
| **M4-c camss CSID**（ping-03 12-14） | mainline + `linux-next` master | `camss-csid-980.c` 文件是否存在 | 未见（404，两边都无此文件） |

## 2. 已取件的两条：内容级证据

### 2.1 P3 gamma LUT → `85ed774d54ab`

```console
$ curl -s "https://gitlab.freedesktop.org/api/v4/projects/drm%2Fmsm/repository/commits/85ed774d"
id 85ed774d54ab85382f8dae2d9193d3c53fcf15ff
author Xu Qianhui 2026-10-13T10:04:25.000+08:00
committer Dmitry Baryshkov 2026-12-06T11:56:33.000+02:00   # = 09:56:33Z
title drm/msm/dpu: reject undersized gamma LUT blobs

$ curl -s ".../commits/85ed774d/diff"
FILE drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c
@@ -1534,6 +1534,21 @@ static int dpu_crtc_atomic_check(...)
+	if (crtc_state->gamma_lut &&
+	    crtc_state->gamma_lut->length !=
+			DPU_GAMMA_LUT_SIZE * sizeof(struct drm_color_lut)) {
+		DRM_DEBUG_ATOMIC("%s: invalid gamma LUT size %zu, expected %zu\n", ...
```

与本地件 `patches/upstream/dpu-gamma-lut-v2-20261113-sent-20261117/0001-*.patch` 的 diff 段**逐字相同**
（同一 hunk 起点 `@@ -1534,6 +1534,21 @@`、同一注释与同一 `DRM_DEBUG_ATOMIC` 串）。

### 2.2 M6 DSI-PHY → `ad98aa1f1119`

见 `reports/m6-merged-check-20261212.md` §2（同批另一份报告，含三条 curl 读数）。
一句话：`msm-next` 的 `dsi_7nm_phy.c` `PLL_SYSTEM_MUXES` 计数 2→3，第三处正落在
`dsi_7nm_phy_enable()` 的 `pll_enable_cnt = 1` 与 `REG_DSI_7nm_PHY_CMN_CTRL_0` 写之间。

## 3. 未取件的四条：原始命令（负结果的判据）

```console
$ for u in <各文件 raw URL>; do curl -sL "$u" -o f; grep -c '<签名>' f; done
ps-initrdh   include/linux/initrd.h   initrd_phys_range   0   (1039 B)
ps-ram       fs/pstore/ram.c          initrd_phys_range   0   (26504 B)
cs-ctcu      coresight-ctcu-core.c    MODULE_DEVICE_TABLE 0   (8518 B，文件在)
cs-tpda      coresight-tpda.c         MODULE_DEVICE_TABLE 0   (15672 B)
dwc3         usb/roles/class.c        usb_role_switch_at_endpoint  0   (11521 B)
bm           qcom_battmgr.c           sm8750-pmic-glink   0   (56502 B)
camss        camss-csid-980.c         文件存在性          HTTP 404（mainline 与 linux-next 都 404；对照：同目录已知文件也 404 ⇒ linuxtv gitweb 的 plain 路径不可用，本条以 kernel.org 两棵树的 404 为准）
```

坑：`git.kernel.org` 的 cgit 对 `next/linux-next.git` **会 301**，`curl` 必须带 `-L`，否则拿到 0 字节还以为是「没有」。

## 4. 连带动作

1. `out/mail-20261209/CALENDAR.tsv`：`ping-02-p3-gamma-lut` 行末列 → `CANCELLED` + 一行撤稿注释（口径同 ping-05/06）。
2. `TASKS/UPSTREAM.md` §7 M2 行：P3 记「2026-12-06 取件」，A2 的到期日按日历改成 12-19。
3. `TASKS/HUMAN.md` H16：7 封 ping → **5 封**（ping-02、ping-06 已撤）。
4. 未改 `ping-02-p3-gamma-lut.txt` 草稿本体（与 ping-05/06 同处置）。

## 5. 本批未做 / 待办

- **未实发**（本批零外发）。
- 未核 `linux-next` / mainline 的最终归位：`msm-next` 是 §7 允许的两路证据之一；7.5 合并窗后要再登记一次「已到上游」（未排期）。
- 下一轮清扫建议时点 = **2026-12-15**（那时 ping-03/04 之前还来得及再核一次）。
