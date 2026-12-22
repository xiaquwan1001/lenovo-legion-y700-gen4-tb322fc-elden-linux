# SENT — phosh-mobile-settings #26 外发登记

上游：`World/Phosh/phosh-mobile-settings`（project id 21486），维护者 `guidog`。

## note 2964821 — 形态评论（2026-12-13T07:41:25.122Z，comment 非 MR）

详见 `out/t133-pms/SENT.md`（正文真源 `out/t133-pms/issue26-comment-draft.md`，4 张帧已内嵌）。
引出的评审 = guido 2026-12-13T13:24Z note **2964976**（四条：面板语义 / reset 是整体 / 行尾 `>` / 结构留 portal+notification）。

## note 2965025 — 逐条回应四条评审（2026-12-13T15:10:41.878Z，comment 非 MR）

- URL：<https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/26#note_2965025>
- 投法与正文：`POST https://gitlab.gnome.org/api/v4/projects/21486/issues/26/notes`，
  `curl --data-urlencode "body@out/pms-26/reply-body.txt"`（**`glab api -F/-f …@file` 在本版本对 multipart/长正文一律 HTTP 400，别再用**）
- 正文真源：`out/pms-26/reply-body.txt`，sha256 `4ef48b3507942c5a17d2c0461b85edbd67eab17f088bfdb1df9149f134d733ec`（3 013 B）
- 回读：`GET /projects/21486/issues/26/notes/2965025` ⇒ body sha256 `291f2e72bef9e0e022ecb9da35af726b34032cabb5b648a42c7ef00275776b96`（3 012 chars）；
  与本地**只差尾部换行**（GitLab 剥掉结尾 `\n`），`strip()` 后逐字相等
- 正文无本机路径/机型：`grep -nE '/home/xuqianhui|TB322FC|Lenovo Legion|elden' out/pms-26/reply-body.txt` ⇒ 无匹配
- 附件（项目 uploads，已内嵌正文）：
  - `shot-r96-panel-1.png` → `/uploads/71fc32544bb0c6a71a539dffb4244600/shot-r96-panel-1.png`
  - `shot-r96-nm-open.png` → `/uploads/1958d1870e373e44539e93c28252a3fb/shot-r96-nm-open.png`
  - `shot-r96-bottom.png` → `/uploads/6ed6ae0c5cf6da53315dfeb61955c10f/shot-r96-bottom.png`
  - `shot-r96-reset.png` → `/uploads/ad667eafb5accc8db4c4d0ee01209382/shot-r96-reset.png`
- 请求：仍**未开 MR**（等 guido 一句认可）

## 件

| 文件 | 说明 |
|---|---|
| `0001-pms-applications-panel-adaptive.patch` | 上一轮实现（基于 `main@193e5e1`） |
| `0002-applications-panel-generalize.patch` | 本轮四条评审的改实现（叠在 0001 之上；在 `53eff94` 干净树 `git apply --check` rc=0） |

## 指针

- 报告：`reports/pms-26-review-r96-20261213.md`（四条落点 + 构建/单测读数 + 上机 C1–C6 + 回读比对）
- 上一轮：`reports/t133-pms-adaptive-apps-20261213.md`

## note 2969970 — 行副标题改 Comment（2026-12-18T03:16:34.017Z）

- 回应 guido note `2969476`（2026-12-17T16:47:20Z）：应用行打印应用名 + `Comment`，不打印 desktop id。
- 正文真源：`out/pms-26-row-comment-20261218/reply-body.txt`（已投，含 AI 披露）；回读 note id `2969970`。
- 代码/构建/产物/回退：`reports/pms-26-row-comment-20261218.md`；补丁 `patches-userland/pms-26-row-comment-20261218/`。

## Draft MR !418 — 累计全部修复（2026-12-20）

- 上游 MR：<https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/merge_requests/418>
  （`Draft: applications-panel: Add Applications panel`，source `xuqianhui1001/phosh-mobile-settings:applications-panel-26` → `main`）
- 本地树：`~/src/pms-133-adaptive` 分支 `pms-26-mr`，rebase 到 `origin/main@86aabfc`；单提交 `67b43419`
  （含 r96 四条评审 + 行 Comment + dialog 标题 Comment；补 `po/POTFILES.in`；去掉自写 `strv_contains` 改用 `g_strv_contains`）。
- 门禁：`upstream-gate check` rc=0（FAIL=0 WARN=2，draft sha256 `c8e98d15…`），receipt
  `~/.pi/agent/state/upstream-gate/receipts/latest.json`；探针/查重/频率证据 `/tmp/pms26-{probe,dedup,flood}.json`（临时件）。
- 构建/单测：`elden-chroot-build --name pms-133 --test force-adaptive --test application-sections` ⇒ 384/384 ninja，
  `2/2 meson test OK`（13 条）；CI pipeline `1168934`（fork 项目）跑中，`sanity` 已 PASS。

## MR !418 更新推送与 a11y 回帖（2026-12-22）

- 本地 `pms-26-mr` 单提交 amend：`a5d2545` → `5915b10`（含 guido 8 条 inline 重构：dialog→隐藏复用 `AdwViewStackPage`、`AdwSwitchRow`、`MsApplicationSettingsSection` 构造器表、util 改名/文档/测试；以及 tyrylu a11y：`MsApplicationRow` role=button、Reset 行 `AdwButtonRow`；back 的 Gtk-CRITICAL 与 CJK 顶栏裁切修复）。
- 设备上机 v2（HEAD `5915b10`，二进制 sha256 `2c4258ff…`）判据 ②④⑤⑥⑦⑧ 全 PASS，设备已恢复原件；读数 `device/out/pms-26/mr418-v2/READINGS.md`。
- Reviewer 独立复核：代码无阻断；`git diff --check`/`g-style.py` rc=0，单测 12 条（4+8）OK。
- 远端已推 fork `xuqianhui1001/phosh-mobile-settings:applications-panel-26`（`--force-with-lease`，`67b43419` → `5915b10`，保持 Draft）；新 pipeline `1170296` running。
- MR !418 描述已按新代码更新（page / builder table / `ms_force_adaptive_update` / 12 tests），API 回读与草稿 `strip()` 相等（1223 字符）。
- a11y thread `1f0a390e…` 已回帖 note `2973784`（逐条对应 tyrylu note `2973148` + guidog `2973247`，含设备证据与 AI 披露）；发前 `upstream-gate check` rc=0（FAIL=0 WARN=3 SKIP=1），receipt `/tmp/pms418-reply-receipt.json`；API 回读正文与草稿一致。
- 未新增 issue；未 resolve 远端旧讨论（留待维护者复核）。
