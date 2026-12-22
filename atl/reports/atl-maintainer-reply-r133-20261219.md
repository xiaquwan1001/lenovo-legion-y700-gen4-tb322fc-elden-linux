# ATL 维护者评审回复处理（r133，2026-12-19）

> 触发：Mis012 2026-12-18 在 `!373 / !374 / !375 / !377` 上回复；julianwi 在 `!373` 给了一条代码简化建议。
> 处理：接受简化、全部开放 MR 重写 commit message（Linux 上游标准 + 本仓 `msg-style-check.py` GREEN）、`!377` 认账关闭。
> 原始工作树：源仓设备私仓 `out/atl-reply-20261218/`（clone = `work/`，补丁 = `patches/`，探针重跑 = `mediacodec/`）。

## 1 维护者回复（原文摘要）

| MR | 人 | 回复 |
|---|---|---|
| !373 | julianwi / Mis012 | 建议 `buffer.limit(offset + size); buffer.position(offset);`；Mis012「Looks technically correct」 |
| !374 | Mis012 | `overly verbose commit message just for adding two stubs` |
| !375 | Mis012 | `again, overly verbose commit message, also commit messages must be fully human-written` |
| !377 | Mis012 | `this is a dangerous thing to allow an app to do … what app needs this?` |

## 2 动作与回读

| MR | 旧 sha | 新 sha | 动作 | CI（fork project 89936235） | 结果 |
|---|---|---|---|---|---|
| !373 | `53bfa02c` | `c123b762` | 接受简化（3 行→2 行）+ 重写 message | `3221264655` success | opened / mergeable |
| !374 | `a8d32560` | `df703178` | 只重写 message（tree 0 行差异） | `3221265018` success | opened / mergeable |
| !375 | `10ac6a43` | `e3c7efba` | 只重写 message（tree 0 行差异） | `3221265735` success | opened / mergeable |
| !376 | `79b5042c` | `184d2a7a` | 主动重写 message（tree 0 行差异） | `3221266269` success | opened / conflicts=false |
| !368 | `403c0cfb` | `a8abcf5d` | rebase 到 upstream `2db81583`（解 `need_rebase`）+ 重写两枚 message | `3221266881` success | opened / conflicts=false |
| !369 | `0763f77b` | `e1de0b74` | rebase 到 upstream `2db81583`（解 `need_rebase`）+ 重写 message | `3221267313` success | opened / conflicts=false |
| !377 | `622c951c` | — | 回帖认账 + **close**（note `4526599132`） | — | closed |

- 回帖：`!373` note `4526598676`、`!374` `4526598856`、`!375` `4526599062`、`!377` `4526599132`（均短句，无客套）。
- `!368/!369/!376` 无新评论（只推分支，不刷评论）。
- 上游 master 现查仍 `2db81583224fa23503ef38ada9dcc25340a5652a`（未漂移）。
- 补丁文件已同步回 `patches-userland/`；`msg-style-check.py` 6 件全 **GREEN**（正文 4–7 行，最长 72 列）。

## 3 !373 简化后的重测（单变量，只换 api-impl.jar）

- 构建：`out/atl-r96` 树里按简化版改 `MediaCodec.java` → `slots run … ninja -C build api-impl.jar`，新 jar sha `80ff82d3…`；
  构建后已还原 `MediaCodec.java` 备份。
- 前缀：`out/atl-reply-20261218/mediacodec/prefix`（从 `out/atl-offset-size-20261214/prefix` 整树复制，只换 jar）。
- 判据：`atl-func-mediacodec.sh --run --arms aosp` → **PASS/decode-ok**，`first_frame_ms=7`，`colors=3030`（空白基线 67），APK sha `554af5a3…`。
- 证据：`out/atl-reply-20261218/mediacodec/run-aosp/verdict.txt`。

## 4 !377 关闭口径

无真实 App 需求：r109 是因为能力矩阵里剪贴板读半边是桩，自写探针做写→读回环。该读路径绕过 Android 10+ 的前台/IME 限制与 Android 12+ 粘贴提示，
且在主线程跑嵌套 2 s `GMainLoop`；维护者质疑成立 ⇒ 关闭，补丁留本地，若将来有真实 App 需求再按 AOSP 门控提。

## 5 规则更新（写入 `TASKS/next/T109.md`）

1. commit message 按 Linux 上游标准：subject + ≤2 短段（≤20 行、≤75 列），只答「问题/修法/取舍」；不贴测量表、不写 AI trailer；
   AI 披露与可复现证据留在 MR 描述。推前过 `msg-style-check.py`（GREEN）。
2. 不再以「填能力矩阵」为理由提 MR：候选须有真实 APK 卡点 + 前后判据。
3. 安全敏感面（剪贴板/权限/文件系统越权等）若未按 AOSP 语义做门控，不提上游。
