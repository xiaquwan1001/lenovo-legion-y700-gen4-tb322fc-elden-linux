# 9 键键盘的 UI 路径 + 候选词塌缩修复（2026-12-03 08:3x–09:0x）

## 1 「找不到直接进入 9 键数字键盘的按钮」——UI 路径（已实测确认入口存在）

**当前（本机已装的 `7d3291b3…` 件）的路径 = 键盘最下排左起第 2 个键：🌐（布局菜单）→ 弹层里选 `Keypad`。**

证据（机读 + 目视，都在 `out/atspi-probe/` 与对话截图里）：
- AT-SPI 树里弹层内容含四个单选项：`English (US)` / `Terminal` / `Emoji` / **`Keypad`**
  （`bash scripts/atspi-probe.sh --app phosh-osk-stevia --json` → `radio button 'Keypad'`，path `…/102`）。
- 对 path 102 发 `DoAction(0)` → 界面**真的切到 9 键数字键盘**（截图：1–9 大键 + `ABC` / ⌫ / 0 / ⏎，底部一行 🌐）；
  切回 = 数字键盘里点 `ABC`，或再走一次 🌐 → `English (US)`。
- 也就是说：**入口在（我上一轮补的「始终出现」生效了），但它的可发现性差** —— 用户要先进布局菜单。

### 为什么「直接按钮」以前没有
上游 0.59 把「键盘布局切换」统一收进布局菜单弹层，主键面没有「切到数字键盘」的独立键；
T49 的补丁当初只在 numeric 用途下把这个入口加进菜单（这就是用户一直看不到的原因）。
=> 需求收敛为：**在主键面加一枚「直连数字键盘」的键**（不经过菜单）。

### 结论（用户 2026-12-03 二次反馈后）
- **不做直连键**：用户裁定「会占用键盘空间；现在的 keypad 切换已经足够，验收通过」。
  我准备好的 `12-0010-osk-keypad-direct-key.patch`（`input-dialpad-symbolic` 键，`win.select-layout "keypad"`）
  **未应用、未入仓**（草稿只在 `/tmp`，已丢弃）。
- 保留的改进 = 上一轮的「布局菜单里始终有 `Keypad`」(`11-0009`)。

## 2 「输入 3 个以上字母时候选只剩 1–2 个」——已修（候选引擎 v5）

### 定位（设备现测，`/usr/local/bin/elden-pinyin-completer`）
| 输入 | 修前候选数 | 修后 |
|---|---|---|
| `zhongguo` | **1**（中国） | 20（中国、中国共产党、中国科学院…） |
| `shijie` | 12 | 20（+世界杯、世界各地、世界观…） |
| `nihao` | 2（你好、年号） | 20（+你、呢、泥、尼、拟…） |
| `women` | **1**（我们） | 20（+我、卧、挝、握…） |
| `jintian` | 4 | 20（+巾、筋、斤、今、津…） |
| `pingguo` | 2 | 20（+苹果公司、苹果汁、苹果电脑…） |

### 根因（代码级，`packaging/elden-userland/files/usr/local/bin/elden-pinyin-completer`）
v4 的候选只有三档：① 整串全拼**精确**命中（`shard[text]`）；② `preedit` 本身是一个完整音节时的单字；③ 按音节切分的「松散」匹配。
第③档要求**吃满整串**且 `key != text` ⇒ 3 个字母以上的串，能同时满足的词几乎只有它自己那一个精确命中，于是「打全了反而没候选」。
两个真空白：
- **前缀续词**（库里 `zhongguoren` 中国人、`zhongguogongchandang` 中国共产党… 都打不出来）；
- **首音节单字**（真实输入法会把 `ni` 的单字摆出来让你先选首字再续打）。

### 修法（v5，两段补位，只在候选没满 `LIMIT` 时生效，不改前几档相对次序）
1. **前缀续词**：扫该首字母分片里 `key.startswith(text) and key != text` 的键，每键取最高频词，按词频排；
2. **首音节单字**：取「最长可行前缀（≤6，且短于整串）」在单字索引里的字，按索引序补位。

两段都在 `main()` 里，纯本地数据、无新依赖；每键 spawn 一次、单次 < 40 ms（shard 最大 6787 键，线性扫一遍）。
部署：`install -m755 /usr/local/bin/elden-pinyin-completer`（源件在 `packaging/elden-userland/files/…`，已同步改），
pipe completer 每键重 spawn ⇒ **立即生效，无需重启会话**。

### 边界
- 前缀续词只覆盖「词库里有更长词」的情况；`nihao`/`women` 这类没有更长词条的串，靠第 2 段单字补位（够用但不是词级）。
- 不做「两半拼接」兜底（v3 那版的 `wmen`→「凹们」垃圾就是它造成的，v4 已删，本轮不复活）。
- 复核命令：`printf '%s\n' zhongguo | ELDEN_PINYIN_LIMIT=20 /usr/local/bin/elden-pinyin-completer | wc -l`。

## 3 「联想词右边一块遮挡空白 + 最右侧一个没有 icon 的按钮」——是上游行为，已修

### 定位（不是我们任何补丁造成的）
- 补全条模板 `src/ui/completion-bar.ui`（上游未改）子件顺序：`[paste] [speech] [candidates(hexpand)] [mode_button]`。
- `mode_button` 的 label 绑 `mode-symbol`，而 **`pipe` 补全器对 `mode-symbol`/`mode-menu`/`mode-actions` 全部返回 NULL**
  （`src/completers/pos-completer-pipe.c:149-158`，上游代码）⇒ 按钮恒可见但没有内容 ⇒ 就是用户看到的「没有 icon 的按钮」，
  它右侧的 margin（`margin-start/end=6`）加 hexpand 的候选区末尾，看起来像「遮挡的空白」。
- 我们的补丁清单（12 枚）里**没有任何一枚**动 `completion-bar.ui` / `pos-completion-bar.c` 的布局；这条是上游 pipe 路径的遗漏。

### 修法（本轮已上机）
- `src/pos-completion-bar.c::set_mode_symbol()`：**没有 mode-symbol 时把 `mode_button` 隐藏**
  （`gtk_widget_set_visible (mode_button, symbol && *symbol)`）。对 hunspell/presage 这类有模式的补全器无影响。
- 补丁 = `patches-userland/stevia-059-rebase-20261202/12-0011-completion-mode-button-hidden.patch`；
  件 = `out/stevia-059-rebase-20261202/phosh-osk-stevia.modebtn` = `e223f94ae85c699c55137318282202e79615f04e7478c8c61993b874032921c2`，已装到 `/usr/bin/phosh-osk-stevia`（divert/hold 未动，回滚件 `.dpkg-dist` = `23b83b5b…`）。
- 观感判据（用户目视）：补全条右端不再有空白块/空按钮；候选区与数字/回车键区对齐。

## 4 候选引擎 v5.1 最终形态（用户第二个反馈后）

| 档 | 触发 | 例 |
|---|---|---|
| ① 整串全拼精确 | `shard[text]` | `zhongguo` → 中国 |
| ② 全拼**前缀续词** | key 以 preedit 开头 | `zhongguo` → 中国共产党、中国科学院… |
| ③ 首音节单字 | 最长可行前缀在单字索引里 | `nihao` → 你、呢、泥… |
| ④ **简拼前缀**（本轮新增，用户第二个反馈） | `abbr(key).startswith(text)` | `dddd` → 弹道导弹、单打独斗、叮叮当当、地地道道、点点滴滴 |
| ⑤ 音节松散匹配（v4 原有） | 每音节至少 1 字母 | `sjds` → 神经毒素 |

- **仍然为空的情况 = 词库里没有这个词**（`kkkk` → 坎坎坷坷 不在 CC-CEDICT）⇒ 立项 **T99**（补词库，不是改匹配）。
- 曾试「按首字母猜单字」兜底，实测噪音大（k 开头索引里混进 呵/古/喝）⇒ 已删，理由写进代码注释。
