# T51 GUI lane 产物裁决：不建议采用（与 2026-11-29 已上机的 zenity 入口重复）

## §0 一页结论

| 项 | 事实 |
|---|---|
| T51「双击 .apk」入口 | **2026-11-29 就已落地并上机**：`packaging/elden-userland/files/usr/local/bin/apk-install-gui`（POSIX sh + zenity，147 行）、`apk-install.desktop`、`deploy-desktop-shell.sh §21` 五件判据、`check-doctor §34` 门 |
| 设备现态（父代理现查） | `/usr/share/applications/apk-install.desktop` 存在（`Exec=/usr/local/bin/apk-install-gui %f`），`xdg-mime query default application/vnd.android.package-archive` = **`apk-install.desktop`** ⇒ 双击已进安装器 |
| T51 行内真正的「剩」 | **GUI 目视 + 真装卸**（人工项），不是「缺 GUI」 |
| 本轮 lane 产物 | GTK4+libadwaita 版 `elden-apk-install`（596 行，自测 5/5 PASS）+ `.desktop` + mime xml |
| 裁决 | **不采用**（避免两套 MIME 入口并存、门禁打架）；件归档到 `.pi/trash/2026-11-30-apk-gui-duplicate/`（含 README 说明）；`deploy-desktop-shell.sh §24` 的增补已回退 |

## §1 为什么本轮之前会误判为「缺 GUI」

父代理给 lane 的任务书写自 `TASKS/next/T51.md` 的旧摘要段（那里「剩」的前半句是 2026-11-28 的
「~~双击 .apk 关联~~ ✅ 2026-11-29 已做」——删除线在长行里不易看见）⇒ 任务书把「GUI 目视」误读成「GUI 缺失」。
**教训（流程）**：派工读 T-## 行时要读**整行到最后一个 `~~`**，并且先 `find` 一遍仓内是否已有同名入口件。

## §2 保留价值（归档件里可取的三点）

1. **无头门**：`import Gtk` 之前先判 `DISPLAY`/`WAYLAND_DISPLAY` 与输入文件存在 ⇒ 无显示时 rc=3 提示
   「GUI 需上机验」，**绝不进 GTK 主循环**（本轮 lane 就是因为在用户 `:0` 直接跑无参启动卡了 30 min，父代理 kill）。
2. `_repo_root()` 无 `.git` 时返回 `None`，候选表跳过 `None`/不存在项（设备上不会抛 NameError）。
3. t1–t5 自测形状（plan JSON 解析 / argv 缺参 / stderr 尾 20 行 / verify 两种文案 / `.desktop` MIME 断言）。

## §3 下一步（T51 仍开放的只有人工项）

- GUI 目视一次（zenity 路径）+ 真装/真卸各一次（用户已明确延后）⇒ 本轮不催、不代做。
- 主机侧可做（未做、可选）：给 `apk-install-gui`的红 `stderr` 路径补「尾 20 行原样展示」与 verify 失败的具体下一句
  （现版本已能给结论，但失败文案不如 lane 版细）——属打磨，不阻塞。
