# stevia 正式 IME 设计草案 #57 增量发言与投前门禁报告（2026-12-22）

> 性质：按用户裁决 **D2=#57** 完成投前核对、门禁、实际发言与发后回读；并新增正式协议离线自检。
> 结论先行；全部数字为 2026-12-22 现查（UTC）。**未上机 / 需设备窗**；未运行 stevia C 代码。
> 注：仓库内 receipt 副本仅对外部后端路径做脱敏（保留 rc/counts/结果/draft_sha256）；工具 state 目录保留原始 receipt。

## §0 一页结论

| 项 | 结果 |
|---|---|
| 发言落点 | `World/Phosh/stevia#57`（open，`helpwanted`）**note `2973691`** |
| 时间 / URL | `2026-12-22T01:18:37.415Z`；<https://gitlab.gnome.org/World/Phosh/stevia/-/issues/57#note_2973691> |
| 长度 / 披露 | **12 行 / 737 字符**（含 `Assisted-by` 行；≤1200 字/30 行，回复硬线 22 行） |
| 发后回读 | POST 响应 body 与逐条 GET 回读均 `exact_equal=true`（737 字符，无截断） |
| #131 状态 | 严格未碰：`closed`（`closed_by=guidog`，`closed_at=2026-12-20T11:40:02.723Z`），未评论/未重开 |
| upstream-gate receipt | 发前 `rc=0` **PASS=19 WARN=1 FAIL=0 SKIP=1**；发后带 `--posted-body` `rc=0` **PASS=20 WARN=1 FAIL=0 SKIP=1**，U22 PASS；`record` 已记 |
| 全量查重最终数 | 9 组同义词 / `state=all` / 全历史 / issue+MR+分支：stevia 去重 **97**（issue 47=20 open/27 closed；MR 50=3 open/43 merged/4 closed）；邻仓 phoc **85**、phosh **291**、wayland-protocols **176**（相关命中 12/22/28） |
| 源码行号现查 | `main` 仍为 `2160702a0e47d7f1a2090071061ba2475e5bc297`（与草案基线同 sha）；**29/29** 引用存在、语义对应，仅 3 处端点偏移 1–3 行，无漂移 |
| 频次闸（手动 GitLab API） | `my_merged_total=1`（`!348`）、`prs_24h=0`、`prs_7d=1`（`!350`）、`comments_24h=0`、`comments_7d=10`；U12 PASS |
| 离线自检实数 | `--selftest`：**REQ 6/6 PASS、ROB 6/6 PASS、IDEMPOTENT PASS**（rc=0）；`--idempotent` 6/6 PASS；`--bad-injection` **6/6 必红**（rc=1 如期）；`--all` rc=0 |
| 未上机 | 当前环境无 `device-ctl`，**未上机 / 需设备窗**；离线自检是等价 mock，不是真机延迟测量 |

## §1 投前核对（现查）

### 1.1 目标与邻件状态

- `#57`：`opened`，`labels=[helpwanted]`，`assignees=[]`，`created_at=2025-05-02T19:50:05Z`，发前
  `user_notes_count=0`（仅 2 条系统 mention note：`2544509`、`2972010`）；发后 `user_notes_count=1`（我方 `2973691`）。
- `#131`：`closed`，`user_notes_count=2`（含我方 2026-12-20 note `2972063`），`updated_at=2026-12-20T12:50:35.939Z`；
  本轮无写入。
- 证据：`reports/artifacts/stevia-formal-ime-20261222/{issue-state-57-131.json,after-post-57.json,post-record.json,post-57-response.json}`。

### 1.2 全量查重（硬门）

- 证据 `dedup-stevia-57.json`（schema `upstream-gate/dedup/1`）与 `dedup-final-summary.json`：
  - 关键词 9 组：`completer, dbus, surrounding text, candidate, selection, preedit, chinese, cjk, input method`。
  - 范围：`state=all`、`all_time=true`、issues + merge_requests + branches（`branches_scanned=true`，仅有 `main`）。
  - stevia 去重命中 **97**：issue **47**（20 open / 27 closed）；MR **50**（3 open / 43 merged / 4 closed）。
  - 邻仓原始搜索总数：phoc **85**、phosh **291**、wayland-protocols **176**；相关命中 12/22/28，无同题新件。
  - 相关既有线：`#57`（目标）、`#131`（closed，pipe 选词）、`#74`（closed，ibus/fcitx5 中文）、
    `!343`（open，Fcitx5 backend）、`#108/#109`（中文补全/候选展开）、`#20/#23/#28/#29/#32/#38/#30/#48/#113/#119/#127`。
  - 结论：贴入 `#57`（`attach:https://gitlab.gnome.org/World/Phosh/stevia/-/work_items/57`），不开新 issue/MR。
- 残余漏项风险：GitLab `/search` 为关键词子串匹配，极端无关键词同义表述可能未命中；已用 9 组覆盖
  completer/dbus/surrounding text/candidate/selection/preedit/chinese/cjk/input method，并查 MR 面与邻仓。

### 1.3 DESIGN/PROTOCOL 源码引用漂移核对

- 现查 `git ls-remote https://gitlab.gnome.org/World/Phosh/stevia.git refs/heads/main`：
  `2160702a0e47d7f1a2090071061ba2475e5bc297`（浅克隆 HEAD 同 sha，2026-12-20T04:10:25Z），
  **与草案基线 `2160702a` 完全一致**；故无提交面漂移。
- 逐条核对（`source-refs-check.json`，29 处）：文件/行号全部存在，语义与 `DESIGN.md`/`PROTOCOL.md` 描述一致；
  例如 `pos-completer.c:453`=`pos_completer_add_preedit`、`:460`=KEY_BACKSPACE 分支、
  `pos-input-surface.c:458`=`"%s "`、`:619`=`feed_symbol`、`:2580`=purpose normal 门控、
  `pos-completer.h:44-88`=vtable、`pos-input-method.c:521/557`=send_string/delete_surrounding_text、
  `protocol/input-method-unstable-v2.xml:111-146`=surrounding_text、`gschema.xml:122-131`=Completers.Pipe。
- 轻微端点差异（无语义漂移）：`pos-input-surface.c:591-637` 实际函数为 **592-635**；
  `pos-completer-pipe.c:350-372` 起始 350 为空白，内容 **351-372**；
  `pos-input-surface.c:460` 为注释、`set_selected` 实际调用在 **461**。
- 结论：草案引用无需改写；正文仍有效。

### 1.4 频次闸（近 7d / 24h）

- 证据 `flood-stevia.json`（schema `upstream-gate/flood/1`）；因 `upstream-gate flood --forge gitlab`
  尚未接线（返回 2），按脚本结构手工用 GitLab API 现查：
  - `my_merged_total=1`（`!348` 2026-12-04 合并）。
  - `prs_24h=0`、`prs_7d=1`（`!350` 2026-12-15 创建，Draft）。
  - `comments_24h=0`、`comments_7d=10`：#131 两条（发布 + 接受回帖）、12-16 两条 MR 回复、
    12-15 六条 `!350` 评审线程。
  - 取数：`/projects/19269/events?after=2026-12-10&per_page=100` 单页 64 事件无截断；与 MR 作者列表交叉核对。
- 门禁判定：U12 PASS；残余风险：事件 API 不含隐藏/系统 note（人工评论计数不受影响）。

## §2 门禁与发言

- 草稿：`reports/artifacts/stevia-formal-ime-20261222/comment-57-body.txt`（12 行 / 737 字符；含披露行；
  无本地路径/裸 sha/时间戳/机型词；首句承接 #131 指路并指向 `#57` 草案；只问落点、请求-应答形状、是否要看 XML 与 DESIGN）。
- 发前门禁 receipt：`reports/artifacts/stevia-formal-ime-20261222/receipt-stevia-57-reply.json`
  （rc=0，PASS=19 WARN=1 FAIL=0 SKIP=1；WARN=U10 无 Signed-off-by；SKIP=U13 外部 `mail-style-audit.py` 缺失；
  `draft_sha256=1c64856eced3d186040708d941566cb4b3563e64c1e062e7dc131cc9aa5b5730`）。
- 发布：GitLab API `POST /projects/19269/issues/57/notes` ⇒ HTTP **201**，note **`2973691`**，
  author `xuqianhui1001`，`created_at=2026-12-22T01:18:37.415Z`；
  URL <https://gitlab.gnome.org/World/Phosh/stevia/-/issues/57#note_2973691>。
- 发后回读：POST 响应与逐条 `GET .../notes/2973691` 的 body 与草稿 **逐字相等**（`posted-body.txt`、
  `readback-body.txt`，均 737 字符）；发后带 `--posted-body` 门禁 receipt
  `receipt-stevia-57-reply-readback.json`（rc=0，PASS=20 WARN=1 FAIL=0 SKIP=1，U22 PASS）。
- 台账：`upstream-gate record` 已追加 `records.tsv`（URL 同上）。
- 红线：未发 #131、未开新 issue/MR、未 push 上游；评论不含机型/产品词。

## §3 正式协议离线自检（新增）

- 脚本：`scripts/stevia-formal-ime-proto-selftest.sh`（bash 包裹 Python 状态机 mock；
  **不启动 stevia、不连真 D-Bus、不碰设备**；模拟 PROTOCOL.md 的六方法与 serial/handled/a{sv} 语义）。
- 命令与实测：
  - `bash scripts/stevia-formal-ime-proto-selftest.sh --selftest` ⇒
    **REQ 6/6 PASS、ROB 6/6 PASS、IDEMPOTENT PASS**，`RESULT: PASS`，rc=0。
    六条必测：R1 空格选首选上屏（无尾空格）、R2 数字选词、R3 退格退音节、R4 点选无尾空格、
    R5 超时降级不丢键（含旧 serial 迟到丢弃 + 引擎恢复）、R6 畸形应答忽略（坏类型/控制字符/未知键/
    非法候选丢弃，坏 commit 不提交，恢复后仍可用）。
  - `--idempotent` ⇒ 两次运行结果一致 **6/6**，rc=0；两次 `--selftest` 外部 `diff` 无差异。
  - `--bad-injection` ⇒ 注入 6 类实现 bug（忽略 handled / 点选加尾空格 / 超时吞键 / 畸形 commit 直通等），
    **6/6 必红**，rc=1（当晚预期红）；`--all` 正例 PASS + 坏注入红，rc=0。
- 诚实边界：这是按协议文档做的等价模型自检，**不是 stevia C 代码单测、不是真 D-Bus 服务、不是真机**
  （`device-ctl` 不在当前环境，**未上机 / 需设备窗**）；每键 D-Bus 延迟（U1）仍无测量。

## §4 诚实边界与未证项

- U1 真机 D-Bus 往返延迟/连打手感：**未测**（未上机）。
- U2 外部引擎驻留内存/启动顺序：未做。
- U3 stevia 既有提交点是否都需 `Reset()`：仅代码走读，未实测。
- U4 维护者「more complete protocol」范围：`#57` 发前 0 条人工评论已确认；仍以后续回复为准。
- U5 stevia `tests/` 现有 GDBus mock 范式：未逐文件读。
- 命名/形状是否被接受：未知，已用 12 行短评只问不改；XML/DESIGN 全文未贴，等维护者要。
- 离线自检通过 ≠ stevia 实现已存在；`armlinux-phosh` 源码/MR 线仍待 #57 维护者回复后再动。

## §5 证据与命令索引

- 证据目录：`reports/artifacts/stevia-formal-ime-20261222/`
  - 状态/回读：`issue-state-57-131.json`、`after-post-57.json`、`post-record.json`、`post-57-response.json`、
    `posted-body.txt`、`readback-body.txt`、`readback-note-meta.json`
  - 查重/频次/通道/偏好：`dedup-stevia-57.json`、`dedup-final-summary.json`、`flood-stevia.json`、
    `ug-probe-stevia.json`、`prefs-stevia.json`
  - 门禁：`receipt-stevia-57-reply.json`、`receipt-stevia-57-reply-readback.json`
  - 源码核对：`source-refs-check.json`
- 设计与发言记录：`patches-userland/stevia-formal-ime-protocol-20261221/{README,NEXT-STEPS,ISSUE-57-COMMENT}.md`
- 自检：`scripts/stevia-formal-ime-proto-selftest.sh`
- 关键命令：
  - `git ls-remote https://gitlab.gnome.org/World/Phosh/stevia.git refs/heads/main`
  - `upstream-gate probe --forge gitlab --repo World/Phosh/stevia --out ...`
  - `upstream-gate check --draft ... --channel gitlab --kind reply --repo World/Phosh/stevia --issue 57 ...`
  - `curl -X POST .../projects/19269/issues/57/notes --data-urlencode body@comment-57-body.txt`
  - `bash scripts/stevia-formal-ime-proto-selftest.sh --selftest|--idempotent|--bad-injection|--all`
