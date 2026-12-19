# camss v3 重复核查与收口 — 2026-12-18

## 数字结论

| 项 | 读数 |
|---|---|
| 判定 | **v3 重复（已被维护者树覆盖），撤下、不发 v4** |
| 维护者树等价 commit | `e7c03fedf123a` `media: qcom: camss: csid: release parent device on power-on failure`（Robert Ijtsma，committed 2026-11-27，Loic/Bryan R-b，带 `Fixes: c5af8db84c01` + `Cc: stable`） |
| 维护者树后续改动 | `e8afdb0b`（2026-11-27）`csid->id` → `csid_index(csid)`；当前 `camss-next` 的 `camss-csid.c:680-745` 已是统一 goto 标签链 + parent put |
| 我方 v3 | 2026-12-16T04:23:09Z 发出；与维护者树同函数同修复，差别仅标签名与 `put()` 参数，冲突 4 处 |
| 冲突标记归属 | 我方补丁 `grep '<<<<<<<\|=======\|>>>>>>>'` = **0 命中**；标记来自 Bryan 本地 `git diff` 合并输出，不是补丁内容 |
| 收件面 | `get_maintainer.pl --file .../camss-csid.c` = Bryan / Vladimir / Loic / Mauro + linux-media / linux-arm-msm / linux-kernel，与 v3 实发一致 |
| lore 重复核查 | `mailctl.py lore-search csid_set_power` 只命中我方 v3 + Robert v1/v2 系列 + 维护者回帖；无其他第三方等价实现 |

## 时序（为何漏掉）

- 2026-11-22/23 Robert Ijtsma v1；2026-11-24 v2（Loic/Bryan R-b）；**2026-11-27 合入 `camss-next`**（`e7c03fedf123a`）。
- 2026-11-25 本仓 `archive/20261219-reports-old/dup-check-20261125.md` 只查了 camss csiphy，未查 `camss-next`，也未按函数名查 lore。
- 2026-12-16T04:23Z 我方 v3 发出；Bryan 12-16T08:12Z 给 R-b；**12-18T11:23Z** 在 `camss-next` apply 时撞车，贴出冲突并指出 `e7c03fedf123a`。

## 已做动作

1. 2026-12-18T15:14:17Z 回信 Bryan 确认重复、请 drop、不发 v4（`out/mail-20261218/camss-dup/SENT.md`，MID `<179760685730.2015804.7178522551124367482@mail.ustc.edu.cn>`，lore 15:14:28Z 归档）。
2. SSOT 状态改为 duplicate/superseded：`TASKS/UPSTREAM.md` M4-c 行、`patches/upstream/camss-20261209/{README.md,SENT.md}`。
3. send-gate 预检新增 G11 重复门（`scripts/upstream-dup-check.py` + `versions/dup-check-trees.tsv`）：查维护者树最新提交（按改动路径 + 函数符号匹配）与 lore 外部 `[PATCH` 命中；接进 `scripts/send/preflight.sh`。

## 复跑命令

```sh
cd /home/xuqianhui/y700-elden
python3 scripts/upstream-dup-check.py --series patches/upstream/camss-20261209
# 期望：VERDICT: RED（命中 e7c03fedf123a / lore Robert 系列）
```
