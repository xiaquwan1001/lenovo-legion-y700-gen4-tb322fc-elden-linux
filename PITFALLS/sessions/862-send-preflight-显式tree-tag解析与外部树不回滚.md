## #862 `send-preflight --tree` 这条路其实是死的：tag 恒在 mainline 树里解析 + 外部树被真 apply 后不回滚

- **何时** 2026-12-06 第三十六轮（给 M3-DTS v10 `2/2` delta 补 preflight receipt 时，两个缺陷一前一后各咬一次）。
- **缺陷 1：显式 `--tree` 时 tag 恒在 `PRISTINE_SRC`（`~/elden-cache/src/geekidos-linux`）里解析**
  现象：`scripts/send-preflight.sh --series patches/upstream/elden-dts-v10-delta-20261205 --tree ~/src/qcom-for-next --base for-next`
  ⇒ `cannot resolve baseline tag(s) [for-next] in /home/xuqianhui/elden-cache/src/geekidos-linux`、rc=2。
  成因：T103（2026-12-04）只修了「`BASELINE.tsv` 的 `tree_ref`」分支；**显式 `--tree` 这条路径**
  仍走 `for t in $BASE_TAGS; do git -C "$PRISTINE_SRC" rev-parse …` ⇒ 只要目标树不是 mainline，就永远解析不到。
  ⇒ 结论：「基线在 qcom for-next / drm-misc 之类的树上，而本地无别名映射」时，**preflight 根本跑不起来**，
  只能先去改 `BASELINE.tsv` 或等别人加映射 —— 而不是脚本自己说得清。
- **缺陷 2：外部 `--tree` 上真 apply 之后不回滚，把用户的树写脏**
  现象：第一次跑完只打 `[warn] G1 累积回退跳过：… 请手查残留（已真应用 1 枚）`；
  第二次跑就变成 `[FAIL] G1 git apply --check` —— 因为补丁已经在那棵树里了（假红），
  而且要是没注意，后续任何对那棵树的检查都会被污染。
- **修法（本轮已落）**
  1. 显式 `--tree` 时在**该树里**解析 tag（`git -C "$TREE" rev-parse "${t}^{commit}"`），并把它记进 receipt 的 `baseline_source`；
  2. 外部树回退改成「按补丁的 `+++ b/<path>` 逐路径 `git checkout --`」（不 `reset --hard`，避免误删用户改动），回退后打印剩余项数；
  3. **起手要求外部树干净**（`git status --porcelain` 非空 ⇒ rc=2 并说明「preflight 会在这里真 apply」），
     这一条专治「上一轮残留把下一轮骗成假红」。
- **判据（三条，会红也会绿）**
  ```
  # ① 显式树 + 非 mainline tag：必须能找到 tag（修前恒 rc=2）
  scripts/send-preflight.sh --series patches/upstream/elden-dts-v10-delta-20261205 \
      --tree ~/src/qcom-for-next --base for-next            # 期望 rc=0、receipt 有 PREFLIGHT_OK
  git -C ~/src/qcom-for-next status --porcelain | wc -l     # 期望 0（跑完树是干净的）
  # ② 脏树必须拒跑（不是警告）
  touch ~/src/qcom-for-next/__dirty && scripts/send-preflight.sh … --tree ~/src/qcom-for-next --base for-next
                                                           # 期望 rc=2 + "external --tree is not clean"
  # ③ 门自身不退步
  scripts/send-preflight.sh --self-test                     # 期望 5/5 ok
  ```
- **顺带抓到的一件**：该 delta 备料件的 `0001-*.patch` **没有 `Signed-off-by:`**（2026-12-05 备料时漏），
  G3 `checkpatch --strict` 直接 `ERROR: Missing Signed-off-by: line(s)` ⇒ 判红。
  教训：**备料件也要过 G3**，不能只在 SEND 前跑；已补 `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`（空行分隔）。
- 指针：`scripts/send-preflight.sh`（`--tree` 解析段 + 回退段）、`reports/artifacts/send-preflight/elden-dts-v10-delta-20261205-20261206T124020Z.txt`（PASS 件）、
  `reports/artifacts/send-preflight/elden-dts-v10-delta-20261205-20261206T123920Z.txt`（FAIL 件 = 缺 SoB）、`patches/upstream/elden-dts-v10-delta-20261205/`。
