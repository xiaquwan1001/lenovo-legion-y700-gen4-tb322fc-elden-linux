# LANE-p — T114 phoc 上游投递（r73，2026-12-10）

## 判据（本轮实跑读数）

| 门 | 判据 | 结果 |
|---|---|---|
| 上游基线核实 | `git ls-remote refs/heads/main` 有 sha；补丁对 **main 实际文件** `git apply --check` rc=0；逐 hunk 头核对 | **PASS** — main = `5180895`（已过 `v0.59.0`，`cursor.c` +25/−4，`input-method-relay.{c,h}` 逐字节同）；apply rc=0，hunk 无需重算 |
| 作者行 | `From:` = `git config` 真值，非占位 | **PASS** — `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>` |
| 推送（SSH） | `osk-activate-on-tap` 单提交在 fork 41085；推前无同名分支 | **PASS** — `2428707bd6de006b12353fd0ca80e1b4b38e0936`（首推 `1e4c87f`，force-push 一次补 `Signed-off-by`） |
| Issue | API 201 + 回读逐字一致 | **PASS** — **#436** opened；标题/描述逐字一致（仅 GitLab 去掉末尾换行）；`labels=[]` = 真实差异（非 16763 成员，无 label 权限） |
| MR | API 201 + 回读 `iid/state/sha` | **PASS** — **!830** opened / draft=false / sha `2428707`；上游端点 403 ⇒ 走 fork 端点 + `target_project_id`（`out/gitlab-20261207/SENT.md` §2 既有口径） |
| 编译门 | 两改动文件语法/编译 | **PASS**（`cc -fsyntax-only` 用 phoc 自带 wlroots 头：`cursor.c` rc=0、`input-method-relay.c` rc=0；`check-format` 之外的 5 个 build job 全绿） |
| 上游 CI 读数 | 报读数不要求全绿 | **14 success / 1 failed / 1 manual**（pipeline 1162718；MR `head_pipeline.status` = `success`）；唯一红 `check-format` 的 4 处 uncrustify 报告点在 pristine main 与本分支逐字相同 ⇒ 存量红，未把无关重排塞进 MR |
| 边界 | 只写 `out/gitlab-r73-phoc/**` + `reports/phoc-t114-publish-r73-20261210.md` + 本文件；不改 `TASKS/INDEX/PITFALLS/versions/send-log.tsv`；不写设备、不发邮件、不推别的分支 | **PASS** |

## 产物

- `out/gitlab-r73-phoc/SENT.md`（issue/MR iid+URL、推送 sha、两处逐字回读、时间 UTC）
- `reports/phoc-t114-publish-r73-20261210.md`（发后回读读数 + pipeline + 下一步）
- `out/gitlab-r73-phoc/phoc-main/`（上游 main 浅克隆 + 单提交 + 最终 `0001-*.patch`）
- `out/gitlab-r73-phoc/replay-cursor.sh`（绕开 `elden-chroot-build` 吞诊断 + chroot 无 patched wlroots 头 的复放脚本）

## 落给下一轮的小旗

1. **#436 追回帖**挂 `!830` 链接（issue 评论 = §7 默认允许、发完报备）；MR 的 commit message 不能写自身 MR 链接（`commit-rules.yml` deny）。
2. `check-format` 若持续只指 main 自带行 ⇒ 单独向 phoc 报「CI uncrustify 与 main 不一致」，不混进 !830。
3. `elden-chroot-build` 的 `ninja | tail -20` 吞诊断值得单独修（`reports/phoc-t114-publish-r73-20261210.md` §9 有绕法）。
