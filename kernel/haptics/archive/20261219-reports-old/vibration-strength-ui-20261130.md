# 震动强度有没有 UI 入口？——逐项盘点 + 三条落地路线

> 2026-11-30 ｜ 调研 lane（T77 后续）｜ 结论先行：**有系统级入口，在 phosh-mobile-settings 的「Feedback」面板里（上游 0.46 起就有）**，
> 父代理「无入口」的判定**被推翻**（那条 `strings` 证据链本身有缺陷，见 §4「矛盾」）。
> 本 lane **只**读了源码/包/网页（本机无 shell 执行权，设备侧未现查）；设备侧复核命令见 §4.2，需父代理跑一次。

## 0. 一页结论

| 问题 | 答案 | 证据强度 |
|---|---|---|
| 系统里到底有没有「震动强度」UI？ | **有**：`Mobile Settings`（`.desktop` = `mobi.phosh.MobileSettings`）→ **Feedback** 面板 → `Haptic strength`（`AdwSpinRow`，0–100 %，步长 10），写的就是 `org.sigxcpu.feedbackd max-haptic-strength` | 直接证据（v0.59.0 源码 tag 的 `.ui` + `.c`） |
| 从下拉快速设置能不能到？ | **能到，但不是滑条**：快速设置里的「反馈/Feedback」项 → 状态页（只有「勿扰」开关）→ 底部按钮 `Feedback Settings` → 跳到 Mobile Settings 的 Feedback 面板 | 直接证据（`src/feedback-status-page.ui` 的 `action-name=panel.launch-mobile-panel`，`action-target=("feedback",[""])`） |
| gnome-control-center 有吗？ | **没有**。`panels/` 共 23 个面板，无 haptic/vibration；`sound` 面板里也没有该键 | 直接证据（g-c-c 仓库 `panels/` 目录树） |
| GNOME Shell？ | 不适用本机（本机没有 GNOME Shell）；GNOME Shell 本身也没有该设置，`max-haptic-strength` 的消费者只有 feedbackd | 解释性 |
| feedbackd 自己带 GUI 吗？ | **不带**。Debian `feedbackd` 包装的文件只有 daemon + `fbcli` + `fbd-theme-validate`，无 `.desktop`、无 GTK 依赖；UI 按设计由 shell 侧托管（本机 = phosh-mobile-settings） | 直接证据（Debian filelist + 上游 MR 分工） |
| 上游要不要我们去提？ | **不需要**：功能 2025-03 已合入（feedbackd !156 + phosh-mobile-settings !186，随 0.46.0 发布），当前**没有**任何关于它的 open issue | 直接证据（两个 MR + 0.46 release notes） |
| 用户现在点哪里？ | **应用网格 → 移动设置（Mobile Settings）→ Feedback → Haptic strength**；或 快速设置 → 反馈 → 底部「Feedback Settings」 | 见 §5 |
| ⚠ 现在拖了有用吗？ | **感觉不到**：本机马达未绑定 feedbackd（D18 §1.1 那条 udev 缺失），值会保存但不震 | 直接证据（`archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md` §1.1 设备实测） |

## 1. 逐项盘点（面 × 有/无 × 证据）

### 1.1 phosh-mobile-settings —— **有（唯一系统级入口）**

上游 tag `v0.59.0`（= 本机 0.59.0-elden1 的同代源码）里：

- `src/ui/ms-feedback-panel.ui`（v0.59.0 原文件，`World/Phosh/phosh-mobile-settings/-/raw/v0.59.0/src/ui/ms-feedback-panel.ui`）：

```xml
<object class="AdwSpinRow" id="haptic_strenth_row">
  <property name="title" translatable="yes" comments="Translators: Strength of the haptic motor">Haptic strength</property>
  <property name="subtitle" translatable="yes">Maximum haptic feedback strength percentage</property>
  <property name="snap-to-ticks">1</property><property name="wrap">1</property><property name="numeric">1</property>
  <property name="adjustment">
    <object class="GtkAdjustment" id="haptic_strenth_adj">
      <property name="lower">0</property><property name="upper">100</property>
      <property name="step-increment">10</property><property name="page-increment">25</property>
```

- `src/ms-feedback-panel.c`（同 tag）：

```c
/* Verbatim from feedbackd */
#define FEEDBACKD_SCHEMA_ID "org.sigxcpu.feedbackd"
#define FEEDBACKD_KEY_MAX_HAPTIC_STRENGTH "max-haptic-strength"
...
  GtkAdjustment *haptic_strenth_adj;
  AdwSpinRow    *haptic_strenth_row;
...
static void on_haptic_strength_changed (void)
{
  /* We don't know when exactly feedbackd picked up the new value so wait a bit */
  g_timeout_add_once (200, wait_a_bit, NULL);
}
static void wait_a_bit (gpointer unused)   /* 改完值立刻试震一次 */
{
  g_autoptr (LfbEvent) event = lfb_event_new ("message-new-sms");
  ...
  lfb_event_set_feedback_profile (event, "quiet");
  lfb_event_trigger_feedback (event, NULL);
}
```

要点：
- 面板**不按 feedbackd 版本隐藏**（`.ui` 里没有 `visible=false` 的 gating）；`0.46` 的 Debian changelog 只是把「依赖较新 feedbackd」写成了包依赖，不是 UI 条件。
- 改值后 200 ms 会自动触发一次 `message-new-sms`（quiet 档）当**试震**——即「拖动即试」，不需要额外按钮。
- 面板位置：`Mobile Settings` 左侧面板列表里的 **Feedback**（图标 `feedback-quiet-symbolic`，见 2025 回顾文与 `data/icons/`）。
- `.desktop` 名 = `mobi.phosh.MobileSettings`（应用网格里的「Mobile Settings / 移动设置」）。

### 1.2 phosh（shell）快速设置 —— **有「入口跳板」，无滑条**

- `src/meson.build`（main）：源码里有 `feedback-manager.c`、`feedbackinfo.c`、`feedback-status-page.c`，**没有**任何读 `max-haptic-strength` 的代码（phosh 侧只有 DND/档位切换）。
- `src/ui/feedback-status-page.ui`（main，0.59 同形）：

```xml
<template class="PhoshFeedbackStatusPage" parent="PhoshStatusPage">
  <property name="title" translatable="yes">Feedback</property>
  ...
  <object class="GtkButton" id="footer">
    <property name="action-name">panel.launch-mobile-panel</property>
    <property name="action-target">("feedback", [&lt;""&gt;])</property>
    <child><object class="GtkLabel"><property name="label" translatable="yes">Feedback Settings</property>
```

- 状态页正文只有一行「Do not disturb」开关（`on_dnd_row_activated` → `phosh_feedback_manager_set_profile("silent")`）。
- 快速设置插件目录 `plugins/`（main，22 个条目：caffeine / calendar / camera-status-icon / dark-mode / emergency-info / launcher-box / load-meter / location / media-players / mobile-data / night-light / pomodoro / scaling / screenshot / simple-custom×2 / ssh / syncthing / ticket-box / upcoming-events / wifi-hotspot）**没有 feedback 插件**——feedback 快速设置是 shell 内置项（`feedbackinfo.c`），其状态页即上面那个。
- ⇒ 快速设置这条路**只能一跳**到 Mobile Settings，滑条本体在 pms 里。

### 1.3 gnome-control-center —— **无**

`GNOME/gnome-control-center` 仓库 `panels/` 目录（main）23 个条目：applications, background, bluetooth, color, common, display, keyboard, mouse, multitasking, network, notifications, online-accounts, power, printers, privacy, search, sharing, sound, system, universal-access, wacom, wellbeing, wwan。
**没有** haptic / vibration / feedback / touch 面板；`sound` 面板只管音量/警报声/输入反馈音（`org.gnome.desktop.sound`），不含 `max-haptic-strength`。
（本机 pms 本就内嵌 g-c-c 面板做「类控制中心」外壳，但它没有加震动面板，震动面板是 pms 自己的 `MsFeedbackPanel`。）

### 1.4 GNOME Shell —— **不适用（本机没有），GNOME 桌面侧也无此设置**

- 本机 shell = phosh 0.59（无 GNOME Shell 进程）；GNOME Shell 面向桌面，不消费 `org.sigxcpu.feedbackd`。
- 结论仅作对照记录：桌面 GNOME 也没有「震动强度」这一项（g-c-c 面板表已覆盖此点）。

### 1.5 feedbackd 自身 —— **不带 GUI（设计如此）**

Debian `feedbackd`（sid, arm64）文件列表（packages.debian.org/sid/arm64/feedbackd/filelist）全文只有：

```
/usr/bin/fbcli
/usr/bin/fbd-theme-validate
/usr/libexec/feedbackd
/usr/libexec/fbd-ledctrl
/usr/libexec/fbd-alert-slider
/usr/lib/systemd/user/fbd-alert-slider.service
/usr/lib/udev/rules.d/72-feedbackd.rules
/usr/share/dbus-1/interfaces/org.sigxcpu.Feedback{,.Haptic}.xml
/usr/share/feedbackd/themes/default.json
man: fbcli(1) fbd-theme-validate(1) feedback-themes(5) feedbackd(8)
```

无 `.desktop`、无 `.ui`、无 GTK/Qt 运行库。`fbd-alert-slider` 是**铃声/闹钟音量**的滑块后端（systemd user service），**不是**震动强度 GUI。
⇒ 「GUI 不在 feedbackd 里」是**架构选择**，不是「明确拒绝做 UI」：反馈d 提供 daemon + gsettings + D-Bus（`org.sigxcpu.Feedback.Haptic` 接口），UI 由各 shell 自带（本机 = phosh-mobile-settings；Plasma Mobile 另有插件，见 2025 回顾文）。
（未检索到 feedbackd 项目里「我们不做 UI」这类明文表态——记为「未找到该表述」，见 §6。）

## 2. 上游检索（要不要我们提）

| 项 | 链接 | 状态 | 结论 |
|---|---|---|---|
| feedbackd MR **!156**「haptic: Honor maximum strength gsetting」 | https://source.puri.sm/Librem5/feedbackd/-/merge_requests/156 | **merged 2025-03-11**，labels `feedback:vibra`,`next` | 提供 `max-haptic-strength` 的消费端 |
| phosh-mobile-settings MR **!186**「Allow to configure maximum haptic feedback」（`haptic-max-strength` 分支，description 明写 *Needs Librem5/feedbackd!156*） | https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/merge_requests/186 | **merged 2025-03-14**，milestone `Phosh 0.46.0` | 就是本机缺的那个 UI |
| Phosh 0.46.0 release notes | https://phosh.mobi/releases/rel-0.46.0/ | 2025-03-31 | 条目「**Make maximum haptic feedback strength configurable**」 |
| 官方教学视频 | https://phosh.mobi/videos/adjust-haptic-strength/ | 2025-11-14 | 「available since Phosh 0.46.0」 |
| Phosh 2025 回顾 | https://phosh.mobi/posts/phosh-2025-in-retrospect/ | 2025-12-30 | 「the overall haptic strength can now be configured and **there's UI for this in mobile settings**」＋「feedback quick setting got a status page … and to open the feedback panel in mobile settings quickly」 |
| phosh issue 检索 `haptic`（state=all） | API `World/Phosh/phosh/issues?search=haptic` | 命中 #1369（cell broadcast 静音）、#983（挂起通知）、#451（banner 关闭）、#320（PhoshFeedbackButton） | **无**「add haptic strength setting」类 open issue/MR |
| pms MR 检索 `haptic`（state=all） | API `.../merge_requests?search=haptic` | 只命中 !186（已合） | 同上 |

**结论：上游已闭环 ≈ 9 个月，我们不需要立项提 MR；需要做的只是把入口告诉用户 + 本机把马达绑上（udev）。**

## 3. 三条落地路线（排序）

> 前提修正：路线 B 的「加面板」在上游**已完成**，所以 B 的实际形态变成「小改进 MR」；C 的「加滑条」是重复入口。

### A（推荐，本机，~1 h，零上游风险）—— 把自研 app 做成「正确的第二入口 + 指路牌」

改动点（都在现有白名单件内）：
1. `packaging/elden-userland/extra/usr/share/applications/elden-kbd-settings.desktop`
   - `Name=键盘设置` → `Name=触觉与键盘`（`Name[zh_CN]` 同步）；`GenericName=Haptics & Keyboard`；
   - `Keywords=` 加 `feedback;vibration;haptic;strength;`；`Categories=Settings;HardwareSettings;` 不变。
2. `packaging/elden-userland/extra/usr/local/bin/elden-kbd-settings`（python，851 行）
   - 首屏最上方加一行 `Adw.ActionRow`（或 Banner，非红色）：「系统级完整面板：**移动设置 → 反馈 → 震动强度**（含勿扰/分应用档位）」，点击直接 `Gio.AppInfo.launch_default_for_uri`/`subprocess.Popen(["phosh-mobile-settings"])`；
   - 把「震动强度」组提到第一组（当前是震动在前，保持即可，仅需加指路行）。
3. 复用现有部署门 §23（`scripts/deploy-desktop-shell.sh`，五判据已含 `desktop-file-validate` + `update-desktop-database` + `--selftest`）。

上游接受度风险：**无**（纯本地件）。
验收：`.desktop` 过 `desktop-file-validate`；应用网格出现「触觉与键盘」；点开首屏能看到指路行；`--selftest` 15/15；`gsettings get` 随拖动变化（已有断言）。
额外收益：把「用户以为是键盘设置」这个误导消掉——震动强度和键盘无关。

### B（可选上游，小改进，1–3 h 起 + review 周期）—— 给 pms 的 Feedback 面板提 UX 小 MR

面板已有，可改的实事（都小）：
1. `AdwSpinRow`（数字步进 0–100/10）→ `AdwActionRow` + `GtkScale`（0–100 连续、吸附到 5），移动端更好拖；
2. 中文翻译：Debian `phosh-mobile-settings` 包里 **没有** `/usr/share/locale`（filelist 全文无 `.mo`）⇒ 面板标签在 Debian 派生的镜像上大概率显示英文（设备为我方自编，需现查 `ls /usr/share/locale/*/LC_MESSAGES/phosh-mobile-settings.mo`）。若上游 po 缺 zh_CN 条目，补 `zh_CN.po` 是最容易被接受的贡献（Damned Lies 流程）。
3. 可选：「值 = 0」时把该行 subtitle 改成「已关闭震动」，避免用户以为坏了。

改动点：`src/ui/ms-feedback-panel.ui`、`src/ms-feedback-panel.c`（~30 行）、`po/zh_CN.po`。
上游接受度风险：**低-中**（guidog 对 UI 细节有偏好；滑条 vs 步进是主观项，可能被要求「保持 spin row」；翻译是零争议项）。
验收：本地 `meson test` + 手测（`gbuild` 嵌套 phosh 里起 pms）；合并后随下一版 pms 下发。

### C（不建议）—— phosh 快速设置里加震动滑条

- 现状：phosh 的 quick setting 模型 = **布尔开关 + status page**；带连续量的只有 `brightness`（phosh 自己拥有的背光硬件）与音量（wireplumber 角色音量）。震动强度是**低频、非开关**设置，guidog 已经明确把它放在 pms（!186）。
- 若硬加：新 quick-setting 插件（`plugins/*-quick-setting/` 模板）+ 状态页 + 读 feedbackd gsettings（phosh 已有 `feedback-manager`，能读 profile，但不读 strength，需要新增绑定）+ `data/` 里 icons/gschema 登记；工作量 ≈ 1–2 天 + review。
- 上游接受度风险：**高**（重复入口、违背 quick settings 语义，预计被打回「已在 mobile settings」）。
- 验收（若真做）：`phosh --nested` 里下拉出现新项且能改同一键。
- **建议不做**；真要「更快到达」，用 A 的指路行 + 快速设置现有 `Feedback Settings` 底部按钮就够了。

## 4. 矛盾：父代理「`strings` 0 命中」的证据链有问题

### 4.1 为什么这条证据不成立（推断，需设备复核）

1. **路径错**：Debian（以及我方 Debian 派生）把 phosh 主程序装在 **`/usr/libexec/phosh`**，`/usr/bin/phosh` 不存在——见 `packages.debian.org/sid/arm64/phosh/filelist`（全文只有 `/usr/bin/phosh-session` 与 `/usr/libexec/phosh`）。
2. **`{,-mobile-settings}` 花括号展开在 `sh`/dash 里不生效**：设备侧命令由 `/bin/sh`（Debian = dash）执行时，`strings /usr/bin/phosh{,-mobile-settings}` 会当成**一个字面文件名**去开 → 报 `No such file`、stdout 空 → `grep -c` = **0**。这正好同时解释「两个二进制都 0 命中」。项目规则本就要求设备侧脚本用 POSIX sh，此处是同类坑。
3. **`max-haptic-strength` 是编译进二进制的字面量**：`src/meson.build` 里 `ms_lib` 是 `static_library` 并 `link_with` 进 `phosh-mobile-settings` 可执行体，`#define FEEDBACKD_KEY_MAX_HAPTIC_STRENGTH "max-haptic-strength"` 必然落在 `.rodata` ⇒ 对**正确路径**做 `strings … | grep -i haptic` 至少应命中 1 条。

### 4.2 设备侧复核（只读，请父代理跑；本 lane 无 shell 权限）

```sh
# ① 二进制在哪
command -v phosh phosh-mobile-settings ; ls -l /usr/libexec/phosh /usr/bin/phosh-mobile-settings

# ② 正确路径 + 正确写法（不要依赖花括号展开）
strings /usr/bin/phosh-mobile-settings | grep -i haptic        # 期望：max-haptic-strength（>=1 行）
strings /usr/libexec/phosh | grep -icE 'haptic|vibrat'          # 期望：0（phosh 确实不管强度）
strings /usr/libexec/phosh | grep -c launch-mobile-panel        # 期望：>=1（跳板 action 在）

# ③ 控件确实在面板里（无 GUI 也能间接验证）
dpkg -L phosh-mobile-settings | grep -E 'bin/|locale'           # 期望有 /usr/bin/phosh-mobile-settings
gsettings get org.sigxcpu.feedbackd max-haptic-strength          # 现值 1.0
gsettings range org.sigxcpu.feedbackd max-haptic-strength        # range d 0.0 1.0

# ④ 目视（需人）
#    应用网格 → Mobile Settings → Feedback → "Haptic strength"（0–100 步进框）
```

若 ④ 在设备上**看不到** Feedback 面板或该行，则说明我们自编的 0.59.0-elden1 **在打包时裁剪/改过**（例如自己 patch 掉或用了旧源码快照），那才是真正要修的 bug；在拿到 ②④ 的结果之前，**上游源码证据（v0.59.0 tag）优先于字符串推断**。

## 5. 给用户的直答（点哪里）

**现在有入口，是系统自带的（不用装任何东西）：**

1. **应用网格 → 「Mobile Settings / 移动设置」→ 左侧 **Feedback** → 第一组里的 `Haptic strength`（0–100 %，每步 10）**。
   改了立即生效并会自动试震一次（feedbackd 用 `message-new-sms` quiet 档试）。
2. **快捷路径**：下拉快速设置 → 点「反馈 / Feedback」那项的**状态页**（里面只有「勿扰」开关）→ 底部按钮 **「Feedback Settings」** → 直接落到上面那个面板。
3. **第二入口（我方自研）**：应用网格 → 「键盘设置」→ 震动强度滑块（写的是同一个键 `org.sigxcpu.feedbackd max-haptic-strength`）。
4. **命令行兜底**：`gsettings set org.sigxcpu.feedbackd max-haptic-strength 0.5`
5. **注意**：本机马达尚未绑定 feedbackd（`archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md` §1.1，缺一条 `ENV{FEEDBACKD_TYPE}="vibra"` 的 udev 规则）⇒ **现在调多少都不会真震**；强度 UI 已到位，物理链路未通。

## 6. 缺证 / 未验证

1. **设备侧未现查**（本 lane 无 shell）：`.so`/二进制字符串、面板是否真在设备 UI 上出现，均待 §4.2 复核。
2. **中文标签**：Debian pms 包 filelist 无 `/usr/share/locale` ⇒ 大概率英文；我方自编是否带 zh_CN 未查。
3. **feedbackd「明确不做 UI」的原文**：未找到此类表态（只有架构事实：包内无 GUI）。若需要，可查 `feedbackd/README.md`（puri raw 被 403，需 API 或网页版）。
4. **pms 面板是否在 gcc-panels=false 构建下仍完整**：`MsFeedbackPanel` 属 `ms_lib`（不属 g-c-c 子项目），推断与 `-Dgcc-panels` 无关；未实测。
5. **`AdwSpinRow` 的可见性 gating**：`.ui` 里无 gating 证据；`.c` 的 init 段曾被抓取截断（未逐行读到 `haptic_strenth_row` 的绑定代码），但 `on_haptic_strength_changed`/`GtkAdjustment` 成员与 `.ui` 一致，判定强度：中-高。

## 7. 来源

**Kept**
- phosh-mobile-settings `v0.59.0` 源码：`src/ui/ms-feedback-panel.ui`（Haptic strength `AdwSpinRow`，0–100/10）— 决定性证据，且版本对齐设备 0.59。
- phosh-mobile-settings `main`：`src/ms-feedback-panel.c`（`FEEDBACKD_KEY_MAX_HAPTIC_STRENGTH` + 改值试震）、`src/meson.build`（`ms_lib` 静态链入可执行体）、`src/ui/ms-feedback-panel.ui`。
- phosh `main`：`src/feedback-status-page.c` / `src/ui/feedback-status-page.ui`（`panel.launch-mobile-panel` target `("feedback",[""])`）、`src/meson.build`（`feedback-status-page.c`、`feedback-manager.c`）、`plugins/` 目录树（无 feedback 插件）。
- gnome-control-center `panels/` 目录树（23 面板，无 haptic）。
- phosh-mobile-settings MR **!186**（merged 2025-03-14，milestone 0.46.0）；feedbackd MR **!156**（merged 2025-03-11，label `feedback:vibra`）。
- phosh.mobi：0.46.0 release notes、`/videos/adjust-haptic-strength/`、`/posts/phosh-2025-in-retrospect/`。
- Debian filelist（sid, arm64）：`phosh`（`/usr/libexec/phosh`）、`phosh-mobile-settings`（`/usr/bin/phosh-mobile-settings`、无 locale）、`feedbackd`（无 GUI）。
- 仓内：`archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md` §1.1（马达未绑定 → 现在不震）、`packaging/elden-userland/extra/usr/share/applications/elden-kbd-settings.desktop`。

**Rejected/deprioritized**
- postmarketOS tweaks / osk-sdl / LineageOS「vibration intensity」issue — 别的系统，与本机 UI 面无关。
- 各家 XDA/论坛帖 — 二手，无源码支撑。
- Liliputing / ubunlog / Altus Intel 等转载 — 二手新闻，结论已被 release notes 与源码覆盖。
- `packages.debian.org` 的 `phosh-mobile-settings` 的 `-dbgsym` 等派生物 — 无关。
