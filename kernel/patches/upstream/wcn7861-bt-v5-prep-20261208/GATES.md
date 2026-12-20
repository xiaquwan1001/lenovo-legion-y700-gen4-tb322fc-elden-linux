# wcn7861-bt-v5-prep-20261208 门禁账（2026-12-07，备料态，**零外发**）

基线：mainline `v7.4-rc5` = `fe6ff8d5d675c`（`build/daily` tag `t86-7.4-rc5`）。
纯净树 = `/tmp/pf-v4`（`git -C build/daily worktree add --detach /tmp/pf-v4 fe6ff8d5d675c`，`git status` 干净）。
构建槽位：gate.sh 内 `build-slot free` 取并行度（本轮实跑取得 26 线程额度之内）。

| # | 门 | 命令 | 结果 |
|---|---|---|---|
| 1 | apply→dt_binding_check→reverse | `./gate.sh /tmp/pf-v4` | **GATE PASS**（rc=0；dt_binding_check rc=0，本 binding 零诊断，DTEX 例子真产出；退出后 `git status` 干净） |
| 2 | 自检 NEG①（required） | `./gate.sh /tmp/pf-v4 --selftest` | **SELFTEST PASS**：例子 `firmware-name` 换空行 ⇒ `'firmware-name' is a required property` |
| 3 | 自检 NEG②（minItems，v5 新增） | `./gate.sh /tmp/pf-v4 --selftest-minitems` | **SELFTEST PASS**：例子只写 1 条 ⇒ `firmware-name: ['nvm.bin'] is too short` |
| 4 | 机械修①判据 | `grep -c 'qca/' 0001-*.patch` | **0**（v4 为 3：例子 2 + commit message 1） |
| 5 | 机械修②判据 | `grep -q 'minItems: 2' 0001-*.patch` | 命中（`then: properties: firmware-name: minItems: 2`）+ 表 3 的 NEG 用例钉住 |
| 6 | checkpatch | `perl scripts/checkpatch.pl --strict --no-signoff 0001-*.patch` | **0 errors / 0 warnings / 0 checks**（51 行），"ready for submission" |
| 7 | msg-style | `python3 scripts/msg-style-check.py 0001-*.patch` | **VERDICT: GREEN**（正文 11 行 / 最长 74 列 / 3 段；rc=0）。过程读数：初稿 4 段 ⇒ `RED: 段落 4 > 3`，压回 3 段后绿 |
| 8 | SEND dry-run | `bash SEND.sh --dry-run` | **dry-run 通过（1 封，期望 1）**，rc=0；RCPT 12 个（To 3 + Cc 9；LKML 不走 RCPT 打印） |
| 9 | 频率门（当日状态） | `scripts/send-rate.py --check`（SEND.sh 门 2 打印） | 判定日 2026-12-07：**9 键 BLOCKED**（12-07T05:22Z 已发 v4 ⇒ 同族/同列表/同域当日名额用满），`mail.ustc.edu.cn` clear。**真发必须等下一个 UTC 日 + H19 人裁** |

## 备注

- 门 0/1 在 dry-run 里只打印不硬拦：门 0 receipt 按本系列名尚未出（真发前跑 preflight）、门 1 `no-approval`（预期，人工闸）。
- 过程坑（复跑注意）：① `/tmp/pf-v4` 上 `commit` 后必须 `reset --hard fe6ff8d5d675c` 回基线，否则 gate apply 报「补丁未应用」；
  ② `make dt_binding_check` 需要 `~/.local/bin`（dtschema 的 `dt-doc-validate`），gate.sh 已内置 PATH 补丁；
  ③ msg-style 把折行 Subject 的续行（` fallback`）计为一段 ⇒ 单补丁正文最多 2 段正文 + 1 段说明，与 v4 同型。
