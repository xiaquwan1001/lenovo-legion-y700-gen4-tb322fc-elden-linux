# mailctl.py `search` 修复（IMAP OR 二元运算符）— 2026-12-05 lane f

范围：只改 `scripts/mailctl.py`（+ 本报告；另补了本 lane 缺失的 gate 入口 `gates/f.sh`，见 §6）。
只读纪律：`select(readonly=True)` 与 `BODY.PEEK` 语义未改；本轮未置任何 `\Seen`、未发送/回复/删除。

## 1. 原始报错（父代理 2026-12-05 20:5x 实测，原文）

```
$ python3 scripts/mailctl.py search bluetooth --days 4
Traceback (most recent call last):
  File "/home/xuqianhui/y700-elden/scripts/mailctl.py", line 177, in ustc_list
    typ, data = M.search(None, *kw)
imaplib.IMAP4.error: SEARCH command error: BAD [b'Parse command error']
```

## 2. 根因

`ustc_list()` 把关键词拼成

```python
kw = ["(SINCE %s OR %s)" % (since, " ".join("HEADER SUBJECT \"%s\"" % w for w in kws))]
```

IMAP 的 `OR` 是**二元**运算符（`OR <key1> <key2>`），且在括号里并列多个 key 等价于隐式 **AND**。
于是两种输入都错：

- **单关键词**（真 bug，正是上面的 traceback）：`(SINCE x OR HEADER SUBJECT "a")` —— `OR` 只有
  一个操作数 ⇒ 服务器 `BAD Parse command error`。**`search` 子命令对任何单关键词都不可用。**
- **多关键词**：`(SINCE x OR HEADER SUBJECT "a" HEADER SUBJECT "b" ...)` —— `OR` 吃掉前两个 key，
  其余被当成隐式 **AND**。**不是 BAD，而是语义错**（最后一词被要求必须命中）。

第 2 点与本轮派单文字「多词时 ⇒ 服务器 BAD」不符，实测（只读一次 `M.search`，同一 INBOX、since=6 天）：

```
OLD single -> EXC SEARCH command error: BAD [b'Parse command error']
OLD multi  -> OK n=12          # 语法被接受，但语义 = (qca OR wcn7861) AND wcn7861
NEW single -> OK n=4
NEW multi  -> OK n=12          # 语义 = qca OR wcn7861
```

所以判据里的「阴性对照必须 0 行且 rc=0」确实是唯一的 BAD/空结果分界：多词旧写法不会报错，
单靠 rc 看不出来，得靠 kw 断言（§4）与语义断言（`OR` 次数 = 词数−1）把两类错都关掉。

## 3. 修法（`scripts/mailctl.py`）

```python
SEARCH_FIELDS = {"subject": ["SUBJECT"], "from": ["FROM"], "any": ["SUBJECT", "FROM"]}


def imap_quote(w):
    """IMAP quoted string：只转义 \\ 与 "（两者是唯一能提前终止引号的字符）。"""
    return '"%s"' % w.replace("\\", "\\\\").replace('"', '\\"')


def imap_or_kw(since, words, field="subject"):
    """构造只读 SEARCH 串：SINCE + 关键词 OR 链。

    IMAP 的 OR 是**二元**运算符 ⇒ 必须左嵌套（OR OR k1 k2 k3），不能写 OR k1 k2 k3；
    单关键词不加 OR（OR 少一个操作数会被服务器判 BAD）。
    """
    keys = ["HEADER %s %s" % (f, imap_quote(w))
            for w in words for f in SEARCH_FIELDS[field]]
    if not keys:
        return "(SINCE %s)" % since
    expr = keys[0]
    for k in keys[1:]:
        expr = "OR %s %s" % (expr, k)
    return "(SINCE %s %s)" % (since, expr)


def imap_kw_wellformed(kw):
    """括号平衡 + 引号闭合（含 \\ 转义）；发往服务器前自检，避免把 BAD 当「无结果」。"""
    ...
```

调用点（`ustc_list`，原 3 行 → 6 行）：

```diff
             if a.sub == "search" and a.words:
                 # IMAP 全文搜索 Coremail 支持有限：先 HEADER 逐词 OR，粗筛即可
                 kws = [w for w in a.words if re.fullmatch(r"[!-~]+", w)]
-                if kws:
-                    kw = ["(SINCE %s OR %s)" % (since, " ".join("HEADER SUBJECT \"%s\"" % w for w in kws))]
+                field = getattr(a, "field", "subject")
+                q = imap_or_kw(since, kws, field)
+                if not imap_kw_wellformed(q):
+                    fail("内部错误：构造出的 SEARCH 串不平衡（%s）" % q, EXIT_USAGE)
+                kw = [q]
```

对应产物形状：

| 输入 | 发出的 SEARCH 串 |
|---|---|
| `search bluetooth` | `(SINCE 01-Dec-2026 HEADER SUBJECT "bluetooth")` |
| `search qca wcn7861` | `(SINCE 01-Dec-2026 OR HEADER SUBJECT "qca" HEADER SUBJECT "wcn7861")` |
| `search a b c` | `(SINCE 01-Dec-2026 OR OR HEADER SUBJECT "a" HEADER SUBJECT "b" HEADER SUBJECT "c")` |

关键词白名单仍是 `re.fullmatch(r"[!-~]+", w)`（不可见字符/空格一律剔除，不裸拼进命令），
引号与反斜杠在进入 quoted string 前转义。

### 3.1 `--field`（新增，默认行为不变）

`search` 子命令新增 `--field {subject,from,any}`，默认 `subject`：

- `subject` → `HEADER SUBJECT`（等同旧意图）；
- `from` → `HEADER FROM`；
- `any` → 每词 `HEADER SUBJECT` 与 `HEADER FROM` 都出 key，再做同一条二元 OR 链（= subject OR from）。

outlook 分支（himalaya 行只有 `subject`，`frm` 为空）同步按 `--field` 选列，保持同一语义；
`inbox/unread/show/fetch/lore/lore-search` 一行未动。

## 4. selftest 新增断言（离线 FakeIMAP，捕获 `M.search` 实参）

`FakeIMAP` 新增 `self.searched`，`search()` 记录实参；新增 `kw_of()`（跑 `ustc_list` 后回读实参）
与 `kw_valid()`（按 key 参数个数解析 `SINCE/HEADER/OR`；括号/引号不闭合先判 False）。

| 断言 | 内容 |
|---|---|
| search① | 单词 kw **不含** `OR`，且形状恰为 `(SINCE x HEADER SUBJECT "bluetooth")` |
| search② | 多词 `OR` 出现次数 = 词数−1（3 词 → 2）；括号/引号平衡；左嵌套形状逐字符相等；`--field any`、`--field from` 形状正确 |
| search③ | `imap_quote('a"b\\c')` → `"a\"b\\c"`；引号词进 kw 已转义；含空格词被白名单剔除（kw 里不出现 `"a b"`） |
| search④（NEG） | `(SINCE x OR HEADER SUBJECT "a")`（OR 缺操作数）、括号不平衡、引号未闭合 —— 三者都必须被 `kw_valid` 判**错**；同时正向断言 `kw_valid(k1) and kw_valid(k3)` 为真（校验器不会恒 False，NEG 才有判别力） |

前后对比（同一台机、离线、无凭据）：

```
# 修前（git show HEAD:scripts/mailctl.py）
selftest: 9/9 通过        rc=0     # 无任何 search 语法断言 ⇒ 原 bug 先在测试上漏掉
# 修后
selftest: 23/23 通过      rc=0     # +14 条（search①–④ 共 14 条）
```

## 5. 真跑读数（只读 IMAP，2026-12-05 21:0x CST）

| 命令 | rc | 命中行数（`^[0-9]+\|`） | 读数 |
|---|---|---|---|
| `search bluetooth --days 4` | 0 | 6 | 首行 `10849|Sat, 05 Dec 2026 ... Confirm subscription to linux-bluetooth@...`；含我方 `[PATCH v2 1/2] dt-bindings: bluetooth: qcom,wcn7861-bt` 与 sashiko-bot 回执 |
| `search wcn7861 --days 6` | 0 | 3 | 首行 `10859|[PATCH v2 1/2] dt-bindings: bluetooth: qcom,wcn7861-bt: add binding` |
| `search qca wcn7861 --days 6` | 0 | 17 | 首行 `10851|[PATCH 0/2] Bluetooth: qca: add WCN7861 support`（旧写法此处 OK 但语义 = `… AND wcn7861`） |
| `search zzznosuchwordqq --days 2`（阴性对照） | 0 | **0** | 输出为空 ⇒ 区分「无结果」与「语法错」 |
| `inbox --days 1 --limit 3`（回归） | 0 | 3 | 首行 `10793|[PATCH v1 4/9] v4l2: v4l2_camera: ...` |

`--field` 真跑：

| 命令 | rc | 行数 |
|---|---|---|
| `search wcn7861 --days 6 --field any` | 0 | 3 |
| `search kernel.org --days 6 --field from` | 0 | 58（首行 `10520|...|sashiko-bot@kernel.org|...`） |
| `search x --field bogus` | 2 | argparse 拒绝：`invalid choice: 'bogus' (choose from subject, from, any)` |

## 6. gate

`bash .pi/plans/2026-12-05-第二十四轮-…T82binding/gate.sh --lane f` 首跑即红在
`gates/f.sh: No such file` —— 该轮 `_common.sh` 里 `lane_f()` 与 `LANES="a b c d e f"` 都在，
但只生成了 `gates/a.sh … e.sh`。本 lane 补了与 a–e 完全同形的 5 行入口 `gates/f.sh`（不含任何判据，
判据仍在 `_common.sh::lane_f`）。补后：

```
== lane f ==
  ok:   mailctl.py 语法通过
  ok:   --help rc=0
selftest: 23/23 通过
  ok:   selftest rc=0
  ok:   selftest 覆盖 search 语法
  ok:   search bluetooth 命中 6 行
  ok:   search wcn7861 命中 3 行 ≥ 2
  ok:   多关键词 search rc=0（OR 语法合法）
  ok:   阴性对照：不存在词 0 行且 rc=0
  ok:   inbox 回归 rc=0
== gate rc=0 ==
```

## 7. 边界

- 白名单 `[!-~]+` 不放过空格 ⇒ `search "v2 CI"` 这类带空格关键词会被整词剔除（不再裸拼，也不会报错），
  这是既有行为，本轮未改；`imap_quote()` 本身能安全承载空格（quoted string 内空格合法）。
- `imap_kw_wellformed()` 只做括号/引号平衡，不做 OR 参数个数语义检查（那部分由 selftest 的
  `kw_valid()` 承担）；生产路径上 OR 参数个数由 `imap_or_kw()` 的构造方式保证。
