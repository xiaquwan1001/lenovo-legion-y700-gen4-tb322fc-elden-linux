# 对外批（2026-12-04 09:0xZ，用户「批准推荐的外发，刚刚提到的内容都可以操作」）

> 一次授权的三件事：① panel core v3 线程回信（已发）；② stevia 已合入分支清理（已删）；③ fd.o `#343` 状态+两个待定项（已评论）。
> 另有备料两件（未发）：panel core **v4**、`#343` 的协议 **XML 草案**。件与门禁读数逐条如下。

## 1. 已发：panel core v3 线程回信

| 项 | 值 |
|---|---|
| 时间 / MID | `2026-12-04T09:04:59Z` / `<20261204090459.1019182-1-xiaqinghuan@mail.ustc.edu.cn>` |
| Subject | `Re: [PATCH v3] drm/panel: skip enable after a failed prepare` |
| 线程 | `In-Reply-To: <sashiko-outbox-249081@kernel.org>`；`References` 含 v3 patch MID |
| 收件人 | To: Neil Armstrong、Jessica Zhang；Cc: dri-devel + 4 maintainer + lkml（dry-run RCPT **9/9**，无 REJECTED） |
| 发送结果 | `Result: 250` ×1，rc=0 |
| 归档复核 | +60 s lore `t.mbox.gz` HTTP 200，`From ` 计数 **3**（v3 + sashiko + 本信） |
| 正文 | 32 行、纯 ASCII、首段 AI 披露、逐条回应两条 `[Low]`、问「v4 还是 follow-up」并声明未发 v4 |
| 文件 | `out/mail-20261204/panel-v3-sashiko-low-reply.txt`、`SEND-panel-v3-low-reply.sh`、`logs/{dry-run,sent}-panel-v3-low-reply.txt`（`out/` 不入库）、报备 `out/mail-20261204/SENT.md` §4 |

## 2. 已做：stevia fork 分支清理

```
glab api --method DELETE "projects/xuqianhui1001%2Fstevia/repository/branches/input-surface-drop-dead-keypad-callback"  → 204
glab api "projects/xuqianhui1001%2Fstevia/repository/branches?per_page=100" → ['keypad-backspace-delete-surrounding', 'main']
```
`keypad-backspace-delete-surrounding` = 旧 `!344`（我方 closed，未合并）⇒ **保留未删**，是否清理属后续决策。

## 3. 账误更正（复核发现，非外发）

`stevia#127` 的 cleanup MR **就是 `!348` 本身**（`glab api …/merge_requests/348`：`author=xuqianhui1001`、`state=merged`；
`…/348/changes`：1 文件 `src/pos-input-surface.c`、**−19 行**），不是「`!348` 后继、未建」。
⇒ 无需新建、无需按新 main 重基。已改四处：`reports/d10-monitor-20261204-f.md` A3、
`archive/20261219-reports-old/pending-approvals-20261204.md` B6、`archive/20261219-reports-old/stevia-127-cleanup-mr-20261203.md` 尾注、`TASKS/NEXT.md` §4.16。

## 4. 已发：fd.o `#343` 状态 + 两个待定项（issue 评论，不在补丁闸内）

| 项 | 值 |
|---|---|
| 时间 / note | `2026-12-04T09:11:15.267Z` / note id **3831233** |
| 终点 | `https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343` |
| 内容 | ① 已有 XML 草案，只 intent + availability（无 phase/阈值/master）；② **问两个必须维护者定的点**：前缀 `xdg_` vs `wp_`（本协议不配置窗口管理，按上游 README 判据更像 `wp_`）、availability 归属层（per-surface vs per-toplevel，agx 2026-11-30T14:08Z 明说不确定）；③ 给草案形状（`navigate(action)` + `set_availability(action, availability)`）；④ AI 披露一行 |
| 下一步 | 得到 ack 后建 **Draft MR**（上游 RFC 惯例）；MR 内容属外发，仍按「需要你批」口径 |

## 5. 备料（零外发）

### 5.1 panel core v4 — `patches/upstream/drm-panel-failed-state-v8-20261204/`

| 项 | 读数 |
|---|---|
| 补丁 sha256 | `7fe52c8ec4f867df1aadeb0579b5e865c354e38fb85b762b84002143effcda62` |
| 改动面 | Subject `[PATCH v3]`→`[PATCH v4]`；commit 第三段把锁断言限定到四个 `drm_panel` helper 并声明驱动侧 `->update_status()` 无锁读是既有行为；`include/drm/drm_panel.h` 的 `@follower_lock` doc 补一句。**`drm_panel.c` hunk 与 v3 逐字节一致**（`diff` 只见上述两处） |
| 四道门（父代理独立复跑） | `git apply --check` rc=0（基线 `drm-misc-next a5646fb8`，树 `status --porcelain`=0）；`msg-style-check` `VERDICT: GREEN`（正文 18 行 / 73 列 / 3 段）；`send-preflight` `VERDICT: OK`（receipt `…T090828Z`）；checkpatch `--strict` `0 errors, 0 warnings, 0 checks, 123 lines checked` |
| 状态 | **等维护者对 §1 回信的答复**；答复=要 v4 才走 `send-approval --request` → 用户核对 → `--approve` → `SEND.sh --yes` |

### 5.2 `#343` 协议 XML 草案 — `patches/upstream/wayland-nav-343-20261204/`

| 项 | 读数 |
|---|---|
| 件 | `xdg-nav-intent-v1.xml`（155 行）+ `README.md`（58 行）+ `SELF-CHECK.md`（6 条） |
| 校验 | `xml.dom.minidom.parse` OK；`wayland-scanner {client-header,server-header,private-code}` 全 rc=0（父代理复跑 client-header + private-code） |
| 设计 | 逐条对齐 agx 2026-12-03T10:06:46Z 两分法：**只 intent**（`navigate(back|forward)`，事件描述明写「触发不可辨识」）、**无 phase/阈值**、对象挂 `wl_surface` 不依赖 xdg-shell、availability 为 client→compositor 状态（枚举，默认 `unavailable`） |
| 查重 | 上游树 65 XML：`interface name="*nav*"`=0；`nav-back|nav_back|nav-forward|nav_forward`=0；`navigat`=3 全散文 ⇒ 无重叠 |
| 未决（要 ack） | ① availability 归属层（surface vs toplevel）；② 前缀 `xdg_` vs `wp_`；③ `#343` 是否应缩到 `!526` 之下（RAOF） |
| 与旧稿关系 | 取代 `patches/upstream/wayland-navigation-intent-20261129/`（两分法之前：带 `phase` + `xdg_surface`），旧稿不再作 base |

## 6. 复跑命令

```sh
# 回信与归档
grep -E 'Message-ID|Result: 250' out/mail-20261204/logs/sent-panel-v3-low-reply.txt
curl -sSL 'https://lore.kernel.org/all/20261204040332.175830-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz' | zcat | grep -c '^From '

# v4 备料
sha256sum patches/upstream/drm-panel-failed-state-v8-20261204/0001-*.patch
git -C ~/elden-cache/src/drm-misc-next apply --check "$PWD/patches/upstream/drm-panel-failed-state-v8-20261204/0001-*.patch"
python3 scripts/msg-style-check.py patches/upstream/drm-panel-failed-state-v8-20261204/0001-*.patch

# #343 草案
wayland-scanner client-header patches/upstream/wayland-nav-343-20261204/xdg-nav-intent-v1.xml /dev/null
```
