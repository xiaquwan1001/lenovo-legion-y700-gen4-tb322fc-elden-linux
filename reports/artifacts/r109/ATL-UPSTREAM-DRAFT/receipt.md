# 回执 — r109 lane B · ATL-UPSTREAM-DRAFT（2026-12-15）

## 1. 结论

**PASS（草案齐、门全绿、零外发）**

- 现查：`!368`/`!369`/`!373`/`!374` 与 `#129`/`#130` 均**无维护者新回复**；唯一状态变化 = `!369` 为 `need_rebase`（上游 master 前进，本轮不动）。
- 草案包：2 件（01 = #129 OpenXR NULL guard；02 = `FragmentTransaction` onActivityCreated 延后派发），各含 `format-patch` 补丁 + `README.md` + `MR-DESCRIPTION.md` + `SEND.sh`。
- 门：`git apply --check` **2/2 rc=0**；`git am --3way` rc=0；CI 同版本 `clang-format 22.1.0-rc3 -Werror --dry-run`（改后 + 全仓 `find src/`）**rc=0**；`gcc -fsyntax-only` rc=0；`SEND.sh` dry-run rc=0。
- **未外发**：未 push、未建 MR/issue、未评论、未发邮件、未 `git commit`。

## 2. 产物路径

| 类 | 路径 |
|---|---|
| 草案包（新增） | `patches-userland/atl-upstream-draft-20261215/`（`README.md` + `01-libandroid-openxr-null-guards/{0001-*.patch,README.md,MR-DESCRIPTION.md,SEND.sh}` + `02-api-impl-fragment-activity-created/{0001-*.patch,README.md,MR-DESCRIPTION.md,SEND.sh}`） |
| 报告 | `reports/atl-upstream-draft-20261215.md` |
| 原始日志 | `reports/artifacts/atl-r109-20261215-upstream/{01-fetch-inflight,02-dedup-fetch,03-git-apply-check,04-lint-clang-format,05-syntax-check-native_window,06-diff-vs-r87-tested-tree,07-send-dryrun,08-send-dryrun-02}.log` |
| 现查 raw JSON + 工作树 | `out/atl-upstream-r109-20261215/`（`mr*.json`、`*-notes.json`、`*-pipelines.json`、`issue129/130*.json`、`dedup/{atl,bionic}-{issues,mrs}-all.json`、`fetch_inflight.py`、`dedup_fetch.py`、`work/`、`clean/`、`clang-format/`） |
| 本回执 | `reports/artifacts/r109/ATL-UPSTREAM-DRAFT/receipt.md` |

## 3. 关键数字

- 现查（2026-12-15 14:41 +0800 / 06:41 UTC）：`!368` opened、notes 2（Mis012 2026-12-07 + 我们 2026-12-08；无新）；`!369` opened、**need_rebase**、notes 0；`!373` opened/`mergeable`/pipeline `3196584350` success、notes 1（仅系统 note）；`!374` opened/`mergeable`/pipeline `3199700360` success、notes 0；`#129` notes 0；`#130` notes 1（系统 note「mentioned in !374」）。
- 查重分母：ATL issues **130** + MRs **374**；bionic issues 8 + MRs 30（均 `state=all` 全量落盘后本地 grep）。`xr_lazy_call` issues 2（`#129` 同题 + `#55` closed 无关）/ MRs 0；`FragmentTransaction` 0/0；`onActivityCreated` 0/0。
- 14 目录判词：已发/已上游化 7；本轮草案 2（`atl-openxr-failfast-20261212`、`atl-r71-20261209` 语义部分）；暂缓 1（`atl-r74-20261210/0002`，上游 `Build.java:144` 有反对口径注释）；不提 4（r22 pthread / r25 诊断 / opensles-audio / openxr-forge）；本地探针 1（`atl-webview-20261215`）。
- 基线 sha：`2db81583224fa23503ef38ada9dcc25340a5652a`（上游 master，2026-12-15 现查仍是它）。
- 补丁：01 `610c527a…`（1 文件 +14 行，`native_window.c`）；02 `79c13cdb…`（2 文件 +5/−1）。MR 描述 PASTE 块：01 = 15 行/1193 字符；02 = 13 行/1191 字符（硬线 ≤30 行/≤1200 字符）。
- clang-format 工件：zip sha256 `d085e745e6f97da2bef61908571c45115566b32da3cc49b399197847de2aea38`，binary `22.1.0-rc3` sha256 `2388c1ca067480e10e631955db96bb52e10a9845980b85070f6fe54f96ab0d0d`。
- 外发次数：**0**。

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden

# 1) 现查在飞 MR/issue（只读；raw 落 out/atl-upstream-r109-20261215/）
timeout -k 10 300 python3 out/atl-upstream-r109-20261215/fetch_inflight.py

# 2) 全量 state=all 查重落盘（ATL + bionic）
timeout -k 10 300 python3 out/atl-upstream-r109-20261215/dedup_fetch.py

# 3) 干净树 apply-check（基 2db81583）
cd out/atl-upstream-r109-20261215/clean && git checkout -q --detach 2db81583224fa23503ef38ada9dcc25340a5652a
git apply --check -v /home/xuqianhui/y700-elden/patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/0001-*.patch
git apply --check -v /home/xuqianhui/y700-elden/patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/0001-*.patch

# 4) CI 同版本 clang-format（基线 + 打后全仓）
CF=/home/xuqianhui/y700-elden/out/atl-upstream-r109-20261215/clang-format/build/bin/clang-format
$CF --version && find src/ -type f -exec $CF -Werror --dry-run {} + ; echo rc=$?

# 5) 一键投递入口的 dry-run（不碰远端）
bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh
bash patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/SEND.sh
# 父会话复核后（真投递；本 lane 未跑）：
# bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh --yes
```
