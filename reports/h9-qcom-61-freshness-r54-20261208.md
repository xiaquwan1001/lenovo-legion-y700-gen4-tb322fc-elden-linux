# H9（`qcom-linux#61` 催问稿）新鲜度复核 + 一页决策单 — 2026-12-08（第五十四轮 lane B）

**只读复核，零外发；不改稿本体。** 稿 = `out/gitlab-20261208-r51/comment-61-draft.body.md`（写于 2026-12-07）。
现查时间：2026-12-08 04:43–04:55 UTC+8（本地时间）。原始输出全部落 `out/gitlab-20261208-r54/`。
读数方式：salsa API（`PRIVATE-TOKEN`，`timeout -k`，默认代理）+ 本机 fork 树 `~/elden-cache/build/replay-20261129/pristine-7.2.15`。

## 1. 逐条复核表（13 条；判定：一致 / 漂移 / 不可核）

| # | 项 | 稿中值 | 现查值 | 判定 | 取数命令 |
|---|---|---|---|---|---|
| 1 | 分支 head | `064079b8`（标题 `debian/watch: look for 7.x releases on kernel.org`） | `064079b8a8f097271f0969acfe4adb62330d27b9`，同标题，created 2026-12-03T20:10:59+08:00 | **一致** | `GET /projects/120653/repository/branches/mobian-sm8750-7.2` → fork-branch-sm8750.json；`git ls-remote … refs/heads/mobian-sm8750-7.2` → fork-lsremote.txt |
| 2 | watch 改动面 | `48bccc69…064079b8` 1 提交，watch `v6.x`→`v7.x` | 1 commit / 1 file（`debian/watch`）；head watch 内容为 `kernel/v7.x` | **一致** | `GET /repository/compare?from=48bccc69&to=064079b8` → compare-watch.json；raw watch → watch-head.txt |
| 3 | CI 链 | parent 1229766 success；child 1229767 job `build-arm64-cross`（10771730）success，finished 2026-12-04T13:38:38Z | 1229766 success（13:38:39Z）；10771730 success，finished_at 2026-12-04T13:38:38.392Z | **一致** | `GET /pipelines?per_page=10` → pipelines.json；`GET /pipelines/1229767/jobs` → child-jobs.json |
| 4 | image deb 字节数 | 38 554 400 B | 38 554 400 B（zip 内 `debian/output/linux-image-7.2-sm8750_7.2.15-1_arm64.deb`） | **一致** | `GET /jobs/10771730/artifacts` → artifacts.zip（sha256 `dc59d80b…`，与 r51 同值）→ ci-artifact-listing.txt |
| 5 | headers 字节数 | 9 129 920 B | 9 129 920 B | **一致** | 同上 |
| 6 | 7.3 四分支 | sdm670=7.3.8-1@`e836e13a`(12-06)、sdm845=7.3.8-1@`6148deff`(12-06)、sc7280=7.3.7-1@`38dda22a`、sm6350=7.3.6@`1a038884` | sdm670 `e836e13a` 12-06T14:25Z / 7.3.8-1；sdm845 `6148deff` 12-06T07:24Z / 7.3.8-1；sc7280 `38dda22a` 11-30 / 7.3.7-1；sm6350 `1a038884`、Makefile SUBLEVEL=6（无 debian/changelog，404 属预期） | **一致** | branch-*.json + changelog-*.txt（sm6350 走 raw Makefile → sm6350-makefile-head.txt） |
| 7 | 最新 tag | `v7.2.15`（`497791a0`）/ `v7.3.7`；**无 `v7.3.8`** | v7.2.15 → `497791a0a96b…`；v7.3.7 → `c75c928b…`；tags 全列表无 v7.3.8 | **一致** | `GET /repository/tags?per_page=100` → upstream-tags.json |
| 8 | payload 文件数/增删 | 184 文件 / +41197 −719 | 本机 fork 树 `git diff --shortstat 497791a0 48bccc69` = **184 files changed, 41197 insertions(+), 719 deletions(-)** | **一致** | 见 §取数（本机树）；API compare 因大 diff 折叠不可用于行数（compare-payload.json 记录用） |
| 9 | payload 提交数 | 3 commits | 远端 `497791a0..48bccc69` 实为 **4 枚**：`63b11105`（elden payload v2）→ `af711f67` → `fa13c024` → `48bccc69` | **漂移（3→4）** | compare-payload.json + 本机树 `git log --oneline 497791a0..48bccc69` |
| 10 | 模块数 | 1494 个 .ko | CI 产物（同一 job、同字节）内 **1495** 个 `.ko`（11-30 本地构建为 1494，非同一构建体） | **漂移（1494→1495，产物语境）** | artifacts.zip → image deb → `tar tf data.tar.xz \| grep -c '\.ko$'` → modules-count.txt |
| 11 | dtb 字节数 | `qcom/sm8750-lenovo-elden.dtb` = 149 098 B | 149 098 B（同 CI 产物） | **一致** | 同上 → dtb-size.txt / dtb-path.txt |
| 12 | 7.2 分支最后动静 | sdm670 `5c80cc9f`、sdm845 `7f7dca80`、sm6350 `49fdcdbb`（11-01/11-02）；sc7280-7.2 10-22 `479a9602` | r51（12-07）已实测一致；本轮 API 未再单查该组分支（无新动作迹象：7.2 线无新 tag） | **不可核（本轮未重查，r51 读数 + 无新 tag 旁证）** | r51 live-readings.json（upstream_branches_72）；upstream-tags.json |
| 13 | AI 披露/语气外的叙述性内容（UTS 7.3.6 在跑、`Documentation/.renames.txt` 1185 行、dtbinst 竞态、droid-juicer!46） | — | 非纯数字项：UTS/基线为仓内 report 实测（device-probe-20261201.md），droid-juicer!46 现查仍 **opened**（updated 2026-12-03T13:57Z） | **一致（抽样）** | droid-juicer-mr46.txt；`GET gitlab.com/api/v4/projects/mobian1%2Fdroid-juicer/merge_requests/46` |

小结：**一致 9 条，漂移 2 条（#9、#10），不可核 1 条（#12，非漂移）**。

## 2. 外部状态两条

- **`Mobian-team/devices/kernels/qcom-linux#61`**：state = **opened**；notes 总数 4（含系统性 3 条 title/description 变更记录）；末条实质评论 = 我方 841141，`xuqianhui`，**2026-12-03T03:18:35.020Z**（description 更新版）。上游侧至今**零回复**。（issue61.json / issue61-notes.json）
- **`Mobian-team/packaging-tools#3`**：**仍 opened**（issue "simple-ci cross build of arm64-only packages: dpkg-buildpackage runs without -a arm64…"，updated 2026-12-04T04:07:10Z，0 回复）。（packaging-tools-issue3.json）

## 3. 一页决策单

### ① 稿在等的 5 个问题（回 go 我就做什么）

1. **Target branch?** —— 新切 `mobian-sm8750-7.3`，我方 payload rebase 上去提 MR；若不肯为新 SoC 切分支，改走 wiki `qcom-wip` + `mobian-recipes/devices/qcom/packages/` 放 `.deb`。
2. **7.2 还是 7.3（或 7.4）?** —— 按回答 rebase 到指定 7.3 tag（现 `v7.3.7`）；内容已在 7.3.6 基上日常跑，只差重序列化+重编。
3. **`Source:` 名字?** —— 按 `linux-<series>-<soc>` 惯例设 `Source: linux-7.3-sm8750`（或按维护者给的名字改 `debian/control`）。
4. **quilt 还是树内 payload?** —— 把 payload 迁进 `debian/patches/sm8750/` + `series`，对齐 `mobian-sdm670-7.3` 的形态。
5. **11-30 遗留两小项**（`Documentation/.renames.txt` 误入 tag；`Makefile.dtbinst` 高 `-j` mkdir/install 竞态）—— 说一声即各开一枚上游侧 MR。

### ② 到点口径

- 我方末条评论 = `2026-12-03T03:18:35Z` → **+5 d = `2026-12-08T03:18:35Z`（今天，已到点）**。
- issue 开帖 = `2026-11-29T13:01:48Z` → +5 d = `2026-12-04T13:01:48Z`（**已超 4 天**）。
- 上游侧对我方 #61 全部动静（11-29 开帖、12-03 描述更新）**零回应**。

### ③ 发 / 不发的代价与风险（各 2）

**发（催问）：**
- 得：到点正当（末条 +5 d 恰好今日）、稿内全部关键数字刚复核过（9/13 一致）、两个 follow-up（mobian-recipes toml、droid-juicer 配置）被它卡着，催是合理推进。
- 险：① 维护者可能觉得被催（11-29 至今才 9 天、上游 7.2 线自己也在慢速走），语气已按「答一个词就够」写软；② 若回「not now」，我方承诺「保分支、下个 release 再来」，等于把 sm8750 合入推迟一个周期。
**不发（继续等）：**
- 得：零打扰风险；7.3 线还在动（12-06 刚有 7.3.8-1），过几天问可拿到更准的 rebase 目标。
- 险：① 两个 follow-up 无限期悬置，设备镜像缺 Wi-Fi/触屏/扬声器（16 件固件不可再分发）；② 分支/CI 证据继续老化（下次复核成本再付一遍），且「开帖 +5 d」口径已破，再等无新正当性。

### ④ 建议窗口与发前门

- **建议窗口：今天（2026-12-08）即可发** —— 末条 +5 d 恰在今日 03:18Z 过线，且全部可核数字本轮刚验；发前不重跑复核。
- 发前门（逐条跑）：
  1. `scripts/send-approval.sh --request`（外发闸，逐次批准）；
  2. 频率门：确认 #61 我方上一条外发距今 ≥ 预设间隔（末条 12-03，已满足）；
  3. `scripts/send-rate.py --check`（rc=0 才准发）；
  4. 发后按 `.pi/AGENT-OPS.md` §7 报备：MID/链接/日志写 `SENT.md`。

### ⑤ 若有漂移，必须改稿的行（**本轮不改**，列出待用户裁决）

1. **第 13 行附近**（"Numbers from the 2026-11-30 note, unchanged: base v7.2.15 (497791a0), **3 commits**, 184 files…"）→ 现查远端 `497791a0..48bccc69` 为 **4 commits**（`63b11105` elden payload v2 在内）。若按「稿件引用 11-30 note 原文」口径可保留 3，但建议改为 "4 commits" 或写明计数口径，防维护者对照 compare 页数错。
2. **同段 "…1494 modules…"** → CI 产物（38 554 400 B 那个 deb）实测 **1495 个 .ko**；1494 是 11-30 本地构建的数字。建议改 "1494" → "1495" 或标注 "1494 (11-30 local build; 1495 in the current CI artifact)"。
3. （非必改）第 3 条更新里 "7.2 branches last moved 2026-11-01/11-02" 本轮未重查（r51 读数 + 无新 7.2 tag 旁证），发布前若求全可顺手再点一次分支接口。

---

**未发任何内容（零外发）；稿本体未改。**
原始读数：`out/gitlab-20261208-r54/`（fork-branch-sm8750.json、pipelines.json、child-jobs.json、artifacts.zip + ci-artifact-listing.txt、branch-*/changelog-*、upstream-tags.json、compare-*.json、issue61.json + issue61-notes.json、packaging-tools-issue3.json、droid-juicer-mr46.txt、modules-count.txt、dtb-*.txt、fork-lsremote.txt、watch-head.txt）。
