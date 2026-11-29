# Mobian 上游化：qcom-linux issue #61 已开（2026-11-29 深夜，父代理）

## 结论（先数字）
1. **目标仓锁定**：`salsa.debian.org/Mobian-team/devices/kernels/qcom-linux`（project id **88694**，默认分支 `mobian-sdm845-6.12`，
   issues/MR 均开启，非 archive）。判据 = ① 仓里是**完整内核树 + `debian/` 打包**；② 有 **50 个按 SoC 命名的分支**
   （`mobian-sdm670-7.3`、`mobian-sc7280-7.3`、`mobian-sm6350-7.2` …）⇒ 与本项目备料同构；③ MR 先例格式 = `wip/tiol/<ver>-<soc>` → `mobian-<soc>-<ver>`。
2. **上游没有 `mobian-sm8750-7.2` 分支**（50 个分支逐个查）⇒ **MR 无法开在该分支上**，而 target 默认分支 `mobian-sdm845-6.12` 是错基座。
   故第一步 = **开 issue 问形状**（与 phoc `#125` 同一套路），不是硬开 MR。
3. **issue #61 已开**：<https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/work_items/61>（HTTP 201，state=opened，无标签）。
4. fork 已建：`xuqianhui/qcom-linux`（id **120653**，parent = 上述仓）；**分支尚未 push**（有意：先确认形状，避免白传整棵内核树 ~1.4 GB）。

## issue 正文要点（全文见 API/网页）
- 备料数字：基点 **v7.2.15**（tar.xz sha256 `d0f6b1d7…809ab`）；使能 payload **162 files / +16334 −719**；
  `debian/` 依 `mobian-sdm670-7.3 @3c1fc08f4`；产物 `linux-image-7.2-sm8750_7.2.15-1_arm64.deb` **40 856 456 B**、
  1494 `.ko`、DTB 149 098 B；上机判据（桌面 / `Adreno (TM) 830v1` / ADSP 传感器 / 声卡 2 / 容器 ready / `--failed` 空）。
- 两个问题：① 要不要建 `mobian-sm8750-7.2`（或换名/换 7.3）；② payload 要 **in-tree commits**（sdm670 形态）还是 **quilt patches**（`debian/patches/sm8750/`）。
- 声明：可随时 push `wip/xuqianhui/7.2-sm8750`；含 **AI 辅助披露**（作者本人复核每个数字）。

## 为什么不开 MR（避免浪费维护者时间）
- 分支不存在 ⇒ MR 只能打到错误基座或空目标；
- 且 payload 形态（in-tree vs quilt）**会改变整个分支结构**，返工成本高；
- 与 phoc `#125` 的经验一致：先问形状再交代码，维护者接受度明显更高。

## 下一步
1. 等维护者回答 ≥1 条：建分支 ⇒ push `wip/xuqianhui/7.2-sm8750` + 开 MR（描述已在 `patches/distro/mobian-20261129-lts/mr-description.md`）；
2. 若要求 quilt 形态：把 162 文件 diff 拆成 `debian/patches/sm8750/` 系列（工作量 ~0.5 人日，`git format-patch` + 重排）；
3. 无论哪条，投完按纪律报备（MID/链接 + 证据 + 逐条回应）。

## 未做
- 未 push 分支、未开 MR、未改 fork 的默认分支；
- 未动 `gitlab.com/mobian1` 镜像（salsa 为主，镜像随 salsa 同步）。
