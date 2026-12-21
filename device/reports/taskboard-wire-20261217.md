# pi-taskboard 接线（y700-elden，2026-12-17）

> 来自 mailbox 任务「接入新的 pi-taskboard 机械任务板插件」；只改本项目，未关闭既有调度路径，未改全局 allowlist。

## 0 结论

| 项 | 读数 |
|---|---|
| board key | `y700-elden-bfe91ed6`（`boardForCwd(realpath)` 派生：`y700-elden-` + sha256 前 8 位） |
| 指针文件 | `/home/xuqianhui/y700-elden/.pi/taskboard-pointer.md`（生成块，674 B） |
| board config | `enabled=1`、`max_parallel=2`、`pointer_file` 指向上述路径 |
| allowlist（`~/.pi/agent/state/auto/takeover/allow.json`） | **未改动**：本项目 `/home/xuqianhui/y700-elden` 本来就 `enabled:true`（lobcorp-remake-rs 亦未动） |
| 收尾接线 | `scripts/close-txn.sh` 的 `gens` 步增加 `taskboard index --file .pi/taskboard-pointer.md --check`（漂移 rc=1 ⇒ `taskboard-pointer=STALE`；缺 taskboard 或缺指针文件则跳过） |
| 文档入口 | `AGENTS.md` 顶部新增 taskboard 入口段（命令 / 指针 / 「同一工作不双写」/ allowlist 状态） |
| 试点 task | `t-20261217-d3bcfe`（ATL !368–!377 维护者回复现查 r129） |

## 1 修改文件（绝对路径）

- `/home/xuqianhui/y700-elden/AGENTS.md`（+taskboard 入口段）
- `/home/xuqianhui/y700-elden/scripts/close-txn.sh`（`step_gens` 加 taskboard pointer 检查）
- `/home/xuqianhui/y700-elden/.pi/taskboard-pointer.md`（生成块，自动刷新）
- `/home/xuqianhui/y700-elden/reports/taskboard-wire-20261217.md`（本报告）
- 板状态 DB（宿主机，不在仓库）：`~/.pi/agent/state/taskboard/board.db`

## 2 试点闭环（命令数字）

| 步 | 命令 | 读数 |
|---|---|---|
| create | `taskboard create "ATL !368–!377 维护者回复现查（r129）" --cwd /home/xuqianhui/y700-elden --level p2 --spec ...` | id `t-20261217-d3bcfe`，state=todo，seq=28，board `y700-elden-bfe91ed6` |
| claim | `taskboard claim t-20261217-d3bcfe --ttl 30m` | state=doing，attempt=1，token 已发（不落盘明文） |
| progress | `taskboard progress … --percent 80 --note "API 现查完成：…"` | progress=80，progress_note 落行 |
| done | `taskboard done … --gate pass --summary … --evidence … --artifact …` | state=done，progress=100，version=3，finished_at `2026-12-17T13:11:24.707Z` |
| pointer 刷新 | `.pi/taskboard-pointer.md` | 含 `done=1` 与 `t-20261217-d3bcfe … done …` 行 |
| 漂移门正例 | `taskboard index --file .pi/taskboard-pointer.md --check` | `(no change)` **rc=0** |
| 漂移门阴性 | 拷贝加 1 行 DRIFT 后 `--check` | `pointer-drift: … out of date` **rc=1** |
| close-txn 接线 | `scripts/close-txn.sh --only gens --json` | detail 含 `taskboard-pointer=ok`（gens 步其它 STALE 为仓内既有/他 lane 派生件） |
| close-txn 自门 | `scripts/doctor/51-close-txn.sh` | 全绿（S1–S4 + X1–X3），其中 A3 `timeout -k` 15 处 |

## 3 未做 / 阻塞

- 未启用 pump 自动派发配置之外的动作：allowlist 已 enabled，未跑 `taskboard pump --once`（避免自动派发抢单）。
- 未改 `scripts/check-doctor.sh`/`versions/doctor-domains.tsv`（该两件当前有其它 lane 未提交改动，按「不碰别人正在改的文件」保留；taskboard pointer 门走 `close-txn` 收尾入口）。
- 仓内既有 `check-doctor --fast` FAIL=3 属其它 lane 未提交件：PITFALLS 索引漂移（`#944` 新文件）、layout 未登记 core 文件、`reports/phosh-gtk4-migration-route-20261217.md` 自称零外发但正文有实发痕迹；本 lane 未触碰。
