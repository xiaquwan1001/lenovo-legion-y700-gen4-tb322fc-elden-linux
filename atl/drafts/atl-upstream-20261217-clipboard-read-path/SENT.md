# SENT — ATL MR !377 `ClipboardManager: implement clipboard read path`（2026-12-17，r128）

- **MR**：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/377
- **iid**：377 · **state** opened · **draft** false · **created** 2026-12-17T12:24:24.260Z
- **源分支**：`fix/clipboard-read-path`（fork `xiaquwan1001` 89936235 → upstream 23475119）
- **提交**：`622c951c2920c8b37af8d0558a77930124cf2652`（单提交，父 `2db81583224fa23503ef38ada9dcc25340a5652a` = 上游 master）
- **改动**：5 文件（3 Java + 1 JNI C + 生成头），`changes_count=5`
- **合并态**：`mergeable`、`has_conflicts=false`、`blocking_discussions_resolved=true`
- **CI**：pipeline **3212869634**（project 89936235，`ref=fix/clipboard-read-path`，sha `622c951c…`）= **success**；唯一 job `lint` **19077659444 success**
- **描述**：本地 `MR-DESCRIPTION.md` 1090 字符 / 12 行；远端回读 **逐字节相等**；`notes=0`
- **投前门**：上游 master `2db81583…`（ls-remote 现查）；ATL `state=all` 查重 `clipboard` = MR 1（`!220` merged，Toasts/sharing，非读路径）/ issue 0；贡献要求（无 `CONTRIBUTING*`，CI `lint` = clang-format dry-run）+ AI 披露 + 可复现三臂读数已写进描述；`clang-format 22.1.0-rc3 -Werror --dry-run` 改后 5 文件 + 全仓 `src/` rc=0
- **报备**：`reports/atl-upstream-send-r128-20261217.md`；原始 JSON `out/atl-upstream-send-r128-20261217/{preflight,after}/`
