# 外发内容主机侧备料索引（2026-12-20）

> 性质：**主机侧备料/起草，全部未外发**（未发 issue、未评论、未改 MR 描述、未 push、未 fork、未碰设备写、未写设备仓）。
> 依据：本仓 `reports/route-plan-20261220-phosh-mobian.md` §2/§3；只读引用设备仓对应备料与现场读数。
> 状态：**待独立子代理审核 + 用户批准后才可外发**。本报告不含任何已发送动作。

---

## 0 产物清单

目录：`patches-userland/external-drafts-20261220/`

| 文件 | 对象 | 形态 | 状态 |
|---|---|---|---|
| `phosh-gcc-panels-issue-draft.md` | `World/Phosh/phosh` issue | 英文短 issue 草案（≤一屏，含文件行号、实测前后读数、AI 披露、明确提问、可选 fallback 方案、三选一背景一句） | **未外发** |
| `stevia-350-design-reply-draft.md` | `World/Phosh/stevia!350` | 英文 ≤一屏设计回复稿（只答设计/六问；不 ping；不做分支重写） | **未外发** |
| `pms-26-link-comment-draft.md` | `World/Phosh/phosh-mobile-settings#26` | 可选极短评论草案（一句指向 Draft !418 链接；已标明可选） | **未外发** |
| `wayland-343-readonly-checklist.md` | `wayland/wayland-protocols#343` | 只读核对清单与待审点（不复制正文、不外发；备料仍在设备仓） | **未外发** |
| `phosh-2005-rebase-checklist.md` | `World/Phosh/phosh!2005` | 本地 rebase + push 备料清单（目标 main `54706408`、仅 `src/monitor/monitor.c`、可复跑命令与回滚；本地 dry-run 验证成功；不得 push） | **未 push** |

---

## 1 gcc-panels 落点选择（方案 2：phosh 回退 GNOME Settings）

用户口径：按路线 5 推荐处理；路线报告三选一未指定推荐，按全局规则「缺推荐按满足当前依赖 / 不留长期债务」选定方案 2。

- **事实缺口**：phosh 0.59 的 `Wi-Fi Settings` 按钮固定走 `panel.launch-mobile-panel`（`src/ui/wifi-status-page.ui:83-84`），
  经 `phosh_util_open_settings_panel (..., mobile=TRUE)`（`src/util.c:938-967`）与 `top-panel` 的 mobile 分支
  （`src/top-panel.c:366-375`）始终启动 `mobi.phosh.MobileSettings.desktop` 的 `set-panel`；而 PMS 0.59
  的 `gcc-panels` 默认 `false`（`meson.options:17`），Debian `0.59.0-1` 也未开启，`set-panel wifi` 报
  `Error: panel 'wifi' not available, launching with default options.`（`src/ms-application.c:325-326`），
  最终打开没有 Wi-Fi 页的默认页。
- **选择方案 2 的理由**：
  1. **满足当前依赖**：phosh 0.59 这个入口的语义是「打开 Wi-Fi 设置」；回退到 `org.gnome.Settings.desktop`
     的 `launch-panel` 能让默认套件下该按钮仍进入真实 Wi-Fi 面板，而不是无 Wi-Fi 页的 Mobile Settings。
  2. **不留长期债务**：若走 PMS 默认开启，需要把 g-c-c 50.4 subproject、多个额外 dev 依赖与构建修补
     长期纳入默认构建与发行版打包；若只靠发行版开启，则默认/其他发行版仍复现该缺口。phosh 侧回退改动面小、
     只在无对应 mobile 面板时发生，不改变 PMS 默认值，也不要求维护 g-c-c 子项目补丁。
  3. **保留上游选择空间**：issue 草稿只提出 phosh 侧回退，并保留一句三选一背景（PMS 默认/文档、发行版打包），
     不替上游决定 PMS 默认值。
- **可选 fallback 方案**（写在草案正文中）：先走 mobile 面板路径，若 Mobile Settings 不提供该 panel 则打开
  `org.gnome.Settings.desktop` 并用 `launch-panel`；或在启动前检测 PMS 是否支持该 panel。等维护者选方向。

---

## 2 各草案要点与审核关注

### 2.1 `phosh-gcc-panels-issue-draft.md`

- 目标对象：`World/Phosh/phosh`（对应 0.59 的 Wi-Fi Settings 入口；关联 `!1952` / `da1c0ea1` 背景）。
- 正文含：`src/ui/wifi-status-page.ui:83-84`、`src/util.c:938-967`、`src/top-panel.c:366-375`、
  PMS `meson.options:17`、`src/ms-application.c:325-326` 的行号事实；实测 before/after 读数
  （默认 Debian 0.59.0-1 无 Wi-Fi 面板 vs `-Dgcc-panels=true` 后进入内嵌 Wi-Fi 面板）；
  明确提问（是否接受 phosh 回退 `launch-panel`）和可选 fallback 方案；末尾 AI 披露。
- 合规：英文短、≤一屏、无机型词/本机路径；未写设备型号。

### 2.2 `stevia-350-design-reply-draft.md`

- 只答 guido 的设计问题 / 六问：普通宽布局 + spring/spacer、spring 如何把两簇推到边、布局数据来源
  （opt-in `us-split.json`，不生成、只维护一份）、自动 vs 显式（split 走布局菜单显式项；wide 自动选择可作为
  follow-up）、不新增 GSettings、何时提供（仅布局菜单）；并答 `PosOskSplitWidget`：先用通用 spring/spacer，
  仅当通用代码无法表达几何时再说明具体案例。
- 不催、不 ping、不做分支重写；草案明说现分支仍是旧的派生类实现，等设计对齐后再重写。

### 2.3 `pms-26-link-comment-draft.md`

- **可选**；正文仅一句指向 Draft !418 链接，加 AI 披露行；不刷屏；仅在用户批准后考虑发送。

### 2.4 `wayland-343-readonly-checklist.md`

- 只读核对设备仓已有备料包：9 个文件在位；两份 XML sha256 与既有记录一致；scanner 输出在位；
  记录本地 `wayland-scanner 1.24.0` < 上游 `-Dtests=true` 1.25.0 的未跑门。
- 发现并标注：`README.md` 与 `mr-description.md` 现读 sha256 与 12-19 首次报告表不同（后续 r143 lane B
  修订说明可见），已列为发前待核对项；不复制正文。
- 待审点：Path A/B 选择、包漂移原因、MR 标题/正文与选定路径一致、#343 描述修正按四段全文替换、
  发前重读线上 issue、AI 披露形态、是否加真实实现链接。

### 2.5 `phosh-2005-rebase-checklist.md`

- 目标 MR `World/Phosh/phosh!2005`；fork 分支 `monitor-power-mode-unavailable`，现远端 head `521037e5`，
  目标 upstream main `54706408`；仅 `src/monitor/monitor.c`（+43/-9），2 commits。
- **本地 dry-run 已做**（干净 `/tmp` 仓库，只 fetch 只读 refs）：rebase 到 `54706408` 干净成功、0 冲突；
  `range-diff` 两枚 `=`；合并 patch-id 前后一致 `5025fdd1…`；仅改 `src/monitor/monitor.c`；临时 rebased
  commits `f89ec526` / `9b1f8f03`（仅本地验证用，不是线上）。
- 清单含回滚（安全 bundle、force-with-lease 反向、本地分支）与批准的 push 命令（标注 **DO NOT RUN**）。
- 标注：既有提交信息含硬件型号测试行，rebase 不改内容（留人工决定是否另议）；构建/CI 未在 dry-run 跑。

---

## 3 审核检查点（独立审核用）

1. **是否全部未外发**：所有文件头标 `NOT SENT` / `NOT PUSHED`；本轮无 issue/comment/MR 描述/推送动作。
2. **是否无机型词/本机路径**：草案正文无设备型号、无本机绝对路径；`python3 tools/redline-check.py` 需 rc=0。
3. **英文短稿**：phosh issue 草稿与 stevia 回复稿均为英文、≤一屏；pms 评论为可选的极短一句。
4. **AI 披露**：三份外发草稿均含 AI 协助披露（issue 尾部一句 / stevia `Assisted-by:` 行 / pms 短披露行）。
5. **事实可核**：行号、实测 before/after 读数、!418 链接、!2005 目标 base 与改动面均可指向既有报告或本仓只读源码。
6. **落点理由**：gcc-panels 为何选方案 2 已在本报告 §1 明示，且 issue 正文保留三选一背景一句。

---

## 4 证据指针

- 本仓：`reports/route-plan-20261220-phosh-mobian.md`、`reports/pms-26-review-r96-20261213.md`、
  `reports/stevia-mr350-guido-timeline-20261216.md`、`reports/stevia-mr350-r111-20261215.md`、
  `reports/phosh2005-review-reply-20261201.md`、`patches-userland/phosh-2005-review-20261201/`、
  `patches-userland/pms-applications-panel-26/`（现有本地件）。
- 设备仓只读（未写入）：`reports/t138-pms-gcc-panels-20261217.md`、`reports/t138-upstream-issue-draft-20261217.md`、
  `reports/pms-26-mr-20261220.md`、`reports/maintainer-mail-userland-20261220.md`、
  `reports/wayland-343-draft-mr-prep-20261219.md`、`reports/phosh-mobian-return-prep-20261219.md`、
  `reports/phosh-pr-polish-20261219.md`、`patches/upstream/wayland-navigation-intent-20261129/draft-20261219/`。

## 5 本轮收尾

- 本仓新增：`patches-userland/external-drafts-20261220/` 下 5 个文件 + 本报告；本地 commit 中文标题，不 push。
- 红线门：`python3 tools/redline-check.py` 要求 rc=0（落盘后复跑；不新增 allowlist）。
- 零外发、零设备写、零 y700 写入。

## 6 独立审核后修订（2026-12-20，审核记录在审核仓 `reports/review-external-drafts-20261220.md`）

> 全部仍为**未外发**；只改文字，不动落点与结论。

| 文件 | 改前 | 改后 | 为什么 |
|---|---|---|---|
| `phosh-gcc-panels-issue-draft.md` | 正文 34 行 / 1862 字符，无 `Assisted-by:` 行 | 27 行 / 1521 字符，尾部 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.` | 1862 字符 > gitlab issue 软线 1600 ⇒ U7 WARN；`world/phosh/phosh` 的 U24 escalation 已 2 strikes（U7=FAIL），必须压到软线内；该仓强制披露（U9），原正文只有散文句，无 `Assisted-by:` |
| `stevia-350-design-reply-draft.md` | 正文 37 行 / 1819 字符，含 `follow-up` | 19 行 / 1138 字符，去掉 greeting 与 `follow-up`，补 #72 URL 锚点 | 回帖硬线 22 行（37 行 = U7 FAIL）；`follow-up` 触 U18；U8 需锚点 |
| `pms-26-link-comment-draft.md` | `Assisted-by: pi coding agent (LLM)` | 补 `; reviewed and edited by the author.` | 与本批披露措辞统一（human in the loop） |
| `wayland-343-readonly-checklist.md` | 待审点 6 只说「plain disclosure」 | 明确统一措辞一行 | 同上 |
| `phosh-2005-rebase-checklist.md` | 硬件型号行「留人工决定」 | 加一条：rebase 已经重写两枚 commit，顺手 scrub 无额外代价 | 外发前止损 |

- 机器读数（`upstream-gate check --no-receipt --offline`，逐份草案）：gcc-panels issue `U7`/`U9` PASS；
  stevia reply `U7`（21→19 行，WARN 软线 12）/`U8` PASS、`U18` 已消；pms reply `U7`/`U8`/`U9` PASS。
  每次 check 的 `U4`（缺 dedup 证据 JSON）与 `U19`（`--preference-evidence`）属**投递前必须补的 check 参数**，不是正文缺陷。
- `python3 tools/redline-check.py`：rc=0；本目录 + 本报告 机型词/本机路径 grep = 0。
