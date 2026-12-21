# 手工润色清单（你亲自过一遍，10 条以内）

> 目的不是让文本更短，而是让**你能不看 AI 输出就口述每一处改动**（官方政策第 2 条）。
> 顺序 = 从上到下；每条都做完再往下。

1. **删背景综述**：任何「Wayland 没有 X 所以 Y」「在过去 N 年里…」式的起手铺垫。
   读者是 maintainer，背景他比我们熟；只要一句「哪个函数坏了、为什么坏」。
2. **删自证过程**：`I first tried…`、`First revision called…`、`As we discussed earlier…`、
   `verified twice`、复现步骤超过 2 句的部分。过程留在 commit message 或 review 线程里。
3. **删 `##` 分节与编号问题清单**：MR 描述里一个 `##` 都不要（4 仓 40 条 merged 里只有 1 条有，
   就是我们自己的 phoc!820）。有清单 = 该进 issue。
4. **删自造术语 / 会话式标题**：`Current shape`、`Questions I'd like to settle before this goes
   anywhere`、`blurp` 级形容（elegant / robust / comprehensive / seamless）。
5. **首段必须一句 why + 落点**：≤200 字符，含至少一个代码符号（函数名 / 文件 / schema key），
   说清「改在哪个函数」而不是「协议有什么约束」。首段不合格就重写首段，别改别处。
6. **保留这几条数据**（删了就没法复核）：改动所在的 `文件:行`、复现用的版本号（单一版本，
   不写 `0.58/0.59rc1` 这种并列）、构建/实测结论一行（`aarch64 cross build clean`、
   `tested on Lenovo Y700`）、issue/MR 编号（`Fixes #127`、`#125`）。
7. **`Assisted-by:` 位置**：描述正文**最后一行**，独立成行、前面空一行、不带 `---` 分隔线、
   不带段落式免责；措辞固定 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`
   （commit 里也要有，但那要 force-push —— 不在本包范围内，别顺手做）。
8. **长度重算**：
   ```
   f=patches-userland/upstream/polish-pack-20261130/phosh-2005-description.md
   tail -n +3 "$f" | awk 'END{print NR" lines"}'     # 行数，硬线 ≤30
   tail -n +3 "$f" | wc -m                            # 字符数（含换行），硬线 ≤1200
   tail -n +3 "$f" | awk '{print length}' | sort -n | tail -1   # 最长行，硬线 ≤79
   ```
   改完贴之前再跑一次，三个数都记进 README 的验收表。
9. **口述测试（最后一条，别跳）**：把光标放在描述上，不看本包草案，用一句人话说出
   每一段为什么存在。说不出理由的段 = 删掉；说不出为什么这么修 = 这段还没变成你的东西，
   回去读 diff 再写。
10. **发之前先问一句**：用 `comment-before-edit.md` 里那条 comment，等一句回复再动描述
    （guidog 2026-11-30 原话：`You'd also be better off asking *first* where these things should go`）。
