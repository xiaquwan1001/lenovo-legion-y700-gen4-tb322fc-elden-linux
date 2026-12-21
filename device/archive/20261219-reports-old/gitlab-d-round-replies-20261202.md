# GitLab d 轮三条回复起草（不发）· 2026-12-02

> 契约：只起草、不投递（无 POST/PUT、无 glab 写方法、无 ssh、无 commit、未改 SSOT）。
> 草稿正文落 `out/gitlab-20261202/d-round/<对象>.md`。
> **取原文方式（本轮特殊情况）**：`gitlab.gnome.org` 在本轮窗口内**全站 406**（含带 token 的 API、
> 匿名 API、网页、headed Firefox 渲染全部 406；系 GNOME GitLab 侧已知故障，Discourse 同题帖
> `gitlab-gnome-org-returns-http-406-for-all-requests/40522`，一日内）。改用**当日 Outlook 通知邮件**逐封
> 复读 note 原文（`himalaya message read`，只读；inbox id 5038/5052/5066/5073/5080/5084，时间戳与
> `archive/20261219-reports-old/gitlab-guidog-replies-20261202.md` §3 / `reports/d10-monitor-20261202-d.md` §④ 逐字一致），
> 六条 note 原文齐全，**无缺页**。

## 逐对象

### 1. phosh#1165（Rotate Button）— guidog 10:54:58Z `note_2953857`

- **对方原话要点**（四段，原文已逐字存档于 `archive/20261219-reports-old/gitlab-guidog-replies-20261202.md` §3.1）：
  iio-sensor-proxy 没有 tilt/dwell API（"your LLM doesn't seem to know enough about the APIs / patterns involved"）；
  必须独立 layer surface 用既有 pattern；属性与可配置是两件正交事、**不该**做 gsettings；
  旋转判定更微妙（device type / lockscreen / rotation-lock），要测试环境 + tests。
- **草稿正文**（9 行，含披露行）：认收认知错误（逐字承认 tilt 触发不存在）；报告基线已切 Debian forky 官方 0.59.0-1；
  下一步 = 他给的最小形状（独立 surface + 只读属性 + 无 gsettings + tests），**先问落点**（先出小 MR 还是先在本 issue 出设计说明）再写代码。
- **建议发**：**是**（发前需用户逐字确认；本轮零外发）。

### 2. phosh#1329（OSK 隐藏/焦点语义）— guidog 07:22 / 10:19 / 10:30Z 三条

- **对方原话要点**：
  ① `note_2953724`（07:22）："The tour explains how to hide/unhide the keyboard. If your distro doesn't run the tour for new users, that's the issue." / "If apps in 2026 don't use the text-input protocol that's a bug in itself that should be fixed."
  ② `note_2953838`（10:19）："Check what BengalOS does in its vm images."
  ③ `note_2953848`（10:30）：建议 base 换 plain Debian meta packages / Mobian / BengalOS（"otherwise you'll be going through lot of small details that are already fixed there"）。
- **草稿正文**（9 行，含披露行）：告知已按建议把设备切到 **Debian forky 官方包**（phosh 0.59.0-1 全栈 + libgmobile 0.7.5-1）；
  验收 5 条只给结论句（三执行体 `dpkg -S` 可解释 / `Phosh-OSK` alternative 指向打包件 / 单一 OSK 启动者 / `dpkg -V` 干净 / 重启会话无撞名），**不附日志**；
  语义立场一句：同意他两点 —— 不从我们这边加 shell 级 unfocus 机制，tour 就是隐藏/唤出入口（保证新用户真会跑），不用 text-input 的应用是该修的对象。
  （T88 事实源 = `archive/20261219-reports-old/desktop-stack-baseline-migration-20261202.md` §6.2 V1–V5 全绿 + `archive/20261219-reports-old/desktop-baseline-gate-20261202.md` §43 门 rc=0。）
- **建议发**：**是**（发前需用户逐字确认）。

### 3. stevia#127（keypad backspace 字面量）— 已 closed，guidog 11:21Z `note_2953881`

- **对方原话要点**："Closing as discussed, feel free to send a cleanup MR separately."（BOT 同刻发 close 通知，inbox 5084。）
  语境（本线程此前两条 guidog note，inbox 4949 / !344 的 4930）：原报告复现不成立（"clearly does not reproduce the problem… please be more careful"），
  他用 `entry.py` + presage/pipe completer 在 BengalOS 上均不能复现。
- **查重**（本轮能做到的范围）：`gitlab.gnome.org` 搜索 API 因 406 不可用；改用 Brave/Exa 网页检索
  （`stevia backspace KEY_BACKSPACE merge request`、`site:gitlab.gnome.org stevia "KEY_BACKSPACE"`）——
  **未发现同题 cleanup MR/issue**；已知的只有我们自己的 `stevia!344`（同主题、open、guidog 有两条未解 comment）。
  **发帖前必须补跑** `scripts/upstream-context-mining.py --project World/Phosh/stevia --find "backspace,keypad,symbol"`（硬门 §1.6），本轮 API 故障无法跑。
- **草稿正文**（8 行，含披露行）：**接** —— 承认原报告复现错误、关闭正确；
  cleanup MR 范围写死 = `src/pos-input-surface.c` 的 `on_keypad_symbol_pressed()`：IM active 时把 `KEY_BACKSPACE` 走 `delete_surrounding_text`，约 10 行 + entry.py 式测试客户端加 keypad 退格用例。
- **建议发**：**有保留地是** —— 唯一不确定点是 "as discussed" 里 cleanup 的确切所指（#127 中段 note 本轮读不到，
  只能靠通知邮件覆盖到的 4949/5080/5084 + !344 线程推断；若他指的 cleanup 另有所指，此稿需改）。
  **发前两件必做**：① API 恢复后复读 #127 全部 8 条 note 确认所指；② 跑 §1.6 查重硬门。

## 证据与边界

- note 原文逐字 = `/home/xuqianhui/y700-elden` 内 `archive/20261219-reports-old/gitlab-guidog-replies-20261202.md` §3 + 本轮 himalaya 复读
  （命令：`himalaya -c <修正 sent 别名的临时配置> message read -m inbox 5038|5052|5066|5073|5080|5084`）。
- 三份草稿均含首行 AI 披露（phosh GenAI 政策口径，`phosh#1353`），正文 ≤10 行、纯文本、无大段日志。
- 本轮零外发：未 POST/PUT、未跑 glab 写命令、未 ssh 设备、未 commit、未改任何 SSOT 文件。
