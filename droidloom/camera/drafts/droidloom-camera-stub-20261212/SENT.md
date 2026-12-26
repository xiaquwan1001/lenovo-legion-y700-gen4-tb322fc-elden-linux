# SENT —— droidloom issue #119 评论（投递台账）

| 项 | 值 |
|---|---|
| 投递日期时间（UTC） | 2026-12-12T09:35:14Z（评论 `created_at`）；本地发出 2026-12-12T17:35:14+08:00 |
| 目标 | `denialwm/droidloom` issue **#119** `[Feature Request] Support Host Camera Forwarding on Desktop Linux` |
| comment id | **7649240748** |
| comment URL | https://github.com/denialwm/droidloom/issues/119#issuecomment-7649240748 |
| 账号 | `xiaquwan1001`（`author_association: NONE`） |
| 正文 sha256（发出原件） | `8c78b5e5c42ad801f22f7ad943ee47c24800f89c1a04d1c2b96f076726417f37`（2210 B，17 行） |
| 正文副本 | `out/droidloom-119/comment-body.txt`（`out/` 不入库） |
| 回读命令 | `gh api repos/denialwm/droidloom/issues/comments/7649240748 --jq .body` |
| 回读结论 | **实质逐字一致**：`diff -u` 仅 1 处尾部空行（回读多一个换行，服务端存储/`jq` 输出所致）；`strip()` 后 byte-identical，`len` 2210 → 2211 全是该换行 |
| 发前查重读数 | `state=OPEN`，`comments=0`（投递前二次复核同为 0；见 `reports/droidloom-119-comment-r89-20261212.md` §1） |

## AI 披露行（正文末行原文）

```
Note: this experiment was carried out by me with AI assistance; the measurements above are mine and reproducible.
```

## 来源

- 草稿：`patches-userland/droidloom-camera-stub-20261212/UPSTREAM-NOTE.md`（两条 `---` 之间英文段）
- 测量：`reports/h49-h50-land-r88-20261212.md`（0→1 实测、三态对照、`RETRIES=30×2s`、policy 只授权 uid 1001）
- 判词：`reports/droidloom-cam-sensor-feasibility-r87-20261212.md` §2.1
- 报告：`reports/droidloom-119-comment-r89-20261212.md`

## 备注

- 抽正文时只做了首尾空行裁剪（`s.strip('\n') + '\n'`），**措辞零改动**。
- 投递后仅把草稿头部状态块改为「已投递」并指向本台账（文件头 `>` 引用区）；正文段零改动，重新抽取后 sha256 仍为 `8c78b5e5…7f37`（已复核）。
- 正文中承诺「如需要可给出 stub 与 D-Bus policy 原文」——若 maintainer 回帖索取，属下一轮需批准的动作，本轮不发件。
