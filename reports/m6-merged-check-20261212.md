# M6（DSI-PHY v3）已取件复核 —— 内容级证据（2026-12-12 06:1x CST / 2026-12-11T22:1xZ）

> 起因：`out/mail-r76/runbook-20261212.md` 把 ping-06（M6 DSI-PHY）排在 2026-12-12 UTC。
> 发 ping 前的必做项 = 先核「是否已被取件」（M6 行原文的判据就是 `msm-next` 里 `PLL_SYSTEM_MUXES` 计数 2→3）。
> **结论先行：已取件（2026-12-06T11:50:28Z），本封 ping 撤销；M6 台账 `在飞` → `合入✅`。**

## 1. 结论

| 项 | 值 |
|---|---|
| 取件提交 | `ad98aa1f1119e37a4795f5f9ce0c3e068c4947bc`（`msm-next`） |
| 标题 | `drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable` |
| author | Xu Qianhui `<xiaqinghuan@mail.ustc.edu.cn>` / 2026-11-26T13:20:49+08:00（= 我们 v3 件） |
| committer | Dmitry Baryshkov / **2026-12-06T13:50:28+02:00 = 2026-12-06T11:50:28Z** |
| 内容级比对 | 提交 diff 与 `patches/upstream/m6-dsi-phy-v3-20261126/0001-*.patch` 的 diff 段**逐字相同**（同一文件、同一 hunk `@@ -1096,6 +1096,7 @@`、同一行 `writel(0xc0, pll->phy->pll_base + REG_DSI_7nm_PHY_PLL_SYSTEM_MUXES);`） |

⇒ 按 `TASKS/UPSTREAM.md` §7 的合入判定（**维护者树内容级可证**）计 `合入✅`。

## 2. 原始命令与读数（可复跑）

```console
$ curl -s "https://gitlab.freedesktop.org/api/v4/projects/drm%2Fmsm/repository/commits?ref_name=msm-next&path=drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c&per_page=5"
ad98aa1f 2026-12-06T13:50:28.000+02:00 drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable
44784327 2026-07-12T14:59:01.000+03:00 Revert "drm/msm: dsi: fix PLL init in bonded mode"
...

$ curl -s "https://gitlab.freedesktop.org/api/v4/projects/drm%2Fmsm/repository/commits/ad98aa1f"
id ad98aa1f1119e37a4795f5f9ce0c3e068c4947bc
author Xu Qianhui xiaqinghuan@mail.ustc.edu.cn 2026-11-26T13:20:49.000+08:00
committer Dmitry Baryshkov 2026-12-06T13:50:28.000+02:00

$ curl -s "https://gitlab.freedesktop.org/api/v4/projects/drm%2Fmsm/repository/commits/ad98aa1f/diff"
FILE drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c
@@ -1096,6 +1096,7 @@ static int dsi_7nm_phy_enable(struct msm_dsi_phy *phy,
 	writel(data, base + REG_DSI_7nm_PHY_CMN_CTRL_0);
+	writel(0xc0, pll->phy->pll_base + REG_DSI_7nm_PHY_PLL_SYSTEM_MUXES);
 	spin_unlock_irqrestore(&pll->pll_enable_lock, flags);

$ curl -s "https://gitlab.freedesktop.org/drm/msm/-/raw/msm-next/drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c" | grep -c PLL_SYSTEM_MUXES
3
```

旁证（M6 行原判据）：`msm-next` 的 `dsi_phy_7nm.c` 里 `PLL_SYSTEM_MUXES` 计数 = **3**（原来 2），
且第三处正落在 `dsi_7nm_phy_enable()` 的 `pll_enable_cnt = 1` 与 `DSI_7nm_PHY_CMN_CTRL_0` 写之间。

## 3. 连带动作（同批改，可审）

1. `out/mail-20261209/CALENDAR.tsv`：ping-06 行末列 `0` → `CANCELLED` + 一行撤稿注释（口径同 ping-05）。
2. `TASKS/UPSTREAM.md` §7 M6 行：阶段 `在飞` → `合入✅`，日期列记 Applied，下一动作写「无（ping 撤销）」。
3. `TASKS/HUMAN.md` H16：7 封 ping → **6 封**（ping-06 已撤），标语同步。
4. 未改 `ping-06-m6-dsi-phy.txt` 草稿本体（与 ping-05 同处置：只改日历与台账，草稿留档）。

## 4. 本批未做 / 诚实记

- **未实发**（本批零外发；`versions/send-log.tsv`、`out/mail-*` 无新增）。
- **未上机**（纯上游仓库取证）。
- 未核 `linux-next` / mainline：`msm-next` 的取件是 §7 允许的两路证据之一，mainline 要等 DRM 合并窗；到期复核点 = 7.5 合并窗后（未排期）。
