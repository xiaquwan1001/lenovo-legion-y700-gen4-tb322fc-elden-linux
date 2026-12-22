# IME/OSK 上游对象只读复核（N3，2026-12-20）

> 性质：**只读网络复核**（公开 GitLab API + 本地只读快照）；未评论、未开/改 issue/MR、未 push、
> 未改 `armlinux-phosh` 或设备、未碰 stevia 进程。
> 现查时间：**2026-12-20T07:26Z**（API 读取；`stevia` 项目 id 19269、`phoc` 16763、`phosh` 16747）。
> 凭据：只读 token 从 `~/.config/pi-auto/tokens.env` 现读（`GITLAB_TOKEN_GNOME`，未打印/未落盘）。
> 目的：核对 12-20 现查报告的 `!348`/cleanup 口径冲突；复核 `!350` unresolved；看 `stevia`/`phoc` main
> 自 12-15 后的前进量，避免 U1–U8 重复投递。

## §0 一页结论

1. **`!348` 口径冲突结论：以「`!348` 已合并」为准。** `stevia !348`（`input-surface: Drop dead
   on_keypad_symbol_pressed()`）**2026-12-04T07:46:39Z 由 marge-bot 合入**（`merged_at` 非空、`merged_by=marge-bot`、
   `sha=6e3df67d`、**1 commit**）；`#127` 在 2026-12-03T05:00:58Z 有系统 note「mentioned in merge request !348」，
   guidog 12-04T07:46:07Z 回「Thanks!」。12-20 维护者邮件现查报告写的「1-commit cleanup MR 至今未发」是
   **过期读数**（依据的是我方 12-03T00:23Z 在 `#127` 的承诺 note 2955056，早于 `!348` 创建 2.5 小时）⇒
   **不得再投第二枚 cleanup MR**。
2. **`stevia !350` 仍是 open/Draft**，head `d9e43aa6`（12-16T11:41Z 最后更新），**16 条 resolvable /
   16 条 unresolved**（13 个 discussion），最新维护者回复 guidog 2026-12-16T11:26Z；无新进展。
3. **main 前进量**：
   - `stevia` main tip `2160702a`（12-20T04:10:25Z）；**自 12-15 起仅 2 提交**（`e57fd82c` 葡萄牙语翻译、
     `2160702a` 世界语翻译），**无 IME/pipe 行为变更**。
   - `phoc` main tip `5180895`（2026-11-27T16:34:16Z）；**自 12-15 起 0 提交**（自 11-27 起未动）。
   - `phosh` main tip `54706408`（2026-12-19T18:32:29Z，非 IME 面；`#1329` 无变化）。
4. **U1–U8 上游躲避重复投递的发现**：
   - **U5（zh_CN 翻译）已被上游大部分吸收**：`stevia` main 已有 `po/zh_CN.po`（commit `994a6338`，
     2026-11-29，Boyuan Yang），覆盖我们 11 条 msgid 中的 **9 条**（缺 `Keypad`、`Keyboard Layout`
     两条，恰与 U7 布局改动相关）⇒ 投前必须改为「只补 2 条 + 随 U7/复核」，不能整枚重投 `po/0005`。
   - **U1（pipe 选词协议）未合**：`src/completers/pos-completer-pipe.c` 在 `v0.59.0` 与 main 逐字节相同
     （sha256 `1584e02d…`）；`completer_composes_by_itself` 0 命中；无 `selection` schema key。
   - **U2（pipe 空 stdout 越界读）未合**：main 仍是 `last_char = &stdout_buf[strlen(stdout_buf)-1];`
     无 `stdout_buf[0] == '\0'` 保护。
   - **U3/U4/U6/U7/U8 均未见已合证据**：main 无 `completer_composes_by_itself`；无
     `page_prev`/`page_next`；`terminal.json` 无 `KEY_HOME`/`KEY_END`；`src/` 无 `Keypad` 布局菜单标签；
     `!348` 只删了死回调 `on_keypad_symbol_pressed` 本身，不代表 U7/U8 已有等价实现。
   - **`#120`（grab_keyboard）仍是缺口**：main `src/` 中 `grab_keyboard` 0 命中；issue 0 notes。

## §1 六字段表（11 个对象，全部现查）

> 字段口径：`state`=API `state`；`head`=MR head sha（issue 用 `—`，注关联对象）；`最后我方动作`=我方最后
> 人工 note/提交 UTC；`最后维护者动作`=最新非 system 的维护者 note/关闭/合并 UTC；`URL`；`日期`=对象
> `created_at`/`updated_at` 与本次现查日期（`2026-12-20`）。

| 对象 | state | head | 最后我方动作 | 最后维护者动作 | URL | 日期 |
|---|---|---|---|---|---|---|
| `stevia #120` Handle `zwp_input_method_keyboard_grab_v2` | opened（0 notes，1 upvote；author guidog） | —（无 MR） | 无（0 notes） | guidog 创建 2026-10-26T14:10:20Z（无后续回复） | https://gitlab.gnome.org/World/Phosh/stevia/-/work_items/120 | created/updated 2026-10-26T14:10:20Z；现查 2026-12-20 |
| `stevia #127` Keypad backspace types "KEY_BACKSPACE" as text | closed（closed_at 2026-12-02T11:21:04Z，closed_by guidog；5 notes） | —（关联 `!344` closed、`!348` merged） | note 2955056 @ 2026-12-03T00:23:30Z（correction + 承诺 cleanup MR）；系统 mention `!348` 12-03T05:00:58Z | guidog note 2953881 @ 2026-12-02T11:21:01Z「Closing as discussed, feel free to send a cleanup MR separately.」 | https://gitlab.gnome.org/World/Phosh/stevia/-/work_items/127 | created 2026-11-29T05:54:37Z；updated 2026-12-03T00:23:30Z；现查 2026-12-20 |
| `stevia !344` Don't submit "KEY_BACKSPACE" as text from the keypad | closed（非 merged；closed_at 2026-11-30T13:24:09Z，closed_by xuqianhui1001；pipeline `1155224` success） | `32d3f319196a39e4416cd184dfe89598fa5d16c3`（1 commit） | note 2951812 @ 2026-11-30T13:24:18Z「Closing this in favour of #127」 | guidog note 2951458 @ 2026-11-30T07:13:32Z | https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344 | created 2026-11-29T05:55:03Z；updated 2026-11-30T13:24:09Z；现查 2026-12-20 |
| `stevia !348` input-surface: Drop dead `on_keypad_symbol_pressed()` | **merged**（merged_at 2026-12-04T07:46:39Z，merged_by marge-bot；pipeline `1158572` success） | `6e3df67d45018b49f66d5307c50a2d01117d6b5c`（**1 commit**：`input-surface: Drop dead on_keypad_symbol_pressed()`） | 创建 2026-12-03T05:00:57Z；12-03T13:50Z 补 1 commit（`1605171d`）；无人工评论 | guidog note 2956570 @ 2026-12-04T07:46:07Z「Thanks!」；marge-bot 07:46:39Z 合入 | https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/348 | created 2026-12-03T05:00:57Z；updated/merged 2026-12-04T07:46:39Z；现查 2026-12-20 |
| `stevia !350` Draft: osk-widget: Add split (two thumb) layouts | opened / **Draft**（`has_conflicts=false`；pipeline `1165969` success；26 notes；**16/16 resolvable unresolved**，13 discussions） | `d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c` | note 2968136 @ 2026-12-16T11:41:11Z（回复 layout sets 设计） | guidog note 2968109 @ 2026-12-16T11:26:37Z（偏好三变体 + wide 自动 / split 选项） | https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350 | created 2026-12-15T03:42:27Z；updated 2026-12-16T11:41:11Z；现查 2026-12-20 |
| `stevia #72` Split layouts in landscape | opened（user_notes_count=2；author guidog） | —（issue；关联 `!350`） | 无人工 note；12-15 有 5 条系统 mention（`!350` 提交） | guidog note 2610286 @ 2025-11-20T16:45:47Z（指向 `doc/testing-layouts.md`） | https://gitlab.gnome.org/World/Phosh/stevia/-/work_items/72 | created 2025-08-18T15:41:43Z；updated 2025-11-20T16:48:59Z；现查 2026-12-20 |
| `phoc #77` Support input-popup | opened（0 notes，1 upvote；author guidog） | —（无 MR） | 无（0 notes） | guidog 创建 2019-09-20T11:45:43Z（无后续回复） | https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/77 | created/updated 2019-09-20T11:45:43Z；现查 2026-12-20 |
| `phoc #302` OSK not elevated to top surface if IME installed | opened（0 notes；author awaittrot） | —（无 MR） | 无（0 notes） | 无维护者回复（0 notes） | https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/302 | created/updated 2022-10-10T15:40:55Z；现查 2026-12-20 |
| `phoc #436` OSK reopens on every drag-to-scroll | closed（closed_at 2026-12-11T11:03:54Z，closed_by xuqianhui1001；7 notes 含 system；1 downvote） | —（issue；关联 `!830` closed） | note 2963638 @ 2026-12-11T11:03:47Z「Yes, let's close it…」 | guidog note 2962681 @ 2026-12-10T12:49:06Z「Why do you carry patches on phoc at all?…」 | https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/436 | created 2026-12-10T07:51:11Z；updated 2026-12-11T11:03:54Z；现查 2026-12-20 |
| `phoc !830` input-method: Activate on tap, not on touch down | closed（非 merged；closed_at 2026-12-10T08:19:38Z，closed_by guidog；pipeline `1162731` success） | `e83264b33ef541b2537047f094f883af043f6480` | 创建 2026-12-10T07:51:20Z；12-10T08:03:50Z 补 1 commit（`e83264b3`）；无人工评论 | guidog note 2962488 @ 2026-12-10T08:19:38Z「… Let's close this as I don't think there's any motivation for this. Please follow up in #436.」 | https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/830 | created 2026-12-10T07:51:20Z；updated/closed 2026-12-10T08:19:38Z；现查 2026-12-20 |
| `phosh #1329` overview: No easy/obvious way to unfocus search bar | opened（8 notes；author valpackett） | —（无 MR） | note 2955276 @ 2026-12-03T05:01:19Z（实质答复，含 AI 披露） | guidog note 2953848 @ 2026-12-02T10:30:31Z | https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/1329 | created 2026-04-06T09:37:48Z；updated 2026-12-03T05:01:19Z；现查 2026-12-20 |

## §2 `!348` vs「cleanup MR 未发」口径冲突（结论与依据）

- 12-20 维护者邮件报告（`maintainer-mail-userland-20261220.md`）在 `stevia !344/#127` 行写：
  「#127 closed 12-02（guidog 2953881『feel free to send a cleanup MR separately』；我方 2955056 12-03 承诺
  1-commit cleanup MR 至今未发）」。
- API 原文（本次现查）：
  - `GET /projects/19269/merge_requests/348` ⇒ `state="merged"`, `merged_at="2026-12-04T07:46:39.867Z"`,
    `merged_by.username="marge-bot"`, `sha="6e3df67d45018b49f66d5307c50a2d01117d6b5c"`,
    `title="input-surface: Drop dead on_keypad_symbol_pressed()"`, `author.username="xuqianhui1001"`。
  - `GET /projects/19269/merge_requests/348/commits` ⇒ **1 commit**（`6e3df67d`，2026-12-04T07:46:31Z）。
  - `GET /projects/19269/issues/127/notes` ⇒ note 2955274（system，2026-12-03T05:00:58Z）「mentioned in merge
    request !348」；note 2956570（guidog，2026-12-04T07:46:07Z）「Thanks!」。
- **结论**：`!348` 就是我方 12-03 承诺的 1-commit cleanup MR，且已于 12-04 合入；「至今未发」不成立（是现查
  报告未把 `!348` 纳入对象表/沿用了 12-03 的承诺 note）。**不再重投 cleanup MR**；`#127` 保持 closed，无动作。

## §3 main 前进量与 U1–U8 查重（只读源码证据）

### 3.1 提交面（GitLab API，只读）

```console
# stevia: 自 2026-12-15T00:00:00Z 起 2 提交（均为翻译）
$ GET /projects/19269/repository/commits?ref_name=main&since=2026-12-15T00:00:00Z
e57fd82c  2026-12-19T12:37:38Z  Add Portuguese translation
2160702a  2026-12-20T04:10:25Z  Add Esperanto translation   # = main tip

# phoc: 自 2026-12-15 起 0 提交；main tip 仍是 2026-11-27 的 5180895
$ GET /projects/16763/repository/commits?ref_name=main&since=2026-12-15T00:00:00Z
[]

# phosh: main tip 54706408 2026-12-19T18:32:29Z（非 IME 面，仅记录）
```

### 3.2 `v0.59.0` → main 的 U 面变化（本地快照只读）

`git diff --stat v0.59.0 2160702a`：30 文件、+703/−98。与 U1–U8 相关的只有：

- `po/zh_CN.po` 新增（上游 commit `994a6338`，2026-11-29，Boyuan Yang「Add Chinese (China)
  translation」）+ `po/LINGUAS` 加 `zh_CN`。对照本仓 `po/0005` 的 11 条 msgid：main 的
  `po/zh_CN.po` 命中 **9/11**（缺 `Keypad`、`Keyboard Layout`）；总 msgid 15 条。
  ⇒ **U5 不可整枚重投**；只剩 2 条与 U7 布局文案相关，建议并入 U7 复核。
- `src/pos-input-surface.c` 有 +61/−23 的无关前进（hint sensitive、popover 重绘、拼写修正等）；
  `on_keypad_symbol_pressed` 已由 `!348` 删除；completer/pipe 逻辑没有新增能力。
- `src/completers/pos-completer-pipe.c` 与 `v0.59.0` **逐字节相同**（sha256 `1584e02d…`）；
  `src/pos-completer.c` 亦相同。

### 3.3 U1–U8 查重读数（main 快照 `2160702a`）

```console
$ grep -rn --include='*.c' --include='*.h' --include='*.xml' 'completer_composes_by_itself' src data | wc -l
0
$ grep -rn 'grab_keyboard' src | wc -l
0
$ grep -rn 'page_prev\|page_next' src data | wc -l
0
$ grep -rn '"Keypad"' src | wc -l   # 无布局菜单/入口文案（仅注释/类名出现 Keypad）
0
$ python3 - <<'EOF'   # src/layouts/terminal.json 无 KEY_HOME/KEY_END（箭头符号已有一部分）
... 'KEY_HOME' in syms -> False; 'KEY_END' in syms -> False
EOF
$ sed -n '314,317p' src/completers/pos-completer-pipe.c   # U2 空 stdout 仍无保护
  /* Avoid empty string ('') at end of list */
  last_char = &stdout_buf[strlen(stdout_buf)-1];
  if (*last_char == '\n')
```

| U 项 | main 是否已有 | 结论 |
|---|---|---|
| U1 pipe 选词裁决协议 | 无（pipe.c 同 v0.59.0；无 selection key / composes） | 可投（本仓 N2 草稿已备；先 issue 设计） |
| U2 pipe 空 stdout 越界读 | 无（`stdout_buf[strlen-1]` 仍在） | 可单独成 bugfix（邻仓 09 已备） |
| U3 无 mode-symbol 隐藏模式键 | 未见合入（`12-0011` 仍可 apply） | 需对 main 复核后投 |
| U4 CJK 无尾空格 + word-completion 门控 | 无（`completer_composes_by_itself` 0） | 可投，建议并入 U1 讨论 |
| U5 zh_CN 翻译 | **大部分已有**（`po/zh_CN.po` 9/11 条，11-29） | 不可整枚重投；只补 2 条（与 U7 相关） |
| U6 terminal 方向键/Home/End | 无 KEY_HOME/KEY_END（`01-0002` 对 main 仍可 apply） | 可投前重核终端布局 |
| U7 keypad 入口/回程/菜单键 | 无（`Keypad` 布局菜单 0；`!348` 只删死回调） | 仍需单独重报；先对 main 重对 |
| U8 编辑键/退格语义 | 无等价（`!348` 后 dead callback 已删，但语义未合） | 与 `#127`/`!348` 后路径有重叠风险，先设计对齐 |

## §4 复现命令（只读，零 POST/PUT）

```sh
# 说明：需认证的只读对象才加 -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME"（变量从本地 env 读，不打印）
B=https://gitlab.gnome.org/api/v4/projects
# 对象
for n in 120 127 72; do curl -sS "$B/19269/issues/$n"; done
for n in 344 348 350; do curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" "$B/19269/merge_requests/$n"; done
for n in 77 302 436; do curl -sS "$B/16763/issues/$n"; done
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" "$B/16763/merge_requests/830"
curl -sS "$B/16747/issues/1329"
# notes / discussions（需认证只读）
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" "$B/19269/merge_requests/350/discussions?per_page=100"
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" "$B/19269/merge_requests/348/commits"
# main 前进
curl -sS "$B/19269/repository/branches/main"
curl -sS "$B/16763/repository/branches/main"
curl -sS "$B/19269/repository/commits?ref_name=main&since=2026-12-15T00:00:00Z&per_page=100"
curl -sS "$B/16763/repository/commits?ref_name=main&since=2026-12-15T00:00:00Z&per_page=100"
# 本地只读 grep（快照 2160702a）
grep -rn 'completer_composes_by_itself\|grab_keyboard' src | wc -l
grep -rn 'page_prev\|page_next' src data | wc -l
```

## §5 边界

- 全程只读：**无 POST/PUT/PATCH/DELETE**，无评论、无 issue/MR 新建/修改、无 push、无设备命令。
- 未改 `armlinux-phosh`、未改 `stevia` 快照文件（只读 `/tmp` 快照）；本报告只落在本仓。
- 未在维护者有新回复时回帖；截至现查时间 2026-12-20T07:26Z，`!350` 等对象无新回复；若后续有新动态，
  只记录并上报父代理。
