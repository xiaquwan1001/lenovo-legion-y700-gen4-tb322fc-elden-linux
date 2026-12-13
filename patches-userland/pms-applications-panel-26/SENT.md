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
