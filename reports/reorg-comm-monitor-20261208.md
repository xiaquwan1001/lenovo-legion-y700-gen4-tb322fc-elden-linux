# D10 通信巡检机械化 — 交付进度（2026-12-08）

> 任务 = 把 r47 六面巡检从「每轮现编 jq/curl」变成可复跑的 `scripts/comm-monitor.py`（只读，不发信/不碰设备）。
> 纪律照 PITFALLS #864 + `.pi/ORCHESTRATION.md` §9.5：**每写完一个 collector 立刻追加本节**，不攒到最后。
> 交付物（只新建）：`scripts/comm-monitor.py`、`versions/lore-watch.tsv`、本文件。

## 进度

1. **骨架 + 面 1 mail（已完成，已实跑）**
   - `mailctl.py --json inbox …` 取三箱清单（复用，不重写 IMAP 搜索）；`--json` 必须放在子命令**前**（踩到一次：`unrecognized arguments: --json`）。
   - 坑：mailctl 的 `date` 是 `Date:` 头原文（RFC 2822），不是 ISO ⇒ 用 `email.utils.parsedate_to_datetime` 解析；用 `parse_iso` 会把 162 行全判成「无日期」。
   - To/Cc 补取：mailctl 的 JSON 只有 DATE/FROM/SUBJECT/MESSAGE-ID 四头，**没有 To/Cc** ⇒ 用 mailctl 的 `get_pw_ustc()` 另开一条 IMAP（`HEADER.FIELDS (TO CC)`，一次 FETCH 批量）补列，不重写登录逻辑。
   - 实跑（`--since 2026-12-07T04:10:19Z`，2026-12-08 现查）：`rows_total=162`、`window_count=81`（INBOX 73 / Junk 4 / Sent 4）、`actionable` 含 Zeknes aw86927 回信与两封 linux-fsdevel 订阅回执，墙钟 ≈0.9 s（含 IMAP 批量取头）。
2. **面 2/3/4 gitlab / salsa / forge（已完成，已实跑）**
   - 通用件：`_gitlab_group`（组级 `updated_after`，issues+MRs）+ `_gitlab_objects`（**列表端点** `?iids[]=<iid>`）；`_finish_status` 按「失败数 vs 子查询数」给 ok/partial/error。
   - token 查找顺序 = 环境变量 → `~/.config/pi-auto/tokens.env` → `secret-tool lookup host <host>`；GNOME/salsa/gitlab.com/GitHub 各有 key（`GITLAB_TOKEN_GNOME` / `_SALSA` / `_COM` / `GH_TOKEN`）。
   - **口径更正（本轮实测，重要）**：r47 §2-(a) 把「`!2018` 判成 `discussions_not_resolved` + `head_pipeline=null`」归因于**匿名读**，实际轴是**列表端点 vs 单端点**。同一 token（`/user` 200，`user.id=176517`）A/B：
     `merge_requests?iids[]=2018` ⇒ `discussions_not_resolved` / `blocking=False` / `head_pipeline=null`；
     `merge_requests/2018` ⇒ `mergeable` / `blocking=True` / `head_pipeline=1160461`。
     两者 `updated_at` 同为 `2026-12-07T03:51:13.524Z`（不是状态变化）⇒ 列表端点的可合性字段**不可信**。
     处理：列表端点仍按任务书拿身份字段，MR 再补一次单端点存 `merge_status_single` + `endpoint_conflict`（单端点 406 时只记错误、不算该面失败）。
   - 实跑（`--since 2026-12-07T04:10:19Z`）：gitlab 14.9 s、salsa 4.7 s、forge 8.0 s，三面 `status=ok`、`changed=[]`（与 r47「窗内零增量」一致）；9 个 GNOME 对象、3 个 salsa 对象、3+2 个 forge 对象全部取到。
3. **面 5 lore + 面 6 botreview + 报告骨架 + `--selftest`（已完成）**
   - `versions/lore-watch.tsv`：7 行（表头 `name<TAB>msgid<TAB>last_bytes`），msgid 与字节数取自 r47 §1.7；7 条 msgid 现网复测逐字命中 r47 的 `23 527 / 11 802 / 14 092 / 8 079 / 11 276 / 135 325 / 5 628`。
   - lore collector：只看 `/t.mbox.gz` 的 `len(body)`，`delta>0 ⇒ new`、`delta<0 ⇒ shrunk`；http≠200 计入该面 errors。
   - botreview collector：默认 `--offline`（读 `~/.cache/bot-review-check`，0.8 s 复现 r47 的 `rc=3 / 129 条 / 未处理 3`）；`--botreview-net` 才联网（受 `--botreview-timeout` 默认 60 s 限制，冷扫 ≈4 min 会落 `status=error` 并给出「单跑 bot-review-check.py」的提示）；`rc` 原样带出，末行「小结：」解析成 `summary`。
   - `--report` 只写骨架：§0 六行读数表 + `## 1. 逐面原始字段`（每面一个 JSON 块，含 errors），**不写结论**。
   - `--selftest`（离线，临时 fixture 目录，0.3 s）：6 条断言 + 2 条阴性对照 —— `lore last_bytes` 观察值 +7 ⇒ `new_items=['wcn7861-v2'] / delta=7`；某面 fixture 置 `{"status":"error"}` ⇒ **rc 仍 0**、只污染该面。**8/8 通过。**
4. **踩坑并修掉：bot-review 面会写仓内台账（已回滚）**
   - 首跑后 `git status` 出现 `M versions/bot-review-sent-mids.tsv`：`bot-review-check.py` 会把「取不到线程」的归属结果**追加**进 `--sent-mids`（默认 `versions/bot-review-sent-mids.tsv`），r47 的「未改任何文件」在离线/空缓存路径下并不自动成立。
   - 处置：`git checkout -- versions/bot-review-sent-mids.tsv` 回滚；collector 改成把该台账**拷到临时目录**再传 `--sent-mids`，跑完 `shutil.rmtree`。复跑后 `git status` 该文件干净（读数不变：`rc=3 / 129 条 / 未处理 3`）。

## 验收读数（2026-12-07T09:0xZ 现跑）

| 项 | 命令 | 读数 |
|---|---|---|
| 自检 | `python3 scripts/comm-monitor.py --selftest` | **8/8 PASS，rc=0**（6 断言 + 2 阴性对照；0.3 s，全程离线临时 fixture） |
| 真网络单跑墙钟 | `python3 scripts/comm-monitor.py --since 2026-12-07T04:10:19Z --json` | **40.3 s**（< 180 s 预算），rc=0，六面 status = `ok/ok/ok/ok/ok/attention` |
| JSON 合法 | 同上 `\| head -c 400` | 合法 JSON 开头（`tool/since/generated_at/faces`），pipe rc=0 |
| 医生 | `scripts/check-doctor.sh --fast` | **`== 汇总: FAIL=0  WARN=2`**（两次连跑 WARN 在 2–6 之间浮动，全是存量「子门墙钟 > 5 s」并发告警 + 一条 `wt/t84-rotation-suggest` 表漂移待重审；无新增 FAIL/WARN） |

单跑算术（本轮现查）：mail `rows_total=167 / window=86`（INBOX 78 / Junk 4 / Sent 4）、`actionable` 7；GNOME 9 对象 `changed=[]`；salsa 3 对象 `changed=[]`；forge 3+2 对象 `changed=[]`；lore 7 线程 `new_items=[]`；botreview `rc=3 / 129 条 / 未处理 3`（与 r47 逐字相同，读的是同一份缓存）。

## 残余项（需派单方决定，本轮未动）

- **`scripts/README.md` 索引未含新脚本 ⇒ 全量医生 §24 会红**：`scripts/check-doctor.sh --only 24` = `FAIL=2`（`scripts/README.md 过期（rc=1）` + 其「反作弊②收尾」被同一原因带红）。`--fast` 档不含 §24，故本轮验收 `FAIL=0` 成立。
  修法（本轮**未执行**，因任务书禁改其它文件）：`python3 scripts/gen-scripts-index.py`（会重写 `scripts/README.md` + `versions/scripts-inventory.tsv`），或在台账里显式登记 `comm-monitor.py` 为「一次性/巡检」类。**这是新脚本入库的必做收尾，不是本脚本缺陷。**
