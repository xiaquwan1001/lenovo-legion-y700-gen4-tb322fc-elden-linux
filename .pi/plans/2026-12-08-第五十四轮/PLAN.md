# 第五十四轮（2026-12-08）PLAN —— H20 稿加「AOSP 旋转建议」先例 + H9 催问稿新鲜度复核（供现场决定）

> 用户 2026-12-08 指示两点：① **H20（phosh#1165）回帖稿要补上「Android 9 之后 AOSP 开源文档给出的旋转建议实现机理」作为落脚点**；
> ② **H9（`qcom-linux#61` 催问）要能解释清楚、由用户现场决定**。
> 两 lane 仍**零外发**。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **A** | **H20 稿 v2**：在既有 1510 字符稿上，加入 AOSP「旋转建议（rotation suggestion）」的**平台先例**——即 Android 9 起，即使 rotation lock 开着，系统仍持续消费传感器朝向提案并把「旋转按钮」作为建议呈现；以此说明「锁定态持 claim 只用于建议、不用于转屏」不是我们的新发明。**必须带可核出处**（`android.googlesource.com` 的 `DisplayRotation.java` / `RotationPolicy.java` / SystemUI `RotateSuggestionButton` 一类，标 tag 或分支），且**不改**已答的两问、不加产品特例、不超长度硬线 | L1 researcher（`custom.ustc-pool/ustc-dsf`） | `out/gitlab-20261208-r52/comment-1165-draft.body.md`（v2）、`comment-1165-draft.md`（更新引用表）、`reports/h20-phosh-1165-draft-r54-20261208.md` | `gate.sh --lane a` |
| **B** | **H9 稿件新鲜度复核**：把 `out/gitlab-20261208-r51/comment-61-draft.body.md` 里每一个可核数字**现查一遍**（分支 head、CI job 与产物字节数、7.3 各分支版本与 tag、payload 统计），产出「数与稿一致 / 已漂移（旧→新）」逐条表 + 一页决策单（待答 5 问、默认假设、代价、建议窗口）；**只读、不改稿**（改稿等用户决定后做） | L1 worker（`custom.ustc-pool/ustc-glm`） | `reports/h9-qcom-61-freshness-r54-20261208.md`、`out/gitlab-20261208-r54/`（读数原件） | `gate.sh --lane b` |

## 判据

- **A**：① 稿里出现 **AOSP 出处**（`android.googlesource.com` URL 或 `frameworks/base/...:行`）且能指回具体 tag/分支；② 引用只用于「平台也这么做」的先例，**不替代**我们自己的 `!2018` 证据（原有三条代码证据必须仍在）；③ 稿长 ≤ 2500 字符；④ 仍含 AI 协作披露、仍逐条回应两问；⑤ 明写未发。
- **B**：① 逐条表覆盖稿里 ≥6 个可核数字，每行给「稿中值 / 现查值 / 判定（一致・漂移・不可核）」+ 命令；② 任何「不可核」必须写缺什么；③ 决策单一页内说清 5 个待答问题与「回 go 我就做什么」；④ 明写未发。

## 边界

- A 只改 `out/gitlab-20261208-r52/` 下的 H20 稿与其报告；不碰 H9 稿。
- B 只读、只写自己的报告与 `out/gitlab-20261208-r54/`；不改 H9 稿本体。
- 两 lane 都零外发（不发评论/MR/邮件），网络命令 `timeout -k`、走默认代理，不碰 `TASKS/`。

## 收尾（L0）

`gate.sh --all` rc=0 → `TASKS/HUMAN.md` H20/H9 行补稿路径与日期 → `reports-index` → `docs-health` → `check-doctor` → session → commit。
