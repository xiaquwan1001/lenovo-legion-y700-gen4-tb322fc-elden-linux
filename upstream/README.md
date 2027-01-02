# 上游跟踪

[跟踪清单](versions/upstream-watch.tsv) · [历史补丁基线](versions/upstream-patch-baseline.tsv) · [上游反馈](etiquette/SKILL.md) · [内核投稿](../kernel/upstream/README.md)

在仓根离线检查清单及 Git 已跟踪的下游补丁：

```sh
python3 upstream/scripts/upstream-watch.py --validate
python3 upstream/scripts/upstream-retire-check.py --check
```

[扫描器](scripts/upstream-watch.py)的 `--check` 会联网，退出 10 表示有上游变动，6 表示无有效样本。加 `--emit-tasks` 会建卡，`--dry-run` 只预览。无图形会话时 keyring 可能阻塞。

[周扫](scripts/upstream-watch-run.sh)还会做[退役检查](scripts/upstream-retire-check.py)并发送通知；`--dry-run` 不建卡、不发通知，结果在 `device/out/upstream-watch/`。退役检查退出 10 表示新增未登记件，`retirable` 只是提示。
