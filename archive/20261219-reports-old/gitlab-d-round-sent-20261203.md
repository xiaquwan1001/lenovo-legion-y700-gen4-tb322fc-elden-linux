# GitLab 投递报告（D 轮 · 两封已发）· 2026-12-03

> 轮次：T95 的**投递执行**（`TASKS/next/T95.md`）。执行时刻 **2026-12-03T00:17Z–00:24Z**（`date -u`；本机 CST 08:1x–08:2x）。
> 授权范围：用户明文「允许发推荐的项」⇒ 只发 `phosh#1165` 与 `stevia#127` 两条 **issue comment**。
> **`phosh#1329` 未发**（用户裁定「不要更正，那是冗余噪音」）。
> 未建 MR、未改 issue 状态/标签、未动代码、未 `git commit/push`、未碰设备（零 ssh）。
> 前置定稿轮次：`archive/20261219-reports-old/gitlab-d-round-final-20261203.md`（T95 只读核对 + 定稿）。发前硬门实跑记录：`out/gitlab-20261203/gate-20261203-records.txt`。
> 台账：`out/gitlab-20261203/SENT.md`；复核副本：`out/gitlab-20261203/sent-verify-20261203.txt`。

---

## 1. ★ 环境实测：代理方向与任务书写法相反（重要，已现场纠正）

任务书写「**必须 `--noproxy '*'`**（走本机代理会 406）」。本轮实测**恰好相反**：

| 请求 | `--noproxy '*'` | 走本机代理（默认） |
|---|---|---|
| `GET /World/Phosh/stevia/-/issues/127/discussions.json` ×3 | 406 / 连接重置 / 406（size=0） | **200 ×3**（size=29289） |
| `GET /api/v4/user`（带 token） | 502 / 406 | **200** |
| `GET /api/v4/projects/19269`（匿名） | — | **200** |

- 与 `scripts/upstream-context-mining.py` 头部注释一致：「必须走代理（本机 http(s)_proxy）；`--noproxy '*'` 会得到空响应」。
- ⇒ 本轮**所有请求都走默认代理**（不加 `--noproxy`），每次仍是 `timeout -k 3 30`，全部成功。
- 反向证据同时出现：`/api/v4/search` 与网页 `/-/issues.json?search=` 在这个网络面上**直连与代理都 406**（`in=title,description` 也在内）。
  这解释了 2026-12-02 那条「6×401 / 匿名 406」的假阴性 —— **不是脚本 bug，是 search API 面被拒**。
- 结论（判据用）：**`/api/v4/projects/<id>/...` 与网页 `discussions.json` 走代理可用；`search` 面不可用。**
  因此 §2 的查重硬门改用脚本自带的**本地过滤**路径（拉全量 issues+MR 后用正则匹配），而不是 `search` API —— 这正是 `--find` 的实现方式，命中 37/17/0 条是**真结果**，不是假阴性。

## 2. 发前硬门（T79 §1.6）——原样输出

### 2.1 任务指定命令（原样）

```
$ python3 scripts/upstream-context-mining.py --find "backspace,keypad,symbol"
usage: upstream-context-mining.py [-h] [--project PROJECT] [--n N] [--state {merged,closed,opened,all}]
                                  [--quotes] [--self-notes IID] [--self-issue IID] [--issues]
                                  [--since YYYY-MM-DD] [--find TERM[,TERM...]] [--selftest]
upstream-context-mining.py: error: --project 必需
rc=2
```

⇒ 该脚本 `--find` 必须配 `--project`（源码 `main()`）。补 `--project` 后**真跑**（本轮网络面已恢复，见 §1）：

### 2.2 `World/Phosh/stevia`（#127 本体仓）

```
$ python3 scripts/upstream-context-mining.py --project World/Phosh/stevia --find "backspace,keypad,symbol"
## World/Phosh/stevia — 查重（terms=['backspace', 'keypad', 'symbol'], state=all, since=不限, 命中 37 个对象）

| 类型 | 号 | 创建 | 最后活动 | 状态 | 标题 | 命中词 |
|---|---|---|---|---|---|---|
| MR | !6 | 2022-02-10 | 2022-04-12 | merged | osk-widget: Add key repeat | backspace |
| MR | !13 | 2022-04-29 | 2022-05-10 | merged | osk-widget: Cancel current symbol in cursor mode | symbol |
| ...（全 37 行见 out/gitlab-20261203/gate-20261203-records.txt）...
| MR | !235 | 2025-09-19 | 2025-09-23 | merged | Make backspace more clever | backspace |
| MR | !250 | 2025-10-30 | 2025-11-04 | merged | input-surface: Don't trigger key repeat deleting in ... | keypad |
| issue | #126 | 2026-11-21 | 2026-12-01 | opened | Pasting with Ctrl+V or Shift+Insert types a letter u... | symbol |
| issue | #127 | 2026-11-29 | 2026-12-02 | closed | Keypad backspace types "KEY_BACKSPACE" as text when ... | backspace |
| MR | !344 | 2026-11-29 | 2026-11-30 | closed | pos-input-surface: Don't submit "KEY_BACKSPACE" as t... | backspace |
| MR | !347 | 2026-12-02 | 2026-12-02 | opened | vk-driver: Test electron app keycode avoidance logic | symbol |
rc=0
```

### 2.3 近邻仓查重（`phosh` / `phoc` / `gmobile`，任务书要求）

```
$ python3 scripts/upstream-context-mining.py --project World/Phosh/phosh   --find "backspace,keypad,symbol"   → 命中 86 个（keypad/backspace/symbol 多为 lockscreen 拨号盘、符号导出；逐行过表，无一涉及 on_keypad_symbol_pressed / pos-input-surface 死代码）
$ python3 scripts/upstream-context-mining.py --project World/Phosh/phoc    --find "backspace,keypad,symbol"   → 命中 17 个（"symbol" 全是 "undefined symbol" 类崩溃/符号导出，无 related）
$ python3 scripts/upstream-context-mining.py --project World/Phosh/gmobile --find "backspace,keypad,symbol"   → 命中 0 个
```

（逐行全表在 `gate-20261203-records.txt`。）

### 2.4 `#1165` 补充查重（旋转建议）

```
$ python3 scripts/upstream-context-mining.py --project World/Phosh/phosh --find "rotation,rotate,orientation"
## World/Phosh/phosh — 查重（terms=['rotation', 'rotate', 'orientation'], state=all, since=不限, 命中 98 个对象）
（样例）issue #18 closed  Connect to iio-sensor-proxy for rotation
        MR !434 merged   Rotate screen when orientation changes
        MR !411 merged   lockscreen-manager: Undo rotation when locking the s...
```

### 2.5 门禁判读（够不够发？）

| 问题 | 结论 | 依据 |
|---|---|---|
| #127 的清理动作（删 `on_keypad_symbol_pressed` + 其 `bind_template_callback`）有同题既有件吗？ | **无**。`#127` 是 bug 件、`!344` 是**已被否的修法**（closed），无人提过「纯删死代码」。`!235`/`!250`/`#126` 只触及相邻代码（编辑时避开）。 | §2.2 表逐行 |
| 近邻仓（phosh/phoc/gmobile）有人提过同样内容吗？ | **无**。三仓命中全无关（lockscreen 拨号盘 / 符号导出 / 符号表崩溃）。 | §2.3 |
| 与**我自己**在该线程已发的回复重复吗？ | **不重复**：`#127` 线程我方末条是 `2026-11-30T15:04:58Z` 的提议（close as not-a-bug + 另发一提交 MR），新 note 只补「cleanup 的确切内容 = 删死代码、零行为变化」+ 引用 `#127`/`!344`。`#1165` 线程我方末条是 `2026-12-01T12:40:52Z` 的原始提案，新 note 是对 guidog `2026-12-02T10:54:58Z` 四条要求的认收。 | discussions.json 实查（§3.1 新鲜度） |
| 长度硬线（技能 §1-4：≤1200 字符 / ≤30 行） | 通过：#1165 = **818 字符 / 14 行**；#127 = **589 字符 / 9 行**（`len()` 计 fenced 正文，含末尾换行） | §4 |
| AI 披露（技能 §4：首行一行式） | 通过：两条首个非空行均为 `Prepared with AI assistance (pi coding agent); reviewed and edited by me.`，无免责段落 | §4 |

⇒ **无「与既有回复重复」也无「明显超长」** ⇒ 按任务书不停，进入投递。

## 3. 身份自检与新鲜度复核

### 3.1 身份自检（投递前）

```
$ T=$(secret-tool lookup host gitlab.gnome.org)          # rc=0, len=55, 未打印
$ curl -sS -H "PRIVATE-TOKEN: $T" https://gitlab.gnome.org/api/v4/user
HTTP=200  size=1089
{"id":176517,"username":"xuqianhui1001","public_email":null,"name":"xuqianhui1001","state":"active","locked":false,...}
```

⇒ **`username = xuqianhui1001`** = 预期身份，继续。连跑 3 次均 200 / 同 username（排除偶发）。
（`state=active`、`locked=false`。）

### 3.2 项目 id 复核

```
GET /api/v4/projects/16747 → HTTP 200  path_with_namespace = World/Phosh/phosh
GET /api/v4/projects/19269 → HTTP 200  path_with_namespace = World/Phosh/stevia
```

### 3.3 线程新鲜度（发前，确认定稿未过期）

```
phosh#1165  HTTP=200 n_notes=3 last= 2953857 guidog 2026-12-02T10:54:58.894Z
   first line: > when auto-rotate is locked and the device is tilted ≥40° for ~300 ms
stevia#127  HTTP=200 n_notes=4 last= 2953881 guidog 2026-12-02T11:21:01.816Z
   first line: Closing as discussed, feel free to send a cleanup MR separately.
```

⇒ 与定稿轮次读数**完全一致**，草稿仍然有效（未出现新回复/新关闭）。

## 4. 长度 / 披露自查（脚本实测）

| 文件 | fenced 正文字符 | 行数（总/非空） | 首行 | sha256（含尾换行） |
|---|---|---|---|---|
| `out/gitlab-20261203/1165.md` | **818** | 14 / 11 | `Prepared with AI assistance (pi coding agent); reviewed and edited by me.` | `44268dbb17ede7e22880fe5a1c0bb820ec62b1cca1c7b3e5ca1be973c0c0b32e` |
| `out/gitlab-20261203/127.md` | **589** | 9 / 7 | 同上 | `b0e0e06d527dd9cf433dd613a536e08ffe5ebab746c0ec033890fa7cd2ddd689` |

正文未做任何改写（逐字取 fenced 块）。

## 5. 投递请求/响应要点

### 5.1 `phosh#1165`

```
$ timeout -k 3 30 curl -sS -X POST -H "PRIVATE-TOKEN: $T" \
    --data-urlencode "body@/tmp/body-1165.txt" \
    "https://gitlab.gnome.org/api/v4/projects/16747/issues/1165/notes"
HTTP=201
id=2955055  created_at=2026-12-03T00:23:27.544Z  author=xuqianhui1001  system=False
body(first)=Prepared with AI assistance (pi coding agent); reviewed and edited by me.
body(last) =here with a short design note first?
```

### 5.2 `stevia#127`

```
$ timeout -k 3 30 curl -sS -X POST -H "PRIVATE-TOKEN: $T" \
    --data-urlencode "body@/tmp/body-127.txt" \
    "https://gitlab.gnome.org/api/v4/projects/19269/issues/127/notes"
HTTP=201
id=2955056  created_at=2026-12-03T00:23:30.734Z  author=xuqianhui1001  system=False
body(first)=Prepared with AI assistance (pi coding agent); reviewed and edited by me.
body(last) =one-commit MR deleting it (no behaviour change), referencing #127 and !344.
```

- 两条都是 `--data-urlencode "body@<file>"`（不做 `-d` 手拼，避免特殊字符/换行破坏）。
- 无重试（首次即 201）。

## 6. 发文后独立复核（网页 discussions.json，匿名可达）

```
== World/Phosh/phosh#1165  discussions.json HTTP=200
  note id: 2955055 | author: xuqianhui1001 | created_at: 2026-12-03T00:23:27.544Z
  system: False | type: None | resolvable: False
  body chars: 817 | sha256(stored as served): 617289655c96e13193b4d988edb3dc267bb02ca615035fb8e0eb6dea8020c470
  first line: Prepared with AI assistance (pi coding agent); reviewed and edited by me.
  last  line: here with a short design note first?
  lines: 14
  sha256(sent body, incl trailing NL): 44268dbb17ede7e22880fe5a1c0bb820ec62b1cca1c7b3e5ca1be973c0c0b32e
  body identical to sent (ignoring trailing NL): True
====
== World/Phosh/stevia#127  discussions.json HTTP=200
  note id: 2955056 | author: xuqianhui1001 | created_at: 2026-12-03T00:23:30.734Z
  system: False | type: None | resolvable: False
  body chars: 588 | sha256(stored as served): 107e905af3d9c35046c33684fa39fff46a28f27a2e8d5e2c3552249bbc52b978
  first line: Prepared with AI assistance (pi coding agent); reviewed and edited by me.
  last  line: one-commit MR deleting it (no behaviour change), referencing #127 and !344.
  lines: 9
  sha256(sent body, incl trailing NL): b0e0e06d527dd9cf433dd613a536e08ffe5ebab746c0ec033890fa7cd2ddd689
  body identical to sent (ignoring trailing NL): True
```

说明：服务端存储时去掉正文**末尾换行**（818→817、589→588），首尾行与全文逐字一致；两个 sha256 都记录在 `SENT.md`。
（复核时踩到一次坑：discussions.json 里 `note.id` 是**字符串**，脚本按 `int` 比对会假 MISS；改用 `str()` 比对后命中 —— 记录于此以免下一轮重复。）

## 7. `#1329` — 未发（用户裁定）

- 用户原话口径：**「不要更正，那是冗余噪音」** ⇒ `out/gitlab-20261203/1329-NOT-TO-SEND.md` 保持不发。
- 投递后复核（`/-/issues/1329/discussions.json`，HTTP 200）：共 7 项、**全部非系统 note**，末条 = 我方 `2953856` @ `2026-12-02T10:54:48.992Z` ⇒ 本轮**零写入**，与发前一致。
- 本轮**没有**对该 issue 发任何请求体（只有 GET 复核）。

## 8. 红线自查

| 项 | 状态 |
|---|---|
| token 不打印 / 不落盘 / 不进 git / 不进日志 | ✅ 只存 shell 变量 + `PRIVATE-TOKEN` 头；本文件与 `SENT.md` 无 token 值（`len=55` 也仅此一处提及） |
| 不外发其它对象 | ✅ 仅 2 个 POST，均为 issue notes |
| 不建 MR / 不改状态标签 / 不动代码 | ✅ |
| 不碰设备（零 ssh） | ✅ 本机 curl + 文件读写 |
| 失败如实报、不重试 >2 次、不伪造成功 | ✅ 无失败；两条都 201，且都有第三方端点回读证据 |
| 不 `git commit`/`git push` | ✅ 工作区改动留给父代理统一提交 |

## 9. 产物清单（本轮新增）

```
out/gitlab-20261203/SENT.md                     # 台账（目标 / note id / UTC / HTTP / sha256 / 命中片段）
out/gitlab-20261203/gate-20261203-records.txt   # 发前硬门原样输出（G0/G1×4仓/G2）
out/gitlab-20261203/sent-verify-20261203.txt    # 发后 discussions.json 复核原样输出
archive/20261219-reports-old/gitlab-d-round-sent-20261203.md         # 本文件
TASKS/next/T95.md                               # 末尾追加「2026-12-03 投递结论」
```
