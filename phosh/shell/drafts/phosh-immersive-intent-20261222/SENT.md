# SENT — phosh#966 评论（2026-12-22）

- 用户放行：2026-12-22「先对刚刚的 issue 追加一个询问落点和形状，这一轮不发 mr 草案」。
- 目标：`World/Phosh/phosh#966`（`https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/966`）
- 动作：仅追加一条评论；**未发 MR 草案、未开新 issue、未改代码**。
- 评论 note id：**`2973966`**，created `2026-12-22T09:54:28.593Z`，author `xuqianhui1001`
- 回读：正文 862 字符，与 `comment-draft.md` 正文 strip 相等。
- 门禁：`upstream-gate check`（gitlab/reply）rc=0 FAIL=0 WARN=2（U1 正文只写 `phosh/phoc` 未写全仓路径；U10 评论未加 Signed-off-by），SKIP=1（U13 缺 `scripts/mail-style-audit.py` 后端）；receipt `receipt-phosh-966-comment.json`（TTL 2026-12-22T13:53:52Z）。
- 维护者回复：note **`2973971`**（created `2026-12-22T10:03:10.799Z`，author `guidog`）：
  > This can all be done via `.set_fullscreen()`. It's an app thing, not a shell / compositor thing.
- 现态：**已收口**——按维护者回复，沉浸/隐藏栏落点 = 应用层 `xdg_toplevel.set_fullscreen`；phosh/phoc 不改代码、不新立协议、不再追加评论或 MR；应用侧映射（droidloom `hide(systemBars)` → `SetFullscreen` → `set_fullscreen`）已具备。
