# stevia pipe 选词裁决协议提案包（N2，2026-12-20）

> 性质：**主机侧备料 + 离线判据**；未在 stevia 源码树留改动、未编译/安装/运行 stevia、
> 未外发/评论/建 MR、未 push、未碰设备。
> 边界：本仓按 `README.md` 边界只保留「草稿」例外；上游投递前同步 `armlinux-phosh` 的 `stevia` 台账，
> 构建/CI 归其源码树。
> 依据：`armlinux-phosh/archive/20261219-reports-old/stevia-pipe-completer-feasibility-20261129.md` §2/§3(a)；
> 只读 `stevia` 当前 `main` 快照（`2160702a`，2026-12-20）与 `v0.59.0`（`810aba74`）。

## §0 产物与数字

| 产物 | 路径 | 读数 |
|---|---|---|
| 最小补丁草稿 | `patches-userland/zh-ime-pipe-selection-20261220/0001-pipe-completer-selection.patch` | 5 文件；C **+62/−9（净 +53）**，含 gschema 共 +72/−9 |
| 补丁说明 | `patches-userland/zh-ime-pipe-selection-20261220/README.md` | 协议 + 基线 + 边界 |
| issue 英文短稿 | `patches-userland/zh-ime-pipe-selection-20261220/issue-draft.md` | 24 行 / 1540 字符（≤ issue 硬线 40/1600）；末尾 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`；无本地路径/机型名；待人工放行 |
| 离线自检 | `scripts/ime-pipe-proto-selftest.sh`（补丁目录 `selftest.sh` 为薄包装） | `--selftest` rc=0：POS **7/7**、NEG **8/8**、旧协议阴性对照 **FAIL-as-expected**；`--legacy` rc=1（4/4 不成立） |
| 本报告 | `reports/ime-pipe-selection-protocol-20261220.md` | — |

## §1 协议设计（opt-in，默认不改旧行为）

`mobi.phosh.osk.Completers.Pipe` 新增 `selection`（boolean，默认 `false`）：

- `selection=false`：与 0.59/当前 main **行为相同**（`cat` 默认配置不受影响）。注意：控制行解析**未**按
  `selection` 门控（`on_communicate_finish` 里的解析代码无条件执行），helper 输出若以 U+001F 开头仍按
  控制行解析；旧 helper（`cat` 等）不会输出该字符，故实际不相交。
- `selection=true`：选词裁决权交给外部 pipe helper：
  - **请求（stdin）**：选词键（空格 `" "`、数字 `"1"`..`"9"`、`"KEY_BACKSPACE"`）且 preedit 非空时发
    `"\x1fkey <symbol>\n<preedit>"`；普通 preedit 查询仍只发 `<preedit>`。
  - **应答（stdout）**：以 U+001F 开头的行是控制行，其余行 = 候选（一行一个，兼容旧 helper）：
    - `\x1fcommit\t<text>`：原样提交 `<text>`（无自动尾空格），清 preedit；
    - `\x1fpreedit\t<text>`：替换 preedit（退格退音节），同行其余候选照常显示；
    - `\x1fcomposes`：声明 completer 自组词（`pos_completer_composes_by_itself()` 为真时
      `pos_input_surface_is_completer_active()` 不受 `completion_enabled`/purpose 门控）；
    - 未知/畸形控制行忽略，不进候选。
- 设计取舍（与可行性报告 §3(a) 对齐）：
  - 用单字符 U+001F 而不是 JSON/额外进程参数：对现有换行候选格式零破坏，老 helper 可以只输出候选。
  - 用 schema 布尔门控而不是「检测到控制行就自动启用」：上游默认路径与测试预期不变。
  - 未纳入本补丁：候选点击 `set_selected`/`lookup_completion` 直通（可在 issue 表态后作为第二步）、
    pipe 空 stdout 越界读（既有 U2/邻仓 09 件，避免重复）。

## §2 补丁与 apply 复核

补丁文件：`patches-userland/zh-ime-pipe-selection-20261220/0001-pipe-completer-selection.patch`

改动面：`src/completers/pos-completer-pipe.c`（解析控制行 + 选词键短路 + composes 声明）、
`src/pos-completer.{c,h}`（新增可选接口 `composes_by_itself` / `pos_completer_composes_by_itself`）、
`src/pos-input-surface.c`（3 行：active 判定加 `composes_by_itself` 分支）、
`data/mobi.phosh.osk.gschema.xml`（`selection` key，不计入 C 行数预算）。
`pos-completer-pipe.h` 未改（无需新公共 API）。

净改动（`git diff --numstat` 口径）：

```console
data/mobi.phosh.osk.gschema.xml       10  0
src/completers/pos-completer-pipe.c   46  9
src/pos-completer.c                   11  0
src/pos-completer.h                    2  0
src/pos-input-surface.c                3  0
C 合计: +62 / -9（净 +53 行）；含 gschema: +72 / -9（净 +63 行）
```

apply 复核（只读，`git apply --check --verbose`）：

```console
# 当前 main 快照（2160702a，2026-12-20T04:10:25Z）
$ cd <stevia-main-snapshot> && git apply --check --verbose <patch>
正在检查补丁 data/mobi.phosh.osk.gschema.xml...
正在检查补丁 src/completers/pos-completer-pipe.c...
正在检查补丁 src/pos-completer.c...
正在检查补丁 src/pos-completer.h...
正在检查补丁 src/pos-input-surface.c...
rc=0  # 干净

# v0.59.0（810aba74，2026-11-14T15:57:53Z）导出树
$ cd <v0.59.0-export> && git apply --check --verbose <patch>
... 5 文件 OK；块 #1（src/pos-input-surface.c）成功应用于 2552（偏移 -17 行）
rc=0  # 干净（记录偏移 -17）
```

> 说明：`pos-completer-pipe.c` 在 `v0.59.0` 与 main 逐字节相同（sha256 `1584e02d…`），
> `pos-completer.c` 亦相同；`pos-input-surface.c` 在 main 有 61+/23- 的无关前进（hint sensitive、
> popover、死回调清理等），故本补丁的 3 行 hunk 在 v0.59.0 上偏移 -17 行但上下文匹配成功。

## §3 离线判据（不跑 stevia、不连设备）

实现：`scripts/ime-pipe-proto-selftest.sh`；用 Python 状态机模拟
`PosCompleterPipe.feed_symbol()` + `on_communicate_finish()` + `PosInputSurface` 的 active 判定；
参考 helper 实现新协议（小词典 `n→你/嗯/呢`、`ni→你/尼/泥`、`nih→你/尼/拟`、`nihao→你好/拟好/尼豪`）；
旧协议模型 = 0.59 行为（只发 preedit、不解析控制行）。自检内容对照实际补丁逐条同口径。

运行读数：

```console
$ bash scripts/ime-pipe-proto-selftest.sh --selftest; echo rc=$?
[PASS] POS P1 space commits first CJK candidate
[PASS] POS P2 space sends key event with preedit
[PASS] POS P3 digit 2 selects second candidate
[PASS] POS P4 backspace shrinks syllable and refreshes candidates
[PASS] POS P5 CJK commit has no trailing space
[PASS] POS P6 composes control line sets self-composing active
[PASS] POS P7 plain query returns bare candidate lines
[PASS] NEG N1 malformed control line (commit without tab) ignored
[PASS] NEG N2 unknown control line ignored
[PASS] NEG N3 digit with empty preedit is not a selection request
[PASS] NEG N4 selection disabled keeps old space behaviour
[PASS] NEG N4b legacy space commits raw preedit, not candidate
[PASS] NEG N5 control-only response leaves completions empty
[PASS] NEG N6 ordinary query stdin stays bare preedit
[PASS] NEG N7 control-prefixed lines never leak into candidates
NEGCTL legacy protocol: FAIL as expected (4/4 mismatched)
SUMMARY: POS 7/7, NEG 8/8, legacy_negctl=FAIL-as-expected
RESULT: PASS
rc=0

$ bash scripts/ime-pipe-proto-selftest.sh --legacy; echo rc=$?
LEGACY NEGATIVE CONTROL: 4/4 new-protocol behaviours NOT met
  [FAIL as expected] space selects first candidate: got 'nihao '
  [FAIL as expected] digit 2 selects second candidate: got 'nihao2'
  [FAIL as expected] backspace shrinks syllable: got 'niha'
  [FAIL as expected] candidate click has no trailing space: got '你好 '
RESULT: FAIL (expected for old protocol)
rc=1
```

- 正例 7 条（≥4）：P1/P3/P4/P5 覆盖路线要求的四行为（空格=选首选上屏、数字选词、退格退音节、
  CJK 无尾空格）；P2/P6/P7 覆盖请求格式、自组词声明、普通候选查询。
- 负例 8 条（≥4）：N1–N7 + N4b（旧协议空格）；另 `--legacy` 四行为全部不成立，证明旧协议下
  **同一组判据会判 FAIL**，不是恒绿。
- 数据/状态全部在进程内内存，**未** spawn stevia、**未**访问 D-Bus/Wayland、**未**连设备。

## §4 红线与边界读数

- 新增文件逐行按 `tools/redline-check.py` 同模式扫描 = **0 命中**；全仓 `python3 tools/redline-check.py`
  见收尾提交读数（本报告落盘后运行）。
- 未改 `tools/redline-allowlist.tsv`；未新增任何带产品/机型标识的路径。
- 未改 `armlinux-phosh`、未改 `patches-userland/zh-ime-rime-20261123/` 的补丁正文（只新增
  `STATUS-0.59.md`）；未碰设备、未运行 stevia 进程、未外发、未 push。
- 明确**未验证**：未编译/未跑 stevia 进程（补丁是协议草稿，构建/CI 留给 `armlinux-phosh` 的 stevia
  构建线）；未做真机/桌面手工输入验证。

## §5 复现命令

```sh
# 离线判据（离线、无设备）
bash scripts/ime-pipe-proto-selftest.sh --selftest
bash scripts/ime-pipe-proto-selftest.sh --legacy

# apply 检查（需本地 stevia 源码快照）
git -C <stevia-main-snapshot> apply --check --verbose \
  patches-userland/zh-ime-pipe-selection-20261220/0001-pipe-completer-selection.patch

# 行数
git apply --stat patches-userland/zh-ime-pipe-selection-20261220/0001-pipe-completer-selection.patch
```
