# 2026-12-17 phosh !1563 GTK4 移植重基+编译+上机

- 报告：`reports/phosh-gtk4-1563-rebase-20261217.md` — phosh !1563 重基到 main、arm64 交叉编译与 TB322FC 设备实测一轮（2026-12-17）
- 产物：`out/phosh-gtk4-1563-20261217/`（配方、bundle、run1/run2 日志与截图、本地 workaround patch、外发草稿）
- 结论：merge 解冲突 28 文件/59 hunks；arm64 构建 PASS；设备 as-port 命中 width 0 协议错误（同 gtk!10010 族），本地 default 200 workaround 后可出 GTK4 app grid；未外发（草稿待定）
