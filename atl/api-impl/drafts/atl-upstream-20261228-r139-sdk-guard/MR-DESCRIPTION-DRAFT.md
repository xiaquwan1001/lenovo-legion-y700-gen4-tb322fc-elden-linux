# MR DESCRIPTION DRAFT — guarded `RESOURCES_SDK_INT` from targetSdk + `--sdk-int` branch fix（**未定稿 / 未外发 / 不可直接投**）

> 状态：**DRAFT only**。上游 issue **#131**（`RESOURCES_SDK_INT` 是否应取 targetSdkVersion，2026-12-20 投出）
> **0 评论 ⇒ 维护者方向未证实**；本文件不触发任何外发。投递前须：① 等 #131 方向确认（或用户批准以开 MR 征询）；
> ② 过 `upstream-gate` + 用户二次核对；③ 补 Signed-off-by。分支/base pin 待投前现查 `git ls-remote`。
>
> **2026-12-28T19:39–19:42+08:00 只读现查刷新**（`atl/reports/atl-upstream-check-20261228.md`）：
> - #131 仍 **opened / 0 评论**（`user_notes_count=0`、GraphQL `discussions=[]`、`updated_at=2026-12-20T10:50:08.124Z` 未变、
>   `participants` 仅作者、无 linked MR/assignee/label）⇒ 无维护者回复可转述，方向仍**未证实**。
> - master base pin **未前进**：`git ls-remote` HEAD/`refs/heads/master` = `2db81583224fa23503ef38ada9dcc25340a5652a`（2026-12-12T14:56:45Z）。
> - 上游 MR 搜索：`RESOURCES_SDK_INT` 0 条、`targetSdk` 0 条（无重复/争用）；项目 open MR 95 条（近两日 64 条有更新）。
> - **建议：继续等 #131，暂不进入外发门**（不投 MR、不催问、不评论）；待维护者回复后按其口径定稿再走门禁。

Suggested title:
`api-impl: derive RESOURCES_SDK_INT from targetSdkVersion for apps with minSdk >= 14`

Suggested branch: `fix/resources-sdk-guarded` (fork `xiaquwan1001`, base upstream `master`)
Base pin (re-verified 2026-12-28T19:39:58+08:00 via `git ls-remote`): `2db81583224fa23503ef38ada9dcc25340a5652a`（2026-12-12T14:56:45Z，未前进；与备料时 pin 相同）
Local patch: `upstream-master-sdk-guard.patch`（本目录；= `atl/api-impl/patches/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch`）
Guard-only delta vs unguarded 0002: `delta-vs-r138-unguarded.patch`

## Body draft

`Build.VERSION` sets `RESOURCES_SDK_INT = SDK_INT`, where `SDK_INT` comes from the APK's `minSdkVersion`
(`src/api-impl/android/os/Build.java`). `AssetManager` passes it as the resource-config `sdkVersion`, so `-vNN`
entries only match when `minSdkVersion >= NN`; e.g. a minSdk 21 app's `drawable-v24/` never matches
(`Resources$NotFoundException`).

This derives `RESOURCES_SDK_INT` from `max(minSdkVersion, targetSdkVersion)` via a new
`EarlyPackageParser.parseTargetSdkInt()`, but **only for apps declaring minSdk >= 14 (ICE_CREAM_SANDWICH)**;
pre-ICS apps keep `RESOURCES_SDK_INT = SDK_INT`. It also fixes the `Build.VERSION.SDK_INT` system-property
(`--sdk-int N`) branch, which previously left `RESOURCES_SDK_INT` at its `GINGERBREAD` default (split SDK identity).

Why the minSdk >= 14 guard: legacy appcompat apps (minSdk 7, targetSdk 20) ship `-v14` theme overrides that
drop app-namespace attributes (e.g. `Theme.Base.AppCompat.Light` v14 only sets framework `android:homeAsUpIndicator`)
while their layouts still reference the app attr (`?0x7f010021`); raising `RESOURCES_SDK_INT` alone selects the v14
style and `TypedArray.getDrawable` aborts on `TYPE_ATTRIBUTE` (`UnsupportedOperationException: Failed to resolve
attribute at index 0` -> SIGABRT). Apps with minSdk >= 14 already run the v14+ resource set on every device they
claim to support.

### Measurements (host x86-64, ATL vscreen headless profile `lob-remake`, not on-device)

- `com.leocardz.multitouch.test_19` (minSdk 7, targetSdk 20):
  - before (unguarded): `4-framework / system_service`, `service=4 signal=1 atl_rc=134`,
    `UnsupportedOperationException: Failed to resolve attribute at index 0: TypedValue{t=0x2/d=0x7f010021}`;
  - after (guarded): `5-window / ran_ok`, `service=0 signal=0 atl_rc=124`, window `Multitouch Test`.
- `views_widgets_samples_flower_finder` (minSdk 21, targetSdk 30): `5-window / ran_ok` both before and after
  (no `Resources$NotFoundException`, window `RecyclerView Sample`).
- `demo_app` (minSdk 19), `org.happysanta.gd_29` (minSdk 8): `5-window / ran_ok` both before and after.
- `--sdk-int` probe APK (minSdk 14, targetSdk 29; reads both fields via reflection):
  - guarded default: `sdk_int=14 resources_sdk_int=29`;
  - `--sdk-int 20`: `sdk_int=20 resources_sdk_int=20` (before: `20/9`);
  - `--sdk-int 9`: `sdk_int=9 resources_sdk_int=9`.
- 16-APK corpus matrix: 14/16 re-run on the guarded prefix (2 APKs unavailable at re-run time, noted below);
  strict `attribution=ran_ok && signal=0`: 11/14 measured (12/16 expected incl. `spic-v1.4.0` unchanged from the
  unguarded baseline; `Moonlight.V+.12.14.18` stays `signal=1` for its pre-existing arm64-only library).

### Risks / open questions

- The minSdk >= 14 threshold is a heuristic; apps with minSdk >= 14 that also ship v14 themes dropping
  app-namespace attrs would still hit the same abort (none in the test corpus).
- This intentionally decouples `RESOURCES_SDK_INT` from `SDK_INT` for minSdk >= 14, which is what `Build.java`'s
  existing warning advises against; if upstream prefers following `SDK_INT` or a platform constant (see #131),
  this patch should not be merged as-is.

### AI disclosure / sign-off

AI-assisted: this patch was drafted with AI assistance and reviewed by the author.
Signed-off-by: TODO (upstream-gate requires a Signed-off-by line before sending)

## 投递前 TODO（均未完成，2026-12-28 19:40+08:00 现查状态：不可投）

- [ ] **等 #131 方向确认**（现查：opened / 0 评论 / 无维护者回复 ⇒ 继续等；若回复「跟 SDK_INT 或平台常量」则撤回本草案，若回复支持 targetSdk 则按 guarded 形态定稿）
- [ ] 补 `Signed-off-by:` 行（替换上方 `TODO`；`upstream-gate` 要求）
- [ ] 过 `upstream-gate`：`~/.pi/agent/bin/upstream-gate check --channel gitlab --kind mr --repo android_translation_layer/android_translation_layer`
- [ ] 用户二次核对 + `send-gate.sh`（见 AGENTS.md「上游发信」）
- [ ] 投前再查一次 `git ls-remote` 更新 base pin（当前 pin 2026-12-28 复核仍为 `2db81583…`，未前进）
- [ ] 投前重读 #131 是否有新评论（本轮零评论；如维护者回复需逐条回应，见 AGENTS.md「上游发信」③）

## 投递前门禁（未执行）

- `~/.pi/agent/bin/upstream-gate check --channel gitlab --kind mr --repo android_translation_layer/android_translation_layer`
- 用户二次核对 + `send-gate.sh`（见 AGENTS.md「上游发信」）。
- 现查（2026-12-28 19:39+08:00）：**不满足进入条件**；证据快照 `atl/reports/artifacts/atl-upstream-check-20261228/`。
