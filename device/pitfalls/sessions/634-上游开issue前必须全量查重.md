# #802 上游开 issue 前必须跑「全量查重」：只看最近 N 条 ⇒ 重复三年前的同题件（p-m-s#143 撞 #26）

**结论**：开 issue/MR 前的查重**时间窗口不能设下限，状态必须含 `closed`，同义词至少 3 组，issue 与 MR 两边都要查**。
只看「最近 100 条（按 `updated_at`）」会**系统性漏掉**「多年前提出、后来无人推进」的老件 —— 而那正是最常被拿来
「See #NN」的那类。

**事故（2026-11-30 / 12-01，real）**

| 项 | 读数 |
|---|---|
| 我方开的 | `World/Phosh/phosh-mobile-settings#143`（2026-11-30T12:18:39Z，`force-adaptive` 的 UI 落点） |
| 被关闭 | 2026-11-30T14:49:53Z |
| 关闭原话 | 「See **#26**, it should have everything you ask here. It also links to a (closed) draft MR.」 |
| 事实上的同题件 | **`#26` `Allow to mark applications as adaptive`**，**`guidog` 本人 2023-05-23 开的，仍 opened**；正文直指 `sm.puri.phosh.gschema.xml#L27` |
| 关联的既有尝试 | **`!78` `Draft: Create new Applications panel`**（2023-10-05 → 2024-10-15 closed） |
| 我们为何没看见 | `scripts/upstream-context-mining.py --issues` 原实现 = `per_page=n` + `order_by=updated_at` ⇒ 只取「最近 N 条」；`#26` 最后活动 2023-10-05，**不在样本里** |

**修复（已落地，2026-12-01）**

- **①** `scripts/upstream-context-mining.py`：
   - `mine_issues` 改**分页拉全量**（`get_paged`，按 `created_at` 升序），`--since` 只在明确要缩窗时用；
   - 新增**查重硬门** `--find "词1,词2,词3"`：`state=all`（含 closed）、不限时间、issue+MR 各查一遍、命中即 `rc=1`，并打印「类型/号/创建/最后活动/状态/标题」。
- **②** 技能 `.pi/skills/upstream-pr-etiquette/SKILL.md` §1.6：四条硬要求（不限时间 / 含 closed / ≥3 组同义词 / 两边+邻近仓）。
- **③** 命中之后的写法：**不开新件**，去老件里增量发言，首句写明「已读过 #NN / !NN」。

**实测（本条自证，2026-12-01）**

```bash
HTTPS_PROXY=127.0.0.1:7890 scripts/upstream-context-mining.py \
  --project World/Phosh/phosh-mobile-settings --find "force-adaptive,adaptive,mobile friendly"
```

读数：命中 11 个对象，其中 `p-m-s` issue 26（2023-05-23）与 closed draft MR 78（2023-10-05）都被列出 ⇒ 门有效。

顺带对另三条在飞件跑过同样的门：`stevia` 命中 `#96/#127/!344`（`#96` 需人判是否相关）、
`phoc` 命中 `#125`（2020-04-09 至今 opened，我们已挂它）、`phosh` 命中 36 条（多为 2018–2021 的
显示缩放老 issue，需逐条判是否与 `!2005` 同题）。

**同族**：`PITFALLS #724`（查缺口必须查维护者树）—— 都是「样本窗口选错，红绿都不可信」。

====
