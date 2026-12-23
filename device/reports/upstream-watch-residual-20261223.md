# upstream-watch 残余收口报告（2026-12-23）

任务 `t-20261223-6dfacb`：收口 P3 遗留（fingerprint 漂移、close1 假绿、service 路径写死、lore/debian 只读 provider、docs/报告）。
依据 `.pi/plans/upstream-watch-residual-20261223/`（PLAN/gate/LANE + 7 腿）。禁止 commit/push、未发外信、未碰设备、未打印/落盘 token。

## 结论（数字）

| 项 | 结果 |
|---|---|
| 离线 selftest（黑洞代理） | `SELFTEST pass=13 fail=0` rc=0（新增 `fingerprint_normalization`/`lore_provider`/`debian_provider`） |
| retire selftest | `SELFTEST pass=10 fail=0` rc=0 |
| `--validate` | `VALIDATE OK rows=19 manifest=device/versions/upstream-watch.tsv` rc=0 |
| 真实只读扫描 `--check --json` | rc=10，`checked=16 actionable=4 error=0 skipped=3`；lore 项 `UNCHANGED`（线程 `msgs=14 latest=2026-12-22T12:44:26Z`）；`token_leaks=0` |
| 旧 gate `upstream-watch-20261223` | `SUMMARY pass=12 fail=0 skip=0` rc=0 |
| 旧 gate `upstream-watch-p3-20261223` | `SUMMARY pass=9 fail=0 skip=0` rc=0 |
| 新 gate `upstream-watch-residual-20261223` | `SUMMARY pass=7 fail=0 skip=0` rc=0（见下方实测） |
| `gateplan check .pi/plans/upstream-watch-residual-20261223` | `SUMMARY FAIL=0 WARN=0 LEGACY=0 OK=1` |
| close1 严格验收 | 真 taskboard 任务数 `12` 前后不变；3 个阴性对照（rc=1 / 坏 JSON / 缺 tasks 键）均显式非零 |

## 逐项改动

### 1) evidence_fingerprint 漂移归一

- 计数剔除正则覆盖：gitlab `（compare 得 N 个新提交）`、github `（N 个新提交）`、英文 `(N new commits)`；另剔除 `branch <name> head <sha>` 的 head sha（保留分支名）。
- 语义不变：分支名/状态/版本/标签等新事件仍换 key（selftest 断言新事件 hash 不同）。
- 实测：`fingerprint_normalization` 通过；独立 python 断言 3 组漂移变体同 key + branch 名变化换 key。

### 2) close1 类验收不得假绿

- 新 gate 的 `close1-dryrun-strict` 要求 taskboard 任务数必须是可解析数字；取不到（命令非零/坏 JSON/缺 `tasks` 键）立即非零 FAIL，不再 `NA` 与 `NA` 相等假绿。
- 阴性对照实测：假 taskboard `exit 1`、坏 JSON、`{}` 三例全部非零 FAIL；随后真实 `--emit-tasks --dry-run` rc=10，`tasks=12` 前后不变。
- 注：旧 P3 close1 腿位于 `.pi/plans/upstream-watch-p3-20261223/**`，不在本轮写面，保持原样（仍可通过旧 gate）；严格口径由新 residual gate 接管。

### 3) service 路径可移植

- `device/systemd-user/upstream-watch.service`：`WorkingDirectory=@REPO@`、`ExecStart=@REPO@/device/scripts/upstream-watch-run.sh`，移除写死 `%h/y700-elden`；`Environment=PATH=%h/...` 保持可移植 HOME 推导。
- `device/scripts/upstream-watch-install-units.sh`：安装时按脚本实际所在仓路径渲染 `@REPO@`，安装后 `cmp` 与渲染结果逐字节比对；实测 rc=0，已安装 unit 与渲染模板一致，`ExecStart=/home/xuqianhui/y700-elden/device/scripts/upstream-watch-run.sh`，timer `is-enabled=enabled`，next `2026-12-28 08:37 CST`。
- 旧 gate `close3_timer_installed`/`close4_service_path`/`e1_units_static` 均仍 PASS。

### 4) lore / debian 只读 provider

- `lore`：只读 `https://<host>/<list>/<mid>/t.atom`（public-inbox Atom），UA `upstream-watch/1.0`（实测默认 UA 403、该 UA 200）；解析线程 entry 数/最新 `updated`；`watch_refs=mid:<message-id>`。`local_baseline` 可解析为 ISO 时间时最新晚于基线 ⇒ ACTIONABLE，否则仅确认可达并给 UNCHANGED（证据含 `msgs=`/`latest=`）。
- `debian`：只读 `https://sources.debian.org/api/src/<pkg>/`；取 versions 的最高上游版本核与 `local_baseline` 比较：`>` 基线 ⇒ ACTIONABLE，否则 UNCHANGED。
- 失败语义：网络错误/404/空 versions/空 Atom/坏 Atom/坏 JSON/坏 mid/坏包名均 ⇒ `ERROR`（network/parse/notfound），rc=3；不静默判绿、不记 skipped。manual 仍显式 skipped（全 manual rc=6）。
- 约束：沿用 `_http_get`/`_http_get_text` 单请求 timeout=8s、最多重试 1 次；`gitlab.gnome.org` 直连约定（pitfalls #866）未改；token 经统一 redact，真实扫描 `token_leaks=0`。
- 离线夹具：lore 成功（UNCHANGED/ACTIONABLE）、网络失败、空线程、坏 Atom、空白、404、坏 mid；debian 成功（ACTIONABLE/UNCHANGED）、网络失败、空 versions、坏 versions/缺字段/非对象、坏 JSON 全部覆盖。
- 真实网络实测：lore 线程 200，`msgs=14`；`curl sources.debian.org/api/src/phosh/` 实测 200（manifest 当前无 debian 行，真实扫描未触发 debian 路径，仅夹具覆盖 ⇒ 记为已实测接口、未上真实清单）。

### 5) docs / 报告

- `device/docs/UPSTREAM-WATCH/README.md`：更新 provider 覆盖（lore/debian 实现与失败语义）、fingerprint 归一、service `@REPO@` 渲染、P3 残余已收口。
- 本报告：无 TTL front-matter；`device/versions/upstream-watch.tsv` 未改动（19 行保持）。

## 残余 / 未证实

- 真实 `debian` 行未入清单：接口实测 200，但扫描器 debian 分支仅由离线夹具验证（未上真实清单）。
- lore 现有行的 `local_baseline=sound-for-7.5@f8943fa` 非时间格式 ⇒ 当前 lore 行为「活体可达 + 线程 msgs/latest」UNCHANGED；若需按回复时刻触发 ACTIONABLE，需把基线改为 ISO 时间（未改清单，避免扩大写面）。
- lore 在并发请求下曾观测一次瞬时 403（随后重试 200）；`_http_get_text` 已对 403/429 重试 1 次后记 network。
- timer 首次真实触发仍为未来时间（next 2026-12-28 08:37 CST），`Persistent=true` 真实补跑未上机。
- 旧 P3 close1 腿的 `NA` 退化路径仍在（写面外），严格版仅在新 residual gate。
