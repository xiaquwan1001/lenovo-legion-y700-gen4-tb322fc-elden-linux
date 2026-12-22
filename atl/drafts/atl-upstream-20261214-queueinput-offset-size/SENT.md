# SENT — ATL `queueInputBuffer` (offset, size) 上游 MR

> 本目录 = 备料 + 投递记录。**本次只投 MR（GitLab），不发邮件。**

## 2026-12-14 投递（用户口径：§7 默认允许、发完报备）

- **MR**：`!373` open — https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/373
- **目标**：`android_translation_layer/android_translation_layer`（project id 23475119）→ `master`
- **源**：fork `xiaquwan1001/android_translation_layer`（89936235）分支 `fix/queueinput-offset-size`
- **提交**：`53bfa02c`（subject `media: honour the (offset, size) payload of queueInputBuffer`）
- **基线**：**rebase 到上游当前 `master` `2db81583`（2026-12-12）** —— 首推时基线是 pin `b87f045`，GitLab 报 `need_rebase`；
  rebase 后 `MediaCodec.java` 在上游 master 的 blob 仍是 `6aaa9c44`（= 与 pin 相同，该文件未被上游动过），故**本机验证读数可平移**
  （`git show 53bfa02c^:src/api-impl/android/media/MediaCodec.java` 仍是丢弃 `offset/size` 的版本）。
- **CI**：pipeline `3196584350` = **success**（上游 CI 只跑 lint 类；本补丁只动 Java，clang-format 不适用）
- **合并态**：`has_conflicts=false`、`changes_count=1`；`detailed_merge_status` 投递后仍为 `unchecked`（GitLab 侧懒计算，非冲突）
- **描述正文**：`MR-DESCRIPTION.md`（正文首行 = AI 辅助披露，按本仓硬线「开头披露」；文末不带 `Assisted-by` trailer，
  因为披露已在正文/commit message 开头，重复即噪声）
- **commit message 风格门**：`python3 scripts/msg-style-check.py <patch>` = **GREEN**（正文 12 行 / 最长 71 列 / 3 段）。
  首版超门（24 行 / 83 列 / 8 段）被独立复核判 P1，已重写并重新 `git am` 验证（`git apply --check` 干净）。

## 未被要求 / 未做

- 不发邮件（上游 ATL 没有邮件列表流程，走 GitLab MR）。
- 不改 `patches-userland/atl-*` 之外的上游树；`out/atl-r96` 的构建树里 MediaCodec.java 仍是 worker 的未提交改动（不影响仓库）。

## 2026-12-19 r133 维护者评审处理

- julianwi 建议简化：`buffer.limit(offset + size); buffer.position(offset);`（2 行，去掉先 `limit(capacity)`）；Mis012「Looks technically correct」。
- 已采纳并 force-push：`53bfa02c` → `c123b762`；commit message 同批按 Linux 上游标准重写；pipeline `3221264655` success。
- 重测：`atl-func-mediacodec.sh --run --arms aosp` → PASS/decode-ok（`first_frame_ms=7`、`colors=3030`）；证据 `out/atl-reply-20261218/mediacodec/run-aosp/verdict.txt`。
- 回帖 note `4526598676`；报告 `reports/atl-maintainer-reply-r133-20261219.md`。
