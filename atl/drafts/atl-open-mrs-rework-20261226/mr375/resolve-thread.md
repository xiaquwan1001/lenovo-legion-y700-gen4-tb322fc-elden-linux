# !375 线程处理（待放行）

线程现状（2026-12-26 只读快照 `evidence/mr375-discussions.json`）：

| discussion id | notes | 内容 | 状态 |
|---|---|---|---|
| `77d57c9d93f1c0ebf8c1cb9f5cfe08207e8b6b9b` | `4521436271`（Mis012：`again, overly verbose commit message, also commit messages must be fully human-written`）、`4521535982`（我方 ack） | 维护者口径线程 | resolvable / resolved=false |

顺序：**先由作者人工逐字确认 commit message（`COMMIT-MESSAGE.txt` 仅为建议稿）→ force-push → 回帖 → resolve**。
回帖草稿见 `thread-reply.md`（若作者重写了文案，回帖里的描述要对应改）。

resolve API（**未执行**，待放行）：

```bash
set -a; . ~/.config/pi-auto/tokens.env; set +a
curl -sS -X PUT -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" \
  "https://gitlab.com/api/v4/projects/23475119/merge_requests/375/discussions/77d57c9d93f1c0ebf8c1cb9f5cfe08207e8b6b9b?resolved=true" \
  | jq '.id, .notes[0].resolved'
```

回帖 API（若发，见 `OUTBOUND-COMMANDS.md`）：`POST .../discussions/77d57c9d.../notes`。
