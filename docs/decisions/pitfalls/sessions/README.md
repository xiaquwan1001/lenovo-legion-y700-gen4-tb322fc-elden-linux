# sessions/ — 开发经验角度会话进度

- 本目录只放**跨会话新增**（跨会话进度面）；稳定结论由宿主并入上级 `README.md`。
- 命名 / 文件头字段 / 会话身份与检索标准见 `INDEX.md` §2 与 `.pi/AGENT-OPS.md` §4（本处不复述）。

## 本目录条目（按编号；新增追加）
- `818-OSK双启动者撞名致会话重启.md` — OSK 有两条启动路径（gnome-session 组件 / `mobi.phosh.OSK.service`），手动 start 会撞 `sm.puri.OSK0` 名导致整个会话重启；含三条识别判据。
- `883-复核取数三坑-跨层引号折叠-grep-c空输入-状态件当版本源.md` — ssh/adb 双层引号折叠 `\"key\"` ⇒ 假「找不到」；`grep -c` 空输入恒 0 ⇒ 假「计数 0」；`package-state.json`（陈旧）当版本源 ⇒ 假「回滚没回」。
