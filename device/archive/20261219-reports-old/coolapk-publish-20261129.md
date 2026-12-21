# 酷安发布记录（2026-11-29 第二轮）

- 通道：coolapk-desktop **1.48.0** 本地 Agent Bridge（MCP over HTTP `127.0.0.1:47654/mcp`，token 由应用自持，脚本只读不打印）
- 运行环境：**Xvfb `:99`**（PITFALLS 规则 16：不在用户 `:0` 建可见窗口）+ `DISPLAY=:99 coolapk_desktop`；`login.status_check_succeeded`
- 账号：`徐千惠` / uid `44272578`；授权范围 `read, write.publish, write.interact`；限流 `write 10/h、1/min`（每篇间隔 65 s）
- 脚本（本轮入库，替代上次的 `/tmp/publish.py`）：`scripts/coolapk-publish.py`（`health` / `publish` / `detail`）
- 稿件与配图：`assets/coolapk-20261129/draft-1.txt`、`draft-2.txt`、`phosh-desktop-vk199-830v1-20261129.png`（设备现拍，99 529 B）

| # | 内容 | 配图 | feed id | 读数 |
|---|---|---|---|---|
| 1 | GPU 终于走硬件：Adreno 830v1 + 内核 7.3.6（vk199）+ 两个坑 + apt 116 包 | `phosh-desktop-vk199-830v1-20261129.png` | **75341543** | code=200、`dateline_text=刚刚`、`adminInfo=动态审核后可见` |
| 2 | 上游投递小结四条（battmgr v3 / stevia #127+!344 / wayland-protocols #343 / gmobile !131 / droidloom #65 关单） | 无 | **75341561** | 同上 |

## 口径
- 正文每个数字都能指回仓库报告：`archive/20261219-reports-old/vk199-5001-persist-20261129.md`、`archive/20261219-reports-old/apt-upgrade-applied-20261129.md`、`archive/20261219-reports-old/wayland-protocols-issue-20261129.md`、`PITFALLS` #781/#782。
- 公开面同步：`README.md` + `PROGRESS.md`（同日 facade commit）。
- 已知小瑕疵（沿用上轮）：帖面「设备」显示账号级的 **Redmi K70**，正文已写明 Y700 四代；如介意可后续 `coolapk_update_feed` 或改账号设备名。
- 应用退出方式：发布完 `pkill -f coolapk_desktop` + `pkill Xvfb`（不与用户 `:0` 会话交互）。
