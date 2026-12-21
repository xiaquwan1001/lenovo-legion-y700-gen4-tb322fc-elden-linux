# 第四十一轮（2026-12-07）PLAN —— H15 备料（phosh#1165 回帖 + MR 立项）+ D10 r41 + H1 频率门复核

> 交接 brief 的剩余项：① 常设 D10（窗口起点 `2026-12-06T22:23:48Z`，bot-review 间隔 ≥30 min）；② 可选文档下沉；
> ③ T82 等上游。本轮自主动作取 ① 与「H15 备料」（brief 未列但 HUMAN.md 明写「我方回帖/描述草稿待出」= 人门的前置件，
> 备料属 P2 自主面），文档下沉本轮不做（价值低于 H15 备料，留后续轮）。
>
> 时间轴约束（硬）：r40 的 bot-review 跑在 `~22:23Z` ⇒ 本轮**最早 22:53Z** 才可再跑（间隔 ≥30 min）；
> H1 频率窗口按 UTC 日界 ⇒ 12-07 名额要到 `2026-12-07T00:00Z` 才真正开（`send-rate.py` 以 UTC 日计）。
> 故本轮顺序 = 先做本地备料（无网络写面），到点再跑网络只读 lane。

## lane 表

| lane | 目标 | 执行者 | 写面（互斥） | gate | 资源 |
|---|---|---|---|---|---|
| **a** H15 备料 | `phosh#1165` 回帖草稿（口径翻转 + AI 披露）+ 完整 MR 描述草稿 + MR 实现范围（按 0.58 原型对照上游可接受面）+ `TASKS/next/T84.md` 追加立项段 | L0（本地起草） | `out/gitlab-20261207/*`（新建）、`reports/h15-phosh-rotation-mr-scope-20261207.md`（新建）、`TASKS/next/T84.md`（追加）、`TASKS/HUMAN.md`（H15 行指针） | `bash gate.sh --lane a` | 纯本地 |
| **b** D10 r41 巡检 | 窗 `2026-12-06T22:23:48Z → 现查时刻`：USTC 三箱 + GNOME/Mobian/GitHub 对象 + lore 在飞线程 + bot-review 全树一次 | L0（只读，复用 `/tmp/d10r40/*` 脚本口径） | `reports/d10-monitor-r41-20261207.md`（新建）、`TASKS/dim/D10.md`（只追加 1 行表行） | `bash gate.sh --lane b` | 网络只读，串行 |
| **c** H1 频率门复核 | 12-07 UTC 名额复核：`send-rate.py --check --from-send-sh wcn7861-bt-v4/SEND.sh --date 2026-12-07` + `send-preflight.sh`（树 `/tmp/pf-v4`）+ 三道核对 | L0（只读/本地 build） | `patches/upstream/wcn7861-bt-v4-20261206/GATES.md`（追加一段现查） | `bash gate.sh --lane c` | build 轻（≤1 min） |
| **e** D10 r42 巡检 | 窗 `2026-12-06T22:56:46Z → 现查时刻`：同上五面 + bot-review（距 r41 已 ≥30 min） | L0（只读） | `reports/d10-monitor-r42-20261207.md`（新建）、`TASKS/dim/D10.md`（只追加 1 行） | `bash gate.sh --lane e` | 网络只读 |
| **d** 文档下沉第 7 刀 | `TASKS/NEXT.md` §4.0a 四条已收口长行（`T57`/`T104`/`T105`/`T106`）逐字下沉 + 就地指针 | L0（本地） | `TASKS/NEXT.md`、`TASKS/sessions/2026-12-07-§4.0a收口行下沉-c.md`（新建）、`reports/doc-trim7-20261207.md`（新建） | `bash gate.sh --lane d` | 纯本地 |

**顺序**：a（本地，不占网络）→ 等 ≥22:53Z → b → d（本地）→ 等 ≥00:00Z（12-07 UTC 日界）→ c → 收尾。
**禁止**：任何 lane 不得 SMTP / 不得 issue·MR 评论 / 不得 push / 不得 `git add`；设备零写入。

## 判据

- **a**：① `out/gitlab-20261207/phosh-1165-reply.md` 在盘，fenced 正文 `wc -m` ≤ 1200 且首段含 AI 披露与「written by me, reviewed by tool」口径；
  ② `out/gitlab-20261207/MR-DESCRIPTION.md` 在盘，≤ 1200 字符 / ≤ 30 行，含 `Closes #1165` 与 Assisted-by 行；
  ③ `reports/h15-phosh-rotation-mr-scope-20261207.md` 含「原型（sysfs 轮询）不可直接上游 + 改用 D-Bus 离散 orientation + 自管 dwell」的判据与文件清单；
  ④ `TASKS/HUMAN.md` H15 行指针指向 ①②；⑤ 阴性对照 = 草稿里不得出现「已发送/已评论」字样。
- **b**：同 r40 gate A 形态（窗口起止、五面数字结论、`rc=N`、需动作清单、零外发自查行），另加：本行 `TASKS/dim/D10.md` 追加行指向报告。
- **c**：`send-rate.py` 逐键读数落盘（10 键）；preflight 退出码如实记（`PREFLIGHT_OK` 或失败原因）；**不含任何发送动作**。

## 收尾（L0）

`bash gate.sh --all`、`~/.pi/agent/bin/docs-health --brief`、`scripts/check-doctor.sh` ⇒ FAIL=0；`git commit` 后交棒。
