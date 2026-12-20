# drm/panel: skip enable after a failed prepare — v4（**备料，零外发**）

> **本目录只备料**：未发 `git send-email`、未跑 `send-approval.sh --request/--approve`、未 push。
> 是否真发由维护者对 `<20261204090459.1019182-1-xiaqinghuan@mail.ustc.edu.cn>`
> （「要 v4 还是 follow-up」）的答复决定；答复 = v4 后由父代理走
> `send-approval.sh --request` → **用户核对** → `--approve` → `SEND.sh --yes`。

## 为什么出这一版

来源 = sashiko 对已发 `[PATCH v3]`（MID `<20261204040332.175830-1-…>`，patchwork `15052888`，
`patches/upstream/drm-panel-failed-state-v6-20261204/`）的一条 `[Low]`
（`<sashiko-outbox-249081@kernel.org>`，2026-12-04T04:19:24Z，台账 key `b139208a0a19cd02`）。
两条 finding 均判真（证据 `archive/20261219-reports-old/panel-v3-send-rereview-20261204.md` §4.1/§5）：

- **L-1 commit message 锁断言过宽**：「All reads and writes … happen with follower_lock held」读起来像
  全局成立，但 4 个面板驱动仍在 backlight `->update_status()` 里无锁读标志
  （`panel-anapass-ana38407.c:228`、`panel-samsung-sofef00.c:179`、`panel-synaptics-tddi.c:59`、
  `panel-samsung-s6e8aa5x01-ams561ra01.c:768`）。v3 只把 **core 的四个 helper** 收敛进锁。
- **L-2 kernel-doc 未同步**：`include/drm/drm_panel.h` 的 `@follower_lock` 仍只写
  `Lock for followers list.`，而 `prepared`/`enabled`/`prepare_failed` 都在这把锁下读写。

## 改了什么（相对 v3 只有两处，代码零改动）

1. **Subject** `[PATCH v4]`；commit message **第三段**限定到 core helper，并显式声明驱动侧无锁读是既有行为：
   「… in these four drm_panel helpers … Panel drivers that read the flags from a backlight
   `->update_status()` callback still do so without the lock; that is pre-existing behavior
   and is not changed here.」
2. **`drm_panel.h` 的 `@follower_lock` doc**：`Lock for followers list, and for the prepared,
   enabled and prepare_failed flags.`（新增一个 hunk `@@ -253,7 +253,8 @@`）。

**未改**：`drivers/gpu/drm/drm_panel.c` 的 hunk 与 v3 **逐字节一致**（`cmp` 过提取段）；
`From`/`Date` 沿用 v3 头（`Date: Fri, 4 Dec 2026 11:08:48 +0800`，未改）；`BASELINE.tsv` 原样复制。
`diff v6/0001 v8/0001` 的全部差异 = Subject 行 + 第三段 + diffstat（44+/13− → 46+/14−）+
`drm_panel.h` index 行 + 新增的 `@follower_lock` hunk + 第二个 hunk 的头行号 `-280,+281`。

## 基线：未漂

| 项 | 值 |
|---|---|
| 树 | `~/elden-cache/src/drm-misc-next`，`git fetch` 后 HEAD `a5646fb87c1c70c9da9f2f173029d5b6cd4773cf` |
| blob | `drm_panel.c = 26d9378563f5…f8f13`、`drm_panel.h = d9059a9606fc…48f2` ⇒ **与 `BASELINE.tsv` 一致（未漂）** |
| 试应用复原 | 前后 `git status --porcelain \| wc -l` = **0 / 0**，`rev-parse HEAD:<两文件>` 逐字回原值 |

## 门禁读数（2026-12-04 17:08 CST 实跑）

| 门 | 命令 | 读数 |
|---|---|---|
| G1 apply | `git -C ~/elden-cache/src/drm-misc-next apply --check <补丁>` | **rc=0**（两文件都 applies clean） |
| G2 claim | preflight G1 内（`patch-claim-check.sh`） | `[ok] rc=0` |
| G3 checkpatch strict | `checkpatch.pl --no-tree --strict - < <补丁>` | **`0 errors, 0 warnings, 0 checks, 123 lines checked`** |
| G5 msg-style | `python3 scripts/msg-style-check.py <补丁>` | 正文 18 行 / 最长 73 列 / 3 段 → **`VERDICT: GREEN` rc=0** |
| 汇总 | `scripts/send-preflight.sh --series <本目录> --no-rcpt` | **`VERDICT: OK`**，G1/G2/G3/G5/G6 全 `[ok]`（G6 `2/2 confirmed`）；`PREFLIGHT_OK …` |
| receipt | — | `reports/artifacts/send-preflight/drm-panel-failed-state-v8-20261204-20261204T090828Z.txt`（**最终件的那份**；`…T090815Z` 是补 `-- `签名尾前的同内容版，已被覆盖式重跑取代，留档不参与判定） |

**未跑**（按任务边界）：`send-approval.sh --request/--approve`、`SEND.sh`（连 dry-run 也没跑）、任何发送。

## 件指纹

- 补丁 sha256 = `7fe52c8ec4f867df1aadeb0579b5e865c354e38fb85b762b84002143effcda62`
- `BASELINE.tsv` = `fe8eae3114048933fc43dccaba206bed8fb58ba54eda1daac49b96a50579ad27`（= v6 同件）
- `SEND.sh` = `6789d9c5b488835302b4246957f4ee5becc29e16c26aabbe0acf9ff3daaf7738`（仅 `SERIES=` 改为 v8）
- 对照：v3 补丁 sha256 = `73f065e66b306b05e1264cfa4d0b481592719dc630715b39ad742eafa9f5bca1`（已批准指纹未受影响）

## 放行前人工动作（父代理/用户）

1. 维护者答复 = 要 v4 ⇒ `scripts/send-approval.sh --request --series patches/upstream/drm-panel-failed-state-v8-20261204 --send-sh $PWD/SEND.sh`，把 `out/mail-<日期>/APPROVAL-REQUEST.md` 呈用户核对。
2. 用户批准后才 `--approve`，再由 `SEND.sh --yes` 发（SEND 模板自带 receipt 新鲜度 + approved 指纹双硬门）。
3. 若维护者答「follow-up」⇒ 本目录冻结不用，把 L-1/L-2 折叠进后续那版。
