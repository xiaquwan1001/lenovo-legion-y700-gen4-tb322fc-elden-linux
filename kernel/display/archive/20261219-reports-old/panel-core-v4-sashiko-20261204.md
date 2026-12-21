# drm/panel core 补丁 v1 的 sashiko 评审：3 条判读 + 修法 + 四道门（2026-12-04）

**对象**：`patches/upstream/drm-panel-failed-state-20261203/0001-drm-panel-skip-enable-after-a-failed-prepare.patch`
（已发，patchwork **15051099**，Message-Id `<20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn>`，
dri-devel，state `new`，2026-12-03T15:09:51Z）。
**评审**：sashiko-bot 2026-12-03T15:33:29Z，**一条评论（comment id 27433259）内含 3 条 finding**。
**本轮零外发**：只做 `GET`（patchwork API / gitlab raw / cgit plain）、本地克隆与本地编译；无 POST、
无 `git send-email`、无 push、无设备操作；`SEND.sh` 仍 `exit 99`。

取数：
```sh
curl -sS --noproxy '*' https://patchwork.kernel.org/api/patches/15051099/comments/   # 1 条评论 / 3 findings
curl -sS --noproxy '*' https://patchwork.kernel.org/api/1.2/patches/15051099/        # msgid / date / state
```

判读基准树 = **drm-misc-next**（`a5646fb`，`drm_panel.c` blob `26d9378`，1234 行；
`drm_panel.h` blob `d9059a9`），本机实克隆：`/tmp/dmn`。驱动侧引用取 mainline plain 现取件
（`drivers/gpu/drm/sti/sti_dvo.c`、`drivers/gpu/drm/bridge/analogix/analogix-anx6345.c`）。

---

## 1. 逐条判读（三档：真问题 / 事实不成立 / 需澄清）

### #1 `[Medium]` — `drm_panel_disable()` 在 `prepare_failed` 时跳过 disable ⇒ **真问题**

- 被评代码：v1 在 `drm_panel_disable()` 开头（next 基线 `drivers/gpu/drm/drm_panel.c:733` 之后）加了
  `if (panel->prepare_failed) return;` —— **在原有 `!panel->enabled` 判定（`drm_panel.c:745`）之前**。
- 调用方反例（真实在树内）：`analogix-anx6345.c:584` `anx6345_bridge_enable()` 先
  `drm_panel_enable()`（`:591`），**之后**才 `anx6345_start()`（`:593`）→ `anx6345_poweron()`（`:275`）
  → `drm_panel_prepare()`（`:314`）。即**这一驱动是 enable 先于 prepare 的**。
  于是 `prepare()` 失败时 `panel->enabled == true` 且 `prepare_failed == true`；随后
  `anx6345_bridge_disable()`（`:569`）→ `drm_panel_disable()`（`:578`）被 v1 的新早退拦掉：
  `funcs->disable()`、`backlight_disable()`、followers 的 `panel_disabling()` 全部不执行，
  `panel->enabled` 卡在 true（`drm_panel.c:772` 到不了）⇒ 背光/显示残留，后续 enable 只报
  "already enabled"。
- 结论：**真问题**（v1 引入的回退，直接抵消了「失败后别乱动硬件」的初衷）。
- 修法：**不跳过**，只在 `!panel->enabled` 那一支用标志抑制警告；enabled 面板照旧完整关断。

### #2 `[Medium]` — `prepare_failed` 的无锁读/写（TOCTOU + data race）⇒ **真问题**

- 事实（v1 落点）：`prepare()` 在 `follower_lock` **内**写标志（`drm_panel.c:589` 后的 hunk）；
  `enable()` 的检查在 `mutex_lock()`（`:691`）**之前**；`unprepare()` 的「读 + 清」在
  `:627` 的 `if (!panel)` 之后、`mutex_lock()`（`:644`）**之前**。⇒ 同一 `bool` 有一写者持锁、
  两个读者不持锁，是标准的 unsynchronized access；sashiko 给的 `prepare()` 睡眠→`enable()` 穿过的
  交错（`enable` 在 `prepare` 失败**之后**仍调 `funcs->enable()`）是这一缺口的直接后果。
- 可达性：`anx6345_get_modes()`（`anx6345.c:425`）在 `anx6345->lock`（`:431`）下经 `anx6345_poweron()`
  （`:435`）调 `drm_panel_prepare()`，而 `anx6345_bridge_enable()`（atomic enable）只持 modeset 锁；
  两者不互斥 ⇒ 该交错不是理论构造。即便不追求这个具体交错，缺锁本身也足以让「跳过 enable」
  这个机制被并发绕过。
- 结论：**真问题**（修法不需要改核心既有锁结构，只是把标志的读写挪进 `follower_lock`）。
- 修法：`prepare/unprepare/enable/disable` 四处的 `prepare_failed` 读写**全部**在 `follower_lock` 内；
  为让 `unprepare()`/`disable()` 的早退路径也在锁内，`mutex_lock()` 前移到状态检查之前
  （原来「先查 `prepared`/`enabled`、再取锁」，现在「先取锁、再查」，顺带把这两处的状态检查与锁
  串行化 —— 这是 sashiko 建议的 "in all four helpers" 的最小落地）。

### #3 `[Low]` — commit rationale 不准 + `@prepare_failed` kernel-doc 不全 ⇒ **真问题**

两半都成立，分开验：

- **(a) rationale 错**：v1 正文写「`panel->prepared` 一直是 false 与『面板根本没有 prepare 回调』无法区分」。
  跑代码不成立：`drm_panel_prepare()` 在 `funcs->prepare` 为 NULL 时**也**置 `panel->prepared = true`
  （`drm_panel.c:591-596`，赋值在 `if` 之外）。真正不能拿 `prepared` 当门的是**有些调用方不 prepare 就
  enable**：`sti_dvo_pre_enable()`（`sti_dvo.c:236`）在 `:268` 直接 `drm_panel_enable()`，
  全文件**没有** `drm_panel_prepare()`（`grep -c` = 0）⇒ 那里 `prepared` 恒 false 而 enable 必须照跑。
- **(b) 文档不全**：v1 的 kernel-doc（`include/drm/drm_panel.h:282` 之后新增）只说「enable() 被跳过直到
  prepare() 成功」，**没提 `drm_panel_unprepare()` 也会清标志**，而 v1 的实现正是靠 unprepare 清。
- 结论：两半都 **真问题**；修法 = 重写 commit 正文 + 补 kernel-doc（无代码语义变化）。

**三档汇总**：#1 真问题、#2 真问题、#3 真问题（无一条落「事实不成立」/「需澄清」）。
即 v1 需要修订 —— 不是措辞问题，而是「会漏关断一个已 enable 的面板」+「机制被并发绕过」。

---

## 2. 修法：`v2` 重发整枚（`patches/upstream/drm-panel-failed-state-v5-20261204/`）

**为什么不出 0002，而是 `[PATCH v2]` 单枚重发**：#3(a) 是 **commit message 的事实错误**，而 commit
message 不可能用后续补丁修；#1/#2 又落在 0001 已改的**同一批 hunk**（`prepare()` 失败分支、
`unprepare()`/`disable()` 早退），出 0002 会与前一枚直接冲突且无法表达「替换」。故 v2 重发。
（`patches/upstream/drm-panel-failed-state-20261203/0001-*.patch` 保持**已发内容冻结**，未改一字节。）

| finding | v2 落点 | 关键差异 |
|---|---|---|
| #1 | `drm_panel_disable()` | 删掉 `prepare_failed` 早退；`!enabled` 分支里 `if (!panel->prepare_failed) dev_warn(...)` ⇒ enabled 面板照常关断 |
| #2 | 四函数 + `mutex_lock` 前移 | 标志读写全在 `follower_lock` 内；`unprepare()`/`disable()` 状态检查移进锁内 |
| #3 | commit message + `drm_panel.h` kernel-doc | 正文改「enable() 不能靠 `prepared`，因为有驱动（`sti_dvo_pre_enable()`）不 prepare 就 enable」；doc 补「prepare()/unprepare() 都会清」 |

净变化 `2 files changed, 39 insertions(+), 8 deletions(-)`（v1 为 31+/1−）。
`v2` 目录另有 `README.md` / `BASELINE.tsv` / `SEND.sh`（`exit 99`）。

补丁指纹（供 `send-approval.sh` 将来对指）：`0001-*.patch` sha256 =
`79d8b6aec98f7a638a3e7c0d2ffa785a8184b4124f82b62a8f8351853d10ca93`
（已发 v1 存档同名的 sha256 = `cb37a7886e0d2a190577707e46c3abe2018387fa90e42881253d6b428f9d042a`，本轮未动）。

---

## 3. 四道门原始读数（2026-12-04 实跑）

| 门 | 命令 | 原始读数 |
|---|---|---|
| **G1 apply @ 真 drm-misc-next** | `git clone --depth 1 --branch drm-misc-next --filter=blob:none --no-checkout https://gitlab.freedesktop.org/drm/misc/kernel.git /tmp/dmn`；`git -C /tmp/dmn sparse-checkout set drivers/gpu/drm include/drm`；`git -C /tmp/dmn checkout a5646fb`；`git -C /tmp/dmn apply --check -v <v2 patch>` | `正在检查补丁 drivers/gpu/drm/drm_panel.c...` / `... include/drm/drm_panel.h...`；**rc=0**（无 offset） |
| **G1b apply @ mainline** | `git -C /tmp/drmpanel/mlcheck apply -v <v2 patch>`（HEAD `ca0fb2a`，先 `git apply -R` 反打 v1 回到 pristine） | `块 #1 成功应用于 673（偏移 85 行）` … `块 #1 成功应用于 301（偏移 21 行）`；**rc=0**（**偏移 85/21**，见 §5 风险） |
| **G2 checkpatch** | `perl build/daily/scripts/checkpatch.pl --strict --no-tree --no-signoff <v2 patch>` | `total: 0 errors, 0 warnings, 0 checks, 96 lines checked`；`has no obvious style problems and is ready for submission.` **rc=0** |
| **G3 msg-style** | `python3 scripts/msg-style-check.py <v2 patch>` | `正文 12 行(不含 2 行 trailer) / 最长行 73 列 / 3 段`；`VERDICT: GREEN` **rc=0** |
| **G4 编译** | `make -C /tmp/drmpanel/mlcheck O=/tmp/drmpanel/build-x86 -j8 W=1 drivers/gpu/drm/drm_panel.o`（`CONFIG_DRM=y`、`CONFIG_DRM_PANEL=y`） | `CC drivers/gpu/drm/drm_panel.o`；**rc=0**，W=1 零 warning；`strings build-x86/drivers/gpu/drm/drm_panel.o \| grep -c "failed to prepare"` = `1`（对象里确有改后代码） |
| **G5 漂移门（追加）** | `scripts/upstream-blob-drift.sh --check --series patches/upstream/drm-panel-failed-state-20261203 --series patches/upstream/drm-panel-failed-state-v5-20261204` | 4 行全 `same`；`NO-DRIFT（rc=0）`；`--self-test` = `SELF-TEST PASS（rc=0）` |

G4 用的是 mainline 编译树（本机没有可编译的 drm-misc-next 全树；sparse clone 只有 `drivers/gpu/drm`
+ `include/drm`）。四函数体在 next/mainline 逐字一致（只差行号），所以这道门验的是「这段 C 编得过、
无 warning」，不是 next 树的完整 Kbuild。G1 才是对 next 的落树门，且是用**真树**（`a5646fb`）跑的，
不是上一轮的自建最小仓库。

---

## 4. 台账纠偏（前后 diff）

`patches/upstream/drm-panel-failed-state-20261203/README.md`：`git diff --numstat` = `46新增 / 5删改`，要点：

```diff
-# drm/panel: failed-prepare state in core（2026-12-03，**未投递**）
+# drm/panel: failed-prepare state in core（2026-12-03，**已发**）

-> 本目录 = 备料件；**不发送**（`SEND.sh` 硬编码 `exit 99`）。
+> 本目录 = **已发那一版（v1）的存档**：`0001-*.patch` 内容冻结，不再改动；后续修订见
+> `../drm-panel-failed-state-v5-20261204/`。
+
+## 投递事实（2026-12-04 台账纠偏）
+| 实发时刻 | 2026-12-03T15:09:51Z |
+| Message-Id | `<20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn>` |
+| patchwork | **id 15051099**，project `DRI Development`（dri-devel），state `new` |
+| 评审 | sashiko-bot 2026-12-03T15:33:29Z 一条评论，含 3 条 finding |
+| 我方处置 | 修法落 `../drm-panel-failed-state-v5-20261204/`，待用户二次核对后放行 |

- 未 `git send-email`、未 push、未建 MR。
+- **已 `git send-email`**（2026-12-03T15:09:51Z / patchwork 15051099）；未 push、未建 MR。
+- `SEND.sh` 保持 `exit 99`：本目录**已发过**，脚本永不重发；重发/修订必须先走
+  `scripts/send-approval.sh --request` + 用户 `--approve`。
+- 修订件（v2）= `../drm-panel-failed-state-v5-20261204/`。
```

另新增两个 `BASELINE.tsv`（`20261203` 存档目录 + `v5` 目录各一份，同一基线）：

```
drivers/gpu/drm/drm_panel.c	drm-misc@drm-misc-next	26d9378563f5ceae851d953fe07052c2127f8f13
include/drm/drm_panel.h	drm-misc@drm-misc-next	d9059a9606fcf818ca060d90ffa0f6679de048f2
```

**为什么 tree_ref 不是漂移门默认的 `torvalds@master`**：DRM 补丁进的是 drm-misc-next，`git apply`
的上下文取自它；两棵树已分叉（next 缺 `drm_panel_bridge_add_typed()` / `devm_drm_panel_bridge_add*()`，
`struct drm_panel` 字段顺序不同，同枚补丁在 master 要偏移 85 行）。用 master 当判据只会得到「mainline
也变了」这种与 rebase 决策无关的噪声；上一轮「对 mainline 亦 rc=0」其实是在 v7.4.0（`c00529b`）上测的，
现在的 master（`drm_panel.c` blob `ecc44ec`，1342 行）已不能再原样落。

**顺带修掉的一个门禁缺陷**：`scripts/upstream-blob-drift.sh` 的 `drm-misc` 树 URL 少了仓库段
（登记值 `…/drm/misc/-/raw`，实际应为 `…/drm/misc/kernel/-/raw`）⇒ gitlab 回 **200 + HTML 错误页**，
探活判 `branch-unreachable(http=200)`，于是凡 `drm-misc@…` 的系列**恒 rc=2 不可核**。2026-12-04 改 URL
（1 行）+ 改注释（原注释称「drm-misc 匿名取件必失败」已不成立），实测 4 行全 `same`（rc=0），
`--self-test` 仍 PASS。范围仅限 `drm-misc` 这一个树条目，其他树的 URL/判定未动。

---

## 5. 残留风险 / 待办

1. **v2 尚未外发**：需用户二次核对 + `scripts/send-approval.sh --request/--approve`；本轮不发。
   发送前要按 `.pi/AGENT-SEND-TEMPLATE` 口径重跑 `get_maintainer.pl` 取收件人。
2. **G1b 偏移 85 行**：v2 对**当前** mainline master 只做到「能落、能编」，语义上 mainline 的
   `struct drm_panel` 字段顺序/`follower_lock` 位置已变，若 drm-misc 合并进 mainline 后要 rebase，
   需以 next 为准重取上下文。
3. **锁范围不是「全量统一」**：v2 让 `prepare_failed` 的读写全在 `follower_lock` 内，并为此把
   `unprepare()`/`disable()` 的 `prepared`/`enabled` 判定也移进锁内；但 `enable()` 原有的
   `if (panel->enabled)` 早退（`drm_panel.c:686`）仍在锁外未动（不属本轮 finding）。若维护者要求四
   函数状态判定完全统一，`enable()` 还差这一处 —— 属可选的进一步收紧，不是本修法的正确性前提。
4. **回复文本未写**：sashiko 3 条的逐条回信属「回信」面（不在补丁闸内），本轮任务只要求判读 + 修法 +
   四道门 + 台账，故未起草；需要时按「AI 披露 + 可复现证据 + 逐条回应」三件套另起。
