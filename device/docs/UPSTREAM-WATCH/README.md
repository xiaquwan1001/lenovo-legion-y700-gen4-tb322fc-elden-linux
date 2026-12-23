---
status: active
verified_at: 2026-12-23
review_after: 2027-01-22
source_commit: d9b4781fac
---
# UPSTREAM-WATCH — 上游修复跟进与下游退役闭环

跟踪对象与下游 artifact 的唯一清单，确定性只读扫描上游状态，退役检查用棘轮防新增未登记下游补丁。
设计判据见 `device/drafts/upstream-watch-20261223/DESIGN.md`。

## 文件

| 文件 | 作用 |
|---|---|
| `device/versions/upstream-watch.tsv` | 唯一申明式清单（13 列 TSV，表头固定：`id topic component local_baseline provider upstream_project watch_refs watch_paths local_artifacts state retire_when review_after notes`） |
| `device/scripts/upstream-watch.py` | 只读扫描器 + schema 校验 + 离线 selftest |
| `device/versions/upstream-patch-baseline.tsv` | 旧存量白名单冻结基线（696 条，2026-12-23），由 `*/patches/**`、`*/drafts/**` 生成 |
| `device/scripts/upstream-retire-check.py` | 退役棘轮：新增未登记下游件判红；报 `registered/unregistered/retirable` |

## 用法

### upstream-watch.py

```sh
python3 device/scripts/upstream-watch.py --validate                  # 离线 schema 校验，rc 0/2
python3 device/scripts/upstream-watch.py --check [--json]            # 只读扫描，rc 0/10/2/3/4/6
python3 device/scripts/upstream-watch.py --check --only-topic phosh  # 按 topic 过滤
python3 device/scripts/upstream-watch.py --selftest                  # 纯离线，rc 0（黑洞代理下仍 0）
```

`--check` 退出码：`0` 无 actionable｜`10` 有 actionable（不是错误）｜`2` 用法/清单校验错｜`3` 网络/provider 不可达｜`4` 凭据缺失或认证失败｜`6` SKIP（空清单/全 manual，不得当绿）。

- provider：`gitlab`（只读 API）、`github`（可选）；`lore`/`debian`/`manual` 目前记 skipped，不记 error。
- `--json` 输出含 `checked`/`actionable`/`error`/`skipped` 与逐项 `items`。
- 凭据只读来源：先环境变量，再 `~/.config/pi-auto/tokens.env`（`GITLAB_TOKEN_GNOME`/`GITLAB_TOKEN_FREEDESKTOP`/`GITLAB_TOKEN`/`GH_TOKEN`）；**禁止 keyring**（无图形会话会锁死），不打印/不落盘 token。

### upstream-retire-check.py

```sh
python3 device/scripts/upstream-retire-check.py --check \
  --manifest device/versions/upstream-watch.tsv \
  --baseline device/versions/upstream-patch-baseline.tsv
python3 device/scripts/upstream-retire-check.py --selftest   # 纯离线
```

`--check` 退出码：`0` 无未登记下游件（`retirable` 只提示）｜`10` 有未登记下游件（红）｜`2` 用法/输入坏｜`6` 空输入 SKIP。
输出计数行：`registered=<n> unregistered=<n> retirable=<n>`。
`registered` = baseline ∪ manifest `local_artifacts` 覆盖的当前件数（非「清单登记数」）；`retirable` 含 `state=retired` 的已归档行，仅提示不红。
规则：旧存量只减不增；当前集合 = `git ls-files` 被跟踪件，新增 `*/patches/**`、`*/drafts/**` 须先 `git add` 才进入棘轮检查；
新增件必须在 `upstream-watch.tsv` 的 `local_artifacts` 登记（`state=temporary` 还须同时有 `retire_when` 与 `review_after`）。

## 清单字段约束

- `id` 唯一且匹配 `[a-z0-9][a-z0-9._-]*`；`topic ∈ kernel/phosh/ime/atl/droidloom/waydroid/gaming/device`；
  `provider ∈ gitlab/github/lore/debian/manual`；`state ∈ watch/upstream-pending/temporary/device-only/retired`。
- `state=temporary` 必须同时有 `retire_when`（可机检条件，如 `phosh>=0.60`）与 `review_after`（`YYYY-MM-DD`）。
- `watch_refs` 逗号分隔 `issue#`/`mr!`/`commit:`/`release:`/`branch:`（lore 行用 `mid:<message-id>`）；
  `notes` 写仓内证据文件路径，不写凭据/长文。

## 待办

- **P3 尚未实现**：定时扫描（systemd user timer / pi-auto 入口）、taskboard `--key` 幂等自动建单、mailbox 摘要通知，留待下一轮。
- `lore`/`debian` provider 目前只做 schema 占位（显式 skipped），网络实现留待 P3。
