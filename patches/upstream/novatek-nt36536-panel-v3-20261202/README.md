# novatek-nt36536 panel **v3**（2026-12-02，**未投递**）

> 触发 = sashiko 对 v2 1/4 的 `[Low]`（key `55207fc6705a74c6`）：`csot_pp8807hb1_1_modes[]`
> 里新增的 40Hz 条目排在 30Hz（VFP 10226）之后，与 commit message 自述「highest to lowest」矛盾。
> 上一代 = `../novatek-nt36536-panel-v2-20261201/`（已投，`SENT.md`）。

## 本版唯一改动（1/4）

`drivers/gpu/drm/panel/panel-novatek-nt36536.c` 的 `csot_pp8807hb1_1_modes[]`：
915552 KHz 族由 **120/60/30/40/24** 改为 **120/60/40/30/24**（40Hz 块整体前移到 30Hz 块之前，
数组里 1064606.4 KHz 起的更高 clock 条目不动）。diff 由 1 个 hunk 变 2 个 hunk，插入行数仍 22。
2/4–4/4 **diff 段逐字未变**（只有 `index <blob>` 行因前一枚改内容而变），subject 前缀 v2→v3。

## 门禁（本轮实跑，原始输出在 `logs/`）

| 门 | 命令 | 结果 |
|---|---|---|
| G1 落树 | `/tmp/nvt-v3/apply` @ v7.4-rc5 `fe6ff8d5d675c`：`git apply --check` 逐枚 + `git am` 全 4 枚 | **4/4 rc=0**，`git diff --stat` = 1 file, **58+/16−**（与 v2 同） |
| G2 checkpatch | `perl scripts/checkpatch.pl --strict --no-tree --no-signoff`（cover + 4 枚） | **0E/0W/0C** ×5（`logs/checkpatch.log`） |
| G3 msg-style | `python3 scripts/msg-style-check.py <dir>/` | 4 枚 patch 全 **OK**；cover **RED**——三条与 v2 完全同因（subject 83>75、正文 41 行>30、段落 9>3，均由「系列标题 + 两段 changelog」结构化构成），见 `logs/msg-style.log` |

## 文件

| 文件 | 说明 |
|---|---|
| `v3-0000-cover-letter.patch` | cover（沿用 v2 正文 + 新增 `Changes in v3:` 一句 + AI 披露照旧） |
| `v3-0001-…add-40Hz-and-24Hz-modes.patch` | **本版唯一有 diff 的补丁** |
| `v3-0002…0004` | diff 段与 v2 逐字相同（见 `logs/checkpatch.log` 与报告里的 sha256 对照） |
| `logs/` | checkpatch / msg-style 原始输出 |

## 未做 / 下一步

- 未发信（本轮口径：只备件）。发送需先过 `scripts/send-approval.sh --request`。
- 若采取 4/4 的「保留 `novatek_enable()`」路线（见 `out/mail-20261202/panel-4of4-reply-A.draft.txt`），
  4/4 的 commit message 第二段需改一句（bot 指出的 `funcs->prepare==NULL` 反例），**本目录未改**。
