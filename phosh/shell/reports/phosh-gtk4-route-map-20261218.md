# phosh GTK4：上游路线地图 + 选线预检（2026-12-18）

> 目的：日后若再开 GTK4/上游 fork 重基线类工作，**先看这张图再投资源**，避免重演 phosh!1563 的「在维护者不走的路上干了 3 轮」。
> 事实全部为 2026-12-18T07:4x–07:5xZ 用 `glab api --hostname gitlab.gnome.org` 现查；刷新命令见 §5。
> 前作（依赖/卡点细读，2026-12-17）：`reports/phosh-gtk4-migration-route-20261217.md`；本轮审计：`reports/phosh-1563-guidog-audit-20261218.md`。

## §0 一句话

**上游 GTK4 迁移只走两条线**：
1. **GTK 侧新 API**：`GNOME/gtk!10010`（guidog 自己的 Draft：`GdkCustomSurface` + `GtkPlain`，设计评审在 otte 手上，2026-11-03 重基到已合入的 `gtk!10387`；实用还依赖 matthiasc 的 Draft `gtk!9851`）；
2. **phosh main 上的小步准备**：跟踪 issue **`World/Phosh/phosh#65`** 的「Steps that can be done on `main`」清单，逐个 UI / widget 拆小 MR（arun-mani-j / guidog 一直在这么做）。
**不是**再把 2026-01-09 就停更的 Draft **phosh!1563** 重基到 main，也**不是**给 `gtk4-layer-shell` 加 phosh 专用补丁（该方案已被 GTK 原生接口取代；wmww 自述该库继续独立维护，见 §1）。

## §1 路线全景（现查状态 @2026-12-18）

| 路线/对象 | 链接 | 现态 | 最近活动 | 判读 |
|---|---|---|---|---|
| **phosh#65** GTK4 跟踪 issue | https://gitlab.gnome.org/World/Phosh/phosh/-/issues/65 | **open**（2019-04-18 开，无 milestone） | 最后人类评论 **2026-06-04** guidog：「Here's a very early draft for the needed GTK4 bits: GNOME/gtk!10010 … needs a lot more work on the GTK side」 | **唯一 canonical 入口**；含「Steps that can be done on `main`」清单（§2） |
| **gtk!10010** Add GdkCustomSurface interface | https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010 | **Draft/opened**（author **guidog**，source `custom-surface`） | 2026-06-04 创建；2026-11-03 guidog 重基到 `!10387`；2026-12-17 我方 note 2968855（实机 ordering/API 反馈，无回复） | **上游正在做的 GTK 侧方案本体**；设计未收敛（§1.1） |
| ↳ 依赖 **gtk!10387** | https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10387 | **merged 2026-11-05** | — | 前置已解除 |
| ↳ 依赖 **gtk!9851** Untangle GtkWindow and GtkRoot | https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/9851 | **Draft/opened**（author **matthiasc**） | updated 2026-09-18 | 实用前还要等它（guidog 描述明说「to make any practical use of this we need !9851」） |
| ↳ 跟踪 **GTK#2132** GTK4 and Wayland shells | https://gitlab.gnome.org/GNOME/gtk/-/issues/2132 | open（33 notes） | updated 2026-07-02 | 设计讨论主贴（otte/wmww/bugaevc 都在） |
| **phosh!1563** Draft: Port to GTK 4 | https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1563 | **Draft/opened + has_conflicts**（author arun-mani-j，非我方） | head `666e85bb` 停在 **2026-01-09**；2026-12-17 我方评论 + guidog 负评 note 2969324 | **不要投**：陈旧、有冲突、维护者明确不走（「roads we're not going to take」） |
| `guidog/gtk` 分支 `gtk-shell` | https://gitlab.gnome.org/guidog/gtk/-/tree/gtk-shell | 个人 WIP 分支 | 最后 commit **2023-07-03** | 历史原型（「demonstrated a fully running GTK4 Phosh」所指一类的证据）；非活跃开发面 |
| `guidog/phosh` 分支 `gtk-4` | https://gitlab.gnome.org/guidog/phosh/-/tree/gtk-4 | 个人 WIP 分支 | 最后 commit **2024-05-29** | 同上，历史 quick hack |
| `gtk4-layer-shell`（wmww） | https://github.com/wmww/gtk4-layer-shell | 活跃独立库（v1.3.0+） | wmww 2026-08-04 note 2828384：继续维护、不受 GTK 新 API 影响；bugaevc 2828425：预期将来大家**直接用 GTK 的 layer shell 支持**而不是 port 这个库 | **不是 phosh GTK4 的上游路线**；仅独立库 API 提案可单线讨论（我方 #134） |
| **phosh main 小步准备 MR（已合入样例）** | `!917` margin-start/end · `!1215` GTK4.10 deprecations · `!1675` `gtk_widget_set_visible` · `!1682` status-icon pixel-size · `!1694` checked vs active · `!1721` avoid `<packing>` · `!1757` GtkFilterListModel · `!1902` status-icons-box allow normal widgets · `!1667` Draft（closed）event-controller 准备 | 大多 **merged** | 2025-03 → 2026-05 持续有 | **正确玩法**：按 #65 清单挑一个面，小 MR、过 CI、不挂废弃分支 |
| **phosh#1373** ticket-box: Port away from evince+gtk3 | https://gitlab.gnome.org/World/Phosh/phosh/-/issues/1373 | **closed** 2026-12-16（作为 #65 重复关闭） | guidog 确认走 papers | 已定：ticket-box 用 papers（GTK4 库），非阻塞项 |

### §1.1 gtk!10010 的设计现状（决定「能不能直接去写消费方代码」）

- otte 2026-08-01（note 2824957）定的 API 形状：`GtkPlain`/`GdkCustomSurface` **不可子类化**（final）→ 加 `GdkCustomSurfaceImplementationInterface` + `gtk_plain_set_implementation()`（仅未 realize 前可设）+ `gdk_custom_surface_new(display, impl)`（construct-only）→ configure 处理由接口/GdkCustomSurface 内部协作完成，「ordering mess 不可能发生」。
- guidog 2026-07-31 已出 v0.2（`GtkPlain`），2026-08-02 v0.3 修 sync/refcount；**截至 2026-12-18 head 仍是 pre-otte 形状**（GtkPlain 为 derivable type、`gtk_plain_new()`/`gdk_custom_surface_update_size()` 只声明未实现、版本宏不一致 —— 见 `reports/phosh-gtk4-migration-route-20261217.md` §3 与我方 note 2968855）。
- 我方 note 2968855（2026-12-17）给的实机证据与 otte 方向一致（首次 measure width=0 / pre-configure buffer commit 是 GDK/GtkPlain 状态机问题，不应靠 demo 的 `gdk_display_sync()`）。
- **结论**：GTK 侧还在 API 设计阶段，phosh 侧消费代码（!1563 重基线、layer-surface workaround、gtk4-layer-shell 补丁）都可能随接口变化返工；**当前唯一稳的 contrib 面 = #65 的 main-ready 准备项 + 在 !10010 上给消费方实测约束**。
- **2026-12-23 上游刷新**：guidog 于 2026-12-18T10:22:10Z 推送 `!10010` **v0.4**（note `2970180`，head `4718cff0`，pipeline `1168066` failed）：引入 `GdkSurfaceRoleInterface`（map/unmap/request_size/ack_configure）、`GtkPlain` 改 final 并接收实现 role 的类、`GdkCustomSurfaceInterface`；晚于本报告 12-18 07:4xZ 的 pre-otte 快照。依赖未变：`!10387` merged、`!9851` 仍 Draft/opened、`#2132` open。v0.4 是否被 otte 接受尚未证实；**管线 1168066 失败原因已取证**（2026-12-23，只读 job trace）：3 个 allow_failure=false job 失败 —— `gnomeos-x86_64`(7550020) 新 demo `demos/custom-surface/custom-surface.c:182/184` 用 `g_autofree`/`g_autoptr` 撞项目级 `-DG_DISABLE_CLEANUP=1`（该 runner glib 2.91.0）、`reference docs`(7550035) `gi-docgen --fatal-warnings` 报 `Unable to find method 'Gdk.CustomSurface.new'`（`gdk/gdkcustomsurface.c:126` 悬空 `[ctor@…]` 引用）、`gobject-linter`(7550031) 23 违例（12 条在 `gtk/gtkwindowprivate.h` 的悬空声明 + 11 条在新代码）。全是 v0.4 自家源码问题、非基础设施 ⇒ **不基于 v0.4 写消费方代码、不追加消费方约束**；trace 原文与关键日志行见 `phosh/gtk/gtk-10010/reports/gtk-10010-pipeline-1168066-trace-20261223.md`。

## §2 phosh#65 的「可在 main 上做」清单（原文要点，2026-12-18 查）

- 用 GTK3 的 `gtk-builder-tool simplify --replace foo.ui` 逐文件简化 UI（单个文件一个小 MR；忽略 `True/False→1/0`；已有大批历史 commit 做过，剩余面现查）。
- 找出「GTK4 里不可子类化」的 widget，改成组合/delegation。
- 按 GTK 迁移文档 `preparing-in-gtk-3x` 做低侵入准备。
- `tools/` 里的 standalone 程序可用于逐 widget 准备：`app-grid-button`、`app-scroll`、`app-grid-standalone`、`notify-blocks/notify-server-standalone`（可在可重基 GTK4 分支处理 UI 文件，用 `gtk4-builder-tool simplify --3-to-4`）。
- 单测可先编译通过：`test-media-player`、`test-end-session-dialog` 等。
- 已被维护者接受的样例（证明玩法可行）：见 §1 表 `phosh main 小步准备 MR`。

## §3 这次选错的模式（复盘成判据）

1. **没先看 tracker issue**：#65 在 2026-06-04 就写明了路线（gtk!10010 + main 准备清单），我们 12-17 才从零读代码/读 MR。
2. **把「作者不活跃 + 长期 Draft + 有冲突」的第三方 MR 当作可交付载体**：!1563 head 2026-01-09、`has_conflicts=true`、最后更新 2026-05-09。
3. **在维护者明确要替换的依赖上加码**：继续改 `gtk4-layer-shell` subproject 补丁（0001–0004）/开 API issue #134，而 GTK 侧在造 `GdkCustomSurface`。
4. **外发内容本身干净但时机/载体错**：评论带 AI 披露、可复现读数、无提问；仍然被看成「AI heavy detour / eating maintainer time」。

## §4 再开前的 10 条预检（每条 1 条命令，30 秒内做完）

```sh
G="glab api --hostname gitlab.gnome.org"
# 1. 目标项目有没有跟踪 issue / milestone（先读再写）
$G "projects/World%2FPhosh%2Fphosh/issues?search=gtk4&state=open"
# 2. 维护者自己的 Draft/在推 MR（author 过滤）
$G "projects/World%2FPhosh%2Fphosh/merge_requests?state=opened&per_page=100"
# 3. 想投的 MR：head 日期 / 冲突 / draft / pipeline / 最近 human note
$G "projects/World%2FPhosh%2Fphosh/merge_requests/1563"   # 看 updated_at, has_conflicts, detailed_merge_status
$G "projects/World%2FPhosh%2Fphosh/repository/commits/666e85bb" # 看 committed_date
# 4. 依赖链（GTK 侧前置是否 Draft/merged）
$G "projects/GNOME%2Fgtk/merge_requests/10010" | python3 -m json.tool | grep -E 'state|updated_at|detailed_merge_status'
# 5. 维护者个人 WIP 分支是否活跃（别把 2023/2024 原型当活分支）
$G "projects/guidog%2Fgtk/repository/branches/gtk-shell"
$G "projects/guidog%2Fphosh/repository/branches/gtk-4"
# 6. 替代库维护者立场（是否被上游路线取代）
$G "projects/GNOME%2Fgtk/merge_requests/10010/notes?per_page=100" | grep -i "layer-shell"
# 7. main 上的准备面是否已做（看 ui 文件/属性，别重复劳动）
grep -rn "<packing>\|margin-left\|has-focus" src/ui/*.ui | head
# 8. 目标仓库 tracker 是否有 pinned/置顶路线说明（本项目：phosh#65）
# 9. 外发前：先问「这条对正在推的路线有信息量吗」——有（像 gtk!10010 的实机 ordering 证据）才发；没有（!1563）就存档不发
# 10. 若维护者已给方向性负评：停止投入/不追评（ledger 关账），保留产物存档
```

**通过条件**：① tracker/维护者 MR 能指向同一路线；② 不是在 stale Draft 上追加；③ 不需要改 upstream 已打算替换的依赖；④ 外发内容对活跃路线有增量信息。任一条不满足 ⇒ 只做本地研究/存档，不投构建/设备/评论资源。

## §5 刷新读数命令（写报告前重跑）

```sh
G="glab api --hostname gitlab.gnome.org"
$G "projects/World%2FPhosh%2Fphosh/issues/65" | python3 -c 'import sys,json;d=json.load(sys.stdin);print(d["state"],d["updated_at"])'
$G "projects/World%2FPhosh%2Fphosh/issues/65/notes?per_page=20&sort=desc&order_by=created_at" | python3 -c 'import sys,json;[print(n["author"]["username"],n["created_at"],(n.get("body") or "")[:120]) for n in json.load(sys.stdin)]'
$G "projects/GNOME%2Fgtk/merge_requests/10010" | python3 -c 'import sys,json;d=json.load(sys.stdin);print(d["state"],d["sha"][:10],d["updated_at"],d["detailed_merge_status"])'
$G "projects/GNOME%2Fgtk/merge_requests/9851" | python3 -c 'import sys,json;d=json.load(sys.stdin);print(d["state"],d["updated_at"])'
$G "projects/World%2FPhosh%2Fphosh/merge_requests?state=opened&per_page=100" | python3 -c 'import sys,json;[print(m["iid"],m["author"]["username"],m["updated_at"][:10],m["title"][:60]) for m in json.load(sys.stdin)]' | head -40
```

本地相关产物：`reports/phosh-gtk4-migration-route-20261217.md`（依赖/卡点细读）、`reports/phosh-1563-guidog-audit-20261218.md`（负评判读）、`reports/phosh-gtk4-1563-round3-20261217.md`（!1563 重基实验读数）、`out/phosh-gtk4-1563-20261217/`（!1563 产物与 API 草案）、`src/phosh1563`（fork 分支存档）。
