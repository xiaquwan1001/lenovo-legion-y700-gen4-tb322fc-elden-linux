# wayland-protocols sponsor 选谁：成员项目候选对比与建议（2026-12-03）

> 依据 = 上游 `MEMBERS.md` / `GOVERNANCE.md`（留档 `out/wayland-discussion-20261203/`）、我们自己的草案
> `patches-userland/wayland-protocols-nav-20261203/wp-navigation-intent-v1.xml`、`archive/20261219-reports-old/wayland-public-discussion-plan-20261203.md`。

## 1. 先把规则读准（决定「现在需不需要 sponsor」）

| 条款 | 原文要点 | 对我们的含义 |
|---|---|---|
| `GOVERNANCE §2.5.2` | 非成员提 **`staging/` 或 `stable/`** 才「may have a sponsor designated from a member project」 | **`experimental/` 不需要 sponsor** |
| `§2.3.1` | `experimental/` 在 **两周评审期**后按作者要求合入，除非有 NACK 或 WAIT | 我们今天就能开 `Draft:` MR 进 experimental，不必先有 sponsor |
| `§2.5.5` | 「The member projects **shall** provide a sponsor … upon request」 | 真要 sponsor 时是**义务**，但人选由我们请求、可一次性更换（§2.5.6） |
| `§2.2.4`（promotion 到 staging） | 需 ≥3 开源实现（1 client + 2 server 或 2 client + 1 server）；`ext_` 只需 1+1 | 我们手上有 **phoc（server，wlroots 0.20）**，还缺一个 client 实现 |
| `§2.2.8` | 需 ≥1 个 **member project 深审**（作者自己的评审不算） | 这才是 sponsor 真正的产出 |
| **`§3.1`/`§3.2`** | NACK **只能**由 `MEMBERS.md` 里的 PoC 表达；**非 PoC 只要在任何 issue/MR/邮件里「提 NACK」⇒ 至少警告、可 ban ≥3 个月** | ⚠ 我们**不能**写「I would NACK / GTK would NACK」这类句子，只能陈述技术事实与请求 |

⇒ 结论：**sponsor 是「晋级 staging 时」的事，不是准入实验级的门票**；但提前谈好，能让那条 MR 从一开始就有主。

## 2. 九个成员项目逐条评（只列与我们相关的）

| 成员项目 / PoC | 与我们的技术距离 | 能提供的实现面 | 风险 / 顾虑 | 适合作 sponsor？ |
|---|---|---|---|---|
| **GTK/Mutter** `@jadahl` `@carlosg` | **最近**：我们的桌面（phosh）与绝大多数客户端都是 GTK；`jadahl` 同时是 GTK `gdk/wayland` CODEOWNER 与 Mutter 侧 | client（GTK 报可用性 + 收 intent）+ server（Mutter 发 intent） | GNOME 习惯「工具包自己处理手势」（RAOF 那条论点的同类），可能主张不需要协议；`jadahl` 时间极紧 | **首选**（技术最近、两侧都能给） |
| **wlroots/Sway** `@emersion` `@bl4ckb0ne` | 很近：**phoc 就是 wlroots-based**（phoc 0.59 rebase 到 wlroots 0.20） | server（wlroots 发 intent） | emersion 对「再加一个协议」一贯保守、会先问「能不能不用协议」 | **次选/共同发起人**（server 侧最自然的第二实现） |
| **Chromium** `@nickdiego` `@fangzhoug` | 中：浏览器 back 是**最典型的消费者** | client（tab 历史 back/forward） | Chromium 内部已有自己的 back 手势，动机会被问「为什么不用现成的」 | 强烈建议作为**用例见证人**（不是 sponsor） |
| **KWin** `@zzag` `@Zamundaaa` | 中：Plasma Mobile 有触摸返回 | server | KWin 有自己的边缘手势策略，可能觉得增加耦合 | 备选 |
| **Qt** `@eskilblomfeldt` | 中：QtWayland 客户端 | client | 证据最弱（`MEMBERS.md` 只列 1 人，无近期 wayland 提交证据） | 观察 |
| **Weston** `@pq` | 低（参考实现，非我们的栈） | server | 极严谨，会要求最完整语义 | 适合当**技术审稿人**，不适合当 sponsor |
| **Smithay/Cosmic** `@drakulix` | 中低 | server | 生态小 | 备选 |
| **Mir** `@RAOF` | 低 | server | **RAOF 已公开质疑过我们的前提** | 不作 sponsor；但他必须被提前告知关系（!229 关系判定会用到） |
| **mesa** | 无关 | — | — | 不相关 |

## 3. 建议（具体到「先找谁、说什么」）

**Sponsor = GTK/Mutter（`@jadahl`）**，理由三条：① 我们的栈（phosh + GTK 客户端）与他负责的面重合最多；② 一个 sponsor 能同时给出 client（GTK）与 server（Mutter）两侧实现意见，正好覆盖 §2.2.4 的「1 client + 1 server」；③ 他的评审就是我们最需要的那种「工具包侧能不能用」。

**同时请 `@emersion`（wlroots/Sway）做 compositor 侧第二位评审**：phoc 是 wlroots-based，wlroots 的 ACK 对我们最有说服力，而且他回得快。

**`@nickdiego`（Chromium）只作用例见证**：一条「浏览器 back 历史就是这种 intent 的天然消费者」比我们说十句都有用。

**动作顺序**（都不必等 sponsor 到位）：
1. 先把 **Draft MR 进 `experimental/`**（两周评审期，无需 sponsor）；
2. MR 描述里写「Seeking a member project sponsor for eventual promotion to staging; GTK/Mutter approached」；
3. 同轮在 #343 跟一句「关系与 !229 的判定（见另一份报告）」；
4. 收到任何 member PoC 的技术意见就**当作 sponsor 线索**推进（§2.5.6 允许换一次）。

## 4. 话术硬约束（避免踩 §3.2）

- 永不出现「NACK」这个词（除了引用条文时说明「我们不是在表达 NACK」）。
- 请求句式：「Would you be willing to review this from the {client,compositor} side? If it lands, we would ask {project} to sponsor promotion to staging.」
- 作者身份如实披露（AI 辅助 + 本人校对），不吹实现数量；phoc 侧实现要能指到具体分支与判据。
