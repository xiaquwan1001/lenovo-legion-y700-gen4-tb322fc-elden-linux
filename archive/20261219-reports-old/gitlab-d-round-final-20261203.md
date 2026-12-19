# GitLab 三线程现状核对 + 草稿定稿（**零外发**）· 2026-12-02/03

> 轮次：T95（`TASKS/next/T95.md`）。执行时刻 **2026-12-02T22:03Z**（`date -u`；本机 CST = 12-03 06:03，文件名沿用 `20261203`）。
> 契约：只读 + 只起草。**未发任何 comment/MR、未登录、未写上游、未改 `TASKS/*.md`、未 commit/push、未碰设备。**
> 产物目录：`out/gitlab-20261203/`（6 个 JSON 原件 + `notes-summary.tsv` + 两份 gate 记录 + 3 份定稿）。
> **投递阻塞 = keyring 锁**（`secret-tool lookup host gitlab.gnome.org` → rc=1，本机无用户图形会话）⇒ 按指令不尝试登录/投递。

---

## 1. 取数方式（本轮实测：哪条路能读、哪条不能）

| 端点 | 结果 | 备注 |
|---|---|---|
| `/api/v4/projects/<p>/issues/<iid>/notes` | **HTTP 401**（`--noproxy '*'` 与走代理同） | 匿名不可读 notes；`/discussions`、`/resource_state_events` 同为 401 |
| `/api/v4/projects/<p>/issues/<iid>` | **HTTP 200** | issue 元数据（state/updated_at/user_notes_count/closed_at）匿名可读 |
| `/api/v4/projects/19269/merge_requests/344` | **HTTP 406** | 单 MR API 匿名取不到（整表 list 端点 200） |
| `https://gitlab.gnome.org/<path>/-/issues/<iid>/discussions.json` | **HTTP 200** | ★ 网页用 JSON，含全部 note 的 `id/author/created_at/note/system`，**本轮采用此路** |
| `https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344/discussions.json` | **HTTP 200** | 同法取 MR 线程 |
| `/-/raw/main/src/pos-input-surface.c` | **HTTP 200** | 源码核验用 |

- 完整性核对：三条线程 `discussions.json` 的 note 数 vs issue 的 `user_notes_count` 一致（1329: 7/7；
  1165: 非系统 note 3 条；127: 非系统 4 条），未见缺页（响应无分页头，`per_page` 不在该端点）。
- 说明：旧报告 `archive/20261219-reports-old/gitlab-d-round-replies-20261202.md` 记录的「全站 406」故障已结束，本轮网页与 API 均正常。
- ★ 另见：环境里存在 `GITLAB_TOKEN`（值未在此记录），但 `scripts/upstream-context-mining.py` 带它请求得到 **401 ×6**（见 §5）——
  推断（inference）该值已失效/被撤销；未做任何 token 有效性探测（避免越「不登录」红线）。

---

## 2. 三线程现状表（note id / 时间戳为实查值）

### 2.1 `World/Phosh/phosh#1329` — state=**opened**，`updated_at 2026-12-02T10:54:49.085Z`，`user_notes_count=7`

| note id | author | created_at (UTC) | sys | 内容首两行 |
|---|---|---|---|---|
| 2953658 | xuqianhui1001 | 2026-12-02T03:38:45.332Z | – | Related case, from the other side of the same gap: with a terminal focused (foot never creates a text-input object) the OSK cannot be dismissed at all — no `dea… |
| 2953724 | guidog | 2026-12-02T07:22:45.140Z | – | The tour explains how to hide/unhide the keyboard. If your distro doesn't run the tour for new users, that's the issue. |
| 2953743 | xuqianhui1001 | 2026-12-02T08:04:49.524Z | – | Thanks, that's a gap on our side: `phosh-tour` isn't packaged/installed in our image at all (`dpkg -l | grep phosh-tour` is empty)… |
| 2953838 | guidog | 2026-12-02T10:19:14.109Z | – | Check what BengalOS does in its vm images: https://bengalos.phosh.mobi/ |
| 2953848 | guidog | 2026-12-02T10:30:31.165Z | – | > Thanks, that's a gap on our side:（建议 base 换 plain Debian meta / Mobian / BengalOS） |
| 2953851 | xuqianhui1001 | 2026-12-02T10:47:32.086Z | – | Correction to my previous comment: that was my mistake, not foot's… |
| **2953856** | xuqianhui1001 | **2026-12-02T10:54:48.992Z** | – | Got it.will fully check before starting a new topic（**尾部 = 整段邮件通知回粘**，见 §3.1） |

末条 = 我方；guidog 之后**无新回复**。

### 2.2 `World/Phosh/phosh#1165` — state=**opened**，`updated_at 2026-12-02T10:54:58.914Z`，`user_notes_count=3`

| note id | author | created_at (UTC) | sys | 内容首两行 |
|---|---|---|---|---|
| 2715801 | guidog | 2026-03-23T13:51:04.395Z | ✔ | mentioned in issue #918 |
| 2716884 | tpikonen | 2026-03-24T15:05:52.254Z | – | In SailfishOS this feature has been designed in an opposite way: … |
| 2953074 | xuqianhui1001 | 2026-12-01T12:40:52.105Z | – | I'd like to work on this: a rotation suggestion à la Android — when auto-rotate is locked and the device is tilted ≥40° for ~300 ms… |
| **2953857** | guidog | **2026-12-02T10:54:58.894Z** | – | > when auto-rotate is locked and the device is tilted ≥40°…（四条要求：API 不存在 / 独立 layer surface / 不该可配置 / 要测试） |

末条 = guidog，我方**未回** ⇒ 草稿仍有效（已按四条重写，§4）。

### 2.3 `World/Phosh/stevia#127`（project id **19269**）— state=**closed**，`closed_at 2026-12-02T11:21:04.265Z`（by guidog），`user_notes_count=4`

| note id | author | created_at (UTC) | sys | 内容首两行 |
|---|---|---|---|---|
| 2950846 | xuqianhui1001 | 2026-11-29T05:54:57.509Z | ✔ | mentioned in commit xuqianhui1001/stevia@2620a215… |
| 2950847 | xuqianhui1001 | 2026-11-29T05:55:04.409Z | ✔ | mentioned in merge request !344 |
| 2950848 | xuqianhui1001 | 2026-11-29T06:01:27.756Z | ✔ | mentioned in commit xuqianhui1001/stevia@32d3f319… |
| 2951813 | xuqianhui1001 | 2026-11-30T13:24:18.804Z | – | I closed !344 over this, so let me ask the placement question here… |
| 2951869 | guidog | 2026-11-30T13:51:58.672Z | – | > Is this fix at home in stevia…（"clearly does not reproduce… please be more careful"） |
| 2952092 | xuqianhui1001 | 2026-11-30T15:04:58.584Z | – | You're right — the "happens always" reproduce section was wrong…（末尾提议：close as not-a-bug + 另发 drop 死回调的一提交 MR） |
| **2953881** | guidog | **2026-12-02T11:21:01.816Z** | – | Closing as discussed, feel free to send a cleanup MR separately. |
| 7fed37ba… | guidog | 2026-12-02T11:21:04.296Z | ✔ | closed |

末条 = guidog（close 事件）。我方**未回**；`!344`（同仓，state=closed，2026-11-30T13:24:10Z 我方关）。

---

## 3. 与 2026-12-02T15:2xZ 父代理读数的逐条比对

| 父代理读数 | 本轮实查 | 判 |
|---|---|---|
| #1329 我方 10:54:48Z 已回 | 确为 `2953856` @ `10:54:48.992Z` | ✅ 一致（但正文有缺陷，§3.1） |
| #1329 草稿过期、不要发 | 末条即我方，guidog 未再回 | ✅ 一致 |
| #1165 末条 guidog 10:54:58Z、我方未回 | `2953857` @ `10:54:58.894Z`，无后续 | ✅ 一致 |
| #127 4 条 note、末条 guidog 11:21:01Z「Closing as discussed…」 | 4 条**非系统** note（+3 条系统 note 共 7 项）；末条 `2953881` @ `11:21:01.816Z` | ✅ 一致（计数口径差异，非矛盾） |
| #127 「是否已 close」待确认 | **已 close**：`closed_at 2026-12-02T11:21:04.265Z`，紧随 guidog 那条 3 秒后 | ✅ 补实 |
| #127 「as discussed」所指待确认 | 指**我方 15:04:58Z 的提议**（close as not-a-bug + 另发一提交 MR 删死回调），guidog 照此关闭并邀请 cleanup MR | ✅ 已定（§4.2） |
| 有无新回复 | **无**。三条线程全部 note 的时间戳 ≤ `11:21:04Z`，均早于父代理 15:2xZ 读数 | ✅ 无增量 |

### 3.1 ★ 新发现（旧读数未含）：#1329 我方 10:54:48Z 那条是**邮件残次帖**

`note_2953856` 正文 = 一句 `Got it.will fully check before starting a new topic` +
`________________________________` + **引用的 guidog note 全文** + `Reply to this email directly…` / `Unsubscribe…` 链接 +
邮件头（`发件人: Guido Günther (@guidog) <gitlab-issues@gnome.org>`、`发送时间: 2026年12月2日 18:30`、
`收件人: xuqianhui1001@outlook.com`）全部进了正文。
**直接证据** = JSON 原文（`out/gitlab-20261203/phosh-1329-discussions.json`，note id 2953856）。
**判读（inference）** = Outlook 邮件回复路径解析残留；形式上在上游是噪声，内容无错误。
处置 = 本轮按指令「#1329 不发」，只记录；是否补一句干净更正属**用户决定**（`1329-NOT-TO-SEND.md` 里给了最小句，但不作为待发件）。

---

## 4. 草稿定稿（三份，全部未投）

### 4.1 `out/gitlab-20261203/1165.md` — 按 guidog 四条重写（14 行 / **818 字符**）

| 他的要求（note_2953857 逐字） | 定稿怎么应 |
|---|---|
| "There's no such thing in iio-sensor-proxy's APIs… your LLM doesn't seem to know enough about the APIs / patterns involved." | 首段逐字承认并把 API 面说准：只有 `AccelerometerOrientation` / `AccelerometerTilt` 离散字符串属性 + `Claim/ReleaseAccelerometer`，**无角度、无 dwell 定时器** |
| "It certainly needs a separate layer-surface using the existing patterns." | 采纳：separate layer surface, following the existing patterns |
| "That's two orthogonal things… I'd say it shouldn't [be configurable]. … the class implementing the confirmation always return `TRUE`." | 采纳：read-only property on the rotation manager, nothing configurable，并复述他的 TRUE 兜底 |
| "make sure you set up a proper test environment / add tests"（device type / lockscreen / rotation-lock） | 采纳：tests for lockscreen and rotation-lock |
| — | 结尾只问**一个**决定：draft MR 先出，还是先在此出短设计说明 |

**API 核验来源（直接证据）**：iio-sensor-proxy 官方 gdbus 手册 `net.hadess.SensorProxy`
（https://hadess.pages.freedesktop.org/iio-sensor-proxy/gdbus-net.hadess.SensorProxy.html，本轮实取）——
只有 `ClaimAccelerometer/ReleaseAccelerometer/Claim{Light,Proximity}…` 方法与上述属性；`AccelerometerTilt` 取值
`undefined|vertical|tilted-up|tilted-down|face-up|face-down`（离散，非角度、无时间窗）。
（旧稿「只有 OrientationChanged signal（plus HasAccelerometer）」的说法**不准确**，已删。）

### 4.2 `out/gitlab-20261203/127.md` — 按 `World/Phosh/stevia` 语境（含 `!344`）重写（9 行 / **589 字符**）

- 「as discussed」= 我方 11-30 15:04Z 的提议；cleanup MR 内容按**实证**定：删 `on_keypad_symbol_pressed()` +
  删其 `gtk_widget_class_bind_template_callback`。
  **直接证据**（本轮实取上游 `main`）：`src/pos-input-surface.c` 定义在 `L823`、bind 在 `L1888`；
  `src/pos-keypad.c` 只注册 `key`/`done`/`layout-menu-requested` 三个 signal；`src/ui/input-surface.ui`
  对 `PosKeypad` 只连 `on_keypad_done`/`on_keypad_key_symbol`/`on_keypad_layout_menu_requested`
  ⇒ 该函数无任何绑定，**永不可能被调用**；真实路径 = `on_keypad_key_symbol()` → `pos_input_surface_submit_symbol()`。
- 由此**推翻旧稿方向**：旧稿写的是「把 KEY_BACKSPACE 改走 delete_surrounding_text / input method」，
  那是 !344 已被否的修法（guidog 在 !344：「the bug is elsewhere though…」）；cleanup MR 应是**纯删死代码、零行为变化**。
- 备选形态（用户可选）：不在 closed issue 留 comment，把同一段并入清理 MR 描述首段。

### 4.3 `out/gitlab-20261203/1329-NOT-TO-SEND.md` — 明确「不发」

- 记录作废理由、`as discussed` 无关项、以及 §3.1 的残次帖事实与最小更正句（**不作为待发件**）。
- 旧稿 `out/gitlab-20261202/d-round/phosh-1329.md`（forky 迁移 5 条验收 + 语义立场）整篇作废：
  线程已由我方 10:54:48Z 收尾，再补发即 verbosity 类（技能 §3 第 3 行）。

---

## 5. 发前硬门（先跑，输出原样贴）

### 5.1 任务指定命令（原样）

```
$ python3 scripts/upstream-context-mining.py --find "backspace,keypad,symbol"
usage: upstream-context-mining.py [-h] [--project PROJECT] [--n N] [--state {merged,closed,opened,all}]
                                  [--quotes] [--self-notes IID] [--self-issue IID] [--issues]
                                  [--since YYYY-MM-DD] [--find TERM[,TERM...]] [--selftest]
upstream-context-mining.py: error: --project 必需
rc=2
```
⇒ 该脚本 `--find` **必须配 `--project`**（源码 `main()`：`if not a.project: ap.error("--project 必需")`）。补齐后：

```
$ python3 scripts/upstream-context-mining.py --project World/Phosh/stevia --find "backspace,keypad,symbol"
  ! issue search 'backspace' 失败：HTTP Error 401: Unauthorized
  ! MR search 'backspace' 失败：HTTP Error 401: Unauthorized
  ! issue search 'keypad' 失败：HTTP Error 401: Unauthorized
  ! MR search 'keypad' 失败：HTTP Error 401: Unauthorized
  ! symbol ...（同，共 6 条 401）
## World/Phosh/stevia — 查重（terms=[...], state=all, since=不限, 命中 0 个对象）
无命中。仍需人工确认：…
rc=0
```
⇒ **这是假阴性**：6 次查询全部 401，脚本却按「无命中」rc=0 返回。成因 = `get()` 无条件带
`PRIVATE-TOKEN: token()`，而 `token()` 取到环境里的 `GITLAB_TOKEN` 后 API 回 401（该值已被拒）。
**不得把这条 rc=0 当作查重通过。**

### 5.2 等价复跑（匿名、同查询、同 state=all、不限时间）

脚本的 token 路径不可用（keyring 锁 + env token 被拒），故用脚本自身同样的查询（`search=<term>&state=all&in=title,description`，
issues + merge_requests 两面、per_page=100）以匿名 curl 复跑，结果落 `out/gitlab-20261203/gate-stevia-dup-check.txt`：

```
## World/Phosh/stevia — 查重（terms=['backspace','keypad','symbol'], state=all, since=不限, 命中 37）

| 类型 | 号 | 创建 | 最后活动 | 状态 | 标题 | 命中词 |
| MR | !6 | 2022-02-10 | … | merged | osk-widget: Add key repeat | backspace |
| MR | !13 | 2022-04-29 | … | merged | osk-widget: Cancel current symbol in cursor mode | symbol |
...
| MR | !235 | 2025-09-19 | … | merged | Make backspace more clever | backspace |
| MR | !250 | 2025-10-30 | … | merged | input-surface: Don't trigger key repeat deleting in emoji… | keypad |
| issue | #50 | 2024-11-01 | 2025-12-04 | opened | Character input does not work with apps made with Electron… | backspace |
| issue | #62 | 2025-05-24 | 2026-08-12 | opened | Move "special" keys to layouts | backspace |
| issue | #125 | 2026-11-21 | 2026-11-23 | opened | Character popup: sliding onto a symbol… | symbol |
| issue | #126 | 2026-11-21 | 2026-12-01 | opened | Pasting with Ctrl+V or Shift+Insert types a letter… | symbol |
| MR | !344 | 2026-11-29 | 2026-11-30 | **closed** | pos-input-surface: Don't submit "KEY_BACKSPACE" as text from… | backspace |
| issue | #127 | 2026-11-29 | 2026-12-02 | **closed** | Keypad backspace types "KEY_BACKSPACE" as text… | backspace |
| MR | !347 | 2026-12-02 | 2026-12-02 | opened | vk-driver: Test electron app keycode avoidance logic | symbol |
```
（37 行全表见该文件；正文节选。）

**门禁判读**：命中 37 件 ⇒ 清理 MR **不是**处女地：必须显式引用 `#127`（本 issue，closed）与 `!344`（closed，
同一处代码的旧 MR）并在 MR 描述首句写「follow-up to #127 as you asked」，否则重复劳动。与清理动作（删
`on_keypad_symbol_pressed`）**同题的既有件：无**（`!344`/`#127` 是修法件，非同题清理）——
但 `!235`（Make backspace more clever）、`!250`（key repeat deleting）、`#126`（Ctrl+V）触及相邻代码，编辑时需避开。

---

## 6. 技能口径逐条自查（`.pi/skills/upstream-pr-etiquette/SKILL.md`）

| 条目 | 要求 | 本次 |
|---|---|---|
| §1-1 落点 | 先答「属于哪个组件」 | #1165 = phosh（shell + rotation-manager，他本人指定）；#127 = stevia（`src/pos-input-surface.c`），无跨组件争议 ✅ |
| §1-2 动机 | 一句用户可见收益 | 两条草稿都只做「认收 + 采用他的形状 + 单一提问」，不重述动机（已在原 issue 说过）✅ |
| §1-3 复用 | 列出复用 API | #1165「existing patterns / read-only property on the rotation manager」（他给的）；#127 引用仓内 signal 名单与 `.ui` 绑定事实 ✅ |
| §1-4 长度 ≤1200 字符 / ≤30 行 | 硬线 | #1165 = **818 字符 / 14 行**；#127 = **589 字符 / 9 行**（`wc -m` / `wc -l`，仅计 fenced 正文）✅ |
| §1-5 人工过一遍 | 逐字读、删营销句/模板 | 已删旧稿的 forky 迁移段与自证段 ✅（最终润色仍需用户做） |
| §1.6 查重硬门 | state=all、不限时间、≥3 组同义词、issue+MR 两面 | 3 组词（backspace/keypad/symbol）、state=all、不限时间、两面都查 = 37 命中（§5.2）；**脚本原路 401 失效已如实标注** ✅（邻近仓未查 —— 见 §8） |
| §3 四分类 | 归属/复用/verbosity/tests | 两条草稿都按「认收他的纠正 + 采用最小形状 + 附测试承诺」写，未辩护、未加自证过程 ✅ |
| §4 AI 披露 | 一行 `Assisted-by:`/首行披露，不写免责长文 | 两条均首行 `Prepared with AI assistance (pi coding agent); reviewed and edited by me.`，无长免责段 ✅（MR 提交需再加 `Assisted-by:` trailer + DCO `Signed-off-by:`，见 PITFALLS #775） |
| §6 外发 | 用户逐字确认后才发 | **本轮零外发**；且 keyring 锁 ⇒ 物理上也发不出去 ✅ |

---

## 7. 投递阻塞（明确记录）

**投递阻塞 = keyring 锁（需用户图形登录）。**
- `secret-tool lookup host gitlab.gnome.org` → **rc=1**（无 secret service / 无用户图形会话）。
- 环境里的 `GITLAB_TOKEN` 被 API 拒（401 ×6，§5.1）⇒ 不能当备用凭据。
- 因此三份定稿**全部停在文件里**；投递动作（comment / MR 创建）需用户在图形会话解锁 keyring 后执行，
  或由用户在本机 `glab`/网页手工投。任何 `POST/PUT` 本轮均未发生。

---

## 8. 遗留不确定 / 未做的事

1. **`#1329` 残次帖是否要更正** = 用户决定（本文件只记录，不提供待发件）。
2. 查重只跑了 `World/Phosh/stevia`；按技能 §1.6 第 4 条还应查邻近仓（phosh/phoc/gmobile）里的「keypad/keymap 字面量」
   相关件 —— 本轮未跑（清理 MR 只动 stevia 内部死代码，风险低），若用户要发 MR 建议补跑一组。
3. `!344` 的正文（description）未逐字取：单 MR API 匿名 **406**、`/-/merge_requests/344/discussions.json` 200 但只给线程；
   标题/状态/关闭者已由 discussions 与 gate 表确认。
4. 上游 `main` 行号（`L823`/`L1888`）为 2026-12-02 快照；MR 描述里**不要**写行号，只写函数名（代码会漂移）。

## 9. 产物清单

```
out/gitlab-20261203/phosh-1329-{discussions,issue}.json
out/gitlab-20261203/phosh-1165-{discussions,issue}.json
out/gitlab-20261203/stevia-127-{discussions,issue}.json
out/gitlab-20261203/notes-summary.tsv          # 19 条 note：object/note_id/author/created_at/system/前两行
out/gitlab-20261203/gate-stevia-script-run.txt # 脚本原样输出（--project 补齐后，6×401）
out/gitlab-20261203/gate-stevia-dup-check.txt  # 匿名等价复跑，37 命中全表
out/gitlab-20261203/1165.md                    # 定稿（818 字符 / 14 行）
out/gitlab-20261203/127.md                     # 定稿（589 字符 / 9 行）
out/gitlab-20261203/1329-NOT-TO-SEND.md        # 不发 + 残次帖记录
```

无 git commit/push；`TASKS/*.md` 未改；设备未接触。
