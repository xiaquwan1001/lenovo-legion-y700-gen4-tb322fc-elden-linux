# #946 上游路线选错：phosh!1563 重基投入 3 轮后才读到 tracker #65 / 维护者自推的 gtk!10010

- **场景**：2026-12-17 按用户指示把 phosh!1563（Draft: Port to GTK 4，作者 arun-mani-j，head 停在 2026-01-09、`has_conflicts=true`）重基到 main、arm64 构建、真机 nested phoc 实测、拆 6 枚 commit 并评论（note 2969255）；12-18 又修 CI 加 4 commit 推 fork。guidog 回 note 2969324 定性为「AI heavy detours … stale branches and roads we're not going to take … wasting cycles」。
- **根因（选线错误，非技术错）**：phosh#65 在 2026-06-04 已写明上游路线 = GTK 侧 `GNOME/gtk!10010`（guidog 自己的 Draft：`GdkCustomSurface` + `GtkPlain`）+ main 上小步准备清单（`gtk-builder-tool simplify`、去不可子类化 widget 等）；!1563 正是维护者不走的 stale 载体，`gtk4-layer-shell` 补丁也会被 GTK 原生接口取代（bugaevc note 2828425）。我们动手前没读 #65/维护者 MR 历史，也没看 head 日期/冲突。
- **判据/预检（再开前 10 条，命令见报告 §4）**：① 目标仓 tracker issue（#65）与维护者自己的 Draft MR（gtk!10010 / gtk!9851）；② 目标 MR head committed_date / `has_conflicts` / `detailed_merge_status` / 最近 human note；③ 依赖链状态（!10387 merged、!9851 draft）；④ 是否要给上游准备替换的依赖加补丁；⑤ 外发是否对**活跃路线**有增量信息（gtk!10010 的实机 ordering 反馈 = 有；!1563 重基 = 无）。
- **修法/处置**：停止 !1563 线、不追评、fork 分支与报告存档（`reports/phosh-1563-guidog-audit-20261218.md`、`reports/phosh-gtk4-route-map-20261218.md`）；日后 GTK4 相关贡献只走 #65 清单或 gtk!10010 消费方实测。
