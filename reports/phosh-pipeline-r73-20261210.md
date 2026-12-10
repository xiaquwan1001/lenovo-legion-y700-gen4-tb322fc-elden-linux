# phosh 平台面判读（第七十三轮 lane d，2026-12-10）

> 只读轮：未改 MR / 未发评论 / 未 push / 未写设备。全部读数 = `gitlab.gnome.org` API 走 **CERNET IPv6 直连**
> （`curl -6 --noproxy '*'`，`PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME`，每条套 `timeout -k 5 60`），原始 JSON 在 `out/phosh-r73/`。
> 现查时刻 = `2026-12-10T06:44Z`。

## 0 结论（三句）

1. 用户收到的 **“Pipeline #1161145 has failed!”** 说的是**旧提交 `ba689419f4`** 的 MR 管线：唯一红 job = `7496772 commit-log-check`，
   首错 `Commit description in commit message subject should be properly Capitalized`（我方当时把 subject 写成小写开头的 `rotation-manager: add …`）；
   该 sha **已被 force-push 取代**，现 MR 头是 `aed8d787f6` / 管线 **1161994**（18 success、0 failed、2 manual），**这封失败信对当前代码无效**。
2. **`abi-compliance-checker`（job `7503413`，`when: manual` + `allow_failure: false`）按 CI 语义是「阻塞型手动 job」，但在本上游仓库不阻塞合并** ——
   实证：本项目最近 5 个已合并 MR（`!2017 !2016 !2001 !2015 !2007`）的 `head_pipeline.status` **全是 `manual`（Blocked）**，`!2007` 甚至在管线建立 **8 秒后**就被合了。
3. **建议：不 play**。理由 = 不 play 不影响合并；而 play 对本 MR 是「必然通过、证明不了什么」的空转（改动只碰 `phosh_headers`，不碰 `libphosh` 公共 ABI），
   反而多一次把 fork 管线刷红/触发通知的机会；仅当 guidog 明确要求时再点（产物 `build:lib-debian-forky` 的 artifacts **2026-12-12T09:14Z 过期**，之后想 play 也只能等新管线）。

## 1 1161145 vs 1161994 读数

| 项 | `1161145`（旧） | `1161994`（当前 MR 头） |
|---|---|---|
| sha | `ba689419f4` | `aed8d787f6` |
| source / ref | `merge_request_event` / `rotation-suggestion` | 同 |
| status / detailed | **failed / Failed** | **manual / Blocked** |
| created → finished | `2026-12-08T01:04:54Z` → `2026-12-09T09:12:57Z` | `2026-12-09T09:12:57Z` → 未结束 |
| jobs | 20 个：17 success、1 failed（`commit-log-check` `7496772`，`script_failure`）、2 canceled（`abi-compliance-checker` `7496776`、`unit-test:native-alpinelinux-edge` `7496771`） | 20 个：**18 success、0 failed、2 manual**（`abi-compliance-checker` `7503413` allow_failure=false；`unit-test:native-alpinelinux-edge` `7503408` allow_failure=true） |
| 关键 job | `commit-log-check` 的 `check-commits --signed-off-by` 判「subject 首字母须大写」 | `commit-log-check` `7503409` **success**（已改成 `rotation-manager: Add a sensor-suggest mode`） |

- 1161145 的失败**根因是 commit-log-check，不是代码**：trace（`out/phosh-r73/trace_7496772.log`）原文
  `01E   commit: ba689419f434edfc1a014183b262d81498289a75` / `01E   rotation-manager: add a sensor-suggest mode` /
  `01E 1. Commit description in commit message subject should be properly Capitalized. E.g. 'monitor: Avoid crash on unplug'` +
  `01E ERROR: Job failed: exit code 1`（`2026-12-08T01:05:09.891Z`）。
- **这封失败信的时间点解释（推断，非文档原话）**：commit-log-check 早在 `12-08T01:05:10Z` 就红了，但同管线还有一个阻塞型手动 job，
  管线 `finished_at` = **`2026-12-09T09:12:57Z`**（= force-push 新 sha 的时刻，两个 pending manual job 同时被标 `canceled`，`finished_at` 也是该秒）
  ⇒ 管线直到那一刻才「结束」为 failed。故失败通知最可能是 **12-09T09:12:57Z** 发的；`reports/phosh-phoc-follow-r69-20261209.md` 里
  「12-08T01:12 读到 status=manual」与此一致（UI 先显示 Blocked，后收尾成 Failed），**两者不矛盾**。
- 结论口径：**看到 #1161145 的失败信 = 上一版（12-08 那版）commit-log 小写问题；新版已经绿了，不需要任何动作**。

## 2 abi-compliance-checker 判定（play / 不 play）

**一句话：不 play。**

依据（分层标明）：

1. **CI 配置事实（直接证据）**：`.gitlab-ci.yml@aed8d787` L385-404 —— `stage: analyze`、`needs: [build:lib-debian-forky]`、
   `script: meson setup --reconfigure -Dabi-check=true _build . && meson compile -C _build`，
   `rules:` 三条：`$CI_COMMIT_TAG` / `changes: NEWS|src/libphosh.syms.in` / **`when: manual`**；**未写 `allow_failure`**
   ⇒ 该 job 在 `rules` 里定义 `when: manual` ⇒ 默认 `allow_failure: false` = **阻塞型手动 job**（GitLab 文档原文见下）。
2. **GitLab 语义（直接证据，文档）**：<https://docs.gitlab.com/ci/jobs/job_control/> 「In blocking manual jobs: `allow_failure` is `false`,
   which is the default setting for jobs that have `when: manual` defined inside `rules` … **Merge requests in projects with Pipelines must succeed
   enabled can’t be merged with a blocked pipeline** … The pipeline shows a status of blocked.」
   ⇒ 是否真阻塞**取决于项目设置「Pipelines must succeed」**，不是取决于这个 job 本身。
3. **本项目实测：不阻塞（直接证据）**：最近 5 个 merged MR 的 `head_pipeline`：

   | MR | merged_at | head_pipeline.id | head_pipeline.status | 管线所在项目 |
   |---|---|---|---|---|
   | `!2007` | `2026-12-09T15:51:04Z` | 1162248 | **manual** | 16747（上游） |
   | `!2017` | `2026-12-03T16:45:24Z` | 1158090 | **manual** | 16747 |
   | `!2016` | `2026-12-03T11:23:10Z` | 1157909 | **manual** | 16747 |
   | `!2001` | `2026-12-03T07:13:01Z` | 1157712 | **manual** | 16747 |
   | `!2015` | `2026-12-01T09:39:52Z` | 1156432 | **manual** | 16747 |

   `1162248` 的非 success job 只有 `abi-compliance-checker`(manual, allow_failure **false**) 与 `unit-test:native-alpinelinux-edge`(manual, true)，
   管线 `created 15:50:56Z`、MR `merged 15:51:04Z` —— **同一形态的 blocked 管线照合不误** ⇒ `Pipelines must succeed` 在此实例/项目上 **未把 blocked 当红**。
4. **play 的成本（解读）**：需要 `build:lib-debian-forky` 的 artifacts（`7503397` success，37.3 MB，**过期 `2026-12-12T09:14:55Z`**）；
   play 后要跑 `-Dabi-check=true` 的整编（同型 job 耗时 114 s）+ `abi-dumper` + `abi-compliance-checker`，约 **2–4 min runner 时间**。
5. **play 的失败风险与信息量（解读 + 一条直接证据）**：本 MR 触碰的是 `phosh_headers`（`rotate-button.h`、`rotate-button-geometry.h`、`rotation-suggestion.h` 新增），
   **没有**改 `libphosh_headers`、也没有改 `src/libphosh.syms.in`（`merge_requests/2018/diffs` 文件清单 + `src/meson.build` diff 原文可核）；
   参考 dump `src/libphosh-abi.dump`（443 722 B）里 `phosh_rotation_manager` 命中 **0 次** ⇒ ABI 面根本没动。
   ⇒ play 的结果可预期是「Compatible / 无变化」，**证明不了任何东西**；唯一副作用是把 `manual` 变 `success`（或极小概率因工具问题变红并把管线刷 Failed）。
6. 何时改口 play：**只在 guidog / 合并前有人点名要 ABI 报告时**；届时注意 artifacts 已过期（12-12）⇒ 需要先让新管线重跑 build:lib-debian-forky。

## 3 谁在等谁（表）

| 项 | 谁在等谁 | 已等多久（截至 06:44Z） | 我们能做的一步 |
|---|---|---|---|
| `phosh!2018`（`rotation-manager: Add a sensor-suggest mode`，sha `aed8d787f6`，opened，`draft=false`，`has_conflicts=false`，`blocking_discussions_resolved=true`，`detailed_merge_status=unchecked`，人类评论 **0**） | **等 guidog（维护者）评审** | MR 开于 `12-07T03:32Z` = **3 d 3 h**；最后一次活动是**我方** force-push（`12-09T09:12:57Z`，21 h 前） | 无。**不再动**：改版/催问只会加噪（H25 未裁前尤其）；下次只按 reviewer 意见改 |
| `phosh#1165`（旋转按钮，11 notes） | **等 guidog** 回我方 `12-08T01:04:53Z` 的修复回帖（覆盖他 12-07 两点：orientation-lock 下按钮不出现、`PhoshRotationManagerMode` 枚举化） | guidog 末条 `12-07T15:11:37Z` ⇒ 我方回帖后静默 **2 d 5 h** | 无新信息就不追（同线程 1 条/轮纪律）。**唯一例外**是 H25 若裁定「我本人过目后再发」，则以后每帖先过你 |
| `phosh!2013`（app-grid Mobile Friendly 菜单） | **无人等** —— `guidog` 已于 `2026-11-30T06:51:23Z` **closed**，并留流程要求「you need to really put a human in the loop」（只 1 条 note） | 已关 **9 d 23 h** | 无。**不改**（若续做，按他的指示改投 phosh-mobile-settings apps panel，属新提案不是复活本 MR） |
| `phoc#125`（back 手势） | **等我们**：guidog `2026-11-28T08:50:53Z` 明说「不是 phoc 代码，是 toolkit/protocol 集成，见我对 `!829` 的意见」 | 我方末条 `2026-11-28T09:42:12Z` ⇒ 双方静默 **11 d 21 h** | 我们已把 `!829` 转 draft（`phoc!829` 现 = draft / `detailed_merge_status=draft_status` / pipeline success / 末次更新 `2026-11-28T09:42Z`）；下一步是 **H26** 的裁定，不是回帖 |
| （附）`wayland-protocols#343` | 等 `agx` 回我方 12-04 两问（前缀 `wp_` vs `xdg_`、可用性 per-surface vs per-toplevel）；Fred Funk 12-08 已表态愿做 kwin 示例 | 我方 12-04 起 **6 d**；H28 回帖 12-09 已发 | 无（本 lane 不动作；`!829` 的前置在 #343） |

## 4 H25 / H26 现态与能替用户省掉哪一步

**H25（phosh/phoc 面回帖是否一律你本人过目）—— 仍未裁，仓内没有任何「已裁定」的痕迹**：
- `TASKS/HUMAN.md` 里 H25 行仍是待裁表述（`phosh!2013` 被 guidog 关闭 + 「you need to really put a human in the loop」，`2026-11-30T06:51:23Z`），指针 `reports/phosh-phoc-follow-r69-20261209.md` §1。
- `.pi/AGENT-OPS.md` §7 现查：**没有** phosh/phoc 面的例外条目（全文 `grep -n phosh .pi/AGENT-OPS.md` = 0 命中）⇒ 这一面**仍走「默认允许、发完报备」**，`send-approval.sh` 闸只管内核补丁/上游信件、不管 GNOME issue/MR 评论。
- **能替你省掉的一步**：你只需回一句「该面一律过目」或「维持默认」。若选「过目」，我把它写成 §7 例外行 + `TASKS/HUMAN.md` 归入已完成；此后 `!2018`/`#1165`/`phoc#125` 的每条回帖我都先给成品给你看（本 lane 已零外发，与两种裁法都兼容）。

**H26（要不要开 `phoc!829` 这条线）—— 同样未裁，且它是 `phoc#125` 唯一的前置**：
- 现状：`phoc!829` = `Draft: cursor: Add an edge swipe back gesture`、`draft=true`、`detailed_merge_status=draft_status`、`head_pipeline.status=success`、2 条 note、末次更新 `2026-11-28T09:42:08Z`。
- 底料已在仓内（`patches/upstream/wayland-navigation-intent-20261129/`：`xdg-nav-v1.xml` + phoc 服务端原型 + `mininav.c` 实编通过），`TASKS/next/T35.md` 仍写「等 #125 维护者回复」、`TASKS/next/T85.md` 仍写「等 agx 两问 → 才开 Draft MR」。
- **能替你省掉的一步**：H26 与 H25 可以**一句同时裁**（「phoc 线开，且该面回帖都给我过目」）。开的话我先按 `!829` 的意见逐条对表出件（不外发），第一步产物 = 对表清单 + `xdg-nav` 与 `!829` 意见的差集；不开的话就把 `!829` 维持 draft、`T35/T85` 标「暂缓」，省掉这条线每轮的监控开销。

## 5 原始读数（命令 + 摘录）

出口：`curl -6 --noproxy '*'`（CERNET IPv6 直连）+ `PRIVATE-TOKEN`；单端点全 200（`merge_requests/2018` 走 **上游** 项目 `World%2FPhosh%2Fphosh`，走 fork 41528 会 404，这是正常——MR 不在 fork 上）。

```sh
TOK=$(grep GITLAB_TOKEN_GNOME ~/.config/pi-auto/tokens.env | cut -d= -f2 | tr -d '" ')
P='https://gitlab.gnome.org/api/v4/projects/41528'          # fork xuqianhui1001/phosh
G='https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh'
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$P/pipelines/1161145"          # -> out/phosh-r73/pipelines_1161145.json
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$P/pipelines/1161145/jobs?per_page=100"
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$P/pipelines/1161994"
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$P/pipelines/1161994/jobs?per_page=100"
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$P/jobs/7496772/trace"
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$G/merge_requests/2018"
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$G/merge_requests/2018/discussions?per_page=100"
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$G/issues/1165/notes?per_page=100&sort=desc"
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$G/merge_requests/2013"
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" 'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/issues/125'
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" 'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/merge_requests/829'
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$P/repository/files/.gitlab-ci.yml/raw?ref=aed8d787f698322a12c9b94b7ff9e088dbc8d75a"
timeout -k 5 60 curl -6 --noproxy '*' -sS -H "PRIVATE-TOKEN: $TOK" "$G/merge_requests?state=merged&per_page=25&order_by=updated_at"
```

摘录 1 —— `pipelines/1161145`：`{"id":1161145,"status":"failed","source":"merge_request_event","created_at":"2026-12-08T01:04:54.955Z",
"updated_at":"2026-12-09T09:12:57.523Z","finished_at":"2026-12-09T09:12:57.517Z","duration":433}`；
jobs 非 success 三条：`7496776 abi-compliance-checker canceled allow_failure=false finished_at 2026-12-09T09:12:57.479Z`、
`7496772 commit-log-check failed script_failure finished_at 2026-12-08T01:05:10.030Z`、
`7496771 unit-test:native-alpinelinux-edge canceled allow_failure=true finished_at 2026-12-09T09:12:57.502Z`。

摘录 2 —— `pipelines/1161994`：`{"status":"manual","detailed_status":"Blocked","created_at":"2026-12-09T09:12:57.373Z"}`；
jobs 统计 = `18 success / 0 failed / 2 manual`；两条 manual 原文：
`7503413 abi-compliance-checker analyze manual allow_failure=false`、`7503408 unit-test:native-alpinelinux-edge test+docs manual allow_failure=true`；
依赖件 `7503397 build:lib-debian-forky success duration 114.2s artifacts 37 322 006 B expire 2026-12-12T09:14:55Z`。

摘录 3 —— `merge_requests/2018`：`{"iid":2018,"state":"opened","title":"rotation-manager: add a sensor-suggest mode","draft":false,
"detailed_merge_status":"unchecked","merge_status":"unchecked","has_conflicts":false,"blocking_discussions_resolved":true,
"user_notes_count":0,"sha":"aed8d787f6…","updated_at":"2026-12-09T09:12:57.084Z","head_pipeline":{"id":1161994,"status":"manual",
"sha":"aed8d787f6…","detailed_status":"Blocked","updated_at":"2026-12-09T09:20:14.388Z"}}`。
`?with_merge_status_recheck=true` 复读一次仍 `unchecked`（该值是**未计算**，不是红；`merge_status=unchecked` 同义）。
discussions 7 条**全是 system 事件**（`added 1 commit` ×3、`changed title`、`changed the description`、`mentioned in issue #1165`）⇒ **人类评审评论 0**。

摘录 4 —— `#1165` notes（desc）：`xuqianhui1001 2026-12-08T01:04:53.030Z`（本人回帖，覆盖两点）→ `guidog 2026-12-07T15:11:37.217Z` →
`guidog 2026-12-07T15:03:08.199Z` → `xuqianhui1001 2026-12-07T13:00:07.553Z`；`updated_at 2026-12-08T01:04:53.098Z`、`user_notes_count 11`。

摘录 5 —— `!2013`：`{"state":"closed","closed_by":"guidog","updated_at":"2026-11-30T06:51:23.940Z","user_notes_count":1}`。
`phoc#125`：`{"state":"opened","updated_at":"2026-11-28T09:42:12.077Z","user_notes_count":13}`，末两条 = 我方 `11-28T09:42:12Z`
（「moved !829 to draft … taking the question to the protocol/toolkit」）+ guidog `11-28T08:50:53Z`（指向 `!829`）。
`phoc!829`：`{"iid":829,"state":"opened","draft":true,"title":"Draft: cursor: Add an edge swipe back gesture",
"detailed_merge_status":"draft_status","head_pipeline":"success","updated_at":"2026-11-28T09:42:08.756Z","user_notes_count":2}`。

摘录 6 —— `.gitlab-ci.yml@aed8d787` L385-404（原文）：

```yaml
abi-compliance-checker:
  image: ${DEBIAN_IMAGE}
  stage: analyze
  needs: [build:lib-debian-forky]
  <<: *build_before_script
  script:
    - meson setup --reconfigure -Dabi-check=true _build .
    - meson compile -C _build
  artifacts:
    paths:
      - _build/src/libphosh-abi.dump
      - _build/src/abi-compliance-check-report.html
    when: always
  rules:
    - if: $CI_COMMIT_TAG
    - changes:
        paths:
          - NEWS
          - src/libphosh.syms.in
    - when: manual
```

摘录 7 —— 已合并 MR 的 `head_pipeline` 现查（证明 blocked 不阻塞合并）：`2017 manual`、`2016 manual`、`2001 manual`、`2015 manual`、`2007 manual`（`2007`：pipeline 1162248 `created 2026-12-09T15:50:56.899Z` / MR `merged 2026-12-09T15:51:04.715Z`）。

---
**本轮零外发**：未改 MR/issue、未发 note、未 `push`、未 write 设备；仅读 API + 写本报告与 `out/phosh-r73/`。
