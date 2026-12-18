# 2026-12-17 phosh !1563 GTK4 移植重基+编译+上机

- 报告：`reports/phosh-gtk4-1563-rebase-20261217.md` — phosh !1563 重基到 main、arm64 交叉编译与 TB322FC 设备实测一轮（2026-12-17）
- 产物：`out/phosh-gtk4-1563-20261217/`（配方、bundle、run1/run2 日志与截图、本地 workaround patch、外发草稿）
- 结论：merge 解冲突 28 文件/59 hunks；arm64 构建 PASS；设备 as-port 命中 width 0 协议错误（同 gtk!10010 族），本地 default 200 workaround 后可出 GTK4 app grid；外发状态见下条（round3 后已发）
- 追记（round3 整改）：报告 `reports/phosh-gtk4-1563-round3-20261217.md`；6 枚 series commit（base `f8c0f997` → HEAD `c7501008`，fix/port/feat 分离，apply 6/6 PASS，phosh 风格 subject + Signed-off-by/Assisted-by）；修 `status-icons-box` 模板子项未 allocate 的 warning（run10/lock7 0 条）＋ emergency-info CSS/AdwActionRow warning；单测 14/14 PASS；草稿与 `gtk4-layer-shell-api-proposal.md` 重写完成。
- **外发（2026-12-17，用户指示逐步发、先挂已有 issue/MR）**：phosh!1563 评论 **已发**（note **2969255**，2026-12-17T14:40:05Z，2310 字符/16 行，`out/phosh-gtk4-1563-20261217/SENT.md`）；fork 分支 `xuqianhui1001/phosh:gtk4-1563-rebase` **已 push**（`c7501008`）；gtk!10010 评论已于 07:45Z 发（note 2968855）。`gtk4-layer-shell` 无同题 issue ⇒ 新 issue **已发** `#134`（2026-12-17T14:47:44Z，2471 字符，`SENT-gtk4-layer-shell.md`）；等三方回应（phosh!1563 作者/维护者、wmww、gtk!10010），无待投件。
