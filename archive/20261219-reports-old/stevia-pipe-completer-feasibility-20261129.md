# stevia 0.59 pipe completer 顶替 RIME 前端：可行性实验报告

> 2026-11-29 ｜ 可行性实验 lane ｜ 只读源码 + 本报告 + 一个 PoC 脚本（`reports/artifacts/stevia-pipe-20261129/rime-pipe-backend.py`）。
> 上游树 = `build/sync-stevia-20261129`（v0.59.0）；旧 9 枚补丁 = `patches-userland/zh-ime-rime-20261123/`（顺序见其 `BUILD.md` §1）。
> 未编译 stevia（无需：协议可从源码逐字判定），未 take build-slot。

## 0. 结论（一页）

**判定：半可行（b 偏 a）**。pipe completer（`src/completers/pos-completer-pipe.c`，407 行）的协议只有一件事：**stdin 收整个 preedit、stdout 收换行分隔的候选列表**，且**每个 preedit 变化重新 spawn 一次性进程**（`:354-359` spawn、`:367` `communicate_utf8_async`）。它能表达「候选列表」，**不能表达**「空格/数字选词上屏首选」——分隔符走的是 `pos_completer_add_preedit()`（`pos-completer.c:452-486`）的「分隔符 ⇒ 把**原始拼音**原样 commit」分支（`pos-completer-pipe.c:336-337`），候选引擎全程没有插话机会；候选条点击回落到 `set_selected`/`lookup_completion` 默认实现（均未实现 ⇒ `pos-completer.c:401-402`/`:273-274` 返回 FALSE/NULL），于是 `on_completion_selected`（`pos-input-surface.c:441-464`）提交「候选+尾随空格」，中文不能接受。此外 0.59 的 completer 活跃判据仍吃客户端 `COMPLETION` hint（`pos-input-surface.c:1537`、`:2562` purpose 判定），旧 `0005` 的「自组词 completer 恒活跃」问题对 pipe 原样存在。

**因此 597 行 `rime/0003` 不能降为「脚本 + 一条 gsettings」；最小可行形状 = 常驻 librime daemon + pipe 脚本做瘦客户端 + 一枚 ~30 行上游补丁**（给 PosCompleterPipe 增加「在提交前把 preedit/分隔符/选词键交给脚本裁决」的协议扩展，见 §3(b)）——这一枚小补丁正是该给上游提的形状。若坚持零补丁纯 pipe：拼音整串→候选→**点候选条选词**可用（但会多一个尾随空格），空格上屏首选/数字选词/RIME 退格语义全部丢失，不构成可用的中文输入法。

工作量估计：daemon（librime_api 包一层 unix socket，~200–300 行 C 或 Python+cffi）+ pipe 瘦客户端脚本（~30 行）+ 上游小补丁（~30 行）+ gsettings/部署 = **约 1–2 个工作日**（对照：按 §7(b) 重放 in-tree completer ~250–350 行且每次升级重打）。

---

## 1. 问题一：pipe completer 的协议（逐字证据）

文件：`build/sync-stevia-20261129/src/completers/pos-completer-pipe.c`（下称 pipe.c）；schema：`data/mobi.phosh.osk.gschema.xml:122-129`（schema `mobi.phosh.osk.Completers.Pipe`，path `/mobi/phosh/osk/completers/pipe/`，key `command` type `s`，default `'cat'`；描述原文："read the preedit from standard input and output possible completions newline separated on stdout"）。

1. **发什么**：每次 preedit 变化（`feed_symbol`，pipe.c:330）且 preedit 非空 ⇒ 把**整条 preedit 字符串**通过 `g_subprocess_communicate_utf8_async`（pipe.c:367-372）写给 `command` 的 stdin，写完即关闭。不是逐键增量子串，是全量 preedit。
2. **期望收什么**：stdout 一次性 UTF-8 文本；末尾单个 `\n` 被去重（pipe.c:315-317），再按 `\n` `g_strsplit`（pipe.c:319）成 `completions` strv。**字段语义 = 纯文本候选，一行一个，无序号、无注释列、无分页标记、无控制转义**（stderr 仅 `g_warning` 透出，pipe.c:323-324，不参与协议）。
3. **进程生命周期**：`command` **每次查询 spawn 一个新进程**（pipe.c:354-359），上一个未退出的被 `g_subprocess_force_exit` 杀掉（pipe.c:352-353 "Killing slow"）⇒ 子进程**无会话状态**，状态必须外置（见 PoC 的 flock/json 演示；真实落地 = 常驻 daemon）。
4. **三件事逐项**：
   - 候选列表：**支持**（上述）。
   - 选中回填：**不支持**。候选条点击路径 `on_completion_selected`（`pos-input-surface.c:441-464`）：`pos_completer_lookup_completion`（pipe 未实现 ⇒ `pos-completer.c:273-274` 返回 NULL）→ `send = g_strdup_printf ("%s ", completion)`（`:455`，**尾随空格**）→ `pos_completer_set_selected`（pipe 未实现 ⇒ `pos-completer.c:401-402` FALSE）→ 走 `pos_input_method_send_string(send, TRUE)` 上屏。即点「你好」会上屏「你好 」。
   - 翻页：**不支持分页协议**。一次响应返回的候选数不限（一行一个），全部塞进 `completions`；0.59 候选条已吸收 0006 的滚动半边（`pos-completion-bar.c:48` GtkScrolledWindow），但 `page_prev/page_next` 翻页按钮 0 命中（rebase 矩阵 §2.3 S4 判据复跑确认）。
5. **一次能返回几页**：协议无「页」概念；理论上一次可返回任意多行。实践约束是候选条 UI 宽度/滚动，不是协议。

## 2. 问题二：0003/0004/0006 用到的接口 → pipe 能否表达

0003 本体（`rime/0003-…wiring.patch` 内嵌 `pos-completer-rime.c`，400 行）用到的 PosCompleter 面：

| 0003 用法（补丁行号） | 0.46/0.59 接口 | pipe 可表达？ |
|---|---|---|
| 空格 = 上屏首选（0003 内 `pos_completer_rime_commit(self,0)`，分隔符分支 `:368-378`） | `feed_symbol` 里在 `add_preedit` **之前**拦截 | **否**：pipe.c:336-337 先走 `add_preedit` 分隔符⇒commit **原始 preedit**；脚本收不到「这是空格」这个事件（stdin 只有 preedit 文本） |
| 数字 1..9 选第 N 候选（`:351-360`） | 同上 | **否**：数字被 append 进 preedit（`pos-completer.c:477`），变成新的查询串 |
| 退格 = RIME 语义（退音节/候选，`:331-347`，`process_key(XK_BACKSPACE)`） | `feed_symbol` 拦 `KEY_BACKSPACE` | **否**：`add_preedit`（`pos-completer.c:460-467`）固定删一个 UTF-8 字母；脚本只收到删完后的 preedit，无法区分「删了字母」之外的动作，也无法退音节 |
| 候选+标点一次提交（`:371-375` `commit-string(候选+标点)`） | `commit-string` 信号 | **否**：pipe 的 commit-string 只在分隔符分支发**原始 preedit**（pipe.c:337） |
| 组词中把 KEY_* 交回 OSK / 极端路径原样提交（`:381-397`） | `feed_symbol` 返回值 | 部分：pipe 对 `KEY_ENTER` 交回（pipe.c:341-343），其余一致，但同样吃不到选词语义 |
| preedit 展示 | `notify::preedit` / `get_preedit` | 支持（pipe.c:112-128） |
| `update` 信号（删 surrounding 后换 preedit，`pos-completer.c:184-202`） | `g_signal_emit_by_name(self,"update",…)` | **否**：pipe 从不 emit `update`（全文件 0 命中）；故 `delete_surrounding_text` 路径（`pos-input-surface.c:518-526`）pipe 用不上 |
| `commit-string` 带 before/after（0006/S9 退格走的 `delete_surrounding_text(1,0)`） | `pos-input-method.c:549-565` | pipe 固定发 `(preedit,0,0)`（pipe.c:337），无删除参数 |

0004（userdir fallback）与 0006（翻页按钮）都是 in-tree completer/UI 的伴随补丁：0004 依赖 in-tree completer 读 gsettings，pipe 方案下由 daemon 读自己的配置即可表达；0006 的翻页按钮是 UI 补丁，与 completer 种类无关，仍需单独重放（B3 双轨）。

**不能表达的点汇总（硬缺口）**：① 分隔符/数字/退格的「选词裁决」权（脚本永远只拿到 preedit 文本，拿不到键事件语义）；② 候选点击的无空格回填（`set_selected`/`lookup_completion` 未实现）；③ `update`/`delete_surrounding` 通路；④「自组词 completer 恒活跃」（0005 问题在 0.59 原样存在：`pos-input-surface.c:1537` `enable = hint & COMPLETION`、`:2562` 仅 purpose==normal；pipe 无 name 通道声明自己是自组词 completer）。

## 3. 问题三：落地形状与上游补丁形状

**(a) 若接受一枚 ~30 行上游补丁（推荐）**——最小落地形状：

- **常驻 daemon**（用户会话级，`librime_api` 包 unix socket，~200–300 行）：持有 Rime session，收 `{preedit, key-event}` 请求，回 `{candidates[], commit_text?, consume?}`；启动时按 0004 语义读 `$XDG_DATA_HOME/rime`。
- **pipe 脚本**（~30 行 sh/python 瘦客户端）：stdin preedit → 向 daemon 查候选 → 换行打印。
- **gsettings**：`gsettings set mobi.phosh.osk.Completers.Pipe command '/usr/bin/elden-rime-pipe-client'`；候选条点击问题由 daemon 记录最近候选映射、脚本把候选编码进返回行规避？——不行，点击上屏在 OSK 侧拼 `%s `，仍需补丁。
- **上游补丁形状（一段话）**：给 `PosCompleterPipe` 增加一个可选的扩展应答格式——若某行以约定前缀（如 `\x1f` 分隔的 `commit\t<text>\t<preedit>`）开头则解析为「提交该文本/替换 preedit/消费该键」指令而非候选字面量，并在 `set_selected`/`lookup_completion` 缺省实现里先问一次 pipe 进程；这样分隔符与选词语义仍由后端裁决，pos-input-surface.c 零改动，与现有 `cat` default 完全兼容。这个补丁 + 0005 等价的「completer 声明自组词」字段（或干脆 `Pipe` 也判 `command` 非空即恒活跃）是上游投递件。
- **0.59 上验证**：设备无需升级 stevia 主程序即可先验协议——把 PoC 脚本装进现机？不行，现机是 0.46 无 pipe completer。验证 = 在 0.59 树 meson 编译（不装机，跑 `src/completers/` 单测或 `phosh-osk-stub` 在 XDG 下手工拉起）+ `gsettings` 指向 PoC 脚本，qemu/桌面手工打拼音看候选条。需编 0.59 时才 `build-slot take y700-elden:stevia-pipe --jobs 4`。

**(b) 纯 pipe 零补丁**：不可行（§2 ①②④ 三条硬缺口），不是「难」而是协议里没有那个字段。

## 4. 问题四：附带风险

- **进程生命周期**：每键 spawn+kill（pipe.c:352-359）。脚本必须无状态、秒启；librime 初始化（加载 schema/词典 ~百 ms 级）必须留在 daemon，否则每键重启会卡输入。daemon 崩了退化为「无候选、拼音原样上屏」（pipe default `cat` 行为），不算死机，但需要 systemd user unit + 自动重拉。
- **延迟**：每键一次 fork+exec+unix 往返，aarch64 上 fork/exec ~5–15 ms，daemon 应答 <1 ms，可接受；但 `communicate_utf8_async` 期间用户再按键会**杀掉上一查询**（无去抖/合并），快速连打时候选条会闪烁刷新。
- **中文候选翻页**：一次返回全部候选；候选多时 0.59 靠滚动条（已吸收半边 0006），翻页按钮仍缺（需单独重放 0006，B3 双轨件，与本题无关）。
- **震动反馈**：与 completer 种类无关。0.59 已上游化 lfb 每键事件（矩阵 §2.3 S5：`pos_input_surface_trigger_feedback` 6 处），pipe 方案不退化；仅 0003 拦截的键（空格选词等）原来也走同一钩子，无差异。
- **gsettings 迁移**：0.59 schema 已是 `mobi.phosh.osk.*`（B5），新增一条 Pipe command 无兼容问题；但现机在版 0.46 **没有** pipe completer，落地必须先升 stevia——这正是 §7(b) 那个「才需要升版本」的分界点。

## 5. 复现命令

```sh
# 协议
sed -n '300,372p' build/sync-stevia-20261129/src/completers/pos-completer-pipe.c
grep -n 'Completers.Pipe' -A8 build/sync-stevia-20261129/data/mobi.phosh.osk.gschema.xml
grep -n 'set_selected\|lookup_completion' build/sync-stevia-20261129/src/pos-completer.c   # :273 :401 缺省返回
sed -n '441,464p' build/sync-stevia-20261129/src/pos-input-surface.c                        # 点候选 → '%s '
sed -n '452,486p' build/sync-stevia-20261129/src/pos-completer.c                            # 分隔符⇒原样commit
# PoC（协议形状，无 librime）
echo -n nihao | python3 reports/artifacts/stevia-pipe-20261129/rime-pipe-backend.py         # → 你好
# 0005 问题在 0.59 仍在
grep -n 'CONTENT_HINT\|hint &' build/sync-stevia-20261129/src/pos-input-surface.c           # :1537 :2260
```

---

**最后 5 行结论**：
1. pipe completer 协议 = 「stdin 全量 preedit / stdout 换行分隔候选 / 每键一次性进程」，只覆盖候选列表一件事。
2. 空格选首选、数字选词、RIME 退格、点击回填（无尾随空格）、`update`/delete_surrounding —— 五点 pipe 协议**均不可表达**，纯 pipe 零补丁路线判 **不可行**。
3. 可行最小形状 = 常驻 librime daemon + pipe 瘦客户端 + **一枚 ~30 行上游补丁**（pipe 应答格式加 commit/selected 指令 + 自组词恒活跃声明）；`rime/0003` 的 597 行由此降为 daemon(独立件) + 补丁(30 行) + gsettings(1 条)。
4. 工作量 ~1–2 天；主要风险 = daemon 生命周期管理与每键 fork 延迟；震动不退化；翻页按钮仍需单独重放 0006。
5. 产物：`/home/xuqianhui/y700-elden/archive/20261219-reports-old/stevia-pipe-completer-feasibility-20261129.md`；PoC：`/home/xuqianhui/y700-elden/reports/artifacts/stevia-pipe-20261129/rime-pipe-backend.py`。
   Verify：`echo -n nihao | python3 /home/xuqianhui/y700-elden/reports/artifacts/stevia-pipe-20261129/rime-pipe-backend.py`（输出 `你好`）+ 上方 §5 复现命令组。
