# wayland-protocols #343 最小化 Draft MR 备件（2026-12-20）

- 状态：**未推、未开 MR** —— 阻塞 = freedesktop GitLab 账号 `xuqianhui` `can_create_project=false` / `projects_limit=0`
  （`POST /api/v4/projects/2891/fork` 返回 `Limit reached You cannot create projects in your personal namespace`），
  无法建 fork、也无 upstream 推送权（项目成员列表无该账号）。
- 本地分支：`~/src/wp-minimal-draft` 分支 `draft-xx-navigation-intent-minimal`，commit `71f7797`，基 upstream main `18c75ca1`。
- 改动：3 文件（`experimental/xx-navigation-intent/xx-navigation-intent-v1.xml` + `README` + `meson.build` 1 行）。
- 门禁：`upstream-gate check`（gitlab/mr，wayland/wayland-protocols）rc=0 FAIL=0 WARN=1 SKIP=0；
  receipt `upstream-gate-receipt.json`（TTL 4h，恢复通路后需重跑）。
- 稿件：`mr-description.md`（8 行/658 字符）——只探查方向（是否要做协议层 / experimental+xx_ 形状是否对），
  不含完整草案的 #343 描述修正与长说明。
- 被阻动作：fork 仓库 → push 分支 → `POST /projects/2891/merge_requests`（title `Draft: experimental: add xx-navigation-intent-v1 protocol`）。
