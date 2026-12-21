# 独立审核：armlinux-ime 外发草案（pipe 选词协议，N2/N3/N1）— 2026-12-20

> 性质：**独立审核 + 直接修订**（审核者 = 产出方之外；不改 `y700-elden` 脏文件、不 commit 本仓、不外发、不评论、不 push、不碰设备）。
> 被审仓：`/home/xuqianhui/projects/armlinux-ime`（分支 `armlinux-ime`，审核基于提交 `baa1440`）。
> 审核依据：`upstream-contribution-gate/SKILL.md`（v3）、`upstream-pr-etiquette/SKILL.md`（v1）、`upstream-gate check --no-receipt`。
> 状态：**仍为 NOT SENT**（未发 issue、未开 MR、未评论、未 push、未碰设备）。

## §0 结论（一句话）

草案事实与证据经独立复核**全部对得上**（补丁行数、apply、selftest、N3 口径）；但 `issue-draft.md` 有 **3 处硬门不符**（缺规范 `Assisted-by:` 行、含 `## Problem` 模板小节、超长度软线 41 行/2070 字符）与 2 处措辞不精确，已直接改写；改后 `upstream-gate check` 从 `FAIL=5 WARN=6` 降到 `FAIL=1 WARN=3`（唯一 FAIL 是投递时才有的 U4 dedup 证据，非草稿文本问题），`redline-check` rc=0，`selftest --selftest` rc=0。

## §1 审核项与读数（改前 → 改后）

| 项 | 改前 | 改后 | 依据 |
|---|---|---|---|
| AI 披露行格式 | `Prepared with AI assistance (pi coding agent); reviewed and edited by me.`（非 `Assisted-by:` 形态，U9 FAIL） | `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`（U9 PASS） | 用户口径 + GNOME GenAI 政策（`phosh#1353`→`Phosh/phosh-dev-site!15`）；`upstream-gate` 的 `RE_ASSISTED` |
| 模板小节 | `## Problem` / `## Proposal` / `## Alternative` / `## Question`（U7 FAIL） | 删四级/二级模板段，只留标题 + 段落（U7 PASS） | `upstream-pr-etiquette` §1.5 |
| 长度 | 41 行 / 2070 字符（超 issue 硬线 40 行/1600 字符，U7 WARN×2） | **24 行 / 1540 字符**（U7 PASS） | `upstream-gate` U7；同仓 merged 中位 95–189 字符 |
| 落点组件名 | 正文未出现 `stevia`（U1 WARN） | 标题与首句含 `stevia`（U1 PASS） | 投前 5 问 #1 |
| 关键数据锚点 | 只有“about 60 C lines”，U17 FAIL（无 test-count） | `5 files, +62/-9 C lines` + `15 tests pass (7 positive, 8 negative)`（U17 PASS，锚点 `test-count`+`command`） | U17 的 `RE_SUBSTANTIVE` |
| 归因/超前承诺 | 无根因断言；有“If yes, I can open an MR” | 保留条件式提问（符合 `upstream-pr-etiquette` §2 模板），删“I can open an MR with … schema documentation”式许诺；U26 PASS、无 `RE_OVER_PROMISE` 命中 | U18/U26 |
| 方案对比 | 有 `## Alternative` 段 | 压成一句“in-tree engine 更大、每版要重编；opt-in pipe 把引擎留在外部” | `route-plan` N2 验收①（两方案） |
| 离线状态 | “The draft has only been checked offline so far.” | “Only offline checks so far.”（保留，不夸大） | U17/U18 |

## §2 事实 / 证据独立复核（全部对得上）

| 主张（草案/报告） | 独立读数 | 结论 |
|---|---|---|
| 补丁 5 文件；C **+62/−9**，含 gschema **+72/−9** | `git apply --numstat`：`gschema 10/0`、`pos-completer-pipe.c 46/9`、`pos-completer.c 11/0`、`pos-completer.h 2/0`、`pos-input-surface.c 3/0` ⇒ C 62/9、总 72/9 | ✅ |
| 对 `main`（`2160702a`）`git apply --check` 干净 | `/tmp/stevia-main`（HEAD `2160702`）`apply --check` rc=0 | ✅ |
| 对 `v0.59.0` 干净、`pos-input-surface.c` 偏移 −17 行 | `/tmp/stevia-v059-check` `apply --check --verbose` rc=0，报“块 #1 成功应用于 2552（偏移 -17 行）” | ✅ |
| `pos-completer-pipe.c` 在 v0.59.0 与 main 逐字节相同（sha256 `1584e02d…`） | 两侧 sha256 均为 `1584e02d44e6e73c…`（`pos-completer.c` 两侧均为 `6909b7af301b07c7…`） | ✅ |
| `--selftest` rc=0：POS 7/7、NEG 8/8、legacy 阴性对照 FAIL-as-expected | 实跑：`SUMMARY: POS 7/7, NEG 8/8, legacy_negctl=FAIL-as-expected`，rc=0 | ✅ |
| `--legacy` rc=1（4/4 新行为不成立） | 实跑 rc=1 | ✅ |
| 补丁目录 `selftest.sh` 是薄包装 | 实跑 `selftest.sh --selftest` rc=0、`--legacy` rc=1 | ✅ |
| 不重复 pipe 空 stdout 越界读修复 | 补丁未触碰 `last_char = &stdout_buf[strlen(stdout_buf)-1]` 处（hunk 自 316 行后开始） | ✅ |
| “空格提交 preedit 本体 / 数字追加 / 退格删一字符” | 上游 `src/pos-completer.c:453 pos_completer_add_preedit()`：退格 `g_string_truncate` 删一个 UTF-8 字符（460–467）、数字走 `g_string_append`（477）、空格命中分隔符分支前已 `g_string_append` 并返回 TRUE（477–483）⇒ 空格实际把 preedit+空格一起提交 | ✅（措辞已修，见 §3-F2） |
| “点击候选总是追加尾随空格” | 上游 `src/pos-input-surface.c:441 on_completion_selected()`：`lookup_completion` 为空时 `g_strdup_printf ("%s ", completion)`；pipe 未实现 `lookup_completion`/`set_selected` | ✅ |
| N3：`stevia !348` 已 merged（marge-bot，1 commit）等口径 | 本审核不做网络复核（不改 API 读），交叉核对三份报告彼此一致：`recheck` §0/§1/§2 与 `inventory` §2（`stevia-127-cleanup-20261203`=`!348` 已合 12-04）、`route-plan` §4 阻碍 ⑥ 的“待 N3 复核”已被 `recheck` 收口 | ⚠️ 一致（未重查 API） |
| N1：0.46 补丁实数 11 枚 | `find patches-userland/zh-ime-rime-20261123 -name '*.patch' \| wc -l` = **11**，目录/文件名与清单表逐枚一致 | ✅ |

## §3 审核发现与已做的修订

- **F1（P0，已改）`issue-draft.md` 三处硬门不符**：缺规范 `Assisted-by:` 行（U9 FAIL）、含 `## Problem` 模板小节（U7 FAIL）、41 行/2070 字符超软线（U7 WARN×2）。→ 重写为 24 行/1540 字符、无模板段、末尾 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`。
- **F2（P2，已改）措辞不精确**：原文“space commits the raw preedit”/README“空格提交原始 preedit”与上游实现不完全一致（空格会被先 append 进 preedit 再整体提交，即带尾空格）。→ issue 改为“space commits the preedit text itself”，README 改为“空格把 preedit 连同空格原样提交、数字追加进 preedit、退格只删一个 UTF-8 字符，命令看不到这些键本身”。
- **F3（P2，已改）README/报告对 `selection=false` 的断言过强**：补丁里控制行解析（`on_communicate_finish` 的 `\x1f` 分支）与 `composes_by_itself` 置位**未**按 `selection` 门控，只有选词键短路（`is_selection`）受门控。所以“逐字节相同/完全一致”只在 helper 不输出 U+001F 前导行时成立。→ README 与 `reports/ime-pipe-selection-protocol-20261220.md` §1 均改为限定表述（未改补丁语义，符合“不改补丁语义除非数字/说明不一致”）。
- **F4（P2，仅记录）投递前仍缺 `upstream-gate` 三项在线证据**：`check` 唯一 FAIL = **U4 缺 `--dedup-evidence`**（另 WARN U6 `--channel-evidence`、U12 `--flood-evidence`）。这三项是**投递时**动作，本审核按“不发送/不评论”不代跑；投前须对 `World/Phosh/stevia` 跑 `upstream-gate probe/dedup/flood`（dedup：state=all、不限时间、同义词≥3、issue+MR 两边，关键词例：`pipe completer`、`selection`、`candidate`、`rime`）并连同 `--preference-evidence`（route 维：先设计后代码）一起过 `check` 出 receipt。
- **F5（P2，仅记录）人工门未过**：`upstream-pr-etiquette` §6 要求每份外发文本经用户人工润色 + 逐字确认；`route-plan` N2 的人工门是 issue 与 MR 分开批。本次修订后的 `issue-draft.md` 仍是待放行草稿。

## §4 复现命令

```sh
cd /home/xuqianhui/projects/armlinux-ime
f=patches-userland/zh-ime-pipe-selection-20261220/issue-draft.md

# 文本硬线
awk 'END{print "lines="NR}' "$f"; wc -m < "$f"      # 24 / 1540

# 门禁（--no-receipt，不真发；--preference-evidence 为本次审核临时件）
cat > /tmp/ug-prefs-stevia.json <<'EOF'
{"repo":"World/Phosh/stevia","applied":[{"dimension":"route","gate":"upstream-pr-etiquette §2（先问后写）","evidence":"issue-draft 只提设计问题，声明仅离线检查"}]}
EOF
~/.pi/agent/bin/upstream-gate check --draft "$f" --channel gitlab --kind issue \
  --repo World/Phosh/stevia --no-receipt \
  --placement "stevia: pipe completer 协议层" --motivation "CJK 后端无法表达选词/无尾空格提交" \
  --env "stevia main 2160702a + v0.59.0" --repro "offline selftest POS 7/7 NEG 8/8" \
  --changes "pipe completer 加 opt-in selection 协议 + schema key" \
  --reuse "PosCompleterPipe lifecycle / feed_symbol / on_communicate_finish" \
  --topic-count 1 --reviewed-by xuqianhui --preference-evidence /tmp/ug-prefs-stevia.json
# 期望：FAIL=1（仅 U4 dedup 证据）WARN=3（U6/U10/U12）

# 外部文本红线 + 本机路径/机型词
grep -nEi 'y700|/home/|/tmp/|armlinux|xiaomi|redmi|pipa|机型' "$f"; echo rc=$?   # rc=1（0 命中）
python3 tools/redline-check.py                                                     # rc=0

# 离线判据
bash patches-userland/zh-ime-pipe-selection-20261220/selftest.sh --selftest        # rc=0, POS 7/7 NEG 8/8
bash patches-userland/zh-ime-pipe-selection-20261220/selftest.sh --legacy          # rc=1（阴性对照）

# 补丁数字与应用（本地只读快照）
P=$PWD/patches-userland/zh-ime-pipe-selection-20261220/0001-pipe-completer-selection.patch
git -C /tmp/stevia-main apply --check "$P"; echo main_rc=$?                        # 0
git -C /tmp/stevia-v059-check apply --check "$P"; echo v059_rc=$?                  # 0
git apply --stat "$P"                                                              # 5 files, 72+/9-
```

## §5 边界

- 未发送、未评论、未开/改 issue/MR、未 push（含不 push `armlinux-ime` 远端；本地仅一次中文标题提交）。
- 未改 `y700-elden`（本审核报告除外，且不 commit）；未改 `armlinux-phosh`；未碰设备、未运行 stevia 进程。
- 未改补丁语义（`0001-pipe-completer-selection.patch` 字节不变）；只改 `issue-draft.md`、`README.md`、`reports/ime-pipe-selection-protocol-20261220.md`。
- 未重查 GitLab API（N3 读数按报告交叉一致性核对，标注为“未重查 API”）。
