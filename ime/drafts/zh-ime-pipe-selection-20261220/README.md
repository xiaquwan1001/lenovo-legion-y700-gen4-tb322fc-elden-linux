# stevia pipe 选词裁决协议扩展（草稿，2026-12-20）

> 性质：**只主机侧备料，未外发、未评论、未 push、未碰设备、未运行 stevia 进程。**
> 归属：本目录只是 `armlinux-ime` 的「草稿」例外；补丁与上游 MR 台账归 `armlinux-phosh`，投递前同步其
> `stevia` 台账并在其源码树过构建（见本仓 `README.md` 边界）。

## 目的

`stevia` 的 `pipe` completer 目前只能：stdin 收整条 preedit，stdout 收换行分隔候选；空格/数字/退格先被
`pos_completer_add_preedit()` 吃掉（空格把 preedit 连同空格原样提交、数字追加进 preedit、退格只删一个
UTF-8 字符），命令看不到这些键本身，CJK 后端无法表达「选首选成词且无尾空格 / 数字选词 / 退格退音节」。本补丁给 `pipe` 增加一个
**opt-in** 的选词裁决协议；`selection=false`（默认）时不发选词键事件、`cat` 等旧 helper 行为不变
（注：控制行解析没有按 `selection` 门控，helper 输出若以 U+001F 开头仍按控制行解析；旧 helper 不会）。

## 协议（`mobi.phosh.osk.Completers.Pipe selection=true`）

- 请求（stdin）：
  - 选词键（`" "`、`"1"`..`"9"`、`"KEY_BACKSPACE"`）且 preedit 非空：
    `"\x1fkey <symbol>\n<preedit>"`
  - 普通 preedit 查询：仍只发 `<preedit>`（不变）。
- 应答（stdout）：以 U+001F 开头的行是控制行，其余行仍是候选（一行一个）：
  - `\x1fcommit\t<text>`：原样提交 `<text>`（不自动加尾随空格），清 preedit；
  - `\x1fpreedit\t<text>`：替换 preedit（例如退格退音节），同应答其余行作新候选；
  - `\x1fcomposes`：声明 completer 自组词，无需 completion hint 也保持活跃；
  - 未知/畸形控制行忽略，不泄漏成候选。

## 文件

- `0001-pipe-completer-selection.patch`：最小补丁草稿（`pos-completer-pipe.c`、`pos-completer.{c,h}`、
  `pos-input-surface.c` + `data/mobi.phosh.osk.gschema.xml`；`pos-completer-pipe.h` 无改动）。
- `issue-draft.md`：英文短稿（24 行 / 1540 字符，<= issue 硬线；末尾 `Assisted-by: pi coding agent
  (LLM); reviewed and edited by the author.`；无本地路径/机型名；待人工放行后投 issue）。
- `selftest.sh`：薄包装，执行 `scripts/ime-pipe-proto-selftest.sh`（纯离线，不跑 stevia）。

## 基线与净改动

- 补丁对 `stevia` 当前 `main` 快照（`2160702a`，2026-12-20）`git apply --check` 干净（rc=0）。
- 补丁对 `v0.59.0`（`810aba74`）`git apply --check` 干净（rc=0；`pos-input-surface.c` 偏移 -17 行，
  其余文件同文）。
- C 代码净改动：**+62 / -9 行（净 +53 行）**；加 gschema 共 +72 / -9 行（schema 不计入 ~60 行预算）。
- 与 `armlinux-phosh` 现有 09（pipe 空 stdout 越界读）不重复：本补丁不动那处已知 bug。

## 判据

```sh
bash scripts/ime-pipe-proto-selftest.sh --selftest   # rc=0：POS 7/7、NEG 8/8、旧协议阴性对照 FAIL-as-expected
bash scripts/ime-pipe-proto-selftest.sh --legacy     # rc=1：旧协议 4/4 新行为均不成立（阴性对照）
```

补丁目录的 `selftest.sh` 是同一入口的薄包装。

## 边界

- 仅本地草稿；**未**在 stevia 源码树留改动、**未**编译/安装/运行 stevia、**未**外发 issue/MR、**未**碰设备。
- 上游投递前：先发 issue 等维护者设计表态（按 `upstream-pr-etiquette`，不直接开 MR）；补丁构建/CI 归
  `armlinux-phosh` 的 stevia 构建线。
