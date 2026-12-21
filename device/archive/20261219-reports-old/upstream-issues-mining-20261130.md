# 上游 issue 面语境提取 + **官方 GenAI 政策**（T79 补齐，2026-11-30）

> 上一轮只挖了 MR（`archive/20261219-reports-old/upstream-context-mining-20261130.md`）；本轮补 issue 标签面，并在其中**挖到官方 AI 政策**。
> 工具：`scripts/upstream-context-mining.py --issues`（本轮新增，只读 GET，缓存复用）。
> 全量命令：
> ```bash
> export UCM_CACHE=/tmp/ucm-cache
> scripts/upstream-context-mining.py --project World/Phosh/phosh --issues --n 100 --state all --quotes
> scripts/upstream-context-mining.py --project World/Phosh/phoc  --issues --n 100 --state all
> scripts/upstream-context-mining.py --project World/Phosh/phosh-mobile-settings --issues --n 100 --state all
> scripts/upstream-context-mining.py --project World/Phosh/phosh --self-issue 1353   # 官方 LLM 政策讨论原文
> ```

---

## 0. 最重要的发现：项目**已有书面 GenAI 政策**（我们之前按猜测写的口径要改）

- 出处：`phosh#1353`（「LLM policy」，closed，6 条 note）里 guidog 指向 **`https://codeberg.org/Phosh/phosh-dev-site/pulls/15`「Add contributing guidelines」**（`state=open`，head sha `91925bb5…`，2026-10-29 最后更新）。
- 政策全文（PR diff 逐字，`content/docs/development/contributing-guidelines.md`，41 行）：

> 1. **All genAI usage in any form must be disclosed.** You must state the tool you used (e.g. Claude Code, Cursor, Amp, ChatGPT) along with the extent that the work was AI-assisted. **Add `Assisted-by:` lines to the relevant commits and the merge request description.**
> 2. The **human-in-the-loop must fully understand** the contributed code. If you can't explain what your changes do … without the aid of AI tools, do not contribute.
> 3. Issues and discussions can use AI assistance but must have a **full human-in-the-loop** … genAI is very good at being **overly verbose and including noise** … Humans must do their research and **trim this down**.
> 4. **No AI-generated media** (images, videos, audio). Text and code only.
> 5. You must be certain that the contributed code can be distributed under the project's license（DCO 强要求）。

- guidog 对政策的定位原话（`phosh#1353`）：「if the submitter is able to fully grasp the submitted content, it is reworked so that it can stand on its own and we have the impression that they're able to maintain it … it's kind of okay」「our main goal should be to **protect the project maintainers from slop** and to encourage interaction with the community」。
- **对我们四条实际影响**：
  1. **必须披露，而且披露位置是「commit + MR 描述」**（`Assisted-by:` 一行），不是「只在 commit 里」—— 上一轮我按「正文不写 AI」拟的口径**偏保守且不合政策**，本轮已改（技能 `upstream-pr-etiquette` §4）。
  2. 「不写 AI 段落」仍然成立 —— 政策要的是 `Assisted-by:` 一行标注，不是长免责声明；与 guidog 反感的「talk to AI」式长文不矛盾。
  3. **人工必须能解释代码** ⇒ 投前自检加一条：「不看 AI 输出，能否口述每处改动的为什么」。
  4. **AI 生成图片/截图禁用** ⇒ 验收证据必须是 `grim` 真截图、真 `coredumpctl` 栈；不能用生成图。
- PR 仍是 `open`（2026-11-30）；但它是维护者**引用为准**的成文口径，且与 `phosh!2013`/`phoc!820` 的口头要求一致 ⇒ **立即按它执行**，不需要等合并。

---

## 1. issue 面数字（3 仓各 100 条 issue，state=all）

| 仓 | 有 label 的 issue | 维护者回复命中「归属/层级」 | 命中「要证据」 | 其他 |
|---|---|---|---|---|
| phosh | 32/100 | **16** | 11 | workaround 4、motivation 3 |
| phoc | 29/100 | **28** | 15 | workaround 4 |
| phosh-mobile-settings | 45/100 | **22** | 4 | reuse 2、verbosity 1 |

- **label 面无法当主判据**：phosh 100 条里只有 32 条有 label（`4. Newcomer`=11、`settings`=10…），phoc 29/100；label 体系在 wiki/work item 迁移后并不齐。
  ⇒ 「按 issue 标签找设计哲学」这条建议在本项目**不成立**，但「读 closed issue 的维护者回复」成立（频次与 MR 面同向）。
- **两面对齐**：MR 面 placement 命中 17 条、issue 面 16/28/22 条 —— 「落点先问」是本项目**唯一最强**的隐性规则，且维护者在 issue 里比在 MR 里更愿意讲理由（适合拿来学前置判断）。

### 1.1 issue 里可直接当教材的三条

| issue | 维护者原话（截取） | 对我们意味着 |
|---|---|---|
| `phosh#1364` | 「as this is **distro preference** and also a **workaround** the current behavior of qcom based phones (including the dubai) which can't reliably wakeup on phone calls」 | 机型/发行版偏好 ⇒ 不是 shell 默认值；与 `phosh!2013` 同一条哲学 |
| `phosh#918` | （15 条 note，含「orientation setting persist」讨论） | 同类功能在 issue 里讨论了 3 年仍未做 ⇒ 提 MR 前必须先搜 issue 历史，否则重复劳动 |
| `phoc#435` | 「for crashes please **always include a backtrace** and **check existing issues**」 | 崩溃类必须先搜重 + 附栈，否则等于噪声 |

---

## 2. 已改的产物

| 文件 | 改动 |
|---|---|
| `scripts/upstream-context-mining.py` | 新增 `--issues`（label 分布 + 维护者回复分类）、`--self-issue`；`--selftest` 仍绿 |
| `.pi/skills/upstream-pr-etiquette/SKILL.md` §4 | 改为引用**官方政策**（`Assisted-by:` 进 commit **和** MR 描述；禁 AI 媒体；人工须能解释代码） |
| `archive/20261219-reports-old/upstream-context-mining-20261130.md` §4.1 | 同上更正，并记「上一轮口径偏保守」的过程 |
| `TASKS/next/T79.md` | 待办 ①（issue 标签面）已划；披露口径更新 |

## 3. 仍未做

1. 把政策抄成投前检查表的一节并接进 `review-log.md` 头部（下一轮）。
2. `phosh#918`/`phoc#125` 这类「长期 open 的同类诉求」清单化（避免重复提 MR）：脚本可加 `--search-open --grep <词>`。
3. 在跑 4 个 MR 的描述补 `Assisted-by:`（按政策要求位置）—— **改描述前先在 MR 里问一句**，等用户放行。
