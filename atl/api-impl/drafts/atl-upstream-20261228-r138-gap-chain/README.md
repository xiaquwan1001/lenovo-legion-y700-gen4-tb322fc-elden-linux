# ATL 上游化备料 · r138 本地补丁并回后的对照（2026-12-28）

> 性质：**备料（零外发）**。本轮未 push 分支、未新建/修改 MR 或 issue、未评论、未发邮件、未动设备。
> 本目录只记录「r138 常驻并回的 6 枚本地补丁 / 审计发现的缺口」与上游已有件的对应关系，并给唯一未投件
> （r135 `WebViewClient` API 35 对齐）的 MR 描述骨架。外发须经用户二次核对 + `upstream-gate`（见 AGENTS.md）。

## 1. 逐项对照（本地缺口 → 上游件现状；本轮动作 = 无）

| 本地补丁（r138 并回/审计） | 上游件 | 状态（2026-12-22 ~ 12-27 已有记录） | 本轮动作 |
|---|---|---|---|
| r69 `ViewGroup.setTransitionGroup` + r74/0001 `WindowInsets.inset` | MR **!374** `api-impl: add ViewGroup.setTransitionGroup and WindowInsets.inset stub` | opened / mergeable / pipeline success（12-15 投）；rework 见 `atl/open-mrs-rework-20261226/mr374/` | **零动作**（已有 MR 覆盖两枚；不在本地重开） |
| r71 `FragmentTransaction` 延后 `onActivityCreated` 到 `Activity.onPostCreate` | MR **!376** `FragmentTransaction: defer onActivityCreated` | opened（12-15 投）；rework 见 `atl/open-mrs-rework-20261226/mr376/`；上游版为去 `ATL_LIFECYCLE_PROBE` 的干净版 | **零动作**（本地 r71 含只读探针日志；上游件保持干净版） |
| r74/0002 `resources-sdk-from-targetSdk` | **issue #131** `api-impl: should RESOURCES_SDK_INT follow targetSdkVersion so -vNN resource qualifiers match?`（`atl/runtime/drafts/atl-resources-sdk-issue-20261220/{DRAFT.md,SENT.md}`） | **已投出（2026-12-20T10:50:08Z）**；2026-12-28 只读现查：state=opened、notes=0、updated_at 未变（`https://gitlab.com/android_translation_layer/android_translation_layer/-/work_items/131`）；维护者方向未证实；r139 已按 guarded 形态在本地落地（见 `atl/reports/atl-sdk-guard-r139-20261228.md`） | **零动作**（不重开/不催问；上游件已存在，保持等维护者方向） |
| r109 clipboard read path（r138 并回本地） | MR **!377** `ClipboardManager: implement clipboard read path` | **已关闭**（2026-12-19 维护者 Mis012 反对「应用可直接读剪贴板」；我方已认账 close，补丁留本地） | **零动作，不重开**；仅本地保留（见 `atl/clipboard/drafts/.../SENT.md`） |
| `AlertDialog.Builder.setOnDismissListener` | MR **!383**（Draft） | opened / draft=true / CI success；rework 干净版（去 println）见 `atl/open-mrs-rework-20261226/mr383/` | **零动作**（已有 MR；本地并回沿用现有补丁） |
| `MediaCodec.queueInputBuffer` offset/size | MR **!373** | opened / mergeable / pipeline success | **零动作** |
| `libandroid` OpenXR fail-fast | MR **!375** | opened；rework 见 `atl/open-mrs-rework-20261226/mr375/` | **零动作** |
| r96 OpenXR forge（`xr_fake_*`） | **不提上游** | fork-local 探针（代码注释已明示 not for upstream） | **零动作** |
| `libandroid` vk null handles | MR **!369** | opened / `need_rebase` | **零动作**（本地树仍缺；仅审计表记录） |
| `WebViewClient` API 35 对齐（r135） | **无上游 MR** | 本地平行分支（r127+0001）；与 dialogs 0002 在 `WebView.java` 尾部冲突；缺独立真实 APK after 判据 | **新建描述骨架**（本目录 `MR-DESCRIPTION-r135-SKELETON.md`），不发送 |

## 2. 结论

- r138 常驻并回的 6 枚（r69/r71/r74×2/clipboard/alertdialog）在**上游已有 MR 或被明确关闭/待方向**，
  本轮**不需要也不执行**任何新外发。
- 唯一可新投的候选 r135 仍缺「真实 APK 卡点 + 前后判据」与 rebase 冲突处理 ⇒ 只落描述骨架，**保持未投**。
- 零外发核对：本轮未调用任何 push/MR/comment/邮件通道；`git status` 仅本仓文件改动。

## 3. 证据指针

- r138 审计报告：`atl/reports/atl-gap-audit-r138-20261228.md`
- 审计清单：`atl/api-impl/patches/local-gap-manifest.tsv`
- 既有外发/整改记录：`atl/open-mrs-rework-20261226/`、`atl/clipboard/drafts/atl-upstream-20261217-clipboard-read-path/SENT.md`、
  `atl/runtime/drafts/atl-resources-sdk-issue-20261220/DRAFT.md`
