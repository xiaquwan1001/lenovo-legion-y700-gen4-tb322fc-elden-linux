---
status: active
verified_at: 2026-12-23
review_after: 2027-01-22
source_commit: 960f89d7f5
---
# UPSTREAM-WATCH — 上游修复跟进与下游退役闭环

跟踪对象与下游 artifact 的唯一清单，确定性只读扫描上游状态，退役检查用棘轮防新增未登记下游补丁。
设计判据见 `device/drafts/upstream-watch-20261223/DESIGN.md`。

## 文件

| 文件 | 作用 |
|---|---|
| `device/versions/upstream-watch.tsv` | 唯一申明式清单（13 列 TSV，表头固定：`id topic component local_baseline provider upstream_project watch_refs watch_paths local_artifacts state retire_when review_after notes`） |
| `device/scripts/upstream-watch.py` | 只读扫描器 + schema 校验 + 幂等建单（`--emit-tasks`/`--dry-run`）+ 离线 selftest |
| `device/versions/upstream-patch-baseline.tsv` | 旧存量白名单冻结基线（696 条，2026-12-23），由 `*/patches/**`、`*/drafts/**` 生成 |
| `device/scripts/upstream-retire-check.py` | 退役棘轮：新增未登记下游件判红；报 `registered/unregistered/retirable`；可用 `--scan-json` 联动扫描结果 |
| `device/scripts/upstream-watch-run.sh` | 周扫 wrapper：watch → retire `--scan-json` → mailbox 摘要；`--dry-run`/`--no-mailbox` 控副作用 |
| `device/scripts/upstream-watch-install-units.sh` | 幂等安装/启用 user 级 systemd timer（不碰系统级单元） |
| `device/systemd-user/upstream-watch.service` / `.timer` | systemd user 单元（周扫 `OnCalendar=Mon 08:30`） |

## 用法

### upstream-watch.py

```sh
python3 device/scripts/upstream-watch.py --validate                  # 离线 schema 校验，rc 0/2
python3 device/scripts/upstream-watch.py --check [--json]            # 只读扫描，rc 0/10/2/3/4/6
python3 device/scripts/upstream-watch.py --check --only-topic phosh  # 按 topic 过滤
python3 device/scripts/upstream-watch.py --check --emit-tasks --dry-run  # 只打印 taskboard create 命令，不真建单
python3 device/scripts/upstream-watch.py --check --emit-tasks        # 对 ACTIONABLE 幂等建草稿单
python3 device/scripts/upstream-watch.py --selftest                  # 纯离线，rc 0（黑洞代理下仍 0）
```

`--check` 退出码：`0` 无 actionable｜`10` 有 actionable（不是错误）｜`2` 用法/清单校验错｜`3` 网络/provider 不可达｜`4` 凭据缺失或认证失败｜`6` SKIP（空清单/全 manual，不得当绿）。

- provider：`gitlab`（只读 API）、`github`（可选）；`lore`/`debian`/`manual` 目前记 skipped，不记 error。
- `--json` 输出含 `checked`/`actionable`/`error`/`skipped` 与逐项 `items`。
- `--emit-tasks`：对每个 ACTIONABLE 调 `taskboard create <title> --cwd <repo> --draft --key upstream-watch:<id>:<fingerprint> ...`；
  fingerprint 由 id + 排序后的证据键/状态稳定哈希得出，同一事件重复扫描 key 相同 ⇒ 靠 taskboard `--key` 幂等，不建重复单；
  真实执行失败（非零/超时）⇒ rc=3，不静默吞掉。
- `--dry-run`：配合 `--emit-tasks` 时只打印命令文本，不执行 taskboard、不产生副作用。
- 凭据只读来源：先环境变量，再 `~/.config/pi-auto/tokens.env`（`GITLAB_TOKEN_GNOME`/`GITLAB_TOKEN_FREEDESKTOP`/`GITLAB_TOKEN`/`GH_TOKEN`）；**禁止 keyring**（无图形会话会锁死），不打印/不落盘凭据。

### upstream-watch-run.sh（周扫 wrapper）

```sh
device/scripts/upstream-watch-run.sh                   # 正式周扫：扫描+建单 → retire → mailbox 摘要
device/scripts/upstream-watch-run.sh --dry-run         # 不真建单、不发 mailbox（retire 仍只读）
device/scripts/upstream-watch-run.sh --no-mailbox      # 跳过 mailbox 摘要
```

流程与落盘：
1. 跑 `upstream-watch.py --manifest device/versions/upstream-watch.tsv --check --json --emit-tasks`（`--dry-run` 时加 `--dry-run`），
   扫描 JSON 落 `device/out/upstream-watch/last.json`（`device/out/` 已在 `.gitignore`），原始 stdout/stderr 同目录留档。
2. 跑 `upstream-retire-check.py --check --scan-json device/out/upstream-watch/last.json`，把扫描里 ACTIONABLE 且
   `state∈(upstream-pending,temporary)` 的项计入 `retirable`。
3. 有 ACTIONABLE 且非 `--dry-run`/`--no-mailbox` 时执行 `mailbox-send --all --from upstream-watch "<短摘要>"`；
   发送失败只打印 `WARN`，不改扫描/退役结论。
4. 输出一行汇总：`SUMMARY rc_scan=<n> actionable=<n> checked=<n> error=<n> rc_retire=<n> emitted=<...>`。

退出码：`0` scan rc∈{0,10} 且 retire rc=0｜`2/3/4/6` scan rc 原样返回（SKIP 6 不当绿）｜`1` retire rc=10（有未登记下游件）｜其它错误非零原样返回。

### systemd user timer（周期周扫）

```sh
device/scripts/upstream-watch-install-units.sh   # 幂等：拷 unit → daemon-reload → enable --now timer
systemctl --user list-timers --all | grep upstream-watch.timer
systemctl --user start upstream-watch.service    # 需要立即扫一次时手动触发
```

- 周期：`OnCalendar=Mon 08:30`（`Persistent=true`，`RandomizedDelaySec=600` 抖动）；
- service：`Type=oneshot`，`ExecStart=%h/y700-elden/device/scripts/upstream-watch-run.sh`，`TimeoutStartSec=300`；
- 只安装到 `~/.config/systemd/user/`，不动 `/etc/systemd/system`，无需图形会话。

### upstream-retire-check.py

```sh
python3 device/scripts/upstream-retire-check.py --check \
  --manifest device/versions/upstream-watch.tsv \
  --baseline device/versions/upstream-patch-baseline.tsv \
  [--scan-json device/out/upstream-watch/last.json]
python3 device/scripts/upstream-retire-check.py --selftest   # 纯离线
```

`--check` 退出码：`0` 无未登记下游件（`retirable` 只提示）｜`10` 有未登记下游件（红）｜`2` 用法/输入坏｜`6` 空输入 SKIP。
输出计数行：`registered=<n> unregistered=<n> retirable=<n>`。
`registered` = baseline ∪ manifest `local_artifacts` 覆盖的当前件数（非「清单登记数」）；`retirable` 含 `state=retired` 的已归档行与
`--scan-json` 里 ACTIONABLE 的 `upstream-pending`/`temporary` 行，仅提示不红。
规则：旧存量只减不增；当前集合 = `git ls-files` 被跟踪件，新增 `*/patches/**`、`*/drafts/**` 须先 `git add` 才进入棘轮检查；
新增件必须在 `upstream-watch.tsv` 的 `local_artifacts` 登记（`state=temporary` 还须同时有 `retire_when` 与 `review_after`）。

## 清单字段约束

- `id` 唯一且匹配 `[a-z0-9][a-z0-9._-]*`；`topic ∈ kernel/phosh/ime/atl/droidloom/waydroid/gaming/device`；
  `provider ∈ gitlab/github/lore/debian/manual`；`state ∈ watch/upstream-pending/temporary/device-only/retired`。
- `state=temporary` 必须同时有 `retire_when`（可机检条件，如 `phosh>=0.60`）与 `review_after`（`YYYY-MM-DD`）。
- `watch_refs` 逗号分隔 `issue#`/`mr!`/`commit:`/`release:`/`branch:`（lore 行用 `mid:<message-id>`）；
  `notes` 写仓内证据文件路径，不写凭据/长文。

## P3 状态与待办

- **P3 已实现**：`--emit-tasks`/`--dry-run` 幂等建单、周扫 wrapper（`upstream-watch-run.sh`，watch → retire `--scan-json` → mailbox-send 摘要；摘要同时落 `device/out/upstream-watch/mailbox-last.txt`，无在线会话时不丢）、
  systemd user timer/service 与幂等安装脚本（`upstream-watch-install-units.sh`）；周期 `OnCalendar=Mon 08:30`；service 显式 `Environment=PATH=%h/.pi/agent/bin:...`（保 taskboard/mailbox-send 可解析）。
- `lore`/`debian` provider 目前只做 schema 占位（显式 skipped），网络实现仍留待后续。
